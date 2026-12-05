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
