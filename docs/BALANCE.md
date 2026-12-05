# Balance

## 0.11.8 baseline

Measured with the bot harness (`godot/tests/bal_sim.gd`, never exported: `godot/tests/*` is excluded from the APK).
Run `tools/balance/run_matrix.sh <tag> <nshards> <seeds>` (the baseline is `base 4 3`; about 10 minutes on 4 cores), then
`python3 tools/balance/report.py build/balance/<tag>`. Rows land in `build/balance/<tag>/s*.jsonl`; every shard plays on a
fresh empty profile (`XDG_DATA_HOME`). The matrix is profile (`fresh` = new save, `mid` = `godot/tests/fixtures/mid_profile.var`)
x Acts I-V x Torment 0-2 x seed, the 4 heroes rotating by seed; from seed 1 the fresh profile plays Acts I-II only, so the
baseline is 45 mid and 27 fresh runs. Columns: `wins/n`; median time of the lost runs; share of those deaths after 300 s
(count of deaths in brackets); median length of the Tyrant fight in won runs; median onscreen / cap, where onscreen is the
live foes inside the visible area (`World.on_screen`; the tables below were recorded earlier, when it counted foes within `view_r` of the hero) sampled once per sim second from t = 180 and cap is `World.foe_cap()`; worst `onscreen_low_s`, the longest run of consecutive seconds under 25 onscreen
foes after t = 240. "-" means no such runs: no deaths (a run that hit the 900 s cap is not a death), no won fights, a run that ended before t = 180 (onscreen), or before t = 240 (onscreen_low_s: never sampled, not zero).

72 runs (45 mid, 27 fresh)

### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s |
|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 12.7 | 0.13 | 55 |
| A1 T1 | 3/3 | - | - | 12.3 | 0.18 | 18 |
| A1 T2 | 3/3 | - | - | 20.5 | 0.18 | 41 |
| A2 T0 | 2/3 | 363 | 100% (1) | 15.4 | 0.18 | 19 |
| A2 T1 | 3/3 | - | - | 23.0 | 0.26 | 15 |
| A2 T2 | 3/3 | - | - | 53.9 | 0.18 | 13 |
| A3 T0 | 3/3 | - | - | 30.6 | 0.14 | 18 |
| A3 T1 | 3/3 | - | - | 30.8 | 0.14 | 17 |
| A3 T2 | 2/3 | 361 | 100% (1) | 61.4 | 0.18 | 9 |
| A4 T0 | 3/3 | - | - | 25.0 | 0.15 | 42 |
| A4 T1 | 3/3 | - | - | 49.1 | 0.15 | 28 |
| A4 T2 | 2/3 | 220 | 0% (1) | 63.2 | 0.27 | 7 |
| A5 T0 | 3/3 | - | - | 43.0 | 0.11 | 22 |
| A5 T1 | 3/3 | - | - | 38.4 | 0.13 | 69 |
| A5 T2 | 2/3 | 309 | 100% (1) | 84.9 | 0.15 | 23 |
| **total** | 41/45 | 335 | 75% (4) | 28.9 | 0.17 | 69 |

### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s |
|---|---|---|---|---|---|---|
| A1 T0 | 2/3 | 379 | 100% (1) | 29.8 | 0.19 | 40 |
| A1 T1 | 0/3 | 98 | 0% (3) | - | - | - |
| A1 T2 | 0/3 | 170 | 33% (3) | - | 0.24 | 0 |
| A2 T0 | 0/3 | 142 | 0% (3) | - | 0.80 | - |
| A2 T1 | 0/3 | 36 | 0% (3) | - | - | - |
| A2 T2 | 0/3 | 41 | 0% (3) | - | - | - |
| A3 T0 | 0/1 | 91 | 0% (1) | - | - | - |
| A3 T1 | 0/1 | 38 | 0% (1) | - | - | - |
| A3 T2 | 0/1 | 55 | 0% (1) | - | - | - |
| A4 T0 | 0/1 | 66 | 0% (1) | - | - | - |
| A4 T1 | 0/1 | 26 | 0% (1) | - | - | - |
| A4 T2 | 0/1 | 37 | 0% (1) | - | - | - |
| A5 T0 | 0/1 | 62 | 0% (1) | - | - | - |
| A5 T1 | 0/1 | 116 | 0% (1) | - | - | - |
| A5 T2 | 0/1 | 31 | 0% (1) | - | - | - |
| **total** | 2/27 | 62 | 8% (25) | 29.8 | 0.24 | 40 |

## Task 3: kill-matched supply

Spawn rate gains `kill_rate() * DEMAND_K` from t = 120, 80% of the rate path's supply arrives as packs of 6-14 from a
front, an alive floor adds a pack every 1.5 s while under 40-85% of the cap, and the cap is 240 + 40 per act (400 in
Act V). `run_matrix.sh t3 4 3`; **70 of 72 runs**: the matrix hit the 30 minute background limit (it takes longer than the
baseline's 10 minutes, the cap and the foe count are higher) and shard 3 stopped two rows short (43 mid, 27 fresh).

70 runs (43 mid, 27 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s |
|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 7.0 | 0.27 | 7 |
| A1 T1 | 3/3 | - | - | 4.3 | 0.27 | 17 |
| A1 T2 | 3/3 | - | - | 7.5 | 0.21 | 45 |
| A2 T0 | 3/3 | - | - | 3.4 | 0.27 | 16 |
| A2 T1 | 3/3 | - | - | 4.5 | 0.21 | 28 |
| A2 T2 | 3/3 | - | - | 33.3 | 0.44 | 11 |
| A3 T0 | 3/3 | - | - | 5.4 | 0.39 | 5 |
| A3 T1 | 3/3 | - | - | 6.0 | 0.13 | 21 |
| A3 T2 | 3/3 | - | - | 21.4 | 0.43 | 9 |
| A4 T0 | 3/3 | - | - | 6.5 | 0.26 | 6 |
| A4 T1 | 2/2 | - | - | 5.5 | 0.18 | 6 |
| A4 T2 | 2/3 | 70 | 0% (1) | 18.9 | 0.25 | 6 |
| A5 T0 | 3/3 | - | - | 12.7 | 0.32 | 18 |
| A5 T1 | 3/3 | - | - | 6.1 | 0.11 | 23 |
| A5 T2 | 2/2 | - | - | 9.8 | 0.28 | 14 |
| **total** | 42/43 | 70 | 0% (1) | 6.3 | 0.26 | 45 |

#### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s |
|---|---|---|---|---|---|---|
| A1 T0 | 2/3 | 76 | 0% (1) | 6.0 | 0.17 | 22 |
| A1 T1 | 2/3 | 38 | 0% (1) | 30.8 | 0.36 | 12 |
| A1 T2 | 0/3 | 60 | 0% (3) | - | 0.59 | 0 |
| A2 T0 | 1/3 | 75 | 0% (2) | 8.0 | 0.14 | 12 |
| A2 T1 | 0/3 | 35 | 0% (3) | - | - | - |
| A2 T2 | 0/3 | 38 | 0% (3) | - | - | - |
| A3 T0 | 0/1 | 116 | 0% (1) | - | - | - |
| A3 T1 | 0/1 | 74 | 0% (1) | - | - | - |
| A3 T2 | 0/1 | 71 | 0% (1) | - | - | - |
| A4 T0 | 0/1 | 44 | 0% (1) | - | - | - |
| A4 T1 | 0/1 | 26 | 0% (1) | - | - | - |
| A4 T2 | 0/1 | 44 | 0% (1) | - | - | - |
| A5 T0 | 0/1 | 112 | 0% (1) | - | - | - |
| A5 T1 | 0/1 | 62 | 0% (1) | - | - | - |
| A5 T2 | 0/1 | 26 | 0% (1) | - | - | - |
| **total** | 5/27 | 61 | 0% (22) | 8.0 | 0.17 | 22 |

Against the 0.11.8 baseline: mid-profile median onscreen / cap went from 0.17 to 0.26 (fresh 0.24 to 0.17 on far fewer
runs), nowhere near the 60% aim; wins 42/43 against 41/45 (mid) and 5/27 against 2/27 (fresh). The fights are far shorter
(median Tyrant fight 6.3 s against 28.9 s). Constants were not tuned.

### First run, 16 seeds (fresh1)

A newcomer's first run: a fresh profile, Act I, Normal, seeds 0-15 (hero = seed % 4). Run
`tools/balance/run_fresh1.sh fresh1 4 16` and `python3 tools/balance/report.py build/balance/fresh1`. This is the
"new profile, Act I at Normal, within one win of 0.11.8" reference.

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s |
|---|---|---|---|---|---|---|
| A1 T0 | 9/16 | 408 | 71% (7) | 22.2 | 0.18 | 39 |
| **total** | 9/16 | 408 | 71% (7) | 22.2 | 0.18 | 39 |
