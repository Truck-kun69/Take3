#!/bin/bash
# run_matrix.sh <tag> <nshards> <seeds>: the profile (fresh, mid) x act x torment x seed bot matrix, sharded.
# Rows go to build/balance/<tag>/s<N>.jsonl, logs to build/balance/<tag>/logs/; summarise with report.py.
# Exits non-zero if the binary is missing, any shard fails, or a shard log shows a script error.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GODOT=${GODOT:-$HOME/toolchains/godot/godot}
tag=${1:?usage: run_matrix.sh <tag> <nshards> <seeds>}; n=${2:?}; seeds=${3:?}
[ -x "$GODOT" ] || { echo "run_matrix: godot binary not found or not executable: $GODOT" >&2; exit 2; }
OUT=$ROOT/build/balance/$tag
mkdir -p "$OUT/logs"
pids=()
for s in $(seq 0 $((n-1))); do
  xdg=$(mktemp -d)    # a fresh, empty profile per shard
  XDG_DATA_HOME=$xdg timeout 7000 "$GODOT" --headless --path "$ROOT/godot" -s res://tests/bal_launch.gd -- \
    res://tests/bal_sim.gd matrix "$OUT/s$s.jsonl" "$s" "$n" "$seeds" "$ROOT/godot/tests/fixtures/mid_profile.var" \
    > "$OUT/logs/s$s.log" 2>&1 &
  pids+=($!)
done
fail=0
for i in "${!pids[@]}"; do
  wait "${pids[$i]}" || { echo "run_matrix: shard $i failed (exit $?), see $OUT/logs/s$i.log" >&2; fail=1; }
done
if grep -l "SCRIPT ERROR" "$OUT"/logs/*.log >&2 2>/dev/null; then echo "run_matrix: script errors in the logs above" >&2; fail=1; fi
rows=$(cat "$OUT"/s*.jsonl 2>/dev/null | wc -l)
echo "$tag: $rows rows, $([ $fail = 0 ] && echo ok || echo FAILED) $(date +%T)" | tee -a "$OUT/progress"
exit $fail
