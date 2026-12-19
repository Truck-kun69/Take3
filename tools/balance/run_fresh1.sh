#!/bin/bash
# run_fresh1.sh <tag> <nshards> <nseeds>: a newcomer's first run, many seeds (fresh profile, Act I, Normal; hero = seed % 4).
# Rows go to build/balance/<tag>/s<N>.jsonl; summarise with report.py. Exits non-zero on any shard failure.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
GODOT=${GODOT:-$HOME/toolchains/godot/godot}
tag=${1:?usage: run_fresh1.sh <tag> <nshards> <nseeds>}; n=${2:?}; seeds=${3:?}
[ -x "$GODOT" ] || { echo "run_fresh1: godot binary not found or not executable: $GODOT" >&2; exit 2; }
OUT=$ROOT/build/balance/$tag
mkdir -p "$OUT/logs"
pids=()
for s in $(seq 0 $((n-1))); do
  XDG_DATA_HOME=$(mktemp -d) timeout 7000 "$GODOT" --headless --path "$ROOT/godot" -s res://tests/bal_launch.gd -- \
    res://tests/bal_sim.gd fresh1 "$OUT/s$s.jsonl" "$s" "$n" 0 "$seeds" > "$OUT/logs/s$s.log" 2>&1 &
  pids+=($!)
done
fail=0
for i in "${!pids[@]}"; do
  wait "${pids[$i]}" || { echo "run_fresh1: shard $i failed, see $OUT/logs/s$i.log" >&2; fail=1; }
done
if grep -l "SCRIPT ERROR" "$OUT"/logs/*.log >&2 2>/dev/null; then fail=1; fi
echo "$tag: $(cat "$OUT"/s*.jsonl 2>/dev/null | wc -l) rows, $([ $fail = 0 ] && echo ok || echo FAILED)" | tee -a "$OUT/progress"
exit $fail
