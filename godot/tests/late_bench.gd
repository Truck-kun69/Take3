extends Node
## The phone budget (docs/OPTIMIZATION.md O8): a late-run fight frozen in place, timed against the frame budget.
##   xvfb-run -a godot --path godot --rendering-method mobile --resolution 1280x720 res://tests/late_bench.tscn -- [gfx 1-3] [out.png]
## or headless (godot --headless --path godot res://tests/late_bench.tscn -- [gfx 1-3]): nothing is drawn, so the view's
## time is its scripts' own, without the waits on lavapipe's rendering server.
## The sample (R42, R59): Act V of a campaign at minute 7, the hero sealed in a Lockdown's third wave (78 + the
## mini-champion) with Berserk held on, the act's cap of supply foes alive (World.foe_cap(): 240 + 40 x 4 = 400, at most
## the tier's Quality.foe_cap_limit()) with three Wardens, six Mortars and five Firebrands among them, and a Hunter pack
## (9). As in a run, the wave and the pack come on top of the cap (foe_cap() limits neither). Foes have x40 life and the
## bench tops the supply back up each frame, so the sample holds. Seeded, so every run builds the same fight.
## The sim is timed over the ticks of the last SIM_S s before minute 7 (World.profile: its parts' sum per tick); at
## minute 7 the clock freezes, three frames settle, and the view is timed over FRAMES - 1 frames of the unchanging
## scene (WorldView3D.profile: its parts' sum per frame). The gate (R60) is headless sim + view <= GATE_MS, the median of
## three runs, on High and Medium; each line prints its run's PASS or FAIL. The lines a phone 4x and 5x slower than this
## desktop would need for a 16.6 ms frame (LINE_4X_MS, LINE_5X_MS; R57) and, under xvfb, the wall-clock frame (lavapipe
## draws on the CPU) are information, not gates.
## Env LATE_SEED=<int> replaces the seed 4207 (the LATE line prints it; tools/late_compare.py runs six); LATE_OFF=feature,feature turns Quality features off; LATE_FOES (the supply foes alive), LATE_LIFE (the foes' life
## multiplier), LATE_GEMS, LATE_SURF override the scene; LATE_HIDE=part,... hides view parts; LATE_PARTS=1 also prints
## the sim's and the view's costliest parts and times R58's suspects (nearest_target, the overlay's ward scan, view_r).
## LATE_EDGE=1 (0.13 goal 1) stands a third of the supply foes (LATE_FOES or the cap, rounded down) as shrouded rows on both long
## edges of the open view, made with World.spawn_row (half on the top edge, the rest on the bottom; repeated calls fill the second
## rank) with a hold far longer than the bench, so they never lift, and their tears are drawn. They count among the supply's
## cap (the top-up keeps the total), so the rest of the supply is two thirds. The LATE line prints `edge <n>`: the shrouded
## foes alive at the freeze (the rows' slots limit it: at most about 90 of a third, 133, fit the open view's two long edges).
## LATE_EDGE_ROW=<n> sets the pack size of LATE_EDGE's rows (default 8; 1 is the worst case for the tear strips, one tear a foe).
## LATE_KIT=proj swaps the hero's weapons for a projectile build (wisp, totem, bolt, glaive, +2 projectiles), whose shots
## re-aim through World.nearest_target while they fly. LATE_OPEN=1 leaves the Lockdown out: the same cap of supply foes,
## roles and Hunter pack, but no sealed ring, and the balance harness's Bot walks the hero (kiting, as in a run), so the
## foes stand spread and a wisp lives its flight (R60.3 in open ground: the fix round's finding 3).
var SEED := int(OS.get_environment("LATE_SEED")) if OS.get_environment("LATE_SEED") != "" else 4207
const STAGE := 4                        # Act V
const MINUTE_7 := 420.0
const WARM_S := 2.0                     # live seconds before the sim is timed: the pack runs in, the Mortars' volleys land
const SIM_S := 2.0                      # live seconds of ticks timed
var life_m := float(OS.get_environment("LATE_LIFE")) if OS.get_environment("LATE_LIFE") != "" else 40.0
const GATE_MS := 8.0                    # R60: headless sim + view, the median of three runs, High and Medium
const LINE_4X_MS := 4.2                 # R57's lines, information only
const LINE_5X_MS := 3.3
const KITS := {"": ["aura", "wisp", "nova", "storm"], "proj": ["wisp", "totem", "bolt", "glaive"]}
const FRAMES := 40
var main: Node
var t := 0.0
var phase := 0
var frames := 0
var settle := 0
var t0 := 0
var out := ""
var rng := RandomNumberGenerator.new()
var total := 0                          # foes the sample holds: the supply's cap + the wave + the pack
var cap := 0
var wave_n := 0
var hunters_n := 0
var sim_ms := 0.0
var sim_ticks := 0
var sim_parts := {}
var sim_nt := 0                         # World.nearest_target calls over the timed ticks
var sim_nt_us := 0                      # and their time
var proj_sum := 0                       # projectiles alive, summed over the timed frames
var proj_frames := 0
var open := OS.get_environment("LATE_OPEN") != ""
var bot: Bot = null

func _env(k: String, d: int) -> int:
	return int(OS.get_environment(k)) if OS.get_environment(k) != "" else d

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sv := get_node("/root/Save")
	sv.path = "user://late_profile.json"
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.options.show_fps = true
	sv.data.options.gfx = int(a[0]) if a.size() > 0 else 2
	sv.data.hero = 2
	if a.size() > 1: out = a[1]
	if OS.get_environment("LATE_OFF") != "": sv.data.options.gfx_off = Array(OS.get_environment("LATE_OFF").split(","))
	rng.seed = SEED
	main = load("res://scenes/main.tscn").instantiate()
	main.bot_drive = true
	add_child(main)

## A foe of the act's supply on screen around the hero, x life_m life.
func _supply(w: World, k: int) -> int:
	var i := w._supply_foe(k, w.pp + Vector2(rng.randf_range(-520, 520), rng.randf_range(-320, 320)))
	if i >= 0: w.sw.scale_hp(i, life_m)
	return i

## One more foe of kind k until `flag`'s role count reaches n (the supply may have made some already).
func _roles(w: World, k: int, flag: int, n: int, make: Callable) -> void:
	var tries := 0
	while w.role_count(flag) < n and tries < 4 * n:
		tries += 1
		var i := _supply(w, k)
		if i >= 0 and (w.sw.flags[i] & flag) == 0: make.call(i)

func _build(w: World) -> void:
	w.stats.set_source("b", [["max_hp", "add", 1e6], ["regen", "add", 1e5]])
	w.hp = 1e6
	w.weapons.clear()
	var kit := OS.get_environment("LATE_KIT")
	for id in KITS[kit]:
		w.weapons[id] = {"lv": 5, "evo": true, "t": 0.0, "gems": []}
		w.wlocal[id] = Stats.new()
	if kit == "proj": w.stats.set_source("kit", [["proj_count", "add", 2.0]])
	w.lvl = 34
	w.need = 1.0e12                     # no level-up screen stops the clock
	w.t = MINUTE_7 - WARM_S - SIM_S
	w.champions_met = 2                 # both of the act's Rift Champions came at 2:40 and 5:20
	# the ground around a hero who has stood here a while, built before the clock runs: a prefetch call builds one slice
	# (GEN_ROWS rows) of each chunk it lacks, so it takes a call a slice; and one ring past the run's four, since the
	# hero starts on a chunk corner (the origin) and any step crosses it (R60: d74b0f2's single call left 32 chunks two
	# slices short, and the sim timed their building, 0.14-0.23 ms a tick, as if the hero were on the move)
	for k in ceili(float(Terrain.CN + 2) / Terrain.GEN_ROWS): w.terrain.prefetch(w.pp, 5, 1 << 20)
	for k in _env("LATE_SURF", 14):
		w.terrain.pour(w.pp + Vector2(rng.randf_range(-420, 420), rng.randf_range(-260, 260)), rng.randf_range(40, 90), Terrain.Surf.BLOOD if k % 3 != 0 else Terrain.Surf.POISON, 60.0)
	for k in _env("LATE_GEMS", 260):
		w.add_gem(w.pp + Vector2(rng.randf_range(-520, 520), rng.randf_range(-320, 320)), 1.0)
	# the Lockdown at its third wave: Act V's two are both this one, so the schedule starts no other; wave 1's foes
	# stay as foes of the supply. LATE_OPEN: none (no seal, no wave), and the Bot walks the hero
	var ld := w.lockdown
	ld._next = w.lockdown_times().size()
	if open:
		bot = Bot.new(w, 1)
	else:
		ld.start(w)
		for u in ld._uids:
			var i := w.sw.index_of(u)
			if i >= 0: w.sw.set_tag(i, 0)
		ld._uids.clear()
		ld.wave = 2
		ld._next_wave(w)
		wave_n = ld._uids.size()
		for u in ld._uids: w.sw.scale_hp(w.sw.index_of(u), life_m)
	for i in w.sw.n:
		if w.sw.tag[i] == 0: w.sw.scale_hp(i, life_m)
	var n0 := w.sw.n
	hunters_n = w.spawn_hunters()
	for i in range(n0, w.sw.n): w.sw.scale_hp(i, life_m)
	_roles(w, Content.E.BRUTE, Swarm.F_WARDEN, World.WARDEN_MAX, w.make_warden)
	_roles(w, Content.E.SPITTER, Swarm.F_MORTAR, World.MORTAR_MAX, w.make_mortar)
	_roles(w, Content.E.CHARGER, Swarm.F_FIREBRAND, World.FIREBRAND_MAX, w.make_firebrand)
	for u in w.role_uids:                # the Mortars' volleys spread over their gap, as in a fight that has run a while
		var i := w.sw.index_of(u)
		if i >= 0 and (w.sw.flags[i] & Swarm.F_MORTAR) != 0: w.sw.set_ai(i, w.sw.ai_s[i], rng.randf_range(0.2, World.MORTAR_GAP))
	cap = _env("LATE_FOES", w.foe_cap())
	total = cap + wave_n + hunters_n
	if OS.get_environment("LATE_EDGE") == "1": _edge_rows(w, cap / 3)
	w.buffs.add("berserk")

## LATE_EDGE: n supply foes as shrouded rows, half on the top edge and the rest on the bottom, held far past the bench's end.
## Rows of LATE_EDGE_ROW foes (default 8; 1 stands every foe in a tear of its own, about 90 tears) (one tear each, as a pack makes): a bigger call would space itself for its widest body and send the rest
## off screen. Each pack comes from its own direction (up to 1.2 rad off the edge's normal, as a run's packs do), so the rows
## land at different places along the edge. Stops at n shrouded on a side, or when 8 calls in a row stand none (the edge is full).
var edge_row := _env("LATE_EDGE_ROW", 8)   # LATE_EDGE_ROW=1: rows of one, a tear a foe (the worst case: the rate path's singles land so)
func _edge_rows(w: World, n: int) -> void:
	for side in 2:
		var want := (n + 1) / 2 if side == 0 else n - (n + 1) / 2
		var n0 := w.sw.n
		var got := 0
		var stuck := 0
		while got < want and stuck < 8:
			var before := _shrouded(w)
			w.spawn_row(mini(edge_row, want - got), (Vector2.UP if side == 0 else Vector2.DOWN).rotated(rng.randf_range(-1.2, 1.2)), 1.0e6, false)
			var m := _shrouded(w) - before
			got += m
			stuck = stuck + 1 if m == 0 else 0
		for i in range(w.sw.n - 1, n0 - 1, -1):         # a pack's members with no slot landed off screen as extra foes: the supply's top-up owns the count
			if (w.sw.flags[i] & Swarm.F_SHROUD) == 0: w.sw.remove(i)
		for i in range(n0, w.sw.n): w.sw.scale_hp(i, life_m)

func _shrouded(w: World) -> int:
	var c := 0
	for i in w.sw.n:
		if (w.sw.flags[i] & Swarm.F_SHROUD) != 0: c += 1
	return c

func _process(dt: float) -> void:
	t += dt
	if phase == 0 and t > 0.8:
		phase = 1; t = 0.0
		Entitlement.set_dev_unlock(true)        # a tool, not a player: never gated
		main.start({"mode": "campaign", "stage": STAGE, "hero": 2, "seed": SEED, "moon": -1.0, "season": ""})
		_build(main.world)
	elif phase == 1:
		var w: World = main.world
		w.in_move = Vector2.ZERO
		if bot != null and Engine.time_scale > 0.0: bot.think()
		for nm in OS.get_environment("LATE_HIDE").split(",", false):
			var v: WorldView3D = main.view3d
			if nm == "foes":
				for m in v._foe_mm: m.visible = false
			elif nm == "notex": v.terrain_mat.set_shader_parameter("has_tex", false)
			elif nm == "flat":
				var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.2, 0.25, 0.3)
				for c in v.ground.get_children(): c.material_override = sm
			elif v.get(nm) != null: v.get(nm).visible = false
		if Engine.time_scale > 0.0:
			while w.sw.n < total and not w.sw.full(): _supply(w, w._pick_type())
			if not w.berserk(): w.buffs.add("berserk")
			if not w.profile and w.t >= MINUTE_7 - SIM_S:
				w.profile = true
				w.prof_tick = {}
				w.nt_calls = 0
				w.nt_us = 0
			if w.profile:
				proj_sum += w.projs.size()
				proj_frames += 1
			# freeze at the same game time in every build (frame rates differ, so wall time is no reference), let three
			# frames settle, then time FRAMES frames of an identical, unchanging scene
			if w.t >= MINUTE_7:
				Engine.time_scale = 0.0
				settle = 3
			return
		if settle > 0:
			settle -= 1
			if settle == 0:
				w.profile = false
				sim_nt = w.nt_calls
				sim_nt_us = w.nt_us
				sim_ticks = roundi(float(w.prof_tick.get("ticks", 0.0)) / 1000.0)
				sim_parts = w.prof_tick.duplicate()
				sim_parts.erase("ticks")
				var s := 0.0
				for k in sim_parts: s += sim_parts[k]
				sim_ms = s / 1000.0 / maxf(1.0, sim_ticks)
			return
		if frames == 0:                  # the view processes after this node: FRAMES - 1 of its frames are timed
			t0 = Time.get_ticks_usec()
			main.view3d.profile = true
			main.view3d.prof_us = {}
		frames += 1
		if frames == FRAMES:
			phase = 2
			_report(w, (Time.get_ticks_usec() - t0) / 1000.0 / float(FRAMES - 1))
			if out != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out)
			get_tree().quit()

## The LATE line (and with LATE_PARTS the costliest parts).
func _report(w: World, frame_ms: float) -> void:
	var vp: Dictionary = main.view3d.prof_us
	var view_us := 0.0
	for k in vp:
		if not String(k).begins_with("fx:"): view_us += vp[k]      # fx's own parts are inside "fx"
	var view_ms := view_us / 1000.0 / float(FRAMES - 1)
	var both := sim_ms + view_ms
	var in_wave := 0
	var hunters := 0
	var edge := 0
	for i in w.sw.n:
		if (w.sw.flags[i] & Swarm.F_SHROUD) != 0: edge += 1
		if w.sw.tag[i] == Lockdown.FOE_TAG: in_wave += 1
		if (w.sw.flags[i] & Swarm.F_HUNTER) != 0: hunters += 1
	var headless := DisplayServer.get_name() == "headless"
	print("LATE frame %.1f ms | sim %.2f view %.2f = %.2f ms: %s %.1f%s, %s %.1f, %s %.1f | %s, cap %d: foes %d (wave %d, hunters %d, wardens %d, mortars %d, firebrands %d) lockdown %d berserk %s | edge %d | projs %d gems %d picks %d fx %d teles %d texts %d | draws %d tris %dk | seed %d" % [
		frame_ms, sim_ms, view_ms, both, "PASS" if both <= GATE_MS else "FAIL", GATE_MS, "" if headless else " (gated headless)",
		"under" if both <= LINE_4X_MS else "over", LINE_4X_MS, "under" if both <= LINE_5X_MS else "over", LINE_5X_MS,
		Quality.NAMES[Quality.tier()], cap, w.sw.n, in_wave, hunters, w.role_count(Swarm.F_WARDEN), w.role_count(Swarm.F_MORTAR), w.role_count(Swarm.F_FIREBRAND),
		w.lockdown.wave if w.lockdown.active else 0, "on" if w.berserk() else "off", edge,
		w.projs.size(), w.gem_n, w.picks.size(), w.fx.size(), w.teles.size(), w.texts.size(),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0), SEED])
	if OS.get_environment("LATE_PARTS") != "":
		print("LATE sim parts (ms a tick, %d ticks): %s" % [sim_ticks, _top(sim_parts, float(sim_ticks))])
		print("LATE view parts (ms a frame): %s" % _top(vp, float(FRAMES - 1)))
		var probe := _probe(w)
		print("LATE probes: nearest_target(pp, 520) %.1f us, (pp, 300) %.1f us a call | the overlay's ward scan (no drawing) %.3f ms a frame: %d Wardens, %d links | view_r %d" % (probe + [int(w.view_r)]))
		# R58 under a projectile build (LATE_KIT=proj, in open ground with LATE_OPEN=1): its calls over the timed ticks
		# and their own time (World.nt_us)
		var per := sim_nt / maxf(1.0, sim_ticks)
		var wisps := 0
		for pr in w.projs:
			if pr.kind == 3 or pr.kind == 4: wisps += 1
		print("LATE nearest_target%s: %.2f calls a tick (%d in %d ticks), %.1f us a call, %.3f ms a tick | projs %.1f alive a frame over the timed ticks, %d at the freeze (%d wisps and totems)" % [
			" (open ground)" if open else "", per, sim_nt, sim_ticks, sim_nt_us / maxf(1.0, sim_nt), sim_nt_us / 1000.0 / maxf(1.0, sim_ticks),
			proj_sum / maxf(1.0, proj_frames), w.projs.size(), wisps])

## Best of 5 rounds: a call of World.nearest_target at two reaches, and the overlay's ward scan without its drawing
## (Overlay3D.wardens_drawn and ward_links: _wards can only draw inside _draw).
func _probe(w: World) -> Array:
	var nt := [INF, INF]
	var ws := INF
	var ov: Overlay3D = main.overlay
	for round in 5:
		for r in 2:
			var a := Time.get_ticks_usec()
			for k in 200: w.nearest_target(w.pp, [520.0, 300.0][r])
			nt[r] = minf(nt[r], (Time.get_ticks_usec() - a) / 200.0)
		var b := Time.get_ticks_usec()
		ov.ward_links(w, ov.wardens_drawn(w))
		ws = minf(ws, (Time.get_ticks_usec() - b) / 1000.0)
	return [nt[0], nt[1], ws, ov.wardens_drawn(w).size(), ov.ward_links(w, ov.wardens_drawn(w)).size() / 2]

static func _top(parts: Dictionary, per: float) -> String:
	var ks := parts.keys()
	ks.sort_custom(func(a, b): return parts[a] > parts[b])
	var s := PackedStringArray()
	for k in ks.slice(0, 12): s.append("%s %.3f" % [k, parts[k] / 1000.0 / maxf(1.0, per)])
	return ", ".join(s)
