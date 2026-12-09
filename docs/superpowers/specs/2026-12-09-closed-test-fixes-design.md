# 0.12.1: fit for the closed test (design)

Date: 2026-12-09. Source: the round 6 critical review of 0.12.0-alpha (five critics: design, art, audio, release,
market), consolidated for the owner as "Shardfall 0.12.0: critical review, round 6" (Claude Doc), whose "Proposed
fixes, wave 1" the owner approved ("Start"). The critics' full reports: review6/critics/*.md in the session scratchpad.

## Intent

Make the build fair to put in front of 12-20 outside testers through Google Play's closed track: fix what makes a
tester lose the hero or the plot, teach what 0.12.0 added, make the new threats matter, stop the meta being spent on
day one, protect saves, give the test a way to answer go/no-go, and meet Play's in-app privacy and licence duties.

## Goals (the approved wave 1, 12 of its 13 items)

1. **Standing on liquids.** The hero and foes on a frozen cell (ice over water, the obsidian crust over lava) stand on
   its surface, not on the bed under it. Hostile zones and the Lockdown ring are never drawn below a liquid's surface.
2. **About page.** Options > About: the privacy text (what docs/PRIVACY.md says), the licences (Godot's MIT text, the
   fonts' SIL OFL notices, the CC0 textures), and the AI tools that made assets (Meshy, Hunyuan3D 3.1, ElevenLabs, all
   via fal). Both wrong credits files corrected (models/foes/CREDITS.md, models/props/CREDITS.md).
3. **A play log in Copy report:** days played, runs and wins by mode, act and Torment, minutes played, deaths by cause.
4. **Teach and rework Fury.** Berserk starts when the player executes a staggered elite with a full meter (no longer
   on its own when the meter fills); the meter then reads READY. FURY_REST goes unless the measures below need it back.
   The coach teaches executions, Fury and Lockdowns at their moment; How to play gains rows for them.
5. **Low life shows through Berserk.** Below the low-life threshold the Berserk edge gives way so the low-life warning
   reads, and the life globe pulses.
6. **HUD clean-up.** Identical toasts merge ("x5"); the flask-2 toast shows once per run; world texts are capped at
   12 with repeated reaction labels merged; in a landscape run the coach's tips and the subtitles sit in a narrow band
   under the top HUD row, not over the lower play area; the boss banner sits below the boss's life bar.
7. **The seal's exit is visible.** The gap faces along the screen's long axis (either way, a little jitter), the seal
   has its own colour (not the Lockdown ring's), and its gap is marked.
8. **Threats act before they die.** Role foes get more life (Mortar and Firebrand x5, Hunter x3; Warden as now); a
   Mortar's first volley comes 1 s after it takes the role on screen; a Firebrand starts its charge on arrival.
9. **The meta pull lasts.** Echoes from banked hoards are capped per run (6), the Daily first-clear reward aside; three
   kill or combo unlock goals become skill goals (wisp: clear a Lockdown; arc: execute 10 elites; aura: clear 5
   Lockdowns). Weapons already unlocked stay unlocked.
10. **Saves survive a bad write.** Every flush keeps the previous good profile as profile.json.bak; a profile that
    fails to load falls back to the backup before defaults.
11. **Gate checks:** the APK's 16 KB page alignment (zipalign -P 16 and the .so LOAD alignment) and a late-game
    benchmark smoke run.
12. **Honest copy.** docs/PLAY_STORE.md stops promising "hundreds of creatures at once" and describes packs, elites
    and arena Lockdowns; godot/audio/README.md says what shipped.

Then the balance is re-measured on the matrix and 0.12.1-alpha ships (version, notes, What's new, APK).

## Non-goals

- The rename (wave 1 item 13): it waits for the owner's new name and its searches.
- The mid-game density rework ("packs hold the edge"), streamed Lockdown waves, threat icons and sounds, boss phases,
  Torment rules, the whiteout palette, the music floor (wave 2, 0.13).
- The business model, store art, new bosses (wave 3).
- The release keystore and the .aab (owner actions first).

## Anti-goals

- Act I's first two minutes and a new profile's first run must not get harder (fresh1 stays at 8-10 wins of 16).
- No new paid generation (the fal spend the gate checks stays unchanged).
- No frame-time regression at Act V's worst moment beyond measurement noise.

## Measures (the matrix, as BALANCE.md's final tables; the bot plays)

Unchanged targets: mid Act I Normal >= 85%; mid Act III Normal ~70%; mid Act V Normal 50-65% on 16 seeds; mid Act V
Torment II <= 35%; most mid deaths after 5:00; fresh1 8-10 of 16; boss fight median >= 45 s; kills per run <= 13.2k.
New for 0.12.1: Berserk 8-20% of mid time; a median of at least 1 volley per Mortar and 0.5 lines per Firebrand a run.

## Decisions made here (rulings; the owner can overturn any)

- Role-foe life multipliers 5/5/3 (the design critic's range was 4-6).
- The unlock goals above; lance (150 kills), mine, cleave, glaive, totem and meteor keep theirs.
- The hoard Echo cap is 6 a run; the Daily first-clear +3 stays outside it.
- The gate's late-game run is a smoke test (it must run, reach its crowd and print its timing); it does not fail on
  the 8 ms budget, which 0.12.0 accepted as unmet (R61).
- Damage numbers: tier 0 (plain hits) and tier 4 (DoT ticks) stop showing by default in late acts only if the cap of
  12 alone does not keep the screen readable; the cap comes first.
- The seal keeps its size and timing (SEAL_R0): along the long axis its gap is on screen in landscape.

## Left to the builder

Exact placement in pixels, the colours chosen within the tokens the project uses, the coach steps' wording (plain,
one sentence each, the existing STEPS style), and how the About texts are stored, provided they ship in the APK.
