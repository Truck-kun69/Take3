class_name MusicDirector
extends Node
## The adaptive score (tools/audio/synth_music.py): fast industrial metal in the runs. Per act, four synchronised 64 s
## stems in one AudioStreamSynchronized, played by one AudioStreamPlayer on the Music bus:
##   bed    a low drone and floor toms on 1 and 3: under every run, and alone when life is low or it is dark
##   pulse  palm-muted eighth chugs on the root and the bass: in with every run
##   drive  the act's riff, double-kick sixteenths and the snare on 2 and 4: with the pressure (foes close to the
##          hero, elites near, recent hurt), and in full while a Lockdown or Berserk forces it
##   boss   a half-time breakdown and a lead synth line: while a boss is up
## The title and the Camp play title_bed.ogg (0.11.8's somber Act I bed, 90 BPM) on a player of its own; a run fades
## it out and starts its act's stems, and the stems stop again under it (nothing of a run decodes on the title).
## Low life or the dark ducks everything to the bed and closes a low-pass on the Music bus. Every change in a run is a
## fade of the stems' volumes: the stream plays on, never restarted by a change of mix. Only a change of act swaps
## the stream, after the player has faded out. The run's end plays a stinger (music/stinger_win|lose.ogg) over the
## faded stems, then the title bed comes back. The pure part, targets(), is what the tests check.
## Volumes: the player is at music_volume x GAIN (a run under pressure sits near -21 LUFS in game, the four stems in
## full near -19, verify.py); the title bed at music_volume x GAIN x TITLE_GAIN (0.11.8's calm level). VoiceBank ducks the
## Music bus itself; the director only touches its players, the stems and the low-pass effect it adds to the Music
## bus, so the two never fight. Off with sound off and on the Safe sound engine.

const STEMS := ["bed", "pulse", "drive", "boss"]
const DIR := "res://audio/music/"
const TITLE := "res://audio/music/title_bed.ogg"
const TITLE_BPM := 90.0           # the title bed's tempo (its phrase drives the title stage's idle, MenuStage3D)
const TITLE_GAIN := 1.5           # the title bed as loud as 0.11.8's calm bed (its stem at 1.5 in the act's stream)
const GAIN := 0.5
const STINGER_GAIN := 1.0
const TAU_IN := 1.4               # seconds: a layer rising (time constant of the fade)
const TAU_OUT := 2.2              # a layer falling
const TAU_BOSS := 0.5             # the boss layer arriving
const TAU_MASTER := 0.35          # the whole player (act switch, run end)
const LP_OPEN := 20000.0
const LP_SHUT := 700.0
const SENSE_DT := 0.25            # the fight is sampled four times a second
const NEAR_R := 260.0
const END_HOLD := 5.0             # seconds of stinger before the bed returns
const START_DELAY := 0.6          # seconds after boot before the first stem plays: the title fades in, then its bed
## Each act's tempo (tools/audio/synth_music.py): 38, 40, 42, 44 and 46 whole bars in the 64 s loop (the spec's
## 140-175 BPM moved to the nearest tempos that keep the loops whole).
const BPM := [142.5, 150.0, 157.5, 165.0, 172.5]

var player: AudioStreamPlayer     # the act's stems
var title_player: AudioStreamPlayer
var stinger_player: AudioStreamPlayer
var title_vol := 0.0              # the title bed's smoothed level 0..1
var _title_stream: AudioStream
var sync: AudioStreamSynchronized
var act := -1                     # the act whose stems are loaded
var mode := "off"                 # "off", "calm", "run", "end"
var w: World
var vol := [0.0, 0.0, 0.0, 0.0]   # smoothed linear volumes per stem
var lp := LP_OPEN
var press := 0.0                  # smoothed pressure 0..1
var state := {}                   # the last sensed state (targets() input)
var _master := 0.0
var _want_act := -1
var _sense_t := 0.0
var _end_t := 0.0
var _last_sting := -100000
var _lpf: AudioEffectLowPassFilter
var _lp_bus := -1
var _lp_idx := -1
var _stingers := {}
var _applied := [-1.0, -1.0, -1.0, -1.0]
var _age := 0.0

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.bus = &"Music"
	add_child(player)
	title_player = AudioStreamPlayer.new()
	title_player.bus = &"Music"
	add_child(title_player)
	stinger_player = AudioStreamPlayer.new()
	stinger_player.bus = &"Music"
	add_child(stinger_player)

## At exit (the tree torn down): stop and drop the streams and the low-pass. A stopped playback is freed by the audio
## server's mix thread, so one stopped in the last frame before exit can still be counted as leaked; START_DELAY keeps
## the boot's first frames (the release gate's `godot --headless --quit` on a fresh profile) free of any playback.
func _exit_tree() -> void:
	player.stop()
	title_player.stop()
	stinger_player.stop()
	player.stream = null
	title_player.stream = null
	stinger_player.stream = null
	sync = null
	_title_stream = null
	_stingers.clear()
	var k := _lp_index()                             # by identity: another effect added or removed shifts indices
	if k >= 0: AudioServer.remove_bus_effect(_lp_bus, k)
	_lp_bus = -1
	_lpf = null

func _lp_index() -> int:
	if _lp_bus < 0 or _lpf == null: return -1
	for k in AudioServer.get_bus_effect_count(_lp_bus):
		if AudioServer.get_bus_effect(_lp_bus, k) == _lpf: return k
	return -1

## The stems of one act exist (the game falls back to the old ambience when they do not).
static func has_act(a: int) -> bool:
	for k in STEMS:
		if not ResourceLoader.exists(DIR + "%d_%s.ogg" % [a, k]): return false
	return true

## The four stems as one synchronised stream, each looping (equal lengths keep them locked).
static func build(a: int) -> AudioStreamSynchronized:
	var s := AudioStreamSynchronized.new()
	s.stream_count = STEMS.size()
	for i in STEMS.size():
		var st: AudioStream = load(DIR + "%d_%s.ogg" % [a, STEMS[i]])
		if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
		s.set_sync_stream(i, st)
		s.set_sync_stream_volume(i, -80.0)
	return s

## Layer volumes (linear: bed, pulse, drive, boss) and the low-pass cutoff for a state.
##   mode "run": bed + pulse; the drive follows pressure 0..1; a boss up brings the boss layer, the drive full and
##     the pulse eased back; `force` (a Lockdown, Berserk: sense()) brings the pulse and the drive in full
##   danger (life under 35%, or the dark: Engulfed, an Eclipse) fades all but the bed and shuts the low-pass, forced
##     or not (the warning outranks the heavy layer)
##   anything else ("calm": the title bed plays on its own player; "off", "end"): the stems silent
static func targets(s: Dictionary) -> Dictionary:
	var m := String(s.get("mode", "off"))
	if m != "run": return {"vol": [0.0, 0.0, 0.0, 0.0], "lp": LP_OPEN}
	var p := clampf(float(s.get("pressure", 0.0)), 0.0, 1.0)
	var pulse := 0.85
	var drive := 0.25 + 0.75 * smoothstep(0.0, 1.0, p)
	var bl := 0.0
	if bool(s.get("boss", false)):
		pulse = 0.55; drive = 1.0; bl = 1.0
	if bool(s.get("force", false)):
		pulse = 1.0; drive = 1.0
	var low := clampf((0.35 - float(s.get("hp_frac", 1.0))) / 0.2, 0.0, 1.0)
	var danger := maxf(low, clampf(float(s.get("dark", 0.0)), 0.0, 1.0))
	pulse *= 1.0 - 0.85 * danger
	drive *= 1.0 - 0.8 * danger
	bl *= 1.0 - 0.5 * danger
	return {"vol": [1.0 + 0.15 * danger, pulse, drive, bl], "lp": LP_OPEN * pow(LP_SHUT / LP_OPEN, danger)}

## Pressure from a crowd count, elites near and recent damage (a share of max life).
static func pressure_of(near: int, elites: int, hurt_share: float) -> float:
	return clampf(clampf((near - 4) / 26.0, 0.0, 1.0) + 0.35 * mini(elites, 2) + clampf(hurt_share * 2.0, 0.0, 0.5), 0.0, 1.0)

static func audible() -> bool:
	return bool(Save.opt("sound")) and not bool(Save.opt("sfx_safe"))

## One bar of an act's stems, in seconds (Act I: 1.68).
static func bar_s(a: int) -> float:
	return 240.0 / float(BPM[clampi(a, 0, BPM.size() - 1)])

## One bar of what the director plays, in seconds: the title bed's in calm mode (2.67), else the act's.
func phrase_bar_s() -> float:
	return 240.0 / TITLE_BPM if mode == "calm" else bar_s(act if act >= 0 else 0)

## Seconds into the playing loop as heard now (the mix's latency taken off): the title bed's in calm mode, else the
## act's stems; -1 while that one is not playing. The title stage keeps its idle motion on this clock (MenuStage3D).
func clock() -> float:
	var p := title_player if mode == "calm" else player
	if p == null or p.stream == null or not p.playing: return -1.0
	return maxf(0.0, p.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())

# ---------------------------------------------------------------- what the game calls
## The title and the Camp: the title bed on its own player; the act's stems fade out and stop.
func calm() -> bool:
	w = null
	mode = "calm"
	return ResourceLoader.exists(TITLE)

## A run starts: its act's stems (the stream is swapped only when the act changes).
func run(stage: int, world: World) -> bool:
	w = world
	press = 0.0
	_sense_t = 0.0
	state = {"mode": "run", "pressure": 0.0}
	mode = "run"
	return _want(stage)

## The run is over: the stems fade out under a stinger, then the bed returns. False when no stinger can play (the
## caller keeps its own sound).
func sting(win: bool) -> bool:
	if not audible() or float(Save.opt("music_volume")) <= 0.001: return false
	var k := "win" if win else "lose"
	if not _stingers.has(k):
		var p := DIR + "stinger_%s.ogg" % k
		if not ResourceLoader.exists(p): return false
		_stingers[k] = load(p)
	var now := Time.get_ticks_msec()
	if now - _last_sting > 6000:                       # a boss victory and the run's end a moment later: one stinger
		_last_sting = now
		stinger_player.stream = _stingers[k]
		stinger_player.volume_db = linear_to_db(maxf(0.0001, float(Save.opt("music_volume")) * STINGER_GAIN))
		stinger_player.play()
	w = null
	mode = "end"
	_end_t = END_HOLD
	return true

func off() -> void:
	mode = "off"
	w = null
	if player.playing: player.stop()
	if title_player.playing: title_player.stop()
	stinger_player.stop()
	_master = 0.0
	title_vol = 0.0
	_set_lp(LP_OPEN)

func apply_options() -> void:
	if not audible():
		if player.playing: player.stop()
		if title_player.playing: title_player.stop()
		stinger_player.stop()
		_master = 0.0
		title_vol = 0.0
	_apply_volume()

func _want(a: int) -> bool:
	if not has_act(a): return false
	_want_act = a
	return true

# ---------------------------------------------------------------- every frame
func _process(dt: float) -> void:
	step(dt)

func step(dt: float) -> void:
	if not audible() or mode == "off":
		if player.playing and _master <= 0.001: player.stop()
		if title_player.playing and title_vol <= 0.001: title_player.stop()
		_master = move_toward(_master, 0.0, dt * 4.0)
		title_vol = move_toward(title_vol, 0.0, dt * 4.0)
		_apply_volume()
		return
	if _age < START_DELAY:                             # the very first stream waits for the title to settle
		_age += dt
		return
	if mode == "end":
		_end_t -= dt
		if _end_t <= 0.0:
			mode = "calm"
	if mode == "run" and w != null:
		_sense_t -= dt
		if _sense_t <= 0.0:
			_sense_t = SENSE_DT
			state = sense(w)
		var raw := float(state.get("raw", 0.0))
		press += (raw - press) * (1.0 - exp(-dt / (0.7 if raw > press else 4.0)))   # quick to rise, slow to calm
		state["pressure"] = press
	var s := state if mode == "run" else {"mode": mode}
	var tg := targets(s)
	_step_title(dt)
	if mode == "calm" or _want_act < 0:
		# the act's stems fade out and stop: nothing of a run decodes under the title bed
		_master = move_toward(_master, 0.0, dt / TAU_MASTER)
		if player.playing and _master <= 0.001: player.stop()
	elif act != _want_act or sync == null:
		# the act: swap the stream only once the player is silent
		_master = move_toward(_master, 0.0, dt / TAU_MASTER)
		if _master <= 0.001 or not player.playing:
			player.stop()
			sync = build(_want_act)
			act = _want_act
			player.stream = sync
			for i in 4:
				vol[i] = 0.0
				_applied[i] = -1.0
			player.play()
			Diag.first("music act %d" % act)
	else:
		if not player.playing and mode == "run": player.play()     # back from the title: the loop from its top
		var mt := 0.0 if mode == "end" else 1.0
		_master += (mt - _master) * (1.0 - exp(-dt / TAU_MASTER))
	for i in 4:
		var t: float = tg.vol[i]
		var tau := TAU_BOSS if (i == 3 and t > vol[i]) else (TAU_IN if t > vol[i] else TAU_OUT)
		vol[i] += (t - vol[i]) * (1.0 - exp(-dt / tau))
		if absf(vol[i] - t) < 0.002: vol[i] = t
	lp += (float(tg.lp) - lp) * (1.0 - exp(-dt / 0.6))
	_apply_volume()
	_apply_stems()
	_set_lp(lp)

## The fight around the hero (four times a second): foes near, elites near, recent hurt, life, the dark, a boss up.
static func sense(world: World) -> Dictionary:
	var c := world.grid.query(world.pp, NEAR_R, world.sw)
	var elites := 0
	var near := 0
	for q in c:
		var i: int = world.grid.results[q]
		if i >= world.sw.n or (world.sw.flags[i] & Swarm.F_ALLY) != 0: continue
		near += 1
		if (world.sw.flags[i] & Swarm.F_ELITE) != 0: elites += 1
	var boss := world.bosses != null and world.bosses.boss_hp_frac() >= 0.0
	if not boss and world.bosses != null and world.bosses.exile_uid >= 0:
		boss = world.sw.index_of(world.bosses.exile_uid) >= 0
	var dark := world.engulfed()
	if world.director != null and world.director.eclipse(): dark = maxf(dark, 0.6)
	return {"mode": "run", "raw": pressure_of(near, elites, world.recent_dmg / maxf(1.0, world.max_hp)),
		"boss": boss, "hp_frac": world.hp / maxf(1.0, world.max_hp), "dark": dark, "near": near, "elites": elites,
		"force": world.lockdown.active or world.berserk()}

## The title bed: up in calm mode, down otherwise, and stopped once silent (it does not decode under a run). Each
## return to calm starts it from its top.
func _step_title(dt: float) -> void:
	var on := mode == "calm"
	if on and not title_player.playing:
		if _title_stream == null and ResourceLoader.exists(TITLE):
			_title_stream = load(TITLE)
			if _title_stream is AudioStreamOggVorbis: (_title_stream as AudioStreamOggVorbis).loop = true
		if _title_stream != null:
			title_player.stream = _title_stream
			title_player.play()
			Diag.first("music title")
	var t := 1.0 if on else 0.0
	title_vol += (t - title_vol) * (1.0 - exp(-dt / (TAU_IN if t > title_vol else TAU_MASTER)))
	if absf(title_vol - t) < 0.002: title_vol = t
	if not on and title_player.playing and title_vol <= 0.001: title_player.stop()

func _apply_volume() -> void:
	var mv := float(Save.opt("music_volume")) * GAIN
	player.volume_db = linear_to_db(maxf(0.00001, mv * _master))
	title_player.volume_db = linear_to_db(maxf(0.00001, mv * TITLE_GAIN * title_vol))

func _apply_stems() -> void:
	if sync == null: return
	for i in 4:
		if absf(vol[i] - _applied[i]) < 0.001: continue
		_applied[i] = vol[i]
		sync.set_sync_stream_volume(i, linear_to_db(maxf(vol[i], 0.0001)))

## The low-pass: an AudioEffectLowPassFilter added to the Music bus once, enabled only while it is closing.
func _set_lp(hz: float) -> void:
	if _lp_bus < 0:
		_lp_bus = AudioServer.get_bus_index("Music")
		if _lp_bus < 0: return
		_lpf = AudioEffectLowPassFilter.new()
		_lpf.db = AudioEffectFilter.FILTER_12DB
		_lpf.cutoff_hz = LP_OPEN
		AudioServer.add_bus_effect(_lp_bus, _lpf)
	_lp_idx = _lp_index()
	if _lp_idx < 0: return
	var on := hz < 16000.0
	if AudioServer.is_bus_effect_enabled(_lp_bus, _lp_idx) != on:
		AudioServer.set_bus_effect_enabled(_lp_bus, _lp_idx, on)
	if on: _lpf.cutoff_hz = hz
