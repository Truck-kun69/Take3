#!/usr/bin/env python3
"""report.py <dir> [<dir> ...]: summarise the jsonl rows tools/balance/run_matrix.sh and run_cell.sh wrote (build/balance/<tag>/s*.jsonl);
several dirs pool their rows.

Per profile x act x torment: wins/n, median death time, share of deaths after 300 s, median boss fight (won runs),
median onscreen / cap, the same over the cap from 120 s (`foe_cap_late`; `foe_cap` is the cap at t = 0), median near / cap
(foes within the view radius, sampled with onscreen), worst onscreen_low_s, median kills per run, median hero level at the boss (boss_lvl); then per-profile totals.
Then, per profile and act (all tiers), the Lockdowns (rows with a `lockdown` record, Task 5): started, cleared, timed out,
dropped (never started), of them for an open Whisperer or Rift Gate at 405 s (R36), deaths while one ran, ring stings in all
and the most in one run. Then, per profile and act (all tiers), executions and Fury (rows with `executions`, Task 6):
executions, Berserks started and Berserk seconds in all, their medians per run, the share of runs with an execution and
with a Berserk, and Berserk's share of the time played. Then the threats (rows with `threats`, Task 6): per profile and
act, the median volleys per Mortar and lines per Firebrand over the runs that had one. Then (0.13, rows with `lock`) the screen
table (median foes on screen from 240 s to the boss, the share of samples under 10 and the median unshrouded, over all samples
and over the samples outside a Lockdown, and the median inside one), the per-hero table and the Lockdown share of deaths and
timeouts. A row without `shroud` counts as 0 shrouded. Plain stdlib.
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
    late_n = sum(1 for t in deaths if t > 300)
    fights = [r["boss_fight"] for r in rs if r["won"] and r["boss_fight"] > 0]
    # median onscreen per run (samples from t >= 180), over the run's own foe cap; then the median over runs
    ratios = [S.median(r["onscreen"]) / r["foe_cap"] for r in rs if r.get("onscreen") and r.get("foe_cap")]
    near = [S.median(r["near"]) / r["foe_cap"] for r in rs if r.get("near") and r.get("foe_cap")]
    # the same over the cap from PACK_T on (240 + 40 x act in bal_sim; `foe_cap` is the t = 0 cap, 190 + 25 x act)
    late = [S.median(r["onscreen"]) / r["foe_cap_late"] for r in rs if r.get("onscreen") and r.get("foe_cap_late")]
    low = [r["onscreen_low_s"] for r in rs if "onscreen_low_s" in r and r["t"] >= 240]   # never sampled below that
    return {
        "n": n, "wins": wins, "death_t": med(deaths),
        "late_d": (late_n / len(deaths)) if deaths else None,
        "fight": med(fights), "ratio": med(ratios), "late": med(late), "near": med(near), "low": max(low) if low else None,
        "nd": len(deaths), "nf": len(fights),
        "kills": med([r["kills"] for r in rs if "kills" in r]),
        "blvl": med([r["boss_lvl"] for r in rs if r.get("boss_lvl", 0) > 0]),
    }


def line(label, c):
    return "| %s | %d/%d | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
        label, c["wins"], c["n"], fmt(c["death_t"]),
        "-" if c["late_d"] is None else "%.0f%% (%d)" % (100 * c["late_d"], c["nd"]),
        fmt(c["fight"], "%.1f"), fmt(c["ratio"], "%.2f"), fmt(c["late"], "%.2f"), fmt(c["near"], "%.2f"), fmt(c["low"]), fmt(c["kills"]), fmt(c["blvl"]))


LOCK_KEYS = ("started", "cleared", "timeout", "dropped", "moved", "died", "stings")


def lock_line(label, rs):
    ls = [r["lockdown"] for r in rs if "lockdown" in r]
    tot = {k: sum(int(l.get(k, 0)) for l in ls) for k in LOCK_KEYS}
    worst = max([int(l.get("stings", 0)) for l in ls], default=0)
    return "| %s | %d | %d | %d | %d | %d | %d | %d | %d | %d |" % (
        label, len(ls), tot["started"], tot["cleared"], tot["timeout"], tot["dropped"], tot["moved"], tot["died"], tot["stings"], worst)


def lock_table(rows, prof):
    rs = [r for r in rows if r["prof"] == prof and "lockdown" in r]
    if not rs:
        return
    print("\nLockdowns (%s, all tiers)\n" % prof)
    print("| act | runs | started | cleared | timed out | dropped | Whisperer/Gate moved in (R38) | deaths in one | stings | most stings in a run |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for act in range(5):
        ra = [r for r in rs if r["act"] == act]
        if ra:
            print(lock_line("A%d" % (act + 1), ra))
    print(lock_line("**total**", rs))


def fury_line(label, rs):
    ex = [int(r["executions"]) for r in rs]
    bz = [int(r["berserks"]) for r in rs]
    bs = [float(r["berserk_s"]) for r in rs]
    played = sum(float(r["t"]) for r in rs)
    return "| %s | %d | %d | %s | %d%% | %d | %s | %d%% | %.0f | %.1f%% |" % (
        label, len(rs), sum(ex), fmt(med(ex), "%.1f"), round(100 * sum(1 for e in ex if e > 0) / len(rs)),
        sum(bz), fmt(med(bz), "%.1f"), round(100 * sum(1 for b in bz if b > 0) / len(rs)), sum(bs), 100 * sum(bs) / played if played else 0.0)


def fury_table(rows, prof):
    rs = [r for r in rows if r["prof"] == prof and "executions" in r]
    if not rs:
        return
    print("\nExecutions and Fury (%s, all tiers)\n" % prof)
    print("| act | runs | executions | median a run | runs with one | Berserks | median a run | runs with one | Berserk s | share of time in Berserk |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for act in range(5):
        ra = [r for r in rs if r["act"] == act]
        if ra:
            print(fury_line("A%d" % (act + 1), ra))
    print(fury_line("**total**", rs))


def ratio(r, num, den):
    """A run's metrics.threats[num] / threats[den], or None when it never had a `den` (no Mortar, no Firebrand)."""
    t = r.get("threats") or {}
    return t.get(num, 0) / t[den] if t.get(den, 0) > 0 else None


def threat_line(label, rs):
    v = [x for x in (ratio(r, "volley", "mortar") for r in rs) if x is not None]
    f = [x for x in (ratio(r, "line", "firebrand") for r in rs) if x is not None]
    return "| %s | %d | %d | %s | %d | %s |" % (label, len(rs), len(v), fmt(med(v), "%.2f"), len(f), fmt(med(f), "%.2f"))


def threat_table(rows, prof):
    rs = [r for r in rows if r["prof"] == prof and "threats" in r]
    if not rs:
        return
    print("\nThreats acting (%s, all tiers): volleys per Mortar and lines per Firebrand (metrics.threats), median over runs that had one\n" % prof)
    print("| act | runs | with a Mortar | volleys/mortar | with a Firebrand | lines/firebrand |")
    print("|---|---|---|---|---|---|")
    for act in range(5):
        ra = [r for r in rs if r["act"] == act]
        if ra:
            print(threat_line("A%d" % (act + 1), ra))
    print(threat_line("**total**", rs))


ONSCREEN_FROM = 180      # bal_sim: sample k is at t = 180 + k
SCREEN_FROM = 240        # the screen table counts from here to the boss
LOW = 10


def samples(r):
    """(onscreen, unshrouded, lock) for each sample of a run from SCREEN_FROM to its boss (or its end)."""
    on = r.get("onscreen") or []
    lock = r.get("lock") or []
    sh = r.get("shroud") or []
    end = r["boss_t"] if r.get("boss_t", -1) > 0 else float("inf")
    out = []
    for k, n in enumerate(on):
        t = ONSCREEN_FROM + k
        if t < SCREEN_FROM or t >= end or k >= len(lock):
            continue
        out.append((n, n - (sh[k] if k < len(sh) else 0), lock[k]))
    return out


def screen_cols(ss):
    if not ss:
        return "- | - | -"
    return "%s | %.0f%% | %s" % (fmt(med([a for a, _, _ in ss]), "%.0f"), 100 * sum(1 for a, _, _ in ss if a < LOW) / len(ss),
                                 fmt(med([b for _, b, _ in ss]), "%.0f"))


def screen_line(label, rs):
    ss = [x for r in rs for x in samples(r)]
    calm = [x for x in ss if x[2] == 0]
    locked = [a for a, _, k in ss if k == 1]
    return "| %s | %d | %d | %s | %s | %s |" % (label, len(rs), len(ss), screen_cols(ss), screen_cols(calm), fmt(med(locked), "%.0f"))


def screen_table(rows, prof):
    rs = [r for r in rows if r["prof"] == prof and r.get("lock")]
    if not rs:
        return
    print("\nFoes on screen, 240 s to the boss (%s): all samples, then outside a Lockdown (lock 0), then inside one (lock 1)\n" % prof)
    print("| act, torment | runs | samples | median | share under %d | median unshrouded | median (no Lockdown) | share under %d (no Lockdown) | median unshrouded (no Lockdown) | median in a Lockdown |" % (LOW, LOW))
    print("|---|---|---|---|---|---|---|---|---|---|")
    for act in range(5):
        for tm in range(7):
            ra = [r for r in rs if r["act"] == act and r["torment"] == tm]
            if ra:
                print(screen_line("A%d T%d" % (act + 1, tm), ra))


def hero_table(rows, prof):
    rs = [r for r in rows if r["prof"] == prof and r.get("lock")]
    if not rs:
        return
    print("\nPer hero (%s): runs, wins and median foes on screen, 240 s to the boss\n" % prof)
    print("| act, torment | hero | runs | wins | median on screen |")
    print("|---|---|---|---|---|")
    for act in range(5):
        for tm in range(7):
            for h in range(4):
                ra = [r for r in rs if r["act"] == act and r["torment"] == tm and r["hero"] == h]
                if ra:
                    ss = [a for r in ra for a, _, _ in samples(r)]
                    print("| A%d T%d | %d | %d | %d | %s |" % (act + 1, tm, h, len(ra), sum(1 for r in ra if r["won"]), fmt(med(ss), "%.0f")))


def lock_share(rows):
    rs = [r for r in rows if r["prof"] == "mid" and r["torment"] <= 2 and "lockdown" in r]
    if not rs:
        return
    died = sum(int(r["lockdown"].get("died", 0)) for r in rs)
    deaths = sum(1 for r in rs if not r["won"] and not r.get("timeout"))
    timeout = sum(int(r["lockdown"].get("timeout", 0)) for r in rs)
    started = sum(int(r["lockdown"].get("started", 0)) for r in rs)
    print("\nLockdown deaths: %d/%d (%s%%)" % (died, deaths, "-" if deaths == 0 else "%.0f" % (100 * died / deaths)))
    print("Lockdown timeouts: %d/%d" % (timeout, started))
    w = [sum(int(r["lockdown"].get(k, 0)) for r in rs) for k in ("to_w1", "to_w2", "to_w3", "to_mini")]
    print("Lockdown timeouts by wave: wave 1 %d, wave 2 %d, wave 3 %d (mini-champion alive in %d)" % tuple(w))


def tier_table(rows):
    """Per profile and act (0, 2, 4 when present), for each tier 0-6 present: wins/n, the rate and the median boss fight (won runs).
    A tier whose rate is more than 1/8 above the tier below is flagged."""
    for prof in ("mid", "fresh"):
        rs = [r for r in rows if r["prof"] == prof and r["torment"] >= 0]
        if not any(r["torment"] >= 3 for r in rs):
            continue
        print("\nTorment tiers (%s): wins/n, rate, median boss fight; ! marks a rise of more than 1/8 over the tier below\n" % prof)
        print("| act | tier | wins/n | rate | median boss fight (s) | flag |")
        print("|---|---|---|---|---|---|")
        for act in range(5):
            prev = None
            for tm in range(7):
                ra = [r for r in rs if r["act"] == act and r["torment"] == tm]
                if not ra:
                    continue
                c = cell(ra)
                rate = c["wins"] / c["n"]
                flag = "!" if prev is not None and rate - prev > 0.125 + 1e-9 else ""
                print("| A%d | T%d | %d/%d | %.0f%% | %s | %s |" % (act + 1, tm, c["wins"], c["n"], 100 * rate, fmt(c["fight"], "%.1f"), flag))
                prev = rate


def main():
    rows = []
    for d in sys.argv[1:]:
        for f in sorted(glob.glob(d + "/s*.jsonl")):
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
        print("| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | median near / cap | worst onscreen_low_s | median kills | median boss lvl |")
        print("|---|---|---|---|---|---|---|---|---|---|---|")
        for act in range(5):
            for tm in range(7):
                rs = [r for r in rows if r["prof"] == prof and r["act"] == act and r["torment"] == tm]
                if rs:
                    print(line("A%d T%d" % (act + 1, tm), cell(rs)))
        rs = [r for r in rows if r["prof"] == prof]
        if rs:
            print(line("**total**", cell(rs)))
        lock_table(rows, prof)
        fury_table(rows, prof)
        threat_table(rows, prof)
        screen_table(rows, prof)
        hero_table(rows, prof)
    lock_share(rows)
    tier_table(rows)


main()
