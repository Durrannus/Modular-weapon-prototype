#!/bin/bash
# run.sh NAME -- <env and godot args...>   (starts a run in the background; touches all_done at the end)
N=$1; shift; shift
D=/tmp/ai/$N; mkdir -p $D; rm -f $D/all_done
CMD=$(printf '%q ' "$@")
cd ${GAME:-/tmp/d158}
setsid nohup bash -c "env BOT_STYLE=ai AI_DIR=$D $CMD > $D/out.log 2>&1; touch $D/all_done" >/dev/null 2>&1 &
