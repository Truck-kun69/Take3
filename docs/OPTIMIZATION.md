# Optimisation log (0.10.4)

Each optimisation is measured before it starts, then improved in cycles: change, measure, critique what the
numbers still show, change again. Every hot loop that changes is checked in the unit group "0.10.4
performance" against the plain definition of what it computes (or a copy of the code it replaced).

All timings are on the build machine's desktop CPU (single-threaded GDScript, Godot 4.7.2). A phone runs
the same scripts roughly 3 to 5 times slower, so 1 ms here is 3-5 ms of a phone's 16.7 ms frame.

Tools:
- `godot --headless --path godot res://tests/tests.tscn -- bench`: the simulation at a full swarm (680 foes)
  around a standing hero, per system, and the foe step's own parts. The crowd keeps moving, so totals vary
  by about 10% between runs.
- `PERF_BENCH=1 godot --headless --path godot res://tests/tests.tscn -- perf`: the same functions on a frozen
  crowd, best of several rounds: the number to compare between versions.
- `godot --headless --path godot res://tests/tests.tscn -- lodprobe`: the foe meshes' triangles and imported
  LODs (the numbers at the end of O2).
- `godot --headless --fixed-fps 60 --path godot res://tests/soak.tscn -- [runs] [seconds]`: bot-played runs
  back to back on the real game scene (O3, O6, O7). `SOAK_NODES=1` times every node's `_process`, the view's
  parts and the simulation tick's parts (`World.profile`) in each frame over `SOAK_HITCH_MS` (25);
  `SOAK_LOADS=1` marks the frames that loaded a resource (with `--verbose`, the loads print before the mark).
- `PERF_BENCH=1 godot --headless --path godot res://tests/tests.tscn -- stream`: 8 chunk crossings and the
  walk back, timed (O6).
- `godot --path godot res://tests/startup.tscn` (headless, or under `xvfb-run` with `--rendering-method mobile`
  for the shader and pipeline compiles): the engine, the main scene's load and `_ready`, and the first frames (O4).

## O1. The foe step (CPU), 680 foes

Baseline (0.10.3): 4.2-4.5 ms a tick. The foe step is 3.5 ms of it: separation 2.6 ms, movement with the
terrain 1.6 ms (0.17 ms of that is the movement itself), timers 0.13 ms.

| Cycle | Change | Measured | Critique |
|---|---|---|---|
| 1 | Separation: the grid query inlined into the loop; terrain: open-ground fast path | tick 3.9-4.2 ms; separation unchanged | The cost is the candidates tested, not the query's overhead. On a frozen crowd the inlined loop was 2% slower than the query (2.86 vs 2.79 ms): building a difference vector per candidate costs more than the engine's `distance_squared_to`. |
| 2 | Separation on its own 32-unit grid (the world's is 64) | 2.33 ms (-16%) | A foe's neighbours come from about half the area. The reach still used the old query's r x 1.6 + 24. |
| 3 | The built-in distance first, the push vector only on overlap; arrays read through locals | 2.18 ms (-22%) | The reach is still wider than any push. |
| 4 | Reach r + 18 (the largest swarm foe); bosses (radius 36 and 44) push in their own pass | 1.44 ms (-48%) | First test run: the boss pass double-counted a boss whose centre also fell in a foe's own range (78 foes differed from the all-pairs definition). Fixed: the main loop leaves big bodies to their pass. The old query could also miss a boss's push entirely; now it never does. |
| 5 | Terrain: `foe_move`'s one-step case inlined, the prop cell looked up once | 3.78 -> 2.88 us a move (-24%) | Each move still called `cell_of` and `cell_type`. |
| 6 | The cell lookup inlined (same chunk cache, same Act V tide reclassification) | 2.51-2.59 us a move (-30% overall) | Checked bit-identical on 12,000 moves through Act I's forest and Act V under a risen tide. |

Result: separation 2.6 -> 1.6 ms in the moving benchmark (1.44 ms on the frozen crowd, from 2.79), movement
with the terrain 1.6 -> 1.27 ms, the tick 4.2-4.5 -> 3.4-4.0 ms. Tests: separation against the all-pairs
definition on a packed crowd with and without bosses; `foe_move` bit-identical to 0.10.3's.

## O2. The 3D view's CPU cost per frame

`tests/render_bench.tscn` now runs headless too (`godot --headless --path godot res://tests/render_bench.tscn`):
the dummy renderer draws nothing, so what it measures is the scripts' own time, at real frame rates, in 8
seconds instead of minutes under Xvfb. It prints the view's frame by part (`RPROF`, including the effects'
parts as `fx:*`), and with `BENCH_NODES=1` the HUD, overlay, touch controls, subtitles and the audio and save
autoloads, each timed around its own `_process`.

Baseline (0.10.3, 500 foes): the view 2.9-3.6 ms a frame. Foes 1.58-1.82 ms, effects 0.54-0.78, ambient
effects 0.17-0.23, bosses 0.15-0.17, camera 0.07. Everything outside the simulation and the view (HUD, overlay,
touch, subtitles, audio, save) is under 0.05 ms each.

| Cycle | Change | Measured | Critique |
|---|---|---|---|
| 1 | The foe instance writer and its first pass read the swarm's arrays and the clocks through locals (a member read on another object is a lookup per use: about a dozen per foe), and the status code is inlined | foes 0.76-0.96 ms at 500 (-50%), 0.50-0.64 at 300 (-45%) | Bit-identical buffers to 0.10.3's writer on a real frame with a mixed crowd. The test's first version left its run's World undisposed: 28 objects leaked at exit, caught by the leak count. |

Not done, and why: the swarm foes are 1,800 triangles each (grunt, runner, brute, charger, spitter) and
cast sun shadows: about 1.8M of the 4M triangles a frame at 500 foes. Their imported LODs barely reduce
them (1,124-1,324 triangles, none for the brute and spitter: their UV seams stop the simplifier), and a
MultiMesh draws one LOD for the whole crowd. A seam-aware index-buffer simplifier (meshoptimizer) would keep
the vertex animation valid (each vertex carries its animation column in UV2.x), but installing its Python
package was refused in this session, and the GPU gain cannot be measured without a phone.

## O5. How often the exiles speak

`godot --headless --path godot res://tests/tests.tscn -- voicesim` plays a campaign act with each exile (a bot,
up to 8 minutes, Acts I to III) with the game's VoiceDirector and VoiceBank on the run's clock, and prints per
run: lines a minute by cue, the share of the time a voice is heard, the same line again within a minute, and
the longest silence. `VOICE_SIM_REPEATS=1` lists each repeat. (The Warden's bot dies in Act I at 1.8 minutes,
so his row is a short run; the other three play the full 8.)

Baseline (0.10.3: cast cooldown 7 s, kill streak 10 s, one cast in three tries a bark): 7.7-9.0 lines a minute,
a voice 41-52% of the time, 43-57 lines repeated within a minute, never more than 11-21 s of quiet. Casts were
5.6-8.0 of those a minute: each exile's three cast lines in turn.

| Cycle | Change | Measured (Sparkcaller, Emberwitch, Stormwright) | Critique |
|---|---|---|---|
| 1 | Cast cooldown 30 s, kill streak 20 s; one cast in five tries a bark; a random bark picks only among lines not said in the last 90 s | 3.2, 4.4, 3.0 a minute; 18-24% of the time; 9, 8 and 0 repeats; longest silence 28-40 s | Every remaining repeat was an escalation line, which the director asks for by number and so skipped the random pick's filter: the Sparkcaller's ricochet line 8 times (30 s apart, its cast cooldown) and the Emberwitch's frenzy 8 times (20-34 s apart). |
| 2 | The no-repeat rule covers every line of priority 0-2 asked for by number too, and an escalation line waits twice as long (180 s); cast cooldown 40 s, kill streak 30 s | 2.7, 3.1, 2.6 a minute; 16-18%; 0 repeats; longest silence 39-45 s | No repeats. Casts are still the largest share (1.4-1.5 a minute): one exile's three lines each heard about every 2 minutes, which still reads as chatter in a long run. |
| 3 | Cast cooldown 60 s | 2.4, 2.6, 2.2 a minute; 14-15%; 0 repeats; longest silence 53-62 s | Casts 1.0-1.1 a minute, below ultimates plus streaks together. The longest silence is now about a minute; longer, and the exiles would seem mute between waves, so it stops here. |

Result: 7.7-9.0 -> 2.2-2.6 lines a minute, a voice heard 41-52% -> 14-15% of the time, 43-57 -> 0 lines repeated
within a minute. Story lines (priority 3: act openings, boss lines, intros, deaths) are never held back. The
voice pack itself is unchanged (no new lines, no cost). Tests (unit group "0.10.4 voice pacing", on a stepped
clock): eight cast barks over 488 s, none repeated within 90 s; an escalation line refused as a repeat 61 s
later and allowed after 180 s; an intro said twice in a row both times.

## O3. Memory and long sessions

`tests/soak.tscn` plays runs back to back on the real game scene: every act and exile in turn, a bot playing
(level-ups, bargains, the merchant), each run ending through the end screen or Pause > Main Menu. At each
run's start (the menu, the last run's world freed) it records the engine's object, resource and node counts,
orphan nodes, static memory and the process's resident memory, and the sizes of every container in the
autoloads and the static caches. Headless, so the renderer draws nothing: no GPU memory is measured.

10 runs of 4 minutes (40 minutes of play, 324 s here):

| At run start | Run 1 | Runs 2-10 | After the last |
|---|---|---|---|
| Objects | 3,794 | 3,908-4,083 | 4,009 |
| Resources | 239 | 253-274 (each act's models load once) | 288 |
| Nodes | 726 | 714-784 | 708 |
| Orphan nodes | 0 | 0 | 0 |
| Resident memory | 278 MB | 284-298 MB | 306 MB |

Nothing grows run over run. Every cache holds a bounded set: 16 voice clips (its LRU cap), 35 sounds, 41
models (all five acts), 33 lines' repeat times (of 61), 93 first-occurrence marks. The profile's JSON grows
from 1.2 to 20.4 KB over the first five runs (unlocks, codex, stash) and then holds. Inside a run, the
containers that grow do so with the fight and empty again: surface pools (10-30 s each), frozen cells, the
terrain's prop cells (pruned around the hero), corpses.

The first soak's exit reported 5-11 leaked resources: the sounds still playing when it quit hold their streams
past the audio server's shutdown. The soak now stops its players before quitting, and reports none. The
headless renderer also prints `Parameter "material" is null` (material_get_instance_shader_parameters); the
same runs under Xvfb on the Vulkan renderer do not, so it is the dummy renderer's.

## O6. Hitches: what the first frames of new ground cost

The soak (O3) also logs every frame over 25 ms. Baseline, three runs of 100-150 s: 3-7 such frames a run, the
worst 49-153 ms (on a phone, 3-5 times that). Per node and per part (`SOAK_NODES=1`), nearly all of them are
the 3D view at a chunk crossing (every 640 units the hero walks, every few seconds): `_props` built the five
new prop cells of the 5 x 5 around the hero (12-27 ms) and `_terrain_tex` recomposed the 7 x 7 height window,
generating the seven chunks that enter it (12-15 ms). The other: 115-153 ms in main, 3-4 s into the
Emberwitch's runs: the fire bed's two loops, synthesized sample by sample on the first fire.

`-- stream` measures a crossing on its own: the hero walks east through 8 chunks of Act I, the world ticking
between crossings as walking does, and each crossing frame's parts are timed. Baseline: props 23.7-24.9 ms,
terrain textures 3.6-3.9 ms (benchmark order), worst crossing 30-36 ms.

| Cycle | Change | Measured (a crossing) | Critique |
|---|---|---|---|
| 1 | Each prop batch's MultiMesh written as one buffer (it was a call per instance) | no change: 5.6-6.0 ms a cell before and after, on the Vulkan renderer too | The calls were not the cost. Kept: one upload instead of 300 calls, the same bytes (checked on the real renderer, where MultiMesh keeps them). Timing a cell in parts found ~2 ms in `Models.prop_mesh`, which probes up to ten file paths with ResourceLoader.exists before it checks its cache, for every kind of every cell. |
| 2 | The prop and foe mesh lookups memoized per (kind, act, tier) | props 15.5-16.6 ms (a cell 4.5 -> 2.15 ms) | The benchmark ran the props before the textures; a frame runs `_camera` (the textures) first. |
| 3 | The benchmark in the frame's order | props 7.4 ms, textures 13.1 ms | The seven new chunks are generated inside the crossing frame (1.3 ms each): the world prefetches chunks one a tick, but only out to ring 3, the window's own radius. |
| 4 | Prefetch to ring 4 | textures 0.5 ms; no chunk generated in a crossing frame; worst crossing 7.9 ms | Generation moved to the walk, a chunk a tick, 2.0-2.7 ms each. `_raw` read five values of the act's profile dictionary for each of a chunk's 1,764 height samples. |
| 5 | Those read once per act | 1.36 ms a chunk (-33%); heights identical on all five acts | The five cells of a crossing still land in one frame. |
| 6 | The outer ring of cells queued, one built a frame, nearest first; the hero's chunk and its ring at once (a run's start, a teleport) | crossing frame 0.5-1.1 ms; the worst frame after it 1.7-4.7 ms (one cell) | A cell is still ~2 ms: the layout 0.8, the transforms 1.2. |
| 7 | Upright props written straight into the buffers, no Basis or Transform3D | no gain; reverted | The per-prop cost is GDScript's own (array reads, the height lookup), not the basis math. The first version also wrote through a copy of each batch's buffer per prop (copy-on-write). |
| 8 | Built cells' batches cached (81 cells, ~1.3 MB): a run circles over the same chunks | walking back over 4 crossings: the worst frame 1.5 ms | That frame is the texture window's recompose (0.4 ms) and any cell the cache no longer held. |
| 9 | The fire loops baked to Ogg (`tools/bake_loops.sh`, the game's own synthesizer and seeds, 93 KB) | 127 ms of synthesis -> 0.4-0.9 ms to load | |

Result, the same three soak runs: no frame over 25 ms (3-7 a run before); the worst frame 10.6-16.6 ms (49-153
ms before); a crossing frame 0.5-1.1 ms (30-36 ms). Tests (unit group "0.10.4 streaming"): 25 cells around the
hero after the crossings and the queue; a teleport builds the 3 x 3 at once and queues 16; the cells' buffers
equal 0.10.3's per-instance transforms exactly; a cached cell equals a fresh build; chunk heights equal 0.10.3's
on all five acts; the fire loops are the baked files, looping.

## O4. Startup and the APK

**What a launch spends**, `tests/startup.tscn`. Headless (scripts and loading only): the engine and its four
autoloads 400-490 ms, loading `main.tscn` 400-490 ms (compiling `main.gd` and the 18,000 lines of script it
reaches; the APK ships them as binary tokens, which skips only the tokenizer), `main._ready` 170-220 ms (the
title's 3D stage 85-92 ms, its exile 25 ms, the menu 62 ms), the first frame at 1.0-1.2 s. On the Vulkan
renderer (Mobile, Mesa's software driver under Xvfb), the shaders dominate:

| Caches on disk | The title's first frame | The frame after it |
|---|---|---|
| None (a fresh install or an update) | 5.8 s | 5.9 s |
| Compiled shaders (SPIR-V), no driver pipelines | 3.9 s | 8.1 s |
| Both | 3.8 s | 7.1 s |

Godot compiles every shader from source on a launch with an empty cache: here that is the 2 s between the first
two rows (on a phone, several seconds more). The second frame is the driver building its pipelines, which no
cache here removes (the software driver is slow at it; a phone's driver is faster).

| Cycle | Change | Measured | Critique |
|---|---|---|---|
| 1 | A `startup:` line in Copy report and the trail: when the engine reached the first autoload, when main was ready, when its first three frames were drawn (`Diag.startup`) | in the test runner: the engine up at 2.00 s, main ready at 3.46 s, the first frames at 11.43 s | No phone can be measured from here; testers' reports now carry the real numbers. |
| 2 | The shader baker (Godot 4.5+, `shader_baker/enabled`): the export compiles the shaders into the APK, so a fresh install skips that step | 50 shaders baked, +2.44 MB in the APK; the step the second row of the table above skips | It cannot run in a `--headless` export (no GPU), which still works and simply bakes nothing. `tools/build_android.sh` now exports under Xvfb on Vulkan when it can; CI installs Mesa's Vulkan driver for it (its render smoke had been falling back to OpenGL) and the gate fails a Vulkan-capable build that baked nothing. Pipelines are still built on the phone. |

Not done, and why:
- Scripts compiled later (main.gd's typed references to the run's classes made lazy): it would only move the
  ~0.4 s to a run's start, at the cost of main.gd's static typing.
- The title stage's four props load their PBR textures though the stage draws them with its own material: the
  first run uses the same cached meshes and textures, so this is a prefetch, not waste.
- The APK (138 MB) is 94 MB of textures, which 0.9.8 settled on keeping at their full 1,024-2,048 px. Nothing
  shipped is unused: the files the unit suite never loads are each reached by a path built at run time (Acts
  IV-V's terrain and props, the guardian's textures, the Emberwitch and the Herald).

## O7. The next tier of spikes: frames over 8 ms here (25-40 ms on a phone)

With O6's hitches gone, the soak's line moved to 8 ms (`SOAK_HITCH_MS=8`) and the simulation's tick got a
per-part profile of its own (`World.profile`: one branch a part when off; the director split in four inside
it). Four runs of 150 s: 75-84 frames over 8 ms, worst 25-34 ms. Where they come from:

| Frames | What | Here | Kept as it is? |
|---|---|---|---|
| 40-46 | A modal screen built inside the tick: the level-up cards (5-7 ms, a card ~1 ms) and the Whisperer's bargain (the director's 6-7 ms, at the touch) | 5-11 ms | Yes: the game stops for the choice there, and a cheaper build means rebuilding how every screen is made. |
| 12-18 | Engine work and the soak's own (its bot, its picks) | 8-17 ms | Not the game's. |
| 2 | A rival exile's or a boss's model loaded in the frame it appears (the view's `bosses` part) | 22.5-24.7 ms | No (cycle 2). |
| 2 | The effects' lightning-decals-props part | 4.7-16.8 ms | Cycle 1 ruled out the lightning. |
| the rest | Heavy ticks of the foe step, terrain, the hero's ultimate | 8-16 ms | Bursts of play. |

| Cycle | Change | Measured | Critique |
|---|---|---|---|
| 1 | The lightning ribbons built in packed arrays and handed to an ArrayMesh in one call (it was ~13 ImmediateMesh calls a segment) | 114 strikes: 1.46-1.72 ms, against 1.24-1.45 ms through ImmediateMesh | Slower: those calls cost ~0.07 us each, less than the arrays' allocations. Reverted. And 114 strikes are 1.3 ms, so the 16.8 ms spike was not the lightning: the part is now three (`lightning`, `decals`, `event_props`). Event props were ruled out too (0.1-0.9 ms each to build). |
| 2 | The models a run will need later loaded on a loader thread ahead of time (`WorldView3D.ahead`): the act's tyrant 45 s before it comes at 8:00, the rift's guardian and the pinnacle's Herald from the start, a nemesis's hero model from the start (it comes after 45 s); each held until the next run, collected if the view leaves while one still loads | the tyrant's model loads in 3 frames on the thread; a rig built from it 0.9-1.0 ms, against 15-24 ms loading it in the frame | A random rogue exile's model (one of three) is chosen by the run's dice as it spawns, so it still loads then: loading all three ahead would hold ~30 MB of textures for an event a run meets once at most, and choosing earlier would change the run's dice (the Daily Rift's codes). The first test run leaked a load token: a test freed the view while the tyrant's load was still running; `_exit_tree` now collects it. |

| 3 | The prefetch (O6) builds a chunk a third of its rows a tick instead of whole: every chunk crossing is followed by ~9-16 chunks generated during the walk, each one a tick's extra cost | the costliest tick of it: a whole chunk 2.03-2.15 ms (median) -> its last third, with the cells' types, 0.95-0.97 ms; the first two thirds 0.53 ms | Identical chunks on all five acts. The last third carries the classification (~0.4 ms); the 42 rows could be split unevenly, but under 1 ms here it is no longer what a frame waits on. |
| 4 | Cycle 2's critique answered: a rogue exile is common after all (weight 5 of the events' ~64, one every 28-45 s: about six eight-minute acts in ten meet one). On Medium and High its three possible models load from 30 s (it can come from 55 s); the two it did not pick are let go once it has come. The preload's paths are resolved once a run (it had probed the disk every frame, the mistake O6 removed from the prop cells) | the three load in 10-25 frames on the thread; the exile's rig builds in 1.8-2.1 ms, against 15-24 ms | Up to two hero models (~20 MB of textures) are held from 30 s until the exile comes or the run ends; Low (budget phones) keeps the old load at the spawn. |
| 5 | The level-up's cards dealt one a frame, the arsenal after them (they already fade in one after another, from 0.08 s, 0.07 s apart; each fade still starts then). A newer screen or the next level-up stops the rest | the frame that levels up: 3.9-5.9 ms of screen building -> 1.7-2.0 ms; each later card ~1 ms in a frame of its own | The bargain screen (two choices, two or three a run) still builds whole. Soak after cycles 2-5 (four runs of 150 s): no view-side boss or exile frames left; the worst frame 15.0-20.4 ms here, from 25-34 ms. |

Left as they are: the Whisperer's bargain screen (two or three a run, two cards) builds whole, since it has no
dealt-in animation to hide a staged build behind; and the foe step's rare 12-16 ms ticks (dense piles at the
hero) did not recur in a rerun of four 200 s runs, where its movement part peaked at 1.1 ms. The foe step is now
split in the profile (`foes:timers`, `foes:sep`, `foes:move`, the rest) for the next time one shows.

Tests (unit group "0.10.4 streaming"): the tyrant is not loaded at a run's start and is loaded on a thread 45 s
before it comes; a new run lets the old run's models go; a pinnacle run loads the Herald from its start; a rogue
exile's three possible models load from 30 s and only its own is kept once it comes; chunks built in three
prefetch slices equal chunks built at once (25 a terrain, all five acts). Group "0.10.4 performance": the level-up
deals one card on its first frame and is complete four frames later; closed mid-deal, it builds nothing more.

## O8. The phone budget: Act V at minute 7 (mid-game intensity, Task 9)

Tasks 1-8 of the mid-game intensity plan raised Act V's cap to 240 + 40 x act = 400 foes (0.11.8: 290) and put
Lockdown waves (up to 78 + a mini-champion) and Hunter packs (9) on top of it, with Wardens, Mortars, Firebrands
and Fury's Berserk. `tests/late_bench.tscn` times the densest frame that makes, frozen: Act V at 7:00, the hero
sealed in a Lockdown's third wave with Berserk held on, the cap's supply foes alive (three Wardens, six Mortars,
five Firebrands among them) and a Hunter pack: 488 foes at the 400 cap. The simulation is timed over 2 s of ticks
before 7:00 (`World.profile`), the view over 39 frames of the frozen scene (`WorldView3D.profile`). `LATE_PARTS=1`
adds the costliest parts and the probes below; `LATE_FOES` sets the supply's count. Under xvfb (lavapipe, 1280x720)
the view's parts also hold its waits on the rendering server (the light pool's part is 0.7-3.2 ms there, under
0.1 ms headless), so the bench also runs headless, where the view is its scripts' own time.

R57's budget, from the introduction's 3-5x: sim + view <= 4.2 ms a frame here (a phone 4x slower fills its 16.6 ms
frame), and a 3.3 ms line (5x). R60 withdrew it as the gate (0.11.8 itself needs 5.7-6.0 ms headless on this sample)
and set 8.0 ms headless (below, "R60"); the bench still prints both lines, as information. Lavapipe's wall-clock frame
(it rasterises on this CPU) is reported, not gated.
Three runs a row, the median run by sim + view (the range of sim + view in brackets):

| Tree | Tier | Foes (cap) | sim ms | view ms | sim + view | frame ms | draws |
|---|---|---|---|---|---|---|---|
| Before: Task 8, cap 400 | High | 488 (400) | 7.39 | 9.23 | 16.62 (15.94-17.70) | 889 | 1671 |
| | Medium | 488 (400) | 6.40 | 7.68 | 14.08 (12.94-15.85) | 772 | 813 |
| | Low | 488 (400) | 6.32 | 5.74 | 12.06 (11.41-15.24) | 538 | 750 |
| After: each tier's limit | High | 488 (400) | 7.61 | 6.68 | 14.30 (14.03-14.76) | 1060 | 739 |
| | Medium | 488 (400) | 6.77 | 7.50 | 14.27 (13.57-16.69) | 732 | 952 |
| | Low | 378 (290) | 5.40 | 6.87 | 12.27 (11.31-12.28) | 530 | 1034 |
| Task 8 at 0.11.8's cap | High | 378 (290) | 5.31 | 6.64 | 11.96 (11.67-13.64) | 925 | 753 |
| | Medium | 378 (290) | 5.29 | 7.36 | 12.65 (11.90-13.48) | 675 | 965 |
| | Low | 378 (290) | 5.14 | 6.06 | 11.20 (11.18-12.57) | 494 | 832 |
| 0.11.8 (its cap, none of Tasks 1-8) | High | 284 (290) | 4.31 | 4.50 | 8.81 (8.67-8.94) | 842 | 498 |
| | Medium | 285 (290) | 4.41 | 4.47 | 8.87 (8.68-9.14) | 605 | 511 |
| | Low | 285 (290) | 4.25 | 4.37 | 8.62 (8.23-8.79) | 415 | 447 |

Headless, sim + view (High, Medium, Low): 9.64, 10.59, 9.22 ms at 400; 9.04, 9.31, 8.03 ms at 290; 0.11.8 at
its 290: 5.74, 5.93, 5.98 ms. One run with the supply cut to 110 (198 foes with the wave and the pack): 6.51 ms.

No row holds 4.2 ms, nor the 3.3 ms line, on any tier: not 0.11.8 at its own cap, and not this tree at a cap far
under 290. This CPU is not slower than the one the introduction's lines came from (`-- perf`'s `foe_move`: 2.32-2.42
us a move here, O1's 2.51-2.59). The frame grew with the crowd: headless at 400 against 0.11.8 at 290, separation
1.4-1.6 ms a tick (0.45-0.47: the wave's ring packs 79 foes at the hero), elemental reactions 1.1-1.5 (0.5-0.57),
contagion 0.7 (0.26), the view's effects 1.4-1.9 ms (1.15-1.37).

The suspects in this plan's new code (R58), timed by the bench's probes:

| Suspect | Before | Change | After |
|---|---|---|---|
| The overlay's ward scan (it draws in the HUD's canvas, outside sim + view) | 0.21-0.43 ms a frame: a pass over the swarm for each Warden | `Overlay3D.ward_links`: the warded foes in one pass, through locals, for all the Wardens | 0.08-0.15 ms (xvfb), 0.10-0.17 headless; on the unit test's crowd 0.091 ms against 0.307 |
| `World.nearest_target` | 96-210 us a call (the visibility filter runs only on a nearer candidate), about one call in six ticks with the bench's weapons: ~0.03 ms a tick | None | - |
| `view_r` at 1400 when a corner ray misses the ground | 681 at 16:9, 782 at an S22's 2340x1080: no corner misses | None | - |

The limits (`Quality.CAP_LIMIT`, Low, Medium, High): 290, 400, 400. Low keeps 0.11.8's Act V cap; High and Medium
share Act V's own 400, where Task 8's balance was measured. A Daily Rift takes the lowest, 290, on every tier (R64:
`Quality.foe_cap_limit(daily)`), so its seeded, scored and shared runs have the same foe limit on every device (where
foes spawn and what weapons aim at still follow the visible area, which differs with the screen's shape and the
renderer); the campaign keeps the tier's. No cap from 290 up meets 4.2 ms, so the budget does not
choose between them; R60 keeps them and gates the frame at 400 instead. The unit tests and the balance harness pin
the High and Medium limit (`Quality.cap_pin`), so no result depends on the machine's tier.

Tests (unit group "mid-game intensity: the phone budget"): High and Medium share one limit, Low's is no higher and
none is under 290; unpinned, the limit follows the tier and Act V's cap stops at it; pinned, every tier gets the
High and Medium limit. The ward links in one pass equal the per-Warden links pair for pair on Act V's crowd, with a
Warden out of reach and a warded boss never linked.

### R60: the 8.0 ms gate and the optimisation pass

The gate (`late_bench.gd`'s `GATE_MS`): headless sim + view <= 8.0 ms, the median of three runs, on High and Medium at
their 400 limit (488 foes). Each run's line says PASS or FAIL against it; the 4.2 and 3.3 ms lines and the xvfb frame
are printed as information. The limits stay 290, 400, 400: the gate is not met by lowering them.

Why the costs grew faster than the foes (1.68x 0.11.8's count; separation 3.3x, reactions 2.4x, contagion 2.8x,
the weapons 2.2x): packing. The Lockdown ring and the cap's supply press on the sealed hero, 153 foes within 50 units
of him; a foe's separation window (8 cells of 32 units) holds 55-58 candidates and about 10.5 overlaps.
Separation's work is foes x candidates, so it grows with the crowd's density as well as its count. Storm, aura and nova
hit every foe in a radius, so a packed ring takes more hits a cast, each a call of `World.hit` with its reactions, and
Berserk casts more often. Contagion spreads from each infected foe to its nearest neighbours, so the sources and their
neighbourhoods grow together. No search ran per hit or per neighbour where it should not: the lever was the cost of
each unit of work.

The profile splits the parts it had lumped: `weapons:<id>` and `weapons:orbit`; `contagion:conflag`, `:zones`, `:ramp`,
`:spread`; `terrain:step` and `terrain:prefetch`. One find was the bench's own ground: d74b0f2 built it with one
`Terrain.prefetch` call, which builds one slice (`GEN_ROWS` rows) of each missing chunk, so 32 chunks were two slices
short and the sim timed their building (`terrain:prefetch` 0.14-0.23 ms a tick) as if the hero were on the move; the
bench now calls it once a slice, one ring past the run's four (the hero starts on a chunk corner).

Each change, measured before and after: the unit A/B (`PERF_BENCH=1`, the new code against a copy of the old in the
same test) and the bench's parts (the median of High's and Medium's runs, headless). Every change is exact (R63: the
one change of behaviour tried, below, was not shipped): a unit test holds it to the copy of the code it replaced, and
for the sim's a seeded 600-tick Act V fight (300 and 450 foes, three kits, two keystones, a legendary, codex powers,
bestiary bonuses, pools, Berserk), fingerprinted every 60 ticks (the swarm's positions, life, pushes and statuses, the
hero's life and ult, the dice, the metrics, the ground's state), gave the same ten fingerprints bit for bit with the
old sim files swapped in, in all three setups, on the pass as shipped. That check caught
one slip on the way: the bestiary bonus cached as 32-bit floats moved damage in the last digit.

| Change | Unit A/B, old -> new | Bench part, before -> after |
|---|---|---|
| `World.hit`: crit, leech, ult charge and the reaction cap read once a `Stats.version`; the legendaries' lookups behind the cheap tests; `has_leg` reads the save once; the bestiary bonus cached per kind (64-bit, dropped at `end_run`); each element's reaction partners listed once; `_react`'s invariants out of its loop | 700 hits and their reactions: 71.8 -> 55.3 ms | reactions 1.13 -> 0.86 ms; weapons 0.77 -> storm 0.26 + aura 0.21 + nova 0.10 + the rest under 0.08 each |
| `Terrain.height`: one chunk lookup when the four cells share a chunk | 2.20 -> 1.33 us a call | (inside foes:move and the hit path) |
| `Swarm.cpu_separation`: the small foes copied into bucket order once a call, a stamp per bucket instead of per candidate | 450 packed foes, half a call: 1.80 -> 1.35 ms | foes:sep 1.45 -> 1.16 ms |
| Contagion's spread: `SpatialGrid.spread_targets`, one walk with the pick folded in, where it queried then picked | 47.8 -> 29.2 us a source | contagion 0.70 -> spread 0.62 (split out) -> 0.34 ms |
| The pools' step: each pool read once, the four neighbours from a constant | - | terrain 0.45 -> step 0.23 + prefetch 0.19 (then the bench's fix above: prefetch gone) |
| `EnvFX._status_fx`: the swarm's arrays read through locals (the view's one cheap win) | 0.60 -> 0.48 ms a pass | env_fx 0.70 -> 0.63 ms |

Measured and not shipped (R63): separation in thirds. From 320 foes, the CPU path would solve a third of the crowd a
tick (20 Hz) where it solves half (30 Hz): foes:sep 1.22 -> 0.90 ms headless, about 0.3 ms off the frame. A crowd of
450 packed within 110 units (overlap 171 a foe) spread under thirds within 10% of the halves' overlap and 2% of their
mean distance from the hero at 0.5, 1, 2 and 4 s (overlap, halves/thirds: 108.0/104.5, 98.3/97.4, 89.9/88.2,
92.5/87.1, so 5.8% apart at 4 s). It was held back because it changes the sim: the balance harness runs headless on
the CPU path, Task 8's balance at 400 was measured with halves, and a push held three ticks can overshoot and make a
packed ring jitter, which the overlap test does not see. It is the option to take if the owner's S22 dips in a
Lockdown's third wave (in `World._step_foes`: a phase of 3 at 320 foes or more, and `Swarm.cpu_separation` striding
by 3).

`World.nearest_target` (R58) under a projectile build (`LATE_KIT=proj`: wisp, totem, bolt, glaive, +2 projectiles,
their shots re-aiming in flight), timed in place (`World.nt_us`, with profile on), three runs each on High (the default
kit: the shipped pass's seven runs below), against the 0.3 ms a tick the ruling set before a ring search:

| Sample | Calls a tick | us a call | ms a tick | Projectiles alive a frame |
|---|---|---|---|---|
| The default kit, sealed ring | 0.17 | 120-132 | 0.021-0.023 | 0 |
| `LATE_KIT=proj`, sealed ring | 0.29 | 135-141 | 0.040-0.041 | 4.5-4.7 |
| `LATE_KIT=proj LATE_OPEN=1`, open ground | 0.78-0.84 | 90-100 | 0.070-0.084 | 14.3-21.2 |

`LATE_OPEN=1` leaves the Lockdown out (the cap's 400 supply foes, the roles and the Hunters, no seal) and the balance
harness's Bot walks the hero, so the foes stand spread and the wisps fly. Even there a wisp homes onto a foe and spends
its pierce well inside its 2.6 s, so about six wisps and totems re-aim at once, not the thirty the round's estimate
(0.6 ms) assumed. `nearest_target` stays a scan of the grid's query: under a third of the line at worst (0.084 of
0.3 ms, 28%).

Tried and dropped: a four-slot chunk cache for `Terrain.height` (no gain over the one-chunk path), 16- and 24-unit
separation cells (a wash), and a cap on separation's neighbours (it biases the push towards the cells walked first).

Headless, the median run of three (sim + view, ms; the runs in brackets):

| Tree | High (400) | Medium (400) | Low (290) |
|---|---|---|---|
| Before (d70c4c9) | 6.36 + 3.21 = 9.58 (9.00-10.23) | 5.88 + 3.99 = 9.87 (9.59-12.02) | 4.66 + 2.74 = 7.40 (7.20-7.89) |
| The hit path, height, separation, reactions | 9.06 (8.59-9.08) | 9.23 (9.07-9.78) | 7.35 (6.87-7.56) |
| + the spread's walk, the pools' step | 8.81 (8.19-9.57) | 8.61 (8.45-8.72) | - |
| + the bench's ground | 8.57 (8.53-8.60) | 8.30 (8.14-8.36) | - |
| + env_fx | 8.26 (7.93-8.66) | 9.37 (8.78-9.53) | - |
| The pass as shipped (halves; Low one run) | 4.88 + 3.24 = 8.12 (7.76-8.31) | 5.06 + 3.80 = 8.86 (8.37-8.86) | 4.46 + 2.64 = 7.10 |
| Not shipped: + thirds (six runs) | 8.07 (7.90-9.19) | 7.95 (7.59-8.82) | - |
| Not shipped: + thirds (three more) | 4.75 + 3.58 = 8.33 (8.03-8.91) | 4.83 + 4.03 = 8.86 (8.03-9.52) | 3.75 + 2.98 = 6.73 (6.31-7.00) |

The gate is not met, and R61 accepts that (the owner's S22 decides): the sim fell 6.36 -> 4.9-5.1 ms, but the view's
3.2-3.8 ms swings by up to 1 ms run to run (fx:sim and fx:debris_contagion bursts of 0.3-0.45 ms), and the median sits
at 8.1-8.9. The costliest parts left (the shipped pass's six High and Medium runs, medians): sim foes:sep 1.17,
foes:move 0.91, reactions 0.86, contagion:spread 0.33, weapons:storm 0.23, terrain:step 0.22, weapons:aura 0.20,
foes:timers 0.16; view fx 1.58 (decals 0.31, sparks 0.28, lightning 0.28, gems 0.24, sim 0.19, debris_contagion
0.10), foes 0.79, env_fx 0.65. Under xvfb, for information (one run a tier, with thirds): High 5.80 + 5.67 = 11.47 ms
(frame 862 ms), Medium 5.42 + 6.83 = 12.25 (645), Low 4.77 + 6.63 = 11.40 (403), against the first table's "After"
rows (14.30, 14.27, 12.27).

Tests (unit group "mid-game intensity: the optimisation pass (R60)", and `-- perf` for the view): 700 hits through
`World.hit` and through the old hit path leave two Act V fights the same, with the stats changed twice and replaced
once on the way; the bestiary bonus follows an `end_run` in another world; `Terrain.height` is the old four lookups
bit for bit on 6000 points; the pools' step is the old one cell for cell over 6 s; separation from the bucket copies
is the old walk bit for bit (450 foes, big bodies, five settings); the spread's walk picks the old targets for every
source; the foes' status sparks, smoke and marks are the old pass's from the same dice. In "the phone budget": a Daily
Rift's foe cap is the same on Low, Medium and High in Acts III and V (290), where a campaign run's follows the tier.

## 0.12.1: late_bench against 0.12.0 (Ruling R12)

`tests/late_bench.tscn` at High under xvfb, base a678dfd (0.12.0 code) against c6f8971, interleaved runs, sim + view in ms.

- Three runs a side, seed as shipped (two rounds). Round 1: base 13.98, 13.20, 17.18 (median 13.98), after 14.30, 17.12, 16.48
  (16.48), +17.9%. Round 2: base 18.16, 13.13, 14.85 (14.85), after 17.14, 16.81, 18.33 (17.14), +15.4%. A bisect try on two
  commits (three runs each) was inside the noise: base alone ranged 13.1 to 19.2 ms.
- Headless sim+view, seed 4207, 15 runs a side: median 11.75 -> 12.73 ms (+8.3%), sim 6.87 -> 6.59 (-4%).
- Five other seeds (11, 222, 3333, 44444, 5150), three runs each, 15 a side: median 10.67 -> 11.20 ms (+5.0%), min 9.27 -> 9.50;
  per seed -3.4% to +13.2%; normalised sim +0.7%, view -7%.

Caveats. The machine runs in two speed modes (the same 488 foes cost 0.8-0.97 ms or 1.2-1.4 ms in the view), and three
runs a side land in either mode at random, so 3 against 3 on one seed cannot resolve 5%. The view rise on seed 4207 is
content: fire-spread arc effects alive went from 30-49 to 74-84 (about 1840 -> 2160 ember spreads by minute 7 after R11); on
the other five seeds spreads differ by +4%. The sample is one seed in the first measures and six in the others. Ruling R12:
by the spec's wording (no regression at Act V's worst moment beyond measurement noise) it is met. `late_bench.gd` is unchanged.


## 0.13

### Goal 1: the rift-tear wall against the phone budget (Task 6)

`LATE_EDGE=1` in `late_bench.gd` stands shrouded rows on both long edges of the open view: foes made with `World.spawn_row`
in packs of 8, each from its own direction (up to 1.2 rad off the edge's normal), with a hold of 1e6 s so none lifts, and with
their tears drawn. It asks for a third of the supply's cap (133 of 400), half a side; the rows' slots take 90 of them (the first
rank of an edge holds about 25 bodies, and a second rank only where a whole body stays inside the open view). Packs'
members with no slot, which land off screen, are removed, so the supply's top-up keeps the total at 488 foes. The LATE line
prints `edge <n>` (the shrouded foes alive at the freeze: 90). Headless, so the tears' cost is the view's scripts', as for the
rest of the view. Method: `tools/late_compare.py --base <0e31078 checkout> --new <this tree> --tier <n> --env-new LATE_EDGE=1`,
six seeds (4207, 11, 222, 3333, 44444, 5150), three runs a side, interleaved; the figure is the median of the six per-seed
sim + view deltas, and within noise means at most +5%.

| Build | Tier 3 (High) | Tier 2 (Medium) |
|---|---|---|
| First: ImmediateMesh tear strips, 41 shrouded (one `spawn_row` of a side) | LATECMP tier 3: +7.3% (sim -11.7%, view +29.8%) | LATECMP tier 2: +3.9% (sim -13.1%, view +31.7%) |
| Strips as one indexed ArrayMesh, one height a sample, 41 shrouded | LATECMP tier 3: -2.0% (sim -11.6%, view +7.1%) | LATECMP tier 2: -5.3% (sim -13.1%, view +7.6%) |
| Final: the same strips, packs of 8 from varied directions, 90 shrouded, GATHER_IN 52 | LATECMP tier 3: -1.2% (sim -12.6%, view +16.5%) | LATECMP tier 2: -5.0% (sim -14.2%, view +12.6%) |

What the first build cost, and the fix. `LATE_PARTS=1` on the first build (seed 4207, High) printed the view's `tears` part at
1.355 ms a frame, the one part the base lacks: `TearStrips.update` rebuilt an `ImmediateMesh` with a script call for each of
about 24 vertices a sample, and each sample built nested arrays. The strips are now one indexed `ArrayMesh` surface a frame,
built from packed arrays with five vertices a sample and one ground height a sample, not five (the spine's; a strip is at most
72 units wide): `tears` fell to 0.33 ms for 41 shrouded foes (0.65 ms for the final 90, in a few more tears). The shader and
the geometry are unchanged. Nothing else in the view was costly, so R63's separation-in-thirds option was not needed.

The sim side falls by 11-14% because a shrouded foe neither moves nor separates (they are held at their offsets), so the sample
holds 90 fewer active foes. That is what the game does too, but it also means the headless sim+view sum is the right
comparison, not the view alone, which rises 7-17% for the tears.

### Fix round 1: the singles' tear count (R8)

Singles landing as rows add a tear a single. `LATE_EDGE_ROW=<n>` (late_bench header) sets the pack size of LATE_EDGE's rows
(default 8). The most tears alive at once in 16 real mid A5 runs (`tears_max`): median 13.5, most 18.

| Bench | Tier 3 (High) | Tier 2 (Medium) |
|---|---|---|
| `LATE_EDGE_ROW=1`, the worst case (54 foes, 54 tears; `tears` 1.34 ms) | LATECMP tier 3: +7.5% (sim -7.5%, view +31.0%) | LATECMP tier 2: +10.6% (sim -8.1%, view +25.3%) |
| `LATE_EDGE_ROW=5`, the real count (85 foes, about 18 tears; `tears` 0.84 ms) | LATECMP tier 3: -4.0% (sim -12.3%, view +13.1%) | LATECMP tier 2: +0.4% (sim -10.0%, view +18.4%) |

Rows of one are about 2.5 times the real tear count and are over; the real count is within +5%, so the strips are not changed.

### Goal 6: the late screen is not washed white (Task 16)

Captures: `godot/tests/timeline_shot.tscn` (Act V, Emberwitch, seed 4207, mid profile at Normal, the bot playing, 2340x1080, High,
xvfb Mobile) and `late_bench.tscn -- 3 <png>`; the figure is the share of pixels with CIE L* >= 80 within 400 px of (1170, 540)
(`tools/art/near_white.py`; it reproduces review6's table on review6's frames). Before = a9c214e. After = the final tree, two
separate runs of the same command (r1, r2). Single frames vary by about 10 points between runs (the bot's pace differs; the 8:02
boss frame measured 38.6% in one before run and 20.4% in another).

| Frame | Before | After r1 | After r2 |
|---|---|---|---|
| 4:40 | 25.8 | 5.3 | 4.1 |
| 5:20 | 19.8 | 9.4 | 19.5 |
| 6:00 | 24.2 | 22.7 | 23.3 |
| 6:40 | 54.2 | 19.8 | 8.9 |
| 7:10 | 46.6 | 33.5 | 28.2 |
| 7:50 | 50.4 | 22.5 | 25.0 |
| boss arrives | 38.6 | 37.8 | 37.7 |
| boss half life | 37.4 | 14.7 | 21.9 |
| late_bench High | 26.7 | 24.4 | 30.1 |

The 15% gate is not met and is parked for the owner. What changed: the ice (water.gdshader) is darker, soft-edged and less specular,
hit pops take the act's accent (`WorldView3D.hit_col`) at 0.15, the squash is halved, the hero ring has a dark outline (a subtracting
decal, `decal_dark.gdshader`), the full-screen flash takes the hero's colour at most 0.35 opaque, and plain damage numbers stay
hidden from 4:00 unless Options > "Plain numbers after 4:00" is on (Step 7 was used).

Ice: the brief's albedo (0.24-0.42 to 0.40-0.60) measured a median L* of 76 once lit in Act V's sun (a staged lake, ice only), above the
spec's aim of 55-60, so it is scaled by 0.55 (L* 58) and the ice's specular drops from 0.6 to 0.25. Median ice L* in the captured
frames: 83-98 before, 54-59 after.

What remains: additive threat effects stacked round the hero (Mortar fills, Firebrand lines, the hero's own blast, boss rings), seen in
the L* >= 80 masks. Proposed levers for the owner, none built (they change goal 3's danger look): a stack rule that makes overlapped
hostile discs share their strength (a four-Mortar still went from 18.6% to 11.1% with one, then reverted); a lower hostile fill alpha;
a lower Firebrand line alpha; a cap on the hero blast glow. (The owner took all four in 0.13: see "Goal 6, the owner's call" below.)

late_bench against a9c214e, High, six seeds, three runs a side (`tools/late_compare.py`): median per-seed sim+view delta +1.6%
(sim -0.3%, view +3.9%); per seed +10.4, +3.9, -4.2, -0.6, +9.8, -22.4. Within noise (at most +5%). Measured before the revert of the
stack rule, which only removes work.

### Goal 6, the owner's call: quieter threat warnings (0.13 owner calls, Task 3)

The owner's call: "tone down the threat warnings". The four levers above are built, view-side only (`FX3D`, `decal.gdshaderinc`;
the sim's `Tele.col` stays, no `w.rng` draw):

- The stack rule: past one, the hostile discs on screen share `TELE_STACK` 1.5 between them (each at 1.5 / n, never under
  `TELE_STACK_MIN` 0.3). One disc is drawn at full strength.
- `HOSTILE_FILL_K` 0.3 scales a hostile disc's fill alone (a new `fill_k` instance uniform); its edge ring and hatching keep their
  strength, so the shape and the "hostile" stripes stay.
- `FIRE_LINE_K` 0.4 scales every hostile line (a Firebrand's flames, a boss's dash-cleave and beam).
- `BOSS_RING_K` 0.75 scales a hostile ring (the Tide Bishop's toll, the Herald's arena) and a hostile cone. The closing seal (a ring
  with a gap) is its own warning and keeps its strength.
- `HERO_GLOW_CAP` 0.6: any "ring" fx within 0.4 x view_r of the hero that is not in a pickup's colour (the hero's blast rings, but also the execution and prophecy rings), and the Incineration's burning ground there, have
  their summed alpha capped. A fragment's ring and a Rift Echo's (violet) are pickups and keep their strength (a test pins the
  fragment ground ring's alpha unchanged beside a stack).

The readability floors (unit group `calls`, `_quiet_warning_tests`), dE00 of the drawn body (`ground.lerp(col, alpha)`) from the
lowest of Act V's ice and its three ground tones: a lone Mortar's fill 18.3 (floor 10), one of four stacked Mortars 6.0 (floor 5),
a Firebrand line 18.2 (floor 10), the boss ring 16.8 (floor 10). The fill can go little lower: at about 0.25 the four-stack floor binds.

The factors were cut in three steps, each captured: the first guess (fill 0.7, line 0.7), then 0.4 / 0.5, then 0.3 / 0.4, then the
burning ground added to the hero cap. Captures as above (`timeline_shot.tscn -- 4 2 4207 mid 0`, late_bench `-- 3`), 2340x1080, High,
xvfb Mobile, `near_white.py`. Before = 2d4b5fe (two runs, rB and rB2), after = the final tree (rA and rA2). The goal 6 table above
(a9c214e before, the 0.13 release tree after) stays as the earlier record.

| Frame | Before rB | Before rB2 | After rA | After rA2 |
|---|---|---|---|---|
| 4:40 | 14.5 | 12.0 | 15.5 | 4.4 |
| 5:20 | 30.3 | 12.9 | 21.2 | 14.9 |
| 6:00 | 33.9 | 18.8 | 11.3 | 15.5 |
| 6:40 | 18.7 | 20.2 | 22.5 | 9.2 |
| 7:10 | 30.9 | 20.9 | 24.1 | 11.6 |
| 7:50 | 32.2 | 34.2 | 20.6 | 17.6 |
| boss arrives | 31.0 | 37.5 | 26.4 | 4.9 |
| boss half life | 34.1 | 37.5 | 19.3 | 13.2 |
| late_bench High (two runs) | 19.2, 21.5 | | 19.0, 25.4 | |

Over the 16 frames: median 30.6% before, 15.5% after; mean 26.2 to 15.8; the most 37.5 to 26.4; 3 frames under 15% before, 7 after.
The steps between (one run each, from 4:40 to the boss): first guess 10.8, 18.7, 11.2, 7.5, 24.7, 25.7, 6.1 (late 23.8); 0.4 / 0.5:
6.9, 9.7, 15.1, 15.6, 21.7, 16.6, 9.0 (late 20.6, 14.5); 0.3 / 0.4 without the burning ground: 7.5, 24.4, 6.3, 19.9, 19.5, 26.9,
14.5. Runs vary by about 10 points a frame (the bot's pace); late_bench by about 6 at the same tree.

The 15% aim is not met on every frame. What stays white in the L* >= 80 masks (build/white/final/masks) is mostly not a threat
warning: the ice's crack veins, lightning chains (Superconduct), shrine and event rune circles, pale foes in a pack, the hero's own
weapon arcs, and the edges and stripes of many stacked discs (each at the stack floor of 0.3 once five or more discs stack; four discs sit above it, at 0.375. The floor is not set by the four-stack test; `TELE_STACK_MIN` 0.3 is pinned by the stack-rule test, and the readability floors were measured at four discs, not below 0.3).
The hostile fills and lines that dominated the before masks are gone from them. Readability was not traded for the number.

Stills, 3D, Act V at a frozen lake's shore (a scratch scene, not committed): a four-Mortar volley on the hero (17.6% to 10.0%), a
Firebrand line across ice and ground (14.1% to 9.1%), the Tide Bishop's toll, its disc on the hero and the ring round it (92.7% to
75.8%: one disc, drawn at full edge and hatching strength). All three read by eye on ice and ground after.

late_bench against 2d4b5fe (`tools/late_compare.py --base <2d4b5fe worktree> --new <tree> --tier <n>`, six seeds, three runs a side,
run alone). The first round was noisy on this machine (tier 3 +27.0% with the untouched sim at +29.4%, one seed's sim +51%; tier 2
+8.3% with the sim at +8.5%, the view -0.8%), so both tiers were run again:

| Bench | Tier 3 (High) | Tier 2 (Medium) |
|---|---|---|
| Plain late_bench | LATECMP tier 3: +1.4% (sim -5.1%, view +2.5%) | LATECMP tier 2: +0.1% (sim -1.6%, view +0.6%) |

Per seed, tier 3: -23.0, +5.9, +5.5, +10.9, -4.5, -2.8; tier 2: -6.8, -0.5, -5.5, +0.7, +6.1, +0.8. Within noise (at most +5%).

The balance cell before and after (`run_cell.sh r14_quiet 4 mid 4 0 16` on the first-guess tree, `r14_quiet2` on the final tree,
each against `build/balance/r14_frag`) matches on all 16 seeds on won, t and kills, both times.

### Final: late_bench against 0.12.2 (Task 18, release)

Base `0e31078` (0.12.2 game code with LATE_SEED), new = the release tree, `tools/late_compare.py --base <0e31078 checkout> --new <tree> --tier <n>`,
six seeds (4207, 11, 222, 3333, 44444, 5150), three runs a side, interleaved; the figure is the median per-seed sim + view delta, and within noise
means at most +5%. Run alone on the machine, after the re-measure.

| Bench | Tier 3 (High) | Tier 2 (Medium) |
|---|---|---|
| Plain late_bench (the default supply) | LATECMP tier 3: -10.5% (sim -19.9%, view +2.9%) | LATECMP tier 2: -6.6% (sim -18.0%, view +6.8%) |
| `--env-new LATE_EDGE=1` (90 shrouded foes on both edges, in tears) | LATECMP tier 3: -12.8% (sim -31.3%, view +13.9%) | LATECMP tier 2: -11.6% (sim -32.6%, view +15.6%) |

Per seed, plain, tier 3: -15.4, -11.6, -10.2, -6.6, -10.8, -6.7 (all seeds under 0). With LATE_EDGE=1, tier 3: -16.3, -15.8, -11.5, -8.1, -14.1, -8.9.
Both are well inside "within noise (at most +5%)". The view costs more (the tears and threat marks, +3 to +16%), and the sim costs less, since shrouded foes
neither move nor separate and the late screen holds fewer active foes. The numbers are the same headless build as the Task 6 table, now with every goal in
(goals 1-6 are all in the tree).
The real check is still the owner's phone run.
