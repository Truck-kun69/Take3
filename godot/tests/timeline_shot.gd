extends Node
## Timeline capture (0.13 goal 6). A bot-played campaign run through the real main.tscn, advanced quickly with the
## render loop switched off, frozen and drawn only at the capture times.
##   xvfb-run -a -s "-screen 0 2400x2400x24" godot --path godot --rendering-method mobile --resolution 2340x1080 res://tests/timeline_shot.tscn -- <act 0-4> <hero> <seed> <profile fresh|mid> <invuln 0|1> <outdir> <tag> <targets> [gfx 0-2]
## The mid profile is res://tests/fixtures/mid_profile.var. gfx is the quality tier (2 = High).
## targets: comma list of run seconds, plus "boss" (2 s after the boss comes) and "bossmid" (boss life <= 50%).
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

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	act = int(a[0]); hero = int(a[1]); seed_ = int(a[2])
	var prof := String(a[3])
	invuln = int(a[4]) == 1
	out = String(a[5]); tag = String(a[6])
	for tk in String(a[7]).split(","):
		if tk == "boss": targets.append({"label": "boss", "kind": "boss", "t": 0.0})
		elif tk == "bossmid": targets.append({"label": "bossmid", "kind": "bossmid", "t": 0.0})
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
	return false

func _process(_dt: float) -> void:
	if phase == 0:
		if Time.get_ticks_msec() - wall0 > 1500: _begin()
		return
	if phase == 1:
		var n := 0
		while n < FRAME_STEP and not w.over and ti < targets.size():
			bot.think()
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
				phase = 2
				wait = 6
				RenderingServer.render_loop_enabled = true
				return
		if w.over or ti >= targets.size():
			end_info = {"over": w.over, "won": w.won, "t": snappedf(w.t, 0.1), "killer": w.killer, "hp_low_pct": snappedf(hp_low * 100.0, 0.1)}
			_finish()
		return
	if phase == 2:
		wait -= 1
		if wait > 0: return
		phase = 3
		_shoot()

func _shoot() -> void:
	await RenderingServer.frame_post_draw
	var st := _state()
	st["label"] = shot_label
	st["file"] = "%s_%s.png" % [tag, shot_label]
	get_viewport().get_texture().get_image().save_png(out.path_join(st.file))
	frames.append(st)
	print("SHOT ", st.file, " t=", st.clock, " alive=", st.alive, " on=", st.onscreen)
	ti += 1
	RenderingServer.render_loop_enabled = false
	phase = 1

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
