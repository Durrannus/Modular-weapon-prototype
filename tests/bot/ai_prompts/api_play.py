#!/usr/bin/env python3
"""The AI player's side, answered by the Claude API instead of a subagent (26 December 2026, Darren's monthly API
credits: "i get 100gbp free api credits with my account pm").

It does what a subagent did with tests/bot/ai_step.sh: read each moment the game writes, ask the model for orders,
give them back. It adds up what every reply cost from its usage figures and stops itself at --budget dollars, counted
across runs in --ledger, so several runs share one limit.

  python3 tests/bot/ai_prompts/api_play.py --dir /tmp/ai/rc1 --prompt /tmp/ai/rc1/prompt.md --budget 5

The key: GAME_TEST_API_KEY only, passed to the client by hand. ANTHROPIC_API_KEY is never read or set, so nothing
else run on this machine spends the credits. The key is never printed or written anywhere.
Needs `pip install anthropic`. Start the game first (api_run.sh does both).
"""
import argparse
import fcntl
import json
import os
import subprocess
import sys
import time

import anthropic

HERE = os.path.dirname(os.path.abspath(__file__))
STEP = os.path.join(HERE, "..", "ai_step.sh")

# Dollars per million tokens (Claude API list prices, December 2026). Sonnet 5 / 5.5 are what a refusal may fall
# back to; they cost the same. A model not in here is priced as the dearest row, so the budget is never under-counted.
PRICES = {
	"claude-sonnet-5-6": {"in": 2.00, "out": 10.00, "read": 0.10, "write": 2.50},
	"claude-sonnet-5-5": {"in": 2.00, "out": 10.00, "read": 0.10, "write": 2.50},
	"claude-sonnet-5": {"in": 2.00, "out": 10.00, "read": 0.20, "write": 2.50},
	"claude-opus-5-6": {"in": 4.00, "out": 20.00, "read": 0.20, "write": 5.00},
	"claude-haiku-5-5": {"in": 0.10, "out": 0.50, "read": 0.01, "write": 0.125},
}
DEAREST = {"in": 4.00, "out": 20.00, "read": 0.40, "write": 5.00}

WAYS = ["toward", "away", "left", "right", "hold", "N", "NE", "E", "SE", "S", "SW", "W", "NW"]
DODGES = ["", "away", "left", "right", "N", "NE", "E", "SE", "S", "SW", "W", "NW"]
ORDERS = {
	"type": "object",
	"properties": {
		"move": {"type": "string", "enum": WAYS},
		"target": {"type": "integer"},
		"attack": {"type": "boolean"},
		"dodge": {"type": "string", "enum": DODGES},
		"rune": {"type": "boolean"},
		"drink": {"type": "boolean"},
		"note": {"type": "string"},
	},
	"required": ["move", "target", "attack", "dodge", "rune", "drink", "note"],
	"additionalProperties": False,
}


def cost_of(model, u):
	p = PRICES.get(model, DEAREST)
	write = getattr(u, "cache_creation_input_tokens", 0) or 0
	read = getattr(u, "cache_read_input_tokens", 0) or 0
	return (u.input_tokens * p["in"] + u.output_tokens * p["out"] + read * p["read"] + write * p["write"]) / 1e6


def step(base, orders=None):
	args = ["bash", STEP, base] + ([orders] if orders is not None else [])
	return subprocess.run(args, capture_output=True, text=True, timeout=700).stdout


def split(out):
	"""ai_step.sh's answer -> (END lines, the next moment or "", all done?)."""
	ends = [ln for ln in out.splitlines() if ln.startswith("END")]
	done = "ALL DONE" in out
	moment = ""
	if "NEXT FIGHT" in out:
		moment = out.split("NEXT FIGHT", 1)[1].strip()
	elif not ends and not done and "the game is not answering" not in out:
		moment = out.strip()
	return ends, moment, done


class Ledger:
	"""Money spent, kept in a file so the limit holds across runs, also runs side by side (a lock round each add)."""

	def __init__(self, path):
		self.path = path
		self.spent = 0.0
		self._read()

	def _read(self):
		if self.path and os.path.exists(self.path):
			try:
				self.spent = float(json.load(open(self.path)).get("spent", 0.0))
			except (ValueError, OSError):
				pass
		return self.spent

	def total(self):
		return self._read()

	def add(self, usd):
		if not self.path:
			self.spent += usd
			return
		with open(self.path + ".lock", "w") as lk:
			fcntl.flock(lk, fcntl.LOCK_EX)
			self._read()
			self.spent += usd
			tmp = self.path + ".tmp"
			json.dump({"spent": round(self.spent, 6)}, open(tmp, "w"))
			os.replace(tmp, self.path)
			fcntl.flock(lk, fcntl.LOCK_UN)


def main():
	ap = argparse.ArgumentParser()
	ap.add_argument("--dir", required=True, help="the game's AI_DIR")
	ap.add_argument("--prompt", required=True, help="the system prompt (mkp.sh's head + body, api_head.md for the head)")
	ap.add_argument("--model", default="claude-sonnet-5-6")
	ap.add_argument("--effort", default="medium", choices=["low", "medium", "high", "xhigh", "max"])
	ap.add_argument("--budget", type=float, default=5.0, help="stop once this many dollars are spent (ledger total)")
	ap.add_argument("--ledger", default="/tmp/ai/api_ledger.json")
	ap.add_argument("--no-fallback", action="store_true", help="leave out the server-side refusal fallback")
	ap.add_argument("--max-tokens", type=int, default=16000)
	ap.add_argument("--window", type=int, default=0, help="start a fresh conversation every N moments, carrying the last"
		" few moments over as text (0 = keep the whole fight; the cost of re-reading it grows with the fight's length)")
	ap.add_argument("--dry", action="store_true", help="no API: always 'toward, attack' (checks the plumbing, costs nothing)")
	a = ap.parse_args()

	key = os.environ.get("GAME_TEST_API_KEY", "")
	if a.dry:
		key = "dry"
	if not key:
		sys.exit("GAME_TEST_API_KEY is not set in this session (a new session picks up a newly saved variable)")
	client = anthropic.Anthropic(api_key=key, base_url="https://api.anthropic.com", max_retries=4, timeout=300)
	# (a breakpoint on the system prompt too, so a fresh window still reads it from the cache)
	system = [{"type": "text", "text": open(a.prompt).read(), "cache_control": {"type": "ephemeral"}}]
	ledger = Ledger(a.ledger)
	log = open(os.path.join(a.dir, "api_log.jsonl"), "a")
	extra = {} if a.no_fallback else {"betas": ["server-side-fallback-2026-07-01"], "fallbacks": "default"}
	call = client.beta.messages.create if extra else client.messages.create

	fights = []
	fight = None

	def new_fight():
		nonlocal fight
		fight = {"n": len(fights) + 1, "calls": 0, "usd": 0.0, "t0": time.time(), "think_s": 0.0, "end": "",
			"tokens": {"in": 0, "out": 0, "read": 0, "write": 0}, "failed": 0}
		fights.append(fight)
		return []

	ends, moment, done = split(step(a.dir))
	messages = new_fight()
	stopped = ""
	while not done:
		if not moment:
			# a fight ended with no NEXT FIGHT in the same answer: ask again
			ends2, moment, done = split(step(a.dir))
			for e in ends2:
				fight["end"], fight["t_end"] = e, time.time()
			if moment and fight["calls"] > 0:
				messages = new_fight()
			if not moment and not done:
				time.sleep(1)
			continue
		if ledger.total() >= a.budget:
			stopped = "the budget of $%.2f is spent ($%.4f)" % (a.budget, ledger.spent)
			break
		if a.window and len(messages) >= 2 * a.window:
			# A fresh window: the last few moments and the orders given, as plain text, then the new moment.
			past = []
			for m in messages[-6:]:
				if m["role"] == "user":
					past.append(m["content"] if isinstance(m["content"], str) else "")
				else:
					past.append("YOUR ORDERS: " + "".join(getattr(b, "text", "") for b in m["content"]
						if getattr(b, "type", "") == "text"))
			messages = []
			moment = ("(The fight goes on. The last few moments, for memory:)\n\n" + "\n\n".join(past)
				+ "\n\n(Now the new moment:)\n\n" + moment)
			fight["windows"] = fight.get("windows", 0) + 1
		messages.append({"role": "user", "content": moment})
		orders = None
		for attempt in range(0 if a.dry else 2):
			t = time.time()
			try:
				r = call(model=a.model, max_tokens=a.max_tokens, system=system, messages=messages,
					cache_control={"type": "ephemeral"},
					output_config={"effort": a.effort, "format": {"type": "json_schema", "schema": ORDERS}}, **extra)
			except anthropic.APIStatusError as e:
				print("API error %s: %s" % (e.status_code, str(e)[:300]), flush=True)
				stopped = "API error %s" % e.status_code
				break
			took = time.time() - t
			usd = cost_of(r.model, r.usage)
			ledger.add(usd)
			fight["usd"] += usd
			fight["calls"] += 1
			fight["think_s"] += took
			u = r.usage
			for k, v in (("in", u.input_tokens), ("out", u.output_tokens),
					("read", getattr(u, "cache_read_input_tokens", 0) or 0),
					("write", getattr(u, "cache_creation_input_tokens", 0) or 0)):
				fight["tokens"][k] += v
			text = "".join(b.text for b in r.content if getattr(b, "type", "") == "text")
			log.write(json.dumps({"fight": fight["n"], "model": r.model, "stop": r.stop_reason, "s": round(took, 2),
				"usd": round(usd, 6), "in": u.input_tokens, "out": u.output_tokens,
				"read": getattr(u, "cache_read_input_tokens", 0), "write": getattr(u, "cache_creation_input_tokens", 0),
				"orders": text[:400]}) + "\n")
			log.flush()
			if r.stop_reason == "end_turn":
				try:
					orders = json.loads(text)
					messages.append({"role": "assistant", "content": r.content})
					break
				except json.JSONDecodeError:
					pass
			fight["failed"] += 1   # refusal, schema_enforcement_failed, max_tokens: asked once more, then orders stand
		if stopped:
			break
		if a.dry:
			orders = {"move": "toward", "attack": True}
			fight["calls"] += 1
		elif orders is None:
			messages.append({"role": "assistant", "content": [{"type": "text", "text": "{}"}]})
			orders = {}
		orders.pop("note", None)
		if orders.get("target") == 0:
			orders.pop("target")
		ends, moment, done = split(step(a.dir, json.dumps(orders)))
		for e in ends:
			fight["end"], fight["t_end"] = e, time.time()
		print("fight %d call %d  $%.4f (total $%.4f)%s" % (fight["n"], fight["calls"], fight["usd"], ledger.spent,
			("  " + ends[-1]) if ends else ""), flush=True)
		if ends and moment:
			messages = new_fight()

	summary = {"model": a.model, "effort": a.effort, "window": a.window, "stopped": stopped or "ALL DONE", "spent_total": round(ledger.spent, 4),
		"fights": [{"n": f["n"], "end": f["end"], "calls": f["calls"], "usd": round(f["usd"], 4),
			"wall_s": round(f.get("t_end", time.time()) - f["t0"]),
			"model_s": round(f["think_s"]), "failed": f["failed"], "windows": f.get("windows", 0), "tokens": f["tokens"]} for f in fights if f["calls"]]}
	json.dump(summary, open(os.path.join(a.dir, "api_summary.json"), "w"), indent=1)
	print(json.dumps(summary, indent=1))


if __name__ == "__main__":
	main()
