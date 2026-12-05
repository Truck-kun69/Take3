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
clock rate; 80% of the rate path's supply arrives as packs of 6-14 from a front, an alive floor adds a pack every 1.5 s while
under 40-85% of the cap, the cap is 240 + 40 per act (400 in Act V), and (R24) foes more than 160 outside the view at two
sweeps a second apart are moved to a spot just past the edge ahead of the hero. Final run: `run_matrix.sh t3 4 3`, 72 runs.

History (mid profile, median onscreen / cap, kills per run): the first attempt had no clamp and ran away (0.26, 7k to 1.5M kills,
hero level 77-157, 70 of 72 rows); R23 clamped the rate (0.04, 9.3k kills, level 38); R24 added the straggler recycle (0.03, 9.4k kills, level 39).

72 runs (45 mid, 27 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 7.5 | 0.03 | 71 | 9242 | 39 |
| A1 T1 | 3/3 | - | - | 12.9 | 0.04 | 66 | 9038 | 38 |
| A1 T2 | 3/3 | - | - | 9.4 | 0.07 | 62 | 8864 | 40 |
| A2 T0 | 3/3 | - | - | 10.8 | 0.02 | 74 | 9419 | 41 |
| A2 T1 | 3/3 | - | - | 28.5 | 0.02 | 85 | 9458 | 39 |
| A2 T2 | 3/3 | - | - | 24.3 | 0.04 | 32 | 9625 | 39 |
| A3 T0 | 3/3 | - | - | 8.8 | 0.03 | 130 | 8882 | 40 |
| A3 T1 | 3/3 | - | - | 25.7 | 0.03 | 179 | 9786 | 39 |
| A3 T2 | 3/3 | - | - | 22.5 | 0.04 | 49 | 9565 | 37 |
| A4 T0 | 3/3 | - | - | 30.0 | 0.01 | 275 | 9385 | 38 |
| A4 T1 | 3/3 | - | - | 15.9 | 0.10 | 76 | 9186 | 44 |
| A4 T2 | 3/3 | - | - | 42.0 | 0.04 | 157 | 8965 | 35 |
| A5 T0 | 3/3 | - | - | 13.3 | 0.03 | 169 | 9451 | 45 |
| A5 T1 | 3/3 | - | - | 45.2 | 0.03 | 85 | 9676 | 37 |
| A5 T2 | 2/3 | 208 | 0% (1) | 75.3 | 0.10 | 84 | 10017 | 40 |
| **total** | 44/45 | 208 | 0% (1) | 18.0 | 0.03 | 275 | 9419 | 39 |

#### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|
| A1 T0 | 0/3 | 357 | 67% (3) | - | 0.72 | 29 | 1524 | - |
| A1 T1 | 1/3 | 247 | 50% (2) | 118.5 | 0.30 | 128 | 4223 | 23 |
| A1 T2 | 0/3 | 190 | 0% (3) | - | 0.28 | - | 1239 | - |
| A2 T0 | 1/3 | 55 | 0% (2) | 17.9 | 0.05 | 144 | 169 | 36 |
| A2 T1 | 0/3 | 76 | 33% (3) | - | 0.00 | 104 | 158 | - |
| A2 T2 | 0/3 | 36 | 0% (3) | - | - | - | 29 | - |
| A3 T0 | 0/1 | 179 | 0% (1) | - | - | - | 862 | - |
| A3 T1 | 0/1 | 42 | 0% (1) | - | - | - | 30 | - |
| A3 T2 | 0/1 | 60 | 0% (1) | - | - | - | 48 | - |
| A4 T0 | 0/1 | 294 | 0% (1) | - | 0.40 | 0 | 2237 | - |
| A4 T1 | 0/1 | 40 | 0% (1) | - | - | - | 31 | - |
| A4 T2 | 0/1 | 37 | 0% (1) | - | - | - | 7 | - |
| A5 T0 | 1/1 | - | - | 28.1 | 0.02 | 125 | 9682 | 35 |
| A5 T1 | 0/1 | 19 | 0% (1) | - | - | - | 2 | - |
| A5 T2 | 0/1 | 20 | 0% (1) | - | - | - | 4 | - |
| **total** | 3/27 | 66 | 17% (24) | 28.1 | 0.23 | 144 | 158 | 35 |

Per act, mid profile, against the 0.11.8 baseline and the R23 run (onscreen / cap, worst onscreen_low_s, median kills, median
boss level, wins, median boss fight):

| act (mid, 3 torments x 3 seeds) | run | onscreen/cap | worst low s | kills | boss lvl | wins | boss fight s |
|---|---|---|---|---|---|---|---|
| A1 | 0.11.8 | 0.18 | 55 | 4406 | 31 | 9/9 | 12.7 |
| A1 | R23 | 0.04 | 253 | 9281 | 40 | 9/9 | 13.6 |
| A1 | R24 | 0.04 | 71 | 9038 | 39 | 9/9 | 9.4 |
| A2 | 0.11.8 | 0.18 | 19 | 4235 | 30 | 8/9 | 25.5 |
| A2 | R23 | 0.04 | 263 | 9443 | 38 | 9/9 | 18.5 |
| A2 | R24 | 0.04 | 85 | 9458 | 39 | 9/9 | 18.6 |
| A3 | 0.11.8 | 0.17 | 18 | 4513 | 30 | 8/9 | 38.1 |
| A3 | R23 | 0.03 | 256 | 9352 | 38 | 9/9 | 18.9 |
| A3 | R24 | 0.03 | 179 | 9359 | 39 | 9/9 | 18.6 |
| A4 | 0.11.8 | 0.15 | 42 | 4349 | 30 | 8/9 | 32.5 |
| A4 | R23 | 0.05 | 50 | 9269 | 38 | 8/9 | 33.8 |
| A4 | R24 | 0.04 | 275 | 9186 | 37 | 9/9 | 23.8 |
| A5 | 0.11.8 | 0.12 | 69 | 4341 | 29 | 8/9 | 45.9 |
| A5 | R23 | 0.04 | 266 | 9352 | 37 | 9/9 | 27.6 |
| A5 | R24 | 0.03 | 169 | 9662 | 40 | 8/9 | 37.0 |

Summary: the supply no longer runs away (kills 2.1x the baseline, every act within 3x; level 39 against 30) but the 60%
onscreen aim is not met: 0.03 against 0.17 at baseline. The straggler recycle did not move it. Probing a matrix run (Act V,
seed 9052) showed few foes alive at all (13-135 of a 400 cap) with almost none beyond the margin: the bot kills them as fast as
the clamped supply (about 2x the clock plus the floor packs) brings them in, so the cap and the stragglers do not bind.
Constants were not tuned (R22).

### First run, 16 seeds (fresh1)

A newcomer's first run: a fresh profile, Act I, Normal, seeds 0-15 (hero = seed % 4). Run
`tools/balance/run_fresh1.sh fresh1 4 16` and `python3 tools/balance/report.py build/balance/fresh1`. This is the
"new profile, Act I at Normal, within one win of 0.11.8" reference.

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s |
|---|---|---|---|---|---|---|
| A1 T0 | 9/16 | 408 | 71% (7) | 22.2 | 0.18 | 39 |
| **total** | 9/16 | 408 | 71% (7) | 22.2 | 0.18 | 39 |
