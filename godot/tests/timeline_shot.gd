extends Node
## Timeline capture (0.13 goal 6). A bot-played campaign run through the real main.tscn, advanced quickly with the
## render loop switched off, frozen and drawn only at the capture times.
##   xvfb-run -a -s "-screen 0 2400x2400x24" godot --path godot --rendering-method mobile --resolution 2340x1080 res://tests/timeline_shot.tscn -- <act 0-4> <hero> <seed> <profile fresh|mid> <invuln 0|1> <outdir> <tag> <targets> [gfx 0-2]
## The mid profile is res://tests/fixtures/mid_profile.var. gfx is the quality tier (2 = High).
## targets: comma list of run seconds, plus "boss" (2 s after the boss comes) and "bossmid" (boss life <= 50%), and the top
## band's text (R12, 0.13 final review): "lock" (the first Lockdown, 0.4 s in: its banner over wave 1's breaches), "sub<s>"
## (from <s> run seconds, once the band is clear: a two-line subtitle, then a top row) and "tip<s>" (the same: a top row, then
## the coach's tip); the text is held on screen until the frame is drawn (the sim is frozen then; the HUD's clocks are not).
## Each prints a BAND line: what stood in the top band and where the breaches and the rows' members are drawn (_stage).
## Writes <outdir>/<tag>_<label>.png, <outdir>/<tag>_log.csv (one row a second), <outdir>/<tag>_frames.json.
const FRAME_STEP := 20                 # sim ticks a frame while advancing
var main: Node
var w: World
var bot: Bot
var out := ""
var tag := ""
var act := 4
var hero := 2
var seed_ := 4207
var invuln := false
var targets: Array = []                # [{label, kind: "t"|"boss"|"bossmid", t}]
var ti := 0
var phase := 0
var wait := 0
var log_rows: Array = []
var frames: Array = []
var next_sample := 0.0
var boss_t := -1.0
var end_info := {}
var hp_low := 1.0
var wall0 := 0
var shot_label := ""
var hold := ""                         # the band's text the frame holds on screen: "lock", "sub", "tip"
var settle := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	act = int(a[0]); hero = int(a[1]); seed_ = int(a[2])
	var prof := String(a[3])
	invuln = int(a[4]) == 1
	out = String(a[5]); tag = String(a[6])
	for tk in String(a[7]).split(","):
		if tk == "boss": targets.append({"label": "boss", "kind": "boss", "t": 0.0})
		elif tk == "bossmid": targets.append({"label": "bossmid", "kind": "bossmid", "t": 0.0})
		elif tk == "lock": targets.append({"label": "lock", "kind": "lock", "t": 0.0})
		elif tk.begins_with("sub") or tk.begins_with("tip"): targets.append({"label": tk, "kind": tk.substr(0, 3), "t": float(tk.substr(3))})
		else: targets.append({"label": "t%04d" % int(tk), "kind": "t", "t": float(tk)})
	var gfx := int(a[8]) if a.size() > 8 else 2
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("SHOT_SAFE") != "":
		var m := OS.get_environment("SHOT_SAFE").split(",")
		UIKit.safe_override = Vector4(float(m[0]), float(m[1]), float(m[2]), float(m[3]))
	var sv := get_node("/root/Save")
	sv.path = "user://cap_%d.json" % OS.get_process_id()
	if prof == "fresh": sv.data = sv.defaults()
	else:
		var f := FileAccess.open("res://tests/fixtures/mid_profile.var", FileAccess.READ)
		sv.data = str_to_var(f.get_as_text()); f.close()
		sv.data.nemesis = {}
		sv.data.prophecy.active = {}
	sv.data.options.sound = false
	sv.data.options.gfx = gfx
	sv.data.hero = hero
	sv.data.intro_seen = true
	sv.data.options.show_fps = false
	main = load("res://scenes/main.tscn").instantiate()
	main.bot_drive = true
	add_child(main)
	wall0 = Time.get_ticks_msec()

func _label_now() -> String:
	return "%d:%02d" % [int(w.t) / 60, int(w.t) % 60]

func _live_counts() -> Dictionary:
	var alive := 0; var on := 0; var near := 0; var wave := 0; var hunters := 0; var champs := 0
	var r2 := w.view_r * w.view_r
	for i in w.sw.n:
		if w.sw.hp[i] <= 0.0 or (w.sw.flags[i] & Swarm.F_ALLY) != 0: continue
		alive += 1
		if w.on_screen(w.sw.pos[i]): on += 1
		if w.sw.pos[i].distance_squared_to(w.pp) <= r2: near += 1
		if w.sw.tag[i] == Lockdown.FOE_TAG: wave += 1
		if (w.sw.flags[i] & Swarm.F_HUNTER) != 0: hunters += 1
	var seals := 0
	for z in w.teles:
		if String(z.tag) == World.SEAL_TAG: seals += 1
	return {"alive": alive, "onscreen": on, "near": near, "wave_foes": wave, "hunters": hunters, "seals": seals,
		"wardens": w.role_count(Swarm.F_WARDEN), "mortars": w.role_count(Swarm.F_MORTAR), "firebrands": w.role_count(Swarm.F_FIREBRAND)}

func _state() -> Dictionary:
	var c := _live_counts()
	var L := w.lockdown
	var boss_frac := -1.0
	for u in w.boss_uids:
		var i := w.sw.index_of(u)
		if i >= 0 and w.sw.hp[i] > 0.0: boss_frac = w.sw.hp[i] / maxf(1.0, w.sw.mhp[i])
	c.merge({"t": snappedf(w.t, 0.01), "clock": _label_now(), "kills": w.kills, "hp_pct": snappedf(100.0 * w.hp / maxf(1.0, w.max_hp), 0.1),
		"lvl": w.lvl, "fury": snappedf(w.fury, 0.1), "berserk": w.berserk(),
		"lockdown_active": L.active, "lockdown_wave": L.wave if L.active else 0, "lockdown_calm": snappedf(L.calm, 0.1),
		"lockdown_left": snappedf(L.left, 0.1), "lockdowns_started": L.started, "lockdowns_cleared": L.cleared, "lockdowns_timeout": L.timed_out,
		"boss_alive_frac": snappedf(boss_frac, 0.001), "view_r": snappedf(w.view_r, 0.1), "cap": w.foe_cap(), "executions": int(w.metrics.executions),
		"threats_total": (w.metrics.threats as Dictionary).duplicate(), "wall_s": (Time.get_ticks_msec() - wall0) / 1000})
	return c

func _begin() -> void:
	seed(seed_ * 31 + 7)                      # the global rng (Bot.pick's noise) is seeded: the run repeats
	Entitlement.set_dev_unlock(true)        # a tool, not a player: never gated
	main.start({"mode": "campaign", "stage": act, "torment": 0, "seed": seed_})
	w = main.world
	main.set_process(false)                   # this script steps the sim; main's own clock stays out
	for sig in [w.level_up, w.merchant_open, w.forge_open, w.whisper_open]:
		for c in sig.get_connections(): sig.disconnect(c.callable)
	main.view3d.alpha = 1.0
	if invuln: w.stats.set_source("smoke", [["invuln", "add", 1.0]])
	bot = Bot.new(w, seed_)
	next_sample = 0.0
	RenderingServer.render_loop_enabled = false
	phase = 1

func _due() -> bool:
	if ti >= targets.size(): return false
	var T: Dictionary = targets[ti]
	match T.kind:
		"t": return w.t >= float(T.t)
		"boss": return boss_t >= 0.0 and w.t >= boss_t + 2.0
		"bossmid":
			if not w.boss_spawned: return false
			for u in w.boss_uids:
				var i := w.sw.index_of(u)
				if i >= 0 and w.sw.hp[i] > 0.0 and w.sw.hp[i] <= 0.5 * w.sw.mhp[i]: return true
			return false
		"lock": return w.lockdown.active
		"sub", "tip": return w.t >= float(T.t) and main.hud.banner_time <= 0.0 and not main.subtitles.is_showing()   # a clear band
	return false

## Ticks a frame while advancing: FRAME_STEP, or one game frame at a time (_game_frame) from 3 s before the first Lockdown
## when it is the next target, so the camera follows the hero as in the game when the breaches are placed.
func _near_lock() -> bool:
	if ti >= targets.size() or String(targets[ti].kind) != "lock": return false
	var lt := w.lockdown_times()
	return not lt.is_empty() and w.t >= lt[0] - 3.0

## The open view's top, as the build's own main gives it before a frame's ticks (main.gd's _sim): Main.feed_open (R12), or,
## before it, the top HUD row's foot.
func _feed() -> void:
	if main.has_method("feed_open"): main.feed_open()
	elif main.view3d != null: main.view3d.open_top_px = Hud.top_row_bottom(UIKit.safe_margins(get_viewport().get_visible_rect().size))

## One frame of the game at 60 fps around a staged target: main's part (the open view, one tick), then the view's (the camera
## follows the hero and the view casts the open view again), as main.gd's _process and the view's run. The engine's own
## frames meanwhile are short (the render loop is off) and move the camera very little.
func _game_frame(think: bool) -> void:
	if think: bot.think()
	else: _still()
	_feed()
	w.step(1.0 / 60.0)
	if main.view3d != null: main.view3d._process(1.0 / 60.0)

## The hero stands still (the bot does not think).
func _still() -> void:
	w.in_move = Vector2.ZERO
	w.in_roll = false

## The band's text staged for the frame stays on screen until it is drawn: the banner opaque and landed, the subtitle and the
## tip not run out.
func _hold_text() -> void:
	match hold:
		"lock": main.hud.banner_time = main.hud.banner_dur - 0.5
		"sub": main.subtitles._left = maxf(main.subtitles._left, 1.0)
		"tip": main.coach.shown_t = 0.0

## A top row (as the supply sends one), past the foe cap: how many came, and how many stand in its tear (the rest take the
## off-screen pack's path).
var _row_info := {}
func _row() -> void:
	_feed()
	var nt := w.tears.size()
	var made := w.spawn_row(10, Vector2.UP, -1.0, false)
	_row_info = {"made": made, "stood": w.tears[w.tears.size() - 1].uids.size() if w.tears.size() > nt else 0}

func _show_tip() -> void:
	var C: Coach = main.coach
	if C.w == null: C.bind(w, main.touch)
	C.active = "goal"
	C._show_panel(Coach.prompt("goal", false, w))

## The frame is drawn with the camera where the last game frame left it (the view's own process stops until it is saved).
func _to_shot() -> void:
	if hold != "" and main.view3d != null: main.view3d.set_process(false)
	phase = 2
	wait = 6
	RenderingServer.render_loop_enabled = true

## A target with text in the top band. "lock": the Lockdown has just started (its banner and wave 1's breaches placed, the
## bot playing at game pace since 3 s before); LOCK_SETTLE more game frames (the ring arms, the breaches open), then the frame.
## "sub" and "tip" come with the band clear: the rows standing lift (they charge, leaving the edge to the staged row), the
## supply and the coach's own prompts pause until the frame is saved, the hero stops and CALM game frames pass (the camera
## settles on him); "sub" then puts up a two-line subtitle (any other line taken down), lets it lay out (3 frames) and sends a
## top row; "tip" sends the row, runs ROW_SETTLE game frames, puts up the coach's tip and lets it lay out; then the frame.
const LOCK_SETTLE := 24
const CALM := 60
const ROW_SETTLE := 20
var lock_start := {}
var _acc := 0.0
func _stage(kind: String) -> void:
	hold = kind
	if kind == "lock":
		lock_start = {"band_foot": main.hud.band_foot() if main.hud.has_method("band_foot") else -1.0, "breaches_drawn": _drawn(w.lockdown.breaches)}
		settle = LOCK_SETTLE
	else:
		for tr: World.Tear in w.tears:
			if not tr.fixed and tr.lift > w.t: tr.lift = w.t
		_acc = w.spawn_acc
		w.spawn_acc = -1.0e9
		var C: Coach = main.coach                     # the coach's own prompt down, and none new until the frame is saved
		C.active = ""
		C._show_panel("")
		C.gap = 1.0e9
		settle = CALM
	phase = 4

func _process(_dt: float) -> void:
	if phase == 0:
		if Time.get_ticks_msec() - wall0 > 1500: _begin()
		return
	if phase == 4:                                  # game frames: the Lockdown runs on, or the hero stands
		_hold_text()
		var k := 0
		while k < FRAME_STEP and settle > 0 and not w.over:
			_game_frame(hold == "lock")
			_hold_text()
			settle -= 1
			k += 1
		if settle > 0 and not w.over: return
		match hold:
			"lock": _to_shot()
			"sub":
				if not _subbed:
					_subbed = true
					var S: Subtitles = main.subtitles
					S._queue.clear()
					S._left = 0.0
					S.exchange([["Captain Brask", Color("cfe8c0"),
						"Hold here. They gather in the tears at the edge of what you can see, and when a tear closes they all charge at once.", 3.0]])
					wait = 3
					phase = 5
				else: _to_shot()
			"tip":
				if not _rowed:
					_rowed = true
					_row()
					settle = ROW_SETTLE
				else:
					_show_tip()
					wait = 3
					phase = 6
		return
	if phase == 5 or phase == 6:                    # the staged text lays out
		_hold_text()
		wait -= 1
		if wait > 0: return
		if phase == 5:
			_row()
			settle = ROW_SETTLE
			phase = 4
		else: _to_shot()
		return
	if phase == 1:
		var n := 0
		var per := 1 if _near_lock() else FRAME_STEP
		while n < per and not w.over and ti < targets.size():
			if per == 1: _game_frame(true)
			else:
				bot.think()
				_feed()
				w.step(1.0 / 60.0)
			n += 1
			hp_low = minf(hp_low, w.hp / maxf(1.0, w.max_hp))
			if not w.whisper_offer.is_empty(): w.accept_bargain(Bot.bargain(w.whisper_offer, seed_))
			while w.pending > 0: w.apply_choice(Bot.pick(w.make_choices(), w))
			if boss_t < 0.0 and w.boss_spawned: boss_t = w.t
			if w.t >= next_sample:
				next_sample = floorf(w.t) + 1.0
				var s := _state()
				log_rows.append(s)
			if _due():
				shot_label = String(targets[ti].label)
				var kind := String(targets[ti].kind)
				if kind == "lock" or kind == "sub" or kind == "tip": _stage(kind)
				else: _to_shot()
				return
		if w.over or ti >= targets.size():
			end_info = {"over": w.over, "won": w.won, "t": snappedf(w.t, 0.1), "killer": w.killer, "hp_low_pct": snappedf(hp_low * 100.0, 0.1)}
			_finish()
		return
	if phase == 2:
		_hold_text()
		wait -= 1
		if wait > 0: return
		phase = 3
		_shoot()

var _subbed := false
var _rowed := false

func _shoot() -> void:
	await RenderingServer.frame_post_draw
	var st := _state()
	st["label"] = shot_label
	st["file"] = "%s_%s.png" % [tag, shot_label]
	get_viewport().get_texture().get_image().save_png(out.path_join(st.file))
	frames.append(st)
	print("SHOT ", st.file, " t=", st.clock, " alive=", st.alive, " on=", st.onscreen)
	if hold != "":
		var info := _band_info()
		if hold == "lock": info["at_start"] = lock_start
		else: info["staged_row"] = _row_info
		print("BAND ", JSON.stringify(info))
		if hold == "tip": main.coach._show_panel("")
		if hold == "sub" or hold == "tip":
			w.spawn_acc = _acc
			main.coach.active = ""
			main.coach.gap = 2.0
		if main.view3d != null: main.view3d.set_process(true)
		hold = ""
		_subbed = false
		_rowed = false
	ti += 1
	RenderingServer.render_loop_enabled = false
	phase = 1

## What stood in the top band when a staged frame was drawn (canvas units): the band's foot (R12) and the top row's, the banner,
## subtitle and tip, where the Lockdown's breaches and the standing rows' members are drawn.
func _band_info() -> Dictionary:
	var H: Hud = main.hud
	var vs := H.get_viewport_rect().size
	var S: Subtitles = main.subtitles
	var C: Coach = main.coach
	var info := {"canvas": [vs.x, vs.y], "top_row": Hud.top_row_bottom(UIKit.safe_margins(vs)),
		"band_foot": H.band_foot() if H.has_method("band_foot") else -1.0,
		"banner": H.banner_t.text if H.banner_time > 0.0 else "", "banner_compact": H._compacted,
		"banner_foot": H.banner_box.position.y + H.banner_box.get_combined_minimum_size().y,
		"subtitle_foot": S._panel.get_global_rect().end.y if S._panel.visible else -1.0,
		"tip_shown": C._panel.visible, "tip_foot": C._panel.position.y + C._panel.size.y if C._panel.visible else -1.0,
		"tip_waits": bool(C.get("row_wait")) if C.get("row_wait") != null else false}
	info["breaches_drawn"] = _drawn(w.lockdown.breaches) if w.lockdown.active else []
	info["hero_drawn"] = _drawn(PackedVector2Array([w.pp]))
	var ys: Array = []
	for tr: World.Tear in w.tears:
		if w.t >= tr.lift: continue
		for u in tr.uids:
			var i := w.sw.index_of(u)
			if i < 0: continue
			var d: Vector2 = H.project.call(w.sw.pos[i])
			if d.x >= 0.0 and d.x <= vs.x and d.y >= 0.0 and d.y <= vs.y: ys.append(snappedf(d.y, 1.0))
	ys.sort()
	info["row_members_on_screen_y"] = ys
	return info

## Where world points are drawn on the canvas now (the HUD's projection: the camera as it stands).
func _drawn(ps: PackedVector2Array) -> Array:
	var out: Array = []
	for p in ps:
		var d: Vector2 = main.hud.project.call(p)
		out.append([snappedf(d.x, 1.0), snappedf(d.y, 1.0)])
	return out

func _finish() -> void:
	phase = 9
	RenderingServer.render_loop_enabled = true
	var f := FileAccess.open(out.path_join(tag + "_log.csv"), FileAccess.WRITE)
	f.store_line("t,alive,onscreen,near,kills,hp_pct,fury,berserk,lockdown_wave,lockdown_calm,wardens,mortars,firebrands,hunters,seals,wave_foes,boss_frac,cap,lvl")
	for s in log_rows:
		f.store_line("%d,%d,%d,%d,%d,%s,%s,%d,%d,%s,%d,%d,%d,%d,%d,%d,%s,%d,%d" % [int(s.t), s.alive, s.onscreen, s.near, s.kills, s.hp_pct, s.fury, 1 if s.berserk else 0,
			s.lockdown_wave, s.lockdown_calm, s.wardens, s.mortars, s.firebrands, s.hunters, s.seals, s.wave_foes, s.boss_alive_frac, s.cap, s.lvl])
	f.close()
	var j := FileAccess.open(out.path_join(tag + "_frames.json"), FileAccess.WRITE)
	j.store_string(JSON.stringify({"tag": tag, "act": act, "hero": hero, "hero_id": w.hero_id, "seed": seed_, "invuln": invuln, "end": end_info,
		"boss_t": boss_t, "frames": frames, "lockdowns": {"started": w.lockdown.started, "cleared": w.lockdown.cleared, "timeout": w.lockdown.timed_out, "dropped": w.lockdown.dropped}}, "  "))
	j.close()
	print("END ", JSON.stringify(end_info))
	get_tree().quit()
