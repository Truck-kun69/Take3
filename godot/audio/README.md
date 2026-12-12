# Audio

Each file here replaces the synthesised placeholder of the same name that `Sfx` builds in code (`Sfx` loads
`sfx/<name>.wav` and `music/<act>.ogg` when they exist). Delete a file to fall back to that placeholder. Where each
sound comes from:

- `sfx/*.wav` (61 files): 33 are ElevenLabs sound effects made through fal and 28 are synthesised by code.
  - ElevenLabs (via fal), trimmed, mono 44.1 kHz, peak-normalised to the level of the placeholder each replaces:
    `shoot, kill, impact, crit, gem, coin, hurt, nova, fire, ice, zap, thunder, explode, boss, roll, perfect, ult,
    flask, heal, event, pylon, level, win, lose, craft, click, break, step, react, drop_magic, drop_rare,
    drop_legendary, drop_currency` (the prompts are in `tools/fal/audio.py`). `hurt.wav` is that recorded grunt plus
    a synthesised bright sting.
  - Synthesised by `tools/audio/synth_sfx.py` (FM, additive, filtered noise): `w_*, hit_*, r_*, kill_big,
    kill_elite, execute, boss_die, pick_*, tele_boss, tele_exile, tele_herald, mine_pop, meteor`.
  - `sfx/fire_crackle.ogg` and `fire_rumble.ogg` are the Emberwitch's fire loops, synthesised by `Sfx` and baked by
    `tools/bake_loops.sh`.
- `music/`: the whole score is synthesised by code, with no samples and no AI music model. `<act>_<stem>.ogg` is the
  run's adaptive score, fast industrial metal (142.5 to 172.5 BPM, Act I to V), made offline by
  `python3 tools/audio/synth_music.py all` (numpy: Karplus-Strong guitars through a drive and a 4x12 cab, a synthesised
  kit): per act a bed (drone and floor toms), pulse (palm-muted chugs and bass), drive (the act's riff, double kick,
  snare on 2 and 4) and boss layer (a half-time breakdown and a lead), each exactly 64 s with an A and a B section,
  seamless (rendered circularly), imported with `loop=true`; `stinger_win|lose.ogg`.
  `scripts/audio/music_director.gd` mixes them live.
- `music/title_bed.ogg`: the title and the Camp's slow, somber bed (an earlier synthesised Act I bed at 90 BPM, kept as
  it was), on the director's own player. `tools/audio/verify.py` measures loudness, true peak, seams, onset tempo
  and masking.
- `voices/<speaker>/<cue>_<n>.ogg` (61 files): the ElevenLabs voice pack, generated through fal on 24 November 2026
  for the four exiles, the narrator and the bosses. Every line is in `godot/data/voice_manifest.json`;
  `python3 tools/gen_voices.py --generate` makes the clips (44.1 kHz mono Vorbis, -16 LUFS, `loop=false`) and the
  game plays any that exist, a chime for the rest. See docs/VOICES.md.

Regenerate the recorded effects with `python3 tools/fal/audio.py sfx <work dir> [names]` (the script's `music`
command, a text-to-music model, is not how the shipped score was made).
