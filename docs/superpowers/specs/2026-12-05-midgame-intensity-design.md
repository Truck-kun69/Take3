# Mid-game intensity: a full screen, real threats, arena fights, Fury and a heavy score

Status: draft for the owner's approval (5 Dec 2026). Target release: 0.12.0-alpha.

## Why

The owner, after playing 0.11.8:

- "Boring and too easy."
- "Mid game got boring at around 6 minutes in, the npcs died so quick, they stopped showing up in my screen at act 5."
- "Follow your directions and not just 2, think of something else to make it more engaging, like the song, it
  should sound more like the doom or wolfenstein songs, the tempo that is."

So the middle and end of an act (minute 4 to the boss at 8:00) must stay full, dangerous and loud, and the run's
music must move at the tempo and weight of a fast industrial-metal shooter score.

## What the code does today (the causes)

- An act lasts 8 minutes (`Content.STAGE_TIME` 480 s). Rift Champions come at 2:40 and 5:20, the tyrant at 8:00.
- Foes appear one at a time at random points on a ring `view_r + 30` from the hero (`World.ring_point`), at
  `(1.4 + 0.045 * rt) * phase` a second (`World.spawn_rate`), up to `190 + 25 * stage` alive (290 in Act V;
  `Swarm.CAP` is 720). The supply follows the clock, not the player's kill rate.
- `view_r` is half the screen's **diagonal** (`WorldView3D`: clamped 400-1400). On an upright phone that circle
  reaches far past the left and right edges: foes spawn, walk and die out there unseen. Skyfall and the
  screen-wide picks choose foes inside `view_r * 0.8-0.85`, which includes those off-screen sides.
- Foe life grows on the clock: `(1 + rt/110) * (1 + 2.2 * (t/480)^2) * act * Torment`. A strong build grows faster.
- Iteration 4's bot matrix (scratch evidence, 144 runs): a lightly upgraded profile won 43 of 45 runs over every
  act at Normal, Torment I and II; boss fights lasted 12-116 s (median 36 s).
- Torment I-VI only multiply foe life (x1.6-10.5) and damage: spongier, not more interesting.
- A kill combo already exists (`World.combo`, `best_combo`; it raises experience gain).

## Goals

1. From minute 3 to the boss, the screen is never empty: foes are visible, in groups, coming at you.
2. In an act's last third a careless run can be lost through play (threats you must move for), not through stats.
3. Fights have a rhythm: lock in, fight hard, breathe, collect (the arena loop of the shooters the owner named).
4. Aggression pays: killing fast and up close keeps you alive and powers you up.
5. The run's music is fast and heavy (industrial metal, 140-175 BPM), and it climbs with the fight.

## Non-goals

- No new models or paid generation: new foes are behaviours on the existing five models (scale, tint, affix, VFX).
- The first two minutes of a new profile's first Act I stay as gentle as 0.11.8 (the beginner work of 0.11.4-0.11.7).
- No copy of any existing game's music: original riffs and progressions in that genre and tempo.

## Anti-goals (a failure even if it works)

- Rubber-banding that punishes a strong build: foe life never scales with the player's damage. The power fantasy
  stays; the supply and the threats grow, not the sponginess.
- Cheap deaths: every new threat is telegraphed with the existing telegraph system, and nothing hits from off screen.
- A phone that stutters: the S22 frame budget (`late_bench`, High and Medium) holds at Act V minute 7.
- A title and Camp that blast metal: the menus keep their somber bed ("somber when necessary", the owner, iteration 3).

## Approaches considered

- **A. The horde** (owner chose, with B): keep the screen full by matching supply to the player's kill rate and
  bringing foes in as visible groups.
- **B. The pressure** (owner chose, with A): new threat behaviours from minute 5 that force movement.
- **C. Lockdowns** (added, owner asked for more): arena encounters that seal you in for three waves.
- **D. Fury** (added): executions and a Berserk state that reward aggression and drive the music.
- **E. The score** (owner asked): the run's music rebuilt as fast industrial metal.
- Dropped: raising foe life or damage again (that is Torment's lever, and it is the complaint: slower, not more
  engaging); raising the foe cap alone (it does not change where or when foes appear); paid music generation.

## Design

### A. The horde stays on screen

1. **The visible area, not the diagonal.** The sim gets the screen's half-width and half-height (world units) next to
   `view_r`. Spawns land just outside the **visible rectangle** (30 units past the nearest edge), and the screen-wide
   picks (Skyfall, the ultimates) choose foes inside the rectangle. Off-screen sides of an upright phone stop
   eating foes.
2. **Supply follows kills.** From minute 2, `spawn_rate` adds a demand term: the smoothed kill rate (10 s window) times
   1.0-1.2, so each kill is replaced. A floor keeps the alive count near a target that rises from 40% of the cap at
   minute 2 to 85% at minute 6. The clock term stays (it sets the early pace).
3. **Foes arrive in packs.** Most spawns come as packs of 6-14 from one direction (a "front"), 30% of them ahead of
   the hero's walking direction, so groups are seen coming instead of trickling in from every side.
4. **A bigger cap where the phone allows.** The cap rises toward `240 + 40 * stage` (Act V 400), limited by
   measurement: if `late_bench` on the phone tiers exceeds the frame budget, the cap stays where it holds.

### B. Threats in the last third

New behaviours on existing models, from minute 5 (Act I from 5:20); Act I draws one or two, Act V all of them:

1. **Warden** (elite brute): shields foes within 120 units (70% less damage taken; a visible ring and links) until
   it dies. Kill it first.
2. **Mortar** (spitter): a telegraphed three-shell volley aimed where you will be (1.2 s warning circles).
3. **Hunters** (runner pack): a V that spawns ahead of you and cuts across your path.
4. **Firebrand** (charger): its charge leaves a burning line for 4 s that blocks and burns.
5. **Closing seal**: a danger ring that shrinks toward you for 6 s; step out through its gap.

### C. Lockdowns

Twice an act, between the second Champion and the boss (about 4:30 and 6:30; Act I once, at 6:30):

- The rift seals a ring around the hero (radius about 0.8 of the short screen side), drawn as shard crystals.
  Crossing it pushes back and stings.
- Three waves: a pack; a pack with a Warden; a pack with a mini-champion. The music jumps to its heaviest layer.
- Clearing breaks the seal: a reward chest (one item a rarity higher), the flasks refilled, a short calm.
- Never a death trap: after 75 s the seal breaks anyway and the chest is lost. Campaign, atlas and daily only.

### D. Fury

- **Executions**: an elite or champion below 20% life staggers (flashes). Walking into it within 60 units executes
  it: health orbs (5% of max life each, 3-5 of them), ultimate charge and a heavy hit sound. No new button.
- **Fury meter**: the combo fills it (full at about 150 kills in a chain); executions add a chunk. Full: Berserk for
  10 s: +50% damage, +20% move speed, 3% life leech, a red edge on the screen (it never covers threats), and the
  music's full layer.

### E. The score: fast and heavy

- **Run tempos**: Act I 140, II 150, III 160, IV 165, V 175 BPM, each act keeping its own key and mode, riffs in a
  low drop tuning. Half-time breakdowns for the boss layer.
- **Instruments**, synthesised in `tools/audio/synth_music.py` (numpy, no paid generation): distorted down-tuned
  guitar chugs (plucked string, asymmetric clipping, a 4x12 cabinet filter), synth bass doubling the riff, a metal kit
  (clicky kick, double-kick sixteenths at peak, cracking snare, china and crash), industrial noise hits, a lead synth.
- **Layers** keep `MusicDirector`'s four stems: bed (a menacing drone and toms), pulse (palm-muted eighths), drive
  (the full riff and double kick), boss (breakdown and lead). Lockdowns and Berserk force drive.
- **Title and Camp** keep a slow somber bed of their own (a separate stream at its own tempo), so the menus stay calm.
- **Budget**: the APK grows by at most 3 MB of Vorbis (stems are 9.7 MB now).
- **Limit**: the music is checked by measurement (tempo, loudness, spectrum, loop seams); the owner judges it by ear.

## Measures of success (bot runs, fresh and lightly upgraded profiles)

- On screen: from minute 3, median foes inside the visible rectangle at least 60% of the cap; never under 25 for
  more than 3 s after minute 4 (Act V, the bot's strongest build).
- Lightly upgraded profile at Normal: Act I wins at least 85%, Act III about 70%, Act V 50-65%; Act V at Torment II
  at most 35%; most deaths after 5:00.
- New profile, Act I at Normal: within one win of 0.11.8 (9 of 16).
- Boss fights: median at least 45 s.
- Phone frame time at Act V minute 7 within the existing budget on High and Medium.

## Calls made in writing this (for the owner to check)

- **Modes**: the horde, threats, executions and Fury apply in every mode; Lockdowns only in campaign, atlas and daily
  (rifts already scale on their own, and the pinnacle is the Herald's fight).
- **Bosses** are never executed and never shielded by a Warden; champions can be executed.
- **Breathers stay**: the director's Relax phase also scales the kill-matched supply, so the fight still breathes.
- **Act I gets metal too**, the slowest at 140 BPM; the title and Camp bed stays slow. The title stage's idle,
  which keeps the bed's time (0.11.8), follows the title bed's own tempo.
- **Torment** keeps its multipliers and rewards; the new pressure comes on every tier.
- **Order of work**, each step measured with the bot before the next: horde, threats, Lockdowns, Fury, score. One
  release (0.12.0) at the end, with What's new notes, the changelog row and the APK.
- **Tests**: unit tests for spawn placement against the visible rectangle, the demand term, Lockdown clean-up (a
  run ending inside one), execution rules, and Fury; the bot matrix for the success measures.
- **Accessibility**: Berserk's edge and the seal respect the existing screen-shake and flash options.

## Left to the builder

The exact numbers inside these targets, the look of shields, seals and the Berserk edge, the riff writing, and how
the sim learns the visible rectangle. Builder's calls are recorded in the plan and the commit messages.
