# Mid-game Intensity Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** From minute 3 of an act to its boss, keep foes on screen and coming, add telegraphed threats, Lockdown
arena fights and executions/Fury, and rebuild the run's music as 140-175 BPM industrial metal; ship 0.12.0-alpha.

**Architecture:** The sim (`World`, `Swarm`, `Director`) learns the visible ground area from the 3D view and spawns
just past it in packs whose supply follows the kill rate. Threats are role flags on existing foe kinds stepped by
`World`; Lockdowns live in a new `Lockdown` class; Fury and executions live in `World` with a new buff. The score is
regenerated offline by `tools/audio/synth_music.py`; `MusicDirector` gains a separate title bed and a forced-heavy
state. Every step is measured with a bot balance harness promoted from iteration 4's scratch tools.

**Tech Stack:** Godot 4.7.2 GDScript (sim, render, UI, tests), Python 3 + numpy (music synthesis, reports), ffmpeg/oggenc.

**Spec:** `docs/superpowers/specs/2026-12-05-midgame-intensity-design.md`

## Global Constraints

- No new models and no paid generation (fal, ElevenLabs): behaviours on existing kinds; music synthesised in numpy.
- A new profile's first two minutes of Act I stay as gentle as 0.11.8.
- Foe life never scales with the player's damage.
- Every new threat is telegraphed; nothing damages the hero from off screen.
- S22 frame budget holds at Act V minute 7 on High and Medium (`tests/late_bench.tscn`).
- Title and Camp keep a slow somber bed; the run music is original (no melody or riff from any existing game).
- APK grows by at most 3 MB of music.
- Lockdowns: campaign and atlas only (a daily run is a campaign run); never in rift or pinnacle.
- Bosses (F_BOSS, F_HERALD, F_RIFTG, F_EXILE, F_GOBLIN) are never executed, staggered or warded.
- The Relax phase scales the kill-matched supply too (`Director.rate_mult()`).
- Berserk's edge and the seal follow `Save.opt("reduce_flash")` and `Save.opt("shake")`.
- Tests on a fresh profile (`XDG_DATA_HOME` an empty directory). Commits end with the two trailer lines.
- Success measures (bot): on screen from minute 3, median foes inside the visible area >= 60% of the cap, never under
  25 for more than 3 s after minute 4 (Act V); upgraded profile at Normal wins Act I >= 85%, Act III ~70%, Act V
  50-65%, Act V Torment II <= 35%, most deaths after 5:00; new profile Act I within one win of 9/16; boss fight
  median >= 45 s.

## Review Focus

1. A run that ends (death, win, quit to title) inside a Lockdown or Berserk: no wall left, no forced music, no
   meter left on the HUD, nothing alive tagged to the Lockdown. Test in Task 5 and Task 6.
2. A very tall upright phone (20:9) or the boss zoom changing the view mid-run, or a corner ray that misses the
   ground: spawns still land off screen, never inside. Test in Task 2.
3. A Lockdown that starts beside water, lava, a void or the pinnacle/atlas arena edge: the ring's waves spawn on
   walkable ground and the push never shoves the hero into a lake. Test in Task 5.
4. A level-up or pause during a Lockdown: its 75 s timer counts sim time only. Test in Task 5.
5. A staggered elite that is shielded, warded or frozen: the 20% threshold reads life, not shield; a boss never
   staggers. Test in Task 6.

---

### Task 1: The balance harness in the repo, and the 0.11.8 baseline

**Files:**
- Create: `godot/tests/bal_sim.gd` (from scratch `ev4/balance/bal_sim.gd`; keep `matrix`, `fresh1`, `one`; drop the
  "old" deal), `godot/tests/bal_launch.gd` (from `launch.gd`), `godot/tests/fixtures/mid_profile.var` (copy of
  `ev4/balance/prof/mid.var`), `tools/balance/run_matrix.sh`, `tools/balance/report.py`, `docs/BALANCE.md`

**Interfaces:**
- Produces: `bal_sim.gd play(cfg, skill, cap, die_at) -> Dictionary` with the existing keys plus
  `onscreen: Array[int]` (foes inside the visible area, sampled each second from t >= 180), `onscreen_low_s: float`
  (longest run of seconds under 25 after t >= 240), `boss_fight`, `t`, `won`; `report.py <dir>` prints per act x
  torment x profile: wins/n, median death time, share of deaths after 300 s, median boss fight, median onscreen /
  cap, worst onscreen_low_s.
- Consumes: `World.on_screen(p)` from Task 2 (until Task 2 lands, count foes within `view_r`; the key name stays).

- [ ] **Step 1:** Copy the files above, strip the "old" deal, and add the two onscreen metrics to `play()`.
- [ ] **Step 2:** Run `tools/balance/run_matrix.sh base 4 3` (4 shards, 3 seeds; fresh + mid; acts 0-4; torment
  0-2; the 4 heroes rotate by seed). Expected: `report.py` prints 90 mid runs and 90 fresh runs, mid at Normal near
  iteration 4's 43/45.
- [ ] **Step 3:** Write the baseline table into `docs/BALANCE.md` under "0.11.8 baseline".
- [ ] **Step 4:** Commit (`tests/`, `tools/balance/`, `docs/BALANCE.md`).

### Task 2: The visible area: spawns just past it, screen-wide picks inside it

**Files:**
- Modify: `godot/scripts/sim/world.gd` (`ring_point` ~981, `_meteor` ~1376, `_storm` ~1513, ults ~877-883, setup)
- Modify: `godot/scripts/render3d/world_view_3d.gd:653-661` (corner rays)
- Test: `godot/tests/run_tests.gd` new group `_intensity_tests()` run under `unit` and under a new arg `intensity`

**Interfaces:**
- Produces: `World.view_poly: PackedVector2Array` (4 ground points relative to `pp`, screen order TL, TR, BR, BL);
  `World.set_view(poly: PackedVector2Array) -> void` (ignores a polygon with < 4 points or a zero area, keeping the
  last good one); `World.on_screen(p: Vector2, margin: float = 0.0) -> bool` (inside the polygon grown by `margin`);
  `World.edge_point(dir: Vector2, extra: float = 30.0) -> Vector2` (where the ray from `pp` along `dir` leaves the
  polygon, plus `extra` along `dir`). Default polygon in `setup()`: the 16:9 rectangle whose half-diagonal is
  `VIEW_R_DEFAULT` (half extents 557.8 x 313.8). `view_r` stays (culling, separation) as the polygon's farthest corner.
- `WorldView3D` computes the four corner hits as today; a corner whose ray misses the ground uses the hit at
  `view_r` 1400 along that corner's ground direction; then `w.set_view(...)`.

- [ ] **Step 1: Write the failing tests** in `_intensity_tests()`:
  - `edge_point` on a portrait polygon (half extents 300 x 650): 64 directions, each point outside the polygon,
    within 30 +- 1 units of its edge; `on_screen(edge_point(d, 30))` is false for all.
  - `ring_point()` on that polygon: 200 points, none `on_screen`, all within 60 units of the polygon.
  - `_storm` with one foe on screen and one at (+600, 0) (off a portrait screen, inside `view_r * 0.85`): over 50
    casts the off-screen foe is never the target.
  - `set_view` with a degenerate polygon (all four points equal) keeps the previous one.
- [ ] **Step 2:** Run `godot --headless --path godot res://tests/tests.tscn -- intensity`; expected FAIL
  ("Nonexistent function 'edge_point'").
- [ ] **Step 3:** Implement the interfaces; `ring_point` becomes `edge_point(random dir, extra)` then the existing
  passable search; the picks filter their `grid.query` results with `on_screen`; the spark and ember ults use
  `on_screen` instead of `distance < view_r`.
- [ ] **Step 4:** Run `-- intensity` (PASS), then `-- unit` (all pass, no leak at exit).
- [ ] **Step 5:** Commit.

### Task 3: Supply follows kills; packs from a front; the cap

**Files:**
- Modify: `godot/scripts/sim/world.gd` (`spawn_rate` 907, `foe_cap` 915, `_spawn` 918, `_on_kill` 2460)
- Test: `_intensity_tests()`

**Interfaces:**
- Produces: `World.kill_rate() -> float` (kills a second, exponential average, tau 10 s, updated in `_on_kill` and
  decayed in `step`); `World.alive_target() -> int` = 0 before t 120, else `int(foe_cap() * lerpf(0.40, 0.85,
  clampf((t - 120.0) / 240.0, 0, 1)))`; `World.spawn_pack(size: int, dir: Vector2) -> int` (spawns `size` of
  `_pick_type()` around `edge_point(dir, 30)` within +-60 units, returns the count spawned);
  `World.front_dir: Vector2` (rotates by 50-130 degrees every 20 s); constants `CAP_BASE := 240`, `CAP_STEP := 40`,
  `DEMAND_K := 1.1`, `PACK_MIN := 6`, `PACK_MAX := 14`, `PACK_GAP := 1.5`, `AHEAD_SHARE := 0.3`.
- `spawn_rate()` adds `kill_rate() * DEMAND_K` for t >= 120 before the phase, moon and boss multipliers (so Relax
  and the boss halve it too). `_spawn` turns 80% of its whole spawns into packs (size 6-14, `AHEAD_SHARE` of packs
  along the hero's move direction when moving, the rest along `front_dir`); when `sw.n < alive_target()` and the
  phase is not Relax, one extra pack every `PACK_GAP` s. `foe_cap()` = `mini(Swarm.CAP - 60, CAP_BASE + CAP_STEP *
  stage + rift bonus)`, then `mini(..., Quality.foe_cap_limit())` (Task 9 sets the limit; until then 1000).

- [ ] **Step 1: Write the failing tests:** 30 synthetic kills in 3 s raise `kill_rate()` above 5 and
  `spawn_rate()` by at least `5 * DEMAND_K * rate_mult()`; in Relax the added term is scaled by 0.45;
  `spawn_pack(10, Vector2.RIGHT)` adds 10 foes, all within 90 units of `edge_point(RIGHT, 30)` and none on screen;
  `alive_target()` is 0 at t 60, 40% of the cap at t 120, 85% at t 360; Act V cap 400 (with the limit at 1000).
- [ ] **Step 2:** Run `-- intensity`; expected FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `-- intensity`, `-- unit` (PASS); run the matrix (Task 1 command, tag `t3`). Expected: Act V
  median onscreen >= 60% of the cap from minute 3; record in `docs/BALANCE.md`.
- [ ] **Step 5:** Commit.

### Task 4: Threats in the last third

**Files:**
- Modify: `godot/scripts/sim/swarm.gd` (flags, `ward_t` array in resize/add/remove), `godot/scripts/sim/world.gd`
  (spawn roles, `hit`, foe step), `godot/scripts/data/content.gd` (THREATS), `godot/scripts/sim/director.gd` (seal)
- Modify: `godot/scripts/render3d/overlay_3d.gd` (ward ring and links), `godot/scripts/render3d/world_view_3d.gd`
- Test: `_intensity_tests()`

**Interfaces:**
- Produces: `Swarm.F_WARDEN := 512`, `F_MORTAR := 1024`, `F_HUNTER := 2048`, `F_FIREBRAND := 4096`; `Swarm.ward_t:
  PackedFloat32Array`; `Content.THREATS := {"warden": {"act": 0}, "hunter": {"act": 0}, "mortar": {"act": 1},
  "firebrand": {"act": 2}, "seal": {"act": 3}}` (a threat is open in acts >= its "act");
  `World.threat_t() -> float` = 320 in Act I, 300 otherwise (threats start); `World.threats_open() -> Array[String]`;
  `Tele.gap_dir: Vector2`, `Tele.gap_ang: float` (shape 1 only: no harm inside the gap).
- Values: Warden = elite brute, ward radius 120, pulse 0.5 s setting `ward_t` 0.6, damage taken x0.3 while warded,
  never on bosses; at most 2 alive, one per 40 s. Mortar = spitter, volley every 4.5 s: 3 circles r 55, arm 1.2 s,
  aimed at `pp + vel * 1.2` +- 40 (`World.vel`, the hero's walking velocity), damage `sw.dmg[i] * 1.6`. Hunters = 7 runners in a V at
  `edge_point(move_dir)`, first heading to `pp + move_dir * 200` then homing; one pack per 35 s. Firebrand = charger;
  its charge leaves a line tele (shape 2) along its path, width 36, life 4 s, arm 0.3 s, fire, and the hero is pushed
  out of it. Seal = shape 1 tele: outer r 340 -> 80 over 6 s, band 40, gap 50 degrees at a random direction, damage
  12% of max life a second in the band; once per 45-60 s (Director, not during Peak).

- [ ] **Step 1: Write the failing tests:** a warded grunt takes 30% of a hit, an unwarded one 100%, a boss in the
  ring 100%; no role before `threat_t()`, Act I only warden and hunter; a mortar volley makes 3 armed circles within
  1.2 s +- 0.05 and none hits before arming; a firebrand charge end leaves a line tele whose push moves the hero out;
  the seal's band hurts at r and not inside the gap; every role's tele is on screen when created (on_screen).
- [ ] **Step 2:** Run `-- intensity`; expected FAIL.
- [ ] **Step 3:** Implement the sim; draw the ward ring and link lines in the overlay with the element-neutral
  warning colour already used by telegraphs.
- [ ] **Step 4:** Run `-- intensity`, `-- unit`, then the matrix (tag `t4`). Expected: deaths move after 300 s;
  record in `docs/BALANCE.md`.
- [ ] **Step 5:** Commit.

### Task 5: Lockdowns

**Files:**
- Create: `godot/scripts/sim/lockdown.gd`
- Modify: `godot/scripts/sim/world.gd` (owns one `Lockdown`, steps it, clamps the hero, pauses the normal spawner,
  clears it in `end_run`), `godot/scripts/render3d/world_view_3d.gd` (24 crystal instances on the ring),
  `godot/scripts/ui/hud.gd` (wave line "Lockdown 2/3 · 41 s")
- Test: `_intensity_tests()`

**Interfaces:**
- Produces: `class_name Lockdown extends RefCounted` with `active: bool`, `center: Vector2`, `r: float`,
  `wave: int` (1-3), `left: float` (seconds until it breaks), `cleared: int`, `func start(w: World) -> bool`,
  `func step(w: World, dt: float) -> void`, `func stop(w: World, won: bool) -> void`, `func inside(p: Vector2,
  pad: float = 0.0) -> bool`; `World.lockdown: Lockdown`; `World.lockdown_times() -> Array[float]` = `[390.0]` in
  Act I, `[270.0, 390.0]` otherwise, `[]` outside campaign and atlas.
- Values: r = 0.8 x the polygon's short half extent, at least 260; waves 18 foes, 22 + a Warden, 26 + a
  mini-champion (an elite brute with hp_m 6; it can be executed like any elite); a wave is spawned inside
  the ring at r - 30 on passable ground (`terrain.nearest_passable`); next wave when its tagged foes are dead;
  `left` starts at 75 and counts sim time only; the hero past r - 10 is put back to r - 10 toward the centre (on
  passable ground) and loses 4% of max life (at most once a 0.5 s); the normal spawner is off while active; clearing
  drops one item of rarity RARE (Acts I-II) or LEGENDARY roll chance 25% else RARE (Acts III-V) at the centre, fills
  every flask, banner "Lockdown broken"; a timeout banner "The seal fades" and no chest; `stop` frees tagged foes'
  tag, clears teles tagged "lockdown". Skipped when the boss is up or a champion is alive; postponed 10 s while the
  Whisperer or a Rift Gate is open.

- [ ] **Step 1: Write the failing tests:** Act II starts at 270 and 390, Act I only 390, rift and pinnacle never;
  three waves then a chest and full flasks; 75 s without clearing -> inactive, no chest; the hero placed outside is
  pulled back inside on passable ground (a Mossglen seed with a lake inside the ring); `left` does not move while
  `w.step` is not called (level-up open); `end_run` inside a Lockdown leaves it inactive, no "lockdown" tele and no
  foe still tagged to it.
- [ ] **Step 2:** Run `-- intensity`; expected FAIL.
- [ ] **Step 3:** Implement; the crystal ring reuses `Models.prop_mesh("crystal")` in one MultiMeshInstance3D.
- [ ] **Step 4:** Run `-- intensity`, `-- unit`; take one landscape and one portrait capture at Act II 4:35 with
  `tests/combat_shot.tscn` (ring on screen, wave line readable).
- [ ] **Step 5:** Commit.

### Task 6: Executions and Fury

**Files:**
- Modify: `godot/scripts/sim/world.gd` (`hit`, foe step, `_on_kill`, `add_pick` "orb", step), `godot/scripts/data/
  content.gd` (BUFFS.berserk), `godot/scripts/ui/hud.gd` (Fury bar under the ultimate globe),
  `godot/scripts/render3d/overlay_3d.gd` (stagger flash, Berserk edge), `tools/audio/synth_sfx.py` +
  `godot/audio/sfx/execute.wav` (a heavy hit synthesised like the existing kill sounds)
- Test: `_intensity_tests()`

**Interfaces:**
- Produces: `Swarm.F_STAGGER := 8192`; `World.fury: float` (0-100); `World.EXEC_R := 60.0`, `STAGGER_FRAC := 0.2`,
  `FURY_PER_KILL := 100.0 / 150.0`, `FURY_EXEC := 15.0`, `FURY_DECAY := 10.0` (a second, once the combo has lapsed);
  `World.execute(i: int) -> void`; pickup kind `"orb"` heals 5% of max life; `Content.BUFFS.berserk := {"name":
  "Berserk", "dur": 10.0, "policy": Stack.REFRESH, "col": "d01a1a", "mods": [["damage", "more", 1.5], ["move_speed",
  "more", 1.2], ["leech", "add", 0.03]]}`; `World.berserk() -> bool`.
- Rules: an elite or champion (never the boss flags) whose `hp / mhp < STAGGER_FRAC` gets F_STAGGER; the hero within
  `EXEC_R + rad` of a staggered foe executes it: it dies through `_on_kill`, drops 3-5 orbs, `charge_ult(8)`,
  `fury += FURY_EXEC`, hitstop 0.08, `Sfx.play("execute")`, haptic tick. Each kill adds `FURY_PER_KILL`; at 100
  Berserk starts and fury returns to 0; no Fury gain during Berserk.

- [ ] **Step 1: Write the failing tests:** an elite at 19% life (shield full) staggers, at 21% does not; a boss at 5%
  never staggers; walking within 60 + rad executes it and drops 3-5 orbs; an orb heals 5%; 150 kills in a chain start
  Berserk (damage x1.5 on a hit, 10 s), fury 0 after; fury decays 10 a second after the combo lapses; `end_run`
  during Berserk clears the buff and the music force.
- [ ] **Step 2:** Run `-- intensity`; expected FAIL.
- [ ] **Step 3:** Implement; the edge is a red vignette at 0.35 alpha (0.15 with reduce_flash), never drawn over
  telegraphs (draw order below the danger layer).
- [ ] **Step 4:** Run `-- intensity`, `-- unit`; matrix tag `t6`; record.
- [ ] **Step 5:** Commit.

### Task 7: The score

**Files:**
- Modify: `tools/audio/synth_music.py` (acts, instruments, stems), `godot/scripts/audio/music_director.gd`,
  `godot/scripts/render3d/menu_stage.gd` (`_phrase_len`)
- Create: `godot/audio/music/title_bed.ogg` (the current `0_bed.ogg`, 90 BPM, unchanged)
- Regenerate: `godot/audio/music/{0..4}_{bed,pulse,drive,boss}.ogg`
- Test: `_music_tests()` in `run_tests.gd`

**Interfaces:**
- Produces: `MusicDirector.BPM := [142.5, 150.0, 157.5, 165.0, 172.5]` (whole bars in 64 s: 38, 40, 42, 44, 46; the
  spec's 140-175 moved to the nearest tempos that keep the 64 s loops whole);
  `MusicDirector.TITLE_BPM := 90.0`; `MusicDirector.phrase_bar_s() -> float` (title tempo in calm mode, else the
  act's); `targets(s)` honours `s.force: bool` (pulse and drive at full); `sense(world)` sets `force` when
  `world.lockdown.active` or `world.berserk()`; `calm()` plays `title_bed.ogg` on its own player and `clock()`
  follows it.
- Synthesis (`synth_music.py`): per act its key and mode as today, a drop tuning two semitones under the root's
  lowest octave; `guitar(m, n, mute: bool)` = Karplus-Strong string, 2x stacked and detuned 7 cents, asymmetric
  `tanh` drive (gain 18, bias 0.15), 4x12 cabinet filter (high-pass 90 Hz, peak +4 dB at 1.6 kHz, low-pass 5.5 kHz);
  `kick_metal()` (click + 55 Hz body, 120 ms), `snare_metal()` (200 Hz body + noise, room 0.25), `china()`;
  stems: bed = drone + floor toms on 1 and 3; pulse = palm-muted eighth chugs on the root + bass; drive = the act's
  riff (seeded per act, syncopated sixteenths, two-bar phrase, A and B sections) + double-kick sixteenths + snare on
  2 and 4; boss = half-time breakdown (snare on 3) + lead synth line. Loudness targets and Vorbis qualities as today.

- [ ] **Step 1: Write the failing tests:** each act's BPM gives a whole number of bars in 64 s; `title_bed.ogg`
  ships; `targets({"mode": "run", "pressure": 0, "force": true})` has pulse and drive at 1; `phrase_bar_s()` is
  240/90 in calm mode; `sense(w).force` is true during a Lockdown and during Berserk and false after `end_run`
  ended either; the stems still last 64 s and match within 0.5 ms (existing tests).
- [ ] **Step 2:** Run `-- unit` (the music group); expected FAIL.
- [ ] **Step 3:** Implement the synthesis and the director; generate the stems
  (`python3 tools/audio/synth_music.py all`); re-import (`godot --headless --path godot --import`).
- [ ] **Step 4:** Run `tools/audio/verify.py` and `tools/audio/ameasure.py` on every stem: integrated LUFS within 0.5
  dB of its target, true peak <= -1 dBTP, loop seam step < -40 dB, onset tempo within 1 BPM; music folder growth
  <= 3 MB; `-- unit` PASS.
- [ ] **Step 5:** Commit (the stems with their `.import` files).

### Task 8: Tune to the success measures

**Files:**
- Modify: constants from Tasks 3-6 (`DEMAND_K`, pack sizes, threat timings, Warden reduction, Lockdown wave sizes,
  `STAGGER_FRAC`, Fury rates) and, only if needed, `hp_mult`'s clock terms
- Modify: `docs/BALANCE.md`

- [ ] **Step 1:** Run the full matrix (`run_matrix.sh t8 4 4`: 4 seeds) and `report.py`.
- [ ] **Step 2:** Compare with every success measure in Global Constraints; change one constant group at a time and
  rerun the cells it affects.
- [ ] **Step 3:** Repeat until all measures hold or three rounds pass; write the final table and any measure not
  met (with the reason) into `docs/BALANCE.md`.
- [ ] **Step 4:** Run `-- unit` (PASS) and commit.

### Task 9: The phone budget

**Files:**
- Modify: `godot/scripts/render3d/quality.gd` (`foe_cap_limit() -> int` per tier), `godot/tests/late_bench.gd`
  (Act V, minute 7, Lockdown wave 3 and a Berserk in the sample)

- [ ] **Step 1:** Run `tests/late_bench.tscn` on High, Medium and Low at the Task 8 cap; read the frame times against
  the existing budget lines in `docs/OPTIMIZATION.md`.
- [ ] **Step 2:** Set `foe_cap_limit()` per tier to the highest cap that holds the budget (Low may stay at 0.11.8's
  290).
- [ ] **Step 3:** Rerun the bench (PASS against the budget) and `-- unit`; commit with the numbers.

### Task 10: Ship 0.12.0-alpha

**Files:**
- Modify: `godot/project.godot` (config/version 0.12.0-alpha), `godot/export_presets.cfg` (version/code 28),
  `godot/scripts/data/whats_new.gd` (0.12.0 notes: a full fight, threats, Lockdowns, Fury, the new score),
  `docs/RELEASE.md`, `CHANGELOG.md`

- [ ] **Step 1:** Bump the version and write the notes.
- [ ] **Step 2:** Run `python3 tools/gate_check.py` on a fresh profile. Expected: "gate_check: 0 failed check(s)",
  the APK built.
- [ ] **Step 3:** Record the APK size in `docs/RELEASE.md` and the changelog row in `CHANGELOG.md` and the tester
  doc; commit and push; send the APK; check CI (`gh api repos/truck-kun69/take3/commits/<sha>/check-runs`).
