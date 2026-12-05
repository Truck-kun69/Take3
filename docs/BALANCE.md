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

From t = 120 the spawn rate adds `kill_rate() * DEMAND_K` (before the phase multiplier), clamped to `SUPPLY_MAX` (2.0) x the
clock rate (R23: the first version had no clamp, so foes that died as they arrived fed the rate without bound: up to 1.4 M
kills a run and hero level 150). 80% of the rate path's supply arrives as packs of 6-14 from a front, an alive floor adds a
pack every 1.5 s while under 40-85% of the cap, and the cap is 240 + 40 per act (400 in Act V). `run_matrix.sh t3 4 3`, 72 runs.
The tables now also show the median kills per run and the median hero level at the Tyrant (boss lvl).

72 runs (45 mid, 27 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 8.5 | 0.03 | 253 | 9281 | 39 |
| A1 T1 | 3/3 | - | - | 23.1 | 0.04 | 72 | 9647 | 40 |
| A1 T2 | 3/3 | - | - | 16.0 | 0.05 | 62 | 9043 | 45 |
| A2 T0 | 3/3 | - | - | 11.1 | 0.02 | 107 | 9133 | 38 |
| A2 T1 | 3/3 | - | - | 16.0 | 0.01 | 263 | 9602 | 46 |
| A2 T2 | 3/3 | - | - | 31.1 | 0.08 | 46 | 9575 | 37 |
| A3 T0 | 3/3 | - | - | 18.2 | 0.05 | 109 | 9998 | 38 |
| A3 T1 | 3/3 | - | - | 28.1 | 0.03 | 256 | 8919 | 38 |
| A3 T2 | 3/3 | - | - | 18.9 | 0.03 | 83 | 9352 | 38 |
| A4 T0 | 3/3 | - | - | 12.1 | 0.04 | 50 | 9058 | 39 |
| A4 T1 | 3/3 | - | - | 59.5 | 0.06 | 39 | 9455 | 38 |
| A4 T2 | 2/3 | 70 | 0% (1) | 52.0 | 0.06 | 36 | 8524 | 36 |
| A5 T0 | 3/3 | - | - | 18.8 | 0.02 | 64 | 9352 | 37 |
| A5 T1 | 3/3 | - | - | 21.7 | 0.02 | 266 | 9548 | 37 |
| A5 T2 | 3/3 | - | - | 45.3 | 0.04 | 28 | 9006 | 35 |
| **total** | 44/45 | 70 | 0% (1) | 19.4 | 0.04 | 266 | 9328 | 38 |

#### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|
| A1 T0 | 0/3 | 419 | 67% (3) | - | 0.09 | 108 | 6453 | 42 |
| A1 T1 | 2/3 | 38 | 0% (1) | 22.2 | 0.12 | 78 | 6130 | 34 |
| A1 T2 | 0/3 | 60 | 0% (3) | - | - | - | 140 | - |
| A2 T0 | 1/3 | 75 | 0% (2) | 18.2 | 0.05 | 44 | 163 | 37 |
| A2 T1 | 0/3 | 35 | 0% (3) | - | - | - | 32 | - |
| A2 T2 | 0/3 | 38 | 0% (3) | - | - | - | 35 | - |
| A3 T0 | 0/1 | 116 | 0% (1) | - | - | - | 349 | - |
| A3 T1 | 0/1 | 74 | 0% (1) | - | - | - | 103 | - |
| A3 T2 | 0/1 | 71 | 0% (1) | - | - | - | 136 | - |
| A4 T0 | 0/1 | 44 | 0% (1) | - | - | - | 22 | - |
| A4 T1 | 0/1 | 26 | 0% (1) | - | - | - | 14 | - |
| A4 T2 | 0/1 | 44 | 0% (1) | - | - | - | 46 | - |
| A5 T0 | 0/1 | 112 | 0% (1) | - | - | - | 272 | - |
| A5 T1 | 0/1 | 62 | 0% (1) | - | - | - | 72 | - |
| A5 T2 | 0/1 | 26 | 0% (1) | - | - | - | 6 | - |
| **total** | 3/27 | 62 | 8% (24) | 18.2 | 0.05 | 108 | 103 | 36 |

The 0.11.8 baseline with the same columns (mid):

72 runs (45 mid, 27 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 12.7 | 0.13 | 55 | 4343 | 35 |
| A1 T1 | 3/3 | - | - | 12.3 | 0.18 | 18 | 4180 | 30 |
| A1 T2 | 3/3 | - | - | 20.5 | 0.18 | 41 | 4433 | 30 |
| A2 T0 | 2/3 | 363 | 100% (1) | 15.4 | 0.18 | 19 | 3655 | 30 |
| A2 T1 | 3/3 | - | - | 23.0 | 0.26 | 15 | 4411 | 29 |
| A2 T2 | 3/3 | - | - | 53.9 | 0.18 | 13 | 4644 | 30 |
| A3 T0 | 3/3 | - | - | 30.6 | 0.14 | 18 | 4189 | 30 |
| A3 T1 | 3/3 | - | - | 30.8 | 0.14 | 17 | 4513 | 30 |
| A3 T2 | 2/3 | 361 | 100% (1) | 61.4 | 0.18 | 9 | 4871 | 30 |
| A4 T0 | 3/3 | - | - | 25.0 | 0.15 | 42 | 4002 | 30 |
| A4 T1 | 3/3 | - | - | 49.1 | 0.15 | 28 | 4590 | 30 |
| A4 T2 | 2/3 | 220 | 0% (1) | 63.2 | 0.27 | 7 | 4349 | 32 |
| A5 T0 | 3/3 | - | - | 43.0 | 0.11 | 22 | 4023 | 31 |
| A5 T1 | 3/3 | - | - | 38.4 | 0.13 | 69 | 4341 | 29 |
| A5 T2 | 2/3 | 309 | 100% (1) | 84.9 | 0.15 | 23 | 4769 | 28 |
| **total** | 41/45 | 335 | 75% (4) | 28.9 | 0.17 | 69 | 4349 | 30 |

Against the baseline: mid kills per run are 2.1x the baseline median (9328 against 4349; every act within 3x), the hero is
level 38 at the Tyrant against 30, wins 44/45 against 41/45. Median onscreen / cap is **0.04 against 0.17**: lower, not higher,
and the 60% aim is not met. Constants were not tuned (R22).

### First run, 16 seeds (fresh1)

A newcomer's first run: a fresh profile, Act I, Normal, seeds 0-15 (hero = seed % 4). Run
`tools/balance/run_fresh1.sh fresh1 4 16` and `python3 tools/balance/report.py build/balance/fresh1`. This is the
"new profile, Act I at Normal, within one win of 0.11.8" reference.

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s |
|---|---|---|---|---|---|---|
| A1 T0 | 9/16 | 408 | 71% (7) | 22.2 | 0.18 | 39 |
| **total** | 9/16 | 408 | 71% (7) | 22.2 | 0.18 | 39 |
