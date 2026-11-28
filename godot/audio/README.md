# Audio

Everything here was generated for this game and replaces the synthesised placeholder of the same
name (`Sfx` loads `sfx/<name>.wav` and `music/<act>.ogg` when they exist).

- `sfx/*.wav`: ElevenLabs sound effects (via fal), trimmed, mono 44.1 kHz, peak-normalised to the
  level of the synthesised sound each one replaces.
- `music/<act>_<stem>.ogg`: the adaptive score, synthesised offline by `tools/audio/synth_music.py` (numpy, no
  samples): per act a bed (pad and drone), pulse (high arpeggio), drive (drums and bass) and boss layer, each exactly
  64 s with an A and a B section, seamless (rendered circularly), imported with `loop=true`; `stinger_win|lose.ogg`.
  `scripts/audio/music_director.gd` mixes them live. `tools/audio/verify.py` measures loudness, seams and masking.
- `sfx/w_*, hit_*, r_*, kill_big, kill_elite, boss_die, pick_*, tele_boss, mine_pop, meteor`: synthesised by
  `tools/audio/synth_sfx.py` (FM, additive, filtered noise); `hurt.wav` is the recorded grunt plus a bright sting.

- `voices/<speaker>/<cue>_<n>.ogg`: the ElevenLabs voice pack (not generated yet). Every line is in
  `godot/data/voice_manifest.json`; `python3 tools/gen_voices.py --generate` makes the clips (44.1 kHz mono
  Vorbis, -16 LUFS, `loop=false`) and the game plays any that exist, a chime for the rest. See docs/VOICES.md.

Regenerate with `python3 tools/fal/audio.py sfx <work dir> [names]` and `... music <work dir> [acts]`;
the prompts are in that file. Delete a file to fall back to the synthesiser.
