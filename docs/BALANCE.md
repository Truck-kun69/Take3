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
clock rate; packs of 6-14 carry 80% of the rate path's foes (a unit is a pack with probability 0.286, since a pack averages 10
foes), an alive floor adds a pack every 1.5 s while under 40-85% of the cap, the cap is 240 + 40 per act (400 in Act V) from
t = 120 (0.11.8's 190 + 25 per act before), and (R24) foes more than 160 outside the view at two sweeps a second apart are
moved to a spot just past the edge ahead of the hero. Final run: `run_matrix.sh t3 4 3`, 72 runs.

History (mid profile, median onscreen / cap, kills per run): the first attempt had no clamp and ran away (0.26, 7k to 1.5M kills,
hero level 77-157, 70 of 72 rows); R23 clamped the rate (0.04, 9.3k kills, level 38); R24 added the straggler recycle (0.03, 9.4k
kills, level 39); fix round 1 made packs carry 80% of the foes instead of 97.6% and kept the 0.11.8 cap before t = 120 (0.07, 9.5k kills, level 39).

72 runs (45 mid, 27 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 5.8 | 0.09 | 103 | 9459 | 44 |
| A1 T1 | 3/3 | - | - | 11.9 | 0.06 | 101 | 9812 | 39 |
| A1 T2 | 3/3 | - | - | 38.0 | 0.06 | 236 | 9430 | 39 |
| A2 T0 | 2/3 | 336 | 100% (1) | 10.9 | 0.09 | 33 | 9622 | 44 |
| A2 T1 | 3/3 | - | - | 16.5 | 0.06 | 256 | 9780 | 40 |
| A2 T2 | 3/3 | - | - | 14.2 | 0.02 | 258 | 9224 | 38 |
| A3 T0 | 3/3 | - | - | 9.5 | 0.05 | 49 | 9560 | 39 |
| A3 T1 | 3/3 | - | - | 32.5 | 0.06 | 271 | 9551 | 41 |
| A3 T2 | 3/3 | - | - | 35.5 | 0.07 | 254 | 9389 | 37 |
| A4 T0 | 3/3 | - | - | 7.9 | 0.06 | 39 | 9655 | 38 |
| A4 T1 | 3/3 | - | - | 29.5 | 0.26 | 62 | 8857 | 42 |
| A4 T2 | 3/3 | - | - | 51.1 | 0.12 | 20 | 9983 | 36 |
| A5 T0 | 3/3 | - | - | 27.4 | 0.07 | 71 | 9415 | 44 |
| A5 T1 | 3/3 | - | - | 35.1 | 0.17 | 18 | 8955 | 39 |
| A5 T2 | 3/3 | - | - | 26.3 | 0.09 | 128 | 9237 | 37 |
| **total** | 44/45 | 336 | 100% (1) | 21.9 | 0.07 | 271 | 9459 | 39 |

#### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|
| A1 T0 | 2/3 | 382 | 100% (1) | 12.1 | 0.11 | 116 | 6707 | 36 |
| A1 T1 | 0/3 | 397 | 67% (3) | - | 0.06 | 56 | 6485 | 35 |
| A1 T2 | 1/3 | 193 | 50% (2) | 35.9 | 0.08 | 63 | 5448 | 41 |
| A2 T0 | 1/3 | 55 | 0% (2) | 30.5 | 0.02 | 207 | 169 | 37 |
| A2 T1 | 1/3 | 53 | 0% (2) | 25.4 | 0.02 | 197 | 158 | 42 |
| A2 T2 | 0/3 | 36 | 0% (3) | - | - | - | 29 | - |
| A3 T0 | 0/1 | 203 | 0% (1) | - | 0.03 | - | 1367 | - |
| A3 T1 | 0/1 | 42 | 0% (1) | - | - | - | 30 | - |
| A3 T2 | 0/1 | 60 | 0% (1) | - | - | - | 48 | - |
| A4 T0 | 1/1 | - | - | 55.5 | 0.38 | 4 | 8598 | 33 |
| A4 T1 | 0/1 | 40 | 0% (1) | - | - | - | 31 | - |
| A4 T2 | 0/1 | 37 | 0% (1) | - | - | - | 7 | - |
| A5 T0 | 0/1 | 146 | 0% (1) | - | - | - | 501 | - |
| A5 T1 | 0/1 | 19 | 0% (1) | - | - | - | 2 | - |
| A5 T2 | 0/1 | 20 | 0% (1) | - | - | - | 4 | - |
| **total** | 6/27 | 43 | 19% (21) | 27.9 | 0.05 | 207 | 158 | 37 |

Per act, mid profile, against the 0.11.8 baseline and the previous run (onscreen / cap, worst onscreen_low_s, median kills,
median boss level, wins, median boss fight):

| act | run | onscreen/cap | worst low s | kills | boss lvl | wins | boss fight s |
|---|---|---|---|---|---|---|---|
| A1 | 0.11.8 | 0.18 | 55 | 4406 | 31 | 9/9 | 12.7 |
| A1 | R24 | 0.04 | 71 | 9038 | 39 | 9/9 | 9.4 |
| A1 | fix 1 | 0.06 | 236 | 9459 | 40 | 9/9 | 11.9 |
| A2 | 0.11.8 | 0.18 | 19 | 4235 | 30 | 8/9 | 25.5 |
| A2 | R24 | 0.04 | 85 | 9458 | 39 | 9/9 | 18.6 |
| A2 | fix 1 | 0.07 | 258 | 9622 | 39 | 8/9 | 15.3 |
| A3 | 0.11.8 | 0.17 | 18 | 4513 | 30 | 8/9 | 38.1 |
| A3 | R24 | 0.03 | 179 | 9359 | 39 | 9/9 | 18.6 |
| A3 | fix 1 | 0.06 | 271 | 9551 | 38 | 9/9 | 29.0 |
| A4 | 0.11.8 | 0.15 | 42 | 4349 | 30 | 8/9 | 32.5 |
| A4 | R24 | 0.04 | 275 | 9186 | 37 | 9/9 | 23.8 |
| A4 | fix 1 | 0.12 | 62 | 9655 | 37 | 9/9 | 29.5 |
| A5 | 0.11.8 | 0.12 | 69 | 4341 | 29 | 8/9 | 45.9 |
| A5 | R24 | 0.03 | 169 | 9662 | 40 | 8/9 | 37.0 |
| A5 | fix 1 | 0.08 | 128 | 9237 | 39 | 9/9 | 33.2 |

Summary: kills per run are 2.2x the baseline (every act within 3x) and the hero is level 39 at the Tyrant against 30. Median
onscreen / cap is 0.07 against 0.17 at baseline: the 60% aim is not met. Few foes are alive at once (the bot kills them within a
second or two of arriving, supply is about 2x the clock), so the cap does not bind. Constants were not tuned (R22).

## Task 4: threats

From `World.threat_t()` (320 s in Act I, 300 s otherwise) newly supplied foes take roles by act (Content.THREATS): Wardens
(elite brutes, ward 120, x0.3 damage taken; 2 alive, one per 40 s) and Hunter packs (7 runners, one per 35 s) from Act I,
Mortars (4) from Act II, Firebrands (3) from Act III, the closing seal from Act IV (Director: the first at threat_t + 20-40 s,
then every 45-60 s, never in a Peak, none once the act boss is up; 1 s arm, 6 s shrink 340 -> 80, then a 1 s slam of the whole
disc; the gap stays clear from 20 out). Seal and burning-line bites give no i-frames. Values are the brief's and the rulings'
(R29-R31), not tuned. The bot (tests/bot.gd) leaves an armed seal through its gap and steps off a Firebrand's line on its own
side. Report columns add `median near / cap` (R25): live foes within the view radius, sampled with onscreen.
Run: `run_matrix.sh t4 4 3`, 72 runs (after the R29-R31 seal fix).

72 runs (45 mid, 27 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 5.2 | 0.12 | 0.19 | 85 | 9652 | 45 |
| A1 T1 | 3/3 | - | - | 13.5 | 0.05 | 0.11 | 45 | 9139 | 39 |
| A1 T2 | 3/3 | - | - | 19.0 | 0.06 | 0.19 | 114 | 8917 | 39 |
| A2 T0 | 3/3 | - | - | 14.7 | 0.09 | 0.16 | 37 | 9326 | 39 |
| A2 T1 | 3/3 | - | - | 16.9 | 0.06 | 0.11 | 255 | 9940 | 38 |
| A2 T2 | 3/3 | - | - | 17.8 | 0.01 | 0.04 | 273 | 9607 | 39 |
| A3 T0 | 3/3 | - | - | 12.1 | 0.06 | 0.10 | 67 | 9184 | 39 |
| A3 T1 | 3/3 | - | - | 20.6 | 0.07 | 0.12 | 96 | 9751 | 39 |
| A3 T2 | 3/3 | - | - | 37.5 | 0.07 | 0.13 | 54 | 9810 | 37 |
| A4 T0 | 3/3 | - | - | 45.4 | 0.06 | 0.09 | 53 | 9499 | 39 |
| A4 T1 | 3/3 | - | - | 27.5 | 0.19 | 0.28 | 68 | 9637 | 42 |
| A4 T2 | 3/3 | - | - | 63.8 | 0.10 | 0.17 | 32 | 9834 | 37 |
| A5 T0 | 3/3 | - | - | 29.2 | 0.06 | 0.12 | 30 | 9389 | 44 |
| A5 T1 | 3/3 | - | - | 33.4 | 0.22 | 0.36 | 31 | 9570 | 38 |
| A5 T2 | 3/3 | - | - | 37.8 | 0.07 | 0.13 | 42 | 9980 | 37 |
| **total** | 45/45 | - | - | 20.6 | 0.07 | 0.13 | 273 | 9467 | 39 |

#### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 2/3 | 403 | 100% (1) | 9.6 | 0.09 | 0.16 | 254 | 6900 | 37 |
| A1 T1 | 1/3 | 190 | 50% (2) | 31.0 | 0.06 | 0.12 | 39 | 4944 | 37 |
| A1 T2 | 0/3 | 338 | 67% (3) | - | 0.07 | 0.14 | 136 | 4953 | 40 |
| A2 T0 | 1/3 | 55 | 0% (2) | 16.9 | 0.02 | 0.06 | 132 | 169 | 37 |
| A2 T1 | 1/3 | 53 | 0% (2) | 15.3 | 0.01 | 0.05 | 260 | 158 | 44 |
| A2 T2 | 0/3 | 36 | 0% (3) | - | - | - | - | 29 | - |
| A3 T0 | 0/1 | 203 | 0% (1) | - | 0.03 | 0.07 | - | 1367 | - |
| A3 T1 | 0/1 | 42 | 0% (1) | - | - | - | - | 30 | - |
| A3 T2 | 0/1 | 60 | 0% (1) | - | - | - | - | 48 | - |
| A4 T0 | 1/1 | - | - | 48.6 | 0.36 | 0.51 | 4 | 9168 | 34 |
| A4 T1 | 0/1 | 40 | 0% (1) | - | - | - | - | 31 | - |
| A4 T2 | 0/1 | 37 | 0% (1) | - | - | - | - | 7 | - |
| A5 T0 | 0/1 | 146 | 0% (1) | - | - | - | - | 501 | - |
| A5 T1 | 0/1 | 19 | 0% (1) | - | - | - | - | 2 | - |
| A5 T2 | 0/1 | 20 | 0% (1) | - | - | - | - | 4 | - |
| **total** | 6/27 | 43 | 19% (21) | 16.1 | 0.06 | 0.10 | 260 | 158 | 37 |

Against Task 3: mid wins 45/45 (44/45), deaths after 300 s 0 (1); fresh wins 6/27 (6/27), deaths after 300 s 19% of 21 (19% of
21), so deaths did not move after 300 s, and no death in either profile was by a threat. Per mid run (median) the threats that
acted: 5-6 Wardens, 6-7 Hunter packs, 17-37 Mortar volleys (Act II on), 5-18 burning lines (Act III on), 3 seals (Act IV-V);
median damage taken 1449 (1514), median lowest life 79% (79%). The bot kills most role foes within seconds of their arrival
(about 200-260 spitters took the Mortar role per mid run). Against this task's first run (before R29-R31: the seal from
threat_t and through the boss fight, no slam, i-frames on its bites), Acts I-III are identical and Act IV-V mid boss fights
moved (A4 T0 30.1 -> 45.4 s, A4 T2 58.5 -> 63.8 s, A5 T2 80.3 -> 37.8 s).

## Task 5: Lockdowns

Twice an act, at 270 s and 390 s (Act I once, at 390 s: `World.lockdown_times()`), in campaign, the Daily Rift and atlas
only, a ring is sealed on the hero (r = 0.8 x the visible polygon's short half extent, at least 260) for three waves (18;
22 + a Warden; 26 + a mini-champion, an elite brute with life x6), drawn as 24 shard crystals over a harmless ring
telegraph, with a HUD line "Lockdown 2/3 · 41 s". Crossing r - 10 puts the hero back and stings 4% of max life (once a
0.5 s, never in a dodge roll). Breaking it drops a chest (RARE; Acts III-V LEGENDARY one time in four) and fills every
flask; after 75 s of sim time the seal fades with no chest. While one runs and for 6 s after one is broken
(`World.spawner_paused()`, R8/R14/R32) the normal spawner, Hunter packs and new seals wait; the act boss does not, and
ends both (R35). One is put off 10 s while a Rift Champion lives, a seal closes, or the Whisperer or a Rift Gate is open,
but never past 405 s, its last start (R33, R36, R38): there it starts whatever holds it. A live champion stays (it is no
wave foe), a closing seal is cancelled, and an open Whisperer or Rift Gate outside the ring is moved inside, by the waves'
inward walk onto walkable ground at least 60 from the hero, with the life it had left (one inside stays put). Only one due
behind another that ran past 405 s, or still to come when the boss is up, is dropped; the boss ends a running one without
a banner of its own. While one runs and through its calm no Director event, Rift Gate or Whisperer opens; after it they
come 3, 6 and 9 s on (R37). Values are the brief's and the rulings', not tuned. The bot (tests/bot.gd) keeps inside
r - 40 during one (R34: without that rule the first t5 run's mid bot took 563 ring stings, 98 in one A4 T2 run; with it,
14, at most 3 in a run). Report columns add the Lockdown table per act (`lockdown` in each row; R38 replaced the
"of them, Whisperer/Gate" drop column with the count moved in).
Run: `run_matrix.sh t5 4 3`, 72 runs (after R36, R37 and R38).

72 runs (45 mid, 27 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 7.0 | 0.09 | 0.15 | 85 | 9422 | 44 |
| A1 T1 | 3/3 | - | - | 10.3 | 0.05 | 0.10 | 54 | 8711 | 38 |
| A1 T2 | 2/3 | 451 | 100% (1) | 18.2 | 0.05 | 0.16 | 152 | 7614 | 41 |
| A2 T0 | 2/3 | 307 | 100% (1) | 10.5 | 0.09 | 0.17 | 42 | 7754 | 41 |
| A2 T1 | 3/3 | - | - | 19.1 | 0.04 | 0.07 | 208 | 7472 | 36 |
| A2 T2 | 3/3 | - | - | 18.9 | 0.01 | 0.04 | 229 | 5324 | 33 |
| A3 T0 | 3/3 | - | - | 11.6 | 0.05 | 0.10 | 54 | 8133 | 36 |
| A3 T1 | 3/3 | - | - | 30.1 | 0.04 | 0.07 | 143 | 6740 | 37 |
| A3 T2 | 2/3 | 345 | 100% (1) | 20.2 | 0.04 | 0.07 | 139 | 6156 | 33 |
| A4 T0 | 2/3 | 444 | 100% (1) | 28.1 | 0.06 | 0.08 | 108 | 7701 | 36 |
| A4 T1 | 2/3 | 466 | 100% (1) | 45.7 | 0.16 | 0.24 | 84 | 5742 | 35 |
| A4 T2 | 3/3 | - | - | 44.2 | 0.06 | 0.11 | 95 | 5179 | 30 |
| A5 T0 | 2/3 | 454 | 100% (1) | 34.5 | 0.05 | 0.07 | 75 | 5922 | 36 |
| A5 T1 | 3/3 | - | - | 53.7 | 0.12 | 0.19 | 87 | 4950 | 32 |
| A5 T2 | 3/3 | - | - | 82.6 | 0.05 | 0.08 | 82 | 6014 | 31 |
| **total** | 39/45 | 447 | 100% (6) | 21.3 | 0.05 | 0.10 | 229 | 6731 | 36 |

Lockdowns, mid (all tiers):

| act | runs | started | cleared | timed out | dropped | Whisperer/Gate moved in (R38) | deaths in one | stings | most stings in a run |
|---|---|---|---|---|---|---|---|---|---|
| A1 | 9 | 9 | 8 | 0 | 0 | 0 | 1 | 1 | 1 |
| A2 | 9 | 17 | 13 | 3 | 0 | 2 | 1 | 20 | 10 |
| A3 | 9 | 16 | 14 | 1 | 1 | 3 | 1 | 1 | 1 |
| A4 | 9 | 17 | 7 | 8 | 1 | 1 | 2 | 8 | 4 |
| A5 | 9 | 18 | 7 | 10 | 0 | 0 | 1 | 28 | 14 |
| **total** | 45 | 77 | 49 | 22 | 2 | 6 | 6 | 58 | 14 |

#### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 1/3 | 430 | 100% (2) | 4.4 | 0.09 | 0.16 | 150 | 6900 | 36 |
| A1 T1 | 1/3 | 190 | 50% (2) | 30.0 | 0.06 | 0.12 | 40 | 4944 | 36 |
| A1 T2 | 1/3 | 183 | 50% (2) | 36.1 | 0.07 | 0.13 | 63 | 4953 | 40 |
| A2 T0 | 1/3 | 55 | 0% (2) | 19.3 | 0.02 | 0.06 | 131 | 169 | 33 |
| A2 T1 | 1/3 | 53 | 0% (2) | 11.1 | 0.02 | 0.05 | 106 | 158 | 43 |
| A2 T2 | 0/3 | 36 | 0% (3) | - | - | - | - | 29 | - |
| A3 T0 | 0/1 | 203 | 0% (1) | - | 0.03 | 0.07 | - | 1367 | - |
| A3 T1 | 0/1 | 42 | 0% (1) | - | - | - | - | 30 | - |
| A3 T2 | 0/1 | 60 | 0% (1) | - | - | - | - | 48 | - |
| A4 T0 | 1/1 | - | - | 89.4 | 0.19 | 0.28 | 55 | 5454 | 27 |
| A4 T1 | 0/1 | 40 | 0% (1) | - | - | - | - | 31 | - |
| A4 T2 | 0/1 | 37 | 0% (1) | - | - | - | - | 7 | - |
| A5 T0 | 0/1 | 146 | 0% (1) | - | - | - | - | 501 | - |
| A5 T1 | 0/1 | 19 | 0% (1) | - | - | - | - | 2 | - |
| A5 T2 | 0/1 | 20 | 0% (1) | - | - | - | - | 4 | - |
| **total** | 6/27 | 43 | 19% (21) | 24.6 | 0.06 | 0.10 | 150 | 158 | 36 |

Lockdowns, fresh (all tiers):

| act | runs | started | cleared | timed out | dropped | Whisperer/Gate moved in (R38) | deaths in one | stings | most stings in a run |
|---|---|---|---|---|---|---|---|---|---|
| A1 | 9 | 4 | 4 | 0 | 0 | 0 | 0 | 5 | 4 |
| A2 | 9 | 4 | 4 | 0 | 0 | 0 | 0 | 2 | 2 |
| A3 | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| A4 | 3 | 2 | 1 | 1 | 0 | 0 | 0 | 6 | 6 |
| A5 | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| **total** | 27 | 10 | 9 | 1 | 0 | 0 | 0 | 13 | 6 |

Against Task 4: mid wins 39/45 (45/45), all six deaths inside a Lockdown (A2 T0 at 307 s, A3 T2 at 345 s, A4 T0 at
444 s, A1 T2 at 451 s, A5 T0 at 454 s, A4 T1 at 466 s; three to a projectile, three to a Shardhulk); fresh wins 6/27
(6/27), deaths after 300 s 19% of 21 (19% of 21). Median mid kills 6731 (9467: the spawner rests through each Lockdown and
its calm), damage taken 1846 (1449), lowest life 71% (79%), boss level 36 (39). Of 79 mid Lockdowns that fell due, 77
started (49 broken, 22 timed out, 6 deaths) and 2 were dropped, each due behind another that ran past 405 s (A3 T0, A4
T1); 41 of 45 mid runs had every Lockdown of the act. At 405 s 8 started that R36 dropped for an open Whisperer or Rift
Gate: in 6 the gate or Whisperer stood outside the ring and was moved in (R38); in the other 2 (both Act I) it was
already inside (a gate opens 230 from the hero, the Whisperer 200, the ring is at least 260).

Earlier runs of this matrix, same seeds: under R33/R35 (dropped once put off past 405 s, nearly always for a Rift
Champion the bot does not chase) 42 started and 36 were dropped, Act I's in 5 of 9 runs; mid wins 42/45, kills 8507.
Under R36 before R37, 73 started (43 broken, 27 timed out, 3 deaths) and 5 were dropped; mid wins 42/45, kills 6987,
damage taken 1786, boss level 35. R37 moved every Director roll that fell inside a Lockdown, so runs diverged from the
first one on: three mid runs that won died inside a late Lockdown (451-466 s), two fresh runs that lost won and one that
won died. Under R37 before R38, 69 started (42 broken, 21 timed out, 6 deaths) and 10 were dropped, 9 of them for an
open Whisperer or Rift Gate at 405 s; mid kills 7531. R38 changes only the 8 mid runs that had such a drop: each now
has one more Lockdown (one more Act III timeout among them), all 8 still win, and the other 64 runs end exactly as before.

A newcomer's first run (`run_fresh1.sh t5f1 4 16`, after R38): 12/16 wins (0.11.8: 9/16), median death 171 s, deaths
after 300 s 25% of 4; 13 Lockdowns started and all 13 were broken, none dropped and none died in one (under R37 before
R38: 11 started, 2 dropped for an open Whisperer or Rift Gate; here both start with it already inside the ring).

## Task 6: executions and Fury

An elite or champion (never a boss flag, `Swarm.BOSSES`, R39) under 20% of its life staggers (`Swarm.F_STAGGER`, set and
cleared in the foe step from its life, whatever its shield, ward or freeze); the hero within 60 + its radius executes it:
it dies through the reap and `_on_kill`, drops 3-5 health orbs (5% of max life each), charges the ultimate 8 and Fury
15. Every kill adds 100/150 Fury; full (R15: within 1e-4 of 100), Berserk runs 10 s (x1.5 damage, x1.2 move speed, 3%
life leech, a red screen edge under the telegraphs) and Fury returns to 0, with none gained in Berserk; Fury drains 10 a
second once the combo lapses. Every mode. Values are the brief's, not tuned. The bot (tests/bot.gd) is unchanged: it
executes on its own (R40): a staggered elite keeps walking at the hero, into reach. Report columns add the
Executions and Fury table per act (`executions`, `berserks`, `berserk_s` in each row).
Run: `run_matrix.sh t6 4 3`, 72 runs.

72 runs (45 mid, 27 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 3/3 | - | - | 5.7 | 0.05 | 0.09 | 250 | 8930 | 39 |
| A1 T1 | 3/3 | - | - | 9.1 | 0.03 | 0.07 | 202 | 8779 | 39 |
| A1 T2 | 3/3 | - | - | 17.5 | 0.12 | 0.18 | 62 | 8429 | 38 |
| A2 T0 | 2/3 | 470 | 100% (1) | 8.9 | 0.14 | 0.20 | 73 | 5840 | 36 |
| A2 T1 | 2/3 | 255 | 0% (1) | 19.2 | 0.05 | 0.11 | 91 | 7627 | 37 |
| A2 T2 | 3/3 | - | - | 12.9 | 0.02 | 0.06 | 180 | 5914 | 36 |
| A3 T0 | 3/3 | - | - | 13.1 | 0.05 | 0.08 | 68 | 6994 | 36 |
| A3 T1 | 3/3 | - | - | 29.9 | 0.03 | 0.06 | 94 | 5602 | 31 |
| A3 T2 | 2/3 | 433 | 100% (1) | 37.9 | 0.04 | 0.06 | 93 | 5726 | 33 |
| A4 T0 | 3/3 | - | - | 13.9 | 0.03 | 0.06 | 84 | 7444 | 35 |
| A4 T1 | 2/3 | 315 | 100% (1) | 34.1 | 0.03 | 0.06 | 90 | 6995 | 40 |
| A4 T2 | 3/3 | - | - | 33.5 | 0.06 | 0.10 | 77 | 5886 | 31 |
| A5 T0 | 3/3 | - | - | 38.1 | 0.08 | 0.11 | 100 | 5681 | 35 |
| A5 T1 | 2/3 | 451 | 100% (1) | 87.4 | 0.03 | 0.07 | 254 | 6289 | 34 |
| A5 T2 | 2/3 | 475 | 100% (1) | 88.5 | 0.05 | 0.09 | 80 | 5874 | 31 |
| **total** | 39/45 | 442 | 83% (6) | 22.4 | 0.05 | 0.09 | 254 | 6616 | 36 |

Executions and Fury, mid (all tiers):

| act | runs | executions | median a run | runs with one | Berserks | median a run | runs with one | Berserk s | share of time in Berserk |
|---|---|---|---|---|---|---|---|---|---|
| A1 | 9 | 47 | 4.0 | 78% | 189 | 23.0 | 100% | 1874 | 41.9% |
| A2 | 9 | 43 | 5.0 | 89% | 151 | 18.0 | 100% | 1503 | 35.7% |
| A3 | 9 | 55 | 6.0 | 89% | 166 | 16.0 | 100% | 1650 | 36.6% |
| A4 | 9 | 82 | 7.0 | 78% | 159 | 20.0 | 100% | 1565 | 34.5% |
| A5 | 9 | 81 | 10.0 | 100% | 159 | 17.0 | 100% | 1575 | 32.9% |
| **total** | 45 | 308 | 5.0 | 87% | 824 | 19.0 | 100% | 8166 | 36.3% |

#### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 2/3 | 276 | 0% (1) | 17.5 | 0.17 | 0.29 | 45 | 7365 | 37 |
| A1 T1 | 1/3 | 202 | 50% (2) | 19.0 | 0.06 | 0.11 | 116 | 5589 | 34 |
| A1 T2 | 0/3 | 443 | 67% (3) | - | 0.06 | 0.12 | 86 | 6802 | 34 |
| A2 T0 | 1/3 | 175 | 50% (2) | 18.9 | 0.06 | 0.12 | 228 | 3692 | 36 |
| A2 T1 | 1/3 | 53 | 0% (2) | 57.3 | 0.07 | 0.13 | 99 | 158 | 30 |
| A2 T2 | 0/3 | 36 | 0% (3) | - | - | - | - | 29 | - |
| A3 T0 | 1/1 | - | - | 14.6 | 0.06 | 0.11 | 62 | 5804 | 30 |
| A3 T1 | 0/1 | 42 | 0% (1) | - | - | - | - | 30 | - |
| A3 T2 | 0/1 | 60 | 0% (1) | - | - | - | - | 48 | - |
| A4 T0 | 0/1 | 430 | 100% (1) | - | 0.10 | 0.16 | 33 | 5426 | - |
| A4 T1 | 0/1 | 40 | 0% (1) | - | - | - | - | 31 | - |
| A4 T2 | 0/1 | 37 | 0% (1) | - | - | - | - | 7 | - |
| A5 T0 | 0/1 | 322 | 100% (1) | - | 0.24 | 0.34 | 43 | 2961 | - |
| A5 T1 | 0/1 | 19 | 0% (1) | - | - | - | - | 2 | - |
| A5 T2 | 0/1 | 20 | 0% (1) | - | - | - | - | 4 | - |
| **total** | 6/27 | 43 | 29% (21) | 18.8 | 0.08 | 0.15 | 228 | 158 | 34 |

Executions and Fury, fresh (all tiers):

| act | runs | executions | median a run | runs with one | Berserks | median a run | runs with one | Berserk s | share of time in Berserk |
|---|---|---|---|---|---|---|---|---|---|
| A1 | 9 | 28 | 3.0 | 78% | 118 | 18.0 | 78% | 1177 | 37.4% |
| A2 | 9 | 30 | 0.0 | 33% | 57 | 0.0 | 33% | 566 | 34.5% |
| A3 | 3 | 7 | 0.0 | 33% | 16 | 0.0 | 33% | 160 | 26.6% |
| A4 | 3 | 15 | 0.0 | 33% | 14 | 0.0 | 33% | 140 | 27.6% |
| A5 | 3 | 0 | 0.0 | 0% | 10 | 0.0 | 33% | 100 | 27.7% |
| **total** | 27 | 80 | 0.0 | 44% | 215 | 0.0 | 48% | 2142 | 34.2% |

Against Task 5: mid wins 39/45 (39/45) and fresh 6/27 (6/27); median mid kills 6616 (6731), damage taken 1354 (1846),
lowest life 70% (71%), boss level 36 (36); the mid bot spent 36% of its time in Berserk (8166 of 22504 s, a median 19
Berserks a run) and executed 308 elites (a median 5 a run, in 87% of runs).

### First run, 16 seeds (fresh1)

A newcomer's first run: a fresh profile, Act I, Normal, seeds 0-15 (hero = seed % 4). Run
`tools/balance/run_fresh1.sh fresh1 4 16` and `python3 tools/balance/report.py build/balance/fresh1`. This is the
"new profile, Act I at Normal, within one win of 0.11.8" reference.

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | worst onscreen_low_s |
|---|---|---|---|---|---|---|
| A1 T0 | 9/16 | 408 | 71% (7) | 22.2 | 0.18 | 39 |
| **total** | 9/16 | 408 | 71% (7) | 22.2 | 0.18 | 39 |

## Task 8: tuning to the success measures

Three rounds, one constant group at a time, each rerun on mid A1 T0, A3 T0, A5 T0, A5 T2 and fresh A1 T0 (4 seeds); the
log with every before/after number is `.superpowers/sdd/2026-12-05-midgame-intensity/task-8-report.md`. Start:
`run_matrix.sh t8 4 4` (93 runs; seeds 0-2 reproduce t6 exactly). End: `run_matrix.sh t8_final 4 4` and
`run_fresh1.sh t8_finalf1 4 16`. Round 4 (R51, R52; at the end of this section) supersedes the final matrix and the
measures table below.

Report column added: `median onscreen / cap from 120 s`. bal_sim's `foe_cap` is `w.foe_cap()` at t = 0, which World keeps
at 0.11.8's 190 + 25 x act until PACK_T; R49's cap is the one from PACK_T on, 240 + 40 x act, now written as
`foe_cap_late` (the first onscreen sample). The R49 measure reads the new column; the old one is kept for comparison.

What changed (kept):

| group | constant | before | after | why |
|---|---|---|---|---|
| XP (R25/R50) | `World.SUPPLY_XP` (new) | 1.0 | 0.4 | a foe of the supply from PACK_T (not the pinnacle) carries 0.4 of its experience: boss level 36 -> 31 (0.11.8: 30) |
| supply | `World.PACK_GAP` | 1.5 | 0.75 (round 4: 1.5 again) | the alive floor rarely reached its target; `SUPPLY_MAX` 3 was tried and put back (kills 14k+, over R23's 3x) |
| Fury (R46) | `World.FURY_REST` (new; removed in 0.12.1) | - | 30 s | no Fury for 30 s after a Berserk ends: Berserk 37.7% of mid time -> 17.7% |
| Fury (R46) | Berserk's mods | x1.5 damage, 3% leech | x1.3 damage, 1% leech | mid damage taken A3 +75%, A5 +60% in its round; 10 s and x1.2 speed kept |
| Lockdown | `Lockdown.WAVES` | 18 / 22 / 26 | 54 / 66 / 78 | each wave died in about 5 s, so the sealed arena was the emptiest stretch of the act |
| Lockdown | `Lockdown.MINI_HP` | 6 | 2 | x6 gave the mini-champion up to 65k life in Act V, chewed alone for 15-60 s |
| threats | `WARDEN_MAX` / `WARDEN_GAP` | 2 / 40 s | 3 / 25 s | Task 4's values left the bot unhurt |
| threats | `MORTAR_MAX` / `MORTAR_GAP` | 4 / 4.5 s | 6 / 3 s | |
| threats | `MORTAR_SHELLS` / `MORTAR_K` | 3 / x1.6 | 5 / x3 | A5 damage taken +40% in its round |
| threats | `HUNTER_N` / `HUNTER_EVERY` | 7 / 35 s | 9 / 25 s | |
| threats | `FIREBRAND_MAX`, `SEAL_PCT` | 3, 12%/s | 5, 18%/s | |
| hp_mult | late clock term (long acts) | 1 + 2.2 (t/480)^2 | 1 + 10 (t/480)^3.5 | late foes and the Tyrant live longer: x1.08 at 2:00 (0.11.8: x1.14), equal at 3:00, x2.9 at 5:00 (x1.9), x11 at the boss (x3.2) |

Tried and put back: `SUPPLY_MAX` 3 (kills over R23's bound, density barely moved), `STAGGER_FRAC` 0.1 (fewer
executions, no measure moved). `DEMAND_K` was left: the rate path sits on the `SUPPLY_MAX` clamp nearly all the time after
~200 s, so the demand term does not bind.

### Final matrix: `run_matrix.sh t8_final 4 4` (93 runs: 60 mid, 33 fresh)

#### Profile: mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 4/4 | - | - | 30.1 | 0.08 | 0.07 | 0.17 | 76 | 10627 | 32 |
| A1 T1 | 3/4 | 153 | 0% (1) | 52.6 | 0.09 | 0.07 | 0.17 | 51 | 10858 | 31 |
| A1 T2 | 4/4 | - | - | 63.6 | 0.19 | 0.15 | 0.32 | 103 | 10278 | 32 |
| A2 T0 | 4/4 | - | - | 45.9 | 0.07 | 0.06 | 0.13 | 118 | 10388 | 34 |
| A2 T1 | 4/4 | - | - | 55.9 | 0.06 | 0.05 | 0.12 | 122 | 10298 | 32 |
| A2 T2 | 4/4 | - | - | 128.1 | 0.18 | 0.13 | 0.28 | 80 | 9604 | 28 |
| A3 T0 | 4/4 | - | - | 71.7 | 0.05 | 0.04 | 0.09 | 89 | 11097 | 34 |
| A3 T1 | 4/4 | - | - | 125.7 | 0.07 | 0.05 | 0.12 | 77 | 11441 | 31 |
| A3 T2 | 4/4 | - | - | 133.4 | 0.17 | 0.13 | 0.27 | 53 | 10839 | 30 |
| A4 T0 | 4/4 | - | - | 84.0 | 0.07 | 0.05 | 0.13 | 165 | 10120 | 30 |
| A4 T1 | 3/4 | 198 | 0% (1) | 144.5 | 0.07 | 0.05 | 0.12 | 79 | 10186 | 31 |
| A4 T2 | 4/4 | - | - | 136.9 | 0.10 | 0.07 | 0.18 | 82 | 9356 | 29 |
| A5 T0 | 4/4 | - | - | 126.9 | 0.08 | 0.06 | 0.14 | 130 | 10278 | 30 |
| A5 T1 | 3/4 | 451 | 100% (1) | 141.7 | 0.07 | 0.05 | 0.11 | 76 | 9554 | 31 |
| A5 T2 | 3/4 | 455 | 100% (1) | 205.0 | 0.11 | 0.08 | 0.18 | 57 | 8500 | 28 |
| **total** | 56/60 | 324 | 50% (4) | 93.2 | 0.09 | 0.07 | 0.16 | 165 | 10381 | 31 |

Lockdowns, mid (all tiers):

| act | runs | started | cleared | timed out | dropped | Whisperer/Gate moved in (R38) | deaths in one | stings | most stings in a run |
|---|---|---|---|---|---|---|---|---|---|
| A1 | 12 | 11 | 9 | 2 | 0 | 0 | 0 | 1 | 1 |
| A2 | 12 | 24 | 20 | 4 | 0 | 0 | 0 | 13 | 4 |
| A3 | 12 | 22 | 15 | 7 | 2 | 1 | 0 | 8 | 4 |
| A4 | 12 | 21 | 14 | 7 | 1 | 0 | 0 | 13 | 7 |
| A5 | 12 | 24 | 12 | 10 | 0 | 2 | 2 | 22 | 9 |
| **total** | 60 | 102 | 70 | 30 | 3 | 3 | 2 | 57 | 9 |

Executions and Fury, mid (all tiers):

| act | runs | executions | median a run | runs with one | Berserks | median a run | runs with one | Berserk s | share of time in Berserk |
|---|---|---|---|---|---|---|---|---|---|
| A1 | 12 | 96 | 5.5 | 92% | 112 | 10.0 | 100% | 1115 | 18.2% |
| A2 | 12 | 123 | 9.0 | 92% | 122 | 10.0 | 100% | 1207 | 18.0% |
| A3 | 12 | 186 | 14.5 | 100% | 132 | 11.0 | 100% | 1312 | 18.1% |
| A4 | 12 | 135 | 7.0 | 100% | 117 | 10.5 | 100% | 1169 | 17.0% |
| A5 | 12 | 207 | 12.0 | 100% | 126 | 10.5 | 100% | 1254 | 17.1% |
| **total** | 60 | 747 | 9.0 | 97% | 609 | 10.0 | 100% | 6056 | 17.7% |

#### Profile: fresh

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 2/4 | 438 | 100% (2) | 46.1 | 0.18 | 0.14 | 0.28 | 59 | 9610 | 30 |
| A1 T1 | 1/4 | 73 | 33% (3) | 123.1 | 0.12 | 0.09 | 0.23 | 64 | 3556 | 23 |
| A1 T2 | 1/4 | 38 | 0% (3) | 156.6 | 0.33 | 0.26 | 0.47 | 62 | 94 | 31 |
| A2 T0 | 1/4 | 94 | 33% (3) | 79.0 | 0.38 | 0.29 | 0.76 | 35 | 1018 | 28 |
| A2 T1 | 0/4 | 61 | 25% (4) | - | 0.08 | 0.06 | 0.14 | 44 | 81 | 33 |
| A2 T2 | 0/4 | 33 | 0% (4) | - | - | - | - | - | 16 | - |
| A3 T0 | 0/1 | 463 | 100% (1) | - | 0.11 | 0.08 | 0.22 | 53 | 6997 | - |
| A3 T1 | 0/1 | 46 | 0% (1) | - | - | - | - | - | 35 | - |
| A3 T2 | 0/1 | 60 | 0% (1) | - | - | - | - | - | 39 | - |
| A4 T0 | 0/1 | 68 | 0% (1) | - | - | - | - | - | 106 | - |
| A4 T1 | 0/1 | 41 | 0% (1) | - | - | - | - | - | 32 | - |
| A4 T2 | 0/1 | 37 | 0% (1) | - | - | - | - | - | 7 | - |
| A5 T0 | 0/1 | 114 | 0% (1) | - | - | - | - | - | 267 | - |
| A5 T1 | 0/1 | 19 | 0% (1) | - | - | - | - | - | 2 | - |
| A5 T2 | 0/1 | 20 | 0% (1) | - | - | - | - | - | 4 | - |
| **total** | 5/33 | 53 | 21% (28) | 79.0 | 0.15 | 0.11 | 0.26 | 64 | 108 | 30 |

A newcomer's first run, `run_fresh1.sh t8_finalf1 4 16`:

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | worst onscreen_low_s |
|---|---|---|---|---|---|---|---|
| A1 T0 | 9/16 | 156 | 29% (7) | 54.0 | 0.09 | 0.07 | 88 |

Deaths at 67, 70, 129, 156, 278, 336 and 453 s (0.11.8: 194-510 s, none before 2:00; Task 5's t5f1 also had two
before 2:00).

### Against the success measures

| measure | target | t8 (start) | t8_final | met |
|---|---|---|---|---|
| on screen from minute 3, median / cap (R49: cap from 120 s) | >= 0.60 | 0.03 | 0.07 | no |
| never under 25 for more than 3 s after minute 4 (worst onscreen_low_s) | <= 3 s | 262 s | 165 s | no |
| mid Act I Normal wins | >= 85% | 4/4 | 4/4 (all tiers 11/12) | yes |
| mid Act III Normal wins | ~70% | 4/4 | 4/4 (all tiers 12/12) | no |
| mid Act V Normal wins | 50-65% | 4/4 | 4/4 (all tiers 10/12) | no |
| mid Act V Torment II wins | <= 35% | 3/4 | 3/4 | no |
| mid deaths after 5:00 | most | 83% of 6 | 50% of 4 | no (half) |
| new profile Act I (fresh1) | 8-10 of 16 | - | 9/16 | yes |
| boss fight median | >= 45 s | 20.3 s | 93.2 s | yes |
| R23: kills per run within 3x the baseline (13.2k) | <= 13.2k | 7218 | 10381 | yes |
| R50: hero level at the boss not above 0.11.8 (30) by supply | ~30 | 36 | 31 | yes |

Why the rest are not met:

- **On screen (0.07 against 0.60; worst gap 165 s against 3 s).** On screen = supply x how long a foe lives on screen, and
  the bot kills a foe within about a second of its arrival (scratch time series: 20-25 supplied a second, about 20 on
  screen). 60% of the cap is 168-240 foes against a median 19 now, about ten times the supply at that lifetime, and R23's
  bound (13.2k kills a run, 3x 0.11.8) leaves room for about 1.3 times today's 10.4k. This task's changes doubled the
  median count (9 -> 19 foes) and moved boss fights past their target, but the screen empties in every Lockdown's calm, every Relax and wave
  3's mini-champion fight (spawner paused), and the ranged kits reach 460 against the visible area's short half-extent of
  314, so foes from the short sides die before they are on screen. A full screen needs a mechanism the levers do not
  have (foes that hold off the hero, or supply that is not killed on arrival); none was built.
- **Mid win rates (A3, A5, A5 T2 near 100%).** Every lever moved damage taken (mid median 1330 -> 2547) but not wins: the
  mid profile (items with life, regeneration and flask affixes, all 33 passives including the keystones) and the bot's
  perfect telegraph dodging keep its lowest life over a run at a median 72% (lowest of any won run 28%). A scratch A5 T2
  run sat at 97-100% life in every 5 s sample of 688 s. Wins would fall only with several times the damage, and foe
  damage is not one of the levers (R25: only hp_mult's clock terms, never a foe-life term from player damage); the bot's
  play is fixed (R47).
- **Deaths after 5:00 (2 of 4).** The two early mid deaths (A1 T1 at 153 s, A4 T1 at 198 s) come after PACK_T's supply
  starts and before the threats; four deaths are too few to tune on.

R46, Fury: the mid bot spent 37.7% of its time in Berserk at the start (Task 6: 36.3%); with `FURY_REST` 30 s (removed in 0.12.1) it is 17.7%
(a median 10 Berserks a run, every run has one), and each is weaker (x1.3 damage, 1% leech).

R48, Hunter packs: **kept as they are** (past `foe_cap` and the Quality cap, in Relax and in boss fights). A mid run sees
a median 9 packs (at most 17, in the longest boss fights), 81 Hunters, 0.9% of its kills; no mid run died to a Skitterer
and one fresh1 run did (453 s). The swarm is far under the cap almost always (median onscreen / cap 0.07; in a scratch
A5 T2 run the alive count was at 90% of the cap or more in 12 of 104 five-second samples, at most 409 of 400), so a pack
of 9 past it is small; in Relax and the boss fight (93 s median now) they are the pressure that comes from where the
hero is heading. Task 9 sets the phone tiers: a low-tier cap may want Hunters counted.

### Round 4: R51/R54/R55 (weapons aim at what the player sees, from PACK_T) and R52 (foe damage's late clock term)

Round 4 (tags t8_r4, t8_r4f1) and its fix round 1 (R54, R55; final tags t8_fx1m, t8_fx1mf1). The tables below are the
fix round's.

| group | constant / code | before | after | why |
|---|---|---|---|---|
| aim (R51) | `World.AIM_MARGIN` (new), `nearest_target` | - | 24 | a weapon picks or fires only at a foe inside the visible area grown by 24: ranged kits reached 380-520 against the 16:9 view's short half-extent of 314, so foes died before the player saw them |
| aim (R54) | `World.aim_seen()` (new) | - | t >= PACK_T | R51's filter starts at PACK_T: the first two minutes aim as 0.11.8 (R17) |
| aim (R55) | Thunderdome's strike pick | `grid.nearest` | `nearest_target` | the same rule as every other pick |
| supply | `World.PACK_GAP` | 0.75 | 1.5 | with R51 a first run lost more; re-checked with R54: 0.75 gives fresh1 6/16, 1.5 gives 10/16 |
| foe damage (R52) | `DMG_LATE_T` / `_K` / `_P` (new), `dmg_late` in `dmg_mult` | - | 180 s / 3 / 1 | the mid win rates sat near 100% after every life and supply lever |

**R51.** `World.nearest_target(p, max_d)` keeps grid.query's candidates that are not allies, and of those the nearest
that passes `on_screen(pos, AIM_MARGIN)` (tested only for a candidate nearer than the best so far, so no swarm rescan).
It is used by every weapon's target pick and fire gate: `_target`'s fallback and its strongest / facing modes (filtered
the same way), the mine, wisp, totem and nova gates, cleave's target, the homing re-aim of the wisp and the totem's
shard, and (R55) Thunderdome's strikes. The Emberwitch's Incineration picks its spot from on-screen foes
(`Contagion.densest(..., seen)`). A shot already in flight still hits whatever it meets (collisions, chains, ricochets,
the arc's hops, a mine's trigger); area blasts and the Conduit pylon (reach 220, inside the view) are unchanged; Storm
and Meteor already picked on-screen foes. Effect (R51 from t = 0, round 4): the Sparkcaller's median on screen rose (A3
7 -> 34, A5 T2 33 -> 56), the melee Warden and the Stormwright (already on-screen only) did not change, and on screen /
cap barely moved (A3 0.04 -> 0.09, A5 0.06 -> 0.05): a foe still dies within about a second of arriving.

**R54: R51 starts at PACK_T.** From t = 0, R51 broke the anti-goal "the first two minutes as gentle as 0.11.8" for the
ranged kits, and round 4 reported only totals. The evidence:

- Fresh A1 T0, seed 9097 (Sparkcaller) won in 0.11.8 (490 s), t6 (503 s), t8 (503 s) and t8_final (515 s). With R51
  from t = 0 (t8_aim, t8_gap, t8_r4; t8_final -> t8_aim is the R51 commit alone, and runs are deterministic) it died at
  55 s to a Shardling.
- fresh1 seeds 16-47: deaths before 2:00 went from 5 (t8_noaimfx: R51's code with the filter passing every foe) to 7
  (t8_aimfx, t8_gapfx; seeds 5038 and 5042 at 78 s and 5041 at 41 s added, 5045 at 59 s gone). 0.11.8's fresh1 had none on seeds
  0-15 (t5f1 and t8_final had 2 there: 5001 at 67 s, 5010 at 70 s).
- PACK_GAP acts only from PACK_T, so going back to 1.5 restored fresh1's win count (9/16) but not the first two minutes.

With R54 (`aim_seen()`: the filter only when t >= PACK_T; before it the same code with the filter off, so 0.11.8's aim
exactly): seed 9097 wins again (528 s; t8_final 515 s, the runs part at PACK_T); fresh1 seeds 16-47 have t8_noaimfx's 5
deaths before 2:00, the same seeds at the same times; seeds 0-15 have t8_final's 2. Every run is t8_final's until 2:00
by construction: every change since t8_final acts only from PACK_T (R51/R55 now, PACK_GAP) or from 3:00 (R52), and
the telegraph-walk fix below only in a tick where a bite ends the run.

**PACK_GAP re-check (with R54).** fresh1 seeds 0-15: 1.5 **10/16**, 0.75 **6/16** (deaths 67-521 s); seeds 16-47: 1.5
20/32, 0.75 18/32 (0-47: 30/48 against 24/48). Density cells (mid A1, A3, A5, A5 T2 and fresh A1, 4 seeds): 0.75 had the
denser screen (mid median on screen 20.75 against 12.75 foes, on screen / cap from 120 s 0.066 against 0.041, worst gap
100 s against 163 s, kills 9860 against 7998), but fresh1 at 6/16 is outside 8-10, so PACK_GAP stays 1.5.

**R52.** `dmg_mult()` gains the factor `dmg_late()`:
`1 + DMG_LATE_K x act / 4 x ((t - DMG_LATE_T) / (STAGE_TIME - DMG_LATE_T))^DMG_LATE_P`, held at its top from the boss's
arrival. It reads the run clock, the mode and the act, never the hero's stats. It is exactly 1 before 3:00 and in all of
Act I (act / 4 = 0), so Act I and a first run are bit-identical to before; it is campaign only (atlas keeps 1). At the
boss: Act II x1.75, III x2.5, IV x3.25, V x4. Scaling by act gives the measures' slope (A1 >= 85%, A3 ~70%, A5 50-65%)
with one constant. One value was tried (round 4, R51 from t = 0: 16 seeds A3 13/16, A5 Normal 10/16, 8 seeds A5 T2 1/8);
on the final code, 16 seeds a cell: A3 12/16 (75%), A5 Normal 10/16 (62.5%), A5 T2 2/16 (12.5%). Mid damage taken median
2547 (t8_final) -> 3210, lowest life over a won run 0.72 -> 0.48.

(Removed in 0.12.1.) The Fury meter showed the `FURY_REST` rest: dim, filling as the rest runs out, labelled SPENT.

A bug found in the fix round's runs and fixed: a telegraph bite that killed the hero inside a Lockdown made `end_run`
take the Lockdown ring out of `teles` while `_step_teles` walked it, and the walk wrote past the list's end (a SCRIPT
ERROR in one run's log; the run's result was unaffected, it had already ended). The walk now follows the shorter list.

#### Final matrix: `run_matrix.sh t8_fx1m 4 4` (93 runs: 60 mid, 33 fresh), mid

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|---|
| A1 T0 | 4/4 | - | - | 29.9 | 0.04 | 0.04 | 0.09 | 130 | 9872 | 34 |
| A1 T1 | 3/4 | 153 | 0% (1) | 34.0 | 0.06 | 0.05 | 0.12 | 76 | 8895 | 31 |
| A1 T2 | 4/4 | - | - | 136.6 | 0.16 | 0.12 | 0.24 | 64 | 9278 | 30 |
| A2 T0 | 3/4 | 453 | 100% (1) | 95.4 | 0.11 | 0.08 | 0.19 | 187 | 9414 | 35 |
| A2 T1 | 4/4 | - | - | 66.1 | 0.09 | 0.07 | 0.15 | 143 | 8628 | 30 |
| A2 T2 | 2/4 | 405 | 100% (2) | 52.7 | 0.14 | 0.10 | 0.22 | 132 | 6310 | 34 |
| A3 T0 | 3/4 | 341 | 100% (1) | 62.0 | 0.04 | 0.03 | 0.09 | 156 | 8715 | 31 |
| A3 T1 | 4/4 | - | - | 101.1 | 0.10 | 0.08 | 0.16 | 77 | 8378 | 27 |
| A3 T2 | 2/4 | 371 | 100% (2) | 204.2 | 0.18 | 0.14 | 0.26 | 54 | 6248 | 26 |
| A4 T0 | 2/4 | 360 | 50% (2) | 161.8 | 0.07 | 0.05 | 0.11 | 90 | 7313 | 30 |
| A4 T1 | 3/4 | 197 | 0% (1) | 165.0 | 0.10 | 0.07 | 0.16 | 38 | 9646 | 30 |
| A4 T2 | 1/4 | 399 | 100% (3) | 215.6 | 0.09 | 0.07 | 0.13 | 55 | 4967 | 32 |
| A5 T0 | 3/4 | 482 | 100% (1) | 155.3 | 0.06 | 0.05 | 0.11 | 163 | 7468 | 30 |
| A5 T1 | 2/4 | 340 | 50% (2) | 200.4 | 0.06 | 0.04 | 0.10 | 66 | 7599 | 28 |
| A5 T2 | 1/4 | 334 | 67% (3) | 269.0 | 0.14 | 0.10 | 0.22 | 51 | 4022 | 25 |
| **total** | 41/60 | 341 | 74% (19) | 76.9 | 0.08 | 0.06 | 0.13 | 187 | 8413 | 30 |

Fresh (all cells): 5/33 (t8_r4 4/33); A1 T0 3/4 (seed 9097 wins again). Lockdowns, mid: 94 started, 62 cleared, 19
timed out (t8_final 30 of 102), 13 deaths in one (t8_final 2). Berserk 17.4% of mid time. R48: a median 9 Hunter packs a
mid run (max 17), no mid death to a Skitterer (4 fresh ones at 41-70 s, plain runners). Mid deaths before 5:00: 153 s
(A1 T1), 197 s (A4 T1), 235 s and 299 s (A5 T1, T2), 289 s (A4 T0).

A newcomer's first run, `run_fresh1.sh t8_fx1mf1 4 16`:

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | worst onscreen_low_s |
|---|---|---|---|---|---|---|---|
| A1 T0 | 10/16 | 142 | 17% (6) | 76.4 | 0.07 | 0.06 | 109 |

Deaths at 67, 70, 129, 156, 173 and 488 s; the two before 2:00 are t8_final's (seeds 1 and 10, identical runs to 2:00).

#### Against the success measures

| measure | target | t8_final | t8_r4 | t8_fx1m (final) | met |
|---|---|---|---|---|---|
| on screen from minute 3, median / cap (R49 column) | >= 0.60 | 0.07 | 0.06 | 0.06 | no |
| never under 25 for more than 3 s after minute 4 (worst onscreen_low_s) | <= 3 s | 165 s | 285 s | 187 s | no |
| mid Act I Normal wins | >= 85% | 4/4 | 4/4 | 4/4 (all tiers 11/12) | yes |
| mid Act III Normal wins | ~70% | 4/4 | 3/4 | 3/4; 16 seeds 12/16 (75%) | yes |
| mid Act V Normal wins | 50-65% | 4/4 | 4/4 | 3/4; 16 seeds 10/16 (62.5%) | yes on 16 seeds |
| mid Act V Torment II wins | <= 35% | 3/4 | 1/4 | 1/4; 16 seeds 2/16 (12.5%) | yes |
| mid deaths after 5:00 | most | 50% of 4 | 85% of 20 | 74% of 19 | yes |
| new profile Act I (fresh1) | 8-10 of 16 | 9/16 | 9/16 | 10/16 | yes |
| first two minutes as 0.11.8 (anti-goal; fresh1 and the A1 fresh rows) | no new early deaths | - | 9097 dies at 55 s | t8_final's runs to 2:00, not 0.11.8's; deaths before 2:00 14% against 11% on 200 seeds, within noise (below) | yes, within noise |
| boss fight median | >= 45 s | 93.2 s | 86.2 s | 76.9 s | yes |
| R23: kills per run within 3x the baseline (13.2k) | <= 13.2k | 10381 | 8086 | 8413 | yes |
| R50: hero level at the boss not above 0.11.8 (30) by supply | ~30 | 31 | 30 | 30 | yes |

Not met: on screen and the gap. R51 stops kills off screen from 2:00, but a foe still lives about a second once it is on
screen, so the median count stays near 19 against the 168-240 that 60% of the cap needs, and PACK_GAP 1.5 (kept for the
first run) gives back round 3's small density gain. The worst gap (187 s) is an A2 T0 Stormwright run that kept the
screen under 25 for that long (a median 4 on screen from 4:00). A full screen needs foes that are not killed on arrival,
which none of these levers gives under R23's kill bound.

The first two minutes are within noise of 0.11.8, not the same runs. Every run is t8_final's until 2:00 (R54), but
Task 2's spawns just past the visible area (`edge_point`, the visible polygon) act from 0:00, so a run parts from
0.11.8's at once. The final review's probe (campaign Act I Normal, seeds 5000-5199, hero = seed mod 4, each run ended
at 125 s): 0.11.8 (5a6151e) 22/200 deaths before 2:00 (11%), this branch (c986358) 28/200 (14%); McNemar p ~ 0.35, not
significant. What kills differs: Shardlings 12 -> 19, Starfall 5 -> 1.

Watch: Act IV and Act V at Torment I/II are hard (A4 T2 1/4, A5 T1 2/4, A5 T2 1/4): R52 stacks with the Torment damage
multiplier, and only A5 T2 has a measure. Lockdowns are deadlier (13 mid deaths in one). Hunters and Lockdown waves
still skip `foe_cap` (Task 9's low tier).

## 0.12.1: closed-test fixes

Role foes got more life (Mortar and Firebrand x5, Hunter x3 from Act II, x1 in Act I) and act sooner; Berserk starts on an
execution with a full meter and `FURY_REST` / SPENT are removed (Berserk is 9.4% of mid time without a rest). Measured on
the final code (c6f8971): `tools/balance/run_matrix.sh m3 4 4` (build/balance/m3), `run_fresh1.sh f1 4 16`, and 16 seeds of
single cells by bal_sim's `one` mode (same stage, hero = seed % 4 and seed as the matrix; fresh profile each).

| measure | target | 0.12.0 | 0.12.1 | met |
|---|---|---|---|---|
| mid A1 Normal wins | >= 85% | 4/4 | 15/16 (94%) | yes |
| mid A3 Normal wins | ~70% | 12/16 (75%) | 14/16 (88%); seeds 16-31 12/16, 32 seeds 81% | above (R13: accepted) |
| mid A5 Normal wins | 50-65% | 10/16 (62.5%) | 8/16 (50%); 32 seeds 15/32 (47%) | at the floor: 50% on 16, 47% on 32 |
| mid A5 Torment II wins | <= 35% | 2/16 (12.5%) | 3/16 (19%) | yes |
| mid deaths after 5:00 | most | 74% of 19 | 86% of 22 | yes |
| new profile Act I (fresh1) | 8-10 of 16 | 10/16 | 10/16 | yes |
| boss fight median | >= 45 s | 76.9 s | 90.3 s (matrix mid) | yes |
| kills per run | <= 13.2k | 8413 | 8251 | yes |
| Berserk share of mid time | 8-20% | 17.7% (with the rest) | 9.4% | yes |
| volleys per Mortar / lines per Firebrand (median) | >= 1 / >= 0.5 | not measured | 1.76 / 0.88 | yes |

Rulings:

- **R11 (applied).** With the plan's product (Task 6) mid A5 Normal won 7/16 (44%, below 50%). Role foes that are elite were
  2.8% of Mortars (47 of 1675) and 2.7% of Firebrands (33 of 1230) in 16 mid A5 Normal runs (scratch count). An elite that
  takes a role now keeps the larger of its elite life (x5) and the role life, not the product (up to x25):
  `World._role_life`, `World.ELITE_LIFE`. A5 Normal went 7/16 -> 8/16 (50%).
- **ROLE_LIFE kept at 5 / 5 / 3.** Experiment, not kept: 6 / 6 gave A3 Normal 13/16 and A5 Normal 9/16 (56%). Both cells
  move by more than the change at 16 seeds (about 12 points either way), so no value in 4.0-6.0 separates A3 from A5.
  `HUNTER_LIFE_ACT1` stays 1.0 and `MORTAR_FIRST` 1.0.
- **Fury rest.** Not restored: Berserk is 9.4% of mid time, under the 20% limit.
- **late_bench (R12).** See docs/OPTIMIZATION.md: met within measurement noise. The real check is the owner's phone run.
- **R13 (accepted).** Mid Act III Normal won 88% on 16 seeds and 81% on 32, above its ~70% target. 0.12.0 shipped at 75%.
  No allowed lever lowers Act III without pushing Act V out of its band.
- **R14 (met).** Mid Act V Normal is met at 8/16 = 50% on the spec's 16-seed sample (47% on 32).

Not changed and still open: the on-screen measures of 0.12.0 (median onscreen / cap 0.06 against 0.60).


## 0.13

Goal 1 (foes gather in rows at the screen edge) is measured with three new harness pieces. `bal_sim.gd` rows gain `lock`, the
Lockdown state at each `onscreen` sample (0 none, 1 running, 2 in its calm; sample k is at t = 180 + k). `run_cell.sh <tag>
<nshards> <prof> <act> <torment> <nseeds> [hero]` plays one cell (seeds 0 .. nseeds-1, the matrix's seed formula, hero rotating
by seed, or one hero with 0-3). `report.py <dir> [<dir> ...]` pools dirs and prints the screen table (240 s to the boss),
the per-hero table and the Lockdown share of deaths and timeouts. A row without `shroud` counts as 0 shrouded. For frame cost,
`tools/late_compare.py` runs late_bench interleaved over six seeds (`LATE_SEED`, the LATE line ends with the seed).

### Baseline (0.12.2 code)

Mid profile, Act V, Normal, 16 seeds. These are reference numbers, not bands. They are `tools/balance/report.py` printed in full
(every column) on the two run dirs, so Step 8's "Goal 1" table compares like with like. Screen tables: foes on screen from
240 s to the boss, over all samples, outside a Lockdown (lock 0) and inside one (lock 1).

`run_cell.sh base13_a5 4 mid 4 0 16` (hero rotates by seed), then `python3 tools/balance/report.py build/balance/base13_a5`:

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|---|
| A5 T0 | 8/16 | 430 | 88% (8) | 125.7 | 0.06 | 0.04 | 0.11 | 71 | 7776 | 27 |
| **total** | 8/16 | 430 | 88% (8) | 125.7 | 0.06 | 0.04 | 0.11 | 71 | 7776 | 27 |

Lockdowns (mid, all tiers)

| act | runs | started | cleared | timed out | dropped | Whisperer/Gate moved in (R38) | deaths in one | stings | most stings in a run |
|---|---|---|---|---|---|---|---|---|---|
| A5 | 16 | 29 | 17 | 5 | 0 | 0 | 7 | 25 | 7 |
| **total** | 16 | 29 | 17 | 5 | 0 | 0 | 7 | 25 | 7 |

Executions and Fury (mid, all tiers)

| act | runs | executions | median a run | runs with one | Berserks | median a run | runs with one | Berserk s | share of time in Berserk |
|---|---|---|---|---|---|---|---|---|---|
| A5 | 16 | 160 | 7.5 | 100% | 86 | 3.5 | 100% | 858 | 10.5% |
| **total** | 16 | 160 | 7.5 | 100% | 86 | 3.5 | 100% | 858 | 10.5% |

Threats acting (mid, all tiers): volleys per Mortar and lines per Firebrand (metrics.threats), median over runs that had one

| act | runs | with a Mortar | volleys/mortar | with a Firebrand | lines/firebrand |
|---|---|---|---|---|---|
| A5 | 16 | 14 | 1.64 | 14 | 0.73 |
| **total** | 16 | 14 | 1.64 | 14 | 0.73 |

Foes on screen, 240 s to the boss (mid): all samples, then outside a Lockdown (lock 0), then inside one (lock 1)

| act, torment | runs | samples | median | share under 10 | median unshrouded | median (no Lockdown) | share under 10 (no Lockdown) | median unshrouded (no Lockdown) | median in a Lockdown |
|---|---|---|---|---|---|---|---|---|---|
| A5 T0 | 16 | 3212 | 15 | 38% | 15 | 20 | 25% | 20 | 7 |

Per hero (mid): runs, wins and median foes on screen, 240 s to the boss

| act, torment | hero | runs | wins | median on screen |
|---|---|---|---|---|
| A5 T0 | 0 | 4 | 0 | 81 |
| A5 T0 | 1 | 4 | 2 | 20 |
| A5 T0 | 2 | 4 | 2 | 10 |
| A5 T0 | 3 | 4 | 4 | 11 |

Lockdown deaths: 7/8 (88%)
Lockdown timeouts: 5/29

`run_cell.sh base13_a5w 4 mid 4 0 16 0` (hero 0 only), then `python3 tools/balance/report.py build/balance/base13_a5w`:

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|---|
| A5 T0 | 4/16 | 452 | 92% (12) | 97.6 | 0.19 | 0.14 | 0.29 | 68 | 5444 | 25 |
| **total** | 4/16 | 452 | 92% (12) | 97.6 | 0.19 | 0.14 | 0.29 | 68 | 5444 | 25 |

Lockdowns (mid, all tiers)

| act | runs | started | cleared | timed out | dropped | Whisperer/Gate moved in (R38) | deaths in one | stings | most stings in a run |
|---|---|---|---|---|---|---|---|---|---|
| A5 | 16 | 26 | 8 | 9 | 2 | 0 | 9 | 47 | 9 |
| **total** | 16 | 26 | 8 | 9 | 2 | 0 | 9 | 47 | 9 |

Executions and Fury (mid, all tiers)

| act | runs | executions | median a run | runs with one | Berserks | median a run | runs with one | Berserk s | share of time in Berserk |
|---|---|---|---|---|---|---|---|---|---|
| A5 | 16 | 143 | 8.0 | 100% | 75 | 4.5 | 100% | 749 | 10.0% |
| **total** | 16 | 143 | 8.0 | 100% | 75 | 4.5 | 100% | 749 | 10.0% |

Threats acting (mid, all tiers): volleys per Mortar and lines per Firebrand (metrics.threats), median over runs that had one

| act | runs | with a Mortar | volleys/mortar | with a Firebrand | lines/firebrand |
|---|---|---|---|---|---|
| A5 | 16 | 13 | 3.12 | 13 | 1.15 |
| **total** | 16 | 13 | 3.12 | 13 | 1.15 |

Foes on screen, 240 s to the boss (mid): all samples, then outside a Lockdown (lock 0), then inside one (lock 1)

| act, torment | runs | samples | median | share under 10 | median unshrouded | median (no Lockdown) | share under 10 (no Lockdown) | median unshrouded (no Lockdown) | median in a Lockdown |
|---|---|---|---|---|---|---|---|---|---|
| A5 T0 | 16 | 3098 | 40 | 25% | 40 | 73 | 2% | 73 | 10 |

Per hero (mid): runs, wins and median foes on screen, 240 s to the boss

| act, torment | hero | runs | wins | median on screen |
|---|---|---|---|---|
| A5 T0 | 0 | 16 | 4 | 40 |

Lockdown deaths: 9/12 (75%)
Lockdown timeouts: 9/26

late_bench base for 0.13: `0e31078` (0.12.2 game code with LATE_SEED).

### Goal 1: measured and tuned (Task 6)

Final constants: DMG_LATE_K 2.4 (was 3.0), GATHER_IN 52 (was 30), HOLD 3.0 (was 2.5), CHARGE_K 1.2 (was 1.5), CHARGE_T 1.75
(was 1.5), EDGE_T 240 (unchanged), and the rate path's singles land as rows (`spawn_row(1, ...)`). Tasks 8 and 13 start from
these values (R1). Mid Act V Normal, 240 s to the boss; every table is `tools/balance/report.py` on the run dir named.

| Measure | Target | Baseline (Task 1: base13_a5, base13_a5w) | Now (g1_i5, 32 seeds; Warden g1_iw, 16) | Met |
|---|---|---|---|---|
| Foes on screen, outside Lockdowns: median | >= 40 | 20 | 43 | yes |
| Share of seconds under 10, outside Lockdowns | <= 20% | 25% | 2% | yes |
| Unshrouded foes on screen, outside Lockdowns: median | reported (< 12 lowers HOLD) | 20 | 20 | reported |
| Shrouded foes on screen, outside Lockdowns: median | reported (the spec expects about 32) | 0 | 20 | reported; below the spec's 32 |
| All seconds: median on screen / under 10 | checked after goal 2 | 15 / 38% | 32 / 23% | after goal 2 (Lockdown seconds are goal 2's) |
| Mid A5 Normal wins | 8-10 of 16 (16-20 of 32) | 8/16 | 19/32 (59%) | yes |
| Warden hero alone, mid A5 Normal | >= 4 of 16 | 4/16 | 8/16 (g1_iw) | yes |
| Mid A3 Normal | about 70%; stop before 16/16 | 14/16 (0.12.1) | 14/16 (g1_a3f) | yes |
| Mid A1 Normal | >= 85% | >= 85% (0.12.1) | 15/16 (g1_a1); the matrix cell is 3/4 | yes on 16 seeds; see below |
| fresh1 wins | 8-10 of 16 | 10/16 | 10/16 (g1_f1) | yes |
| fresh1's first two minutes | within noise of 0.12.1's f1 | | every shared field of every row equals f1's (the rows are gated on stage >= 1) | yes |
| Kills a run, median in every cell | <= 13,200 | 7776 | at most 9348 in the matrix (g1_mx); 7036 in g1_i5 | yes |
| Berserk share of mid time | 8-20% | 10.5% | 8.6% (g1_i5); 9.8% over the matrix | yes |
| Volleys per Mortar / lines per Firebrand | >= 1 / >= 0.5 | 1.64 / 0.73 | 1.59 / 0.89 (g1_i5); matrix A5 2.82 / 1.46 | yes |
| Mid deaths after 5:00 | most | 88% | 100% (g1_i5); 93% over the matrix | yes |
| Boss fight, median | >= 45 s | 125.7 s | 88.6 s (g1_i5); 95.7 s over the matrix | yes |
| late_bench, sim + view, High / Medium | within +5% of 0.12.2 | | -1.2% / -5.0% (LATE_EDGE=1, six seeds) | yes |

Notes on the table.

- The matrix's mid A1 Normal cell (4 seeds) won 3 of 4: hero 0 (the Warden) lost. Act I is untouched by every change here
  (rows start at stage >= 1; DMG_LATE_K is scaled by the act), so 3/4 is four seeds of Act I's own spread. On the standing
  measure's 16 seeds (`run_cell.sh g1_a1 4 mid 0 0 16`) it is 15/16.
- The shrouded median is 20, not the spec's 32. The rows' slots are the limit: an edge takes one rank of floor(L / s) + 1
  bodies, spaced for the widest body of the pack, and only bodies of r <= (GATHER_IN - 6) / 3 get a second rank (R3).
  Lengthening HOLD to its ceiling of 3.0 and GATHER_IN to 52 is how it reached 20. The screen measure is met on the whole
  (43) because the unshrouded 20 and the shrouded 20 add up past 40.
- The win counts of 7/16 to 9/16 on 16 seeds are noisy; levers that moved screen by 1 or 2 were read on 32 seeds.

#### Levers moved, in order

Each lever from the state before it; the run that justified it is in the log below.

1. GATHER_IN 30 -> 42 (g1_b: screen 34 -> 39) -> 60 (g1_c: 36, under 10 9%, no better) -> back to 42. Screen short of 40.
2. Singles land as rows (g1_d, 32 seeds: screen 37, wins 14/32). It added nothing measurable; kept, since it is the brief's
   second screen lever and costs one tear per single.
3. DMG_LATE_K 3.0 -> 2.4 (g1_e: wins 14/32 -> 20/32; Act III g1_e3 14/16). Wins were under 50%.
4. HOLD 2.5 -> 3.0 (g1_f: screen 37 -> 40, wins 20/32 -> 18/32). This is the allowed HOLD ceiling. The brief lists HOLD up
   as a wins-over-65% lever; here it was used for the screen after the wins had been brought up to the band's top by step 3,
   and the Warden check that followed (g1_warden, 2/16) failed.
5. CHARGE_K 1.5 -> 1.2 (g1_g5, g1_gw: wins 19/32, Warden 4/16, Act III g1_g3 13/16; screen 39). The brief's second wins lever,
   used here for the Warden tripwire (2/16 -> 4/16) with wins in band.
6. GATHER_IN 42 -> 52 (g1_h5: screen 41, wins 22/32 = 69%, over 65%; g1_hw: Warden 9/16).
7. CHARGE_T 1.5 -> 1.75 (g1_i5: wins 19/32, screen 43, Warden g1_iw 8/16, Act III g1_a3f 14/16). Wins over 65%.

#### Run log

All runs are `tools/balance/run_cell.sh <tag> 4 <prof> <act 0-4> <torment> <seeds> [hero]`; the constants are cumulative. The
numbers are from `report.py build/balance/<tag>`: the wins column, the Foes-on-screen table's "no Lockdown" columns, and the
per-hero table. "Shrouded" is the median of the rows' `shroud` samples outside Lockdowns (not a column of report.py).

| tag | cell (`run_cell.sh <tag> 4 ...`) | constants | wins | no Lockdown: median on screen | under 10 | unshrouded | shrouded | Warden hero wins |
|---|---|---|---|---|---|---|---|---|
| g1_a5 | mid 4 0 16 | GATHER_IN 30, DMG_LATE_K 3.0, HOLD 2.5, CHARGE_K 1.5, CHARGE_T 1.5 (Task 3's values) | 7/16 | 34 | 3% | 21 | 13 | 0/4 |
| g1_b | mid 4 0 16 | GATHER_IN 42 | 9/16 | 39 | 4% | 22 | 14.0 | 0/4 |
| g1_c | mid 4 0 16 | GATHER_IN 60 | 7/16 | 36 | 9% | 20 | 13.0 | 0/4 |
| g1_d | mid 4 0 32 | GATHER_IN 42, singles land as rows (first 16 seeds, then resumed to 32; the line is the 32) | 14/32 | 37 | 3% | 19 | 16.0 | 1/8 |
| g1_e | mid 4 0 32 | + DMG_LATE_K 2.4 | 20/32 | 37 | 3% | 19 | 16 | 2/8 |
| g1_e3 | mid 2 0 16 | as g1_e (Act III) | 14/16 | 36 | 3% | 18 | 15 | 2/4 |
| g1_f | mid 4 0 32 | + HOLD 3.0 | 18/32 | 40 | 2% | 19 | 17 | 1/8 |
| g1_warden | mid 4 0 16 0 | as g1_f (Warden only) | 2/16 | 77 | 0% | 57 | 18.0 | 2/16 |
| g1_a3 | mid 2 0 16 | as g1_f (Act III) | 15/16 | 37 | 3% | 17 | 18 | 3/4 |
| g1_g5 | mid 4 0 32 | + CHARGE_K 1.2 | 19/32 | 39 | 2% | 19 | 17 | 3/8 |
| g1_gw | mid 4 0 16 0 | as g1_g5 (Warden only) | 4/16 | 82 | 1% | 62 | 17.0 | 4/16 |
| g1_g3 | mid 2 0 16 | as g1_g5 (Act III) | 13/16 | 36 | 2% | 16 | 17.0 | 1/4 |
| g1_h5 | mid 4 0 32 | + GATHER_IN 52 | 22/32 | 41 | 2% | 19 | 20 | 2/8 |
| g1_hw | mid 4 0 16 0 | as g1_h5 (Warden only) | 9/16 | 91 | 0% | 70 | 20.0 | 9/16 |
| g1_i5 | mid 4 0 32 | + CHARGE_T 1.75: the final constants | 19/32 | 43 | 2% | 20 | 20.0 | 3/8 |
| g1_iw | mid 4 0 16 0 | final (Warden only) | 8/16 | 86 | 0% | 65 | 20.0 | 8/16 |
| g1_a3f | mid 2 0 16 | final (Act III) | 14/16 | 40 | 2% | 18 | 20.0 | 2/4 |
| g1_a1 | mid 0 0 16 | final (Act I) | 15/16 | 14 | 41% | 14 | 0.0 | 3/4 |

The full report.py tables of every run are in the Task 6 report (`.superpowers/sdd/2026-12-10-midgame-0.13/task-6-report.md`).

#### The final tables

`run_cell.sh g1_i5 4 mid 4 0 32`, then `python3 tools/balance/report.py build/balance/g1_i5`:

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|---|
| A5 T0 | 19/32 | 429 | 100% (13) | 88.6 | 0.09 | 0.07 | 0.13 | 91 | 7036 | 28 |
| **total** | 19/32 | 429 | 100% (13) | 88.6 | 0.09 | 0.07 | 0.13 | 91 | 7036 | 28 |

Lockdowns (mid, all tiers)

| act | runs | started | cleared | timed out | dropped | Whisperer/Gate moved in (R38) | deaths in one | stings | most stings in a run |
|---|---|---|---|---|---|---|---|---|---|
| A5 | 32 | 59 | 35 | 12 | 1 | 6 | 12 | 19 | 5 |
| **total** | 32 | 59 | 35 | 12 | 1 | 6 | 12 | 19 | 5 |

Executions and Fury (mid, all tiers)

| act | runs | executions | median a run | runs with one | Berserks | median a run | runs with one | Berserk s | share of time in Berserk |
|---|---|---|---|---|---|---|---|---|---|
| A5 | 32 | 285 | 7.0 | 97% | 145 | 4.5 | 97% | 1439 | 8.6% |
| **total** | 32 | 285 | 7.0 | 97% | 145 | 4.5 | 97% | 1439 | 8.6% |

Threats acting (mid, all tiers): volleys per Mortar and lines per Firebrand (metrics.threats), median over runs that had one

| act | runs | with a Mortar | volleys/mortar | with a Firebrand | lines/firebrand |
|---|---|---|---|---|---|
| A5 | 32 | 29 | 1.59 | 29 | 0.89 |
| **total** | 32 | 29 | 1.59 | 29 | 0.89 |

Foes on screen, 240 s to the boss (mid): all samples, then outside a Lockdown (lock 0), then inside one (lock 1)

| act, torment | runs | samples | median | share under 10 | median unshrouded | median (no Lockdown) | share under 10 (no Lockdown) | median unshrouded (no Lockdown) | median in a Lockdown |
|---|---|---|---|---|---|---|---|---|---|
| A5 T0 | 32 | 6867 | 32 | 23% | 15 | 43 | 2% | 20 | 7 |

Per hero (mid): runs, wins and median foes on screen, 240 s to the boss

| act, torment | hero | runs | wins | median on screen |
|---|---|---|---|---|
| A5 T0 | 0 | 8 | 3 | 62 |
| A5 T0 | 1 | 8 | 6 | 27 |
| A5 T0 | 2 | 8 | 4 | 27 |
| A5 T0 | 3 | 8 | 6 | 31 |

Lockdown deaths: 12/13 (92%)
Lockdown timeouts: 12/59

`run_cell.sh g1_iw 4 mid 4 0 16 0` (the Warden hero alone), then `python3 tools/balance/report.py build/balance/g1_iw`:

| act, torment | wins/n | median death t (s) | deaths after 300 s | median boss fight (s) | median onscreen / cap | median onscreen / cap from 120 s | median near / cap | worst onscreen_low_s | median kills | median boss lvl |
|---|---|---|---|---|---|---|---|---|---|---|
| A5 T0 | 8/16 | 457 | 100% (8) | 72.7 | 0.20 | 0.14 | 0.27 | 72 | 5746 | 26 |
| **total** | 8/16 | 457 | 100% (8) | 72.7 | 0.20 | 0.14 | 0.27 | 72 | 5746 | 26 |

Lockdowns (mid, all tiers)

| act | runs | started | cleared | timed out | dropped | Whisperer/Gate moved in (R38) | deaths in one | stings | most stings in a run |
|---|---|---|---|---|---|---|---|---|---|
| A5 | 16 | 30 | 12 | 11 | 0 | 4 | 7 | 47 | 12 |
| **total** | 16 | 30 | 12 | 11 | 0 | 4 | 7 | 47 | 12 |

Executions and Fury (mid, all tiers)

| act | runs | executions | median a run | runs with one | Berserks | median a run | runs with one | Berserk s | share of time in Berserk |
|---|---|---|---|---|---|---|---|---|---|
| A5 | 16 | 123 | 7.0 | 100% | 67 | 4.0 | 100% | 669 | 8.3% |
| **total** | 16 | 123 | 7.0 | 100% | 67 | 4.0 | 100% | 669 | 8.3% |

Threats acting (mid, all tiers): volleys per Mortar and lines per Firebrand (metrics.threats), median over runs that had one

| act | runs | with a Mortar | volleys/mortar | with a Firebrand | lines/firebrand |
|---|---|---|---|---|---|
| A5 | 16 | 15 | 2.85 | 15 | 1.30 |
| **total** | 16 | 15 | 2.85 | 15 | 1.30 |

Foes on screen, 240 s to the boss (mid): all samples, then outside a Lockdown (lock 0), then inside one (lock 1)

| act, torment | runs | samples | median | share under 10 | median unshrouded | median (no Lockdown) | share under 10 (no Lockdown) | median unshrouded (no Lockdown) | median in a Lockdown |
|---|---|---|---|---|---|---|---|---|---|
| A5 T0 | 16 | 3546 | 43 | 23% | 32 | 86 | 0% | 65 | 12 |

Per hero (mid): runs, wins and median foes on screen, 240 s to the boss

| act, torment | hero | runs | wins | median on screen |
|---|---|---|---|---|
| A5 T0 | 0 | 16 | 8 | 43 |

Lockdown deaths: 7/8 (88%)
Lockdown timeouts: 11/30

#### Must not break (final constants)

`run_matrix.sh g1_mx 4 4` (93 runs), `run_fresh1.sh g1_f1 4 16` and `run_cell.sh g1_a3f 4 mid 2 0 16`: see the Task 6 report for the
full tables. Matrix mid cells: A1 T0 3/4, A2 T0 4/4, A3 T0 4/4, A4 T0 3/4, A5 T0 3/4; the largest median kills in a cell is 9348
(the largest single run 11,523); Berserk 9.8% of mid time; Mortar volleys 1.90-2.82 and Firebrand lines 1.00-1.46 by act; mid
deaths after 5:00 93%; boss fight median 95.7 s. fresh1 10/16, rows equal to 0.12.1's f1 on every shared field.

#### Phone budget

late_bench with `LATE_EDGE=1` (a third of the supply foes asked for as shrouded rows on both long edges; the slots take 90 of
the 133, which is 18% of the 488 foes). Against the 0.12.2 base `0e31078`, six seeds, three runs a side, interleaved
(`tools/late_compare.py`): tier 3 (High) -1.2%, tier 2 (Medium) -5.0%, median per-seed sim + view. The first build of the tear
strips cost +7.3% on High: see docs/OPTIMIZATION.md "## 0.13".

#### Fix round 1: HOLD 2.5 checked (R7), singles tested and benched (R8)

HOLD 3.0 is needed. The final state with only HOLD back at 2.5 (everything else as committed, singles included):

| tag | cell | wins | no Lockdown: median / under 10 / unshrouded | Warden hero | A3 |
|---|---|---|---|---|---|
| g1_j5 | `run_cell.sh g1_j5 4 mid 4 0 32` | 20/32 | 39 / 2% / 19 | | |
| g1_jw | `run_cell.sh g1_jw 4 mid 4 0 16 0` | 5/16 | 74 / 0% / 56 | 5/16 | |
| g1_j3 | `run_cell.sh g1_j3 4 mid 2 0 16` | 12/16 | 37 / 3% / 17 | | 12/16 |

The screen median is 39, under the 40 band (HOLD 3.0: 43 on g1_i5); wins 20/32, the Warden 5/16 and A3 12/16 hold. So HOLD
stays 3.0, and no other lever moved. Task 13 therefore has CHARGE_T (from 1.75 up to 2.0) as its one lever against wins above
65%, with HOLD already at its 3.0 ceiling.

Tear cost with singles (R8). The most rift tears alive at once in real A5 runs, with singles as rows and HOLD 3.0
(`run_cell.sh g1_t5 4 mid 4 0 16`, `tears_max` a run in bal_sim's rows): 7, 12, 12, 13, 13, 13, 13, 13, 14, 14, 14, 15, 15,
16, 16, 18 (median 13.5, most 18). The worst case, `LATE_EDGE_ROW=1` (a tear a foe; the bench stood 54 of them, 1.34 ms of
`tears`), was over: LATECMP tier 3 +7.5% (sim -7.5%, view +31.0%), tier 2 +10.6% (sim -8.1%, view +25.3%). At the realistic
count, `LATE_EDGE_ROW=5` (85 shrouded foes in about 18 tears, `tears` 0.84 ms): LATECMP tier 3 -4.0% (sim -12.3%, view +13.1%),
tier 2 +0.4% (sim -10.0%, view +18.4%). Both at most +5%, so no fix to the strips. A test now drives the rate path's single
(`_pack_next` -1) through the row branch: a tear, a shrouded foe, `supply_single_foes` + 1, and at the foe cap none of them.

### Goal 2: Lockdown waves stream in (Task 8)

Baseline (0.12.1, m3 read with report.py today): Lockdown deaths 18/22 (82%), timeouts 17/95. The spec's 13/19 and 19/94 are an
older record. report.py's lock_share was checked and is right: a row's top-level `timeout` is the 900 s cap (never true in any
row), the Lockdown's own is `lockdown.timeout`. Rows now also carry `to_w1`, `to_w2`, `to_w3` and `to_mini` (the wave of each
timeout and whether wave 3's mini-champion lived); report.py prints them under "Lockdown timeouts". Re-running g2_mx's command
as g2_mxr gave all 93 rows identical to g2_mx apart from those four fields (compared field by field in Python).

Levers (every run is mid unless noted; the matrix is `run_matrix.sh <tag> 4 4`, cells `run_cell.sh <tag> 4 mid <act> 0 <n>`):

| tag | state | wave screen | timeouts | Lockdown deaths | A5 wins | owner's median / under 10 |
|---|---|---|---|---|---|---|
| g2_mx, g2_a5 | Task 7 (STREAM_T 10, WAVES 54/66/78, K 2.4) | 30 | 54/106 | 4/7 | 15/16 | 38 / 3.1% |
| g2_mx2, g2_a5b | STREAM_T 8 | 31 | 52/106 | 3/7 | 16/16 | 37 / 3.3% |
| g2_mx3, g2_a5c | BREACHES all 2 | 30 | 49/106 | 2/4 | 15/16 | 36 / 3.3% |
| g2_mx4, g2_a5d | WAVES 36/44/52 | 31 | 52/107 | 4/6 | 16/16 | 37 / 3.4% |
| g2_k3mx, g2_k3a5 (32) | K 3.0 | 30 | 55/107 | 3/9 | 21/32 | 40 / 2.7% |
| g2_s12mx, g2_s12a5 (32) | K 3.0, STREAM_T 12, breaches 3 | 30 | 66/108 | 6/9 | 28/32 | 39 / 3.0% |
| g2_mxr | Task 7 + record | | 54/106: wave 1 2, wave 2 8, wave 3 44 (mini alive in 39) | | | |
| g2_m15 | MINI_HP 1.5 | 30 | 51/107 (mini alive in 29) | 2/6 | | |
| g2_m10 | MINI_HP 1.0 | 30 | 45/107 (mini alive in 24) | 3/6 | | |

None of STREAM_T, the breaches or WAVES moved timeouts or A5 outside noise. The split says wave 3 holds 44 of 54 timeouts and the
mini-champion is alive in 39; MINI_HP 2.0 to 1.0 took timeouts from 54 to 45 of 107 (42%), still over the 25% bar.

A5 and A3 after streamed waves (the Lockdown no longer kills):

| tag | state | A5 (32) | A3 (16) |
|---|---|---|---|
| g2_r14a, g2_r14a3 | K 3.0, MINI_HP 1.0 | 23/32 | 16/16 |
| g2_r14b, g2_r14b3 | K 2.7, MINI_HP 1.0 | 28/32 | 16/16 |
| g2_r14c3 | K 2.4, MINI_HP 1.0 | | 16/16 |
| g2_r14d3 | K 3.0, MINI_HP 2.0 | | 16/16 |
| g2_r14e, g2_r14e3 | K 3.0, MINI_HP 1.0, CHARGE_T 2.0 | 27/32 | 16/16 |
| g2_r17 | as r14e, GATHER_IN 60 | 25/32 | |

A3 reads 16/16 at every K from 2.4 to 3.0, so streamed waves, not K, took A3 to the ceiling. A5 reads 23-28 of 32 whatever K or
CHARGE_T it gets (the spread is noise). GATHER_IN 60 left the owner's median at 37 and the outside-Lockdown median 41 (44 at 52),
so it went back to 52.

Final constants: STREAM_T 10, BREACHES [2, 2, 3, 3, 3], WAVES 54/66/78, LOCK_SUPPLY 0.5 (all as Task 7), MINI_HP 2.0 to 1.0,
DMG_LATE_K 2.4 to 3.0, CHARGE_T 1.75 to 2.0 (goal 1's lever, ruled by the controller after streams removed the Lockdown deaths).
HOLD, CHARGE_K, EDGE_T and GATHER_IN (52) stay.

Final reads (`g2_fin` = `run_matrix.sh g2_fin 4 4`, `g2_r14e` = the 32-seed A5 cell, `g2_f32` = `run_fresh1.sh g2_f32 4 32`,
`g2_fa1` = mid A1 16):

| measure | band | result | met |
|---|---|---|---|
| Wave screen, mid A2-A5 Normal, lock 1 | >= 25 | 30 (g2_fin; A2 24, A3 32, A4 29, A5 32 by the report's per-cell column) | yes pooled; A2 one under |
| Lockdown deaths, pooled mid Normal-Torment II (g2_fin + g2_r14e) | <= 25% (>= 12 deaths) | 5/13 (38%); g2_fin alone 3/8 | no |
| Lockdown timeouts | m3 17/95 | 71/168 (42%); wave 1 2, wave 2 12, wave 3 57 (mini alive in 42) | no |
| Owner's measure, mid A5 Normal, 32 seeds (g2_r14e) | median >= 40, <= 20% under 10 | 38 / 3.6%; outside a Lockdown 44 / 2%, unshrouded 22 | median 2 short |
| Mid A5 Normal wins | 16-20 of 32 | 27/32 (g2_r14e); 31/36 with the matrix cell | no |
| Mid A3 Normal | 11-15 of 16 | 16/16 (g2_r14e3) | no |
| Mid A1 Normal | >= 14 of 16 | 15/16 (g2_fa1) | yes |
| fresh1 | 16-20 of 32 | 19/32 (g2_f32); Act I's breaches stay 2 | yes |
| Kills a run, cell median | <= 13,200 | at most 10,504 | yes |
| Berserk, share of mid time | 8-20% | 10.5% | yes |
| Volleys per Mortar / lines per Firebrand | >= 1 / >= 0.5 | 2.31 / 1.22 | yes |
| tears_max (most live tears) by tier, mid | flag over 40 | Normal 19, Torment I 16, Torment II 16 (fresh 14, 2, 2) | yes |

Open for Tasks 12-13 (the boss turn adds pressure; Task 13 places DMG_LATE_K last): A5 and A3 are over their bands, the owner's median
is 2 short of 40, and wave 3's mini-champion still times out about 4 Lockdowns in 10. Lockdown deaths in Acts II-V were mostly projectiles
and Mortar shells (17 of 22 over the Task 7-state matrices); they cannot be told apart from Mortars being the top killer, so the one-sided
half supply (front_dir does not turn during a Lockdown) was not changed.

### Goal 2: champion first (the owner's call)

On 2026-12-13 the owner ruled "Champion first": wave 3's mini-champion is the first foe of its wave to step out (k == 0; it was
the last), its first slam SLAM_GAP s after it steps out. Every other constant is as Task 8 left it. R20 sets MINI_HP: measure at 2.0
(0.12.1's value), step down to 1.5 and 1.0 while mid Normal-Torment II timeouts stay over 25% of Lockdowns started, keep the highest
value that meets 25%. Every run is `run_matrix.sh <tag> 4 4` (mid and fresh).

| tag | MINI_HP | timeouts (mid, started) | by wave (mini alive) | Lockdown deaths | wave screen, mid A2-A5 Normal, lock 1 (pooled median) | Berserk | volleys / lines | tears_max mid N / T1 / T2 |
|---|---|---|---|---|---|---|---|---|
| g2_m10 (Task 8, mini last) | 1.0 | 45/107 (42%) | | 3/6 | 30 | | | |
| cf_mx20 | 2.0 | 46/106 (43%) | w1 1, w2 11, w3 34 (31) | 1/7 | 29 | 10.3% | 2.30 / 1.22 | 19 / 16 / 21 |
| cf_mx15 | 1.5 | 36/105 (34%) | w1 1, w2 9, w3 26 (23) | 2/8 | 28 | 11.0% | 2.34 / 1.21 | 17 / 16 / 21 |
| cf_mx10 | 1.0 | 36/106 (34%) | w1 2, w2 8, w3 26 (21) | 3/6 | 31 | 11.2% | 2.27 / 1.27 | 18 / 19 / 21 |

Result: stepping out first moved timeouts only a little (Task 8's last-out 1.0 run read 45/107; first-out 1.0 reads 36/106). Even at
1.0 timeouts stay 34% against the 25% bar, so R20's last clause applies: MINI_HP stays 1.0 (no constant moved) and the by-wave split
is reported: wave 3 still holds 26 of 36, the mini-champion alive in 21. 1.5 and 1.0 read the same within noise.

Other reads at MINI_HP 1.0 (`cf_a5` = `run_cell.sh cf_a5 4 mid 4 0 32`, `cf_a3` the A3 16, `cf_a1` the A1 16, `cf_f1` = `run_fresh1.sh cf_f1 4 32`):

| measure | band | result | Task 8 | met |
|---|---|---|---|---|
| Lockdown timeouts, mid Normal-Torment II | <= 25% of started | 36/106 (34%) | 71/168 (42%) | no |
| Lockdown deaths / deaths, matrix | | 3/6 | | |
| Lockdown deaths pooled (cf_mx10 + cf_a5; fewer than 12 deaths: at most 3) | <= 3 | 4/11 (3/6 + 1/5) | 5/13 | no, one over |
| Wave screen, mid A2-A5 Normal, lock 1, pooled median | >= 25 | 31 | 30 | yes |
| Mid A5 Normal wins (carried to Task 13, R19) | 16-20 of 32 | 27/32 | 27/32 | reported |
| Owner's measure, mid A5 Normal | median >= 40, <= 20% under 10 | 39 / 3% (lock 1: 38) | 38 / 3.6% | median 1 short |
| Mid A3 Normal (carried, R19) | 11-15 of 16 | 16/16 | 16/16 | reported |
| Mid A1 Normal | >= 14 of 16 | 15/16 | 15/16 | yes |
| fresh1 | 16-20 of 32 | 22/32 | 19/32 | no, over by 2 (Act I got easier, not harder) |
| Berserk, share of mid time | 8-20% | 11.2% | 10.5% | yes |
| Volleys per Mortar / lines per Firebrand | >= 1 / >= 0.5 | 2.27 / 1.27 | 2.31 / 1.22 | yes |
| Kills a run, cell median | <= 13,200 | at most 10,384 | 10,504 | yes |
| tears_max by tier, mid (fresh) | flag over 40 | Normal 18, T1 19, T2 21 (fresh 16, 2, 2) | 19, 16, 16 | yes |

Open for Task 13 (with the A5 and A3 bands, R19): wave 3's timeouts are mostly the mini-champion still alive when the Lockdown ends,
and no MINI_HP in 1.0-2.0 gets them to 25%; fresh1 reads 22/32.

### Goal 4: measured and tuned (Task 13)

Constants moved: `Bosses.BOSS_LIFE` only. `World.DMG_LATE_K` stays 3.0, CHARGE_T 2.0 and HOLD 3.0 (both already at their ceilings).
A factor is the share of 80,080 x the act's foe life (Content.STAGES hp 1.0, 1.5, 2.2, 3.0, 4.0), as Task 11 set it. The plan started at
1.0, 0.8, 1.1, 0.5, 0.5. The final shares are 1.0, 1.2, 1.1, 0.7, 0.8, all within 0.3-1.2.

| act | share before | share after | BOSS_LIFE before | BOSS_LIFE after |
|---|---|---|---|---|
| I | 1.0 | 1.0 | 80,080 | 80,080 |
| II | 0.8 | 1.2 | 96,096 | 144,144 |
| III | 1.1 | 1.1 | 193,793.6 | 193,793.6 |
| IV | 0.5 | 0.7 | 120,120 | 168,168 |
| V | 0.5 | 0.8 | 160,160 | 256,256 |

Cells are `run_cell.sh <tag> 4 mid <act index> <torment> 16`; the tag's N is the act index, so g4_a1 is Act II.

#### Boss fight length, mid Normal, 16 seeds (report.py median, seconds)

| act | start (g4_aN) | try 1 (g4_bN) | final | wins at the final life |
|---|---|---|---|---|
| I | 32.5 (g4_a0, no change) | | 32.5 (g4_a0) | 15/16 |
| II | 48.0 (share 0.8) | 56.5 (1.1) | 63.9 (g4_c1, 1.2) | 16/16 |
| III | 80.0 (g4_a2, 1.1) | not re-run | 80.0 | 16/16 |
| IV | 51.1 (0.5) | 79.0 (0.7, g4_b3) | 79.0 | 15/16 |
| V | 45.5 (0.5) | 82.8 (0.8, g4_b4) | 82.8 (83.7 on the 32-seed cell g4_f32) | 15/16 (29/32) |

Acts II-V now sit at 63.9, 80.0, 79.0 and 82.8 s, inside 60-90. Act II needs the 1.2 ceiling to clear 60 and the margin is small
(63.9). Fight length is not linear in life (II: 0.8 to 1.2 is x1.5 life for x1.33 time), so each act took two tries.
A4 went up, not below 0.5, so the A4 row read the brief asks for before a cut under 0.5 did not apply. At the start A4's fight was 51 s,
not the 162 s the plan quoted: Task 12's turn and the earlier tasks already shortened it.

#### Late damage

`DMG_LATE_K` stays 3.0, no cut. The cut can only make the game easier, and mid A5 Normal reads above 65% at 3.0 with the life placed
(15/16 at 16 seeds, 29/32 = 91% at 32 seeds, band 16-20/32). A3 also already reads 16/16, so under R27c no cut was allowed in any case.
CHARGE_T and HOLD are at their ceilings. The spec gap is reported to the owner: A5 Normal is about 25 points too easy, and no lever
left in this task's range closes it. Life at 1.2 (fight 90+ s) would cost the 60-90 s band.

#### Torment II, mid, 16 seeds, boss fight median (s)

| act | before (g4_t2_aN) | at the final life (g4_t2f_aN) | wins after |
|---|---|---|---|
| I | 49.5 | 49.5 | 16/16 |
| II | 68.3 | 95.7 | 16/16 |
| III | 121.0 | 121.0 | 16/16 |
| IV | 60.9 | 97.0 | 14/16 |
| V | 73.1 | 104.8 | 6/16 |

All at most 150 s. (Torment II A5 wins 6/16 belong to the Torment table, Tasks 14-15.)

#### Must not break (final constants)

| measure | band | result | met |
|---|---|---|---|
| fresh1 (g4_f1b, 32 seeds) | 16-20 of 32 | 23/32 | no, over by 3; Act I has no lever here, not tuned |
| fresh1 boss fight median | 65-89 s, >= 45 | 71.5 s (16 seeds: 70.2) | yes |
| mid A1 Normal (g4_a0) | >= 14 of 16 | 15/16 (boss fight 32.5 s) | yes |
| boss fight median, Acts II-V | >= 45 s | 63.9 / 80.0 / 79.0 / 82.8 | yes |
| mid A5 Normal | 16-20 of 32 | 29/32 | no, over (see Late damage) |
| mid A3 Normal | 15/16 at most before a cut | 16/16 | reported, no cut made |
| Torment II boss median | <= 150 s | at most 121.0 | yes |

fresh1's Act I boss fight split (g4_f1b, 32 runs): 24 reached the boss, 23 won and 1 died to the Stage Tyrant; 8 died before it. Act I
life and its summon did not change in this task, so the 23/32 is Task 8b's reading, not new difficulty.

#### R27f reads at the final constants (read only)

`run_matrix.sh g4_mx 4 4` plus the 32-seed A5 cell (g4_f32):
- Lockdown deaths pooled, mid Normal-Torment II: 4 of 8 deaths. Fewer than 12 deaths, so the bar is at most 3: not met, one over.
- Lockdown timeouts: Normal 19/97, Torment I 17/35, Torment II 16/36 (pooled 52/168 = 31%; the matrix alone 36/106 = 34%).
- Owner's measure, mid A5 Normal (g4_f32): median foes on screen 39 from 240 s to the boss, 3% of samples under 10, 38 inside a Lockdown.

### Goal 5: the Torment tiers (Task 15)

Tools: `bal_sim.gd tiers` (Acts I, III, V x Torment III-VI x seeds, mid profile, restart-safe), `tools/balance/run_tiers.sh <tag> <nshards> <seeds>`
and `report.py`'s `tier_table` (wins/n, rate and median boss fight per act and tier; `!` marks a rise of more than 1/8 over the tier below).

Lever (R30): `Content.TORMENT_CAMPAIGN`, each value within 0.2 of its starting value, damage before life. Starting values: hp 1.0 / 1.35 / 1.7 / 2.1 /
2.6 / 3.2 / 3.9, dmg 1.0 / 1.1 / 1.2 / 1.3 / 1.4 / 1.5 / 1.6.

Mid A5, 16 seeds (T0 is g4_b4, 15/16):

| tag | T1 hp / dmg | T2 hp / dmg | T1 wins | T2 wins |
|---|---|---|---|---|
| g5_a5_t1, g5_a5_t2 | 1.35 / 1.1 | 1.7 / 1.2 | 9/16 | 10/16 |
| g5b_a5_t1, g5b_a5_t2 | 1.35 / 1.3 | 1.7 / 1.4 | 9/16 | 10/16 |
| g5c_a5_t1, g5c_a5_t2 | 1.55 / 1.3 | 1.9 / 1.4 | 9/16 | 8/16 |

Bands: A5 Torment I 6 or 7 of 16, Torment II 4 of 16. Both are unmet at all three settings (T1 9/16 each time; T2 10, 10, 8), and the +0.2 ends
moved neither beyond 16-seed noise. No result was within one win of an edge, so there was no 32-seed run. Result: BLOCKED for those two bands.

The bands are parked with the owner together with the A5 Normal question (R28): Torment I and II scale the same act whose Normal is 15/16 against
a band of 8-10, and DMG_LATE_K multiplies every tier. Task 18 re-reads both bands after the owner's pick.

The table is back at the starting values (R31): the ends moved no band, and they left the table out of order (T2 dmg 1.4 above T3 dmg 1.3).
The starting values are measured on all three acts (g5_a0_t1/t2, g5_a2_t1/t2, g5_a5_t1/t2). The pin in `_rules_tests()` is back with them.

Final tier table (T0: g5_a0_t0, g5_a2_t0, g4_b4; T1-T2 the starting-value cells above; T3-T6 g5_tiers). Rechecked on every adjacent pair: no tier
rises by more than 1/8 (A1 T0 to T1 and A3 T4 to T5 are exactly 1/8; A5 T1 9/16 to T2 10/16 is 1/16; A5 T2 to T3 10/16 to 5/8 is 0).

| act | T0 | T1 | T2 | T3 | T4 | T5 | T6 |
|---|---|---|---|---|---|---|---|
| A1 | 7/8 | 8/8 | 8/8 | 8/8 | 8/8 | 8/8 | 8/8 |
| A3 | 8/8 | 8/8 | 8/8 | 7/8 | 7/8 | 8/8 | 6/8 |
| A5 | 15/16 | 9/16 | 10/16 | 5/8 | 4/8 | 3/8 | 3/8 |

Boss fight medians (s), T0 to T6: A1 36.0 / 29.2 / 37.0 / 72.0 / 59.6 / 55.0 / 77.7; A3 72.5 / 103.1 / 84.9 / 153.1 / 143.0 / 136.9 / 176.3;
A5 82.8 / 109.5 / 127.2 / 140.4 / 141.5 / 232.8 / 125.5. Through Torment II all are at most 127.2 s (met).

`run_matrix.sh g5_mx2 4 4` at the starting values (g5_mx was measured at the +0.2 ends), mid, 20 runs a tier: Lockdown timeouts / started
Normal 3/35, Torment I 10/35 (29%), Torment II 5/34 (15%); wave split w1/w2/w3 (mini-champion alive) Normal 0/0/3 (2), T I 0/2/8 (5), T II 0/1/4 (4).
Pooled (mid, Normal-Torment II): timeouts 18/104, Lockdown deaths 2/7. Torment I is over 25% and has no lever here (TIME and MINI_HP are closed).

### Release re-measure (Task 18)

Measured on the release tree. Two constants moved in this task, both under R34b (a measure that met in its own task and missed now); see "Rulings" below.
All boss-fight medians are over won fights only (report.py's). Tags are in `build/balance/` (scratch, not committed):

| tag | command |
|---|---|
| r13_mx, r13_mx2 | `run_matrix.sh <tag> 4 4` (mx2 after the two rulings) |
| r13_f1 | `run_fresh1.sh r13_f1 4 16` |
| r13_tiers, r13_tiers2 | `run_tiers.sh <tag> 4 8` (tiers2 after the Torment IV ruling) |
| r13_a5, r13_a5x, r13_a5w | `run_cell.sh r13_a5 4 mid 4 0 16`, `r13_a5x` the same at 32 seeds, `r13_a5w` = `... 16 0` (Warden only) |
| r13_a5t1, r13_a5t2 | `run_cell.sh <tag> 4 mid 4 1 16`, `... 4 2 16` |
| r13_n0-r13_n3 | `run_cell.sh r13_n<a> 4 mid <a> 0 16` (Acts I-IV Normal); r13_m1, r13_m3, r13_m3b the same for Acts II and IV at 32 seeds |
| r13_u0-r13_u4 | `run_cell.sh r13_u<a> 4 mid <a> 2 16` (Torment II, every act; u3b = Act IV after the ruling) |
| r13_v3-r13_v6 | `run_cell.sh r13_v<t> 4 mid 4 <t> 16` (Act V Torment III-VI at 16 seeds); r13_w4a, r13_w4b are the Torment IV trials |

#### Measures

The 0.12.1 column is the 0.12.1 record where it has one; otherwise the "Baseline (0.12.2 code)" section above (0.12.2 is 0.12.1's gameplay plus the
rename), marked (0.12.2). The owner has since ruled (15 Dec 2026): Act V's late damage is `DMG_LATE_K` 3.5 (section "Owner's calls (15 Dec 2026): DMG_LATE_K 3.5" below). Where a row below carries
a K 3.5 figure it says so; a figure marked "(at K 3.0, before the owner's call; see Owner's calls)" is the Task 18 reading, kept as the before. Act I and fresh1 are
unchanged by K (identical per seed, r14_a1), so their figures stand. The R28/R31c/R32d marks are now the K 3.5 results in the rows.

| Measure | Target | 0.12.1 / 0.12.2 | 0.13 | Met |
|---|---|---|---|---|
| Mid A1 Normal wins | >= 14 of 16 | 15/16 | 16/16 (r13_n0) | yes |
| Mid A3 Normal wins | about 70% (15/16 allowed) | 14/16 | 15/16 (r14_a3, K 3.5; was 16/16, r13_n2, at K 3.0, before the owner's call) | yes at K 3.5 (15/16 is allowed) |
| Mid A5 Normal wins | 8-10 of 16 (16-20 of 32) | 8/16 (0.12.2) | 12/16 (r14_a5); 21/32 (r14_a5x), at DMG_LATE_K 3.5 (owner's call, 15 Dec 2026; was 13/16 and 24/32 at 3.0) | not met: 2 over on 16, 1 over on 32; the owner's 3.5 is the last Act V lever, no more tuning |
| Mid deaths | most after 5:00 | 88% of 8 (0.12.2) | 100% (r13_a5, r13_a5x), 75% of 4 (matrix), at K 3.0, before the owner's call; not re-read at K 3.5 | yes (at K 3.0) |
| fresh1 wins | 8-10 of 16 | 10/16 | 12/16 (r13_f1) | no, over by 2. Act I got easier, not harder. Its first two minutes are identical: every row's level-up times before 120 s equal g1_f1's (16 of 16) |
| Kills a run, cell median | <= 13,200 | 7776 (0.12.2) | at most 9098 (matrix), 8701 (single cells), at K 3.0, before the owner's call; not re-read at K 3.5 | yes (at K 3.0) |
| Berserk, share of mid time | 8-20% | 10.5% (0.12.2) | 10.5% matrix (r14_mx), 9.8% (r14_a5), 9.9% (r14_a5x), at K 3.5 (was 10.6% matrix, 11.9% r13_a5 at K 3.0) | yes |
| Volleys per Mortar / lines per Firebrand | >= 1 / >= 0.5 | 1.64 / 0.73 (0.12.2) | 1.65 / 0.97 matrix (r14_mx), A5 1.84 / 1.01 (r14_a5), at K 3.5 (was 1.78 / 1.03 matrix, A5 1.71 / 0.99 at K 3.0) | yes |
| Boss fight, Acts II-V and fresh1 | median >= 45 s | 125.7 (A5, 0.12.2) | at least 52.8 in every Normal 16- and 32-seed cell at K 3.5 (Act II, r14_a2; see goal 4); fresh1 68.6 (r13_f1; Act I, unchanged by K). At K 3.0 the least was 55.2 (r13_n1), and the 4-seed matrix cells read A2 44.2 and A5 48.8 (r13_mx2, K 3.0; the measure is on 16 seeds) | yes |
| late_bench, sim + view, High / Medium | within +5% of 0.12.2 | | -10.5% / -6.6% (plain); -12.8% / -11.6% (LATE_EDGE=1) | yes |
| Goals 1, 2: mid A5 Normal on screen, 4:00 to the boss (shrouded included) | median >= 40; <= 20% under 10 | 15; 38% (0.12.2) | 38; 3% (r14_a5, 16); 39; 3% (r14_a5x, 32), at K 3.5 (was 37 and 39 at K 3.0, r13_a5, r13_a5x) | median not met (1 short on 32 seeds; R17 carried), share yes |
| Goal 1: the same, outside Lockdowns | median >= 40; <= 20% under 10 | 20; 25% (0.12.2) | 43; 2% (16); 46; 2% (32), at K 3.5 (was 41 and 44 at K 3.0) | yes |
| Goal 1: unshrouded on screen, same window | reported | 15 (0.12.2) | 19 (16); 21 (32); 22 outside Lockdowns (32), at K 3.0, before the owner's call; not re-read at K 3.5 | reported |
| Goal 2: on screen while a wave runs, mid Acts II-V Normal | median >= 25 | 7 (A5, 0.12.2) | A2 31, A3 33, A4 31, A5 36 (r14_a2-r14_a5, K 3.5; was 32 pooled, A2 28, at K 3.0) | yes |
| Goal 2: deaths inside a Lockdown, mid matrix Normal-Torment II | <= 25% (fewer than 12 deaths: at most 3) | 18/22 (82%) | 3/5 matrix, pooled with r14_a5x 6/16 (38%), at K 3.5 (was 1/4 matrix and 5/12, 42% pooled at K 3.0) | no (carried from Tasks 8, 13) |
| Goal 4: mid Normal boss fight, Acts II-V | median 60-90 s | 95, 62, 162, 155 (the spec's 0.12.1 fights, A2-A5) | K 3.5: A2 52.8, A3 76.8, A4 60.2, A5 67.8 (16 seeds; A5 83.8 on 32). At K 3.0 (before the owner's call): A2 55.2 (16; 60.0 on 32), A3 82.2, A4 72.8 (32), A5 67.7 (16; 81.8 on 32) | A2 no, 7 s under at K 3.5; the rest yes |
| Goal 4: mid Torment II boss fight, every act | median <= 150 s | | A5 136.7 (r14_a5t2, K 3.5); matrix A2 94.5, A3 85.8, A4 69.3, A5 130.8 (r14_mx). At K 3.0 (before the owner's call): A1 39.7, A2 87.2, A3 116.2, A4 93.8, A5 121.4 | yes |
| Goal 5: mid A5 Torment I wins | 6-7 of 16 | not measured | 8/16 (r14_a5t1), at DMG_LATE_K 3.5 (was 11/16) | not met, 1 over (was 4 over) |
| Goal 5: mid A5 Torment II wins | 4 of 16 | 3/16 (0.12.1) | 12/16 (r14_a5t2), at DMG_LATE_K 3.5 (was 11/16) | not met, 8 over (one more than before; within 16-seed noise) |
| Goal 5: Torment III-VI, Acts I, III, V | no rise over one run in eight | | K 3.5: 8 seeds (r14_tiers) two flags, A3 T4 6/8 to T5 8/8 and A5 T5 1/8 to T6 3/8; A5 on 16 seeds (r14_v3-v6) 6, 5, 4, 3 of 16, no rise. At K 3.0 (before the owner's call): A1 and A3 none; A5 on 16 seeds 5, 7, 4, 5 of 16; one 8-seed flag, T5 1/8 to T6 3/8 | yes on 16 seeds; 8 seeds no, two flags (the rulings below are the K 3.0 flag) |
| Goal 6: near-white pixels, late frames | <= 15% | 20-54% before; 12.0-37.5% at 2d4b5fe (median 30.6) | after r1 5.3-37.8%, after r2 4.1-37.7%; with the owner's quieter threat warnings (0.13 calls, Task 3) 4.4-26.4% (median 15.5, 7 of 16 frames under 15%; late_bench 19.0, 25.4) | not met on every frame; what stays white is mostly not a threat warning (ice veins, lightning, runes, pale foes), and the readability floors hold; see docs/OPTIMIZATION.md goal 6 |
| Goal 3: threat icons, colours and sounds | no balance measure | | unit group `faces` | n/a |

Act V on the wins rows, at K 3.0 (Task 18, before the owner's call): Normal 13/16 and 24/32, Torment I 11/16 and Torment II 11/16 all read above their bands. At the
owner's K 3.5 they read Normal 12/16 and 21/32, Torment I 8/16, Torment II 12/16: still above their bands, and 3.5 is the last Act V lever, so they stay as reported.
Mid A5 Normal on 32 seeds at K 3.0 (r13_a5x): median foes on screen 39, 3% of samples under 10, 37 inside a Lockdown; Lockdown timeouts 18/62.

Final-review fixes (R12, breaches turned into the open view; K 3.0): r13f_a5 (`run_cell.sh r13f_a5 4 mid 4 0 16`) 13/16, boss fight 71.2 s (r13_a5: 13/16, 67.7); r13f_a1 (`run_cell.sh r13f_a1 4 mid 0 0 16`) 16/16, boss fight 35.3 s (r13_n0: 16/16, 25.6; won fights 11-235 s in both). No measure moved across its line.

#### Carried items (R34c)

- R17, the owner's on-screen median for mid A5 Normal from 4:00 to the boss: 38 on 16 seeds and 39 on 32 at K 3.5 (r14_a5, r14_a5x); at K 3.0 it was 37 (r13_a5, 16 seeds;
  matrix cell 33 on 4 seeds) and 39 on 32 seeds (r13_a5x). Earlier tasks read 38-39 against the >= 40 target. Not met, 1 short on 32 seeds. Outside Lockdowns it is 43 on 16 seeds and 46 on 32 (K 3.5), so the gap is the
  Lockdown seconds (37 inside one, at K 3.0).
- Act II's Normal boss fight: 63.9 s at Task 13 (16 seeds, share 1.2); 52.8 s at K 3.5 on the same 16 seeds (r14_a2); at K 3.0 it was 55.2 s (r13_n1) and 60.0 s on 32 (r13_m1). The 3.0 change was
  sampling noise (Task 16 stopped drawing the plain damage numbers from 4:00 on, which can shift the unseeded random draws; the won fights
  range 16 to 139 s in r13_n1). Act II is at its 1.2 ceiling, so there is no lever.
- Torment I Lockdown timeouts: 29% at Task 15 (10/35); 43% in the matrix at K 3.0 (15/35, r13_mx2; at K 3.5 it is 9/35 = 26%, r14_mx; Normal 5/35 = 14%, Torment II 9/34 = 26%); pooled with the A5 cell
  (matrix Acts I-IV + r13_a5t1) 23/58 = 40%. The bar is 25%, not met. TIME and MINI_HP are closed (Tasks 8, 15). Lockdown timeouts pooled mid Normal-Torment II
  in the matrix: 29/104 (28%).

#### Rulings (R34b; measured at K 3.0, before the owner's call)

Two measures that had met in their own task missed now. Both got one change within the spec's ranges and one re-run.

- **Act IV Normal boss fight.** 79.0 s at Task 13; 53.3 s now (r13_n3, 16 seeds), 56.8 s on 32 (r13_m3). `Bosses.BOSS_LIFE` Act IV share 0.7 to 0.8
  (168,168 to 192,192; the range is 0.3-1.2): 72.8 s on 32 seeds (r13_m3b), 32/32 wins. Act IV Torment II after it: 93.8 s, 14/16 (r13_u3b), at most 150. The
  pin in `_boss_tests` now reads 0.8. The shares are 1.0, 1.2, 1.1, 0.8, 0.8.
- **Act V Torment IV rose over Torment III.** On 16 seeds T3 5/16 and T4 10/16 (r13_v3, r13_v4): a rise of 5/16, over 1/8. `Content.TORMENT_CAMPAIGN[4]` took
  damage 1.4 to 1.5 (within 0.2, damage first): 11/16 (r13_w4a), no change. Then life 2.6 to 2.8 (within 0.2): 7/16 (r13_w4b). The table stays in order
  (T4 life 2.8 under T5's 3.2; T4 damage 1.5 equal to T5's, not above). Torment III-VI on 16 seeds, Act V: 5, 7, 4, 5 of 16, no rise over 2/16. The
  pin in `_rules_tests` now reads hp 2.8 and dmg 1.5 for T4. Acts I and III at T4 stayed 8/8 (r13_tiers2). The 8-seed run still flags A5 T5 1/8 to T6 3/8 (r13_tiers2);
  T5 is the low point (the 16-seed cells read T5 4/16, T6 5/16), so no constant moved for it.

Act II's boss fight (55.2 s on 16 seeds, 60.0 s on 32) has no ruling: its share is at the 1.2 ceiling and no other constant of this plan sets a fight's length.
It is reported as at the edge of the band.

#### Rulings from Tasks 6, 8, 13 and 15 (summary)

- Task 6 (goal 1): DMG_LATE_K 2.4, GATHER_IN 52, HOLD 3.0, CHARGE_K 1.2, CHARGE_T 1.75, EDGE_T 240; HOLD 2.5 was checked (R7) and rejected (screen median 39).
- Task 8 (goal 2): STREAM_T 10, BREACHES [2, 2, 3, 3, 3], WAVES 54/66/78, LOCK_SUPPLY 0.5, MINI_HP 2.0 to 1.0, DMG_LATE_K back to 3.0, CHARGE_T 2.0; the
  champion steps out first (the owner's call). Lockdown timeouts stayed over 25%, unmet.
- Task 13 (goal 4): BOSS_LIFE shares 1.0 / 1.2 / 1.1 / 0.7 / 0.8 (0.8 for Act IV from this task); DMG_LATE_K stays 3.0, no cut (A3 already 16/16, R27c).
- Task 15 (goal 5): TORMENT_CAMPAIGN at its starting values (R31), moved within 0.2 and back, no band moved; Torment I-II unmet and parked.

## Owner's calls (15 Dec 2026): DMG_LATE_K 3.5

The owner raised Act V's late damage from 3.0 to 3.5 (`World.DMG_LATE_K`, `world.gd`). Nothing else moved: no other constant, no table. The late term is
1 + K x act / 4 x (clock share), so at the boss's arrival the foe-damage multiplier is 1 + K x act / 4 with act 1-4 for Acts II-V: Act II 1.88 (1.75 at 3.0),
Act III 2.75 (2.50), Act IV 3.63 (3.25), Act V 4.50 (4.00); Act I stays 1.0. Acts II-IV move with it, so they were measured again, not only Act V. Pin: `_calls_tests()` ("Act V late damage is the owner's 3.5"); the existing R52 check reads the
constant symbolically. Tags are in `build/balance/` (scratch, not committed). The bot harness is deterministic, so every cell is the same per seed on an unchanged tree.

| tag | command | tree |
|---|---|---|
| r13f_a1, r13f_a5 | `run_cell.sh <tag> 4 mid 0 0 16`, `... 4 0 16` | 79430ef (K 3.0, the baselines; 29a4a46 changed tests only) |
| r14b_a2, r14b_a3, r14b_a4 | `run_cell.sh <tag> 4 mid 1 0 16`, `2`, `3` | 29a4a46 (K 3.0) |
| r14_a1 | `run_cell.sh r14_a1 4 mid 0 0 16` | K 3.5 |
| r14_a2-r14_a5 | `run_cell.sh r14_a<n> 4 mid <n-1> 0 16` | K 3.5 |
| r14_a5x | `run_cell.sh r14_a5x 4 mid 4 0 32` | K 3.5 |
| r14_a5t1, r14_a5t2 | `run_cell.sh <tag> 4 mid 4 1 16`, `... 4 2 16` | K 3.5 |
| r14_mx | `run_matrix.sh r14_mx 4 4` | K 3.5 |
| r14_tiers | `run_tiers.sh r14_tiers 4 8` | K 3.5 |
| r14_v3-r14_v6 | `run_cell.sh r14_v<t> 4 mid 4 <t> 16` (Act V Torment III-VI at 16 seeds) | K 3.5 |

The "before" for Torment I and II, the 32-seed Act V cell, the matrix and the tiers are the Task 18 cells (r13_a5t1, r13_a5t2, r13_a5x, r13_mx2, r13_tiers2), measured
at 3.0 on the Task 18 tree; only Acts I and V (r13f_*) and Acts II-IV (r14b_*) were re-run on the release tree before the change.

### Act I identity

r14_a1 against r13f_a1, all 16 seeds: won, t and kills identical on every row (16 of 16). Act I's multiplier is exactly 1, so the change cannot touch it.

### Mid Normal, Acts II-V, 16 seeds (before at K 3.0, after at 3.5)

| act | wins before | wins after | boss fight median before (s) | after (s) |
|---|---|---|---|---|
| A2 | 16/16 (r14b_a2) | 16/16 (r14_a2) | 60.0 | 52.8 |
| A3 | 16/16 (r14b_a3) | 15/16 (r14_a3) | 73.4 | 76.8 |
| A4 | 16/16 (r14b_a4) | 15/16 (r14_a4) | 75.3 | 60.2 |
| A5 | 13/16 (r13f_a5) | 12/16 (r14_a5) | 71.2 | 67.8 |
| A5, 32 seeds | 24/32 (r13_a5x, Task 18 tree) | 21/32 (r14_a5x) | 81.8 | 83.8 |

Fights are medians over won fights. Acts III and IV each lose one win, Act V loses one on 16 seeds and three on 32.

### Against the measures

| Measure | Target | Before | After (K 3.5) | Met |
|---|---|---|---|---|
| Mid A3 Normal wins | at least 11/16 (the stop bar of this task) | 16/16 | 15/16 (r14_a3) | yes |
| Mid A5 Normal wins | 8-10 of 16 (16-20 of 32) | 13/16; 24/32 | 12/16; 21/32 | no: 2 over on 16, 1 over on 32 |
| Mid A5 Torment I wins | 6-7 of 16 | 11/16 | 8/16 | no: 1 over |
| Mid A5 Torment II wins | 4 of 16 | 11/16 | 12/16 | no: 8 over |
| Boss fight, mid Normal Acts II-V | median >= 45 s | 60.0 / 73.4 / 75.3 / 71.2 (A2-A5) | 52.8 / 76.8 / 60.2 / 67.8; A5 83.8 on 32 | yes (lowest 52.8) |
| Goal 4: boss fight, mid Normal Acts II-V | median 60-90 s | A2 60.0, A3 73.4, A4 75.3, A5 71.2 | A2 52.8 (under 60), A3 76.8, A4 60.2, A5 67.8 (83.8 on 32) | A2 no, 7 s under; the rest yes |
| Goal 4: mid Torment II boss fight | median <= 150 s | A5 121.4 | A5 136.7 (r14_a5t2); matrix cells A2 94.5, A3 85.8, A4 69.3, A5 130.8 | yes |
| Foes on screen, 4:00 to the boss, mid A5 Normal | median >= 40; <= 20% under 10 | 38; 3% (r13f_a5, 16); 39; 3% (r13_a5x, 32) | 38; 3% (r14_a5, 16); 39; 3% (r14_a5x, 32) | median no (1 short on 32, as before); share yes |
| Foes on screen outside Lockdowns, A5 | median >= 40; <= 20% under 10 | 42; 2% (16); 44; 2% (32) | 43; 2% (16); 46; 2% (32) | yes |
| Berserk, share of mid time | 8-20% | 10.6% matrix; 9.5% (r13f_a5) | 10.5% matrix (r14_mx); 9.8% (r14_a5), 9.9% (r14_a5x) | yes |
| Volleys per Mortar / lines per Firebrand | >= 1 / >= 0.5 | 1.78 / 1.03 matrix | 1.65 / 0.97 matrix (A5 1.84 / 1.01, r14_a5) | yes |
| Goal 2: on screen while a wave runs, mid Acts II-V Normal | median >= 25 | 32 pooled | A2 31, A3 33, A4 31, A5 36 | yes |
| Goal 2: deaths inside a Lockdown, mid Normal-Torment II (matrix + r14_a5x) | <= 25% (12 or more deaths: share) | 5/12 (42%) | 6/16 (38%) | no (carried; matrix alone 3/5) |
| Lockdown timeouts, mid Normal-Torment II (matrix + r14_a5x) | reported | 47/166 (28%) | 39/164 (24%) | reported |
| Lockdown timeouts by tier, matrix | Torment I <= 25% | Normal 5/35 (14%), T I 15/35 (43%), T II 9/34 (26%) | Normal 4/35 (11%), T I 9/35 (26%), T II 9/33 (27%) | T I no, 1 point over (9 of 35 is 25.7%) |
| Goal 5: Torment III-VI, no rise over one run in eight | none over 1/8 | A1 and A3 none; A5 on 16 seeds none; 8 seeds: one flag | 8 seeds (r14_tiers): two flags, A3 T4 6/8 to T5 8/8 and A5 T5 1/8 to T6 3/8; A5 on 16 seeds (r14_v3-v6): 6, 5, 4, 3 of 16, no rise | 16 seeds yes; 8 seeds no, two flags |

Notes:
- The two 8-seed flags are 2 of 8 and no tier of Act V rises on 16 seeds. A3 T4 is a dip (6/8) that T5 climbs out of (8/8), so the wins return to where they were. A5 T5 to T6 (1/8 to 3/8) is the other flag, at Task 18 and again now: a
  late rise from the low point, after which the tiers stay low. They are not the same shape.
  A3 has no 16-seed cell, so that flag stands as measured.
- Act I changed by nothing, Act II's fight shortened by 7 s (60.0 to 52.8): it is under the 60-90 s goal-4 band and over the 45 s floor.
- Act III Normal stays at 15/16 (above the stop bar of 11/16) and no mid Normal boss fight median for Acts II-V fell under 45 s.
- Nothing was tuned. The misses (Act V Normal and Torment I and II wins above their bands, Act II's fight under 60 s, the Lockdown death share, Torment I's Lockdown
  timeouts a point over, two 8-seed tier flags) are reported to the owner with the numbers above.
