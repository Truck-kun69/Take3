# 0.12.1 Closed-Test Fixes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship 0.12.1-alpha: the approved wave 1 of the round 6 review, so the build is fair for a 12-20 tester closed test.

**Architecture:** Eleven small, independent changes in the existing GDScript sim (godot/scripts/sim), view
(godot/scripts/render3d), UI (godot/scripts/ui) and autoloads (godot/scripts/autoload), each with unit tests in one
new test group, then a balance re-measure and the release.

**Tech Stack:** Godot 4.7.2 GDScript (typed), the project's headless unit runner, the bot balance matrix
(tools/balance), xvfb + lavapipe captures, tools/gate_check.py.

**Spec:** docs/superpowers/specs/2026-12-09-closed-test-fixes-design.md

## Global Constraints

- Godot binary: `~/toolchains/godot/godot`. Anything that launches Godot uses a fresh profile:
  `XDG_DATA_HOME=$(mktemp -d)`; the gate also needs `godot/export_templates` symlinked into that profile.
- Unit tests: `XDG_DATA_HOME=$(mktemp -d) ~/toolchains/godot/godot --headless --path godot res://tests/tests.tscn -- unit`
  ends `== N passed, 0 failed ==`. The new tests live in one group `_closed_test_tests()` in godot/tests/run_tests.gd,
  called from the `unit` list and runnable alone with `-- closed`; assert with the existing `ok(cond, what)`.
- Act I and a first run (fresh1) must not get harder; no new fal or ElevenLabs calls (the gate's spend check stays
  green); no edits to release keys, signing or CI secrets.
- Measures (the matrix): mid A1 Normal >= 85%; mid A3 Normal ~70%; mid A5 Normal 50-65% on 16 seeds; mid A5 Torment II
  <= 35%; most mid deaths after 5:00; fresh1 8-10 of 16; boss fight median >= 45 s; kills per run <= 13.2k; Berserk
  8-20% of mid time; median >= 1 volley per Mortar and >= 0.5 lines per Firebrand a run.
- late_bench at High must not regress: compare 3 runs before and 3 after on the same machine; the median sim+view may
  not rise more than 5%.
- Player-facing copy: plain words, one idea a sentence, the existing STEPS / HOW_TO style; no em dashes.
- Every commit ends with the two trailer lines:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and
  `Claude-Session: https://claude.ai/code/session_01QjPnSomcjUBBVFw4r9fZio`. No model names anywhere else.
- Branch `claude/zealous-einstein-4qh7dn`; commit per task; never force-push or rebase.

## Review Focus

- Ice that thaws under a standing hero or foe: the hero drops back to the old (wading or bed) height the frame the
  cell thaws, with no pop above the surface. (Task 1 test: `stand_y` after `frozen.erase`.)
- A toast repeated after its plate has faded: a new plate appears; "x2" only joins a plate still on screen.
  (Task 3 test.)
- A full Fury meter that is never spent (the run ends, the boss arrives, a Lockdown starts): it stays READY and no
  Berserk starts without an execution; a new run starts at 0. (Task 5 test.)
- The first save on a new install (no profile yet) and a write that fails mid-flush: no .bak error on the first; the
  .bak keeps the last good profile on the second. (Task 8 test.)
- Profiles from 0.12.0: weapons unlocked under the old goals stay unlocked; the new stats default to 0; a play log
  starts empty and Copy report says so. (Task 7 and Task 8 tests.)

---

### Task 1: Standing on liquids

**Files:**
- Modify: `godot/scripts/render3d/world_view_3d.gd` (hero height `_hero_height` ~1456, the hero blob ~1428, foe heights
  ~1219-1229, exile heights in `_exiles`)
- Modify: the telegraph/zone decal path in `godot/scripts/render3d/fx_3d.gd` (`_decals`, ~868-911, and the mark
  shader that follows the ground, ~202)
- Test: `godot/tests/run_tests.gd` (`_closed_test_tests`)

**Interfaces:**
- Produces: `WorldView3D.stand_y(p: Vector2) -> float`: `ground_y(p)`, raised to `w.terrain.level` when
  `w.terrain.liquid != "none"`, the cell at p is frozen (`w.terrain.is_frozen(p)`) and the ground there is below the
  level. Used for the hero, the hero blob, exiles and bosses. The foe loop does the same with a cheap test first
  (only when its `gy < level` does it look up the frozen cell).
- Produces: decal/zone placement never below the liquid surface: a zone or ring vertex over any liquid cell
  (frozen or not, water, lava or void) sits at `max(ground, level)`.

- [ ] **Step 1: Write the failing tests** in `_closed_test_tests()`:
  `stand_y on a frozen deep cell == terrain.level`, `stand_y on the same cell after frozen.erase == ground_y`,
  `stand_y on dry land == ground_y`, `stand_y with liquid "none" == ground_y`, and a test that the zone height helper
  you add for decals returns `>= level` over an unfrozen deep cell. Build the world with an Act V stage
  (`Content.STAGES` index 4) and pick a DEEP cell from `w.terrain.cell_type`.
- [ ] **Step 2: Run `-- closed`; expect the new tests to FAIL** (no `stand_y`).
- [ ] **Step 3: Implement `stand_y` and use it** for the hero, blob, exiles and bosses; add the foe-loop check; make
  the Lockdown ring and every hostile zone sit at `max(ground, level)` over liquid.
- [ ] **Step 4: Run `-- closed` and the full `-- unit`; expect PASS.**
- [ ] **Step 5: Visual check:** stage a frame in Act V with the hero on a frozen deep cell inside a Lockdown ring that
  crosses the lake (a script in the scratchpad, not the repo, using the capture scenes' launch pattern). The hero's
  body and the ring's band must be visible. Save before/after PNGs to the scratchpad and name them in the report.
- [ ] **Step 6: late_bench, 3 runs, compare with 3 runs before the change** (Global Constraints).
- [ ] **Step 7: Commit** `fix: the hero, foes and hostile zones stand on frozen water and above liquid surfaces`.

### Task 2: The seal's exit

**Files:**
- Modify: `godot/scripts/sim/world.gd` (`add_seal` ~1539-1553; add `SEAL_COL`), the seal's drawing in
  `godot/scripts/render3d/overlay_3d.gd` or `fx_3d.gd` (wherever SEAL_TAG is drawn) and the Classic 2D view if it
  draws the seal from its colour.
- Test: `run_tests.gd`

**Interfaces:**
- Produces: `World.seal_gap_dir() -> Vector2`: a unit vector along the view's long axis (landscape: world x, either
  sign; portrait: world y), rotated by a jitter of at most 15 degrees, from `rng`. `add_seal` uses it.
- Produces: `World.SEAL_COL: Color`, a violet clearly apart from `Content.WARN` (the Lockdown ring and Mortar marks).

- [ ] **Step 1: Failing tests:** over 100 seals in a landscape view, `abs(gap_dir.x) >= cos(deg_to_rad(15))`; in a
  portrait view (view_poly taller than wide), `abs(gap_dir.y) >= cos(deg_to_rad(15))`; both signs occur;
  `SEAL_COL` differs from `Content.WARN` by at least 0.25 in hue or 0.3 in RGB distance; the seal's tele colour is
  SEAL_COL.
- [ ] **Step 2: Run; expect FAIL.**
- [ ] **Step 3: Implement**; mark the gap's two ends (short chevrons or posts in SEAL_COL) where the seal is drawn.
- [ ] **Step 4: Run `-- closed` and `-- unit`; PASS.**
- [ ] **Step 5: Capture** a staged seal in landscape (as review6's close_seal) before and after; the gap must be on
  screen at arming. PNGs to the scratchpad.
- [ ] **Step 6: Commit** `fix: the seal's gap faces along the screen and the seal has its own colour`.

### Task 3: HUD clean-up

**Files:**
- Modify: `godot/scripts/ui/hud.gd` (`show_toast` ~208; the banner placement ~282), `godot/scripts/sim/world.gd`
  (flask-2 toast ~887; `MAX_TEXTS` ~3305 and the text add path ~3315-3344), `godot/scripts/ui/coach.gd` (panel
  placement ~138-143, ~266-270), the subtitles node (`Subtitles`, `run_foot`/`RUN_ROOM`).
- Test: `run_tests.gd`

**Interfaces:**
- Produces: `Hud.show_toast(t, c)` merges into the newest live plate when its text is the same, which then reads
  "<text>  x<N>"; at most 4 plates.
- Produces: `World.MAX_TEXTS == 12`; a tier-3 reaction label equal to a live one within 160 units refreshes that one
  instead of adding.
- Produces: the flask-2 toast fires on the first drink of each flask id in a run only (`_flask_named: Dictionary`).
- Produces: in a landscape run (`vs.x >= vs.y`), the coach panel and the run subtitles are placed in a band whose top
  is under the top HUD row (timer, XP bar, boss bar) and whose height is at most 22% of the screen; the boss banner's
  top is below the boss bar's bottom. Portrait keeps today's placement.

- [ ] **Step 1: Failing tests:** five equal toasts give one plate reading "x5"; two different toasts give two plates;
  a toast equal to one whose plate was freed gives a new plate; six different toasts leave 4 plates; drinking flask 2
  three times emits its toast once; 40 hits leave at most 12 texts; two equal reaction labels 50 units apart leave
  one; in a 2340x1080 run layout the coach panel rect and the subtitles rect lie within y <= 0.32 * vs.y and do not
  intersect the timer, XP bar or boss bar rects; the banner rect's top >= the boss bar rect's bottom.
- [ ] **Step 2: Run; expect FAIL.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run `-- closed` and `-- unit`; PASS** (update any older test that pinned the old placement or
  MAX_TEXTS, saying why in the report).
- [ ] **Step 5: Capture** the landscape UI tour (tests/ui_shots or the scenes review6 used) and an Act V frame with a
  tip showing; PNGs to the scratchpad.
- [ ] **Step 6: Commit** `fix: tips and subtitles leave the fight, repeated messages merge, fewer world texts`.

### Task 4: Low life shows through Berserk

**Files:**
- Modify: `godot/scripts/render3d/fx_3d.gd` (the Berserk edge, ~222-266), `godot/scripts/ui/hud.gd` (vignette ~53,
  ~380; the life globe)
- Test: `run_tests.gd`

**Interfaces:**
- Produces: `FX3D.berserk_edge_alpha(berserk: bool, life_frac: float) -> float`: 0 when not in Berserk; full when
  life is at or above the HUD's low-life threshold; at most 0.3 of full below it.
- Produces: the life globe pulses (scale or brightness, 1.5-3 Hz) below the low-life threshold, Berserk or not.

- [ ] **Step 1: Failing tests:** `berserk_edge_alpha(true, 1.0) == full`, `(true, 0.2) <= 0.3 * full`,
  `(false, x) == 0`; the globe's pulse amount is 0 at full life and > 0 at 0.2.
- [ ] **Step 2: Run; expect FAIL.** **Step 3: Implement.** **Step 4: `-- closed`, `-- unit`; PASS.**
- [ ] **Step 5: Capture** the Berserk frame at full life and at 20% life (as review6's close_berserk and
  close_berserk_low) and measure the mean CIEDE2000 difference of the outer band (the outer 8% of each side, at the
  side midpoints) between them: it must be >= 10. Write the numbers in the report.
- [ ] **Step 6: Commit** `fix: the low-life warning shows through Berserk`.

### Task 5: Fury by execution, and teaching it

**Files:**
- Modify: `godot/scripts/sim/world.gd` (`_add_fury` ~3270, `_step_fury` ~3282, the execution ~3255, FURY_REST
  ~3226-3232), the Fury meter in `godot/scripts/ui/hud.gd` (the SPENT label), `godot/scripts/ui/coach.gd` (STEPS,
  ORDER, CONTEXT), `godot/scripts/ui/camp_pages.gd` (HOW_TO ~576)
- Test: `run_tests.gd`; existing Fury tests (`_fury_main_tests`) updated where they pin the old trigger

**Interfaces:**
- Produces: `World.fury_ready() -> bool` (meter full, not in Berserk). A full meter waits; the execution path starts
  Berserk when `fury_ready()` at the moment of the execution, and sets Fury to 0. Executions with a meter not full add
  FURY_EXEC as now.
- Produces: FURY_REST removed (constant, variable, HUD use) unless Task 11's measure puts Berserk above 20% of mid
  time; then Task 11 restores a rest of at most 15 s and records the ruling.
- Produces: the meter reads READY when `fury_ready()`.
- Produces: coach steps `"execute"` (shown when a staggered elite first appears on screen), `"fury"` (when the meter
  first reads READY), `"lockdown"` (when the first Lockdown starts); all three in CONTEXT; HOW_TO rows "Executions and
  Fury" and "Lockdowns", placed after "Survive".

- [ ] **Step 1: Failing tests:** 150 chained kills leave `fury == 100`, `fury_ready()` true and no Berserk; an
  execution then starts Berserk and sets Fury to 0; an execution at fury 50 adds FURY_EXEC and starts nothing;
  `end_run` then a new run starts at fury 0; Coach.STEPS has the three ids and each is in CONTEXT; HOW_TO has the two
  titles; the meter's label is "READY" when ready.
- [ ] **Step 2: Run; expect FAIL.** **Step 3: Implement** (copy: one plain sentence per step; for example "An elite is
  staggered: walk into it to execute it."). **Step 4: `-- closed`, `-- unit`; PASS.**
- [ ] **Step 5: Quick measure:** `tools/balance/run_matrix.sh` on mid A5 Normal, 4 seeds: report Berserk share of
  time and executions per run before and after.
- [ ] **Step 6: Commit** `feat: Berserk starts on an execution with a full meter; the coach teaches Fury and Lockdowns`.

### Task 6: Threats act before they die

**Files:**
- Modify: `godot/scripts/sim/world.gd` (`make_mortar`, `make_firebrand`, `make_hunter` ~1398-1430; `MORTAR_GAP`
  use; the Firebrand charge timer), `tools/balance/report.py` (new columns)
- Test: `run_tests.gd`

**Interfaces:**
- Produces: `World.ROLE_LIFE := {"mortar": 5.0, "firebrand": 5.0, "hunter": 3.0}` applied with `sw.scale_hp` when
  the role is taken (Warden unchanged).
- Produces: `World.MORTAR_FIRST := 1.0`: a new Mortar's first volley timer; later volleys keep MORTAR_GAP.
- Produces: a new Firebrand's charge timer set so its first charge begins on its first tick on screen.
- Produces: report.py columns `volleys/mortar` and `lines/firebrand` (medians of `metrics.threats.volley /
  metrics.threats.mortar` and `line / firebrand`).

- [ ] **Step 1: Failing tests:** a foe made Mortar has 5x its life; Firebrand 5x; Hunter 3x; a Warden that was an elite
  keeps its life; a Mortar on screen fires within 1.0 s + one tick of taking the role; a Firebrand on screen starts a
  charge (ai_s 2) within two ticks.
- [ ] **Step 2: Run; FAIL.** **Step 3: Implement.** **Step 4: `-- closed`, `-- unit`; PASS.**
- [ ] **Step 5: Quick measure:** mid A5 Normal, 4 seeds: volleys/mortar and lines/firebrand before and after, and the
  win count.
- [ ] **Step 6: Commit** `feat: role foes live long enough to act`.

### Task 7: The meta pull lasts

**Files:**
- Modify: `godot/scripts/sim/world.gd` (hoard Echoes: `bank_hoard` ~3692 and `echoes_run` ~3565; the Daily reward
  ~3635 stays outside), `godot/scripts/data/content.gd` (UNLOCKS ~128), `godot/scripts/autoload/save.gd` (stats
  defaults; `unlock_progress`), `world.gd` `end_run` (~3547: stats from metrics)
- Test: `run_tests.gd`

**Interfaces:**
- Produces: `World.HOARD_ECHO_MAX := 6`; Echoes from banked hoards over a run never exceed it; the Daily first-clear
  +3 is added after the cap.
- Produces: stats `"lockdowns"` (Lockdowns cleared, cumulative) and `"executions"` (cumulative), defaulting to 0, added
  at `end_run` from the run's metrics.
- Produces: UNLOCKS entries wisp `{"stat": "lockdowns", "need": 1, "d": "Clear a Lockdown"}`, arc
  `{"stat": "executions", "need": 10, "d": "Execute 10 elites"}`, aura `{"stat": "lockdowns", "need": 5, "d": "Clear 5
  Lockdowns"}`; the other six unchanged.

- [ ] **Step 1: Failing tests:** banking hoards worth 30 Echoes in one run yields 6; with the Daily first clear the run
  yields 9; a profile with `unlocked` holding wisp, arc and aura keeps them after load; a defaults profile reads
  lockdowns 0 and executions 0; after an end_run with 2 Lockdowns cleared and 4 executions the stats read 2 and 4;
  `unlock_progress` for wisp is 1/1 after one cleared Lockdown.
- [ ] **Step 2: Run; FAIL.** **Step 3: Implement.** **Step 4: `-- closed`, `-- unit`; PASS.**
- [ ] **Step 5: Commit** `feat: hoard Echoes are capped and three unlocks become skill goals`.

### Task 8: Saves survive a bad write; a play log in Copy report

**Files:**
- Modify: `godot/scripts/autoload/save.gd` (`flush` ~169, `load_profile` ~60, defaults), `godot/scripts/autoload/diag.gd`
  (`report_text` ~136), `world.gd` `end_run` (the play log entry)
- Test: `run_tests.gd`

**Interfaces:**
- Produces: `flush()` writes the tmp file, then moves the current profile to `<path>.bak`, then the tmp into place; the
  first save (no current file) makes no .bak. `load_profile()` reads `<path>`; if it is missing or not a dictionary it
  reads `<path>.bak` (warning in the Diag trail); if both fail, defaults.
- Produces: `Save.data.playlog := {"days": [], "minutes": 0.0, "runs": {}, "deaths": {}}`; `end_run` appends today's
  date to days once (newest 60 kept), adds the run's minutes, increments `runs["<mode> A<act> T<torment>"] = [runs,
  wins]`, and on a death increments `deaths[killer or "unknown"]`.
- Produces: `report_text()` gains a block "-- play log --" with: days played (count and first/last date), minutes,
  one line per mode/act/Torment key "runs N, wins M", deaths by cause sorted by count; "no runs yet" when empty.

- [ ] **Step 1: Failing tests:** two flushes leave a .bak equal to the first; a corrupt main with a good .bak loads the
  .bak's gold; a corrupt main and a corrupt .bak load defaults; a first flush on a new path makes no .bak; two end_runs
  (a win in A1 T0, a death to "brute" in A3 T1) give `runs["campaign A1 T0"] == [1, 1]`, `runs["campaign A3 T1"] == [1,
  0]`, `deaths["brute"] == 1`, one day; the report text holds "-- play log --", "campaign A3 T1: runs 1, wins 0" and
  "brute 1"; an empty profile's report says "no runs yet".
- [ ] **Step 2: Run; FAIL.** **Step 3: Implement.** **Step 4: `-- closed`, `-- unit`; PASS.**
- [ ] **Step 5: Commit** `feat: a save backup and a play log in Copy report`.

### Task 9: About page, credits and honest copy

**Files:**
- Create: `godot/scripts/ui/about.gd` (the texts and the page builder) and whatever the build needs for the licence
  texts to ship (an export include filter for `fonts/LICENSE-*.txt` and a CREDITS text, or the texts compiled into
  about.gd)
- Modify: the Options screen in `godot/scripts/ui/screens.gd` (an "About" entry), `godot/models/foes/CREDITS.md`,
  `godot/models/props/CREDITS.md`, `docs/PLAY_STORE.md`, `godot/audio/README.md`, `docs/PRIVACY.md` (a line that the
  same text is in the app)
- Test: `run_tests.gd`; tools/gate_check.py section 8 if the texts ship as files

**Interfaces:**
- Produces: `About.sections() -> Array` of `[title: String, body: String]`: "Privacy" (what PRIVACY.md says: no data
  collected, no network, no ads, no accounts, the save stays on the phone), "Licences" (Godot Engine's MIT text from
  `Engine.get_license_text()` and its copyright list, each font's SIL Open Font License notice, the CC0 textures as
  models/textures/CREDITS.md lists them), "AI-made assets" (from MODELS.md, VOICES.md and tools/fal_cache.json: Meshy
  for the exiles and bosses, Hunyuan3D 3.1 for five foes and eight props, ElevenLabs for voices and many effects, all
  through fal; what was made by hand or by code).
- Produces: Options > About opens a scrolling page of those sections, readable at the 11.5 sp floor.

- [ ] **Step 1: Failing tests:** `About.sections()` titles are exactly Privacy, Licences, AI-made assets; Licences holds
  "Godot Engine", "MIT", and "SIL Open Font License" with each of the five font family names; AI-made assets holds
  "Meshy", "Hunyuan3D", "ElevenLabs" and "fal"; Privacy holds "no data"; the Options page has an About button that
  opens the page (UI test).
- [ ] **Step 2: Run; FAIL.** **Step 3: Implement**; fix both CREDITS files to name the real sources (check
  tools/fal_cache.json); PLAY_STORE.md: remove "Endless hordes" and "hundreds of creatures at once", describe packs,
  elites, Lockdown arenas, 8-minute acts, gems and crafting, no ads, offline; audio README: the score is synthesised
  (tools/audio), 61 voice lines shipped (VOICES.md), which effects are synthesised and which recorded.
- [ ] **Step 4: `-- closed`, `-- unit`; PASS.** If the texts ship as files, check them in the built APK in Task 11.
- [ ] **Step 5: Capture** the About page (landscape) to the scratchpad.
- [ ] **Step 6: Commit** `feat: an About page with privacy, licences and AI credits; honest store copy`.

### Task 10: Gate checks

**Files:**
- Modify: `tools/gate_check.py` (section 8: the APK; a new late-game smoke)

**Interfaces:**
- Produces: section 8 runs `zipalign -c -P 16 -v 4 <apk>` (Android build-tools in the toolchain) and checks every
  `lib/arm64-v8a/*.so` LOAD segment alignment is 0x4000 or more (readelf -lW on the extracted .so); both must pass.
- Produces: a section that runs tests/late_bench.tscn at High under xvfb (as Task 9 of the 0.12.0 plan ran it) and
  passes when it exits 0, prints its LATE line and reaches 400 foes or more; it prints sim, view and frame ms and does
  not fail on the 8 ms budget (spec ruling).

- [ ] **Step 1: Run the gate on the current tree to see today's section 8 output** (this builds the APK; it takes a
  while).
- [ ] **Step 2: Add the checks.** Make each failure message name the file and the measured value.
- [ ] **Step 3: Prove each check can fail:** run the 16 KB check against a copy of the APK re-zipped without alignment
  (in the scratchpad) and show FAIL; run the late smoke with a forced exit code and show FAIL. Then run the full gate:
  all green.
- [ ] **Step 4: Commit** `build: the gate checks 16 KB alignment and runs the late-game benchmark`.

### Task 11: Re-measure and ship 0.12.1-alpha

**Files:**
- Modify: `docs/BALANCE.md` (a 0.12.1 section with the matrix tables), `godot/project.godot` (config/version
  "0.12.1-alpha"), `godot/export_presets.cfg` (version/code 29), `godot/scripts/data/whats_new.gd` ("0.12.1" notes),
  `CHANGELOG.md` (a 0.12.1 row), `docs/RELEASE.md` (APK size), `docs/OPTIMIZATION.md` (late_bench numbers)

- [ ] **Step 1: Run the matrix:** `tools/balance/run_matrix.sh <tag> 4 4` and `tools/balance/run_fresh1.sh <tag> 4 16`,
  plus 16 seeds of mid A5 Normal and A5 Torment II; tabulate with report.py (with Task 6's columns and the Berserk
  share).
- [ ] **Step 2: Check every measure in Global Constraints.** If one fails, change only the constants this plan
  introduced (ROLE_LIFE, MORTAR_FIRST, the Fury rest) within the spec's ranges, re-run, and record each ruling in
  BALANCE.md. If none of those can meet it, stop and report.
- [ ] **Step 3: Write the BALANCE.md section** (measures table: target, 0.12.0, 0.12.1, met).
- [ ] **Step 4: Version and notes.** What's new "0.12.1", at most five entries, plain and true to the measured
  numbers; the CHANGELOG row with the measured headline numbers.
- [ ] **Step 5: Run the full gate** (fresh profile, templates symlinked); it builds the APK; all green, including Task
  10's checks. Record the APK size in RELEASE.md.
- [ ] **Step 6: Commit** `release: 0.12.1-alpha` and push.
