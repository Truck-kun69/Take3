#!/usr/bin/env python3
"""late_compare.py --base <checkout> --new <checkout> --tier <n> [--seeds 4207,11,...] [--runs 3] [--env-new K=V ...]

Interleaved headless late_bench runs, as docs/OPTIMIZATION.md's R12 note: for each seed and each run, base then new, each
with its own fresh profile and timeout 600. Per seed it prints the median sim, view and sim+view on each side and the
delta in percent, then LATECMP: the median of the per-seed sim+view deltas (and of the sim and view deltas). The machine
runs in two speed modes, so only interleaved runs and per-seed normalising mean anything. Run it with no other harness job.
Both checkouts need late_bench's LATE_SEED. Plain stdlib.
"""
import argparse
import os
import re
import shutil
import statistics as S
import subprocess
import sys
import tempfile

GODOT = os.environ.get("GODOT", os.path.expanduser("~/toolchains/godot/godot"))
SEEDS = "4207,11,222,3333,44444,5150"


def run_one(checkout, tier, seed, extra):
    prof = tempfile.mkdtemp()
    env = dict(os.environ, XDG_DATA_HOME=prof, LATE_SEED=str(seed))
    env.update(extra)
    try:
        r = subprocess.run([GODOT, "--headless", "--path", os.path.join(checkout, "godot"), "res://tests/late_bench.tscn", "--", str(tier)],
                           capture_output=True, text=True, timeout=600, env=env)
    except subprocess.TimeoutExpired:
        return None
    finally:
        shutil.rmtree(prof, ignore_errors=True)
    line = next((l for l in r.stdout.splitlines() if l.startswith("LATE frame ")), "")
    m = re.search(r"sim ([\d.]+) view ([\d.]+) = ([\d.]+) ms", line)
    return (float(m.group(1)), float(m.group(2)), float(m.group(3))) if m else None


def pct(new, base):
    return 100.0 * (new - base) / base if base else 0.0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--base", required=True)
    ap.add_argument("--new", required=True)
    ap.add_argument("--tier", type=int, required=True)
    ap.add_argument("--seeds", default=SEEDS)
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--env-new", nargs="*", default=[], metavar="K=V")
    a = ap.parse_args()
    bad = [kv for kv in a.env_new if "=" not in kv or kv.startswith("=")]
    if bad:
        ap.error("--env-new takes K=V pairs; got %s" % ", ".join(repr(b) for b in bad))
    extra = dict(kv.split("=", 1) for kv in a.env_new)
    seeds = [int(x) for x in a.seeds.split(",")]
    deltas = {"both": [], "sim": [], "view": []}
    for sd in seeds:
        side = {"base": [], "new": []}
        for _ in range(a.runs):
            for name, co, ex in (("base", a.base, {}), ("new", a.new, extra)):
                got = run_one(co, a.tier, sd, ex)
                if got is None:
                    print("seed %d: a %s run printed no LATE line (or timed out)" % (sd, name), file=sys.stderr)
                else:
                    side[name].append(got)
        if not side["base"] or not side["new"]:
            print("seed %d: no result" % sd)
            continue
        m = {n: tuple(S.median(r[i] for r in side[n]) for i in range(3)) for n in side}
        d = [pct(m["new"][i], m["base"][i]) for i in range(3)]
        for k, v in zip(("sim", "view", "both"), d):
            deltas[k].append(v)
        print("seed %d: base sim %.2f view %.2f sim+view %.2f | new sim %.2f view %.2f sim+view %.2f | delta sim %+.1f%% view %+.1f%% sim+view %+.1f%% (%d runs a side)" % (
            (sd,) + m["base"] + m["new"] + tuple(d) + (min(len(side["base"]), len(side["new"])),)), flush=True)
    if not deltas["both"]:
        print("LATECMP tier %d: no results" % a.tier)
        return 1
    print("LATECMP tier %d: median per-seed delta sim+view %+.1f%% (sim %+.1f%%, view %+.1f%%)" % (
        a.tier, S.median(deltas["both"]), S.median(deltas["sim"]), S.median(deltas["view"])))
    return 0


sys.exit(main())
