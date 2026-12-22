"""The approved mining, chopping and mallet moves into the game (version 139).

Darren, 22 December 2026 (of the art thread's page): "And yes that's great for the axe and pick do this every time we
are needing it." The art thread's frozen hand-off /mnt/project-files/art/tools-40/approved_moves_v4/ (read only, its
HANDOFF.md the rules) holds 18 sheets `<man|woman>_<tool>.png` (the basic, tin, copper and bronze pickaxe and axe, and
the basic mallet): 8 frames across by 3 rows (seen from the south, east, north), a cell 128 x 122, the feet at (64, 103),
each frame the WHOLE picture (body, both hands, the tool); and `moves.json` (the frames' times, the hit's frame, where
the tool's working end is at the hit, and which hammer frame each one's body is).

They are copied as they are into art/body/tools/ (approved art is never changed).

LEGS THAT KEEP WALKING UNDER A SWINGING TOOL (Claude's, the way Darren said yes to for the weapons' blows in version
126: "the character attack animation makes them stop walking"). The approved frames stand on planted feet, and the
game lets you creep along while a tool swings (digging a tunnel), so the body would slide. Beside each approved sheet
this writes `<sheet>_up.png`: the same frames WITHOUT the legs, and `stride.json`. The game draws them only while the
body is really moving: the hammer walk's legs (art/body/hand/<body>_legs.png, tools/new_art/cut_stride.py) and the
legless frame set on their hips. Standing still, and walking into the rock you are digging, shows the approved frame
whole.
No guessing is needed to find the legs: moves.json's "built_on" says which hammer frame each tool frame's body is, the
tool frames are 12 px taller at the top, and cut_stride.py has already found that hammer frame's legs (what is in
`<body>_hammer_under/_over.png` and not in `<body>_hammer_up/_up_over.png`). A leg pixel is taken out of the tool frame
only where the tool frame still shows the hammer body's own pixel there, so a tool or a hand in front of the legs
stays. stride.json: for each body "legs" {file, cell, at} (copied from art/body/hand/stride.json), "off" (where a
legs cell stands in the tool's cell, for each row) and "at" (the waist of each frame, for each row): the game draws the
legs at `off` and the legless frame moved by legs.at + off - at.

usage: python3 tools/new_art/cut_tool_moves.py [handoff dir] [--preview DIR]
       (after tools/new_art/cut_stride.py; then tools/shrink_png.py art/body/tools)
"""
import json, os, shutil, sys

sys.dont_write_bytecode = True
ARGS = [a for a in sys.argv[1:] if not a.startswith('--')]
PREVIEW = sys.argv[sys.argv.index('--preview') + 1] if '--preview' in sys.argv else ''
if PREVIEW in ARGS:
    ARGS.remove(PREVIEW)
HAND = ARGS[0] if ARGS else '/mnt/project-files/art/tools-40/approved_moves_v4'
REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = os.path.join(REPO, 'art', 'body', 'tools')
BODY = os.path.join(REPO, 'art', 'body', 'hand')
TALLER = 12                    # a tool frame is the hammer's frame with 12 more rows at the top
os.makedirs(OUT, exist_ok=True)
n = 0
for f in sorted(os.listdir(HAND)):
    if (f.endswith('.png') and not f.endswith('_up.png')) or f == 'moves.json':
        shutil.copyfile(os.path.join(HAND, f), os.path.join(OUT, f))
        n += 1
print('%d files copied into art/body/tools/' % n)


def legless():
    import numpy as np
    from PIL import Image
    book = json.load(open(os.path.join(OUT, 'moves.json')))
    walk = json.load(open(os.path.join(BODY, 'stride.json')))
    hand = json.load(open(os.path.join(BODY, 'hand.json')))
    cw, ch = book['cell']
    first = int(walk['first'])
    out = {'note': "Legs that keep walking under a swinging tool (version 139), baked by tools/new_art/cut_tool_moves.py: "
           "<sheet>_up.png is each approved frame without its legs; the game draws 'legs' (the hammer walk's, rows south, "
           "east, north) at 'off' and the legless frame moved by legs.at + off - at ('at': each frame's waist), only "
           "while the body is really moving.", 'bodies': {}}
    made, kept = 0, 0
    for body in book['bodies']:
        hw, hh = hand['bodies'][body]['hammer']['cell']
        assert hw == cw and hh + TALLER == ch, (hw, hh, cw, ch)
        pics = {name: np.array(Image.open(os.path.join(BODY, '%s_hammer_%s.png' % (body, name))).convert('RGBA')) for name in ['under', 'over', 'up', 'up_over']}
        k = walk['bodies'][body]['hammer']
        masks, wholes, ats = {}, {}, []
        for r, row in enumerate(book['rows']):
            line = []
            for f in range(int(book['frames'])):
                hc = int(book['built_on'][row][f]['hammer_col'])
                c = hc - first
                u = pics['under'][r * hh:(r + 1) * hh, hc * hw:(hc + 1) * hw]
                o = pics['over'][r * hh:(r + 1) * hh, hc * hw:(hc + 1) * hw]
                pu = pics['up'][r * hh:(r + 1) * hh, c * hw:(c + 1) * hw]
                po = pics['up_over'][r * hh:(r + 1) * hh, c * hw:(c + 1) * hw]
                legs = np.zeros((ch, cw), bool)
                legs[TALLER:] = ((u[..., 3] > 0) & (pu[..., 3] == 0)) | ((o[..., 3] > 0) & (po[..., 3] == 0))
                whole = np.zeros((ch, cw, 4), np.uint8)
                whole[TALLER:] = np.where(o[..., 3:4] > 0, o, u)
                masks[(r, f)] = legs
                wholes[(r, f)] = whole
                at = k['at'][r][c]
                line.append([int(at[0]), int(at[1]) + TALLER])
            ats.append(line)
        for name in sorted(os.listdir(OUT)):
            if not name.startswith(body + '_') or not name.endswith('.png') or name.endswith('_up.png'):
                continue
            sheet = np.array(Image.open(os.path.join(OUT, name)).convert('RGBA'))
            assert sheet.shape[:2] == (ch * len(book['rows']), cw * int(book['frames'])), (name, sheet.shape)
            for (r, f), legs in masks.items():
                cell = sheet[r * ch:(r + 1) * ch, f * cw:(f + 1) * cw]
                own = legs & (cell == wholes[(r, f)]).all(-1)
                made += int(own.sum())
                kept += int((legs & ~own & (cell[..., 3] > 0)).sum())
                cell[own] = 0
            Image.fromarray(sheet).save(os.path.join(OUT, name[:-4] + '_up.png'))
        legs_entry = dict(walk['bodies'][body]['legs'])
        legs_entry['file'] = 'body/hand/' + legs_entry['file']
        out['bodies'][body] = {'legs': legs_entry, 'off': [[int(o[0]), int(o[1]) + TALLER] for o in k['off']], 'at': ats}
    with open(os.path.join(OUT, 'stride.json'), 'w') as fh:
        json.dump(out, fh, separators=(',', ':'))
        fh.write('\n')
    print('legless sheets written: %d leg pixels taken out, %d pixels of a tool or hand in front of the legs kept' % (made, kept))
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
        for body in book['bodies']:
            e = out['bodies'][body]
            legs_pic = Image.open(os.path.join(REPO, 'art', e['legs']['file'])).convert('RGBA')
            lw, lh = e['legs']['cell']
            for tool in ['basic_pickaxe', 'basic_axe', 'basic_mallet']:
                whole = Image.open(os.path.join(OUT, '%s_%s.png' % (body, tool))).convert('RGBA')
                up = Image.open(os.path.join(OUT, '%s_%s_up.png' % (body, tool))).convert('RGBA')
                page = Image.new('RGBA', (cw * 8, ch * 9), (96, 118, 74, 255))
                for r in range(3):
                    for f in range(8):
                        page.alpha_composite(whole.crop((f * cw, r * ch, (f + 1) * cw, (r + 1) * ch)), (f * cw, r * 3 * ch))
                        for n, step in enumerate([(f * 2 + 1) % 8, (f * 2 + 5) % 8]):
                            off = e['off'][r]
                            la = e['legs']['at'][r][step]
                            ta = e['at'][r][f]
                            x, y = f * cw, (r * 3 + 1 + n) * ch
                            page.alpha_composite(legs_pic.crop((step * lw, r * lh, (step + 1) * lw, (r + 1) * lh)), (x + off[0], y + off[1]))
                            top = up.crop((f * cw, r * ch, (f + 1) * cw, (r + 1) * ch))
                            sx, sy = la[0] + off[0] - ta[0], la[1] + off[1] - ta[1]
                            page.alpha_composite(top, (x + sx, y + sy))
                page = page.resize((page.width * 2, page.height * 2), Image.NEAREST)
                page.save(os.path.join(PREVIEW, '%s_%s.png' % (body, tool)))
        print('previews in ' + PREVIEW)


legless()
