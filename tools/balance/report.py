#!/usr/bin/env python3
"""report.py <dir>: summarise the jsonl rows tools/balance/run_matrix.sh wrote (build/balance/<tag>/s*.jsonl).

Per profile x act x torment: wins/n, median death time, share of deaths after 300 s, median boss fight (won runs),
median onscreen / cap, median near / cap (foes within the view radius, sampled with onscreen), worst onscreen_low_s, median kills per run, median hero level at the boss (boss_lvl); then per-profile totals. Plain stdlib.
"""
import glob
import json
import statistics as S
import sys


def med(x):
    return S.median(x) if x else None


def fmt(x, spec="%.0f"):
    return "-" if x is None else spec % x


def cell(rs):
    n = len(rs)
    wins = sum(1 for r in rs if r["won"])
    deaths = [r["t"] for r in rs if not r["won"] and not r.get("timeout")]   # a run that hit the cap is neither
    late = sum(1 for t in deaths if t > 300)
    fights = [r["boss_fight"] for r in rs if r["won"] and r["boss_fight"] > 0]
    # median onscreen per run (samples from t >= 180), over the run's own foe cap; then the median over runs
    ratios = [S.median(r["onscreen"]) / r["foe_cap"] for r in rs if r.get("onscreen") and r.get("foe_cap")]
    near = [S.median(r["near"]) / r["foe_cap"] for r in rs if r.get("near") and r.get("foe_cap")]
    low = [r["onscreen_low_s"] for r in rs if "onscreen_low_s" in r and r["t"] >= 240]   # never sampled below that
    return {
        "n": n, "wins": wins, "death_t": med(deaths),
        "late": (late / len(deaths)) if deaths else None,
        "fight": med(fights), "ratio": med(ratios), "near": med(near), "low": max(low) if low else None,
        "nd": len(deaths), "nf": len(fights),
        "kills": med([r["kills"] for r in rs if "kills" in r]),
        "blvl": med([r["boss_lvl"] for r in rs if r.get("boss_lvl", 0) > 0]),
    }


def line(label, c):
    return "| %s | %d/%d | %s | %s | %s | %s | %s | %s | %s | %s |" % (
        label, c["wins"], c["n"], fmt(c["death_t"]),
        "-" if c["late"] is None else "%.0f%% (%d)" % (100 * c["late"], c["nd"]),
        fmt(c["fight"], "%.1f"), fmt(c["ratio"], "%.2f"), fmt(c["near"], "%.2f"), fmt(c["low"]), fmt(c["kills"]), fmt(c["blvl"]))


def main():
    rows = []
    for f in sorted(glob.glob(sys.argv[1] + "/s*.jsonl")):
        for l in open(f):
            try:
                rows.append(json.loads(l))
            except ValueError:
                pass      # a half-written line from a killed shard
    print("%d runs (%d mid, %d fresh)" % (len(rows), sum(r["prof"] == "mid" for r in rows), sum(r["prof"] == "fresh" for r in rows)))
    for prof in ("mid", "fresh"):
        if not any(r["prof"] == prof for r in rows):
            continue
        print("\n### Profile: %s\n" % prof)
        print("| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median near / cap | worst onscreen_low_s | median kills | median boss lvl |")
        print("|---|---|---|---|---|---|---|---|---|---|")
        for act in range(5):
            for tm in range(3):
                rs = [r for r in rows if r["prof"] == prof and r["act"] == act and r["torment"] == tm]
                if rs:
                    print(line("A%d T%d" % (act + 1, tm), cell(rs)))
        rs = [r for r in rows if r["prof"] == prof]
        if rs:
            print(line("**total**", cell(rs)))


main()
