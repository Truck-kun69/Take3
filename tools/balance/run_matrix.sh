#!/bin/bash
# run_matrix.sh <tag> <nshards> <seeds>: the profile (fresh, mid) x act x torment x seed bot matrix, sharded.
# Rows go to build/balance/<tag>/s<N>.jsonl, logs to build/balance/<tag>/logs/; summarise with report.py.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GODOT=${GODOT:-$HOME/toolchains/godot/godot}
tag=${1:?usage: run_matrix.sh <tag> <nshards> <seeds>}; n=${2:?}; seeds=${3:?}
OUT=$ROOT/build/balance/$tag
mkdir -p "$OUT/logs"
for s in $(seq 0 $((n-1))); do
  xdg=$(mktemp -d)    # a fresh, empty profile per shard
  XDG_DATA_HOME=$xdg timeout 7000 "$GODOT" --headless --path "$ROOT/godot" -s res://tests/bal_launch.gd -- \
    res://tests/bal_sim.gd matrix "$OUT/s$s.jsonl" "$s" "$n" "$seeds" "$ROOT/godot/tests/fixtures/mid_profile.var" \
    > "$OUT/logs/s$s.log" 2>&1 &
done
wait
echo "done $tag $(date +%T)" | tee -a "$OUT/progress"
