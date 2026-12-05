# Audio

Everything here was generated for this game and replaces the synthesised placeholder of the same
name (`Sfx` loads `sfx/<name>.wav` and `music/<act>.ogg` when they exist).

- `sfx/*.wav`: ElevenLabs sound effects (via fal), trimmed, mono 44.1 kHz, peak-normalised to the
  level of the synthesised sound each one replaces.
- `music/<act>_<stem>.ogg`: the run's adaptive score, fast industrial metal (142.5 to 172.5 BPM, Act I to V),
  synthesised offline by `python3 tools/audio/synth_music.py all` (numpy, no samples: Karplus-Strong guitars through
  a drive and a 4x12 cab, a synthesised kit): per act a bed (drone and floor toms), pulse (palm-muted chugs and
  bass), drive (the act's riff, double kick, snare on 2 and 4) and boss layer (a half-time breakdown and a lead),
  each exactly 64 s with an A and a B section, seamless (rendered circularly), imported with `loop=true`;
  `stinger_win|lose.ogg`. `scripts/audio/music_director.gd` mixes them live.
- `music/title_bed.ogg`: the title and the Camp's slow, somber bed (the earlier Act I bed at 90 BPM, kept as it
  was), on the director's own player. `tools/audio/verify.py` measures loudness, true peak, seams, onset tempo
  and masking.
- `sfx/w_*, hit_*, r_*, kill_big, kill_elite, boss_die, pick_*, tele_boss, mine_pop, meteor`: synthesised by
  `tools/audio/synth_sfx.py` (FM, additive, filtered noise); `hurt.wav` is the recorded grunt plus a bright sting.

- `voices/<speaker>/<cue>_<n>.ogg`: the ElevenLabs voice pack (not generated yet). Every line is in
  `godot/data/voice_manifest.json`; `python3 tools/gen_voices.py --generate` makes the clips (44.1 kHz mono
  Vorbis, -16 LUFS, `loop=false`) and the game plays any that exist, a chime for the rest. See docs/VOICES.md.

Regenerate with `python3 tools/fal/audio.py sfx <work dir> [names]` and `... music <work dir> [acts]`;
the prompts are in that file. Delete a file to fall back to the synthesiser.
