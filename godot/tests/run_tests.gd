extends Node
## Headless test + benchmark runner.
##   godot --headless --path godot res://tests/tests.tscn -- [unit] [sim] [bench] [--json=path]
## Unit tests check invariants of the data-driven systems; `sim` runs bot-played runs in every mode
## and reports balance metrics; `bench` stresses a full swarm and reports per-system frame cost.

var failures := 0
var passes := 0
var report := {}

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = PackedStringArray(["unit", "sim", "bench"])
	var save := get_node_or_null("/root/Save")
	if save == null:
		push_error("Save autoload missing")
		get_tree().quit(2)
		return
	save.path = "user://test_profile.json"
	save.data = save.defaults()
	save.data.options.sound = false
	Quality.cap_pin = Quality.CAP_LIMIT[2]       # R10: no outcome here depends on this machine's graphics tier
	if "unit" in args:
		_unit()
		_terrain_tests()
		_meta_tests()
		_sky_tests()
		_fusion_tests()
		_surface_tests()
		_hoard_tests()
		_prophecy_tests()
		_daily_tests()
		_anim_tests()
		_alpha_weapon_tests()
		_v7_tests()
		_gate_p01_tests()
		_tyrant_fsm_tests()
		_audio_tests()
		await _music_tests()
		_height_tests()
		_interp_tests()
		_vat_tests()
		_jump_tests()
		_jump_polish_tests()
		_look_tests()
		_remediation_tests()
		_voice_tests()
		_pack_tests()
		await _alpha10_tests()
		_ops_tests()
		await _fit_tests()
		await _largest_scale_tests()
		_intensity_tests()
		await _classic_view_tests()
		await _lockdown_main_tests()
		await _fury_main_tests()
		_perf_tests()
		await _perf_view_tests()
		await _stream_tests()
		_pacing_tests()
		_camp_tests()
		_coach_tests()
		await _camp_ui_tests()
		await _look_feel_tests()
		_look_render_tests()
		_look_vfx_tests()
		_look_art2_tests()
		await _closed_test_tests()
		_edge_tests()
		await _edge_view_tests()
		await _edge_2d_tests()
		await _r12_edge_tests()
		_breach_tests()
		await _r12_breach_tests()
		_faces_tests()
		_bossturn_tests()
		await _r12_turn_tests()
		_rules_tests()
		_white_tests()
		await _carried13_tests()
		await _calls_tests()
		await _unlock_tests()
	elif "closed" in args:
		await _closed_test_tests()
	elif "edge" in args:
		_edge_tests()
		await _edge_view_tests()
		await _edge_2d_tests()
		await _r12_edge_tests()
	elif "breach" in args:
		_breach_tests()
		await _r12_breach_tests()
	elif "bossturn" in args:
		_bossturn_tests()
		await _r12_turn_tests()
	elif "rules" in args:
		_rules_tests()
	elif "calls" in args:
		await _calls_tests()
	elif "unlock" in args:
		await _unlock_tests()
	elif "white" in args:
		_white_tests()
	elif "carried13" in args:
		await _carried13_tests()
	elif "faces" in args:
		_faces_tests()
	elif "intensity" in args:
		_intensity_tests()
		await _classic_view_tests()
		await _lockdown_main_tests()
		await _fury_main_tests()
	elif "camp" in args:
		_camp_tests()
		_coach_tests()
		await _camp_ui_tests()
	elif "look" in args:
		await _look_feel_tests()
		_look_render_tests()
		_look_vfx_tests()
		_look_art2_tests()
	elif "voice" in args:
		_voice_tests()
		_pack_tests()
		await _music_tests()
	elif "music" in args:
		await _music_tests()
	elif "alpha10" in args:
		await _alpha10_tests()
	elif "ops" in args:
		_ops_tests()
		await _fit_tests()
		await _largest_scale_tests()
	elif "voicesim" in args:
		_pacing_tests()
		_voice_sim()
	elif "perf" in args:
		_perf_tests()
		await _perf_view_tests()
		await _stream_tests()
	elif "stream" in args:
		await _stream_tests()
	elif "lodprobe" in args:
		for kind in ["grunt", "runner", "brute", "charger", "spitter", "breach"]:
			var m: Mesh = Models.foe_mesh(kind)
			var sf := RenderingServer.mesh_get_surface(m.get_rid(), 0)
			var vc: int = sf.get("vertex_count", 0)
			var row := "%s: %d tris, %d verts, hi=%s; LODs:" % [kind, int(sf.get("index_count", 0)) / 3, vc, str(Quality.high())]
			for l in sf.get("lods", []): row += " %d (err %.4f)" % [(l.index_data as PackedByteArray).size() / (2 if vc < 65536 else 4) / 3, l.edge_length]
			print("LODPROBE ", row)
	if "voice_dropin" in args: _voice_dropin_tests()
	if "sim" in args: _sims()
	if "bench" in args: _bench()
	print("\n== %d passed, %d failed ==" % [passes, failures])
	for w in _worlds: w.dispose()
	_worlds.clear()
	for a in args:
		if a.begins_with("--json="):
			var f := FileAccess.open(a.substr(7), FileAccess.WRITE)
			f.store_string(JSON.stringify(report, "  "))
			f.close()
	get_tree().quit(1 if failures > 0 else 0)

var _verbose := OS.get_environment("TESTS_VERBOSE") != ""        # print passing checks too
func ok(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		if _verbose: print("  ok: " + what)
	else:
		failures += 1
		print("  FAIL: " + what)

# ================================================================= unit tests
func _unit() -> void:
	print("== unit")
	# stat pipeline: (base + added) * (1 + inc) * more
	var s := Stats.new()
	s.set_source("a", [["damage", "add", 2.0], ["damage", "inc", 0.5]])
	s.set_source("b", [["damage", "more", 1.2], ["damage", "inc", 0.25]])
	ok(is_equal_approx(s.value("damage", 10.0), 12.0 * 1.75 * 1.2), "stat pipeline math")
	s.clear_source("a")
	ok(is_equal_approx(s.value("damage", 10.0), 10.0 * 1.25 * 1.2), "clear_source")
	s.set_source("c", [["cooldown", "inc", -5.0]])
	ok(s.value("cooldown", 1.0) > 0.0, "increased is floored, never inverts")
	var loc := Stats.new()
	loc.set_source("g", [["damage", "more", 0.5]])
	ok(is_equal_approx(s.value("damage", 10.0, loc), 10.0 * 1.25 * 1.2 * 0.5), "local stats layer")
	s.set_source("stack", [["damage", "more", 2.0]], 3.0)
	ok(is_equal_approx(s.components("damage").z, 1.2 * 8.0), "more stacks exponentially")

	# buffs: stacking policies
	var bs := Stats.new()
	var b := Buffs.new(bs)
	b.add("soulharvest"); b.add("soulharvest"); b.add("soulharvest")
	ok(b.stacks("soulharvest") == 3, "INTENSITY stacks")
	ok(is_equal_approx(bs.value("damage", 1.0), 1.06), "stacked buff modifies stats")
	ok(b.add("aegis") and not b.add("aegis"), "UNIQUE rejects reapplication")
	b.add("quicksilver"); b.add("quicksilver"); b.add("quicksilver")
	ok(b.remaining("quicksilver") <= 10.0 + 0.001, "DURATION capped at max_dur")
	b.add("power")
	var first := b.remaining("power")
	b.remove("power")
	b.add("power")
	ok(b.remaining("power") < first, "pylon diminishing returns")
	for k in 200: b.step(0.5)
	ok(b.list.is_empty() and not bs.flag("invuln"), "buffs expire and clear their modifiers")

	# items & crafting
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var bad := 0
	for k in 600:
		var r := k % 4
		var it := Items.make(Content.SLOTS[k % 4], r, 1 + k % 50, rng)
		for cur in Content.CURRENCY_IDS:
			Items.craft(it, cur, rng)
			if not Items.valid(it): bad += 1
	ok(bad == 0, "items stay valid through every crafting op (%d invalid)" % bad)
	var it2 := Items.make("ring", Content.Rarity.NORMAL, 10, rng)
	ok(Items.craft(it2, "chaos", rng) != "", "chaos rejects normal items")
	ok(Items.craft(it2, "transmute", rng) == "" and it2.rarity == Content.Rarity.MAGIC, "transmute -> magic")
	ok(Items.craft(it2, "regal", rng) == "" and it2.rarity == Content.Rarity.RARE, "regal -> rare")
	Items.craft(it2, "corrupt", rng)
	ok(Items.craft(it2, "exalt", rng) != "", "corrupted items are locked")
	var low := Items.make("relic", Content.Rarity.RARE, 1, rng)
	var tiers_ok := true
	for a in low.affixes:
		if int(Content.AFFIXES[a.id].tiers[a.tier][0]) > 1: tiers_ok = false
	ok(tiers_ok, "affix tiers respect item level")
	var j := JSON.parse_string(JSON.stringify(low))
	ok(Items.valid(Items.normalise(j)), "item JSON round trip")

	# atlas
	var at := Atlas.generate(1234)
	var e := {}
	for x in at.edges: e[int(x)] = true
	ok(Atlas.connected(at.nodes.size(), e), "atlas graph connected")
	ok(at.nodes[at.start].open, "atlas start node open")
	Atlas.complete(at, at.start)
	var opened := 0
	for n in at.nodes: if n.open: opened += 1
	ok(opened >= 2, "completing a node reveals neighbours")
	var at2 := Atlas.with_progress(1234, Atlas.progress(at))
	ok(at2.nodes[at.start].done, "atlas progress round trip")
	var cit := 0
	for n in at.nodes: if n.kind == "citadel": cit += 1
	ok(cit == 4, "four citadels")

	# reactions & cascades in a live world
	var w := _world({"mode": "campaign", "hero": 2, "seed": 7})
	for k in 40:
		w.spawn_foe(Content.E.BRUTE, Vector2(100 + (k % 8) * 18, (k / 8) * 18), 0)
	w.grid.build(w.sw)
	for i in w.sw.n: w.sw.apply_status(i, Content.El.COLD, 1.0, 5.0)
	w.hit(0, 1.0, 1 << Content.El.FIRE, Vector2.ZERO, 0.0, 0)
	w._resolve_reactions()
	ok(int(w.metrics.reactions) >= 2, "reaction cascades (%d)" % w.metrics.reactions)
	ok(int(w.metrics.cascade_max) <= Content.REACT_DEPTH + 1, "cascade depth capped (%d)" % w.metrics.cascade_max)
	ok(int(w.metrics.reactions) <= Content.REACT_BUDGET, "reaction budget respected")

	# regression (cycle 1): querying a grid before its first build must not hang
	var g0 := SpatialGrid.new()
	var sw0 := Swarm.new()
	sw0.add(0, Vector2.ZERO, 1.0, 1.0, 5.0, 1.0, 1.0, 0, 0)
	ok(g0.query(Vector2.ZERO, 50.0, sw0) == 0, "unbuilt grid reads empty")
	# regression (cycle 2): an overkilled gremlin must not spin the coin-spill loop
	var wg := _world({"mode": "campaign", "hero": 0, "seed": 9})
	var ge := wg.director.start("goblin")
	var gi := wg.sw.index_of(int(ge.u))
	wg.sw.take(gi, 1e9)
	var tg0 := Time.get_ticks_msec()
	wg.director.step(1.0 / 60.0)
	ok(Time.get_ticks_msec() - tg0 < 200 and wg.picks.size() < 20, "overkill does not explode the gremlin loop")
	wg.dispose()
	# regression (cycle 3): a screen-wide ultimate must not recharge itself
	var wu := _world({"mode": "rift", "hero": 2, "gr": 1, "seed": 4})
	for k in 200: wu.spawn_foe(Content.E.GRUNT, Vector2(randf_range(-300, 300), randf_range(-200, 200)), 0)
	wu.grid.build(wu.sw)
	wu.ult = 100.0
	wu.use_ult()
	for k in 60: wu.step(1.0 / 60.0)
	ok(wu.ult < 1.0, "ultimate does not refund itself (charge after cast %.1f)" % wu.ult)
	wu.dispose()
	# breakables shatter under skills and pay out
	var wb := _world({"mode": "campaign", "hero": 2, "seed": 21})
	wb.breakables.append({"pos": Vector2(40, 0), "kind": 0, "r": 10.0})
	wb.breakables.append({"pos": Vector2(900, 0), "kind": 1, "r": 13.0})
	wb.nova_at(Vector2.ZERO, 60.0, 1.0, 0, Color.WHITE)
	ok(wb.breakables.size() == 1 and wb.broken.size() == 1, "nova shatters only breakables in reach")
	wb.dispose()
	# swarm swap-removal keeps uid index coherent
	var sw := Swarm.new()
	for k in 50: sw.add(0, Vector2(k, 0), 10.0, 1.0, 5.0, 1.0, 1.0, 0, 0)
	var u7 := sw.uid[7]
	sw.remove(3); sw.remove(0); sw.remove(10)
	ok(sw.index_of(u7) >= 0 and sw.uid[sw.index_of(u7)] == u7, "uid index survives swap-removal")
	ok(sw.n == 47, "swarm count after removal")

	# director never exceeds its concurrency cap; events fire
	var w2 := _world({"mode": "campaign", "hero": 0, "seed": 3})
	var maxc := 0
	for k in 60 * 140:
		w2.director.step(1.0 / 60.0)
		w2.t += 1.0 / 60.0
		maxc = maxi(maxc, w2.director.active.size())
	ok(maxc <= w2.director.max_concurrent(), "director concurrency cap (%d)" % maxc)
	ok(w2.director.history.size() >= 2, "director starts events (%d)" % w2.director.history.size())

	# greater rift scaling is exponential
	ok(is_equal_approx(Content.gr_hp_mult(11) / Content.gr_hp_mult(10), 1.17), "GR +17% life per level")

	# save round trip
	var sv := get_node("/root/Save")
	sv.data.gold = 123
	sv.data.stash = [Items.make("boots", 2, 20, rng)]
	sv.flush()
	sv.data = sv.defaults()
	sv.load_profile()
	ok(int(sv.data.gold) == 123 and sv.data.stash.size() == 1 and Items.valid(sv.data.stash[0]), "profile save/load")
	sv.data = sv.defaults()
	sv.data.options.sound = false

# ================================================================= terrain (elevation pass)
func _terrain_tests() -> void:
	print("== terrain")
	for st in Content.TERRAIN.size():
		var a := Terrain.new(st, 4242, Content.TERRAIN[st])
		var b := Terrain.new(st, 4242, Content.TERRAIN[st])
		var same := true
		for k in 50:
			var p := Vector2(k * 137.0 - 3000.0, k * 91.0 - 2000.0)
			if not is_equal_approx(a.height(p), b.height(p)) or a.type_at(p) != b.type_at(p): same = false
		ok(same, "stage %d terrain is deterministic for a seed" % st)
		ok(a.passable(Vector2.ZERO) and a.passable(Vector2(200, 0)) and a.passable(Vector2(0, -200)), "stage %d spawn plateau is walkable" % st)
		var sv := a.survey(Vector2(1800, -1200), 1400.0)
		ok(sv.land + sv.shallow > 0.7 and sv.cliff < 0.12, "stage %d leaves most ground walkable (%s)" % [st, str(sv)])
		# a long random walk never ends up inside a cliff or deep liquid
		var p := Vector2.ZERO
		var bad := 0
		var rng := RandomNumberGenerator.new(); rng.seed = st
		var dir := Vector2.RIGHT
		for i in 3000:
			if i % 40 == 0: dir = Vector2.from_angle(rng.randf() * TAU)
			p = a.move(p, p + dir * 9.0)
			if not a.passable(p): bad += 1
		ok(bad == 0, "stage %d movement slides along cliffs and shores (%d bad steps)" % [st, bad])
	# ice: freezing deep water makes it walkable, and it thaws
	var T := Terrain.new(0, 77, Content.TERRAIN[0])
	var deep := Vector2.INF
	for r in range(300, 4000, 32):
		for k in 16:
			var q := Vector2.from_angle(TAU * k / 16.0) * r
			if T.type_at(q) == Terrain.DEEP: deep = q; break
		if deep != Vector2.INF: break
	ok(deep != Vector2.INF and not T.passable(deep), "deep water blocks movement")
	T.freeze(deep, 40.0, 1.0)
	ok(T.passable(deep), "frozen water can be walked on")
	for i in 70: T.step(1.0 / 60.0)
	ok(not T.passable(deep), "ice thaws")
	ok(T.electrify(deep, 40.0, 1.0) > 0 and T.is_charged(deep), "lightning charges water")
	var L := Terrain.new(3, 77, Content.TERRAIN[3])
	ok(L.freeze(Vector2(5000, 5000), 300.0, 5.0) == 0, "the void never freezes")
	# a run: spawns land on walkable ground and foes never stand in a wall after moving
	var w := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 9})
	var spawn_ok := true
	for i in 200:
		if not w.terrain.passable(w.ring_point()): spawn_ok = false
	ok(spawn_ok, "spawn ring points are walkable")
	for i in 120: w.spawn_foe(Content.E.GRUNT)
	var stuck := 0
	for f in 300:
		w.in_move = Vector2.from_angle(f * 0.05)
		w.step(1.0 / 60.0)
	for i in w.sw.n:
		if (w.sw.flags[i] & (Swarm.F_BOSS | Swarm.F_HERALD)) == 0 and not w.terrain.passable(w.sw.pos[i]): stuck += 1
	ok(stuck <= 2, "foes stay on walkable ground (%d inside walls)" % stuck)
	ok(w.terrain.passable(w.pp), "the hero stays on walkable ground")

# ================================================================= Shard Web and Torment
func _meta_tests() -> void:
	print("== shard web / torment")
	var taken := ["start"]
	ok(Content.passive_can_take("m1", taken) and not Content.passive_can_take("m6", taken), "only nodes touching the web can be taken")
	ok(not Content.passive_can_take("start", taken), "a node is taken once")
	var all_linked := true
	for id in Content.PASSIVES:
		for l in Content.PASSIVES[id].links:
			if not Content.PASSIVES.has(l): all_linked = false
	ok(all_linked, "every web link points at a real node")
	# every node is reachable from the centre
	var seen := ["start"]
	var grow := true
	while grow:
		grow = false
		for id in Content.PASSIVES:
			if not seen.has(id) and Content.passive_can_take(id, seen): seen.append(id); grow = true
	ok(seen.size() == Content.PASSIVES.size(), "the whole web is reachable (%d/%d)" % [seen.size(), Content.PASSIVES.size()])
	var keep: Array = Save.data.passives
	Save.data.passives = ["start"]
	var w0 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 3})
	Save.data.passives = ["start", "m1", "m3", "f1"]
	var w1 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 3})
	ok(w1.stats.value("damage", 10.0) > w0.stats.value("damage", 10.0) * 1.07, "passives raise damage")
	ok(w1.max_hp >= w0.max_hp + 14.0, "passives raise life")
	Save.data.passives = keep
	var t0 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 3, "torment": 0})
	var t3 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 3, "torment": 3})
	ok(is_equal_approx(t3.hp_mult() / t0.hp_mult(), float(Content.TORMENT_CAMPAIGN[3].hp)), "torment scales foe life (the campaign table)")
	ok(t3.stats.value("item_quantity", 1.0) > t0.stats.value("item_quantity", 1.0), "torment raises loot")
	var tr := _world({"mode": "rift", "hero": 0, "seed": 3, "gr": 4, "torment": 3})
	ok(tr.torment == 0, "rifts ignore torment (they scale by level)")
	var tmax0: int = Save.data.torment_max
	var e0: int = Save.data.echoes
	Save.data.torment_max = 0
	t0.kills = 600
	t0.end_run(true)
	ok(Save.data.torment_max == 1, "a win unlocks the next torment")
	ok(Save.data.echoes - e0 == t0.echoes_run and t0.echoes_run == 600 / 250 + 2, "echoes: kills / 250 + 2 for a win (%d)" % t0.echoes_run)
	Save.data.torment_max = tmax0
	Save.data.echoes = e0

func _sky_tests() -> void:
	print("== sky, lantern and the Whisperer")
	# Moon: 2026-11-09 07:02 UTC was a new moon, 2026-11-24 14:53 UTC a full moon
	var nm := Moon.phase_at(1794207720.0)
	ok(nm < 0.03 or nm > 0.97, "moon: known new moon reads as new (%.3f)" % nm)
	var fm := Moon.phase_at(1795532000.0)
	ok(absf(fm - 0.5) < 0.03 and Moon.phase_id(fm) == "full", "moon: known full moon reads as full (%.3f)" % fm)
	ok(Moon.phase_name(0.25) == "First Quarter" and Moon.phase_name(0.85) == "Waning Crescent", "moon: phase names")
	ok(Moon.omen_id([10, 31]) == "veil" and Moon.omen_id([1, 2]) == "longnight" and Moon.omen_id([12, 25]) == "longnight" and Moon.omen_id([3, 3]) == "", "calendar omens, incl. across the new year")
	var wn := _world({"mode": "campaign", "hero": 0, "seed": 4, "moon": 0.0})
	var wf := _world({"mode": "campaign", "hero": 0, "seed": 4, "moon": 0.5})
	var w0 := _world({"mode": "campaign", "hero": 0, "seed": 4})
	ok(wn.stats.value("item_rarity", 1.0) > w0.stats.value("item_rarity", 1.0), "new moon: rarer loot")
	ok(wn.stats.value("dark_rate", 1.0) > 1.0 and wf.stats.value("dark_rate", 1.0) < 1.0, "new moon darkens faster, full moon slower")
	ok(Moon.eclipse_weight(0.0) > Moon.eclipse_weight(0.5) and wf.spawn_rate() > w0.spawn_rate(), "new moon: more eclipses; full moon: thicker packs")
	# the lantern
	for i in 120: w0.step(1.0 / 20.0)
	ok(w0.light < 1.0, "the light fades over time (%.2f)" % w0.light)
	w0.light = 0.1
	w0.step(0.05)
	ok(w0.engulfed() > 0.0 and w0.gloom() > 0.8, "below the line the hero is engulfed")
	var d_lit := w0.dmg_mult()
	w0.light = 0.0
	ok(w0.dmg_mult() > d_lit * 1.05, "foes hit harder in the dark")
	var i0 := w0.spawn_foe(Content.E.GRUNT, w0.pp + Vector2(60, 0), 0)
	var before := w0.light
	w0.sw.take(i0, 1e9)
	w0._reap()
	ok(w0.light > before, "kills relight the lantern")
	w0.light = 0.05
	w0.relight(1.0)
	ok(is_equal_approx(w0.light, 1.0), "shrines refill it")
	# the Whisperer
	var ww := _world({"mode": "campaign", "hero": 0, "seed": 9})
	ww.offer_whisper()
	ok(ww.whisper_offer.size() == 2 and ww.whisper_offer[0] != ww.whisper_offer[1], "the Whisperer offers two different bargains")
	var hp0 := ww.max_hp
	ww.accept_bargain("glass_crown")
	ok(ww.has_bargain("glass_crown") and ww.max_hp < hp0 * 0.65 and ww.stats.value("crit_chance", 0.0) >= 0.25, "Glass Crown: crit up, life down")
	ok(ww.whisper_offer.is_empty(), "accepting closes the offer")
	ww.accept_bargain("long_night")
	ww.light = 1.0
	ww.step(0.05)
	ok(ww.light <= 0.5, "The Long Night caps the light at half")
	ww.light = 0.0
	ww.step(0.05)
	ok(ww.stats.value("damage", 1.0) > 1.6, "and pays in damage in the dark")
	ww.accept_bargain("blood_price")
	ww.hp = ww.max_hp * 0.5
	ww.flasks[0].c = 60.0
	var hot := ww.heal_hot
	ww.use_flask(0)
	ok(ww.heal_hot == hot and ww.flasks[0].c < 60.0, "Blood Price: the life flask no longer heals")
	ww.accept_bargain("")
	ok(ww.bargains.size() == 3, "refusing takes nothing")
	var e0: int = Save.data.echoes
	ww.kills = 0
	ww.end_run(false)
	ok(ww.echoes_run == 3, "each bargain pays an Echo (%d)" % ww.echoes_run)
	Save.data.echoes = e0
	var wp := _world({"mode": "campaign", "hero": 0, "seed": 9})
	wp.director.whisper_t = 0.0
	wp.step(0.05)
	var found := false
	for o in wp.director.objects:
		if o.kind == "whisper":
			found = true
			wp.pp = o.pos
	ok(found, "the Director places the Whisperer")
	wp.step(0.05)
	ok(wp.whisper_offer.size() == 2, "touching it opens the offer")
	var pin := _world({"mode": "pinnacle", "hero": 0, "seed": 9})
	pin.director.whisper_t = 0.0
	pin.step(0.05)
	ok(pin.director.objects.filter(func(o): return o.kind == "whisper").is_empty() and pin.light == 1.0, "no Whisperer and no dark in the pinnacle")

func _fusion_tests() -> void:
	print("== weapon fusion")
	var w := _world({"mode": "campaign", "hero": 0, "seed": 21})
	for id in ["bolt", "nova", "storm", "orbit"]:
		w.weapons[id] = {"lv": 5, "evo": true, "t": 0.0, "gems": []}
		w.wlocal[id] = Stats.new()
	var ch := w.make_choices()
	var fuses := ch.filter(func(c): return c.kind == "fuse")
	ok(not fuses.is_empty(), "two evolved weapons offer a fusion")
	var c := {"kind": "fuse", "id": Content.fusion_key("nova", "bolt"), "a": "bolt", "b": "nova"}
	ok(c.id == "bolt+nova" and Content.FUSIONS.has(c.id), "fusion keys are sorted pairs")
	var em0 := w.elmask("bolt")
	w.pending = 1
	w.apply_choice(c)
	ok(w.fused("bolt") == "nova" and w.fused("nova") == "bolt", "fusing links both weapons")
	ok(w.elmask("bolt") & (1 << Content.El.FIRE) != 0 and em0 & (1 << Content.El.FIRE) == 0, "a fused weapon carries its partner's element")
	ok(w.wlocal["bolt"].value("damage", 1.0) > 1.2, "fused weapons deal 25% more damage")
	for c2 in w.make_choices():
		ok(not (c2.kind == "fuse" and (c2.a in ["bolt", "nova"] or c2.b in ["bolt", "nova"])), "a fused weapon is never offered again")
	# Glacial Nova: a pulse with foes nearby adds a ring of bolts
	for k in 6: w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(60, 0).rotated(k), 0)
	w.grid.build(w.sw)
	var n0 := w.projs.size()
	w._nova(Content.WEAPONS.nova.evo_s, 1.0)
	ok(w.projs.size() >= n0 + 8, "Glacial Nova hurls eight frost bolts (%d)" % (w.projs.size() - n0))
	# all six fusions run for a few seconds without errors
	for key in Content.FUSIONS:
		var ww := _world({"mode": "campaign", "hero": 0, "seed": 22})
		var ab: PackedStringArray = key.split("+")
		for id in ab:
			ww.weapons[id] = {"lv": 5, "evo": true, "t": 0.0, "gems": []}
			ww.wlocal[id] = Stats.new()
		ww.apply_choice({"kind": "fuse", "id": key, "a": ab[0], "b": ab[1]})
		ww.stats.set_source("t", [["max_hp", "add", 1e6]])
		var k0 := ww.kills
		for f in 300:
			if f % 10 == 0 and ww.sw.n < 60: ww.spawn_foe(Content.E.GRUNT, ww.pp + Vector2(randf_range(-150, 150), randf_range(-150, 150)), 0)
			ww.step(1.0 / 30.0)
		ok(ww.kills > k0 and not ww.over, "%s fights (%d kills)" % [Content.FUSIONS[key].name, ww.kills - k0])
		ww.dispose()

func _surface_tests() -> void:
	print("== surfaces")
	var w := _world({"mode": "campaign", "hero": 0, "seed": 31})
	var T := w.terrain
	var at := T.nearest_passable(w.pp + Vector2(120, 0))
	ok(T.pour(at, 40.0, Terrain.Surf.OIL, 10.0) > 0 and T.surf_at(at) == Terrain.Surf.OIL, "oil pools on dry ground")
	var i := w.spawn_foe(Content.E.BRUTE, at, 0, 0, 50.0)
	w.grid.build(w.sw)
	w.apply_elements(i, 1 << Content.El.FIRE, 0)
	ok(T.surf_at(at) == Terrain.Surf.FIRE, "fire ignites oil")
	T.pour(at + Vector2(64, 0), 24.0, Terrain.Surf.OIL, 10.0)
	T.pour(at + Vector2(32, 0), 24.0, Terrain.Surf.OIL, 10.0)
	for k in 20: T.step(0.13)
	ok(T.surf_at(at + Vector2(64, 0)) == Terrain.Surf.FIRE, "fire runs along connected oil")
	var hp0 := w.sw.hp[w.sw.index_of(w.sw.uid[i])]
	w._surf_t = 1.0
	w._step_surfaces(0.05)
	ok(w.sw.hp[i] < hp0, "foes standing in burning oil take damage")
	# poison: fire detonates, cold crystallises
	var at2 := T.nearest_passable(w.pp + Vector2(-200, 80))
	T.pour(at2, 30.0, Terrain.Surf.POISON, 10.0)
	var j := w.spawn_foe(Content.E.BRUTE, at2, 0, 0, 50.0)
	w.grid.build(w.sw)
	w.apply_elements(j, 1 << Content.El.COLD, 0)
	ok(T.surf_at(at2) == Terrain.Surf.SPIKES, "cold crystallises poison into spikes")
	var at3 := T.nearest_passable(w.pp + Vector2(0, -260))
	T.pour(at3, 30.0, Terrain.Surf.POISON, 10.0)
	var k3 := w.spawn_foe(Content.E.BRUTE, at3, 0, 0, 50.0)
	w.grid.build(w.sw)
	var h3 := w.sw.hp[k3]
	w.apply_elements(k3, 1 << Content.El.FIRE, 0)
	ok(T.surf_at(at3) == Terrain.Surf.NONE and w.sw.hp[k3] < h3 and int(w.metrics.terrain.get("blast", 0)) == 1, "fire detonates poison (and spends the pool)")
	# blood conducts lightning to every foe standing in it
	var at4 := T.nearest_passable(w.pp + Vector2(260, 200))
	T.pour(at4, 48.0, Terrain.Surf.BLOOD, 10.0)
	var a := w.spawn_foe(Content.E.BRUTE, at4, 0, 0, 50.0)
	var b := w.spawn_foe(Content.E.BRUTE, at4 + Vector2(24, 0), 0, 0, 50.0)
	w.grid.build(w.sw)
	var hb := w.sw.hp[b]
	w.apply_elements(a, 1 << Content.El.LIGHT, 0)
	ok(w.sw.hp[b] < hb and int(w.metrics.terrain.get("conduct", 0)) == 1, "lightning arcs through blood")
	# pools fade
	for k in 100: T.step(0.2)
	ok(T.surf.is_empty(), "pools dry up")
	# sources: a spitter dies into a poison pool; Act II seeps open on their own
	var s := w.spawn_foe(Content.E.SPITTER, T.nearest_passable(w.pp + Vector2(-100, -100)), 0)
	var sp := w.sw.pos[s]
	w.sw.take(s, 1e9)
	w._reap()
	ok(T.surf_at(sp) == Terrain.Surf.POISON, "spitters burst into poison")
	var w2 := _world({"mode": "campaign", "hero": 0, "seed": 32, "stage": 1})
	for k in 400: w2._step_surfaces(0.05)
	ok(not w2.terrain.surf.is_empty(), "Act II's tar seeps open by themselves")

func _hoard_tests() -> void:
	print("== bank or push")
	var w := _world({"mode": "campaign", "hero": 0, "seed": 41})
	for k in 5: w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(80, 0), 0)
	for k in 5: w.sw.take(k, 1e9)
	w._reap()
	ok(w.hoard >= 5.0, "kills fill the hoard (%d)" % int(w.hoard))
	w.hoard = 400.0
	w.gate_passed()
	w.gate_passed()
	ok(is_equal_approx(w.hoard_mult, 2.0), "walking past gates raises the multiplier")
	for k in 4: w.gate_passed()
	ok(is_equal_approx(w.hoard_mult, 3.0), "the multiplier caps at x3")
	var g0 := w.gold
	var picks0 := w.picks.size()
	var r := w.bank_hoard(w.pp)
	ok(is_equal_approx(r.value, 1200.0) and w.gold > g0 and w.hoard == 0.0 and w.hoard_mult == 1.0, "banking pays gold and resets")
	ok(r.echoes == 4 and w.hoard_echoes == 4, "banking pays Echoes (%d)" % r.echoes)
	ok(w.picks.size() > picks0, "rare items spill out of the gate")
	# the Director opens gates; touching one banks, ignoring one pushes
	var w2 := _world({"mode": "campaign", "hero": 0, "seed": 42})
	w2.director.gate_t = 0.0
	w2.director.whisper_t = 1e9
	w2.hoard = 100.0
	w2.step(0.05)
	var gate: Dictionary = {}
	for o in w2.director.objects:
		if o.kind == "gate": gate = o
	ok(not gate.is_empty(), "a Rift Gate opens")
	w2.pp = gate.pos
	w2.step(0.05)
	ok(w2.hoard == 0.0 and w2.hoard_banked >= 100.0, "stepping into the gate banks the hoard")
	var w3 := _world({"mode": "campaign", "hero": 0, "seed": 43})
	w3.director.gate_t = 0.0
	w3.step(0.05)
	for o in w3.director.objects: o.life = 0.01
	w3.step(0.05)
	ok(w3.hoard_mult == 1.5, "an unused gate closes and pushes the multiplier")
	# death loses the unbanked hoard; a win banks it
	var w4 := _world({"mode": "campaign", "hero": 0, "seed": 44})
	w4.hoard = 300.0
	w4.hoard_mult = 2.0
	var e0: int = Save.data.echoes
	w4.end_run(false)
	ok(w4.hoard_lost == 600.0 and w4.hoard_echoes == 0, "death loses the unbanked hoard")
	var w5 := _world({"mode": "campaign", "hero": 0, "seed": 45})
	w5.hoard = 300.0
	w5.end_run(true)
	ok(w5.hoard_banked == 300.0 and w5.hoard_echoes == 1, "a win banks what you carry")
	Save.data.echoes = e0

func _prophecy_tests() -> void:
	print("== prophecies")
	var saved: Dictionary = Save.data.prophecy.duplicate(true)
	Save.data.prophecy = {"offers": [], "active": {}, "done": 0}
	var offers := Save.prophecy_offers()
	ok(offers.size() == 3 and offers[0][1].size() == 3, "three prophecies on offer, three rewards each")
	ok(offers[0][0] != offers[1][0] and offers[1][0] != offers[2][0], "the offers differ")
	Save.data.prophecy.active = {"id": "reaper", "reward": "chaos"}
	var w := _world({"mode": "campaign", "hero": 0, "seed": 51})
	ok(w.prophecy.id == "reaper", "a run carries the active prophecy")
	var ch0 := int(Save.data.currency.chaos)
	w.kills = 599
	w._step_prophecy(1.0)
	ok(not w.prophecy_done, "not yet (599/600)")
	w.kills = 600
	w._proph_t = 0.0
	w._step_prophecy(1.0)
	ok(w.prophecy_done and int(Save.data.currency.chaos) == ch0 + 4, "fulfilled: the chosen reward pays out")
	ok(Save.data.prophecy.active.is_empty() and int(Save.data.prophecy.done) == 1, "and leaves the profile")
	# item rewards drop at the hero's feet
	var w2 := _world({"mode": "campaign", "hero": 0, "seed": 52, "prophecy": {"id": "alloy", "reward": "rare3"}})
	var p0 := w2.picks.size()
	w2.metrics.fusions = 1
	w2._step_prophecy(1.0)
	ok(w2.picks.size() >= p0 + 3, "three rare items drop")
	# objectives read from the run
	var w3 := _world({"mode": "campaign", "hero": 0, "seed": 53, "prophecy": {"id": "pyre", "reward": "gold"}})
	var e := w3.spawn_foe(Content.E.BRUTE, w3.pp + Vector2(90, 0), 1)
	w3.sw.apply_status(e, Content.El.FIRE, 3.0, 4.0)
	w3.sw.take(e, 1e9)
	w3._reap()
	ok(w3.prophecy_progress().x == 1.0, "a burning elite counts for The Pyre")
	ok(_world({"mode": "pinnacle", "hero": 0, "seed": 54, "prophecy": {"id": "reaper", "reward": "gold"}}).prophecy.is_empty(), "no prophecies in the pinnacle")
	Save.data.prophecy = saved

func _daily_tests() -> void:
	print("== daily rift")
	var s := Daily.seed_for_date("20261112")
	ok(s == Daily.seed_for_date("20261112") and s != Daily.seed_for_date("20261113"), "one seed per day")
	var code := Daily.code_for(s)
	ok(code.begins_with("SHARD-") and code.length() == 10 and Daily.seed_from_code(code) == s, "codes round-trip (%s)" % code)
	ok(Daily.seed_from_code(code.to_lower().replace("shard-", " ")) == s, "codes forgive case, spaces and a missing prefix")
	ok(Daily.seed_from_code("SHARD-0O1I") == -1 and Daily.seed_from_code("nope") == -1, "bad codes are refused")
	var c1 := Daily.config(s)
	var c2 := Daily.config(s)
	ok(c1.stage == c2.stage and c1.hero == c2.hero and c1.mods == c2.mods and c1.mods.size() == 2 and c1.mods[0] != c1.mods[1], "a code always means the same rift")
	# no gear, passives or legendaries
	var eq0: Dictionary = Save.data.equipped.duplicate(true)
	Save.data.equipped.weapon = {"slot": "weapon", "rarity": 3, "base": "", "mods": [["damage", "inc", 5.0]], "leg": "phoenix"}
	var cfg := c1.duplicate()
	cfg["hero"] = int(c1.hero)
	var w := _world(cfg)
	ok(w.daily and w.map_mods == c1.mods and w.stats.value("damage", 1.0) < 2.0 and not w.has_leg("phoenix"), "the rift ignores gear and legendaries")
	Save.data.equipped = eq0
	# score and best
	var dsv: Dictionary = Save.data.daily.duplicate(true)
	Save.data.daily = {"best": {}, "claimed": ""}
	w.kills = 300
	w.t = 100.0
	w.daily_date = "20261112"
	var cl0: Array = Save.data.cleared.duplicate()
	w.end_run(true)
	ok(w.daily_score == 300 + 200 + 1500 and w.daily_best and int(Save.data.daily.best[w.daily_code]) == w.daily_score, "score = kills + 2/s + 1500 for a win (%d)" % w.daily_score)
	ok(Save.data.daily.claimed == "20261112" and w.hoard_echoes >= 3, "the first clear of the day pays 3 Echoes")
	ok(Save.data.cleared == cl0, "a daily win leaves campaign progress alone")
	var w2 := _world(cfg)
	w2.kills = 10
	w2.end_run(false)
	ok(not w2.daily_best and int(Save.data.daily.best[w.daily_code]) == w.daily_score, "a worse run keeps the best")
	Save.data.daily = dsv

func _alpha_weapon_tests() -> void:
	print("== alpha weapons, pacing, champions, unlocks")
	ok(Content.WEAPON_IDS.size() >= 12, "at least twelve weapons")
	for id in ["lance", "mine", "glaive", "wisp", "arc", "aura", "cleave", "meteor", "totem"]:
		var w := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 11})
		w.weapons.clear()
		w.weapons[id] = {"lv": 5, "evo": true, "t": 0.0, "gems": []}
		w.wlocal[id] = Stats.new()
		w.stats.set_source("t", [["max_hp", "add", 1e6]])
		w.hp = 1e6
		for k in 40: w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(cos(k * 0.7), sin(k * 0.7)) * (50.0 + k * 3.0), 0, 0, 0.2)
		var k0 := w.kills
		for f in 360: w.step(1.0 / 60.0)
		ok(w.kills > k0, "%s kills foes on its own (%d kills in 6 s)" % [Content.WEAPONS[id].name, w.kills - k0])
		ok(Content.PERKS.has(Content.WEAPONS[id].pair) and Content.WEAPONS[id].lv.size() == 5, "%s has five levels and an evolution perk" % id)
	var c := _world({"mode": "campaign", "hero": 0, "seed": 3})
	ok(absf(c.rt() - 0.0) < 0.01 and c.pace < 1.0, "campaign acts are paced")
	c.t = Content.STAGE_TIME
	ok(absf(c.rt() - Content.PACE_REF) < 0.01, "the end of an act sits where the old 150 s ramps ended")
	var r := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 3})
	ok(r.pace == 1.0 and r.xp_scale == 1.0, "rifts keep real time")
	var m := _world({"mode": "campaign", "hero": 0, "seed": 4})
	m.stats.set_source("t", [["max_hp", "add", 1e6]]); m.hp = 1e6
	m.t = Content.STAGE_TIME / 3.0 - 0.1
	for f in 30: m.step(1.0 / 60.0)
	ok(m.champions_met == 1 and m.champ_uids.size() == 1, "a Rift Champion arrives at a third of the act")
	var ci := -1
	for i in m.sw.n:
		if m.sw.uid[i] == m.champ_uids[0]: ci = i
	ok(ci >= 0 and (m.sw.flags[ci] & Swarm.F_ELITE) != 0 and m.sw.mhp[ci] > 1000.0, "the champion is a giant elite")
	m.hit(ci, 1e9, 0, Vector2.ZERO, 0.0, 0)
	for f in 5: m.step(1.0 / 60.0)
	ok(m.champions_slain == 1, "killing it is counted")
	# unlock track
	var keep = Save.data.duplicate(true)
	Save.data = Save.defaults()
	ok(Save.weapon_pool().size() == 4, "a fresh profile offers the four starting weapons")
	Save.data.stats.kills = 200
	ok(Save.check_unlocks() == ["lance"] and Save.weapon_pool().has("lance"), "150 kills unlock the Storm Lance")
	ok(Save.check_unlocks().is_empty(), "an unlock is granted once")
	Save.data.cleared[0] = true
	ok(Save.check_unlocks().has("glaive"), "clearing Act I unlocks the Frost Glaive")
	var w2 := _world({"mode": "campaign", "hero": 0, "seed": 5})
	var offered := {}
	for k in 60:
		w2.lvl = 3
		for ch in w2.make_choices():
			if ch.kind == "w": offered[ch.id] = true
	ok(offered.has("lance") and not offered.has("meteor"), "level-ups offer unlocked weapons only")
	ok(Content.fusion_def(Content.fusion_key("lance", "meteor")).name != "", "any two weapons have a fusion")
	Save.data = keep

func _v7_tests() -> void:
	print("== roll curve, action buffers")
	var w := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 21})
	w.stats.set_source("t", [["max_hp", "add", 1e6]]); w.hp = 1e6
	for f in 30: w.step(1.0 / 120.0)
	w.in_move = Vector2.RIGHT
	var spd := w.stats.value("move_speed", float(Content.HEROES[0].spd))
	var p0 := w.pp
	w.in_roll = true
	var half := 0.0
	var steps := 0
	w.step(1.0 / 240.0)
	while w.roll_t > 0.0 and steps < 400:
		w.step(1.0 / 240.0)
		steps += 1
		if half == 0.0 and w.roll_t <= World.ROLL_TIME * 0.5: half = w.pp.distance_to(p0)
	var dist := w.pp.distance_to(p0)
	var flat := spd * 2.6 * World.ROLL_TIME
	ok(absf(dist - flat) / flat < 0.08, "a roll still covers the old distance (%.0f vs %.0f)" % [dist, flat])
	ok(half / dist > 0.56, "most of it in the first half (%.0f%%)" % (100.0 * half / dist))
	var u := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 22})
	u.stats.set_source("t", [["max_hp", "add", 1e6]]); u.hp = 1e6
	for f in 10: u.step(1.0 / 60.0)
	u.ult = 99.0
	u.in_ult = true
	u.step(1.0 / 60.0)
	ok(u.ult_buffer > 0.0 and u.ult >= 99.0, "an early ultimate press is held, not dropped")
	u.ult = 100.0
	u.step(1.0 / 60.0)
	ok(u.ult < 50.0 and u.ult_buffer == 0.0, "and fires as soon as the charge is full")
	u.ult = 20.0
	u.in_ult = true
	for f in 12: u.step(1.0 / 60.0)
	ok(u.ult_buffer <= 0.0, "the buffer expires after 0.12 s")
	u.ult = 100.0
	u.step(1.0 / 60.0)
	ok(u.ult >= 100.0, "an expired press does not fire later")
	var h := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 23})
	for f in 10: h.step(1.0 / 60.0)
	h.hitstop = 0.1
	h.in_roll = true
	for f in 3: h.step(1.0 / 60.0)
	ok(h.in_roll, "a press during a hit-stop stays latched")
	for f in 8: h.step(1.0 / 60.0)
	ok(h.roll_t > 0.0 or h.roll_cd > 0.0, "and rolls when the hit-stop ends")
	ok(Sfx.CRITICAL.has("boss") and Sfx.CRITICAL.has("level") and not Sfx.CRITICAL.has("impact"), "boss and level-up cues are exempt from the per-frame sound cap")

func _gate_p01_tests() -> void:
	print("== fixed clock, countdown timers, acceleration")
	var fc := FixedStep.new()
	var total := 0
	for f in 600: total += fc.advance(1.0 / 60.0 + (0.0015 if f % 2 == 0 else -0.0015))      # a jittery 60 Hz display
	ok(total >= 598 and total <= 601, "a jittery 60 Hz display gets one tick per frame (%d ticks in 600 frames)" % total)
	var fc2 := FixedStep.new()
	var per: Array[int] = []
	for f in 60: per.append(fc2.advance(1.0 / 30.0))
	ok(per.min() == 2 and per.max() == 2, "30 fps runs exactly two ticks per frame")
	var fc3 := FixedStep.new()
	ok(fc3.advance(0.5) == FixedStep.MAX_STEPS and fc3.acc == 0.0, "a 500 ms hitch runs two ticks and drops the backlog (no spiral)")
	ok(fc3.advance(0.0) == 0, "and does not catch up afterwards")
	# arcane orbs: same cadence at 60 Hz and when dt doubles. Props stay on (0.10.0: substepped, guarded
	# movement); only the elite's own orbs are counted (violet, 6 s), never the wave spitters' shots, whose
	# paths round the props differ by dt and are not what this measures. A pooled shot re-armed as an orb
	# counts as new: its life jumps up.
	var counts: Array[int] = []
	for dt in [1.0 / 60.0, 1.0 / 30.0]:
		var w := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 31})
		w.stats.set_source("t", [["max_hp", "add", 1e6]]); w.hp = 1e6
		w.weapons.clear()
		var i := w.spawn_foe(Content.E.BRUTE, w.pp + Vector2(300, 0), 1, 0, 50.0)
		w.sw.affix[i] = Content.Aff.ARCANE
		var shots := 0
		var life := {}
		var steps := int(35.0 / dt)
		for k in steps:
			w.step(dt)
			var now := {}
			for e: World.Proj in w.eshots:
				if e.col == Color("d070ff") and (not life.has(e) or e.life > float(life[e]) + 1e-4): shots += 1
				now[e] = e.life
			life = now
		counts.append(shots)
	ok(counts[0] == counts[1] and counts[0] >= 8, "an arcane elite fires on a fixed cadence at any dt (%s orbs in 35 s)" % str(counts))
	# thunderdome works without a conduit pylon
	var d := _world({"mode": "rift", "hero": 3, "gr": 1, "seed": 32})
	d.stats.set_source("t", [["max_hp", "add", 1e6]]); d.hp = 1e6
	d.weapons.clear()
	for k in 30: d.spawn_foe(Content.E.GRUNT, d.pp + Vector2(cos(k), sin(k)) * 150.0, 0, 0, 50.0)
	d.buffs.add("thunderdome")
	var zaps := 0
	for k in 60:
		d.step(1.0 / 60.0)
		for f in d.fx: if f.k == "zap" and f.t <= 1.0 / 60.0 + 0.0001: zaps += 1        # struck this tick
	ok(zaps >= 8 and not d.buffs.has("conduit"), "the Stormwright's Thunderdome strikes without a Conduit pylon (%d strikes in 1 s)" % zaps)
	# acceleration: crisp, not instant
	var m := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 33})
	m.stats.set_source("t", [["max_hp", "add", 1e6]]); m.hp = 1e6
	for k in 5: m.step(1.0 / 60.0)
	var spd := m.stats.value("move_speed", float(Content.HEROES[0].spd))
	m.in_move = Vector2.RIGHT
	m.step(1.0 / 60.0)
	var v1 := m.vel.length()
	for k in 3: m.step(1.0 / 60.0)
	var v4 := m.vel.length()
	ok(v1 > spd * 0.2 and v1 < spd * 0.4 and v4 >= spd * 0.99, "walking reaches full speed in 0.06 s (%.0f%% after one tick)" % (100.0 * v1 / spd))
	m.in_move = Vector2.ZERO
	for k in 3: m.step(1.0 / 60.0)
	ok(m.vel.length() < 1.0, "and stops within 0.05 s")

func _tyrant_fsm_tests() -> void:
	print("== tyrant state machine")
	var w := _world({"mode": "campaign", "hero": 0, "stage": 4, "seed": 41})
	w.terrain.props_on = false                       # the state machine alone: the kiting hero is teleported
	w.stats.set_source("t", [["max_hp", "add", 1e7], ["regen", "add", 1e6]]); w.hp = 1e7
	w.weapons.clear()
	w.bosses.spawn_stage_boss(false)
	var u: int = w.bosses.stage_uids[0]
	var seen := {}
	var attacks: Array[String] = []
	var states := {}
	var exposed_ok := true
	var moved_in_windup := false
	var prev_state := -1
	var prev_pos := Vector2.ZERO
	for k in 60 * 60:
		if k % 150 == 0:                             # a kiting hero: every 2.5 s back off to a random range
			var bi := w.sw.index_of(u)
			if bi >= 0: w.pp = w.sw.pos[bi] + Vector2.from_angle(w.rng.randf() * TAU) * w.rng.randf_range(80.0, 380.0)
		w.step(1.0 / 60.0)
		var st: Dictionary = w.bosses.bstate[u]
		var i := w.sw.index_of(u)
		if i < 0: break
		var s := int(st.get("s", -1))
		states[s] = true
		if s == Bosses.WINDUP and prev_state == Bosses.WINDUP and w.sw.pos[i].distance_to(prev_pos) > 3.0: moved_in_windup = true
		if s == Bosses.WINDUP and prev_state != Bosses.WINDUP: attacks.append(String(st.atk))
		if bool(st.exposed) and s != Bosses.RECOVER: exposed_ok = false
		prev_state = s
		prev_pos = w.sw.pos[i]
	for a in attacks: seen[a] = true
	var repeats := 0
	for k in range(1, attacks.size()):
		if attacks[k] == attacks[k - 1]: repeats += 1
	ok(states.size() == 4, "the tyrant goes through chase, windup, execute and recover")
	ok(attacks.size() >= 12, "it attacks steadily (%d attacks in 60 s)" % attacks.size())
	ok(seen.has("cleave") and seen.has("volley") and seen.has("slam") and seen.has("bell"), "it uses dash-cleave, volley, slam and (Act V) the bell: %s" % str(seen.keys()))
	ok(repeats == 0, "never the same attack twice in a row")
	ok(not moved_in_windup, "it stands still while winding up")
	ok(exposed_ok, "it is Exposed only while recovering")
	var w2 := _world({"mode": "campaign", "hero": 0, "stage": 0, "seed": 42})
	w2.bosses.spawn_stage_boss(false)
	var u2: int = w2.bosses.stage_uids[0]
	var j := w2.sw.index_of(u2)
	w2.step(1.0 / 60.0)
	var st2: Dictionary = w2.bosses.bstate[u2]
	var h0 := w2.sw.hp[j]
	w2.hit(j, 100.0, 0, Vector2.ZERO, 0.0, 1)
	var plain := h0 - w2.sw.hp[j]
	st2.exposed = true
	h0 = w2.sw.hp[j]
	w2.hit(j, 100.0, 0, Vector2.ZERO, 0.0, 1)
	var exp := h0 - w2.sw.hp[j]
	ok(absf(exp / plain - 1.3) < 0.01, "an Exposed tyrant takes 30%% more damage (%.2fx)" % (exp / plain))

func _audio_tests() -> void:
	print("== audio buses, voices, pitch climb")
	ok(AudioServer.get_bus_index("Music") > 0 and AudioServer.get_bus_index("SFX") > 0 and AudioServer.get_bus_index("UI") > 0, "Music, SFX and UI buses exist")
	ok(AudioServer.get_bus_effect_count(0) > 0 and AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "the Master bus ends in a hard limiter")
	ok(Sfx.players["gem"].bus == &"SFX" and Sfx.players["click"].bus == &"UI" and Sfx.ambience.bus == &"Music", "sounds are routed to their buses")
	var safe := bool(Save.opt("sfx_safe"))
	ok(Sfx.players["gem"].max_polyphony == (1 if safe else 5) and Sfx.players["boss"].max_polyphony == (1 if safe else 3), "rapid-fire sounds get 5 voices")
	if not safe:
		Sfx._climb_ms.erase("gem")
		var p0 := Sfx._pitch("gem", 1.0, 100000)
		var p1 := Sfx._pitch("gem", 1.0, 100200)
		var p2 := Sfx._pitch("gem", 1.0, 100400)
		var p3 := Sfx._pitch("gem", 1.0, 101000)
		ok(is_equal_approx(p0, 1.0) and is_equal_approx(p1, pow(2.0, 1.0 / 12.0)) and is_equal_approx(p2, pow(2.0, 2.0 / 12.0)) and is_equal_approx(p3, 1.0), "gem pickups climb a semitone each and reset after a 0.45 s gap")

## 0.11.6: the adaptive score. Per act four 64 s stems (bed, pulse, drive, boss) in one AudioStreamSynchronized;
## MusicDirector.targets() maps a state to layer volumes and a low-pass (pure: no audio device needed).
func _vnear(a: Array, b: Array, eps: float = 0.003) -> bool:
	if a.size() != b.size(): return false
	for i in a.size():
		if absf(float(a[i]) - float(b[i])) > eps: return false
	return true

func _music_tests() -> void:
	print("== adaptive music")
	for a in 5:
		var lens := []
		var loops := true
		for k in MusicDirector.STEMS:
			var p := "res://audio/music/%d_%s.ogg" % [a, k]
			var st: AudioStream = load(p) if ResourceLoader.exists(p) else null
			lens.append(st.get_length() if st != null else 0.0)
			loops = loops and st is AudioStreamOggVorbis and (st as AudioStreamOggVorbis).loop
		ok(MusicDirector.has_act(a) and lens.min() > 63.99 and lens.max() < 64.01, "act %d: four stems of 64 s (%s)" % [a, str(lens)])
		ok(lens.max() - lens.min() < 0.0005, "act %d: the stems are of equal length (spread %.5f s)" % [a, lens.max() - lens.min()])
		ok(loops, "act %d: every stem is imported looping" % a)
	var sy := MusicDirector.build(2)
	ok(sy.stream_count == 4 and sy.get_sync_stream(3) != null, "an act builds into one synchronised stream of four")
	ok(ResourceLoader.exists("res://audio/music/stinger_win.ogg") and ResourceLoader.exists("res://audio/music/stinger_lose.ogg"), "win and lose stingers ship")
	ok(not ResourceLoader.exists("res://audio/music/0.ogg"), "the old single loops are gone")
	# 0.12.0 (mid-game intensity, Task 7): the runs play fast industrial metal, the title and the Camp 0.11.8's Act I bed
	var bars := []
	var whole := true
	for a in 5:
		var b := 64.0 * float(MusicDirector.BPM[a]) / 240.0
		bars.append(b)
		whole = whole and is_equal_approx(b, roundf(b)) and is_equal_approx(MusicDirector.bar_s(a) * b, 64.0)
	ok(whole and bars == [38.0, 40.0, 42.0, 44.0, 46.0] and float(MusicDirector.BPM.min()) >= 140.0 and float(MusicDirector.BPM.max()) <= 175.0,
		"each act's tempo %s BPM fits a whole number of bars in 64 s %s" % [str(MusicDirector.BPM), str(bars)])
	var tb: AudioStream = load(MusicDirector.TITLE) if ResourceLoader.exists(MusicDirector.TITLE) else null
	ok(tb is AudioStreamOggVorbis and (tb as AudioStreamOggVorbis).loop and absf(tb.get_length() - 64.0) < 0.01 and MusicDirector.TITLE_BPM == 90.0,
		"the title and Camp bed ships: title_bed.ogg, 64 s, imported looping, 90 BPM")
	var calm: Dictionary = MusicDirector.targets({"mode": "calm"})
	ok(_vnear(calm.vol, [0.0, 0.0, 0.0, 0.0]) and float(calm.lp) >= 20000.0, "title and Camp: the act's stems silent (the title bed has its own player), no low-pass")
	var quiet: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 0.0, "hp_frac": 1.0})
	ok(_vnear(quiet.vol, [1.0, 0.85, 0.25, 0.0]), "a quiet run: the bed and the pulse, the drums low %s" % str(quiet.vol))
	var press: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 1.0, "hp_frac": 1.0})
	ok(_vnear(press.vol, [1.0, 0.85, 1.0, 0.0]), "pressure brings the drums and bass in full %s" % str(press.vol))
	var mono := true
	var last := -1.0
	for k in 11:
		var d := float(MusicDirector.targets({"mode": "run", "pressure": k / 10.0}).vol[2])
		mono = mono and d >= last
		last = d
	ok(mono, "the drive layer rises with the pressure, never dips")
	var bs: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 0.2, "boss": true, "hp_frac": 1.0})
	ok(_vnear(bs.vol, [1.0, 0.55, 1.0, 1.0]), "a boss up: the boss layer, the drive full, the pulse eased %s" % str(bs.vol))
	var low: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 1.0, "hp_frac": 0.15})
	ok(_vnear(low.vol, [1.15, 0.1275, 0.2, 0.0]) and absf(float(low.lp) - 700.0) < 1.0, "low life: down to the bed, the low-pass shut %s %.0f Hz" % [str(low.vol), float(low.lp)])
	var dark: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 1.0, "hp_frac": 1.0, "dark": 1.0})
	ok(_vnear(dark.vol, low.vol) and absf(float(dark.lp) - 700.0) < 1.0, "the dark (Engulfed) ducks like low life")
	var fq: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 0, "force": true})
	ok(_vnear(fq.vol, [1.0, 1.0, 1.0, 0.0]), "forced (a Lockdown, Berserk): the pulse and the drive in full at no pressure %s" % str(fq.vol))
	var fb: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 0.2, "boss": true, "force": true, "hp_frac": 1.0})
	ok(_vnear(fb.vol, [1.0, 1.0, 1.0, 1.0]), "forced with a boss up: every layer in full %s" % str(fb.vol))
	var fl: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 1.0, "force": true, "hp_frac": 0.15})
	ok(_vnear(fl.vol, [1.15, 0.15, 0.2, 0.0]) and absf(float(fl.lp) - 700.0) < 1.0, "low life still ducks a forced mix to the bed %s" % str(fl.vol))
	var half: Dictionary = MusicDirector.targets({"mode": "run", "pressure": 0.5, "hp_frac": 0.5})
	ok(float(half.lp) >= 20000.0, "half life: no duck yet")
	ok(_vnear(MusicDirector.targets({"mode": "off"}).vol, [0, 0, 0, 0]) and _vnear(MusicDirector.targets({"mode": "end"}).vol, [0, 0, 0, 0]), "off and the run's end: the stems silent")
	ok(is_equal_approx(MusicDirector.pressure_of(4, 0, 0.0), 0.0) and is_equal_approx(MusicDirector.pressure_of(30, 0, 0.0), 1.0) and is_equal_approx(MusicDirector.pressure_of(4, 2, 0.0), 0.7), "pressure: 4 foes near is calm, 30 is full, two elites add 0.7")
	# the live director, stepped by hand: a change of mode is a fade; the same act is never rebuilt (restarted)
	var sv: bool = bool(Save.data.options.sound)
	var sf: bool = bool(Save.data.options.get("sfx_safe", false))
	Save.data.options.sound = true
	Save.data.options.sfx_safe = false
	var md := MusicDirector.new()
	add_child(md)
	md.calm()
	md.step(MusicDirector.START_DELAY + 0.01)          # the first stream waits START_DELAY after boot
	ok(not md.title_player.playing and not md.player.playing, "boot: nothing plays before START_DELAY")
	md.step(1.0 / 60.0)
	for f in 300: md.step(1.0 / 60.0)
	ok(md.title_player.playing and md.title_player.stream != null and md.title_player.stream.resource_path == MusicDirector.TITLE and md.title_vol > 0.95
		and not md.player.playing and md.sync == null, "calm: the title bed fades up on its own player (%.2f); no act's stems play" % md.title_vol)
	ok(is_equal_approx(md.phrase_bar_s(), 240.0 / 90.0) and md.clock() >= 0.0, "calm: a phrase bar is the title bed's at 90 BPM (%.3f s), the clock follows it (%.2f)" % [md.phrase_bar_s(), md.clock()])
	ok(is_equal_approx(md.title_player.volume_db, linear_to_db(float(Save.opt("music_volume")) * MusicDirector.GAIN * MusicDirector.TITLE_GAIN * md.title_vol)),
		"the Music volume option sets the title bed's level (0.11.8's calm bed level)")
	md.run(0, null)
	for f in 420: md.step(1.0 / 60.0)
	ok(md.act == 0 and md.sync != null and md.player.playing and not md.title_player.playing and md.title_vol < 0.001,
		"title to an Act I run: the title bed fades out and stops, Act I's stems play")
	ok(absf(float(md.vol[1]) - 0.85) < 0.05 and float(md.vol[3]) < 0.01, "a run: the pulse comes in (%.2f), no boss layer" % float(md.vol[1]))
	ok(is_equal_approx(md.phrase_bar_s(), 240.0 / 142.5), "a run: a phrase bar is the act's (%.3f s at 142.5 BPM)" % md.phrase_bar_s())
	ok(is_equal_approx(md.player.volume_db, linear_to_db(float(Save.opt("music_volume")) * MusicDirector.GAIN * md._master)), "the Music volume option sets the player's level")
	var first := md.sync
	md.run(3, null)
	for f in 120: md.step(1.0 / 60.0)
	ok(md.act == 3 and md.sync != first, "a new act swaps the stream once the player has faded")
	md.calm()
	for f in 300: md.step(1.0 / 60.0)
	ok(not md.player.playing and md.title_player.playing and md.title_vol > 0.95, "back to the Camp: the run's stems fade out and stop, the title bed returns")
	# the CPU cost: the per-frame step with a real fight sensed four times a second
	var w := _world({"mode": "campaign", "hero": 0, "stage": 0, "seed": 7})
	w.stats.set_source("t", [["max_hp", "add", 1e7]]); w.hp = 1e7
	for f in 600: w.step(1.0 / 60.0)
	for k in 120: w.spawn_foe(Content.E.GRUNT, w.pp + Vector2.from_angle(TAU * k / 120.0) * (60.0 + (k % 5) * 35.0), 0)
	w.step(1.0 / 60.0)
	md.run(0, w)
	var t0 := Time.get_ticks_usec()
	for f in 3000: md.step(1.0 / 60.0)
	var per := float(Time.get_ticks_usec() - t0) / 3000.0
	var t1 := Time.get_ticks_usec()
	for f in 500: MusicDirector.sense(w)
	var per_sense := float(Time.get_ticks_usec() - t1) / 500.0
	print("  music director: %.1f us per frame (sense %.1f us at 4 Hz; %d foes near, pressure %.2f)" % [per, per_sense, int(md.state.get("near", 0)), md.press])
	ok(per < 60.0, "the director costs under 60 us a frame (%.1f us)" % per)
	ok(md.press > 0.8 and int(md.state.get("near", 0)) >= 30, "a crowd around the hero raises the pressure (%.2f)" % md.press)
	md.off()
	md.queue_free()
	await get_tree().process_frame
	# quitting: nothing left playing. off() stops both players; leaving the tree drops the streams and takes the
	# director's own low-pass off the Music bus; Sfx.silence() (the window's close) stops every player there is
	var mb := AudioServer.get_bus_index("Music")
	var fx0 := AudioServer.get_bus_effect_count(mb)
	var mq := MusicDirector.new()
	add_child(mq)
	mq.calm()
	for f in 60: mq.step(1.0 / 60.0)
	var was := mq.title_player.playing
	mq.run(1, null)
	for f in 30: mq.step(1.0 / 60.0)
	var was_run := mq.player.playing
	mq.off()
	ok(was and was_run and not mq.player.playing and not mq.player.has_stream_playback() and not mq.title_player.has_stream_playback() and not mq.stinger_player.has_stream_playback(),
		"off(): the title bed (%s) and a run's stems (%s) were playing, no playback is left" % [str(was), str(was_run)])
	var fx1 := AudioServer.get_bus_effect_count(mb)
	remove_child(mq)
	ok(mq.player.stream == null and mq.title_player.stream == null and mq.sync == null and fx1 == fx0 + 1 and AudioServer.get_bus_effect_count(mb) == fx0, "leaving the tree: the streams are dropped, the low-pass comes off the Music bus (%d -> %d -> %d)" % [fx0, fx1, AudioServer.get_bus_effect_count(mb)])
	mq.free()
	Sfx.silence()
	var alive := 0
	for k in Sfx.players:
		if Sfx.players[k].playing: alive += 1
	ok(alive == 0 and not Sfx.ambience.playing and not Sfx.music.player.playing and not Sfx.music.title_player.playing, "Sfx.silence(): no effect, ambience or music player left playing")
	# the director reads the three sound options and the live run: nothing dated, nothing saved
	var src := FileAccess.get_file_as_string("res://scripts/audio/music_director.gd")
	var bad: Array = []
	for k in ["Save.data", "Moon", "Daily", "get_datetime", "get_date", "get_unix_time", "get_time_dict", "OS.get_"]:
		if src.contains(k): bad.append(k)
	var re := RegEx.create_from_string("Save\\.opt\\(\"([a-z_]+)\"\\)")
	var keys := {}
	for m in re.search_all(src): keys[m.get_string(1)] = true
	var stray: Array = keys.keys().filter(func(k): return not (k in ["sound", "sfx_safe", "music_volume"]))
	ok(src.length() > 0 and bad.is_empty() and stray.is_empty() and keys.size() == 3, "the director depends on no date or saved state, only the sound, sfx_safe and music_volume options %s %s" % [str(bad), str(stray)])
	Save.data.options.sound = sv
	Save.data.options.sfx_safe = sf
	# the force: a Lockdown or Berserk brings the pulse and the drive in full; a run that ends in either leaves no force
	# (R5: end_run by death, win or quit), nor does a death followed by kills and a stagger in the same tick (R43).
	# These runs end: their gold, kills, bestiary, clears and unlocks go back out of the profile after.
	var keep_save: Dictionary = Save.data.duplicate(true)
	var wl := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 120}, 300.0)
	var f0 := bool(MusicDirector.sense(wl).get("force", true))
	wl.lockdown.start(wl)
	var sl: Dictionary = MusicDirector.sense(wl)
	var tl: Dictionary = MusicDirector.targets(sl)
	ok(not f0 and wl.lockdown.active and bool(sl.get("force", false)) and float(tl.vol[1]) == 1.0 and float(tl.vol[2]) == 1.0,
		"a Lockdown forces the pulse and the drive in full %s (no force before it)" % str(tl.vol))
	var wz := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 121}, 300.0)
	_go_berserk(wz)
	ok(wz.berserk() and bool(MusicDirector.sense(wz).get("force", false)), "Berserk forces the pulse and the drive")
	for how in ["death", "win", "quit"]:
		var xl := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 122}, 300.0)
		xl.lockdown.start(xl)
		var xb := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 123}, 300.0)
		_go_berserk(xb)
		var on := bool(MusicDirector.sense(xl).get("force", false)) and bool(MusicDirector.sense(xb).get("force", false))
		for x in [xl, xb]:
			var xw: World = x
			match how:
				"death":
					xw.stats.set_source("t", [])
					xw.hurt_player(1.0e9, "test", false)
				"win": xw.end_run(true)
				"quit": xw.end_run(false, true)
		ok(on and xl.over and xb.over and not bool(MusicDirector.sense(xl).get("force", true)) and not bool(MusicDirector.sense(xb).get("force", true)),
			"R5: a run ending (%s) in a Lockdown or in Berserk leaves no music force" % how)
	var wr := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 124}, 300.0)
	_fury_kill(wr, 140)
	var fury_was := wr.fury
	wr.stats.set_source("t", [])
	wr.hurt_player(1.0e9, "test", false)
	_fury_kill(wr, 150)                                 # kills reaped after the death in the same tick
	var eu := wr.sw.uid[_fury_elite(wr, wr.pp + Vector2(30, 0), 0.1)]
	_fury_tick(wr)                                      # a staggered elite in reach in the foe step
	var ei := wr.sw.index_of(eu)
	ok(fury_was > 90.0 and wr.over and wr.fury == 0.0 and not wr.berserk() and not bool(MusicDirector.sense(wr).get("force", true))
		and int(wr.metrics.get("executions", 0)) == 0 and ei >= 0 and wr.sw.hp[ei] > 0.0,
		"R43: a death, then 150 kills reaped and an elite at 10%% in reach in the same tick: Fury %.1f, no Berserk, no music force, no execution" % wr.fury)
	# a telegraph's bite that kills the hero inside a Lockdown: end_run's abort takes the ring out of the telegraph list
	# while _step_teles walks it, and the walk stops there (it wrote past the list's end: a SCRIPT ERROR, Task 8 fix round 1)
	var wk := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 125}, 300.0)
	wk.lockdown.start(wk)
	var bite := World.Tele.new()
	bite.pos = wk.pp
	bite.r = 80.0
	bite.arm = 0.001
	bite.dmg = 1.0e9
	bite.true_dmg = true
	wk.teles.append(bite)
	var ring_before := wk.teles.filter(func(z): return z.tag == Lockdown.TAG).size()
	wk.stats.set_source("t", [])
	wk.inv_t = 0.0
	wk._step_teles(1.0 / 60.0)
	ok(ring_before == 1 and wk.over and not wk.lockdown.active and wk.teles.filter(func(z): return z.tag == Lockdown.TAG).is_empty() and not wk.teles.has(bite),
		"a telegraph's bite kills the hero in a Lockdown: the run ends, the ring is gone from the telegraphs, and the spent bite is removed (the walk follows the shorter list)")
	Save.data = keep_save
	await get_tree().process_frame

## A spot facing a cliff band: walkable here, walkable 150-200 units ahead, a cliff cell in between.
func _find_cliff_crossing(w: World) -> Array:
	var T := w.terrain
	for ring in range(8, 60):
		for k in 48:
			var a := TAU * k / 48.0
			var p := Vector2(cos(a), sin(a)) * float(ring) * 32.0
			if not T.passable(p): continue
			for dk in 16:
				var d := Vector2.from_angle(TAU * dk / 16.0)
				var hit := false
				for step in range(1, 6):
					if T.type_at(p + d * step * 16.0) == Terrain.CLIFF: hit = true
				if not (hit and T.passable(p + d * 180.0) and T.passable(p + d * World.JUMP_DIST)): continue
				# a real wall: walking straight at it for 2 s gets nowhere near the far side
				var q := p
				for f in 120: q = T.move(q, q + d * 160.0 / 60.0)
				if (q - p).dot(d) < 60.0:
					return [p, d]
	return []

func _jump_tests() -> void:
	print("== jump")
	var found := []
	var w: World
	for st in [1, 3, 2, 0, 4]:
		w = _world({"mode": "campaign", "hero": 0, "stage": st, "seed": 51})
		found = _find_cliff_crossing(w)
		if not found.is_empty(): break
	ok(not found.is_empty(), "found a cliff to test against")
	if found.is_empty(): return
	w.stats.set_source("t", [["max_hp", "add", 1e7]]); w.hp = 1e7
	w.weapons.clear()
	var start: Vector2 = found[0]
	var dir: Vector2 = found[1]
	w.pp = start
	w.in_move = dir
	for k in 120: w.step(1.0 / 60.0)
	var walked := (w.pp - start).dot(dir)
	ok(walked < 90.0, "walking stops at the cliff (%.0f units in 2 s)" % walked)
	w.pp = start
	w.vel = Vector2.ZERO
	w.jump_cd = 0.0
	w.in_jump = true
	w.step(1.0 / 60.0)
	ok(w.airborne(), "the jump takes off")
	var peak_ok := true
	for k in 60:
		w.step(1.0 / 60.0)
		if w.airborne() and w.jump_progress() < 0.0: peak_ok = false
	var crossed := (w.pp - start).dot(dir)
	ok(not w.airborne() and crossed > 150.0 and w.terrain.passable(w.pp), "and lands past the cliff on solid ground (%.0f units)" % crossed)
	ok(w.jump_cd > 0.0, "then it is on cooldown")
	var before := w.pp
	w.in_jump = true
	w.in_move = Vector2.ZERO
	w.step(1.0 / 60.0)
	ok(not w.airborne(), "a second jump inside the cooldown does nothing")
	# landings are always on solid ground, from anywhere, in any direction
	var bad := 0
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for k in 400:
		var p := Vector2(rng.randf_range(-2500, 2500), rng.randf_range(-2500, 2500))
		if not w.terrain.passable(p): continue
		var to := w.jump_landing(p, Vector2.from_angle(rng.randf() * TAU))
		if not w.terrain.passable(to): bad += 1
	ok(bad == 0, "every landing is on walkable ground (%d bad of 400 tries)" % bad)
	# in the air: no melee contact, ground telegraphs miss; projectiles still hit
	var a := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 52})
	a.weapons.clear()
	for k in 5: a.step(1.0 / 60.0)
	a.in_jump = true
	a.in_move = Vector2.RIGHT
	a.step(1.0 / 60.0)
	for k in 6: a.spawn_foe(Content.E.BRUTE, a.pp + Vector2(randf_range(-10, 10), randf_range(-10, 10)), 0, 0, 50.0)
	a.add_tele(0, a.pp, 300.0, 0.05, 0.0, 30.0, true, false, -1, Color.RED, "test slam")
	var hp0 := a.hp
	for k in 15: a.step(1.0 / 60.0)
	ok(a.airborne() and a.hp == hp0, "airborne: neither the swarm nor a slam lands a hit")
	a.spawn_eshot(a.pp + Vector2(-20, 0), Vector2(600, 0), 7.0)
	a.inv_t = 0.0
	for k in 3: a.step(1.0 / 60.0)
	ok(a.hp < hp0, "but projectiles still do")

## The jump's touch button, airborne hazards, and how the 3D view draws it (arc, shadow on every tier).
func _jump_polish_tests() -> void:
	print("== jump: controls, hazards, drawing")
	# the thumb cluster: five buttons, all on screen, at least 12 px of clear space between any two circles,
	# at 16:9, 20:9 and portrait, with and without a camera cutout, for either hand
	var worst := INF
	var off := 0
	var count_ok := true
	for sz in [Vector2(1280, 720), Vector2(1600, 720), Vector2(720, 1280), Vector2(960, 720)]:
		for m in [Vector4.ZERO, Vector4(60, 0, 40, 24)]:
			for lh in [false, true]:
				var lay := TouchControls.layout_for(sz, m, lh)
				count_ok = count_ok and lay.size() == 5 and lay.map(func(b): return b.id).has("jump")
				for i in lay.size():
					var a: Dictionary = lay[i]
					var ap: Vector2 = a.pos
					var ar: float = a.r
					if ap.x - ar < 0.0 or ap.y - ar < 0.0 or ap.x + ar > sz.x or ap.y + ar > sz.y: off += 1
					for j in range(i + 1, lay.size()):
						var b: Dictionary = lay[j]
						worst = minf(worst, ap.distance_to(b.pos) - ar - float(b.r))
	ok(count_ok and off == 0 and worst >= 12.0, "ROLL, ULT, JUMP, 1 and 2 fit on screen with at least 12 px between them at 16:9, 20:9 and portrait (closest pair %.1f px, %d off screen)" % [worst, off])
	# airborne, the hero is untouched by burning oil and poison underfoot; on the ground both hurt
	var w := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 61})
	w.stats.set_source("t", [["max_hp", "add", 1e6]]); w.hp = 1e6
	w.weapons.clear()
	for k in 5: w.step(1.0 / 60.0)
	w.terrain.pour(w.pp + Vector2(60, 0), 70.0, Terrain.Surf.FIRE, 30.0)
	w.terrain.pour(w.pp + Vector2(160, 0), 70.0, Terrain.Surf.POISON, 30.0)
	var hp0 := w.hp
	w.in_jump = true
	w.in_move = Vector2.RIGHT
	for k in 30: w.step(1.0 / 60.0)           # airborne over the fire and the poison
	var air_hp := w.hp
	ok(w.airborne() and air_hp == hp0, "a jump over burning oil and poison takes no damage")
	var g := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 61})
	g.stats.set_source("t", [["max_hp", "add", 1e6]]); g.hp = 1e6
	g.weapons.clear()
	for k in 5: g.step(1.0 / 60.0)
	g.terrain.pour(g.pp, 70.0, Terrain.Surf.FIRE, 30.0)
	var g0 := g.hp
	for k in 30: g.step(1.0 / 60.0)
	ok(g.hp < g0, "standing in burning oil does hurt")
	# the 3D view: arc height, the drawn progress between ticks, and the hero's own contact shadow, on Low
	Save.data.options.gfx = 1                      # the Low tier: no shadow maps
	var j := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 62})
	j.stats.set_source("t", [["max_hp", "add", 1e6]]); j.hp = 1e6
	j.weapons.clear()
	var v := WorldView3D.new()
	add_child(v)
	v.bind(j)
	for k in 3: j.step(1.0 / 60.0)
	v._process(1.0 / 60.0)
	var blob_ground: float = v._hero_blob.transform.basis.x.x
	ok(Quality.tier() == 0 and v._hero_blob.visible and v._hero_blob.transform.origin.x == v.hero_p.x and v._hero_blob.transform.origin.y == v.hero_p.y,
		"on Low the hero has a contact shadow under it")
	j.in_jump = true
	j.in_move = Vector2.RIGHT
	j.step(1.0 / 60.0)                             # take-off tick
	var ticks := 0
	while j.jump_t > World.JUMP_TIME * 0.5 and ticks < 120:
		j.step(1.0 / 60.0)
		ticks += 1
	v.alpha = 0.5
	v._process(1.0 / 60.0)
	var jp := v._hero_jp
	var expect := maxf(lerpf(v.ground_y(j.jump_from), v.ground_y(j.jump_to), jp) + 4.0 * jp * (1.0 - jp) * WorldView3D.JUMP_ARC, v.ground_y(v.hero_p) + 2.0)
	ok(jp > 0.4 and jp < 0.6 and absf(v.hero_y - expect) < 0.01, "mid-jump the hero is drawn on the arc (progress %.2f, %.1f above the ground)" % [jp, v.hero_y - v.ground_y(v.hero_p)])
	ok(v.hero_y - v.ground_y(v.hero_p) > 50.0, "about 58 units up at the apex")
	ok(v._hero_blob.transform.basis.x.x < blob_ground * 0.8, "and its shadow shrinks while it is up (radius %.1f -> %.1f)" % [blob_ground, v._hero_blob.transform.basis.x.x])
	var t0 := j.jump_t
	v.alpha = 0.0
	v._process(1.0 / 60.0)
	var jp0 := v._hero_jp
	v.alpha = 1.0
	v._process(1.0 / 60.0)
	ok(v._hero_jp > jp0 and absf((v._hero_jp - jp0) - FixedStep.STEP / World.JUMP_TIME) < 0.001, "between ticks the arc moves smoothly (one tick = %.3f of the jump)" % (FixedStep.STEP / World.JUMP_TIME))
	Save.data.options.gfx = 0
	v.queue_free()

func _look_tests() -> void:
	print("== look: resolution, ground, light, draping")
	# 3D resolution: phones by tier, FXAA only at 0.9 and up, the dynamic factor's floor
	var M: Script = load("res://scripts/main.gd")
	ok(M.auto_render_scale(0, true) == 0.75 and M.auto_render_scale(1, true) == 1.0 and M.auto_render_scale(2, true) == 1.0,
		"phones render 3D at 0.75 on Low and natively on Medium and High")
	ok(M.auto_render_scale(0, false) == 1.0 and M.auto_render_scale(2, false) == 1.0, "desktops native on every tier")
	ok(M.fxaa_allowed(1.0) and M.fxaa_allowed(0.9) and not M.fxaa_allowed(0.85) and not M.fxaa_allowed(0.75),
		"FXAA runs at a 3D scale of 0.9 or more only (a Medium phone loses it when the dynamic factor drops)")
	var d := 1.0
	for k in 20: d = M.dyn_down(d, 1.0, 1.0 / 60.0)
	ok(is_equal_approx(d, 0.85) and is_equal_approx(M.dyn_down(1.0, 0.025, 1.0 / 60.0), 0.92),
		"the dynamic factor steps down 0.08 (0.15 when twice over budget) and stops at 0.85 (%.2f)" % d)
	# the ground grid and texture detail per tier
	var qs := []
	var d2 := []
	for g in [1, 2, 3]:
		Save.data.options.gfx = g
		qs.append(Quality.ground_q())
		var gm := ShaderMaterial.new()
		WorldView3D.apply_ground(gm, 0)
		d2.append(gm.get_shader_parameter("detail2"))
	Save.data.options.gfx = 0
	ok(qs == [16.0, 12.0, 10.0], "ground grid spacing Low / Medium / High: %s" % str(qs))
	ok(d2 == [false, true, true], "the second texture scale (detail2) on Medium and High: %s" % str(d2))
	# the run's view: sky ambient, glow, lights, shadows, ground tiles, decals, marks, fog, water
	var w := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 64})
	w.stats.set_source("t", [["max_hp", "add", 1e6]]); w.hp = 1e6
	w.weapons.clear()
	var v := WorldView3D.new()
	add_child(v)
	v.bind(w)
	for k in 3: w.step(1.0 / 60.0)
	v._process(1.0 / 60.0)
	ok(v.env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY and v.sky_mat.sky_top_color == WorldView3D.STAGE_LOOK[0].sky
		and v.sky_mat.ground_bottom_color == WorldView3D.STAGE_LOOK[0].gnd, "ambient light comes from the act's sky")
	var cool := true
	for lk in WorldView3D.STAGE_LOOK:
		var sk: Color = lk.sky
		var gn: Color = lk.gnd
		cool = cool and sk.b > sk.r and gn.r > gn.b and gn.get_luminance() < sk.get_luminance() * 0.5
	ok(cool, "every act: a cool sky over a dark, warm ground")
	ok(v.env.glow_blend_mode == Environment.GLOW_BLEND_MODE_SCREEN and v.env.glow_bloom == 0.0 and is_equal_approx(v.env.glow_hdr_threshold, 1.25)
		and is_equal_approx(v.env.glow_intensity, 0.45) and is_equal_approx(v.env.glow_strength, 0.85), "glow: screen blend, no bloom, threshold 1.25, intensity 0.45, strength 0.85")
	for k in 400: v._lighting(1.0 / 60.0)
	var fl: float = v.torch.light_energy / (1.6 * WorldView3D.LIGHT_GAIN)
	ok(w.gloom() == 0.0 and absf(v.sun.light_energy - 1.2) < 0.01 and fl > 0.8 and fl < 1.2 and v.torch.omni_range == 360.0
		and is_equal_approx(v.key_light.light_energy, 0.9 * WorldView3D.LIGHT_GAIN),
		"lights: sun 1.2, torch 1.6 x gain (flicker %.2f) over 360 units, key 0.9 x gain" % fl)
	v._camera(1.0 / 60.0)
	ok(is_equal_approx(v.sun.directional_shadow_max_distance, 720.0 * v.view_scale), "sun shadows reach 720 at the landscape camera (%.0f)" % v.sun.directional_shadow_max_distance)
	var casts := 0
	var span := 0.0
	for c in v.ground.get_children():
		if c.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: casts += 1
		span = maxf(span, absf(c.position.x) * 2.0 + (c.mesh as PlaneMesh).size.x)
	ok(casts == 0 and v.ground.get_child_count() == WorldView3D.GROUND_TILES * WorldView3D.GROUND_TILES, "ground tiles receive shadows but cast none")
	ok(absf(span - WorldView3D.GROUND_SIZE) <= WorldView3D.GROUND_TILES * v.GROUND_Q, "the ground spans %.0f (GROUND_SIZE 2200)" % span)
	var dp := v.fx.decals[0].mesh as PlaneMesh
	ok(dp.subdivide_width == 8 and dp.subdivide_depth == 8 and v.fx.marks_mm.multimesh.mesh == dp, "decals and marks: 9 x 9 quads to drape over the terrain")
	# a mark on a slope sits at the ground under its centre + 0.4
	var best := w.pp
	var bh := -1e9
	for k in 64:
		var q: Vector2 = w.pp + Vector2.from_angle(TAU * k / 64.0) * (80.0 + 4.0 * k)
		if v.ground_y(q) > bh: bh = v.ground_y(q); best = q
	v.fx._marks.clear()
	v.fx._mark(best, 40.0, 1)
	v._process(1.0 / 60.0)
	var mx := FX3D.mark_xform(v.fx._marks[0], v.ground_y(best))
	ok(v.fx.marks_mm.multimesh.visible_instance_count == 1 and absf(mx.origin.y - (v.ground_y(best) + 0.4)) < 0.001 and is_equal_approx(mx.basis.x.length(), 40.0),
		"a scorch mark on a slope lies at the ground under its centre + 0.4 (%.1f on ground %.1f)" % [mx.origin.y, v.ground_y(best)])
	var o1 := v.fx._make_obj("chest", Color(0.9, 0.7, 0.2))
	var o2 := v.fx._make_obj("shrine", Color(0.9, 0.7, 0.2))
	var m1 = (o1.get_child(0) as MeshInstance3D).material_override
	var m2 = (o2.get_child(0) as MeshInstance3D).material_override
	ok(m1 is ShaderMaterial and m1.shader.resource_path == "res://shaders/3d/prop.gdshader" and m1 == m2, "event props are lit by prop.gdshader, one material per colour")
	o1.queue_free(); o2.queue_free()
	var fp := v.env_fx.fog.mesh as PlaneMesh
	ok(fp.subdivide_width == 24 and fp.subdivide_depth == 24 and v.env_fx.fog_mat.get_shader_parameter("drape") == true and v.env_fx.fog.position.y == 0.0,
		"the ground fog is a 25 x 25 grid draped onto the terrain in its shader")
	# Bleed sheds small dark drops that fall from the body (Burn's embers pop upward): not its glow's colour alone
	var bi := w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(60, 0))
	if bi >= 0: w.sw.bleed[bi] = 1.0
	var s0: int = v.fx.s_n
	for k in 40:
		v.env_fx._frame += 1
		v.env_fx._status_fx()
	var drops := 0
	for k in range(s0, v.fx.s_n):
		if v.fx.s_vel[k].y < -50.0: drops += 1
	ok(bi >= 0 and drops > 0, "a bleeding foe sheds drops that fall (%d in 40 frames), not only a red glow" % drops)
	if bi >= 0: w.sw.bleed[bi] = 0.0
	v._features()
	var wet: bool = v.water.visible
	w.terrain.liquid = "none"
	v.bind(w)
	v._process(1.0 / 60.0)
	ok(wet and not v.water.visible, "water drawn on a wet act, hidden on an act without liquid")
	v.queue_free()
	# the title stage: the run's sky ambient and glow, dimmer lights, the fog parting at the hero
	var ms := MenuStage3D.new()
	add_child(ms)
	var me: Environment = ms.cam.environment
	var push: PackedVector4Array = ms.fog_mat.get_shader_parameter("pushers")
	ok(me.ambient_light_source == Environment.AMBIENT_SOURCE_SKY and me.glow_blend_mode == Environment.GLOW_BLEND_MODE_SCREEN and me.glow_bloom == 0.0
		and is_equal_approx(me.glow_hdr_threshold, 1.25) and is_equal_approx(me.glow_intensity, 0.45), "title stage: sky ambient and the run's glow")
	ok(push.size() == 6 and push[0] == Vector4(MenuStage3D.ORIGIN.x + MenuStage3D.HERO_AT.x, MenuStage3D.ORIGIN.z + MenuStage3D.HERO_AT.y, 48.0, 14.0),
		"title stage: the fog parts around the hero")
	ok(is_equal_approx(ms.braziers[0].light_energy, 6.0) and is_equal_approx(ms.rift_light.light_energy, 5.4) and is_equal_approx(ms.key_light.light_energy, 4.2),
		"title stage: braziers 6, rift 5.4, key 4.2 (40% under 10, 9, 7)")
	ms.queue_free()
	# bosses: one compiled flash shader for all, a dimmer light
	var b1 := BossRig.new()
	var b2 := BossRig.new()
	add_child(b1); add_child(b2)
	b1.build("tyrant", Color.RED, "tyrant_4")
	b2.build("tyrant", Color.GREEN, "tyrant_4")
	ok(b1._over_flash != null and b1._over_flash != b2._over_flash and b1._over_flash.shader == b2._over_flash.shader and b1._over_flash.shader == BossRig._flash_sh,
		"bosses share one hit-flash shader, each with its own material")
	ok(is_equal_approx(b1.light.light_energy, 0.85 * WorldView3D.LIGHT_GAIN), "a boss's light starts at 0.85 x gain")
	b1.queue_free(); b2.queue_free()

func _anim_tests() -> void:
	print("== foe animation (vertex animation textures)")
	for kind in ["grunt", "runner", "brute", "spitter", "splitter", "mini", "charger", "breach", "goblin"]:
		var v := Models.foe_vat(kind)
		var good := not v.is_empty()
		if good:
			var vc: PackedFloat32Array = v.clips
			for sl in 5:
				if vc[sl * 3 + 1] < 2.0 or vc[sl * 3 + 2] <= 0.0 or vc[sl * 3] + vc[sl * 3 + 1] + 1.0 > float(v.rows): good = false
			if v.pos.get_width() != v.verts or v.pos.get_height() != v.rows: good = false
		ok(good, "%s has walk, attack, hit, death and spawn clips inside its texture" % kind)
	ok(not Models.foe_vat("grunt", 4).is_empty() and Models.foe_vat("grunt", 4) != Models.foe_vat("grunt"), "Act V's skeleton variant has its own clips")
	ok(Models.foe_vat("exile").is_empty(), "kinds without a baked file fall back to the shader animation")
	var w := _world({"mode": "campaign", "hero": 0, "seed": 61})
	for k in 20: w.step(0.05)
	var i := w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(200, 0), 0, 0, 50.0)
	ok(is_equal_approx(w.sw.born[i], w.t), "a foe remembers when it spawned")
	w.sw.take(i, 1.0)
	ok(is_equal_approx(w.sw.hit_at[i], w.t), "a hit starts a flinch")
	var u := w.sw.uid[i]
	w.step(0.05)
	w.sw.take(w.sw.index_of(u), 1.0)
	ok(w.sw.hit_at[w.sw.index_of(u)] < w.t, "but not again within 0.7 s")
	var j := w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(6, 0), 0, 0, 50.0)
	var uj := w.sw.uid[j]
	w.inv_t = 0.0
	w.grid.build(w.sw)
	w._contact()
	ok(is_equal_approx(w.sw.atk_t[w.sw.index_of(uj)], w.t), "touching the hero plays the attack")
	w.dispose()

## 0.9.9: the hero's locomotion rate has no cliff and a standing cast stops when the hero moves; bosses play
## idle and die; models with the albedo map on a later surface count as PBR; solid props (PropLayout) block
## walking (bodies slide round them), a jump clears the low ones and never lands inside any, and every
## graphics tier lays out the same solids.
func _remediation_tests() -> void:
	print("== 0.9.9 remediation")
	var hr := HeroRig.new()
	var worst := 0.0
	var prev := hr.loco_rate(0.0)
	for sp in range(2, 202, 2):
		var r := hr.loco_rate(float(sp))
		worst = maxf(worst, absf(r - prev))
		prev = r
	ok(worst < 0.05, "the locomotion rate has no cliff from 0 to 200 units/s (largest step %.3f)" % worst)
	ok(is_equal_approx(hr.loco_rate(100.0), 1.0) and is_equal_approx(hr.loco_rate(155.0), 1.0), "and plays at the clips' own rate from walk to run speed")
	hr.free()
	var h := HeroRig.new()
	add_child(h)
	h.build("warden", Color.WHITE)
	ok(h.tree != null, "the Warden's model builds its animation tree")
	if h.tree != null:
		var dt := 1.0 / 60.0
		var st := {"pos": Vector2.ZERO, "face": Vector2.RIGHT, "cast_dir": Vector2.RIGHT, "cast_age": 9.0, "mv": 0.0, "vel": 0.0,
			"roll": -1.0, "hit": 0.0, "dead": false, "t": 0.0, "ph": 0.0, "jump": -1.0}
		for k in 10:
			h.animate(st, dt); h.tree.advance(dt)
		st.cast_age = 0.0
		h.animate(st, dt); h.tree.advance(dt)
		var full_on := bool(h.tree.get("parameters/cast_full/active"))
		st.mv = 1.0
		st.vel = 150.0
		for k in 24:
			st.cast_age = float(st.cast_age) + dt
			h.animate(st, dt); h.tree.advance(dt)
		var full_after := bool(h.tree.get("parameters/cast_full/active"))
		var up_after := bool(h.tree.get("parameters/cast_up/active"))
		ok(full_on and not full_after and not up_after, "a standing cast plays full-body and stops once the hero moves, with no upper-body replay (%s -> %s, upper %s)" % [full_on, full_after, up_after])
	h.queue_free()
	var b := BossRig.new()
	add_child(b)
	b.build("tyrant", Color.RED, "tyrant")
	ok(b.anim != null and b.anim.has_animation("idle") and b.anim.has_animation("die"), "the tyrant model has idle and die clips")
	if b.anim != null:
		var bs := {"pos": Vector2(500, 500), "face": Vector2.RIGHT, "hp_frac": 1.0, "flash": 0.0, "t": 0.0, "dt": 1.0 / 60.0, "attack": false, "phase": 0}
		for k in 40:
			b.animate(bs); b.anim.advance(1.0 / 60.0)
		var idle := String(b.anim.current_animation)
		for k in 40:
			bs.pos = Vector2(500.0 + 2.0 * k, 500.0)
			b.animate(bs); b.anim.advance(1.0 / 60.0)
		var walk := String(b.anim.current_animation)
		bs.dead = true
		for k in 6:
			b.animate(bs); b.anim.advance(1.0 / 60.0)
		var die := String(b.anim.current_animation)
		ok(idle == "idle", "a boss standing still plays idle (%s)" % idle)
		ok(walk == "walk", "a boss on the move plays walk (%s)" % walk)
		ok(die == "die" and b.anim.get_animation("die").loop_mode == Animation.LOOP_NONE and b.death_time() > 0.5, "a fallen boss plays die once (%s, %.2f s)" % [die, b.death_time()])
	b.queue_free()
	var am := ArrayMesh.new()
	for sf in 2:
		var stl := SurfaceTool.new()
		stl.begin(Mesh.PRIMITIVE_TRIANGLES)
		stl.add_vertex(Vector3.ZERO); stl.add_vertex(Vector3.RIGHT); stl.add_vertex(Vector3.UP)
		stl.commit(am)
	var tm := StandardMaterial3D.new()
	tm.albedo_texture = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGB8))
	am.surface_set_material(0, StandardMaterial3D.new())
	am.surface_set_material(1, tm)
	ok(Models.has_pbr(am), "a mesh with the albedo map on its second surface counts as PBR")
	# collision against placed props (test circles [x, y, r, low] on the flat ground round the start)
	var w := _world({"mode": "campaign", "hero": 0, "stage": 0, "seed": 5})
	var t := w.terrain
	var br := World.HERO_R
	var wall := PackedFloat32Array([0.0, 120.0, 14.0, 0.0])
	for wx in [-36.0, -18.0, 0.0, 18.0, 36.0]:
		wall.append_array(PackedFloat32Array([wx, -100.0, 18.0, 1.0]))
	t.set_test_props(wall)
	var p := Vector2(4.0, 40.0)
	var into := false
	for k in 120:
		p = t.move(p, p + Vector2(0.0, 3.0), br)
		if p.distance_to(Vector2(0.0, 120.0)) < 14.0 + br - 0.01: into = true
	ok(not into and p.y > 120.0 + 14.0, "walking into a trunk slides round it, never through (ends at %s)" % p)
	p = Vector2(20.0, -40.0)
	into = false
	var step := Vector2(0.5, -1.0).normalized() * 3.0                 # 27 degrees off straight on
	for k in 160:
		p = t.move(p, p + step, br)
		for cx in [-36.0, -18.0, 0.0, 18.0, 36.0]:
			if p.distance_to(Vector2(cx, -100.0)) < 18.0 + br - 0.01: into = true
	ok(not into and p.y < -100.0 - 18.0, "walking into a wall at an angle slides along it and round its end (ends at %s)" % p)
	p = Vector2(10.0, -40.0)
	into = false
	for k in 120:
		p = t.move(p, p + Vector2(0.0, -3.0), br)
		for cx in [-36.0, -18.0, 0.0, 18.0, 36.0]:
			if p.distance_to(Vector2(cx, -100.0)) < 18.0 + br - 0.01: into = true
	ok(not into and p.y > -100.0, "walking straight at a wall stops at its face, never through (ends at %s)" % p)
	var land := w.jump_landing(Vector2(0.0, -20.0), Vector2(0.0, -1.0))
	ok(land.y < -100.0 - 18.0 - br and t.props_clear(land, br), "a jump vaults the low wall and lands past it (%s)" % land)
	var land2 := w.jump_landing(Vector2(0.0, 0.0), Vector2(0.0, 1.0))
	ok(land2.y > 0.0 and land2.y <= 120.0 - 14.0 - br and t.props_clear(land2, br), "a jump at a trunk comes down short of it (%s)" % land2)
	t.set_test_props(PackedFloat32Array([0.0, 140.0, 18.0, 1.0]))
	var land3 := w.jump_landing(Vector2(0.0, -60.0), Vector2(0.0, 1.0))
	ok(t.props_clear(land3, br) and land3.y > 140.0, "a jump whose landing falls on a boulder lands past it (%s)" % land3)
	w.dispose()
	# the real layout: shapes per kind, the same solids on every tier, the arch opening walkable
	var w2 := _world({"mode": "campaign", "hero": 0, "stage": 0, "seed": 5})
	var shapes_ok := true
	var tiers_ok := true
	var arches := 0
	var arch_ok := true
	for cx in range(-2, 3):
		for cy in range(-2, 3):
			var c := Vector2i(cx, cy)
			var lay := PropLayout.chunk(c, 0, w2.terrain, 1.0)
			var want := 0
			var low := 0
			for it in lay.items:
				match String(it[0]):
					"tree", "tree_dead", "pillar": want += 1
					"rock": want += 1; low += 1
					"wall": want += 5; low += 5
					"arch":
						want += 2
						arches += 1
						var mid: Vector2 = it[1]
						if not w2.terrain.props_clear(mid, br): arch_ok = false
			var sol: PackedFloat32Array = lay.solids
			var nlow := 0
			for j in range(0, sol.size(), 4):
				if sol[j + 3] > 0.5: nlow += 1
			if sol.size() / 4 != want or nlow != low: shapes_ok = false
			if PropLayout.chunk(c, 0, w2.terrain, 0.7).solids != sol or PropLayout.chunk(c, 0, w2.terrain, 1.3).solids != sol: tiers_ok = false
	ok(shapes_ok, "trunks, pillars and boulders block as one circle, walls as five overlapping ones, arches as two posts; boulders and walls are low")
	ok(tiers_ok, "every graphics tier lays out the same solid props (25 chunks)")
	ok(arches > 0 and arch_ok, "the hero fits through an arch's opening (%d arches)" % arches)
	w2.dispose()

## The 3D view places foes, effects, smoke and lights at ground_y() + their own height on the CPU (the
## instanced shaders do no terrain lookup). Checks that ground_y() is the simulation's height on hilly
## ground and that what the view writes for foes, shots, crystals, debris, sparks and lights sits on it.
## 0.10.0: the voice layer. data/voice_manifest.json holds every line once. VoiceBank plays a line's .ogg when
## the file exists, timed (subtitle, ducking, the next intro beat) to its real length, and otherwise a chime of
## the speaker's own for the manifest's estimate; priorities, cooldowns, the voice buses, the intro screen and
## the run's voice cues are checked here, all on a stepped clock.
func _voice_bank() -> VoiceBank:
	var vb := VoiceBank.new()
	vb.manual_clock = true
	add_child(vb)
	return vb

func _voice_tests() -> void:
	print("== 0.10.0 voice")
	var vb := _voice_bank()
	ok(vb.errors.is_empty(), "the voice manifest loads with 0 errors%s" % ("" if vb.errors.is_empty() else ": " + "; ".join(vb.errors)))
	ok(vb.entries.size() == 61, "it holds 61 lines (%d)" % vb.entries.size())
	var hero_cues := {"intro": 1, "cast": 3, "ult": 2, "kill_streak": 2, "low_hp": 2, "boss_spawn": 1, "death": 1}
	var miss: Array = []
	for h in ["warden", "spark", "ember", "storm"]:
		for c in hero_cues:
			if vb.variants(h, c) != int(hero_cues[c]): miss.append("%s/%s" % [h, c])
	if vb.variants("narrator", "intro") != 4: miss.append("narrator/intro")
	for k in 5:
		if vb.variants("narrator", "act_%d" % k) != 1: miss.append("narrator/act_%d" % k)
	for b in ["tyrant", "herald"]:
		for c in ["spawn", "die"]:
			if vb.variants(b, c) != 1: miss.append("%s/%s" % [b, c])
	ok(miss.is_empty(), "each exile resolves its 7 cues (12 lines), the narrator 4 intro beats and 5 act openings, both bosses spawn and die%s" % ("" if miss.is_empty() else ": missing " + str(miss)))
	var rules := {"cast": [0, 60.0], "kill_streak": [1, 30.0], "low_hp": [2, 15.0], "ult": [2, 4.0], "boss_spawn": [3, 0.0], "death": [3, 0.0], "spawn": [3, 0.0], "die": [3, 0.0], "intro": [3, 0.0]}
	var off: Array = []
	for id in vb.entries:
		var e: Dictionary = vb.entries[id]
		var cue := String(e.cue)
		var want: Array = rules.get(cue, [3, 0.0]) if not cue.begins_with("act_") else [3, 0.0]
		if int(e.priority) != int(want[0]) or not is_equal_approx(float(e.cooldown_s), float(want[1])): off.append(id)
		if String(e.file) != "res://audio/voices/%s/%s_%d.ogg" % [e.speaker, cue, int(e.variant)] or String(id) != "%s_%s_%d" % [e.speaker, cue, int(e.variant)]: off.append(id + " (path)")
	ok(off.is_empty(), "priorities, cooldowns, ids and .ogg paths follow the cue table%s" % ("" if off.is_empty() else ": " + str(off)))
	# no .ogg (the line pointed at a missing file, so this holds once the real pack is in): the speaker's chime,
	# held for the manifest's estimate
	var e0: Dictionary = vb.entries["warden_cast_0"]
	e0.file = "res://tests/fixtures/no_such_line.ogg"
	var r := vb.say("warden", "cast", 0)
	ok(bool(r.played) and not bool(r.using_pack) and is_equal_approx(float(r.duration), float(e0.duration_fallback_s)) and String(r.text) == String(e0.text) and String(r.speaker) == "warden",
		"with no .ogg a line plays the speaker's chime for the manifest's estimate (%.1f s) and returns its text" % float(r.get("duration", 0.0)))
	var ap := vb.active_player()
	ok(ap != null and ap.stream is AudioStreamWAV and ap.bus == &"VoiceHero", "the chime is a generated AudioStreamWAV on the VoiceHero bus")
	var sigs := {}
	var fresh := VoiceBank.new()
	var c_us := Time.get_ticks_usec()
	var c_len := 0.0
	for s in ["warden", "spark", "ember", "storm", "narrator", "tyrant", "herald"]:
		var ch: AudioStreamWAV = fresh.chime(s)
		if ch != null and ch.data.size() > 0:
			sigs[hash(ch.data)] = s
			c_len = maxf(c_len, ch.data.size() / 2.0 / VoiceBank.CHIME_RATE)
	var c_ms := (Time.get_ticks_usec() - c_us) / 1000.0
	fresh.free()
	ok(sigs.size() == 7, "all 7 speakers have a chime of their own (%d distinct, the longest %.2f s)" % [sigs.size(), c_len])
	ok(c_ms < 250.0, "the 7 chimes are made in %.0f ms on this machine (one a frame at startup on a phone)" % c_ms)
	vb.queue_free()
	# priority: a higher line cuts in, an equal or lower one waits its turn
	var pb := _voice_bank()
	var a := pb.say("warden", "cast", 0)
	var b2 := pb.say("warden", "boss_spawn")
	ok(bool(a.played) and bool(b2.played) and pb.active_id() == "warden_boss_spawn_0", "a boss_spawn line (priority 3) cuts off a cast bark (priority 0)")
	var c2 := pb.say("warden", "cast", 1)
	ok(not bool(c2.played) and String(c2.reason) == "busy", "a bark is refused while a higher-priority line plays (%s)" % c2.get("reason", ""))
	pb.queue_free()
	var ub := _voice_bank()
	var u := ub.say("ember", "ult", 0)
	var c3 := ub.say("ember", "cast", 0)
	ok(bool(u.played) and not bool(c3.played) and ub.active_cue() == "ult", "a cast bark is refused while an ult line (priority 2) plays")
	ub.queue_free()
	# cooldowns: per cue, and a 2.8 s gap after any line before the next priority 0-1 bark
	var cb := _voice_bank()
	var ccd := float(cb.line("storm", "cast", 0).cooldown_s)
	var fired := 0
	var first_len := 0.0
	for k in 20:
		var rr := cb.say("storm", "cast")
		if bool(rr.played):
			fired += 1
			first_len = float(rr.duration)
		cb.step(0.3)
	ok(fired == 1, "rapid casts fire once and are held back through the %.0f s cooldown (%d fired in 6 s)" % [ccd, fired])
	cb.step(ccd - 6.0 - 0.5)
	var early := cb.say("storm", "cast")
	cb.step(maxf(ccd, first_len + VoiceBank.GLOBAL_GAP_S) - (ccd - 0.5) + 0.05)      # past the cooldown and the 2.8 s gap after the line
	var again := cb.say("storm", "cast")
	ok(not bool(early.played) and String(early.reason) == "cooldown" and bool(again.played), "still held 0.5 s before it ends (%s), and fire again once it has passed (another variant: no repeats)" % early.get("reason", ""))
	cb.queue_free()
	var gb := _voice_bank()
	var g0 := gb.say("spark", "cast", 0)
	gb.step(float(g0.duration) + 1.0)
	var g1 := gb.say("spark", "kill_streak", 0)
	gb.step(2.0)
	var g2 := gb.say("spark", "kill_streak", 0)
	ok(bool(g0.played) and not bool(g1.played) and String(g1.reason) == "gap" and bool(g2.played), "a priority 0-1 bark waits 2.8 s after the last line ends (%s)" % g1.get("reason", ""))
	gb.step(float(g2.duration) + 0.5)
	ok(bool(gb.say("spark", "low_hp", 0).played), "a low-health line (priority 2) does not wait for that gap")
	gb.queue_free()
	# drop-in: a real .ogg at the line's path replaces the chime, timed to its own length
	var db := _voice_bank()
	db.entries["warden_cast_0"].file = "res://tests/fixtures/voice_probe.ogg"
	var real := db.say("warden", "cast", 0)
	var rp := db.active_player()
	var st: AudioStream = rp.stream if rp != null else null
	ok(bool(real.played) and bool(real.using_pack) and st is AudioStreamOggVorbis and absf(float(real.duration) - st.get_length()) < 0.001 and absf(float(real.duration) - 1.25) < 0.05,
		"a dropped-in .ogg plays instead of the chime, timed to its real length (%.2f s, estimate %.1f s)" % [float(real.get("duration", 0.0)), float(db.entries["warden_cast_0"].duration_fallback_s)])
	ok(st is AudioStreamOggVorbis and not (st as AudioStreamOggVorbis).loop, "and never loops")
	db.step(1.3)
	ok(not db.is_speaking(), "the line ends when the clip does, not at the estimate")
	db.entries["warden_low_hp_0"].file = "res://tests/fixtures/no_such_line.ogg"
	var absent := db.say("warden", "low_hp", 0)
	ok(bool(absent.played) and not bool(absent.using_pack) and is_equal_approx(float(absent.duration), float(db.entries["warden_low_hp_0"].duration_fallback_s)), "a line whose .ogg is missing falls back to the chime")
	db.queue_free()
	# buses
	var bi := ["Voice", "VoiceHero", "VoiceNarrator", "VoiceBoss"].map(func(n): return AudioServer.get_bus_index(n))
	ok(not bi.has(-1), "Voice, VoiceHero, VoiceNarrator and VoiceBoss buses exist (%s)" % str(bi))
	if not bi.has(-1):
		ok(AudioServer.get_bus_send(bi[0]) == &"Master" and AudioServer.get_bus_send(bi[1]) == &"Voice" and AudioServer.get_bus_send(bi[2]) == &"Voice" and AudioServer.get_bus_send(bi[3]) == &"Voice",
			"the three voice buses feed Voice, and Voice feeds Master")
		var comp := false
		for k in AudioServer.get_bus_effect_count(bi[1]):
			if AudioServer.get_bus_effect(bi[1], k) is AudioEffectCompressor: comp = true
		var ps: AudioEffectPitchShift = null
		var rv := false
		for k in AudioServer.get_bus_effect_count(bi[3]):
			var fx := AudioServer.get_bus_effect(bi[3], k)
			if fx is AudioEffectPitchShift: ps = fx
			if fx is AudioEffectReverb: rv = true
		ok(comp and rv and ps != null and is_equal_approx(ps.pitch_scale, 0.9), "VoiceHero has a compressor; VoiceBoss a reverb and a 0.90 pitch shift")
	var rb := _voice_bank()
	rb.say("narrator", "act_0")
	var nb: StringName = rb.active_player().bus if rb.active_player() != null else &""
	rb.stop(0.0)
	rb.say("tyrant", "spawn")
	var tb: StringName = rb.active_player().bus if rb.active_player() != null else &""
	ok(nb == &"VoiceNarrator" and tb == &"VoiceBoss", "narrator lines play on VoiceNarrator, boss lines on VoiceBoss (%s, %s)" % [nb, tb])
	rb.queue_free()
	# ducking: Music -6 dB and SFX -3 dB over 0.12 s while a voice plays, back over 0.25 s when it ends
	var mi := AudioServer.get_bus_index("Music")
	var si := AudioServer.get_bus_index("SFX")
	var m0 := AudioServer.get_bus_volume_db(mi)
	var s0 := AudioServer.get_bus_volume_db(si)
	var kb := _voice_bank()
	var kl := kb.say("spark", "ult", 0)
	kb.step(0.06)
	var m_half := AudioServer.get_bus_volume_db(mi)
	kb.step(0.07)
	var m_d := AudioServer.get_bus_volume_db(mi)
	var s_d := AudioServer.get_bus_volume_db(si)
	ok(m_half < m0 - 1.0 and m_half > m0 - 5.0 and is_equal_approx(m_d, m0 - 6.0) and is_equal_approx(s_d, s0 - 3.0),
		"while a voice plays, Music ducks 6 dB and SFX 3 dB, smoothly over 0.12 s (%.1f halfway; %.1f / %.1f dB)" % [m_half - m0, m_d - m0, s_d - s0])
	kb.step(float(kl.duration) - 0.13)
	kb.step(0.13)
	var m_mid := AudioServer.get_bus_volume_db(mi)
	kb.step(0.13)
	ok(not kb.is_speaking() and m_mid < m0 - 0.5 and m_mid > m0 - 5.5 and is_equal_approx(AudioServer.get_bus_volume_db(mi), m0) and is_equal_approx(AudioServer.get_bus_volume_db(si), s0),
		"and both buses return exactly to their levels over 0.25 s once it ends (%.1f dB halfway)" % (m_mid - m0))
	kb.queue_free()
	# Options > Voice volume drives the Voice bus
	var vi := AudioServer.get_bus_index("Voice")
	var vv0 = Save.opt("voice_volume")
	Save.set_opt("voice_volume", 0.5)
	var half_db := AudioServer.get_bus_volume_db(vi) if vi >= 0 else 99.0
	Save.set_opt("voice_volume", 0.0)
	var muted := vi >= 0 and AudioServer.is_bus_mute(vi)
	Save.set_opt("voice_volume", 1.0 if vv0 == null else vv0)
	ok(vv0 != null and absf(half_db - linear_to_db(0.5)) < 0.01 and muted and vi >= 0 and not AudioServer.is_bus_mute(vi), "Options > Voice volume sets the Voice bus (50%% = %.1f dB; 0 mutes it)" % half_db)
	# subtitles: up for max(2.0, duration + 0.35) s
	ok(is_equal_approx(VoiceBank.subtitle_seconds(1.0), 1.35) and is_equal_approx(VoiceBank.subtitle_seconds(4.0), 4.35), "a subtitle stays up for its line's length + 0.35 s")
	var sb := _voice_bank()
	var subs := Subtitles.new()
	subs.manual_clock = true
	add_child(subs)
	subs.bind(sb)
	var sl := sb.say("warden", "boss_spawn")
	# held for its clip (+ 0.35 s) and never less than reading it at 15 characters a second (+ 0.8 s)
	var hold := maxf(VoiceBank.subtitle_seconds(float(sl.duration)), VoiceBank.read_seconds(String(sl.text)))
	subs.step(hold - 0.05)
	var shown := subs.is_showing() and subs.shown_text() == String(sl.text)
	subs.step(0.1)
	ok(shown and not subs.is_showing(), "the subtitle banner shows the line and clears after %.2f s" % hold)
	# every voice line and every written Rift Echo line is up long enough to read at 15 characters a second
	var fast: Array = []
	for id in sb.entries:
		var e: Dictionary = sb.entries[id]
		var up := maxf(VoiceBank.subtitle_seconds(sb.duration_of(String(e.speaker), String(e.cue), int(e.variant))), VoiceBank.read_seconds(String(e.text)))
		if String(e.text).length() / up > VoiceBank.READ_CPS + 0.01: fast.append(id)
	var frag: String = Story.echo(0, 0).text
	subs.exchange([["Narrator", UIKit.TEXT, frag, 2.8]])
	subs.step(VoiceBank.read_seconds(frag) - 0.05)
	var frag_up := subs.shown_text() == frag
	ok(fast.is_empty() and frag_up and VoiceBank.read_seconds(frag) > 2.8, "every subtitle reads at 15 characters a second or slower, a Rift Echo's fragment too (%.1f s for %d characters, was 2.8 s)%s" % [VoiceBank.read_seconds(frag), frag.length(), "" if fast.is_empty() else ": " + str(fast.slice(0, 4))])
	subs.queue_free()
	sb.queue_free()
	# the stream cache keeps at most 16 voice clips in memory
	var lb := _voice_bank()
	for k in 17: lb.cache_put("res://fake/%d.ogg" % k, AudioStreamWAV.new())
	ok(lb.cache_size() == VoiceBank.LRU_MAX and not lb.cache_has("res://fake/0.ogg") and lb.cache_has("res://fake/16.ogg"), "at most 16 voice streams stay in memory, the least recently used dropped first")
	lb.cache_get("res://fake/1.ogg")
	lb.cache_put("res://fake/17.ogg", AudioStreamWAV.new())
	ok(lb.cache_has("res://fake/1.ogg") and not lb.cache_has("res://fake/2.ogg"), "a stream just played is kept over an older one")
	lb.queue_free()
	# hero select: a new exile's intro replaces the last one's at once
	var hb := _voice_bank()
	var p1 := hb.preview_hero("warden")
	hb.step(0.5)
	var p2 := hb.preview_hero("ember")
	ok(bool(p1.played) and bool(p2.played) and hb.active_id() == "ember_intro_0", "picking another exile stops the last intro and plays the new one's (%s)" % hb.active_id())
	hb.queue_free()
	# the cold open: four narrator beats, each held for its line + 0.5 s; a tap moves on, Skip ends it
	var ib := _voice_bank()
	var intro := IntroScreen.new()
	intro.bank = ib
	intro.manual_clock = true
	add_child(intro)
	var b0 := ib.active_id()
	var d0 := ib.remaining()                         # the clip's length once the pack is in, the estimate until then
	var adv := func(x: float) -> void:
		ib.step(x)
		intro.step(x)
	adv.call(d0 + IntroScreen.GAP_S - 0.05)
	var still0 := intro.beat == 0
	adv.call(0.1)
	ok(IntroScreen.GAP_S == 0.5 and b0 == "narrator_intro_0" and still0 and intro.beat == 1 and ib.active_id() == "narrator_intro_1", "the intro holds each beat for its line + 0.5 s, then plays the next")
	intro.tap()
	ok(intro.beat == 2 and ib.active_id() == "narrator_intro_2" and intro.shown_text() == String(ib.entries["narrator_intro_2"].text), "a tap moves to the next beat at once, cutting the narrator off; the text is the manifest's")
	intro.skip()
	ok(intro.done and not ib.is_speaking(), "Skip ends the intro and stops the narrator")
	intro.queue_free()
	ib.queue_free()
	# in a run: the act opening, a boss and the exile's reply, the ultimate, low life, a streak, a cast, death
	var vw := World.new()
	vw.setup({"mode": "campaign", "stage": 1, "hero": 2, "seed": 3, "headless": true, "season": ""})
	var dbk := _voice_bank()
	var dir := VoiceDirector.new()
	dir.bank = dbk
	dir.manual_clock = true
	dir.cast_chance = 1.0
	dir.cast_min_foes = 0
	add_child(dir)
	dir.bind(vw)
	var go := func(x: float) -> void:
		dbk.step(x)
		dir.step(x)
	ok(dbk.active_id() == "narrator_act_1_0", "a campaign run opens with the narrator's line for its act (%s)" % dbk.active_id())
	go.call(dbk.remaining() + 0.01)
	vw.moment.emit("boss_spawn", {"boss": "tyrant", "name": "Cindermaw"})
	var boss_line := dbk.active_id()
	go.call(dbk.remaining() + VoiceDirector.REPLY_GAP_S + 0.01)
	ok(boss_line == "tyrant_spawn_0" and dbk.active_id() == "ember_boss_spawn_0", "a boss arrives with its spawn line, then the exile replies (%s, %s)" % [boss_line, dbk.active_id()])
	go.call(dbk.remaining() + 0.01)
	vw.moment.emit("ult", {})
	ok(dbk.active_speaker() == "ember" and dbk.active_cue() == "ult", "the ultimate plays an ult line")
	go.call(dbk.remaining() + 3.0)
	vw.hp = vw.max_hp * 0.2
	go.call(0.1)
	ok(dbk.active_cue() == "low_hp", "dropping under 30%% life plays a low-health line (%s)" % dbk.active_cue())
	go.call(dbk.remaining() + 3.0)
	vw.combo = 30
	go.call(0.1)
	ok(dbk.active_cue() == "kill_streak", "a 25-kill streak plays a kill-streak line (%s)" % dbk.active_cue())
	go.call(dbk.remaining() + 3.0)
	vw.cast_t = vw.t + 1.0
	go.call(0.1)
	ok(dbk.active_cue() == "cast", "a weapon cast in a fight can bark (%s)" % dbk.active_cue())
	go.call(dbk.remaining() + 0.5)
	vw.moment.emit("boss_die", {"boss": "herald"})
	ok(dbk.active_id() == "herald_die_0", "a boss's fall plays its die line")
	go.call(dbk.remaining() + 0.5)
	vw.ended.emit(false)
	ok(dbk.active_speaker() == "ember" and dbk.active_cue() == "death", "falling plays the exile's death line")
	dir.unbind()
	dir.queue_free()
	dbk.queue_free()
	vw.dispose()
	# the World raises the moments the director listens for
	var mw := World.new()
	mw.setup({"mode": "campaign", "stage": 2, "hero": 0, "seed": 5, "headless": true, "season": ""})
	var seen: Array = []
	mw.moment.connect(func(k: String, info: Dictionary) -> void: seen.append([k, String(info.get("boss", "")), String(info.get("name", ""))]))
	mw.ult = 100.0
	mw.use_ult()
	mw.bosses.spawn_stage_boss(false)
	var bix := -1
	for i in mw.sw.n:
		if (mw.sw.flags[i] & Swarm.F_BOSS) != 0: bix = i
	if bix >= 0: mw.bosses.on_kill(bix, mw.sw.pos[bix])
	mw.bosses._do_spawn_herald()
	var pale := String(Content.STAGES[2].boss)
	ok(seen.has(["ult", "", ""]) and seen.has(["boss_spawn", "tyrant", pale]) and seen.has(["boss_die", "tyrant", pale]) and seen.has(["boss_spawn", "herald", "The Shard Herald"]),
		"the World raises ult, boss_spawn and boss_die moments with the boss's voice and name (%s)" % str(seen))
	mw.dispose()
	# the game itself: a first launch opens on the intro over the menu; picking an exile plays their intro line
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	Diag.crashed_last = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	var intro_up: bool = mn.get("intro") != null and int(mn.intro.beat) == 0 and VoiceBank.current != null and VoiceBank.current.active_id() == "narrator_intro_0"
	if mn.get("intro") != null: mn.intro.skip()
	var intro_gone: bool = mn.get("intro") == null and bool(sv.data.intro_seen) and mn.state == "menu"
	ok(intro_up and intro_gone, "a first launch opens on the narrated intro over the menu, and Skip leaves the menu (%s, %s)" % [intro_up, intro_gone])
	mn._on_act("hero", 3)
	var vid := VoiceBank.current.active_id() if VoiceBank.current != null else ""
	ok(vid == "storm_intro_0", "picking an exile on the title screen plays their intro line (%s)" % vid)
	mn.queue_free()
	VoiceBank.stop_all(0.0)
	sv.data = keep

## 0.10.1: the version on screen and in reports comes from one setting; "Copy report" puts the device, settings,
## last benchmark and session trails on the clipboard as text; "Copy save" / "Paste save" carry a profile across a
## reinstall (the release-key switch): one checksummed line that survives a chat app's wrapping, never carrying
## this phone's diagnostics or (from the next iteration) purchases, which only Google Play can restore.
func _ops_tests() -> void:
	print("== 0.10.1 report and save transfer")
	var ver := String(ProjectSettings.get_setting("application/config/version", ""))
	ok(ver != "" and Diag.version() == ver and RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+").search(ver) != null, "the version comes from application/config/version (%s)" % ver)
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	var bench := {"fps": 57.6, "ms": 17.4, "low1": 41.0, "foes": 400, "draws": 212, "ktris": 610, "tier": "High", "scale": 100, "res": "2340x1080",
		"device": "SM-S901B", "gpu": "Adreno (TM) 730", "renderer": "mobile"}
	sv.data.bench = bench
	var had_prev := FileAccess.file_exists(Diag.PREV)
	var prev_text := FileAccess.get_file_as_string(Diag.PREV) if had_prev else ""
	var pf := FileAccess.open(Diag.PREV, FileAccess.WRITE)
	pf.store_string("  1.00 == boot\n  2.00 start campaign\n  9.50 run t=7.0 foes=212 TEST-PREV-TAIL\n")
	pf.close()
	var rep := Diag.report_text()
	if had_prev:
		var rf := FileAccess.open(Diag.PREV, FileAccess.WRITE)
		rf.store_string(prev_text)
		rf.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Diag.PREV))
	ok(rep.begins_with("Broken Skies: Rift Survivors " + ver) and rep.contains("device:") and rep.contains("gpu:") and rep.contains("graphics:"), "Copy report opens with the version, the device, the GPU and the graphics settings")
	ok(rep.contains("58 FPS") and rep.contains("610k"), "it carries the last benchmark")
	ok(rep.contains("TEST-PREV-TAIL"), "and the previous session's trail (the crash trail, after a crash)")
	ok(rep.length() < 20000, "and stays short enough to paste into a message (%d characters)" % rep.length())
	# Copy save / Paste save
	sv.data = sv.defaults()
	sv.data.gold = 1234
	sv.data.echoes = 9
	sv.data.passives = ["start", "m1", "m3"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in 40: sv.data.stash.append(Items.make(Content.SLOTS[k % 4], k % 4, 30, rng))
	sv.data.selftest = {"results": [{"f": "base", "fps": 60}]}
	sv.data.bench = {"fps": 61.0}
	var token: String = sv.export_text()
	ok(token.begins_with("RIFTSURVIVORS-SAVE:1:") and not token.contains("\n"), "Copy save makes one line of text (%d characters with 40 items in the stash)" % token.length())
	ok(token.length() < 65536, "short enough for one chat message (under 65,536 characters)")
	sv.data = sv.defaults()
	sv.data.gold = 7
	sv.data.selftest = {"results": [{"f": "base", "fps": 33}]}
	sv.data.bench = {"fps": 33.0}
	var wrapped := ""
	for i in range(0, token.length(), 60): wrapped += token.substr(i, 60) + "\n "
	var err: String = sv.import_text(wrapped)
	ok(err == "" and int(sv.data.gold) == 1234 and sv.data.stash.size() == 40 and sv.data.passives == ["start", "m1", "m3"] and int(sv.data.echoes) == 9,
		"Paste save restores the profile, even after a chat app wraps the text (%s)" % (err if err != "" else "ok"))
	ok(is_equal_approx(float(sv.data.bench.get("fps", 0.0)), 33.0) and int(sv.data.selftest.results[0].fps) == 33, "this phone's own benchmark and self-test results stay")
	var bk := String(sv.path).get_basename() + "_before_paste.json"
	ok(FileAccess.file_exists(bk) and FileAccess.get_file_as_string(bk).contains("\"gold\":7"), "the profile it replaced is kept in %s" % bk.get_file())
	var before := JSON.stringify(sv.data)
	var at := token.length() - 10
	var flipped := token.substr(0, at) + ("A" if token[at] != "A" else "B") + token.substr(at + 1)
	var e1: String = sv.import_text(flipped)
	var e2: String = sv.import_text(token.substr(0, token.length() - 40))
	var e3: String = sv.import_text("hello there")
	ok(e1 != "" and e2 != "" and e3 != "" and JSON.stringify(sv.data) == before, "a damaged, cut-short or foreign paste is refused and changes nothing (%s | %s | %s)" % [e1, e2, e3])
	sv.data["purchases"] = {"from_google_play": true}
	var forged: String = sv.encode_save({"version": 2, "gold": 5, "purchases": {"starter_pack": true}})
	var e4: String = sv.import_text(forged)
	ok(e4 == "" and int(sv.data.gold) == 5 and sv.data.get("purchases", {}) == {"from_google_play": true}, "a pasted save never brings purchases: the phone keeps its own (%s)" % str(sv.data.get("purchases", {})))
	sv.data.erase("purchases")
	# the rename: the token is tagged RIFTSURVIVORS-SAVE, a 0.12.x SHARDFALL-SAVE token still imports, a foreign one is refused
	sv.data = sv.defaults()
	sv.data.gold = 4321
	var new_tok: String = sv.export_text()
	ok(new_tok.begins_with("RIFTSURVIVORS-SAVE:1:") and not new_tok.contains("SHARDFALL"), "Copy save is tagged RIFTSURVIVORS-SAVE")
	var old_tok: String = "SHARDFALL-SAVE" + new_tok.substr("RIFTSURVIVORS-SAVE".length())
	sv.data = sv.defaults()
	var e_old: String = sv.import_text(old_tok)
	ok(e_old == "" and int(sv.data.gold) == 4321, "a SHARDFALL-SAVE token from 0.12.x still imports (%s)" % e_old)
	var e_new: String = sv.import_text(new_tok)
	ok(e_new == "" and int(sv.data.gold) == 4321, "and the new tag imports too")
	var series_tok: String = "BROKENSKIES-SAVE" + new_tok.substr("RIFTSURVIVORS-SAVE".length())
	var e_series: String = sv.import_text(series_tok)
	ok(e_series == "That is not a Rift Survivors save." and int(sv.data.gold) == 4321, "a token from another Broken Skies game is refused (%s)" % e_series)
	var e_foreign: String = sv.import_text("OTHERGAME-SAVE" + new_tok.substr("RIFTSURVIVORS-SAVE".length()))
	ok(e_foreign == "That is not a Rift Survivors save." and int(sv.data.gold) == 4321, "a foreign token is refused with the new name and changes nothing (%s)" % e_foreign)
	sv.data.erase("purchases")
	# the buttons, and the version on the title screen
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	Diag.crashed_last = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	var on_title := _texts(mn.screens, "Label").any(func(s): return s.contains(ver))
	mn.screens._opt_tab = Screens.OPT_TABS.find("Game")
	mn.screens.show_options("menu")
	var game_tab := _texts(mn.screens, "Button")
	var opt_sub := _texts(mn.screens, "Label").any(func(s): return s.contains(ver))
	mn.screens._opt_tab = Screens.OPT_TABS.find("Diagnostics")
	mn.screens.show_options("menu")
	var diag_tab := _texts(mn.screens, "Button")
	mn.screens.show_crash(PackedStringArray(["one", "two"]))
	var crash := _texts(mn.screens, "Button")
	mn.screens.show_bench(bench)
	var bench_b := _texts(mn.screens, "Button")
	mn.screens._opt_tab = 0
	ok(on_title and opt_sub, "the title screen and the Options title show the version")
	ok(game_tab.has("Copy save") and game_tab.has("Paste save"), "Options has Copy save and Paste save")
	ok(diag_tab.has("Copy report") and crash.has("Copy report") and bench_b.has("Copy report"), "Copy report is in Options > Diagnostics, on the crash report and on the benchmark result")
	mn.queue_free()
	sv.data = keep

## 0.10.1, the S22 check: held sideways a phone's UI is 720 units tall, and a page's Back and main actions sit in
## its sheet's foot, on screen however long the page gets (the end of a run with bargains, unlocks, happenings and
## loot; a 60-line crash report; Options; the benchmark). Held upright (1080x2340, the UI scaled 1.9x as main does)
## a long title wraps instead of pushing the crash report off the screen's right edge.
func _fit_tests() -> void:
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	Diag.crashed_last = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	var win := get_window()
	var size0 := win.size                       # headless: 64x64
	win.size = Vector2i(2340, 1080)             # the S22 held sideways: a 1560x720 UI
	await get_tree().process_frame
	var vs: Vector2 = mn.screens.get_viewport_rect().size
	var w := _world({"mode": "campaign", "stage": 0, "hero": 2})
	w.bargains = ["ember_pact", "blood_price", "long_night"]
	w.new_unlocks = ["glaive", "wisp"]
	w.director.history = [[30.0, "breach"], [90.0, "goblin"], [150.0, "eclipse"], [210.0, "ritual"]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in 6: w.loot_run.append(Items.make(Content.SLOTS[k % 4], Content.Rarity.RARE + k % 2, 20, rng))
	mn.screens.show_end(w)
	var end_r := await _off_screen(mn.screens, ["Play again", "Camp", "Main menu"])
	var trail: Array = []
	for i in 60: trail.append("[%d.0] line %d of the session's trail" % [i, i])
	mn.screens.show_crash(PackedStringArray(trail))
	var crash_r := await _off_screen(mn.screens, ["Copy report", "Continue"])
	mn.screens._opt_tab = Screens.OPT_TABS.find("Game")
	mn.screens.show_options("menu")
	var opt_r := await _off_screen(mn.screens, ["Back"])
	mn.screens._opt_tab = 0
	mn.screens.show_bench({"fps": 57.6, "ms": 17.4, "low1": 41.0, "foes": 400, "draws": 212, "ktris": 610, "tier": "High", "scale": 100,
		"res": "2340x1080", "device": "SM-S901B", "gpu": "Adreno (TM) 730", "renderer": "mobile"})
	var bench_r := await _off_screen(mn.screens, ["Copy report", "Run again", "Back"])
	var srng := RandomNumberGenerator.new()
	srng.seed = 5
	for k in 8: sv.data.stash.append(Items.make(Content.SLOTS[k % 4], k % 4, 20, srng))
	var leg := -1
	var gl: Array = mn.screens._gear_list()               # the page's own order (rarest first)
	for k in gl.size():
		if String(gl[k].it.get("leg", "")) != "": leg = k
	var stash_want := ["Equip", "Salvage", "Back"] + (["Extract power"] if leg >= 0 else [])
	mn.screens._sel_item = leg if leg >= 0 else 2
	mn.screens.show_stash(false)
	var stash_r := await _off_screen(mn.screens, stash_want)
	var pause_want := ["Resume", "Build & Stats", "Gear", "Options", "Restart Run", "Main Menu"]
	mn.screens.show_pause(w)
	var pause_r := await _off_screen(mn.screens, pause_want) + _one_row(mn.screens, ["Build & Stats", "Gear", "Options"])
	mn.screens._sel_passive = "a6"
	mn.screens.show_web()
	var web_want := ["Not yet reachable", "Reset web  (refund all)", "Back"]      # a6 from a fresh profile: not reachable yet
	var web_r := await _off_screen(mn.screens, web_want) + _graph_shown(mn.screens)
	# with Echoes to spend the web opens on a node within reach (it opened on the taken start node: Take disabled), and
	# lists the nodes within reach as tiles at least MIN_TOUCH (40 dp) a side: the graph's nodes are 9.5-14 dp targets;
	# at an S22's own x1.125 the whole graph stays on screen (at the old 300 floor its bottom arm sat under the foot)
	sv.data.echoes = 3
	mn.screens._sel_passive = "start"
	mn.screens.show_web()
	await get_tree().create_timer(0.35).timeout          # the sheet's settle, as _off_screen waits
	var tk := _btn(mn.screens, "Take  \u00b7  1 Echo")
	var tk_ok: bool = tk != null and not tk.disabled           # read now: the page is rebuilt below
	var rtiles: Array = []
	for b in mn.screens.find_children("*", "Button", true, false):
		if _live(b) and b.has_meta("passive"): rtiles.append(b)
	var rsmall := rtiles.filter(func(b): return (b as Control).size.y < UIKit.MIN_TOUCH or (b as Control).size.x < UIKit.MIN_TOUCH)
	var pre := String(mn.screens._sel_passive)
	sv.data.options.ui_scale = main_script().phone_ui_scale(Vector2(2340, 1080), 422.0)
	mn._ui_scale()
	await get_tree().process_frame
	mn.screens.show_web()
	var g22 := await _off_screen(mn.screens, ["Take  \u00b7  1 Echo", "Back"]) + _graph_shown(mn.screens)
	sv.data.options.ui_scale = 1.0
	mn._ui_scale()
	await get_tree().process_frame
	sv.data.echoes = 0
	mn.screens._sel_passive = "a6"
	ok(tk_ok and Content.passive_can_take(pre, ["start"]) and rtiles.size() == 4 and rsmall.is_empty() and g22 == "",
		"with Echoes to spend the Shard Web opens on a node within reach (%s), lists the %d nodes within reach as tiles of 63 units or more, and at an S22's x1.125 keeps its whole graph on screen (Take %s, small %d)%s" % [pre, rtiles.size(), "on" if tk_ok else "missing or off", rsmall.size(), g22])
	ok(vs.y == 720.0 and end_r == "", "held sideways (%dx%d UI), the end of a long run keeps Play again, Camp and Main menu on screen%s" % [vs.x, vs.y, end_r])
	ok(crash_r == "" and opt_r == "" and bench_r == "", "and so do the crash report's Copy report and Continue, Options' Back and the benchmark's buttons%s%s%s" % [crash_r, opt_r, bench_r])
	ok(stash_r == "", "the stash keeps the selected item's %s on screen with Back%s" % [" / ".join(stash_want.slice(0, stash_want.size())), stash_r])
	ok(pause_r == "" and web_r == "", "the pause menu: Build & Stats, Gear and Options on one row, every button on screen; the Shard Web's whole graph, Take, Reset and Back on screen%s%s" % [pause_r, web_r])
	# held upright: the S22's 1080x2340, which main._ui_scale answers by scaling the UI up 1.9x
	win.size = Vector2i(1080, 2340)
	await get_tree().process_frame
	var pv: Vector2 = mn.screens.get_viewport_rect().size
	mn.screens.show_crash(PackedStringArray(trail.slice(0, 8)))
	var up_r := await _off_screen(mn.screens, ["Copy report", "Continue"])
	var title_lines := 0
	for l in mn.screens.find_children("*", "Label", true, false):
		if String(l.text) == "THE LAST SESSION ENDED UNEXPECTEDLY": title_lines = (l as Label).get_line_count()
	mn.screens.show_stash(false)
	up_r += await _off_screen(mn.screens, stash_want)
	mn.screens.show_pause(w)
	up_r += await _off_screen(mn.screens, pause_want) + _one_row(mn.screens, ["Build & Stats", "Gear", "Options"])
	mn.screens.show_web()
	up_r += await _off_screen(mn.screens, web_want) + _graph_shown(mn.screens)
	win.size = size0
	await get_tree().process_frame
	ok(pv.x < 700.0 and up_r == "" and title_lines >= 2, "held upright (%dx%d UI), the crash report's title wraps (%d lines) and its buttons, the stash's, the pause menu's and the Shard Web's stay on screen%s" % [pv.x, pv.y, title_lines, up_r])
	# the Shard Web's names: none on another, all inside the view, at the sizes its page gives it
	var wv := Screens.WebView.new()
	var web_bad: Array = []
	var named := 0
	for sz in [Vector2(560, 420), Vector2(600, 420), Vector2(660, Screens.WEB_MIN_H), Vector2(700, 310), Vector2(830, 310), Vector2(830, 390), Vector2(1000, 480)]:
		wv.size = sz
		var lay: Dictionary = wv.label_layout()
		named = lay.size()
		var ids: Array = lay.keys()
		for i in ids.size():
			var a: Rect2 = lay[ids[i]]
			if not Rect2(Vector2.ZERO, sz).encloses(a): web_bad.append("%s outside at %dx%d" % [ids[i], sz.x, sz.y])
			for j in range(i + 1, ids.size()):
				if a.intersects(lay[ids[j]]): web_bad.append("%s on %s at %dx%d" % [ids[i], ids[j], sz.x, sz.y])
	wv.free()
	ok(named == 8 and web_bad.is_empty(), "the Shard Web's 8 notable and keystone names never overlap and stay inside the view%s" % (("  (" + "; ".join(web_bad) + ")") if not web_bad.is_empty() else ""))
	mn.queue_free()
	sv.data = keep

## Options > UI scale at Largest (x1.3) on an S22 at its own x1.125 (on a phone main applies that itself; here the
## option stands in for both), held sideways and upright. main._ui_scale clamps the canvas to UI_MIN_TALL /
## UI_MIN_WIDE, the UI scale row says what was applied, and on every page every button and label stays inside the
## screen side to side (and top to bottom outside a scroll area), with no label lying over a button it is not part
## of. Unclamped (x1.46) the canvas was 490 units tall sideways (the exile's name over PLAY, the bottom row cut off)
## and 459 wide upright (Options' values and its Diagnostics tab off the right edge).
func _largest_scale_tests() -> void:
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	sv.data.stats.runs = 1
	sv.data.seen_version = Diag.version()
	sv.data.cleared = [true, false, false, false, false]
	for i in Content.HEROES.size():                  # the exile with the longest ultimate text: the title's plate at its tallest
		if String(Content.HEROES[i].ult_d).length() > String(Content.HEROES[int(sv.data.hero)].ult_d).length(): sv.data.hero = i
	var rng := RandomNumberGenerator.new(); rng.seed = 12
	for k in 6: sv.data.stash.append(Items.make(Content.SLOTS[k % 4], k % 4, 20, rng))
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	var win := get_window()
	var size0 := win.size
	var s22: float = main_script().phone_ui_scale(Vector2(2340, 1080), 422.0)
	sv.data.options.ui_scale = Screens.UI_SCALES[Screens.UI_SCALES.size() - 1]
	for orient: Vector2i in [Vector2i(2340, 1080), Vector2i(1080, 2340)]:
		var side := orient.x > orient.y
		var tag := "sideways" if side else "upright"
		win.size = orient
		sv.data.options.ui_scale = Screens.UI_SCALES[Screens.UI_SCALES.size() - 1] * s22
		mn._ui_scale()
		await get_tree().process_frame
		var vs: Vector2 = mn.screens.get_viewport_rect().size
		ok((vs.y >= main_script().UI_MIN_TALL - 0.5) if side else (vs.x >= main_script().UI_MIN_WIDE - 0.5),
			"%s on an S22 at Largest the canvas keeps %s (%dx%d, x%.3f of the asked x%.3f)" % [tag, ("%d units tall" % int(main_script().UI_MIN_TALL)) if side else ("%d wide" % int(main_script().UI_MIN_WIDE)), vs.x, vs.y, UIKit.ui_scale_applied, sv.data.options.ui_scale])
		var bad: Array = []
		mn._menu()
		bad.append_array(await _fits_screen(mn.screens, "title"))
		mn._on_act("heroes", null)
		bad.append_array(await _fits_screen(mn.screens, "heroes"))
		for tab in 4:
			mn.screens._opt_tab = tab
			mn.screens.show_options("menu")
			bad.append_array(await _fits_screen(mn.screens, "options %d" % tab))
		mn.screens._opt_tab = 0
		mn.screens._sel_item = 0
		mn.screens.show_stash(false)
		bad.append_array(await _fits_screen(mn.screens, "gear"))
		for page in ["camp", "smith", "kiln", "nim", "sella", "brask"]:
			CampPages.show(mn.screens, page)
			bad.append_array(await _fits_screen(mn.screens, page))
		for pg in ["codex", "upgrades", "endgame", "daily", "web"]:
			mn._on_act(pg, null)
			bad.append_array(await _fits_screen(mn.screens, pg))
		mn._on_act("campaign", 0)
		await get_tree().process_frame
		mn.world.pending = 1
		mn._on_level()
		for k in 6: await get_tree().process_frame
		bad.append_array(await _fits_screen(mn.screens, "level-up"))
		mn._on_act("pick", mn.world.make_choices()[0])
		mn._pause()
		bad.append_array(await _fits_screen(mn.screens, "pause"))
		mn.screens.show_build(mn.world)
		bad.append_array(await _fits_screen(mn.screens, "build"))
		mn._resume()
		mn.world.end_run(false, true)
		mn.screens.show_end(mn.world)
		bad.append_array(await _fits_screen(mn.screens, "end"))
		mn._menu()
		ok(bad.is_empty(), "%s on an S22 at Largest, the title, Heroes, Options (4 tabs), Gear, the Camp and its stations, Codex, Upgrades, Modes, the Daily Rift, the Shard Web, level-up, pause, Build & Stats and the end of a run keep every button and label on screen, none over another's button%s" % [tag, ("" if bad.is_empty() else ": " + str(bad.slice(0, 6)) + (" (+%d)" % (bad.size() - 6) if bad.size() > 6 else ""))])
	sv.data.options.ui_scale = Screens.UI_SCALES[Screens.UI_SCALES.size() - 1]      # Largest itself, upright: x1.9 x 1.3 > the clamp
	mn._ui_scale()
	await get_tree().process_frame
	mn.screens._opt_tab = 1
	mn.screens.show_options("menu")
	ok(UIKit.ui_scale_applied < 1.29 and _label_starting(mn.screens, "Largest asks for 130%") != null and _btn(mn.screens, "Largest (%d%%)" % roundi(UIKit.ui_scale_applied * 100.0)) != null,
		"the UI scale row shows the scale the screen applied (x%.2f) and says Largest was limited" % UIKit.ui_scale_applied)
	mn.screens._opt_tab = 0
	sv.data.options.ui_scale = 1.0
	win.size = size0
	mn._ui_scale()
	await get_tree().process_frame
	mn.queue_free()
	await get_tree().process_frame
	sv.data = keep

func _label_starting(root: Node, start: String) -> Label:
	for l in root.find_children("*", "Label", true, false):
		if String(l.text).begins_with(start) and (l as Control).is_visible_in_tree() and _live(l): return l
	return null

## What on a page leaves the screen: a button or label past either side (anywhere) or past the top or bottom (outside a
## scroll area), or a label lying over a button it is not part of (both as far as their scroll areas show them).
## Each as "<page>: <text> <why>".
func _fits_screen(root: Control, tag: String) -> Array:
	await get_tree().create_timer(0.35).timeout          # the sheet's 0.22 s settle
	var vr := root.get_viewport_rect().grow(0.5)
	var out: Array = []
	var shown: Array = []                                # [control, the part its scroll areas leave in view]
	for c in root.find_children("*", "Control", true, false):
		if not (c is Button or c is Label) or not (c as Control).is_visible_in_tree() or not _live(c): continue
		var r := (c as Control).get_global_rect()
		if r.size.x < 1.0 or r.size.y < 1.0: continue
		var txt := String(c.text) if c is Button else String((c as Label).text)
		if c is Label and txt.strip_edges() == "": continue
		var scrolled := false
		var seen := r
		var n := c.get_parent()
		while n != null:
			if n is ScrollContainer:
				scrolled = true
				seen = seen.intersection((n as Control).get_global_rect())
			n = n.get_parent()
		if r.position.x < vr.position.x or r.end.x > vr.end.x: out.append("%s: %s off the side %s" % [tag, txt.left(24), str(r)])
		elif not scrolled and (r.position.y < vr.position.y or r.end.y > vr.end.y): out.append("%s: %s off the top or bottom %s" % [tag, txt.left(24), str(r)])
		if seen.get_area() > 1.0: shown.append([c, seen])
	for e in shown:
		if not (e[0] is Label): continue
		var lr: Rect2 = e[1]
		for f in shown:
			if not (f[0] is Button) or (f[0] as Node).is_ancestor_of(e[0]): continue
			var ov := lr.intersection(f[1])
			if ov.get_area() > 0.2 * lr.get_area(): out.append("%s: label %s over button %s" % [tag, String((e[0] as Label).text).left(20), String((f[0] as Button).text).left(16)])
	return out

## "" when the Shard Web's graph is drawn whole: inside the screen and every scroll area around it.
func _graph_shown(root: Control) -> String:
	for g in root.find_children("*", "Control", true, false):
		if not (g is Screens.WebView): continue
		var r := (g as Control).get_global_rect()
		var n := g.get_parent()
		while n != null:
			if n is ScrollContainer and not (n as Control).get_global_rect().grow(0.5).encloses(r):
				return "  (the web's graph %s runs past its scroll area %s)" % [str(r), str((n as Control).get_global_rect())]
			n = n.get_parent()
		return "" if root.get_viewport_rect().grow(0.5).encloses(r) else "  (the web's graph is off the screen)"
	return "  (no Shard Web graph)"

## "" when the buttons named share one row (the same top edge); else where each one is.
func _one_row(root: Control, labels: Array) -> String:
	var ys := {}
	for b in root.find_children("*", "Button", true, false):
		if labels.has(String(b.text)) and (b as Control).is_visible_in_tree(): ys[String(b.text)] = roundi((b as Control).global_position.y)
	return "" if ys.size() == labels.size() and ys.values().all(func(y): return y == ys.values()[0]) else "  (not one row: %s)" % str(ys)

## "" when every button named is visible, inside the screen and inside every scroll area around it; else what is not.
func _off_screen(root: Control, labels: Array) -> String:
	await get_tree().create_timer(0.35).timeout          # the sheet's 0.22 s settle
	var vr := root.get_viewport_rect().grow(0.5)
	var bad: Array = []
	for want in labels:
		var found := false
		for b in root.find_children("*", "Button", true, false):
			if String(b.text) != want or not (b as Control).is_visible_in_tree(): continue
			found = true
			var r := (b as Control).get_global_rect()
			var why := ""
			if not vr.encloses(r): why = "off the screen at %s" % str(r)
			var n := b.get_parent()
			while n != null and why == "":
				if n is ScrollContainer and not (n as Control).get_global_rect().grow(0.5).encloses(r): why = "scrolled out of sight"
				n = n.get_parent()
			if why != "": bad.append("%s %s" % [want, why])
		if not found: bad.append(want + " missing")
	return "" if bad.is_empty() else "  (" + "; ".join(bad) + ")"

## A page's foot buttons (UIKit.foot) shorter than UIKit.FOOT_H.
func _short_foot(root: Node, tag: String) -> Array:
	var out: Array = []
	for f in root.find_children("Foot", "VBoxContainer", true, false):
		if not _live(f) or not (f as Control).visible: continue
		for b in f.find_children("*", "Button", true, false):
			if _live(b) and (b as Control).get_combined_minimum_size().y < UIKit.FOOT_H - 0.5:
				out.append("%s: %s (%.0f)" % [tag, String((b as Button).text), (b as Control).get_combined_minimum_size().y])
	return out

## The labels (by their text, or its start) that are missing or not wholly in view: off the screen or scrolled out of
## a scroll area around them.
func _labels_out_of_view(root: Control, starts: Array) -> Array:
	var vr := root.get_viewport_rect().grow(0.5)
	var bad: Array = []
	for want in starts:
		var seen := false
		for l in root.find_children("*", "Label", true, false):
			if not _live(l) or not (l as Control).is_visible_in_tree() or not String(l.text).begins_with(want): continue
			var r := (l as Control).get_global_rect()
			var inside := vr.encloses(r)
			var n := l.get_parent()
			while n != null and inside:
				if n is ScrollContainer and not (n as Control).get_global_rect().grow(0.5).encloses(r): inside = false
				n = n.get_parent()
			if inside: seen = true
		if not seen: bad.append(want)
	return bad

func _texts(root: Node, cls: String) -> Array:
	var out: Array = []
	for c in root.find_children("*", cls, true, false):
		out.append(String(c.text))
	return out

# ================================================================= 0.10.0 alpha
## Counts the engine's errors and warnings while it is attached (the main.tscn flow must raise none). The
## headless dummy renderer keeps no materials and logs "material is null" whenever a mesh with a surface
## override material is freed: that is the stand-in renderer talking, not the game, so it is counted apart.
class ErrCount extends Logger:
	var n := 0
	var dummy := 0
	var seen: Array = []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if file.contains("servers/rendering/dummy/"):
			dummy += 1
			return
		n += 1
		if seen.size() < 6: seen.append("%s:%d %s" % [file.get_file(), line, rationale if rationale != "" else code])
	func _log_message(_message: String, _error: bool) -> void:
		pass

## 0.10.0-alpha: solid props (the foe guard, no tunnelling, chunk-edge spill, a tide that moves no solid, the
## same run on Low and High through trims), the rigs' fades, the game's own flow (intro, menu, heroes, a run,
## pause, back to the menu) with no error and nothing left behind, VoiceBank's clip timing and stop_all, the
## Emberwitch's contagion at 400 foes, the three prop synergies, Rift Echoes, the safe-mode sentinel, the
## story's data and the menus' touch targets.
func _alpha10_tests() -> void:
	print("== 0.10.0 alpha")
	# ---- determinism primitives: SplitMix64 against its reference values (tools: Python)
	ok(PropLayout.splitmix(1) == 6238072747940578789 and PropLayout.splitmix(12345) == -906084347102765743 and PropLayout.splitmix(-7) == -2622165800321222925,
		"PropLayout.splitmix matches the SplitMix64 reference (64-bit wrapping, logical shifts)")
	ok(PropLayout.seed_of(Vector2i(3, -2), 1) == PropLayout.seed_of(Vector2i(3, -2), 1) and PropLayout.seed_of(Vector2i(3, -2), 1) != PropLayout.seed_of(Vector2i(-2, 3), 1),
		"chunk seeds are stable and tell mirrored chunks apart")
	# ---- the foe guard: beside impassable ground a prop never shoves a foe off its feet
	var gw := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 41})
	var T := gw.terrain
	var edges: Array = []
	for cy in range(-60, 61):
		for cx in range(-60, 61):
			var q := Vector2(cx * Terrain.CELL + 8.0, cy * Terrain.CELL + 8.0)
			if not T.passable(q) and T.passable(q + Vector2(Terrain.CELL, 0)): edges.append(q + Vector2(Terrain.CELL, 0))
			if edges.size() >= 60: break
		if edges.size() >= 60: break
	var rr := RandomNumberGenerator.new()
	rr.seed = 7
	var bad := 0
	var trials := 0
	for e in edges:
		for k in 6:
			var p0: Vector2 = e + Vector2(rr.randf_range(0.0, 10.0), rr.randf_range(-8.0, 8.0))
			if not T.passable(p0): continue
			T.set_test_props(PackedFloat32Array([p0.x + rr.randf_range(4.0, 22.0), p0.y + rr.randf_range(-12.0, 12.0), rr.randf_range(10.0, 22.0), 0.0]))
			var np0 := p0 + Vector2(rr.randf_range(-8.0, 8.0), rr.randf_range(-8.0, 8.0))
			var r0 := T.foe_move(p0, np0, 12.0)
			trials += 1
			if not T.passable(r0): bad += 1
	ok(trials >= 100 and bad == 0, "foe_move beside impassable ground never ends a foe off it (%d of %d moves)" % [bad, trials])
	# ---- anti-tunnelling: a 35-unit step never carries a body through an r 14 trunk
	T.set_test_props(PackedFloat32Array([0.0, 0.0, 14.0, 0.0]))
	var tun := 0
	for mover in ["move", "foe_move"]:
		var p1 := Vector2(-60.0, 0.0)
		for k in 6:
			var n1: Vector2 = T.move(p1, p1 + Vector2(35.0, 0.0), 6.0) if mover == "move" else T.foe_move(p1, p1 + Vector2(35.0, 0.0), 6.0)
			if n1.x > 0.0 or n1.length() < 14.0 + 6.0 - 0.01: tun += 1
			p1 = n1
	ok(tun == 0, "a 35 unit/tick step never tunnels through an r 14 trunk, walking or as a foe (%d tunnelled)" % tun)
	T.props_on = true
	T._prop_test_on = false
	# ---- chunk-edge spill: a circle centred in one chunk is seen from the next
	T._prop_chunk(Vector2i(1, 0))
	T._prop_chunks[Vector2i(0, 0)] = PackedFloat32Array([636.0, 100.0, 20.0, 1.0])
	T._prop_tags[Vector2i(0, 0)] = PackedByteArray([PropLayout.TAG_STONE])
	T._prop_cells.clear()
	T._prop_cell_tags.clear()
	var spill := false
	var nb := T.props_near(Vector2(650.0, 100.0))
	for j in range(0, nb.size(), 4):
		if is_equal_approx(nb[j], 636.0) and is_equal_approx(nb[j + 1], 100.0): spill = true
	ok(spill and T.props_clear(Vector2(650.0, 100.0), 10.0) == false, "props_near sees a wall that spills over a chunk edge (MAX_SPILL), and it blocks there")
	# ---- Act V: the tide rises 40 and no solid moves
	var w5 := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 9})
	var cs := [Vector2i(0, 0), Vector2i(1, 1), Vector2i(-2, 1), Vector2i(2, -1)]
	var before: Array = []
	for c in cs: before.append([PropLayout.chunk(c, 4, w5.terrain, 1.0, false).solids, PropLayout.solid_tags(c, 4, w5.terrain)])
	w5.terrain.level += 40.0
	w5.terrain._chunks.clear()
	var same := true
	for k in cs.size():
		var c2: Vector2i = cs[k]
		if PropLayout.chunk(c2, 4, w5.terrain, 1.0, false).solids != before[k][0] or PropLayout.solid_tags(c2, 4, w5.terrain) != before[k][1]: same = false
	ok(same, "Act V: the liquid 40 units higher leaves every solid and its tag where it was (placement reads level0)")
	var tags_ok := true
	var woods := 0
	for c3 in cs:
		var lay := PropLayout.chunk(c3, 0, gw.terrain, 1.0, false)
		var tg: PackedByteArray = lay.solid_tags
		if tg.size() * 4 != (lay.solids as PackedFloat32Array).size(): tags_ok = false
		for t in tg:
			if t > PropLayout.TAG_ARCH: tags_ok = false
			if t == PropLayout.TAG_WOOD: woods += 1
	ok(tags_ok and woods > 0, "every solid carries a tag (WOOD, STONE or ARCH), parallel to the circles (%d wood)" % woods)
	# ---- the same run on Low and on High, one of them trimming its caches all the way
	var sv: Node = get_node("/root/Save")
	var gfx0: int = int(sv.data.options.gfx)
	var sigs: Array = []
	for tier in [1, 3]:
		sv.data.options.gfx = tier
		var dw := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 77})
		dw.stats.set_source("t", [["max_hp", "add", 1e6]]); dw.hp = 1e6
		for k in 1800:
			if tier == 1 and k % 300 == 150: dw.terrain.trim(dw.pp, 1)
			dw.step(1.0 / 60.0)
		var hsh := 0
		for i in dw.sw.n: hsh = hash([hsh, roundi(dw.sw.pos[i].x * 8.0), roundi(dw.sw.pos[i].y * 8.0)])
		sigs.append([dw.sw.n, dw.kills, roundi(dw.pp.x * 8.0), roundi(dw.pp.y * 8.0), hsh])
	sv.data.options.gfx = gfx0
	ok(sigs[0] == sigs[1], "1,800 ticks on Low (trimming its prop caches) and on High end identical (%s)" % str(sigs[0]))
	# ---- rigs: a boss's light dies with it; a standing cast gives way to a roll, a jump or death
	var bo := BossRig.new()
	add_child(bo)
	bo.build("tyrant", Color.RED, "tyrant")
	var e0 := bo.light.light_energy
	var total := bo.death_time() + WorldView3D.BOSS_SINK
	var dtb := 1.0 / 60.0
	var tb := 0.0
	while tb < total + 0.1:
		bo.animate({"pos": Vector2(500, 500), "face": Vector2.RIGHT, "hp_frac": 0.0, "flash": 0.0, "t": tb, "dt": dtb, "attack": false, "phase": 0,
			"dead": true, "fade": clampf((total - tb) / total, 0.0, 1.0)})
		if bo.anim != null: bo.anim.advance(dtb)
		tb += dtb
	ok(e0 > 0.0 and bo.light.light_energy <= 0.001 and not bo.light.visible, "a dying boss's light fades from %.2f to 0 over its death and sink (%.4f)" % [e0, bo.light.light_energy])
	bo.queue_free()
	var aborted: Array = []
	for how in ["roll", "jump", "dead"]:
		var hh := HeroRig.new()
		add_child(hh)
		hh.build("warden", Color.WHITE)
		if hh.tree == null:
			hh.queue_free()
			continue
		var st := {"pos": Vector2.ZERO, "face": Vector2.RIGHT, "cast_dir": Vector2.RIGHT, "cast_age": 9.0, "mv": 0.0, "vel": 0.0,
			"roll": -1.0, "hit": 0.0, "dead": false, "t": 0.0, "ph": 0.0, "jump": -1.0}
		for k in 10:
			hh.animate(st, dtb); hh.tree.advance(dtb)
		st.cast_age = 0.0
		hh.animate(st, dtb); hh.tree.advance(dtb)
		var on := bool(hh.tree.get("parameters/cast_full/active"))
		match how:
			"roll": st.roll = 0.3
			"jump": st.jump = 0.3
			"dead": st.dead = true
		for k in 30:
			st.cast_age = float(st.cast_age) + dtb
			hh.animate(st, dtb); hh.tree.advance(dtb)
		if on and not bool(hh.tree.get("parameters/cast_full/active")): aborted.append(how)
		hh.queue_free()
	ok(aborted == ["roll", "jump", "dead"], "a standing cast fades out on a roll, a jump and death (%s)" % str(aborted))
	# ---- the game itself: intro -> main menu -> heroes -> a run -> pause -> main menu, no error, nothing left
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	Diag.crashed_last = false
	var orph0 := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var errs := ErrCount.new()
	OS.add_logger(errs)
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	var steps: Array = []
	if mn.intro != null and mn.state == "intro": steps.append("intro")
	mn.intro.skip()
	if mn.intro == null and mn.state == "menu" and mn.screens.page == "menu": steps.append("menu")
	mn._on_act("heroes", null)
	sv.data.hero = 1                                  # what the Sparkcaller's tile does before it acts
	mn._on_act("hero", 1)
	if mn.screens.page == "sub" and int(sv.data.hero) == 1 and VoiceBank.current != null and VoiceBank.current.active_id() == "spark_intro_0": steps.append("heroes")
	mn.back()
	if mn.screens.page == "menu": steps.append("back")
	mn._on_act("campaign", 0)
	for k in 30: mn._process(1.0 / 60.0)
	if mn.state == "play" and mn.world != null and mn.world.t > 0.0: steps.append("run")
	mn._pause()
	if mn.state == "pause" and mn.screens.page == "pause": steps.append("pause")
	mn._on_act("build", null)
	mn.back()
	if mn.state == "pause" and mn.screens.page == "pause": steps.append("build")
	mn.back()
	if mn.state == "play": steps.append("resume")
	mn._pause()
	mn.screens.confirm("Leave this run?", "", "Leave", "leave")
	mn._on_act("leave", null)
	var speaking := VoiceBank.current != null and VoiceBank.current.is_speaking()
	if mn.state == "menu" and mn.world == null and mn.screens.page == "menu" and not speaking: steps.append("main menu")
	mn.free()
	await get_tree().process_frame                     # pages cleared with queue_free go at the end of a frame
	await get_tree().process_frame
	OS.remove_logger(errs)
	var orph := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orph0
	ok(steps == ["intro", "menu", "heroes", "back", "run", "pause", "build", "resume", "main menu"] and errs.n == 0 and orph == 0,
		"main.tscn: intro, main menu, heroes, Back, a run, pause, Build & Stats, resume, Main Menu: %s, %d errors%s (%d from the headless dummy renderer), %d orphan nodes left" % [str(steps), errs.n, (" " + str(errs.seen)) if errs.n > 0 else "", errs.dummy, int(orph)])
	VoiceBank.stop_all()
	sv.data = keep
	# ---- VoiceBank: a clip times its line; stop_all is immediate and gives Music and SFX back their 0 dB
	var vb := _voice_bank()
	var ln: Dictionary = vb.entries["narrator_act_0_0"]
	ln.file = "res://tests/fixtures/voice_probe.ogg"
	var probe: AudioStream = load(ln.file)
	var rp := vb.say("narrator", "act_0", 0)
	ok(bool(rp.using_pack) and absf(float(rp.duration) - probe.get_length()) < 0.001 and absf(vb.duration_of("narrator", "act_0", 0) - probe.get_length()) < 0.001
		and is_equal_approx(VoiceBank.subtitle_seconds(float(rp.duration)), probe.get_length() + 0.35),
		"a clip times its line: %.2f s played, the same from duration_of, its subtitle up %.2f s (length + 0.35)" % [float(rp.duration), VoiceBank.subtitle_seconds(float(rp.duration))])
	vb.queue_free()
	var cur := VoiceBank.current
	var mus := AudioServer.get_bus_index("Music")
	var sfx := AudioServer.get_bus_index("SFX")
	if cur != null:
		cur.say("warden", "boss_spawn", 0)
		cur.step(0.5)
		var ducked := AudioServer.get_bus_volume_db(mus) < -3.0 and AudioServer.get_bus_volume_db(sfx) < -1.0
		VoiceBank.stop_all()
		ok(ducked and not cur.is_speaking() and is_zero_approx(AudioServer.get_bus_volume_db(mus)) and is_zero_approx(AudioServer.get_bus_volume_db(sfx)),
			"stop_all stops the line at once and returns Music (%.1f dB) and SFX (%.1f dB) to 0 dB" % [AudioServer.get_bus_volume_db(mus), AudioServer.get_bus_volume_db(sfx)])
	var eb := _voice_bank()
	var picks := {}
	for k in 40:
		var rk := eb.say("ember", "kill_streak")
		if bool(rk.played): picks[int(rk.variant)] = true
		eb.stop_now()
		eb.step(11.0)
	ok(not picks.has(eb.escalation_variant("ember", "burning_12")) and eb.escalation_variant("ember", "burning_12") >= 0 and eb.escalation_variant("warden", "hp_30") >= 0
		and eb.escalation_variant("spark", "ricochet_2") >= 0 and eb.escalation_variant("storm", "conduct") >= 0,
		"the four escalation lines resolve, and the frenzy line never comes up as an ordinary streak bark (%s)" % str(picks.keys()))
	eb.queue_free()
	# ---- the Emberwitch's contagion: 400 foes, three clusters 0 / 55 / 110 from the strike, a tree and a boulder beside it
	var cw := _world({"mode": "campaign", "stage": 0, "hero": 2, "seed": 21})
	cw.stats.set_source("t", [["max_hp", "add", 1e6]]); cw.hp = 1e6
	cw.need = 1e12
	var cp := Vector2(400, 0)
	cw.pp = cp + Vector2(-90, 0)
	var tree_at := cp + Vector2(30, 70)
	cw.terrain.set_test_props(PackedFloat32Array([tree_at.x, tree_at.y, 16.0, 0.0, cp.x - 60.0, cp.y - 70.0, 18.0, 1.0]))
	var power := float(Content.WEAPONS.nova.lv[0].dmg) * cw._dmg_scale("nova")
	var crng := RandomNumberGenerator.new()
	crng.seed = 5
	var cluster3: Array = []
	var nfoe := 0
	var hp_min := INF
	while cw.sw.n < 400:
		var g := 3 if nfoe >= 150 else nfoe % 3
		var at: Vector2
		if g < 3:
			at = cp + Vector2([0.0, 55.0, 110.0][g], 0.0) + Vector2(crng.randf_range(-8, 8), crng.randf_range(-26, 26))
		else:
			at = cp + Vector2.from_angle(crng.randf() * TAU) * crng.randf_range(150.0, 320.0)
		var fi := cw.spawn_foe(Content.E.GRUNT, at, 0, 0, 1.0)
		if fi < 0: break
		var fh := Contagion.DETONATE_K * power * crng.randf_range(3.0, 16.0)      # every foe >= 3x the detonation
		cw.sw.mhp[fi] = fh; cw.sw.hp[fi] = fh; cw.sw.spd[fi] = 0.0
		hp_min = minf(hp_min, fh)
		if g == 2: cluster3.append(cw.sw.uid[fi])
		nfoe += 1
	cw.grid.build(cw.sw)
	cw.contagion.cast_at(cp, power)
	cw.weapons.nova.t = 0.0
	var c3_gen := -1
	var t_us := 0
	for k in 600:
		var t0 := Time.get_ticks_usec()
		cw.step(1.0 / 60.0)
		t_us += Time.get_ticks_usec() - t0
		if c3_gen < 0:
			for u in cluster3:
				var j := cw.sw.index_of(u)
				if j >= 0 and cw.sw.burn_stacks[j] > 0:
					c3_gen = cw.sw.burn_gen[j]
					break
	var m := cw.metrics
	var avg_ms := t_us / 600.0 / 1000.0
	var wood_only := true
	for b in cw.contagion.beacons:
		if (b.pos as Vector2).distance_to(tree_at) > 0.5: wood_only = false
	ok(hp_min >= 3.0 * Contagion.DETONATE_K * power and c3_gen >= 1, "the cluster 110 out (beyond the strike) catches through contagion, generation %d" % c3_gen)
	ok(cw.kills >= 30 and int(m.ember_spreads) >= 20 and int(m.ember_conflagrations) >= 5 and int(m.ember_beacons) >= 1 and wood_only,
		"400 foes, 10 s: %d slain, %d spreads, %d conflagrations, %d beacons (the tree only, never the boulder)" % [cw.kills, int(m.ember_spreads), int(m.ember_conflagrations), int(m.ember_beacons)])
	ok(avg_ms < 4.0, "and the whole tick averages %.2f ms (under 4 ms)" % avg_ms)
	ok(int(m.ember_ignitions) > 0 and cw.contagion.burning >= 0 and Contagion.MAX_BURN_STACKS == 5 and Contagion.MAX_GEN == 4, "Burn caps at 5 stacks and generation 4")
	# ---- the Warden's vault slam
	var vw := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 3})
	vw.weapons.clear()
	vw.stats.set_source("t", [["max_hp", "add", 1e6]]); vw.hp = 1e6
	vw.terrain.set_test_props(PackedFloat32Array([100.0, 0.0, 18.0, 1.0]))
	var vfoes: Array = []
	for k in 5:
		var vi := vw.spawn_foe(Content.E.GRUNT, Vector2(200, 0) + Vector2.from_angle(TAU * k / 5.0) * 45.0, 0, 0, 1.0)
		vw.sw.spd[vi] = 0.0
		vfoes.append(vw.sw.uid[vi])
	vw._jump(Vector2.RIGHT)
	var vaulted := vw.jump_vaulted
	for k in 50: vw.step(1.0 / 60.0)
	var hurt := 0
	for u in vfoes:
		var j2 := vw.sw.index_of(u)
		if j2 < 0 or vw.sw.hp[j2] < vw.sw.mhp[j2]: hurt += 1
	vw._jump(Vector2.UP)                                # over open ground
	var plain := not vw.jump_vaulted
	ok(vaulted and int(vw.metrics.get("warden_vaults", 0)) == 1 and hurt >= 4 and plain,
		"the Warden's jump over a boulder lands in a crater (%d of 5 foes hit); a jump over open ground does not" % hurt)
	# ---- the Sparkcaller's ricochet off stone
	var sw2 := _world({"mode": "campaign", "stage": 0, "hero": 1, "seed": 4})
	sw2.weapons.clear()
	sw2.terrain.set_test_props(PackedFloat32Array([100.0, 0.0, 18.0, 1.0, 100.0, 200.0, 18.0, 0.0]))
	var rics: Array = []
	sw2.moment.connect(func(k: String, info: Dictionary) -> void: if k == "ricochet": rics.append(int(info.bounces)))
	var bolt: World.Proj = sw2._new_proj()
	bolt.pos = Vector2(60, 0); bolt.vel = Vector2(440, 0); bolt.life = 5.0; bolt.r = 5.0; bolt.dmg = 10.0; bolt.wid = "bolt"
	sw2.projs.append(bolt)
	for k in 12: sw2._step_projs(1.0 / 60.0)
	var first := bolt.bounces == 1 and bolt.vel.x < 0.0 and is_equal_approx(bolt.dmg, 12.5)
	bolt.pos = Vector2(60, 0); bolt.vel = Vector2(440, 0)
	for k in 12: sw2._step_projs(1.0 / 60.0)
	var second := bolt.bounces == 2 and is_equal_approx(bolt.dmg, 15.625) and rics == [2]
	bolt.pos = Vector2(60, 0); bolt.vel = Vector2(440, 0)
	for k in 12: sw2._step_projs(1.0 / 60.0)
	var third_dead := bolt.dead                        # read before the pool hands the same Proj out again
	var wood: World.Proj = sw2._new_proj()
	wood.pos = Vector2(60, 200); wood.vel = Vector2(440, 0); wood.life = 5.0; wood.r = 5.0; wood.dmg = 10.0; wood.wid = "bolt"
	sw2.projs.append(wood)
	for k in 20: sw2._step_projs(1.0 / 60.0)
	ok(first and second and third_dead and wood.bounces == 0 and wood.pos.x > 130.0,
		"a Rime Bolt glances off stone twice (x1.25 each: %.2f), the third stone shatters it, and wood lets it through" % 15.625)
	# ---- the Stormwright's conduction: shallow water (Act V) and rift crystals
	var stw := _world({"mode": "campaign", "stage": 4, "hero": 3, "seed": 8})
	var ST := stw.terrain
	var wet := Vector2.INF
	var dry := Vector2.INF
	for r2 in range(200, 3000, 32):
		for k in 24:
			var q2 := Vector2.from_angle(TAU * k / 24.0) * r2
			if wet == Vector2.INF and ST.type_at(q2) == Terrain.SHALLOW and not ST.is_frozen(q2): wet = q2
			if dry == Vector2.INF and ST.type_at(q2) == Terrain.LAND and ST.crystals_near(q2, 80.0) == 0: dry = q2
		if wet != Vector2.INF and dry != Vector2.INF: break
	var crys := Vector2.INF
	for cy2 in range(-2, 3):
		for cx2 in range(-2, 3):
			var cc := PropLayout.chunk(Vector2i(cx2, cy2), 4, ST, 1.0, false).crystals as PackedVector2Array
			if crys == Vector2.INF and not cc.is_empty(): crys = cc[0]
	var cond_ok := wet != Vector2.INF and stw.conducts(wet) and dry != Vector2.INF and not stw.conducts(dry) and (crys == Vector2.INF or stw.conducts(crys + Vector2(30, 0)))
	var ci := stw.spawn_foe(Content.E.GRUNT, wet, 0, 0, 1.0)
	var near_i := stw.spawn_foe(Content.E.GRUNT, wet + Vector2(50, 0), 0, 0, 1.0)
	var out_i := stw.spawn_foe(Content.E.GRUNT, wet + Vector2(150, 0), 0, 0, 1.0)
	stw.grid.build(stw.sw)
	var h_near := stw.sw.hp[near_i]
	var h_out := stw.sw.hp[out_i]
	var arcs0 := stw.fx.filter(func(f): return f.k == "arc").size()
	stw._conduct(ci, 34.0, 20.0, 1 << Content.El.LIGHT)
	ok(cond_ok and stw.sw.hp[near_i] < h_near and stw.sw.hp[out_i] < h_out and stw.fx.filter(func(f): return f.k == "arc").size() > arcs0
		and int(stw.metrics.get("storm_conducts", 0)) == 1,
		"Skyfall conducts through shallow water and beside a crystal (not on dry land): twice the radius, and an arc branches to a foe outside it")
	# ---- Rift Echoes: two per act, placed by rule (the same run seed: the same spots), on open ground beside
	# the act's arches; touching one surges and speaks
	var ea := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1})
	var eb2 := _world({"mode": "campaign", "stage": 0, "hero": 2, "seed": 1})
	var ec2 := _world({"mode": "campaign", "stage": 0, "hero": 1, "seed": 999})
	var same_e := ea.rift_echoes.size() == 2 and eb2.rift_echoes.size() == 2 and ec2.rift_echoes.size() == 2
	for k in mini(ea.rift_echoes.size(), eb2.rift_echoes.size()):
		if (ea.rift_echoes[k].pos as Vector2).distance_to(eb2.rift_echoes[k].pos) > 0.01: same_e = false
	for wq in [ea, ec2]:
		for e in (wq as World).rift_echoes:
			if (e.pos as Vector2).length() < World.ECHO_MIN or not (wq as World).terrain.passable(e.pos): same_e = false
	var heard: Array = []
	ea.moment.connect(func(k: String, info: Dictionary) -> void: if k == "echo": heard.append(int(info.k)))
	ea.pp = ea.rift_echoes[0].pos
	ea._step_echoes()
	ok(same_e and bool(ea.rift_echoes[0].taken) and ea.buffs.has("rift_surge") and is_equal_approx(ea.buffs.remaining("rift_surge"), Story.ECHO_SURGE_S)
		and heard == [0] and (sv.data.rift_echoes as Array).has(Story.echo_key(0, 0)),
		"two Echo Shards per act beside its arches (the same run seed: the same spots); touching one gives a 10 s Rift Surge, the exchange and the Codex page")
	# ---- the safe-mode sentinel (Options > Renderer and the crash fallback), on a scratch file
	var keep_path := Quality.override_path
	var keep_api: int = int(sv.data.options.get("gfx_api", 0))
	Quality.override_path = "user://test_override.cfg"
	sv.set_opt("gfx_api", Quality.API_VULKAN)
	var armed: bool = Quality.arm_sentinel(true) and Quality.read_api().gl and Quality.read_api().sentinel
	Quality.disarm_sentinel()
	var disarmed := not FileAccess.file_exists(Quality.override_path)
	Quality.arm_sentinel(true)
	var fell: bool = Quality.check_sentinel() and int(sv.opt("gfx_api")) == Quality.API_GL and Quality.read_api().gl and not Quality.read_api().sentinel and Quality.safe_fell_back
	Quality.set_api(Quality.API_VULKAN)
	var back_v := not FileAccess.file_exists(Quality.override_path)
	Quality.override_path = keep_path
	Quality.safe_fell_back = false
	sv.set_opt("gfx_api", keep_api)
	ok(armed and disarmed and fell and back_v, "the crash sentinel: armed on Vulkan, disarmed by a clean end, a crash falls back to OpenGL Safe Mode, Options switches back")
	# ---- the story's data
	var story_ok := Story.ACTS.size() == Content.STAGES.size() and Story.HEROES.size() == 4
	for a in Story.ACTS:
		for k in ["title", "subtitle", "intro_lines", "boss_name", "boss_taunt", "victory_note", "echoes"]:
			if not a.has(k): story_ok = false
		if (a.echoes as Array).size() != 2: story_ok = false
	for i in Content.STAGES.size():
		if String(Story.ACTS[i].boss_name) != String(Content.STAGES[i].boss): story_ok = false
	ok(story_ok, "The Shattering of the Veil: 5 acts (title, subtitle, lore, boss and taunt, victory note, 2 Rift Echoes each), 4 exiles")
	# ---- the menus: every button at least 48 units tall, in landscape and in portrait
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	var mm: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mm)
	var small: Array = []
	var pages := 0
	var sizes: Array = []
	var root_size := get_tree().root.size
	var root_scale := get_tree().root.content_scale_factor
	# main rescales the canvas from the OS window on every resize, and headless cannot report a phone's: the
	# test plays that part itself, with main's handler detached until it is done
	var on_resize := Callable(mm, "_on_resize")
	if get_tree().root.size_changed.is_connected(on_resize): get_tree().root.size_changed.disconnect(on_resize)
	for orient in [Vector2i(1280, 720), Vector2i(720, 1280)]:
		get_tree().root.size = orient
		await get_tree().process_frame                 # main's resize handler runs first (it sets the scale from the window)
		# what main._ui_scale does on a portrait phone (headless cannot report the window): the canvas scaled
		# so the 1280 x 720 design base becomes a 720-unit-wide portrait page
		get_tree().root.content_scale_factor = 1.0 if orient.x > orient.y else float(orient.y) / float(orient.x)
		await get_tree().process_frame
		sizes.append(mm.screens.get_viewport_rect().size)
		if mm.world != null: mm._on_act("leave", null)
		pages += _menu_pages(mm, small)
	get_tree().root.size = root_size
	get_tree().root.content_scale_factor = root_scale
	get_tree().root.size_changed.connect(on_resize)
	var portrait_seen: bool = sizes.size() == 2 and (sizes[1] as Vector2).x < 820.0 and (sizes[0] as Vector2).x >= 820.0
	mm.free()
	VoiceBank.stop_all()
	sv.data = keep
	ok(pages == 14 and small.is_empty() and portrait_seen, "every button on the main menu, Heroes, Codex, Options (4 tabs), Pause, Build & Stats and a confirmation is at least %d tall, landscape and portrait (%s)%s" % [UIKit.MIN_TOUCH, str(sizes), ("" if small.is_empty() else ": " + str(small.slice(0, 4)))])

## Every page _alpha10_tests checks for touch targets, in the current window; returns how many were shown.
func _menu_pages(mm: Node, small: Array) -> int:
	var pages := 0
	for page in ["menu", "heroes", "codex", "options", "pause", "build", "confirm"]:
		match page:
			"menu": mm.screens.show_menu()
			"heroes": mm.screens.show_heroes()
			"codex":                                    # every tab: the Codex builds each one when it is shown
				mm.screens.show_codex("menu")
				for t in mm.screens.find_children("*", "TabContainer", true, false):
					for i in (t as TabContainer).get_tab_count(): (t as TabContainer).current_tab = i
			"options":
				for tab in 4:
					mm.screens._opt_tab = tab
					mm.screens.show_options("menu")
					small.append_array(_small_buttons(mm.screens, "options %d" % tab))
				mm.screens._opt_tab = 0
				pages += 1
				continue
			"pause":
				mm._on_act("campaign", 0)
				mm._pause()
			"build": mm._on_act("build", null)
			"confirm": mm.screens.confirm("Leave this run?", "", "Leave", "leave")
		small.append_array(_small_buttons(mm.screens, page))
		pages += 1
	mm._on_act("leave", null)
	return pages

func _small_buttons(root: Node, label: String) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and (n as Control).visible:
			var h := maxf((n as Control).custom_minimum_size.y, (n as Control).get_combined_minimum_size().y)
			if h < UIKit.MIN_TOUCH: out.append("%s: %s (%d)" % [label, (n as Button).text, int(h)])
		stack.append_array(n.get_children())
	return out

## 0.10.3: the voice pack is in. Every manifest line has its clip, imported and never looping, and VoiceBank plays
## each from the pack at the clip's own length (a speaker's chime is now only for a clip that goes missing).
func _pack_tests() -> void:
	print("== 0.10.3 voice pack")
	var vb := _voice_bank()
	var missing: Array = []
	var looping: Array = []
	var not_played: Array = []
	var total := 0.0
	for id in vb.entries:
		var e: Dictionary = vb.entries[id]
		if not ResourceLoader.exists(String(e.file)):
			missing.append(id)
			continue
		var st := load(String(e.file)) as AudioStreamOggVorbis
		if st == null or st.loop: looping.append(id)
		vb.stop_now()
		vb.step(60.0)                                   # past every cooldown and the gap between lines
		var r := vb.say(String(e.speaker), String(e.cue), int(e.variant))
		if not bool(r.played) or not bool(r.using_pack) or st == null or absf(float(r.duration) - st.get_length()) > 0.001:
			not_played.append("%s (%s)" % [id, r.get("reason", "chime") if not bool(r.get("using_pack", false)) else "length"])
		else:
			total += float(r.duration)
	vb.stop_now()
	vb.queue_free()
	ok(missing.is_empty() and looping.is_empty(), "all %d lines have their clip, imported as Ogg Vorbis that never loops%s" % [vb.entries.size(),
		("  (missing: " + ", ".join(missing.slice(0, 6)) + ")") if not missing.is_empty() else (("  (looping: " + ", ".join(looping) + ")") if not looping.is_empty() else "")])
	ok(not_played.is_empty(), "each plays from the pack at its own length: %.0f s of speech in all%s" % [total, ("  (" + ", ".join(not_played.slice(0, 6)) + ")") if not not_played.is_empty() else ""])

## 0.10.4 performance: each optimised hot loop is checked against the plain definition of what it computes.
func _perf_tests() -> void:
	print("== 0.10.4 performance")
	var w := _world({"mode": "rift", "hero": 3, "gr": 1, "seed": 5})
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	while w.sw.n < 400:                               # a packed crowd: about 13 foes to every 64-unit square
		w.spawn_foe(Content.E.GRUNT + w.sw.n % 4, w.pp + Vector2(rng.randf_range(-200, 200), rng.randf_range(-150, 150)), 0, 0, 50.0)
	var a := _sep_check(w)
	# two boss-sized bodies in the crowd: their pushes come from separation's own pass for big bodies
	for k in 2:
		w.sw.add(Content.E.GRUNT, w.pp + Vector2(60.0 - 120.0 * k, 20.0), 1000.0, 0.0, [36.0, 44.0][k], 0.0, 0.0, Swarm.F_BOSS, 0)
	var b := _sep_check(w)
	ok(a[1] == 0 and b[1] == 0 and a[0] > 500 and b[2] > 10, "separation on its own fine grid matches the all-pairs definition for every swarm foe: %d pushes, then %d with two bosses in the crowd (%d of them by a boss); %d and %d differ by over 1e-3" % [a[0], b[0], b[2], a[1], b[1]])
	# the swarm's terrain step, inlined: bit-identical to 0.10.3's foe_move on moves through Act I's forest
	var fw := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 41})
	var T := fw.terrain
	var frng := RandomNumberGenerator.new()
	frng.seed = 7
	var moves := 0
	var fdiff := 0
	var pushed_by_props := 0
	var cases: Array = []
	for k in 6000:
		var p0 := fw.pp + Vector2(frng.randf_range(-1400, 1400), frng.randf_range(-1400, 1400))
		var step := Vector2.from_angle(frng.randf() * TAU) * (frng.randf_range(0.5, 3.0) if k % 5 != 0 else frng.randf_range(8.0, 40.0))
		var br := frng.randf_range(7.0, 18.0)
		cases.append([p0, p0 + step, br])
	for c in cases:
		var ref := _foe_move_ref(T, c[0], c[1], c[2])
		if T.props_resolve(c[1], c[2]) != c[1]: pushed_by_props += 1
		var got: Vector2 = T.foe_move(c[0], c[1], c[2])
		moves += 1
		if got != ref: fdiff += 1
	# Act V with its tide risen 20 units: cells reclassify live, shallows slow and deep water blocks
	var tw := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 41})
	var TT := tw.terrain
	TT.level = TT.level0 + 20.0
	var wet := 0
	for c in cases:
		var p5: Vector2 = tw.pp + (c[0] - fw.pp)
		var n5: Vector2 = tw.pp + (c[1] - fw.pp)
		if TT.is_liquid(p5): wet += 1
		if TT.foe_move(p5, n5, c[2]) != _foe_move_ref(TT, p5, n5, c[2]): fdiff += 1
		moves += 1
	ok(fdiff == 0 and pushed_by_props > 100 and TT.tide > 0.0 and wet > 200, "foe_move, one-step case and cell lookup inlined: identical to 0.10.3's on %d moves through Act I's forest and Act V under a risen tide (%d pushed by a prop, %d starting in water), %d differ" % [moves, pushed_by_props, wet, fdiff])
	if OS.get_environment("PERF_BENCH") != "":
		var tb := INF
		var tr := INF
		for round in 5:
			var t0 := Time.get_ticks_usec()
			for c in cases: T.foe_move(c[0], c[1], c[2])
			var t1 := Time.get_ticks_usec()
			for c in cases: _foe_move_ref(T, c[0], c[1], c[2])
			var t2 := Time.get_ticks_usec()
			tb = minf(tb, (t1 - t0) / float(cases.size()))
			tr = minf(tr, (t2 - t1) / float(cases.size()))
		print("  PERF foe_move: %.2f us a move (0.10.3: %.2f us)" % [tb, tr])
	if OS.get_environment("PERF_BENCH") != "":     # timing on the frozen crowd: best of 7 rounds of 60 calls
		var best := INF
		for round in 7:
			var t0 := Time.get_ticks_usec()
			for k in 60: w.sw.cpu_separation(w.grid, k % 2, w.pp, INF)
			best = minf(best, (Time.get_ticks_usec() - t0) / 60000.0)
		print("  PERF separation, %d foes: %.3f ms a call" % [w.sw.n, best])

## The 3D view's per-frame foe instance writer, optimised in 0.10.4, against the 0.10.3 code on a real frame: a
## campaign run through main.tscn with a mixed crowd (elites, a charging Ramshard, frozen, burning, poisoned).
func _perf_view_tests() -> void:
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	Diag.crashed_last = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	await get_tree().process_frame
	mn.start({"mode": "campaign", "stage": 0})
	var w: World = mn.world
	w.stats.set_source("t", [["max_hp", "add", 1e6]])
	w.hp = 1e6
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for k in 160:
		var kind: int = [Content.E.GRUNT, Content.E.RUNNER, Content.E.BRUTE, Content.E.SPITTER, Content.E.CHARGER][k % 5]
		var i := w.spawn_foe(kind, w.pp + Vector2(rng.randf_range(-400, 400), rng.randf_range(-260, 260)), 1 if k % 11 == 0 else 0)
		if i < 0: continue
		match k % 7:
			1: w.sw.set_freeze(i, 2.0)
			2: w.sw.set_burn(i, 3, 5.0, 1, 3.0)
			3: w.sw.pois[i] = 4.0
			4: w.sw.set_ai(i, 2, 0.4)
	for f in 6: await get_tree().process_frame
	var V: WorldView3D = mn.view3d
	var diff := 0
	var written := 0
	for k in V._foe_mm.size():
		var size: int = (V._start[k + 1] - V._start[k]) * WorldView3D.FOE_STRIDE
		if size == 0: continue
		var a := PackedFloat32Array()
		a.resize(size)
		var b := PackedFloat32Array()
		b.resize(size)
		var na: int = V._write_foes(a, k, w.sw, V.hero_p)
		var nb: int = _write_foes_ref(V, b, k, w.sw, V.hero_p)
		written += na
		if na != nb or a != b: diff += 1
	ok(diff == 0 and written > 100, "the 3D view's foe instances, swarm arrays read through locals: the same buffers as 0.10.3's writer for every kind (%d foes written, %d kinds differ)" % [written, diff])
	# R60: EnvFX._status_fx reads the swarm's arrays through locals: the same sparks, smoke and marks as 0.11.8's pass, two
	# frames (both halves of the crowd) from the same dice, with every status on some foes
	var ef: EnvFX = V.env_fx
	for i in w.sw.n:
		if i % 5 == 0: w.sw.chill_t[i] = 1.0
		if i % 6 == 0: w.sw.shock_t[i] = 1.0
		if i % 8 == 0: w.sw.bleed[i] = 1.0
		if i % 4 == 0: w.sw.flash[i] = 0.2
	var outs: Array = []
	for arm in 2:
		V.fx.s_n = 0
		ef.m_n = 0
		V.fx._marks.clear()
		V.fx._mark_head = 0
		seed(91)
		for f in 2:
			ef._frame = 10 + f
			if arm == 0: _r60_status_fx_ref(ef)
			else: ef._status_fx()
		var sn: int = V.fx.s_n
		outs.append([sn, V.fx.s_pos.slice(0, sn), V.fx.s_vel.slice(0, sn), V.fx.s_col.slice(0, sn), V.fx.s_size.slice(0, sn), V.fx.s_life.slice(0, sn),
			ef.m_n, ef.m_pos.slice(0, ef.m_n), ef.m_vel.slice(0, ef.m_n), ef.m_col.slice(0, ef.m_n), ef.m_size.slice(0, ef.m_n), str(V.fx._marks)])
	ok(outs[0] == outs[1] and int(outs[1][0]) > 40 and int(outs[1][6]) > 3 and V.fx._marks.size() > 0,
		"R60: the foes' status sparks and smoke, swarm arrays read through locals, are 0.11.8's (%d sparks, %d puffs, %d marks in two frames; the same: %s)" % [outs[1][0], outs[1][6], V.fx._marks.size(), str(outs[0] == outs[1])])
	# O7: the level-up cards are dealt one a frame; the screen is complete within four frames, and closed mid-deal
	# it adds nothing more
	w.pending = 1
	mn._on_level()
	var cards_now: int = mn.screens.find_children("*", "Button", true, false).size()
	for f in 4: await get_tree().process_frame
	var btns: Array = mn.screens.find_children("*", "Button", true, false)
	var arsenal: bool = mn.screens.find_children("*", "Label", true, false).any(func(l): return String((l as Label).text).to_lower().contains("arsenal"))
	ok(mn.state == "levelup" and cards_now >= 1 and btns.size() >= cards_now + 2 and arsenal,
		"the level-up deals its cards a frame each: %d card on the first frame, %d buttons and the arsenal after four" % [cards_now, btns.size()])
	mn.screens.close()
	mn.state = "play"
	w.pending = 1
	mn._on_level()
	mn.screens.close()
	mn.state = "play"
	w.pending = 0
	for f in 4: await get_tree().process_frame
	ok(mn.screens.get_child_count() == 0, "closed mid-deal, the level-up screen builds nothing more (%d children)" % mn.screens.get_child_count())
	ok(Diag.startup.begins_with("startup: the engine up at") and Diag.report_text().contains(Diag.startup),
		"a launch records when its first frames were drawn, and Copy report carries it (%s)" % Diag.startup.trim_prefix("startup: "))
	mn._free_world()                                  # the run's World holds reference cycles: dispose of it
	mn.queue_free()
	sv.data = keep

## 0.11.8's EnvFX._status_fx (R60 reads the swarm's arrays through locals).
func _r60_status_fx_ref(ef: EnvFX) -> void:
	var w: World = ef.w
	var view: WorldView3D = ef.view
	var _frame: int = ef._frame
	var sw := w.sw
	var r2 := (w.view_r + 40.0) * (w.view_r + 40.0)
	var fxv := view.fx
	# the element swatches (Content.el_col: the colour-blind option swaps them), lighter or darker per effect
	var c_burn := Content.el_col(Content.El.FIRE, w.colorblind)
	var c_chill := Color(Content.el_col(Content.El.COLD, w.colorblind).lerp(Color.WHITE, 0.35), 0.35)
	var c_pois := Color(Content.el_col(Content.El.CHAOS, w.colorblind).darkened(0.2), 0.4)
	var c_shock := Content.el_col(Content.El.LIGHT, w.colorblind).lerp(Color.WHITE, 0.4)
	var c_bleed := Content.el_col(Content.El.PHYS, w.colorblind).darkened(0.25)
	for i in range(_frame % 2, sw.n, 2):
		var p := sw.pos[i]
		if p.distance_squared_to(w.pp) > r2: continue
		if sw.flash[i] <= 0.099 and sw.burn[i] <= 0.0 and sw.chill_t[i] <= 0.0 and sw.pois[i] <= 0.0 and sw.shock_t[i] <= 0.0 and sw.bleed[i] <= 0.0: continue
		var h := view.ground_y(p) + sw.rad[i] * 1.6           # world height of the body's middle
		if sw.flash[i] > 0.099:                          # fresh hit: ichor sparks and sometimes a splatter
			fxv._spark(Vector3(p.x, h, p.y), Vector3(randf_range(-1, 1), randf_range(0.5, 1.4), randf_range(-1, 1)) * 140.0, Color(0.55, 0.05, 0.06), 0.35, 5.0)
			if randf() < 0.12: fxv._mark(p + Vector2(randf_range(-8, 8), randf_range(-8, 8)), sw.rad[i] * 0.7, 0)
		if sw.burn[i] > 0.0 and randf() < 0.35:
			fxv._spark(Vector3(p.x + randf_range(-6, 6), h, p.y + randf_range(-6, 6)), Vector3(randf_range(-10, 10), randf_range(40, 90), randf_range(-10, 10)), c_burn, 0.45, 9.0)
			if randf() < 0.25: ef.puff(Vector3(p.x, h + 10.0, p.y), Vector3(0, 35, 0), Color(0.12, 0.1, 0.1, 0.45), 1.2, 16.0)
		if sw.chill_t[i] > 0.0 and randf() < 0.12:
			ef.puff(Vector3(p.x, h - sw.rad[i] * 0.64, p.y), Vector3(randf_range(-12, 12), 6, randf_range(-12, 12)), c_chill, 0.9, 14.0, 0.3)
		if sw.pois[i] > 0.0 and randf() < 0.1:
			ef.puff(Vector3(p.x, h - sw.rad[i] * 0.8, p.y), Vector3(randf_range(-8, 8), 14, randf_range(-8, 8)), c_pois, 1.1, 15.0, 0.4)
		if sw.shock_t[i] > 0.0 and randf() < 0.15:
			fxv._spark(Vector3(p.x + randf_range(-10, 10), h + randf_range(-5, 8), p.y + randf_range(-10, 10)), Vector3(randf_range(-60, 60), randf_range(0, 60), randf_range(-60, 60)), c_shock, 0.12, 6.0)
		# Bleed: small dark drops that fall straight down from the body, and now and then a spot on the ground. It had
		# no particle at all, so it differed from Burn (embers popping up, smoke) by its glow's colour alone: on foes
		# in Act II 7.9 dE00 apart for deuteranopes, 6.9 for tritanopes
		if sw.bleed[i] > 0.0 and randf() < 0.3:
			fxv._spark(Vector3(p.x + randf_range(-5, 5), h - sw.rad[i] * 0.3, p.y + randf_range(-5, 5)), Vector3(randf_range(-6, 6), -90.0, randf_range(-6, 6)), c_bleed, 0.4, 5.0)
			if randf() < 0.06: fxv._mark(p + Vector2(randf_range(-6, 6), randf_range(-6, 6)), sw.rad[i] * 0.45, 0)

## 0.10.4 streaming (docs/OPTIMIZATION.md O6): what a chunk crossing costs the 3D view. The hero walks east
## through 8 chunks of Act I (the world ticking between crossings, as walking does), and each crossing frame's
## prop cells (WorldView3D._props) and terrain textures (_terrain_tex) are timed; PERF_BENCH=1 prints them.
func _stream_tests() -> void:
	print("== 0.10.4 streaming")
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	Diag.crashed_last = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	await get_tree().process_frame
	Entitlement.set_dev_unlock(true)
	mn.start({"mode": "campaign", "stage": int(OS.get_environment("STREAM_ACT")) if OS.get_environment("STREAM_ACT") != "" else 0})
	Entitlement.set_dev_unlock(false)
	var w: World = mn.world
	w.stats.set_source("t", [["max_hp", "add", 1e6]])
	w.hp = 1e6
	for f in 4: await get_tree().process_frame
	var V: WorldView3D = mn.view3d
	mn.set_process(false)                       # the walk below drives the world and the view itself
	V.set_process(false)
	var T := w.terrain
	var rows: Array = []
	while not V._prop_queue.is_empty(): V._props()     # the start's outer ring (the first frames build it)
	var gen0 := T.generated
	for k in 8:
		var x := (k + 1) * Terrain.CHUNK + 8.0
		# the walk up to the border: 90 ticks inside the chunk before (the world prefetches as it goes)
		w.pp = Vector2(x - Terrain.CHUNK * 0.5, 40.0)
		w.prev_pp = w.pp
		for i in 90: w.step(FixedStep.STEP)
		w.pp = Vector2(x, 40.0)
		w.prev_pp = w.pp
		var g := T.generated
		var t0 := Time.get_ticks_usec()
		V._terrain_tex(FixedStep.STEP)              # the frame's order: _camera (the textures), then _props
		var t1 := Time.get_ticks_usec()
		V._props()
		var t2 := Time.get_ticks_usec()
		# and the frames after it, while the crossing's queued cells are built (the worst of them)
		var after := 0.0
		for f in 8:
			var f0 := Time.get_ticks_usec()
			V._terrain_tex(FixedStep.STEP)
			V._props()
			after = maxf(after, (Time.get_ticks_usec() - f0) / 1000.0)
		rows.append([(t2 - t1) / 1000.0, (t1 - t0) / 1000.0, T.generated - g, after])
	# then back west over the same ground: the cells come from the cache (only their nodes are made)
	var back := 0.0
	for k in 4:
		var x := (7 - k) * Terrain.CHUNK - 8.0
		w.pp = Vector2(x + Terrain.CHUNK * 0.5, 40.0)
		w.prev_pp = w.pp
		for i in 30: w.step(FixedStep.STEP)
		w.pp = Vector2(x, 40.0)
		w.prev_pp = w.pp
		for f in 9:
			var f0 := Time.get_ticks_usec()
			V._terrain_tex(FixedStep.STEP)
			V._props()
			back = maxf(back, (Time.get_ticks_usec() - f0) / 1000.0)
	var props := 0.0
	var tex := 0.0
	var worst := 0.0
	var worst_after := 0.0
	var gen_in := 0
	for r in rows:
		props += r[0]
		tex += r[1]
		worst = maxf(worst, r[0] + r[1])
		worst_after = maxf(worst_after, r[3])
		gen_in += int(r[2])
	if OS.get_environment("PERF_BENCH") != "":
		print("  STREAM crossings %d: props %.2f ms, terrain textures %.2f ms a crossing (worst crossing %.2f ms; worst frame after one %.2f ms), %d chunks generated in crossing frames (%d in all)" % [
			rows.size(), props / rows.size(), tex / rows.size(), worst, worst_after, gen_in, T.generated - gen0])
		print("  STREAM walking back over 4 crossings: the worst frame %.2f ms (cells from the cache)" % back)
		print("  STREAM per crossing [props ms, textures ms, chunks generated, worst frame after]: " + str(rows.map(func(r): return [snappedf(r[0], 0.01), snappedf(r[1], 0.01), r[2], snappedf(r[3], 0.01)])))
	ok(rows.size() == 8 and V._prop_cells.size() == 25 and V._prop_queue.is_empty(), "the hero walks through 8 chunk crossings; 25 prop cells stand around it once the queue drains (%d)" % V._prop_cells.size())
	var want_cells := 0
	var cc := Vector2i(floori(w.pp.x / WorldView3D.CHUNK), floori(w.pp.y / WorldView3D.CHUNK))
	for c in V._prop_cells:
		if maxi(absi(c.x - cc.x), absi(c.y - cc.y)) <= 2: want_cells += 1
	ok(want_cells == 25, "and they are the 5 x 5 around the hero's chunk (%d of 25)" % want_cells)
	# a teleport (a run's start, a portal) builds the hero's chunk and its ring at once, the outer ring after
	w.pp = Vector2(50.0 * Terrain.CHUNK + 300.0, 7.0 * Terrain.CHUNK + 300.0)
	w.prev_pp = w.pp
	for dy in range(-3, 4):
		for dx in range(-3, 4): T.chunk(Vector2i(50 + dx, 7 + dy))
	V._terrain_tex(FixedStep.STEP)
	V._props()
	var core := 0
	for c in V._prop_cells:
		if maxi(absi(c.x - 50), absi(c.y - 7)) <= 1: core += 1
	ok(core == 9 and V._prop_queue.size() == 16, "a teleport: the 3 x 3 around the hero at once (%d), the outer 16 queued (%d)" % [core, V._prop_queue.size()])
	# cell_parts writes upright props straight into the buffers: the same as dress_chunk's transforms, batched
	# as 0.10.3's _build_cell did (rotation within float rounding, positions exact), on chunks of every act
	var worst_d := 0.0
	var bad := 0
	var inst := 0
	for k in 12:
		var c := Vector2i(50 + (k % 3) - 1, 7 + (k / 3) % 3 - 1)
		var got := V.cell_parts(c)
		var want := _cell_parts_ref(V, c)
		if got.size() != want.size():
			bad += 1
			continue
		for i in got.size():
			var a: PackedFloat32Array = got[i][3]
			var b2: PackedFloat32Array = want[i][3]
			if got[i][0] != want[i][0] or got[i][4] != want[i][4] or got[i][2] != want[i][2] or a.size() != b2.size():
				bad += 1
				continue
			inst += int(got[i][4])
			for j in a.size():
				var d := absf(a[j] - b2[j])
				if j % 4 == 3:
					if d != 0.0: bad += 1               # the origin column: exact
				else: worst_d = maxf(worst_d, d)
	ok(bad == 0 and worst_d == 0.0 and inst > 1000, "prop cells as one buffer a batch: the same batches and transforms as 0.10.3's per-instance writes (%d instances, %d differ)" % [inst, bad])
	var cached: Array = V._cell_data(Vector2i(50, 7))
	var again: Array = V._cell_data(Vector2i(50, 7))
	var fresh := V.cell_parts(Vector2i(50, 7))
	var same := cached == again and cached.size() == fresh.size()
	for i in mini(cached.size(), fresh.size()):
		if cached[i][3] != fresh[i][3] or cached[i][0] != fresh[i][0]: same = false
	ok(same and V._cell_cache.size() <= WorldView3D.CELL_CACHE, "a cached cell is the one cell_parts builds; the cache holds at most %d (%d)" % [WorldView3D.CELL_CACHE, V._cell_cache.size()])
	# chunk generation: every act's heights and types, the same as 0.10.3's _raw (its profile read per sample)
	var gdiff := 0
	var gen_us := 1e9
	for act in 5:
		var TT := Terrain.new(act, 77 + act, Content.TERRAIN[act])
		var t0 := Time.get_ticks_usec()
		for k in 6:
			var c := Vector2i(k - 3, (k * 7) % 5 - 2)
			var ch: Array = TT.chunk(c)
			var B := Terrain.CN + 2
			var x0 := c.x * Terrain.CHUNK - Terrain.CELL * 0.5
			var y0 := c.y * Terrain.CHUNK - Terrain.CELL * 0.5
			var hs: PackedFloat32Array = ch[0]
			for j in Terrain.CN:
				for i in Terrain.CN:
					var want := PackedFloat32Array([_raw_ref(TT, x0 + (i + 1) * Terrain.CELL, y0 + (j + 1) * Terrain.CELL)])[0]
					if hs[j * Terrain.CN + i] != want: gdiff += 1
		gen_us = minf(gen_us, float(Time.get_ticks_usec() - t0))
	ok(gdiff == 0, "terrain chunks of all five acts: heights identical to 0.10.3's (%d cells differ)" % gdiff)
	# O7: the prefetch builds a chunk in two slices of rows; the result is the chunk built at once
	var sdiff := 0
	var first_ms: Array = []
	var last_ms: Array = []
	var whole_ms: Array = []
	for act in 5:
		var TA := Terrain.new(act, 501 + act, Content.TERRAIN[act])
		var TB := Terrain.new(act, 501 + act, Content.TERRAIN[act])
		var at := Vector2(3.2, -1.7) * Terrain.CHUNK
		var guard := 0
		while guard < 400:
			var n0 := TB.generated
			var q0 := Time.get_ticks_usec()
			TB.prefetch(at, 2, 1)
			var ms := (Time.get_ticks_usec() - q0) / 1000.0
			(last_ms if TB.generated > n0 else first_ms).append(ms)
			guard += 1
			if TB.generated == 25: break
		for c in TB._chunks:
			var w0 := Time.get_ticks_usec()
			var a2: Array = TA.chunk(c)
			whole_ms.append((Time.get_ticks_usec() - w0) / 1000.0)
			var b2: Array = TB._chunks[c]
			if a2[0] != b2[0] or a2[1] != b2[1]: sdiff += 1
		if TB.generated != 25 or not TB._gen.is_empty(): sdiff += 100
	ok(sdiff == 0, "the prefetch builds each chunk in three slices, identical to one built at once (25 chunks a terrain, all five acts; %d differ)" % sdiff)
	if OS.get_environment("PERF_BENCH") != "":
		var pct := func(xs: Array, q: float) -> float:
			var ys := xs.duplicate()
			ys.sort()
			return ys[clampi(int(q * ys.size()), 0, ys.size() - 1)] if not ys.is_empty() else 0.0
		print("  PREFETCH a chunk at once: median %.2f ms, p95 %.2f | its first slices: median %.2f, p95 %.2f | its last (and the types): median %.2f, p95 %.2f" % [
			pct.call(whole_ms, 0.5), pct.call(whole_ms, 0.95), pct.call(first_ms, 0.5), pct.call(first_ms, 0.95), pct.call(last_ms, 0.5), pct.call(last_ms, 0.95)])
	if OS.get_environment("STREAM_PARTS") != "":         # one cell's build, in parts (best of 3 rounds of 10 chunks, terrain ready)
		var best := [1e9, 1e9, 1e9, 1e9]
		var items := 0
		for c in range(40, 50):
			for dy in range(2, 5):
				for dx in range(-1, 2): T.chunk(Vector2i(c + dx, dy))
		for round in 3:
			var us := [0.0, 0.0, 0.0, 0.0]
			items = 0
			for k in 10:
				var c := Vector2i(40 + k, 3)
				var a0 := Time.get_ticks_usec()
				var lay := PropLayout.chunk(c, w.stage, T, Quality.prop_density())
				var a1 := Time.get_ticks_usec()
				var lists := V.dress_chunk(c)
				var a2 := Time.get_ticks_usec()
				var parts := V.cell_parts(c)
				var a3 := Time.get_ticks_usec()
				var cell := V._build_cell(c)
				var a4 := Time.get_ticks_usec()
				us[0] += a1 - a0
				us[1] += a2 - a1
				us[2] += a3 - a2
				us[3] += a4 - a3
				items += lay.items.size()
				cell.free()
			for i in 4: best[i] = minf(best[i], us[i])
		print("  STREAM a cell (best of 3 x 10 fresh chunks): PropLayout.chunk %.2f ms, dress_chunk (layout + transforms) %.2f ms, cell_parts (+ batches, buffers) %.2f ms, _build_cell (all of it) %.2f ms, %d items" % [
			best[0] / 10000.0, best[1] / 10000.0, best[2] / 10000.0, best[3] / 10000.0, items / 10])
	# O7: the act's tyrant is loaded on a thread 45 s before it comes, and a pinnacle run's Herald from its start
	var tyr := Models.find_asset("bosses", "tyrant_%d" % w.stage)
	if tyr == "": tyr = Models.find_asset("bosses", "tyrant")
	V._preload_step()
	var early := V.ahead.has(tyr)
	w.t = Content.STAGE_TIME - 40.0
	var frames := 0
	while frames < 600:
		V._preload_step()
		if V.ahead.get(tyr) != null: break
		await get_tree().process_frame
		frames += 1
	ok(not early and V.ahead.get(tyr) is PackedScene, "the act's tyrant is not loaded at the start, and is loaded on a thread 45 s before it comes (%d frames)" % frames)
	var b0 := Time.get_ticks_usec()
	var probe := BossRig.new()
	V.add_child(probe)
	probe.build("tyrant", Color.WHITE, tyr.get_file().get_basename())
	var build_ms := (Time.get_ticks_usec() - b0) / 1000.0
	probe.free()
	if OS.get_environment("PERF_BENCH") != "": print("  PRELOAD a tyrant rig with its model preloaded: %.1f ms to build" % build_ms)
	# a rogue exile's three possible models from 30 s (Medium and High), the two it did not pick let go once it comes
	var cands: Array = WorldView3D.EXILE_MODELS.values().map(func(h): return Models.find_asset("heroes", h))
	w.t = 31.0
	frames = 0
	while frames < 900:
		V._preload_step()
		if cands.all(func(c): return V.ahead.get(c) != null): break
		await get_tree().process_frame
		frames += 1
	var all_in := cands.all(func(c): return V.ahead.get(c) is PackedScene)
	w.bosses.spawn_exile(false)
	w.director.exile_spawned = true
	V._preload_step()
	var picked := Models.find_asset("heroes", WorldView3D.EXILE_MODELS.get(w.bosses.exile_weapon, "warden"))
	var kept: Array = cands.filter(func(c): return V.ahead.has(c))
	ok(Quality.tier() == 0 or (all_in and kept == [picked]), "a rogue exile's three possible models load from 30 s (%d frames), and once it comes only its own is kept (%s)" % [frames, ", ".join(kept.map(func(c): return String(c).get_file()))])
	var e0 := Time.get_ticks_usec()
	var er := HeroRig.new()
	V.add_child(er)
	er.build(WorldView3D.EXILE_MODELS.get(w.bosses.exile_weapon, "warden"), Color("4a2a2a"))
	var exile_ms := (Time.get_ticks_usec() - e0) / 1000.0
	er.free()
	if OS.get_environment("PERF_BENCH") != "": print("  PRELOAD a rogue exile's rig with its model preloaded: %.1f ms to build (tier %d)" % [exile_ms, Quality.tier()])
	mn._free_world()
	Entitlement.set_dev_unlock(true)
	mn.start({"mode": "pinnacle"})
	Entitlement.set_dev_unlock(false)
	w = mn.world
	w.stats.set_source("t", [["max_hp", "add", 1e6]])
	var her := Models.find_asset("bosses", "herald")
	ok(not V.ahead.has(tyr), "a new run lets the last run's preloaded models go")
	frames = 0
	while frames < 600:
		V._preload_step()
		if V.ahead.get(her) != null: break
		await get_tree().process_frame
		frames += 1
	ok(V.ahead.get(her) is PackedScene, "a pinnacle run loads the Herald on a thread from its start (%d frames; it comes at 90 s)" % frames)
	# the Emberwitch's fire loops ship baked (tools/bake_loops.sh): loading them is not synthesizing 10 s of audio
	var sfx := get_node("/root/Sfx")
	for spec in [["fire_crackle", 4.0, false], ["fire_rumble", 6.0, true]]:
		sfx.streams.erase(spec[0])
		var f0 := Time.get_ticks_usec()
		var st: AudioStream = sfx._fire_loop(spec[0], spec[1], spec[2])
		var ms := (Time.get_ticks_usec() - f0) / 1000.0
		ok(st is AudioStreamOggVorbis and (st as AudioStreamOggVorbis).loop and absf(st.get_length() - float(spec[1])) < 0.05 and ms < 25.0,
			"the %s loop is the baked file, looping, %.2f s, loaded in %.1f ms" % [spec[0], st.get_length() if st != null else 0.0, ms])
	mn._free_world()
	mn.queue_free()
	sv.data = keep

## 0.10.3's prop batching (_build_cell: dress_chunk's transforms, grass by quarter), as [kind, mesh, AABB, buffer, n].
func _cell_parts_ref(V: WorldView3D, c: Vector2i) -> Array:
	var out := []
	var lists := V.dress_chunk(c)
	for kind in lists:
		var list: Array = lists[kind]
		if list.is_empty(): continue
		var mesh := Models.prop_mesh(kind, V.w.stage)
		if mesh == null: continue
		var parts := [list]
		var boxes := [AABB(Vector3(c.x * WorldView3D.CHUNK, -200.0, c.y * WorldView3D.CHUNK), Vector3(WorldView3D.CHUNK, 600.0, WorldView3D.CHUNK))]
		if WorldView3D.NEAR_ONLY.has(kind):
			parts = [[], [], [], []]
			boxes = []
			var half := WorldView3D.CHUNK * 0.5
			for q in 4:
				boxes.append(AABB(Vector3(c.x * WorldView3D.CHUNK + (q % 2) * half, -200.0, c.y * WorldView3D.CHUNK + (q / 2) * half), Vector3(half, 600.0, half)))
			for t in list:
				var o: Vector3 = (t as Transform3D).origin
				var qx := 1 if o.x - c.x * WorldView3D.CHUNK >= half else 0
				var qz := 1 if o.z - c.y * WorldView3D.CHUNK >= half else 0
				parts[qz * 2 + qx].append(t)
		for pi in parts.size():
			if (parts[pi] as Array).is_empty(): continue
			out.append([kind, mesh, boxes[pi], WorldView3D.tbuf(parts[pi]), (parts[pi] as Array).size()])
	return out

## 0.10.3's Terrain._raw: the act profile read per sample (the reference for the hoisted one).
func _raw_ref(T: Terrain, x: float, y: float) -> float:
	var prof := T.prof
	var amp: float = prof.get("amp", 80.0)
	var b := clampf(T._base.get_noise_2d(x, y) * 1.6, -1.0, 1.0)
	var h := b * amp
	var steps := int(prof.get("terraces", 0))
	if steps > 0:
		var u := (b * 0.5 + 0.5) * steps
		var f := u - floorf(u)
		var w := lerpf(0.035, 0.42, clampf(T._ramp.get_noise_2d(x, y) * 1.4 + 0.5, 0.0, 1.0))
		var s := smoothstep(0.5 - w, 0.5 + w, f)
		h = ((floorf(u) + s) / steps * 2.0 - 1.0) * amp
	var rw: float = prof.get("river", 0.0)
	if rw > 0.0:
		var rv := absf(T._river.get_noise_2d(x, y))
		var carve := smoothstep(rw, rw * 0.35, rv)
		h = lerpf(h, T.level0 - float(prof.get("river_depth", 26.0)), carve)
	h += T._detail.get_noise_2d(x, y) * float(prof.get("detail", 4.0))
	var d := sqrt(x * x + y * y)
	if d < T.flat_r + 220.0:
		h = lerpf(h, T.flat_h, smoothstep(T.flat_r + 220.0, T.flat_r, d))
	return h

## 0.10.3's WorldView3D._write_foes, kept as the reference the optimised one must match bit for bit.
func _write_foes_ref(V: WorldView3D, buf: PackedFloat32Array, k: int, sw: Swarm, pp: Vector2) -> int:
	var c := V._kind_col[k]
	var vc: PackedFloat32Array = V._vc[k]
	var authored := not vc.is_empty()
	var unit := V._foe_unit[k] if k < V._foe_unit.size() else 1.0
	var n := 0
	# the ground height goes into the instance transform (foe.gdshader does no terrain lookup): ground_y's
	# window lookup inlined, through locals, since this runs for every foe on screen every frame
	var hd := V._hd
	var hn := V._hn
	var hox := V._hox
	var hoz := V._hoz
	for v in range(V._start[k], V._start[k + 1]):
		var i := V._order[v]
		var p := V._ipos[i]
		var dpl := p.distance_to(pp)
		var f := sw.flags[i]
		var dir := (pp - p) / maxf(0.001, dpl)
		if (f & Swarm.F_GOBLIN) != 0: dir = -dir
		elif k == Content.E.CHARGER and sw.ai_s[i] == 2: dir = sw.dir[i]
		elif (f & Swarm.F_ALLY) != 0 and sw.dir[i] != Vector2.ZERO: dir = sw.dir[i]
		var gy := 0.0
		var fx := (p.x - hox) * WorldView3D.INV_CELL - 0.5
		var fz := (p.y - hoz) * WorldView3D.INV_CELL - 0.5
		if hn > 0 and fx >= 0.0 and fz >= 0.0 and fx < hn - 1 and fz < hn - 1:
			var ix := int(fx)
			var iz := int(fz)
			var kk := iz * hn + ix
			var ga := lerpf(hd[kk], hd[kk + 1], fx - ix)
			gy = lerpf(ga, lerpf(hd[kk + hn], hd[kk + hn + 1], fx - ix), fz - iz)
		else:
			gy = V.ground_y(p)
		var o := n * WorldView3D.FOE_STRIDE
		var s := sw.rad[i] * unit
		# basis columns: x = (dir.x, 0, dir.y) * s (model +X faces the heading), y = up * s, z = (-dir.y, 0, dir.x) * s
		buf[o] = dir.x * s; buf[o + 1] = 0.0; buf[o + 2] = -dir.y * s; buf[o + 3] = p.x
		buf[o + 4] = 0.0; buf[o + 5] = s; buf[o + 6] = 0.0; buf[o + 7] = gy
		buf[o + 8] = dir.y * s; buf[o + 9] = 0.0; buf[o + 10] = dir.x * s; buf[o + 11] = p.y
		# per-instance colour and custom data reach the GPU as 16-bit halves (exact integers only to
		# 2048): the seed rides in the colour's alpha, flags alone in custom.w, and the walk phase is
		# wrapped to whole cycles (it used to grow with time, and flag+256*seed decoded as random elite
		# and ally bits: the swarm sparkled with their rim glows)
		buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = float(sw.uid[i] % 64) / 63.0
		var moving := 0.0 if sw.freeze_t[i] > 0.0 else 1.0
		var ph := fposmod(V.time * (4.0 + sw.spd[i] * 0.05) * moving + float(sw.uid[i]) * 1.37, TAU * 8.0)
		if not authored:
			buf[o + 16] = ph
		else:
			# authored clips (vertex animation texture): spawn, then attack, then a flinch, else the walk
			# cycle; the value is the frame row, which the shader blends with the next one
			var age := V.w.t - sw.born[i]
			var ta := V.w.t - sw.atk_t[i]
			var th := V.w.t - sw.hit_at[i]
			if vc[13] > 0.0 and age * vc[14] < vc[13] - 1.0:
				buf[o + 16] = vc[12] + age * vc[14]
			elif vc[4] > 0.0 and ta * vc[5] < vc[4] - 1.0:
				buf[o + 16] = vc[3] + ta * vc[5]
			elif vc[7] > 0.0 and th * vc[8] * 1.6 < vc[7] - 1.0:
				buf[o + 16] = vc[6] + th * vc[8] * 1.6
			else:
				buf[o + 16] = vc[0] + fposmod(ph / TAU, 1.0) * vc[1]
		buf[o + 17] = maxf(0.0, sw.flash[i])
		buf[o + 18] = V._status_code(i)
		# the Emberwitch's Burn stacks ride over the flag bits (flags + 256 x stacks <= 1535, exact as a half);
		# foe.gdshader reads them back as burn_norm = stacks / 5 for the ember crust
		buf[o + 19] = float(f & 0xff) + 256.0 * float(sw.burn_stacks[i])
		n += 1
	return n


## 0.10.3's Terrain.foe_move, from the terrain's public helpers: the reference the inlined one must match.
func _foe_move_ref(T: Terrain, p: Vector2, np: Vector2, body_r: float) -> Vector2:
	var cp := T.cell_of(p)
	var t := T.cell_type(cp.x, cp.y)
	if t == Terrain.SHALLOW and not T.frozen.has(cp):
		np = p + (np - p) * 0.65
	if body_r <= 0.0 or not T.props_on:
		return np if T.cell_of(np) == cp else T._move_cells(p, np)
	var d := np - p
	if d.length_squared() <= body_r * body_r: return _foe_step_ref(T, p, np, body_r)
	var n := ceili(d.length() / body_r)
	var at := p
	for k in n:
		var q := _foe_step_ref(T, at, at + d / n, body_r)
		if q == at: break
		at = q
	return at

func _foe_step_ref(T: Terrain, p: Vector2, np: Vector2, body_r: float) -> Vector2:
	var q := np if T.cell_of(np) == T.cell_of(p) else T._move_cells(p, np)
	var r := T.props_resolve(q, body_r)
	if r != q and not T.passable(r) and T.passable(q): return p
	return r

## [pushes compared, pushes differing by over 1e-3, swarm foes a boss overlaps] for both parities, with and without
## the visibility cull, against the all-pairs definition (bosses ignore their own push, so only swarm foes count).
func _sep_check(w: World) -> Array:
	var sw := w.sw
	var compared := 0
	var differ := 0
	var by_boss := 0
	for par in [0, 1]:
		for vis in [INF, 160.0]:
			var ref := sw.sep.duplicate()
			var start: int = par
			for i in range(start, sw.n, 2):
				var p := sw.pos[i]
				if p.distance_squared_to(w.pp) > vis * vis:
					ref[i] = Vector2.ZERO
					continue
				var push := Vector2.ZERO
				for j in sw.n:
					if j == i: continue
					var dd := p.distance_squared_to(sw.pos[j])
					var rr := sw.rad[i] + sw.rad[j]
					if dd < rr * rr and dd > 0.0001:
						var dl := sqrt(dd)
						push += (p - sw.pos[j]) / dl * (rr - dl)
						if sw.rad[j] > Swarm.SEP_SMALL_R and par == 0 and vis == INF: by_boss += 1
				ref[i] = push * 6.0
			sw.cpu_separation(w.grid, par, w.pp, vis)
			for i in sw.n:
				if sw.rad[i] > Swarm.SEP_SMALL_R: continue
				if sw.sep[i].distance_to(ref[i]) > 1e-3: differ += 1
				elif ref[i] != Vector2.ZERO: compared += 1
	return [compared, differ, by_boss]

## 0.10.4 voice pacing (docs/OPTIMIZATION.md O5): a cast bark at most once a minute per exile, a streak bark every 30 s,
## no line of priority 0-2 again within 90 s (an escalation line within 180 s), story lines (priority 3) always.
func _pacing_tests() -> void:
	print("== 0.10.4 voice pacing")
	var vb := _voice_bank()
	var cd := float(vb.line("spark", "cast", 0).cooldown_s)
	# random cast barks, each tried just after the cue's cooldown: no line twice within REPEAT_S
	var said: Array = []
	var twice := 0
	for k in 8:
		var r := vb.say("spark", "cast")
		if bool(r.played):
			for e in said:
				if e[1] == String(r.id) and vb.now - float(e[0]) < VoiceBank.REPEAT_S: twice += 1
			said.append([vb.now, String(r.id)])
		vb.stop_now()
		vb.step(cd + 1.0)
	ok(cd >= 60.0 and twice == 0 and said.size() >= 6, "cast barks: a %.0f s cooldown, and in %d plays over %.0f s none repeats within %.0f s" % [cd, said.size(), vb.now, VoiceBank.REPEAT_S])
	# an escalation line (the Sparkcaller's second ricochet): once, then not again for 2 x REPEAT_S
	var esc := vb.escalation_variant("spark", "ricochet_2")
	vb.stop_now()
	vb.step(VoiceBank.REPEAT_S * 2.0 + 1.0)
	var e1 := vb.say("spark", "cast", esc)
	vb.stop_now()
	vb.step(cd + 1.0)
	var e2 := vb.say("spark", "cast", esc)
	vb.stop_now()
	vb.step(VoiceBank.REPEAT_S * 2.0)
	var e3 := vb.say("spark", "cast", esc)
	ok(esc >= 0 and bool(e1.played) and not bool(e2.played) and String(e2.get("reason", "")) == "repeat" and bool(e3.played),
		"an escalation line plays, is refused as a repeat %.0f s later, and plays again after %.0f s" % [cd + 1.0, VoiceBank.REPEAT_S * 2.0])
	# story lines are never held back as repeats: an exile's intro twice in a row
	vb.stop_now()
	var i1 := vb.say("ember", "intro", 0)
	vb.stop_now()
	var i2 := vb.say("ember", "intro", 0)
	ok(bool(i1.played) and bool(i2.played), "story lines (priority 3) always play: the Emberwitch's intro twice in a row")
	vb.stop_now()
	vb.queue_free()

## How often the voices speak in a real run: bot-played campaign acts (8 minutes, the boss at the end) for each
## exile, with the game's VoiceDirector and VoiceBank on the run's clock. Prints, per run, lines a minute by cue,
## the share of the time someone is speaking, the same line again within a minute, and the longest silence.
func _voice_sim() -> void:
	print("== voice frequency (bot-played acts)")
	var dt := 1.0 / 60.0
	for hero in 4:
		var w := _world({"mode": "campaign", "stage": hero % 3, "hero": hero, "seed": 300 + hero})
		var vb := _voice_bank()
		var vd := VoiceDirector.new()
		vd.manual_clock = true
		vd.bank = vb
		add_child(vd)
		vd.bind(w)
		var log: Array = []
		vb.line_started.connect(func(info): log.append([vb.now, String(info.id), String(info.cue), String(info.speaker), float(info.duration)]))
		var bot := Bot.new(w, 11 + hero)
		while not w.over and w.t < 480.0:
			bot.think()
			w.step(dt)
			vd.step(dt)
			vb.step(dt)
			if not w.whisper_offer.is_empty(): w.accept_bargain(Bot.bargain(w.whisper_offer, hero))
			while w.pending > 0: w.apply_choice(Bot.pick(w.make_choices(), w))
		var mins := maxf(0.01, w.t / 60.0)
		var by := {}
		var talk := 0.0
		var again := 0
		var last_at := {}
		var gap := 0.0
		var prev_end := 0.0
		for e in log:
			by[e[2]] = int(by.get(e[2], 0)) + 1
			talk += e[4]
			if last_at.has(e[1]) and e[0] - float(last_at[e[1]]) < 60.0:
				again += 1
				if OS.get_environment("VOICE_SIM_REPEATS") != "": print("    repeat %s after %.0f s" % [e[1], e[0] - float(last_at[e[1]])])
			last_at[e[1]] = e[0]
			gap = maxf(gap, e[0] - prev_end)
			prev_end = e[0] + e[4]
		gap = maxf(gap, w.t - prev_end)
		print("  %s, act %d, %.1f min%s: %d lines, %.1f a minute, speaking %.0f%% of the time, %d repeats within a minute, longest silence %.0f s" % [
			Content.HEROES[hero].name, w.stage + 1, mins, (" (died)" if w.over and not w.won else ""), log.size(), log.size() / mins, 100.0 * talk / maxf(1.0, w.t), again, gap])
		print("    by cue: " + ", ".join(by.keys().map(func(k): return "%s %.1f/min" % [k, by[k] / mins])))
		vd.unbind()
		vd.queue_free()
		vb.queue_free()

## The gate's drop-in check (tools/gate_check.py): a clip encoded by tools/gen_voices.py at a real line's path
## (narrator act_0), imported by Godot, must play instead of the chime at its own length, never looping.
func _voice_dropin_tests() -> void:
	print("== voice drop-in")
	var vb := _voice_bank()
	var ln := vb.line("narrator", "act_0", 0)
	var r := vb.say("narrator", "act_0", 0)
	var st: AudioStream = vb.active_player().stream if vb.active_player() != null else null
	ok(bool(r.using_pack) and st is AudioStreamOggVorbis and absf(float(r.duration) - st.get_length()) < 0.001 and not (st as AudioStreamOggVorbis).loop,
		"%s plays instead of the chime at its real length (%.2f s; the estimate is %.1f s), never looping" % [ln.get("file", "?"), float(r.duration), float(ln.get("duration_fallback_s", 0.0))])
	vb.step(float(r.duration) + 0.01)
	ok(not vb.is_speaking(), "and the line ends when the clip does")
	vb.queue_free()

func _height_tests() -> void:
	print("== heights in the 3D view")
	var w := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 41})
	w.stats.set_source("t", [["max_hp", "add", 1e6]]); w.hp = 1e6
	var T := w.terrain
	# a walkable spot with real hills around it: the height spans more than 40 units within 300
	var spot := w.pp
	var best := 0.0
	for r in range(0, 3000, 150):
		for a in 12:
			var c := Vector2.from_angle(TAU * a / 12.0) * r
			if not T.passable(c): continue
			var lo := INF
			var hi := -INF
			for k in 16:
				var h := T.height(c + Vector2.from_angle(TAU * k / 16.0) * 300.0)
				lo = minf(lo, h); hi = maxf(hi, h)
			if hi - lo > best:
				best = hi - lo
				spot = c
		if best > 40.0: break
	w.pp = spot
	var v := WorldView3D.new()
	add_child(v)
	v.bind(w)
	v._process(1.0 / 60.0)                 # composes the height window around the hero
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var worst := 0.0
	var lo2 := INF
	var hi2 := -INF
	var pts := PackedVector2Array()
	for k in 3000:
		var p := spot + Vector2(rng.randf_range(-1400, 1400), rng.randf_range(-1400, 1400))
		pts.append(p)
		var hb := T.height(p)
		worst = maxf(worst, absf(v.ground_y(p) - hb))
		lo2 = minf(lo2, hb); hi2 = maxf(hi2, hb)
	ok(worst < 0.01 and hi2 - lo2 > 40.0, "ground_y() equals Terrain.height() on hilly ground (max difference %.4f over a %.0f-unit height range)" % [worst, hi2 - lo2])
	var t0 := Time.get_ticks_usec()
	var acc := 0.0
	for p in pts: acc += v.ground_y(p)
	var t1 := Time.get_ticks_usec()
	for p in pts: acc += T.height(p)
	var t2 := Time.get_ticks_usec()
	print("  ground_y %.2f us a call, Terrain.height %.2f us a call" % [float(t1 - t0) / pts.size(), float(t2 - t1) / pts.size()])
	ok(t1 - t0 < t2 - t1, "and is cheaper than asking the simulation")
	# foes: the ground height is in each instance's transform (row-major 3x4: element 7 is the y origin)
	for k in 60: w.spawn_foe(Content.E.GRUNT + k % 5, spot + Vector2.from_angle(k * 0.7) * (90.0 + 4.0 * k), 0, 0, 50.0)
	for k in 30: w.add_gem(spot + Vector2.from_angle(k * 1.3) * (60.0 + 7.0 * k), 1.0)
	for k in 90: w.step(1.0 / 60.0)          # the hero's weapons fire; shots, kills, bursts and debris follow
	for k in 3:                              # and a few shots of each side placed over the slopes
		var pr := World.Proj.new()
		pr.pos = spot + Vector2.from_angle(k * 2.1) * 150.0; pr.vel = Vector2(300, 40); pr.life = 2.0
		w.projs.append(pr)
		var es := World.Proj.new()
		es.pos = spot + Vector2.from_angle(k * 2.1 + 1.0) * 170.0; es.vel = Vector2(-200, 60); es.life = 2.0; es.r = 6.0
		w.eshots.append(es)
	v._process(1.0 / 60.0)
	var checked := 0
	var bad := 0
	for kind in v._foe_mm.size():
		if kind >= v._fbk.size(): continue
		var buf: PackedFloat32Array = v._fbk[kind]
		for j in range(v._start[kind], v._start[kind + 1]):
			var o := (j - v._start[kind]) * WorldView3D.FOE_STRIDE
			checked += 1
			if absf(buf[o + 7] - v.ground_y(w.sw.pos[v._order[j]])) > 0.01: bad += 1
	ok(checked >= 20 and bad == 0, "every drawn foe stands at ground_y() (%d checked, %d off)" % [checked, bad])
	var fx := v.fx
	var pn := mini(w.projs.size(), 800)
	var pbad := 0
	for k in pn:
		if absf(fx._pb[k * 20 + 7] - (v.ground_y(w.projs[k].pos) + 16.0)) > 0.01: pbad += 1
	ok(pn > 0 and pbad == 0, "hero shots fly 16 above the ground under them (%d shots)" % pn)
	var ebad := 0
	for j in w.eshots.size():                # the shot layer (FX3D.esh_mm): one quad per enemy shot
		if absf(fx._eb[j * 20 + 7] - (v.ground_y(w.eshots[j].pos) + 14.0)) > 0.01: ebad += 1
	ok(w.eshots.size() > 0 and ebad == 0, "enemy shots fly 14 above the ground under them (%d shots)" % w.eshots.size())
	var gbad := 0
	var gn := 0
	for i in w.gem_n:
		if w.gem_pos[i].distance_to(w.pp) > w.view_r + 40.0: continue
		var y := fx._gemb[gn * 20 + 7] - v.ground_y(w.gem_pos[i])
		if y < 7.4 or y > 12.6: gbad += 1
		gn += 1
	ok(gn > 0 and gbad == 0, "XP crystals bob 7.5 to 12.5 above the ground (%d crystals)" % gn)
	# debris: thrown, it lands and rests on the ground under it, never inside a slope
	var dpos := spot + Vector2(40, 0)
	for k in 12:
		fx._debris(Vector3(dpos.x, v.ground_y(dpos) + 20.0, dpos.y), Vector3(randf_range(-1, 1), 1.2, randf_range(-1, 1)) * 200.0, Color.GRAY, 5.0, 1.5)
	var dbad := 0
	for f in 60:
		fx._sim_debris(1.0 / 60.0)
		for i in fx.d_n:
			var p3: Vector3 = fx.d_pos[i]
			if p3.y < v.ground_y(Vector2(p3.x, p3.z)) + fx.d_size[i] * 0.3 - 0.01: dbad += 1
	ok(fx.d_n > 0 and dbad == 0, "debris never sinks below the ground under it (%d chips, 60 frames)" % fx.d_n)
	# sparks from a hit burst start 10 above the ground there; lights are world positions
	var bp := spot + Vector2(-70, 30)
	var s0 := fx.s_n
	w.bursts.append([bp, Color(1, 0.5, 0.2), 3, 100.0])
	fx._consume_feed()
	ok(fx.s_n > s0 and absf(fx.s_pos[fx.s_n - 1].y - (v.ground_y(bp) + 10.0)) < 0.01, "hit sparks start 10 above the ground at the hit")
	var lbad := 0
	var cands := fx.light_candidates()
	for c in cands:
		var lp: Vector3 = c[0]
		if lp.y < v.ground_y(Vector2(lp.x, lp.z)) - 0.01: lbad += 1
	ok(lbad == 0, "dynamic light candidates are above the ground (%d candidates)" % cands.size())
	v.queue_free()

## Drawing between ticks: World snapshots positions at the start of each tick, Main hands the view
## FixedStep.alpha(), and the view draws prev.lerp(now, alpha).
func _interp_tests() -> void:
	print("== interpolation between ticks")
	var w := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 51})
	w.stats.set_source("t", [["max_hp", "add", 1e6]]); w.hp = 1e6
	w.weapons.clear()
	var i := w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(300, 0), 0, 0, 50.0)
	ok(w.sw.prev[i] == w.sw.pos[i], "a new foe starts with its previous position where it spawned")
	w.in_move = Vector2.RIGHT
	for k in 20: w.step(FixedStep.STEP)
	var before := w.pp
	var fpos := w.sw.pos[i]
	w.step(FixedStep.STEP)
	ok(w.prev_pp == before and w.pp != before, "each tick keeps where the hero stood at its start")
	ok(w.sw.prev[i] == fpos, "and where each foe stood")
	# removing a foe moves the last one into its slot, previous position included
	var j := w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(-300, 40), 0, 0, 50.0)
	w.step(FixedStep.STEP)
	var lastp := w.sw.prev[w.sw.n - 1]
	var last_uid := w.sw.uid[w.sw.n - 1]
	w.sw.remove(i)
	var moved := w.sw.index_of(last_uid)
	ok(j >= 0 and w.sw.prev[moved] == lastp, "a foe moved to another slot keeps its previous position")
	# the view's lerp, and its teleport guard
	var v := WorldView3D.new()
	add_child(v)
	v.bind(w)
	v.alpha = 0.5
	v._process(1.0 / 60.0)
	ok(v.hero_p.distance_to((w.prev_pp + w.pp) * 0.5) < 0.001, "at alpha 0.5 the hero is drawn halfway between the last two ticks")
	ok(v.lerp_pos(Vector2.ZERO, Vector2(500, 0)) == Vector2(500, 0), "a jump of 500 in one tick is drawn where it landed (teleport)")
	# a 120 Hz display: one tick every other frame. Drawn at the latest tick, the walking hero stood still on
	# every other frame; drawn between ticks it moves an even amount every frame
	var m := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 52})
	m.stats.set_source("t", [["max_hp", "add", 1e6]]); m.hp = 1e6
	m.in_move = Vector2.RIGHT
	for k in 30: m.step(FixedStep.STEP)              # up to full walking speed
	var clock := FixedStep.new()
	var last_drawn := m.pp
	var last_raw := m.pp
	var steps_drawn: Array[float] = []
	var steps_raw: Array[float] = []
	for f in 120:
		var n := clock.advance(1.0 / 120.0)
		for k in n: m.step(FixedStep.STEP)
		var drawn := m.prev_pp.lerp(m.pp, clock.alpha())
		steps_drawn.append(drawn.x - last_drawn.x)
		steps_raw.append(m.pp.x - last_raw.x)
		last_drawn = drawn
		last_raw = m.pp
	steps_drawn = steps_drawn.slice(4)
	steps_raw = steps_raw.slice(4)
	var still_raw := steps_raw.filter(func(d): return absf(d) < 0.001).size()
	var still_drawn := steps_drawn.filter(func(d): return absf(d) < 0.001).size()
	ok(still_raw >= 50 and still_drawn == 0 and steps_drawn.max() < steps_drawn.min() * 1.3,
		"at 120 Hz the drawn hero moves every frame (%d of %d frames stood still at the latest tick, %d between ticks; per-frame step %.2f to %.2f)" % [still_raw, steps_raw.size(), still_drawn, steps_drawn.min(), steps_drawn.max()])
	v.queue_free()

## Packed vertex animation (tools/vat_pack.py, SVA3): every foe kind and act variant loads, with all five
## clips inside its rows and played at 12 fps or more (the spawn clips were baked at 6 and stay so); the
## positions are RGBA8 texels that decode (as foe.gdshader's vat_p does) to points inside their box.
func _vat_tests() -> void:
	print("== packed vertex animation")
	var files := 0
	var bad: Array[String] = []
	var d := DirAccess.open("res://models/foes")
	for f in d.get_files():
		if not f.ends_with(".vat"): continue
		files += 1
		var kind := f.get_basename()
		var parts := kind.split("_")
		var vat := Models.foe_vat(parts[0], int(parts[1]) if parts.size() > 1 else -1)
		if vat.is_empty():
			bad.append(kind + ": did not load"); continue
		var rows: int = vat.rows
		var tex: ImageTexture = vat.pos
		if tex.get_width() != int(vat.verts) or tex.get_height() != rows: bad.append(kind + ": texture size")
		var img := tex.get_image()
		var vmin: Vector3 = vat.vmin
		var vext: Vector3 = vat.vext
		if img.get_format() != Image.FORMAT_RGBA8 or (vat.nrm as ImageTexture).get_image().get_format() != Image.FORMAT_RG8: bad.append(kind + ": texture formats")
		# the box spans every clip: at least most of the standing mesh, at most three of its heights (a spawn
		# rises from up to a body and a half below the ground: the KayKit skeletons' grave rise is 2.4)
		var mh := Models.foe_mesh(parts[0], int(parts[1]) if parts.size() > 1 else -1).get_aabb().size.y
		if vext.y < mh * 0.7 or vext.y > mh * 3.0: bad.append(kind + ": box height %.2f for a mesh %.2f tall" % [vext.y, mh])
		var lo_y := INF
		var hi_y := -INF
		for k in 64:
			var c8 := img.get_pixel(int(k * 37) % img.get_width(), int(k * 11) % rows)
			var a := roundi(c8.a * 255.0)
			var q := Vector3(roundi(c8.r * 255.0) * 4 + (a & 3), roundi(c8.g * 255.0) * 4 + ((a >> 2) & 3), roundi(c8.b * 255.0) * 4 + (a >> 4))
			var p := vmin + q / 1023.0 * vext
			lo_y = minf(lo_y, p.y); hi_y = maxf(hi_y, p.y)
			if p.x < vmin.x - 1e-4 or p.x > vmin.x + vext.x + 1e-4 or p.z < vmin.z - 1e-4 or p.z > vmin.z + vext.z + 1e-4: bad.append(kind + ": texel outside its box")
		if hi_y - lo_y < vext.y * 0.2: bad.append(kind + ": sampled points span %.2f of %.2f" % [hi_y - lo_y, vext.y])
		var c: PackedFloat32Array = vat.clips
		for si in Models.VAT_SLOTS.size():
			var first := c[si * 3]; var n := c[si * 3 + 1]; var fps := c[si * 3 + 2]
			var slot: String = Models.VAT_SLOTS[si]
			if n < 2 or first + n + 1 > rows: bad.append("%s %s: rows %d..%d of %d" % [kind, slot, first, first + n, rows])
			if fps < (5.9 if slot == "spawn" else 11.9): bad.append("%s %s: %.1f fps" % [kind, slot, fps])
	ok(files >= 11 and bad.is_empty(), "all %d foe animations load, five clips each, at 12 fps or more%s" % [files, ("  " + "; ".join(bad)) if not bad.is_empty() else ""])

## Every world _world() makes, disposed before the runner quits: a World's bosses and director point back at
## it, so one left undisposed (and its terrain, swarm and generators) outlives the run as a reference cycle.
## Mid-game intensity (docs/superpowers plan 2026-12-05): the sim knows the visible ground polygon, so foes spawn just past
## it and the screen-wide picks (Skyfall, Meteor, the Absolute Zero / Cataclysm ults) choose only foes the player can see.
func _poly(hx: float, hy: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-hx, -hy), Vector2(hx, -hy), Vector2(hx, hy), Vector2(-hx, hy)])

## Distance from p to the polygon (0 inside), over its edges.
func _poly_dist(poly: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best

func _intensity_tests() -> void:
	print("== mid-game intensity: the visible area")
	var w := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 5})
	# default: the 16:9 rectangle whose half diagonal is VIEW_R_DEFAULT
	ok(w.view_poly.size() == 4 and absf(w.view_poly[1].x - 557.8) < 0.5 and absf(w.view_poly[2].y - 313.8) < 0.5, "default view polygon is the 16:9 rectangle (%s)" % str(w.view_poly))
	ok(w.on_screen(Vector2(500, 0)) and not w.on_screen(Vector2(600, 0)) and w.on_screen(Vector2(600, 0), 50.0), "on_screen: inside, outside, and the margin grows the polygon")
	# portrait polygon (half extents 300 x 650): edge_point lands 30 past the exited edge's line
	w.set_view(_poly(300, 650))
	w.pp = Vector2(40, -25)
	var bad := 0
	var worst_edge := 0.0
	for k in 64:
		var a := TAU * (k + 0.37) / 64.0
		var d := Vector2(cos(a), sin(a))
		var q := w.edge_point(d, 30.0) - w.pp
		var edge_d := 0.0                                        # distance past the exited edge's line = the largest outward offset
		edge_d = maxf(maxf(q.x - 300.0, -300.0 - q.x), maxf(q.y - 650.0, -650.0 - q.y))
		var pd := _poly_dist(w.view_poly, q)
		worst_edge = maxf(worst_edge, absf(edge_d - 30.0))
		if w.on_screen(w.pp + q) or absf(edge_d - 30.0) > 1.0 or pd < 29.0: bad += 1
	ok(bad == 0, "edge_point: 64 directions, off screen, 30 +-1 past the exited edge's line (bad %d, worst %.2f)" % [bad, worst_edge])
	var z := w.edge_point(Vector2.ZERO, 30.0) - w.pp
	var u := w.edge_point(Vector2(0, -7.0), 30.0) - w.pp
	ok(not w.on_screen(w.pp + z) and absf(u.y + 680.0) < 1.0 and absf(u.x) < 1.0, "edge_point: a zero dir picks a direction, a long dir is normalised (%s)" % str(u))
	# ring_point: off screen and close to the polygon
	w.terrain = null
	var far := 0
	var inside := 0
	for k in 200:
		var rp := w.ring_point()
		if w.on_screen(rp): inside += 1
		if _poly_dist(w.view_poly, rp - w.pp) > 60.0: far += 1
	ok(inside == 0 and far == 0, "ring_point on the portrait polygon: 200 points, none on screen (%d), all within 60 (%d too far)" % [inside, far])
	# with real terrain (lakes at the edge): still off screen
	var wt := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 11})
	wt.set_view(_poly(300, 650))
	var tin := 0
	for k in 300:
		if wt.on_screen(wt.ring_point()): tin += 1
	ok(tin == 0, "ring_point with terrain: none of 300 lands on screen (%d)" % tin)
	# (a) the view replaced mid-run by a larger polygon (the boss zoom): new spawns clear the NEW polygon
	wt.set_view(_poly(520, 1100))
	var zin := 0
	for k in 300:
		if wt.on_screen(wt.ring_point()): zin += 1
	ok(zin == 0, "set_view mid-run to a larger polygon: ring_point stays off the new one (%d on screen)" % zin)
	# (b) a 20:9 phone, rectangle and a perspective trapezoid
	var tall := PackedVector2Array([Vector2(-330, -900), Vector2(330, -900), Vector2(190, 520), Vector2(-190, 520)])
	for poly in [_poly(250, 556), tall]:
		w.set_view(poly)
		w.pp = Vector2.ZERO
		var n_in := 0
		var n_far := 0
		for k in 200:
			var rp := w.ring_point()
			if w.on_screen(rp): n_in += 1
			if _poly_dist(poly, rp) > 90.0: n_far += 1   # oblique rays near a corner slide up to extra / 0.4 along the edge
		ok(n_in == 0 and n_far == 0, "ring_point on a 20:9 polygon %s: none on screen (%d), all within 90 (%d)" % [str(poly[2]), n_in, n_far])
	# (c) a degenerate polygon (all four points equal, or fewer than 4 points) keeps the previous one
	w.set_view(_poly(300, 650))
	w.set_view(PackedVector2Array([Vector2(5, 5), Vector2(5, 5), Vector2(5, 5), Vector2(5, 5)]))
	w.set_view(PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10)]))
	ok(w.view_poly.size() == 4 and w.view_poly[1] == Vector2(300, -650) and w.on_screen(Vector2(290, 600)), "set_view ignores a degenerate polygon and keeps the last good one")
	# the sim must survive a polygon that excludes the hero (the camera glitched): no crash, still returns a point
	w.set_view(PackedVector2Array([Vector2(100, 100), Vector2(200, 100), Vector2(200, 200), Vector2(100, 200)]))
	var odd := w.ring_point()
	ok(odd.is_finite(), "ring_point with the hero outside the polygon still returns a point")
	# WorldView3D's missed-ray fallback: a ray that never reaches the ground takes the 1400 hit along its ground direction
	var h1 := WorldView3D.ground_hit(Vector3(0, 600, 0), Vector3(0, -0.5, -0.5).normalized(), Vector2.ZERO)
	ok(absf(h1.y + 600.0) < 0.5 and absf(h1.x) < 0.5, "ground_hit: a ray that reaches the ground hits y=0 (%s)" % str(h1))
	var h2 := WorldView3D.ground_hit(Vector3(10, 600, 0), Vector3(0.6, 0.3, 0.74).normalized(), Vector2(10, 0))
	ok(absf(h2.length() - 1400.0) < 0.5 and h2.x > 0.0 and h2.y > 0.0, "ground_hit: a ray that misses uses the 1400 hit along its ground direction (%s)" % str(h2))
	var h3 := WorldView3D.ground_hit(Vector3(0, 600, 0), Vector3(0, 1, 0), Vector2.ZERO)
	ok(absf(h3.length() - 1400.0) < 0.5, "ground_hit: a straight-up ray still yields a finite 1400 point (%s)" % str(h3))
	var h4 := WorldView3D.ground_hit(Vector3(0, 600, 0), Vector3(0, -0.02, -1).normalized(), Vector2.ZERO)
	ok(h4.length() <= 1400.5, "ground_hit: a grazing ray's far hit is capped at 1400 (%s)" % str(h4))
	# Skyfall picks only foes on screen: one on screen, one off a portrait screen but inside view_r * 0.85
	var ws := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 9})
	ws.set_view(_poly(300, 650))
	ws.view_r = 716.0
	ws.pp = Vector2.ZERO
	var near_i := ws.spawn_foe(Content.E.GRUNT, Vector2(60, 40))
	var off_i := ws.spawn_foe(Content.E.GRUNT, Vector2(600, 0))
	ws.sw.hp[near_i] = 1.0e7
	ws.sw.hp[off_i] = 1.0e7
	ws.sw.pos[off_i] = Vector2(600, 0)
	ws.grid.build(ws.sw)
	if not ws.wlocal.has("storm"): ws.wlocal["storm"] = Stats.new()
	var sdef: Dictionary = Content.WEAPONS.storm.lv[0]
	var off_hp := float(ws.sw.hp[off_i])
	var near_hp := float(ws.sw.hp[near_i])
	var cast_ok := true
	for k in 50:
		cast_ok = ws._storm(sdef, 1.0) and cast_ok
	ok(cast_ok and float(ws.sw.hp[off_i]) == off_hp and float(ws.sw.hp[near_i]) < near_hp, "Skyfall: 50 casts never target the foe off screen (off hp unchanged %s, on-screen foe hit %s)" % [str(float(ws.sw.hp[off_i]) == off_hp), str(float(ws.sw.hp[near_i]) < near_hp)])
	# Meteor likewise
	ws.wlocal["meteor"] = Stats.new() if not ws.wlocal.has("meteor") else ws.wlocal["meteor"]
	var mdef: Dictionary = Content.WEAPONS.meteor.lv[0]
	ws.meteors.clear()
	for k in 50: ws._meteor(mdef, 1.0)
	var m_off := 0
	for m in ws.meteors:
		if (m[1] as Vector2).distance_to(Vector2(600, 0)) < 5.0: m_off += 1
	ok(ws.meteors.size() > 0 and m_off == 0, "Meteor: %d marks over 50 casts, none on the off-screen foe (%d)" % [ws.meteors.size(), m_off])
	# the Shard Nova pickup likewise (final review, Minor 5): its blast reaches view_r, but only foes on screen, as the
	# Absolute Zero and Cataclysm ults do
	var nk_off := float(ws.sw.hp[off_i])
	var nk_near := float(ws.sw.hp[near_i])
	ws.grid.build(ws.sw)
	ws.collect({"k": "nuke", "pos": ws.pp})
	ok(ws.sw.pos[off_i].distance_to(ws.pp) < ws.view_r and float(ws.sw.hp[off_i]) == nk_off and float(ws.sw.hp[near_i]) < nk_near,
		"Shard Nova pickup: spares the foe off screen inside its reach (off hp unchanged %s, on-screen foe hit %s)" % [str(float(ws.sw.hp[off_i]) == nk_off), str(float(ws.sw.hp[near_i]) < nk_near)])

	# ---- supply follows kills, packs from a front, the cap
	print("== mid-game intensity: kill-matched supply")
	var wk := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 21})
	wk.terrain = null
	wk.t = 130.0
	wk.director.phase = Director.Phase.BUILD
	wk.director.phase_t = 100.0                                  # Build at its full 1.4
	var base_rate := wk.spawn_rate()
	for k in 30:                                                  # 30 kills, one each 0.1 s, the average decaying between
		wk._note_kill()
		wk._decay_kill_rate(0.1)
	var kr := wk.kill_rate()
	ok(absf(kr - 2.6) < 0.1, "kill_rate: 30 kills over 3 s give the closed form ~2.6 (%.3f)" % kr)
	var want := kr * World.DEMAND_K * wk.director.rate_mult() * Moon.spawn_mult(wk.moon)
	ok(absf((wk.spawn_rate() - base_rate) - want) <= 0.01 * want, "spawn_rate rises by kill_rate x DEMAND_K x rate_mult (%.3f vs %.3f)" % [wk.spawn_rate() - base_rate, want])
	var build_add := wk.spawn_rate() - base_rate
	wk.director.phase = Director.Phase.RELAX
	var relax_base := (1.4 + wk.rt() * 0.045) * 0.45 * Moon.spawn_mult(wk.moon)
	ok(absf((wk.spawn_rate() - relax_base) - build_add * 0.45 / 1.4) <= 0.01 * build_add, "Relax scales the demand term by 0.45 (%.3f)" % (wk.spawn_rate() - relax_base))
	# pre-120: the 0.11.8 formula and no packs
	var wp := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 22})
	wp.terrain = null
	wp.t = 100.0
	wp.swarm_t = 1.0e9                                            # the 40 s runner swarm is not the trickle
	wp._note_kill(); wp._note_kill(); wp._note_kill()
	ok(absf(wp.spawn_rate() - (1.4 + wp.rt() * 0.045) * wp.director.rate_mult() * Moon.spawn_mult(wp.moon)) < 1.0e-6, "t < 120: spawn_rate is the 0.11.8 formula, no demand term")
	var max_burst := 0
	var prev_n := wp.sw.n
	for k in 600:                                                 # 10 s at t < 120
		wp.t = 100.0 + k / 60.0
		wp._spawn(1.0 / 60.0)
		max_burst = maxi(max_burst, wp.sw.n - prev_n)
		prev_n = wp.sw.n
	ok(max_burst <= 1 and wp.alive_target() == 0, "t < 120: foes arrive one at a time, no alive floor (max burst %d)" % max_burst)
	# alive_target and the cap
	var wc := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 23})
	wc.t = 200.0
	ok(wc.foe_cap() == 400, "Act V cap is 400 at t 200 (%d)" % wc.foe_cap())
	wc.t = 60.0
	ok(wc.foe_cap() == 290, "R28: Act V cap is the 0.11.8 290 at t 60 (%d)" % wc.foe_cap())
	ok(wc.alive_target() == 0, "alive_target is 0 at t 60")
	wc.t = 120.0
	ok(wc.alive_target() == int(400 * 0.40), "alive_target is 40%% of the cap at t 120 (%d)" % wc.alive_target())
	wc.t = 360.0
	ok(wc.alive_target() == int(400 * 0.85), "alive_target is 85%% of the cap at t 360 (%d)" % wc.alive_target())
	var w1 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 24})
	w1.t = 200.0
	ok(w1.foe_cap() == 240, "Act I cap is 240 at t 200")
	w1.t = 60.0
	ok(w1.foe_cap() == 190, "R28: Act I cap is the 0.11.8 190 at t 60 (%d)" % w1.foe_cap())
	# spawn_pack: 10 foes around the point past the right edge, none on screen
	var wq := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 25})
	wq.terrain = null
	var c0 := wq.sw.n
	var got := wq.spawn_pack(10, Vector2.RIGHT)
	var centre := wq.edge_point(Vector2.RIGHT, 30.0)
	var far_m := 0
	var on_m := 0
	for i in wq.sw.n:
		if wq.sw.pos[i].distance_to(centre) > 90.0: far_m += 1
		if wq.on_screen(wq.sw.pos[i]): on_m += 1
	ok(got == 10 and wq.sw.n - c0 == 10 and far_m == 0 and on_m == 0, "spawn_pack(10, RIGHT): 10 foes, all within 90 of the edge point, none on screen (got %d, far %d, on %d)" % [got, far_m, on_m])
	# a pack never pushes past the cap
	var wf := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 26})
	wf.terrain = null
	while wf.sw.n < wf.foe_cap() - 4: wf.spawn_foe(Content.E.GRUNT)
	var fit := wf.spawn_pack(14, Vector2.UP)
	ok(fit == 4 and wf.sw.n == wf.foe_cap() and wf.spawn_pack(5, Vector2.UP) == 0, "spawn_pack respects the cap (spawned %d, n %d / %d)" % [fit, wf.sw.n, wf.foe_cap()])
	# rate path: with no kills and under the cap, 60 s spawn within one pack of the integral of spawn_rate
	var wr := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 27})
	wr.terrain = null
	wr.t = 130.0
	wr.director.phase = Director.Phase.BUILD
	wr.director.phase_t = 100.0
	wr.boss_spawned = true                                        # no alive floor on top of the rate
	var integral := 0.0
	var made := 0
	for k in 3600:
		wr.sw.n = 0                                               # stay under the cap; count what the step added
		wr.director.phase_t = 100.0
		integral += wr.spawn_rate() / 60.0
		wr._spawn(1.0 / 60.0)
		made += wr.sw.n
	ok(absf(float(made) - integral) <= 14.0, "rate path: 60 s spawn %d vs integral %.1f (within one pack)" % [made, integral])
	# R23: a perfect killer (every foe dies in the step it spawns) cannot run the supply away
	var wk2 := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 29})
	wk2.swarm_t = 1.0e9
	wk2.t = 300.0
	wk2.director.phase = Director.Phase.BUILD
	wk2.director.phase_t = 100.0
	var sum1 := 0.0
	var sum2 := 0.0
	var kr_max := 0.0
	var clock1 := 0.0
	var clock2 := 0.0
	var bound_bad := 0
	for k in 8400:                                                # 20 s warm-up (the 10 s average starts at 0), then 120 s at 60 Hz
		wk2.t = 300.0 + (k - 1200) / 60.0
		wk2._spawn(1.0 / 60.0)
		for i in wk2.sw.n: wk2._on_kill(i)
		wk2.sw.n = 0
		if k < 1200: continue
		var kr2 := wk2.kill_rate()
		if k < 4800: sum1 += kr2
		else: sum2 += kr2
		kr_max = maxf(kr_max, kr2)
		var clock := (1.4 + wk2.rt() * 0.045) * wk2.director.rate_mult() * Moon.spawn_mult(wk2.moon)
		if k < 4800: clock1 += clock
		else: clock2 += clock
		if kr2 > (World.SUPPLY_MAX * clock + World.PACK_MAX / World.PACK_GAP) * 1.05: bound_bad += 1
	# the clock term itself climbs with the act's time, so "does not grow" means: no faster than the clock does (no exponential)
	ok(sum2 / sum1 <= clock2 / clock1 * 1.05 and bound_bad == 0, "perfect killer: kill_rate grows no faster than the clock (mean %.2f -> %.2f vs clock x%.2f, max %.2f), never above (2 x clock + PACK_MAX / PACK_GAP) x 1.05 (%d over)" % [sum1 / 3600.0, sum2 / 3600.0, clock2 / clock1, kr_max, bound_bad])
	# R24: stragglers behind a moving hero are moved ahead
	var wg := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 31})
	wg.terrain = null
	wg.set_view(_poly(250, 556))
	wg.t = 130.0
	wg.director.phase = Director.Phase.BUILD
	wg.director.phase_t = 100.0
	wg.boss_spawned = true                                       # no floor packs or rate spawns of its own to confuse the count
	wg.spawn_acc = -1.0e9
	for k in 1200:                                                # the hero walks right for 20 s
		wg.pp += Vector2.RIGHT * 150.0 / 60.0
	wg.vel = Vector2.RIGHT * 150.0
	var grunts: Array[int] = []
	for k in 50:
		grunts.append(wg.sw.uid[wg.spawn_foe(Content.E.GRUNT, wg.pp + Vector2(-300.0 + wg.rng.randf_range(-20, 20), wg.rng.randf_range(-200, 200)), 0)])
	var boss_i := wg.spawn_foe(Content.E.GRUNT, wg.pp + Vector2(-300, 0), 0, Swarm.F_BOSS)
	var event_i := wg.spawn_foe(Content.E.GRUNT, wg.pp + Vector2(-300, 40), 0, Swarm.F_EVENT)
	var boss_pos := wg.sw.pos[boss_i]
	var event_pos := wg.sw.pos[event_i]
	var landed_on := 0
	var ahead := 0
	for k in 240:                                                 # 4 s
		wg.pp += Vector2.RIGHT * 150.0 / 60.0
		var before := wg.sw.pos.duplicate()
		wg._step_stragglers(1.0 / 60.0)
		for i in wg.sw.n:
			if wg.sw.pos[i] == before[i]: continue
			if wg.on_screen(wg.sw.pos[i]): landed_on += 1
			if grunts.has(wg.sw.uid[i]) and (wg.sw.pos[i] - wg.pp).dot(Vector2.RIGHT) > 0.0: ahead += 1   # ahead when it lands
	ok(ahead >= 40 and landed_on == 0, "stragglers: %d of 50 grunts left behind a walking hero landed ahead of it within 4 s, %d landed on screen" % [ahead, landed_on])
	ok(wg.sw.pos[boss_i] == boss_pos and wg.sw.pos[event_i] == event_pos, "stragglers: a boss and an F_EVENT foe behind the hero are never moved")
	# before t 120 and in the pinnacle nothing is moved
	for cfg in [{"mode": "campaign", "stage": 0, "hero": 0, "seed": 32, "t": 100.0}, {"mode": "pinnacle", "hero": 0, "seed": 33, "t": 300.0}]:
		var wn := _world({"mode": cfg.mode, "stage": 0, "hero": 0, "seed": cfg.seed})
		wn.terrain = null
		wn.set_view(_poly(250, 556))
		wn.t = cfg.t
		wn.pp = Vector2(5000, 0)
		wn.vel = Vector2.RIGHT * 150.0
		var keep := PackedVector2Array()
		for k in 20:
			var i := wn.spawn_foe(Content.E.GRUNT, wn.pp + Vector2(-500.0, k * 10.0), 0)
			keep.append(wn.sw.pos[i])
		var moved_n := 0
		for k in 300:
			wn.t = cfg.t + k / 60.0
			wn._spawn(1.0 / 60.0)
		for k in keep.size():
			if wn.sw.pos[k] != keep[k]: moved_n += 1
		ok(moved_n == 0, "stragglers: nothing moved in %s at t %.0f (%d moved)" % [cfg.mode, cfg.t, moved_n])
	# R18: packs carry 80% of the rate path's supply (foes, not rolls)
	var wm := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 34})
	wm.terrain = null
	wm.t = 400.0
	wm.director.phase = Director.Phase.BUILD
	wm.director.phase_t = 100.0
	wm.boss_spawned = true
	for k in 36000:                                               # 600 s: a 60 s window holds too few units for a +-0.05 share
		wm.sw.n = 0
		wm.director.phase_t = 100.0
		wm._spawn(1.0 / 60.0)
	var share := float(wm.supply_pack_foes) / float(maxi(1, wm.supply_pack_foes + wm.supply_single_foes))
	ok(absf(share - 0.8) <= 0.05, "R18: packs carry %.3f of the foes over 600 s (%d pack, %d single), 0.80 +- 0.05" % [share, wm.supply_pack_foes, wm.supply_single_foes])
	# the alive floor: below the target an extra pack every PACK_GAP s; none in Relax or once the boss is up
	var wl := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 28})
	wl.terrain = null
	wl.t = 200.0
	wl.director.phase = Director.Phase.BUILD
	wl._step_supply(0.01)
	var n_build := wl.sw.n
	wl.sw.n = 0
	wl.director.phase = Director.Phase.RELAX
	wl._floor_t = 0.0
	wl._step_supply(0.01)
	var n_relax := wl.sw.n
	wl.director.phase = Director.Phase.BUILD
	wl.boss_spawned = true
	wl._floor_t = 0.0
	wl._step_supply(0.01)
	ok(n_build >= 6 and n_relax == 0 and wl.sw.n == 0, "alive floor: a pack in Build (%d), none in Relax (%d), none once the boss is up" % [n_build, n_relax])
	# R25/R50 (Task 8): from PACK_T a supply foe carries SUPPLY_XP of its experience (before PACK_T, in the pinnacle and outside
	# the supply, all of it), so more supply does not mean a stronger hero
	var wxp := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 29})
	wxp.terrain = null
	wxp.t = World.PACK_T - 1.0
	var xp_early := wxp.sw.xp[wxp._supply_foe(Content.E.RUNNER, Vector2(3000, 0))]
	var xp_direct := wxp.sw.xp[wxp.spawn_foe(Content.E.RUNNER, Vector2(3040, 0), 0)]
	wxp.t = World.PACK_T + 1.0
	var xp_late := wxp.sw.xp[wxp._supply_foe(Content.E.RUNNER, Vector2(3080, 0))]
	var xp_spawn := wxp.sw.xp[wxp.spawn_foe(Content.E.RUNNER, Vector2(3120, 0), 0)]
	var wxq := _world({"mode": "pinnacle", "stage": 4, "hero": 0, "seed": 30})
	wxq.terrain = null
	wxq.t = World.PACK_T + 1.0
	var xq_sup := wxq.sw.xp[wxq._supply_foe(Content.E.RUNNER, Vector2(3000, 0))]
	var xq_dir := wxq.sw.xp[wxq.spawn_foe(Content.E.RUNNER, Vector2(3040, 0), 0)]
	ok(xp_direct > 0.0 and is_equal_approx(xp_early, xp_direct) and is_equal_approx(xp_late, xp_spawn * World.SUPPLY_XP) and is_equal_approx(xq_sup, xq_dir),
		"R25: a supply foe's experience x%.1f from PACK_T (%.2f vs %.2f; before it %.2f vs %.2f; the pinnacle %.2f vs %.2f)" % [World.SUPPLY_XP, xp_late, xp_spawn, xp_early, xp_direct, xq_sup, xq_dir])
	# R52 (Task 8): foe damage's late clock term: exactly 1 before 3:00 and in all of Act I; x(1 + K x act / 4) from the
	# boss's arrival on, held there; the run clock and the act only (the hero's stats do not move it); in dmg_mult
	var wd5 := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 31})
	var wd3 := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 32})
	var wd1 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 33})
	var early_ok := true
	for tt in [0.0, 60.0, 179.0, World.DMG_LATE_T]:
		for wq5 in [wd5, wd3, wd1]:
			wq5.t = tt
			if wq5.dmg_late() != 1.0: early_ok = false
	wd1.t = 600.0
	wd3.t = Content.STAGE_TIME
	wd5.t = (World.DMG_LATE_T + Content.STAGE_TIME) * 0.5
	var half5 := wd5.dmg_late()
	wd5.t = Content.STAGE_TIME
	var top5 := wd5.dmg_late()
	var dm_ok := is_equal_approx(wd5.dmg_mult(), float(Content.STAGES[4].dmg) * (1.0 + wd5.rt() / 300.0) * top5 * float(Content.TORMENT[0].dmg) * (1.0 + 0.3 * wd5.engulfed()))
	wd5.stats.set_source("t", [["damage", "more", 3.0], ["armor", "add", 500.0]])
	var top5s := wd5.dmg_late()
	wd5.t = 700.0
	ok(early_ok and wd1.dmg_late() == 1.0 and is_equal_approx(top5, 1.0 + World.DMG_LATE_K) and is_equal_approx(wd3.dmg_late(), 1.0 + World.DMG_LATE_K * 0.5)
		and is_equal_approx(half5, 1.0 + World.DMG_LATE_K * pow(0.5, World.DMG_LATE_P)) and top5s == top5 and wd5.dmg_late() == top5 and dm_ok,
		"R52: foe damage x1 to 3:00 and in Act I (%.2f at 10:00); Act V x%.2f half way, x%.2f at the boss and after (%.2f at 11:40), the same with the hero's stats changed (%.2f); Act III x%.2f; in dmg_mult (%s)" % [wd1.dmg_late(), half5, top5, wd5.dmg_late(), top5s, wd3.dmg_late(), str(dm_ok)])
	_threat_tests()
	_lockdown_tests()
	_fury_tests()
	_aim_tests()
	_budget_tests()
	_r60_tests()

## The final review's Important 1: the Classic 2D view (WorldView) gives the sim its own camera's rectangle as the visible
## area, as WorldView3D gives its corner rays, and draws the closing seal with its gap, the Wardens' wards and the stagger
## mark, as the 3D view and its overlay do.
func _classic_view_tests() -> void:
	print("== mid-game intensity: the Classic 2D view")
	# the camera's rectangle: 1280 x 720 shows 474 x 267 units each way at zoom 1.35; a 19.5:9 phone's canvas (1560 x 720
	# on the 1280 x 720 base) 578 x 267; corners in WorldView3D's order TL, TR, BR, BL, moved with the camera's shake
	var z16 := WorldView.view_zoom(Vector2(1280, 720))
	var r16 := WorldView.view_rect(Vector2(1280, 720), z16, Vector2.ZERO)
	var zph := WorldView.view_zoom(Vector2(1560, 720))
	var rph := WorldView.view_rect(Vector2(1560, 720), zph, Vector2(5, -3))
	var hx := 640.0 / 1.35
	var hy := 360.0 / 1.35
	var px := 780.0 / 1.35
	ok(z16 == 1.35 and zph == 1.35 and r16.size() == 4 and r16[0].is_equal_approx(Vector2(-hx, -hy)) and r16[1].is_equal_approx(Vector2(hx, -hy))
		and r16[2].is_equal_approx(Vector2(hx, hy)) and r16[3].is_equal_approx(Vector2(-hx, hy))
		and rph[0].is_equal_approx(Vector2(5 - px, -3 - hy)) and rph[2].is_equal_approx(Vector2(5 + px, -3 + hy)),
		"2D view: the camera's rectangle, 474 x 267 each way on 1280 x 720, 578 x 267 on a 19.5:9 phone, shifted by the shake (%s, %s)" % [str(r16), str(rph)])
	ok(WorldView.view_zoom(Vector2(640, 360)) == 0.8 and WorldView.view_rect(Vector2(640, 360), 0.8, Vector2.ZERO)[2].is_equal_approx(Vector2(400, 225)),
		"2D view: a small canvas zooms out to 0.8 and sees 400 x 225 each way")
	# given to the sim, on_screen is that rectangle and not the default 16:9 polygon (557.8 x 313.8): a foe 290 below the
	# hero or 600 to its side is off a phone's 2D screen
	var wr := _world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 61})
	wr.terrain = null
	wr.pp = Vector2(100, -50)
	var was_on := wr.on_screen(wr.pp + Vector2(0, 290))
	wr.set_view(WorldView.view_rect(Vector2(1560, 720), zph, Vector2.ZERO))
	ok(was_on and wr.on_screen(wr.pp + Vector2(570, 260)) and wr.on_screen(wr.pp + Vector2(-570, -260)) and not wr.on_screen(wr.pp + Vector2(0, 290))
		and not wr.on_screen(wr.pp + Vector2(600, 0)) and not wr.on_screen(wr.pp + Vector2(-600, 0)),
		"2D view: on_screen is the camera's rectangle (a foe 290 below the hero was on the default polygon: %s)" % str(was_on))
	# the seal is drawn over exactly the angles where it bites: 720 directions through its band
	var seal := wr.add_seal()
	var span := WorldView.ring_span(seal.gap_dir, seal.gap_ang)
	var mid := (seal.r + seal.r2) * 0.5
	var mism := 0
	var gap_n := 0
	for k in 720:
		var a := TAU * (k + 0.5) / 720.0
		var rel := fposmod(a - span.x, TAU)
		if absf(rel) < 1.0e-4 or absf(rel - (span.y - span.x)) < 1.0e-4: continue     # on the gap's edge
		var drawn := rel <= span.y - span.x
		if not drawn: gap_n += 1
		if drawn != wr.tele_contains(seal, seal.pos + Vector2.from_angle(a) * mid, 0.0): mism += 1
	var full := WorldView.ring_span(Vector2.RIGHT, 0.0)
	ok(mism == 0 and absf((span.y - span.x) - (TAU - World.SEAL_GAP)) < 1.0e-5 and absi(gap_n - 100) <= 1 and full == Vector2(0.0, TAU),
		"2D view: the seal's arcs leave out exactly its %.0f-degree gap, drawn where it bites in 720 directions (%d differ, %d in the gap); a ring without a gap goes all the way round" % [rad_to_deg(World.SEAL_GAP), mism, gap_n])
	# the wards and the stagger mark: the same Wardens, links and staggered foes as the 3D overlay marks (foes standing still,
	# so the 3D view draws them where they stand)
	wr.t = 400.0
	var near_w := wr.spawn_foe(Content.E.BRUTE, wr.pp + Vector2(200, 40), 0)
	var far_w := wr.spawn_foe(Content.E.BRUTE, wr.pp + Vector2(1300, 0), 0)          # beyond the ward ring's reach
	wr.make_warden(near_w)
	wr.make_warden(far_w)
	var g_in := wr.spawn_foe(Content.E.GRUNT, wr.pp + Vector2(240, 80), 0)
	var g_out := wr.spawn_foe(Content.E.GRUNT, wr.pp + Vector2(560, 40), 0)
	var g_boss := wr.spawn_foe(Content.E.GRUNT, wr.pp + Vector2(180, 0), 0, Swarm.F_BOSS)
	var st_in := wr.spawn_foe(Content.E.GRUNT, wr.pp + Vector2(-120, 30), 1)          # elite, staggered, near: marked
	var st_far := wr.spawn_foe(Content.E.GRUNT, wr.pp + Vector2(-520, 0), 1)          # too far
	var st_plain := wr.spawn_foe(Content.E.GRUNT, wr.pp + Vector2(-90, -60), 0)       # not an elite
	var st_dead := wr.spawn_foe(Content.E.GRUNT, wr.pp + Vector2(-60, 90), 1)         # no life left
	for i in [st_in, st_far, st_plain, st_dead]: wr.sw.set_flags(i, wr.sw.flags[i] | Swarm.F_STAGGER)
	wr.sw.hp[st_dead] = 0.0
	for i in wr.sw.n: wr.sw.prev[i] = wr.sw.pos[i]
	wr.grid.build(wr.sw)
	for u in wr.role_uids: wr._ward_pulse(wr.sw.index_of(u))
	wr.sw.set_ward(g_boss, World.WARD_HOLD)
	var vw := WorldView3D.new()
	vw.alpha = 0.4
	var ov := Overlay3D.new()
	ov.view = vw
	vw.w = wr
	var ws2 := WorldView.wardens_shown(wr)
	var ln2 := WorldView.ward_links(wr, ws2)
	var ln3 := ov.ward_links(wr, ov.wardens_drawn(wr))
	ok(ws2 == PackedInt32Array([near_w]) and ws2 == ov.wardens_drawn(wr) and ln2 == ln3 and ln2.has(g_in) and not ln2.has(g_out) and not ln2.has(g_boss),
		"2D view: the ward rings and links are the 3D overlay's (Wardens %s, links %s; the far Warden, the grunt out of reach and the boss left out)" % [str(ws2), str(ln2)])
	ov._rebuild_plates()
	var st2 := WorldView.staggered_shown(wr)
	var st_uids: Array = []
	for i in st2: st_uids.append(wr.sw.uid[i])
	ok(st2 == PackedInt32Array([st_in]) and st_uids == ov._stag, "2D view: the stagger mark is on the 3D overlay's foes (%s, overlay %s)" % [str(st_uids), str(ov._stag)])
	wr.over = true
	ok(WorldView.staggered_shown(wr).is_empty(), "2D view: no stagger mark once the run is over")
	wr.over = false
	ov.free()
	vw.free()
	# the live view: on a 1560 x 720 canvas, each frame the sim's polygon is the camera's rectangle, and every layer draws
	# (the seal, the wards and the mark included) without an error
	wr.set_view(_poly(300, 650))                       # any polygon but the camera's: the view must replace it
	var sv := SubViewport.new()
	sv.size = Vector2i(1560, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sv)
	var wv := WorldView.new()
	sv.add_child(wv)
	wv.bind(wr)
	var draws := [0, 0]
	wv.under.draw.connect(func() -> void: draws[0] += 1)
	wv.over.draw.connect(func() -> void: draws[1] += 1)
	wr.shake = 0.6
	await get_tree().process_frame
	await get_tree().process_frame
	var want := WorldView.view_rect(Vector2(1560, 720), wv.zoom, wv.cam.position - wr.pp)
	var same := wr.view_poly.size() == 4
	for k in mini(4, wr.view_poly.size()): same = same and wr.view_poly[k].is_equal_approx(want[k])
	ok(same and wv.zoom == 1.35 and wv.cam.position != wr.pp and absf(wr.view_poly[2].x - wr.view_poly[0].x - 2.0 * px) < 0.01,
		"2D view, live: the sim's polygon is the camera's rectangle, shake included (%s, camera off the hero by %s)" % [str(wr.view_poly), str(wv.cam.position - wr.pp)])
	ok(draws[0] > 0 and draws[1] > 0, "2D view, live: the ground layer (the seal) and the top layer (wards, mark) drew (%d, %d frames)" % draws)
	sv.queue_free()
	await get_tree().process_frame

## Task 9, the phone budget (docs/OPTIMIZATION.md O8): the foe cap limit per tier, the one tier setting the simulation sees.
func _budget_tests() -> void:
	print("== mid-game intensity: the phone budget")
	var L := Quality.CAP_LIMIT
	ok(L[1] == L[2] and L[0] <= L[1] and L.min() >= 290, "R10: High and Medium share one foe cap limit (%d), Low's (%d) is no higher, and none is under 0.11.8's Act V cap of 290" % [L[2], L[0]])
	var pin := Quality.cap_pin
	var gfx0: int = int(Save.data.options.gfx)
	var w := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 91})
	w.t = 200.0
	var per_tier: Array = []
	var pinned: Array = []
	for g in [1, 2, 3]:
		Save.data.options.gfx = g
		Quality.cap_pin = 0
		per_tier.append([Quality.foe_cap_limit(), w.foe_cap()])
		Quality.cap_pin = pin
		pinned.append([Quality.foe_cap_limit(), w.foe_cap()])
	Save.data.options.gfx = gfx0
	var follows := true
	for k in 3:
		if per_tier[k][0] != L[k] or per_tier[k][1] != mini(400, L[k]): follows = false
	ok(follows, "unpinned, the limit follows the tier and Act V's cap stops at it (Low, Medium, High: %s)" % str(per_tier))
	ok(pin == L[2] and pinned.all(func(x): return x == [L[2], mini(400, L[2])]),
		"R10: the tests pin the High and Medium limit (%d), so Act V's cap is %d on every tier (%s)" % [pin, mini(400, L[2]), str(pinned)])
	# R64: a Daily Rift (seeded, scored, shared by code) has the same foe limit on every device: the lowest tier's limit on
	# every tier, in Acts III and V, whose caps (320, 400) are above it; a campaign run in the same act follows the tier
	var daily_caps: Array = []
	var camp_caps: Array = []
	for st in [2, 4]:
		var wd := _world({"mode": "campaign", "stage": st, "hero": 0, "seed": 94, "daily": true, "code": "T", "date": "2026-11-25"})
		var wc := _world({"mode": "campaign", "stage": st, "hero": 0, "seed": 94})
		wd.t = 200.0
		wc.t = 200.0
		var act_cap: int = World.CAP_BASE + World.CAP_STEP * st
		var dr := []
		var cr := []
		for g in [1, 2, 3]:
			Save.data.options.gfx = g
			Quality.cap_pin = 0
			dr.append(wd.foe_cap())
			cr.append(wc.foe_cap())
			Quality.cap_pin = pin
		daily_caps.append([act_cap, dr])
		camp_caps.append([act_cap, cr])
	Save.data.options.gfx = gfx0
	var daily_ok := true
	var camp_ok := true
	for k in 2:
		var act_cap: int = daily_caps[k][0]
		if act_cap <= L.min() or daily_caps[k][1] != [L.min(), L.min(), L.min()]: daily_ok = false
		if camp_caps[k][1] != [mini(act_cap, L[0]), mini(act_cap, L[1]), mini(act_cap, L[2])] or camp_caps[k][1][2] <= L.min(): camp_ok = false
	ok(daily_ok and camp_ok and Quality.cap_pin == pin,
		"R64: a Daily Rift's foe cap is the same on Low, Medium and High (the lowest limit, %d), where a campaign run's follows the tier ([act cap, Low/Medium/High]: daily %s, campaign %s)" % [L.min(), str(daily_caps), str(camp_caps)])
	# R58: the overlay's ward links, found in one pass over the swarm for all the Wardens, are Task 4's links (a pass per
	# Warden), pair for pair and in the same order, on Act V's crowd with moving foes drawn between ticks
	var ww := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 92})
	ww.terrain = null
	ww.t = 400.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 93
	for p in [Vector2(-200, 40), Vector2(150, -60), Vector2(260, 90), Vector2(1300, 0)]:     # the last one beyond WARD_REACH
		ww.make_warden(ww.spawn_foe(Content.E.BRUTE, ww.pp + p, 0))
	while ww.sw.n < 488:
		ww.spawn_foe(Content.E.GRUNT + ww.sw.n % 5, ww.pp + Vector2(rng.randf_range(-520, 520), rng.randf_range(-320, 320)), 0)
	var bi := ww.spawn_foe(Content.E.GRUNT, ww.pp + Vector2(-190, 40), 0)                  # in a ward, but a boss: immune
	ww.sw.set_flags(bi, ww.sw.flags[bi] | Swarm.F_BOSS)
	for i in ww.sw.n:                                     # a third of them moving: drawn between their last two ticks
		ww.sw.prev[i] = ww.sw.pos[i] + (Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)) if i % 3 == 0 else Vector2.ZERO)
	ww.grid.build(ww.sw)
	for u in ww.role_uids: ww._ward_pulse(ww.sw.index_of(u))
	ww.sw.set_ward(bi, World.WARD_HOLD)
	var vw := WorldView3D.new()
	vw.alpha = 0.4
	var ov := Overlay3D.new()
	ov.view = vw
	var ws := ov.wardens_drawn(ww)
	var got := ov.ward_links(ww, ws)
	var want := _ward_links_ref(ww, vw)
	var has_boss := false
	for k in range(1, got.size(), 2):
		if got[k] == bi: has_boss = true
	ok(ws.size() == 3 and got == want and got.size() > 40 and not has_boss,
		"R58: the ward links in one pass are Task 4's per-Warden links (%d links, 3 of 4 Wardens drawn, the far one not, no boss linked; equal: %s)" % [got.size() / 2, str(got == want)])
	if OS.get_environment("PERF_BENCH") != "":
		var tb := INF
		var tr := INF
		for round in 7:
			var t0 := Time.get_ticks_usec()
			for k in 60: ov.ward_links(ww, ov.wardens_drawn(ww))
			var t1 := Time.get_ticks_usec()
			for k in 60: _ward_links_ref(ww, vw)
			var t2 := Time.get_ticks_usec()
			tb = minf(tb, (t1 - t0) / 60000.0)
			tr = minf(tr, (t2 - t1) / 60000.0)
		print("  PERF ward links, %d foes, 3 Wardens: %.3f ms a frame (Task 4's pass per Warden: %.3f ms)" % [ww.sw.n, tb, tr])
	ov.free()
	vw.free()

## Task 4's ward links (Overlay3D._wards before Task 9): a pass over the swarm for each Warden drawn, as (Warden, foe) pairs.
func _ward_links_ref(w: World, v: WorldView3D) -> PackedInt32Array:
	var out := PackedInt32Array()
	var sw := w.sw
	var reach := World.WARD_R + 900.0
	for u in w.role_uids:
		var wi := sw.index_of(u)
		if wi < 0 or wi >= sw.n or sw.uid[wi] != u or (sw.flags[wi] & Swarm.F_WARDEN) == 0: continue
		var c := v.lerp_pos(sw.prev[wi], sw.pos[wi])
		if c.distance_squared_to(w.pp) > reach * reach: continue
		var r2 := (World.WARD_R + 40.0) * (World.WARD_R + 40.0)
		for j in sw.n:
			if sw.ward_t[j] <= 0.0 or j == wi or (sw.flags[j] & Swarm.WARD_IMMUNE) != 0: continue
			var q := v.lerp_pos(sw.prev[j], sw.pos[j])
			if q.distance_squared_to(c) > r2: continue
			out.append(wi)
			out.append(j)
	return out

## R60 (Task 9): the optimisation pass on the costs that grew faster than the foe count in a packed Act V fight (docs/
## OPTIMIZATION.md O8). Each exact change is held to a copy of the code it replaced (the _r60_*_ref functions, 0.11.8's
## code as it stood before the pass), so the pass changes no behaviour (R63). PERF_BENCH=1 prints the times.
func _r60_tests() -> void:
	print("== mid-game intensity: the optimisation pass (R60)")
	_r60_hit_tests()
	_r60_terrain_tests()
	_r60_separation_tests()
	_r60_spread_tests()

## hit(), apply_elements, charge_ult, has_leg, the bestiary bonus and _react: two identical Act V fights take the same 700
## hits and resolve their reactions every 25, one through the copies of the old code, one through World's; every array,
## queue, number, metric and the dice agree after. On the way the stats change twice (the cached reads follow
## Stats.version) and the Stats object is replaced once (they follow it too). The ground's and the legendaries' own hits
## (_terrain_react, _surface_react, _chain_arc) go through World.hit in both fights.
func _r60_hit_tests() -> void:
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	var irng := RandomNumberGenerator.new()
	irng.seed = 3
	var amu: Dictionary = Items.make("amulet", 3, 40, irng)
	amu.leg = "rimeheart"
	sv.data.equipped["amulet"] = amu
	sv.data.codex_active = ["stormherald", "furnace"]
	sv.data.bestiary = {"grunt": 600, "brute": 60, "runner": 5}
	var st: Array = []
	var cover: Array = []
	var us := [0, 0]
	for arm in 2:
		var w := _r60_fight()
		seed(77)                                   # _text and the bursts draw from the global dice
		var r := RandomNumberGenerator.new()
		r.seed = 78
		var t0 := Time.get_ticks_usec()
		for k in 700:
			if k == 200: w.stats.set_source("r60", [["crit_chance", "add", 0.3], ["leech", "add", 0.002], ["ult_charge", "more", 1.5], ["react_depth", "add", 1.0]])
			if k == 400: w.stats.clear_source("r60")
			if k == 500:
				w.stats = Stats.new()
				w.stats.set_source("b", [["max_hp", "add", 1e6], ["crit_chance", "add", 0.25], ["leech", "add", 0.0015]])
			var i := r.randi_range(0, w.sw.n - 1)
			var dmg := r.randf_range(5.0, 60.0)
			var em: int = [0, 1, 2, 4, 8, 16, 6, 10, 12, 18, 24][r.randi_range(0, 10)]
			var depth: int = [0, 0, 0, 1, 2][r.randi_range(0, 4)]
			var kb := 90.0 if r.randf() < 0.3 else 0.0
			var kd := Vector2.from_angle(r.randf() * TAU)
			if arm == 0: _r60_hit_ref(w, i, dmg, em, kd, kb, depth)
			else: w.hit(i, dmg, em, kd, kb, depth)
			if k % 25 == 24:
				if arm == 0: _r60_resolve_ref(w)
				else: w._resolve_reactions()
			w.t += 0.01
		us[arm] = Time.get_ticks_usec() - t0
		st.append(_r60_state(w))
		cover = [w.metrics.reactions, w.metrics.high_ground, int(w.metrics.terrain.freeze), w.hit_count, w.kills, w.texts.size()]
	var same: bool = st[0] == st[1]
	var diff := []
	for k in st[0].size():
		if st[0][k] != st[1][k]: diff.append(k)
	ok(same and cover[0] > 20 and cover[1] > 0 and cover[2] > 0 and cover[3] > 300,
		"R60: 700 hits through World.hit and through 0.11.8's hit path leave two Act V fights the same (%d reactions, %d from high ground, %d pools frozen, %d direct hits, %d kills; parts that differ: %s)" % (cover.slice(0, 5) + [str(diff)]))
	if OS.get_environment("PERF_BENCH") != "":
		print("  PERF 700 hits and their reactions: %.2f ms (0.11.8's hit path: %.2f ms)" % [us[1] / 1000.0, us[0] / 1000.0])
	# the bestiary bonus is read once a kind, for every world: an end_run that moves a kind up a tier moves it in another
	# world's next hit
	var wa := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 5})
	var wb := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 6})
	var gk := Content.E.BRUTE
	var b0 := wa._bestiary_bonus(gk)
	wb.bestiary_run["brute"] = 50
	wb.end_run(false, true)
	var b1 := wa._bestiary_bonus(gk)
	ok(is_equal_approx(b0, 0.03) and is_equal_approx(b1, 0.06) and b1 == _r60_bestiary_ref(gk),
		"R60: the bestiary bonus read once a kind follows an end_run in another world (brutes: +%.0f%%, then +%.0f%% at 110 kills)" % [b0 * 100.0, b1 * 100.0])
	sv.data = keep

## The hit tests' fight: the Emberwitch on the highest ground near the start (so striking down counts), 320 foes packed
## round her with elites, a boss and three Wardens' wards, each status on some foes, pools of oil, poison and blood
## beside her, Act V's water, Berserk, the equilibrium and avatar keystones. Seeded, so both arms get the same.
func _r60_fight() -> World:
	seed(76)                                       # (anything setting up that draws from the global dice draws the same)
	var w := _world({"mode": "campaign", "stage": 4, "hero": 2, "seed": 4207})
	w.stats.set_source("b", [["max_hp", "add", 1e6], ["crit_chance", "add", 0.15], ["leech", "add", 0.001]])
	w.hp = 1e6
	w.t = 300.0
	w.keystones.append("equilibrium")
	w.keystones.append("avatar")
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var top := w.pp
	for k in 400:
		var q := w.pp + Vector2(r.randf_range(-900, 900), r.randf_range(-900, 900))
		if w.terrain.height(q) > w.terrain.height(top) and w.terrain.passable(q): top = q
	w.pp = top
	for k in 3:
		w.terrain.pour(w.pp + Vector2(r.randf_range(-160, 160), r.randf_range(-160, 160)), r.randf_range(50, 90), [Terrain.Surf.OIL, Terrain.Surf.POISON, Terrain.Surf.BLOOD][k], 60.0)
	while w.sw.n < 320:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 260.0
		var i := w.spawn_foe(w.sw.n % 7, w.pp + Vector2(cos(a), sin(a)) * d, 1 if w.sw.n % 17 == 0 else 0)
		if i < 0: continue
		w.sw.scale_hp(i, 50.0)
		match i % 9:
			1: w.sw.chill_t[i] = 2.0
			2: w.sw.set_freeze(i, 1.0)
			3: w.sw.shock_t[i] = 2.0
			4: w.sw.set_cond(i, 2.0)
			5: w.sw.set_burn(i, 3, 4.0, 1, 3.0)
			6: w.sw.pois[i] = 3.0
			7: w.sw.bleed[i] = 2.0
			8: w.sw.set_ee(i, Content.El.COLD, 3.0)
	w.sw.set_flags(7, w.sw.flags[7] | Swarm.F_BOSS)
	w.grid.build(w.sw)
	for i in [2, 9, 16]:
		w.make_warden(i)
		w._ward_pulse(i)
	w.buffs.add("berserk")
	return w

func _r60_state(w: World) -> Array:
	var sw := w.sw
	var n := sw.n
	return [n, sw.hp.slice(0, n), sw.pos.slice(0, n), sw.kb.slice(0, n), sw.burn_stacks.slice(0, n), sw.burn.slice(0, n), sw.chill_t.slice(0, n),
		sw.freeze_t.slice(0, n), sw.shock_t.slice(0, n), sw.cond_t.slice(0, n), sw.pois.slice(0, n), sw.bleed.slice(0, n), sw.react_cd.slice(0, n),
		sw.ee_t.slice(0, n), sw.ee_el.slice(0, n), str(w.react_q), str(w.texts), str(w.metrics), w.rng.state, w.ult, w.hp, w.hit_count, w.hitstop,
		w.shake, str(w.terrain.surf), str(w.terrain.frozen), w.fx.size(), w.kills]

## 0.11.8's World.hit (R60 reads its stats once a change, its legendaries cheap test first, its bestiary once a kind).
func _r60_hit_ref(w: World, i: int, dmg: float, em: int, kdir: Vector2, kb: float, depth: int) -> void:
	var sw := w.sw
	if i < 0 or i >= sw.n or sw.hp[i] <= 0.0:
		return
	var f := sw.flags[i]
	var crit := false
	if depth == 0:
		var cc := w.stats.value("crit_chance", 0.05)
		if w.rng.randf() < cc:
			crit = true
			dmg *= w.stats.value("crit_mult", 1.8)
			Sfx.play("crit")
			if w.t - w._crit_stop > 0.6:
				w._crit_stop = w.t
				w.hitstop = maxf(w.hitstop, 0.025)
				w.shake = minf(1.0, w.shake + 0.06)
		if not crit and em > 1 and w.t - w._hit_sfx_t > World.HIT_SFX_GAP:
			w._hit_sfx_t = w.t
			Sfx.play("hit_fire" if (em & 2) != 0 else ("hit_cold" if (em & 4) != 0 else ("hit_light" if (em & 8) != 0 else "hit_chaos")))
		if sw.freeze_t[i] > 0.0 and _r60_has_leg_ref(w, "rimeheart"):
			dmg *= 1.2
		if w.terrain.height(w.pp) - w.terrain.height(sw.pos[i]) > World.HIGH_GROUND:
			dmg *= 1.15
			w.metrics.high_ground += 1
	if sw.shock_t[i] > 0.0: dmg *= 1.15
	if sw.cond_t[i] > 0.0: dmg *= 1.3
	if w.keystones.has("equilibrium") and sw.ee_t[i] > 0.0 and em != 0 and (em & (1 << sw.ee_el[i])) == 0:
		dmg *= 1.4
	if (f & (Swarm.F_ELITE | Swarm.F_BOSS | Swarm.F_EXILE | Swarm.F_HERALD | Swarm.F_RIFTG)) != 0 and _r60_has_leg_ref(w, "furnace"):
		dmg *= 1.5
	var bt := _r60_bestiary_ref(sw.kind[i])
	if bt > 0.0: dmg *= 1.0 + bt
	if (f & (Swarm.F_BOSS | Swarm.F_RIFTG)) != 0 and w.bosses.exposed(sw.uid[i]):
		dmg *= 1.3
	dmg *= sw.ward_mul(i)
	var absorbed := sw.take(i, dmg)
	w.metrics.dmg_dealt += dmg
	if kb > 0.0 and (f & (Swarm.F_BOSS | Swarm.F_HERALD | Swarm.F_RIFTG)) == 0:
		sw.push(i, kdir * kb)
	w._text(sw.pos[i], dmg - absorbed, Color("7fd8ff") if absorbed > 0.0 else Color.WHITE, 1 if crit else (2 if depth > 0 else 0), sw.uid[i])
	_r60_charge_ult_ref(w, dmg * 0.012)
	var leech := w.stats.value("leech", 0.0)
	if leech > 0.0: w.hp = minf(w.max_hp, w.hp + dmg * leech)
	if depth == 0:
		w.hit_count += 1
		if _r60_has_leg_ref(w, "stormherald") and w.hit_count % 12 == 0:
			w._chain_arc(i, 5, w.weapon_damage_base() * 2.0)
		if w.keystones.has("avatar"):
			em |= 1 << w.rng.randi_range(0, 4)
		if _r60_has_leg_ref(w, "rimeheart") and sw.chill_t[i] > 0.0 and w.rng.randf() < 0.12:
			sw.set_freeze(i, 1.5)
	if em != 0 and sw.hp[i] > 0.0:
		_r60_apply_elements_ref(w, i, em, depth)

func _r60_apply_elements_ref(w: World, i: int, em: int, depth: int) -> void:
	var sw := w.sw
	if depth == 0 and w.terrain.liquid != "none":
		w._terrain_react(i, em)
	if depth == 0 and not w.terrain.surf.is_empty():
		w._surface_react(i, em)
	var cap := Content.REACT_DEPTH + int(w.stats.value("react_depth", 0.0))
	for el in 5:
		if (em & (1 << el)) == 0:
			continue
		if sw.react_cd[i] <= 0.0 and depth < cap:
			for ri in Content.REACTIONS.size():
				var R: Dictionary = Content.REACTIONS[ri]
				var other := -1
				if R.a == el: other = R.b
				elif R.b == el: other = R.a
				if other >= 0 and sw.has_status(i, other):
					w.react_q.append([sw.uid[i], ri, depth, false])
					sw.set_react_cd(i, 0.45)
					sw.consume_status(i, other, 0.5)
					break
		sw.apply_status(i, el, 1.0, 3.0)
		if w.keystones.has("equilibrium"):
			sw.set_ee(i, el, 3.0)

func _r60_charge_ult_ref(w: World, v: float) -> void:
	if w.t < w._ult_lock:
		return
	if w.t - w._ult_gain_window >= 1.0:
		w._ult_gain_window = w.t
		w._ult_gain = 0.0
	var add := minf(v * w.stats.value("ult_charge", 1.0), maxf(0.0, World.ULT_RATE_CAP - w._ult_gain))
	w._ult_gain += add
	w.ult = minf(100.0, w.ult + add)

func _r60_has_leg_ref(w: World, id: String) -> bool:
	if w.daily: return false
	if Save.data.codex_active.has(id):
		return true
	for s in Content.SLOTS:
		var it: Dictionary = Save.data.equipped.get(s, {})
		if not it.is_empty() and it.leg == id:
			return true
	return false

func _r60_bestiary_ref(k: int) -> float:
	var id: String = Content.ENEMIES[k].id
	return 0.03 * Save.bestiary_tier(id)

func _r60_resolve_ref(w: World) -> void:
	var budget := Content.REACT_BUDGET
	var guard := 0
	while not w.react_q.is_empty() and guard < 200:
		guard += 1
		var job: Array = w.react_q.pop_front()
		if budget <= 0:
			w.metrics.react_dropped += 1
			continue
		var i := w.sw.index_of(job[0])
		if i < 0:
			continue
		budget -= 1
		_r60_react_ref(w, i, Content.REACTIONS[job[1]], int(job[2]), bool(job[3]))
	w.react_q.clear()

## 0.11.8's World._react (R60 reads the default branch's reaction fields once, not once a foe).
func _r60_react_ref(w: World, i: int, R: Dictionary, depth: int, echo: bool) -> void:
	var sw := w.sw
	w.metrics.reactions += 1
	w.metrics.react_by[R.id] = int(w.metrics.react_by.get(R.id, 0)) + 1
	w.metrics.cascade_max = maxi(w.metrics.cascade_max, depth + 1)
	var at := sw.pos[i]
	var scale := (1.0 + 0.05 * w.lvl) * w.stats.value("reaction_damage", 1.0) * pow(Content.REACT_FALLOFF, depth) * (0.5 if echo else 1.0)
	var col := Content.col(R.col)
	var spread_m := (1 << int(R.spread)) if int(R.spread) >= 0 else 0
	if w.t - float(w._label_t.get(R.id, -9.0)) > 0.35:
		w._label_t[R.id] = w.t
		w._text(at + Vector2(0, -18), 0.0, col, 3, -1, R.name)
		Sfx.play("react" if R.id == "thermal" else "r_" + String(R.id))
	match R.id:
		"septic":
			var pay: float = sw.dot_dps(i) * maxf(sw.pois_t[i], sw.bleed_t[i]) * float(R.payout) * scale
			sw.consume_status(i, Content.El.CHAOS)
			sw.consume_status(i, Content.El.PHYS)
			_r60_hit_ref(w, i, pay, 0, Vector2.ZERO, 0.0, depth + 1)
		"frostbite":
			sw.set_freeze(i, float(R.freeze))
			_r60_hit_ref(w, i, float(R.dmg) * scale, 0, Vector2.ZERO, 0.0, depth + 1)
		"hemoarc":
			w._chain_arc(i, int(R.arc), float(R.dmg) * scale + sw.bleed[i] * 6.0 * scale, spread_m, depth + 1)
		_:
			var c := w.grid.query(at, float(R.r), sw)
			var hl := w.grid.results.slice(0, c)
			for q in hl.size():
				var j := hl[q]
				if j >= sw.n or (sw.flags[j] & Swarm.NO_TARGET) != 0: continue
				if R.has("debuff"): sw.set_cond(j, float(R.debuff))
				var kd := (sw.pos[j] - at).normalized()
				_r60_hit_ref(w, j, float(R.dmg) * scale, spread_m, kd, float(R.get("kb", 0.0)), depth + 1)
	w.fx.append({"k": "ring", "pos": at, "r": 0.0, "max": maxf(40.0, float(R.r)), "col": col, "life": 0.3, "t": 0.0})
	w._burst(at, col, 10, 200.0)
	if not echo and _r60_has_leg_ref(w, "cascade"):
		w.react_q.append([sw.uid[i], Content.REACTIONS.find(R), depth, true])

## Terrain.height (a chunk's four cells read through the chunk cache) against 0.11.8's four chunk lookups, bit for bit,
## at 6000 points over 25 chunks (a third of them on a chunk's last row or column, where the four cells span chunks),
## with cell_type and foe_move moving the cache between them; and Terrain._step_surf against 0.11.8's over 6 s of
## pools draining and fire creeping along oil.
func _r60_terrain_tests() -> void:
	var w := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 31})
	var tr := w.terrain
	var r := RandomNumberGenerator.new()
	r.seed = 32
	var differ := 0
	var edge := 0
	var span := Terrain.CHUNK * 2.5
	var pts := PackedVector2Array()
	for k in 6000:
		var p := Vector2(r.randf_range(-span, span), r.randf_range(-span, span))
		if k % 3 == 0:                                   # on a chunk's last row or column of cells
			var c := Vector2i(floori(p.x / Terrain.CHUNK), floori(p.y / Terrain.CHUNK))
			if k % 2 == 0: p.x = (c.x + 1) * Terrain.CHUNK - Terrain.CELL * r.randf_range(0.0, 0.49)
			else: p.y = (c.y + 1) * Terrain.CHUNK - Terrain.CELL * r.randf_range(0.0, 0.49)
		pts.append(p)
	for k in pts.size():
		var p := pts[k]
		var ix := floori(p.x / Terrain.CELL - 0.5)
		var iy := floori(p.y / Terrain.CELL - 0.5)
		if posmod(ix, Terrain.CN) == Terrain.CN - 1 or posmod(iy, Terrain.CN) == Terrain.CN - 1: edge += 1
		if tr.height(p) != _r60_height_ref(tr, p): differ += 1
		if k % 5 == 0: tr.cell_type(floori(-p.x / Terrain.CELL), floori(p.y / Terrain.CELL))
		if k % 7 == 0: tr.foe_move(-p, -p + Vector2(3, 1), 8.0)
	var t0 := Time.get_ticks_usec()
	for p in pts: tr.height(p)
	var t1 := Time.get_ticks_usec()
	for p in pts: _r60_height_ref(tr, p)
	var t2 := Time.get_ticks_usec()
	ok(differ == 0 and edge > 1500, "R60: Terrain.height through the chunk cache is 0.11.8's four lookups bit for bit (6000 points, %d across chunk edges, %d differ)" % [edge, differ])
	if OS.get_environment("PERF_BENCH") != "":
		print("  PERF Terrain.height: %.2f us a call (0.11.8's: %.2f us)" % [(t1 - t0) / 6000.0, (t2 - t1) / 6000.0])
	# the pools' step: two copies of one set of pools, oil with fire set to it among them
	var ws: Array = []
	for arm in 2:
		var wt := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 33})
		var rp := RandomNumberGenerator.new()
		rp.seed = 34
		var oil: Array = []
		for k in 24:
			var at := wt.pp + Vector2(rp.randf_range(-500, 500), rp.randf_range(-300, 300))
			wt.terrain.pour(at, rp.randf_range(30, 80), [Terrain.Surf.OIL, Terrain.Surf.OIL, Terrain.Surf.POISON, Terrain.Surf.BLOOD][k % 4], rp.randf_range(1.0, 8.0))
			if k % 4 < 2: oil.append(at)
		for k in 4: wt.terrain.pour(oil[k], 20.0, Terrain.Surf.FIRE, 4.0)      # set to four of the oil pools
		ws.append(wt.terrain)
	var same := true
	var lit_max := 0
	var cells0: int = ws[1].surf.size()
	for k in 360:
		_r60_step_surf_ref(ws[0], 1.0 / 60.0)
		ws[1]._step_surf(1.0 / 60.0)
		if k % 30 == 0:
			if str(ws[0].surf) != str(ws[1].surf) or ws[0].surf_version != ws[1].surf_version or ws[0]._spread_t != ws[1]._spread_t: same = false
			var fires := 0
			for c in ws[1].surf:
				if int(ws[1].surf[c][0]) == Terrain.Surf.FIRE: fires += 1
			lit_max = maxi(lit_max, fires)
	same = same and str(ws[0].surf) == str(ws[1].surf) and ws[0].surf_version == ws[1].surf_version
	ok(same and lit_max > 20 and ws[1].surf.size() < cells0,
		"R60: the pools' step reads each pool once and is 0.11.8's, cell for cell, over 6 s (%d cells, up to %d afire, %d left, version %d)" % [cells0, lit_max, ws[1].surf.size(), ws[1].surf_version])

func _r60_height_ref(tr: Terrain, p: Vector2) -> float:
	var fx := p.x / Terrain.CELL - 0.5
	var fy := p.y / Terrain.CELL - 0.5
	var ix := floori(fx)
	var iy := floori(fy)
	var tx := fx - ix
	var ty := fy - iy
	var a := lerpf(tr._cell_h(ix, iy), tr._cell_h(ix + 1, iy), tx)
	var b := lerpf(tr._cell_h(ix, iy + 1), tr._cell_h(ix + 1, iy + 1), tx)
	return lerpf(a, b, ty)

func _r60_step_surf_ref(tr: Terrain, dt: float) -> void:
	var surf := tr.surf
	if surf.is_empty(): return
	var gone := []
	for c in surf:
		surf[c][1] -= dt
		if surf[c][1] <= 0.0: gone.append(c)
	for c in gone: surf.erase(c)
	if not gone.is_empty(): tr.surf_version += 1
	tr._spread_t += dt
	if tr._spread_t < 0.12: return
	tr._spread_t = 0.0
	var lit := []
	for c in surf:
		if int(surf[c][0]) != Terrain.Surf.FIRE: continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var s = surf.get(c + d)
			if s != null and int(s[0]) == Terrain.Surf.OIL: lit.append(c + d)
	for c in lit: surf[c] = [Terrain.Surf.FIRE, 4.0]
	if not lit.is_empty(): tr.surf_version += 1

## Swarm.cpu_separation from bucket-ordered copies against 0.11.8's linked-list walk, bit for bit, on a packed crowd of
## 450 with big bodies, every foe or one parity, with and without the on-screen cut.
func _r60_separation_tests() -> void:
	var w := _r60_crowd(41, 450, 150.0)
	var sw := w.sw
	var differ := 0
	var solved := 0
	for cfg in [[-1, INF], [0, INF], [1, INF], [0, 160.0], [1, 160.0]]:
		var ref := _r60_sep_ref(sw, int(cfg[0]), w.pp, float(cfg[1]))
		sw.cpu_separation(w.grid, int(cfg[0]), w.pp, float(cfg[1]))
		if sw.sep != ref: differ += 1
		for i in sw.n:
			if ref[i] != Vector2.ZERO: solved += 1
	var bigs := 0
	for i in sw.n:
		if sw.rad[i] > Swarm.SEP_SMALL_R: bigs += 1
	var t0 := Time.get_ticks_usec()
	for k in 20: sw.cpu_separation(w.grid, k % 2, w.pp, INF)
	var t1 := Time.get_ticks_usec()
	for k in 20: sw.sep = _r60_sep_ref(sw, k % 2, w.pp, INF)
	var t2 := Time.get_ticks_usec()
	ok(differ == 0 and bigs >= 3 and solved > 1000, "R60: separation from bucket-ordered copies is 0.11.8's walk bit for bit (450 foes, %d big bodies, 5 settings, %d pushes; %d differ)" % [bigs, solved, differ])
	if OS.get_environment("PERF_BENCH") != "":
		print("  PERF separation, 450 packed foes, half a call: %.3f ms (0.11.8's: %.3f ms)" % [(t1 - t0) / 20000.0, (t2 - t1) / 20000.0])

## n foes of the seven swarm kinds packed within r of the hero (a mini-champion and a few bosses among them, flagged so
## as the big bodies), terrain off. The grid is built.
func _r60_crowd(sd: int, n: int, r: float) -> World:
	var w := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": sd})
	w.terrain = null
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	while w.sw.n < n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var i := w.spawn_foe(w.sw.n % 7, w.pp + Vector2(cos(a), sin(a)) * d, 0)
		if i >= 0 and w.sw.n % 97 == 0:
			w.sw.rad[i] = 30.0
			w.sw.set_flags(i, w.sw.flags[i] | Swarm.F_BOSS)
	w.grid.build(w.sw)
	return w

## 0.11.8's Swarm.cpu_separation (its linked lists as locals here); returns the sep it leaves.
func _r60_sep_ref(sw: Swarm, parity: int, center: Vector2, vis_r: float) -> PackedVector2Array:
	var head := PackedInt32Array()
	head.resize(Swarm.SEP_TABLE)
	head.fill(-1)
	var nxt := PackedInt32Array()
	nxt.resize(Swarm.CAP)
	var seen := PackedInt32Array()
	seen.resize(Swarm.CAP)
	var P := sw.pos
	var R := sw.rad
	var n := sw.n
	for i in n:
		var p0 := P[i]
		var b := ((floori(p0.x * Swarm.SEP_INV) * 73856093) ^ (floori(p0.y * Swarm.SEP_INV) * 19349663)) & (Swarm.SEP_TABLE - 1)
		nxt[i] = head[b]
		head[b] = i
	var start := 0 if parity < 0 else parity
	var stride := 1 if parity < 0 else 2
	var vr2 := vis_r * vis_r
	var q := 0
	var out := sw.sep.duplicate()
	var big := PackedInt32Array()
	for i in n:
		if R[i] > Swarm.SEP_SMALL_R: big.append(i)
	for i in range(start, n, stride):
		var p := P[i]
		if p.distance_squared_to(center) > vr2:
			out[i] = Vector2.ZERO
			continue
		var r := R[i]
		var reach := r + Swarm.SEP_SMALL_R
		var x0 := floori((p.x - reach) * Swarm.SEP_INV)
		var x1 := floori((p.x + reach) * Swarm.SEP_INV)
		var y0 := floori((p.y - reach) * Swarm.SEP_INV)
		var y1 := floori((p.y + reach) * Swarm.SEP_INV)
		q += 1
		var push_v := Vector2.ZERO
		for cx in range(x0, x1 + 1):
			for cy in range(y0, y1 + 1):
				var j := head[((cx * 73856093) ^ (cy * 19349663)) & (Swarm.SEP_TABLE - 1)]
				while j >= 0:
					if seen[j] != q:
						seen[j] = q
						var pj := P[j]
						var dd := p.distance_squared_to(pj)
						var rj := R[j]
						var rr := r + rj
						if dd < rr * rr and dd > 0.0001 and rj <= Swarm.SEP_SMALL_R:
							var dl := sqrt(dd)
							push_v += (p - pj) / dl * (rr - dl)
					j = nxt[j]
		out[i] = push_v * 6.0
	for b in big:
		var pb := P[b]
		var rb := R[b]
		var reach := rb + Swarm.SEP_SMALL_R
		var x0 := floori((pb.x - reach) * Swarm.SEP_INV)
		var x1 := floori((pb.x + reach) * Swarm.SEP_INV)
		var y0 := floori((pb.y - reach) * Swarm.SEP_INV)
		var y1 := floori((pb.y + reach) * Swarm.SEP_INV)
		q += 1
		for cx in range(x0, x1 + 1):
			for cy in range(y0, y1 + 1):
				var j := head[((cx * 73856093) ^ (cy * 19349663)) & (Swarm.SEP_TABLE - 1)]
				while j >= 0:
					if seen[j] != q:
						seen[j] = q
						if R[j] <= Swarm.SEP_SMALL_R and (stride == 1 or j % 2 == start) and P[j].distance_squared_to(center) <= vr2:
							var pj := P[j]
							var dd := pj.distance_squared_to(pb)
							var rr := R[j] + rb
							if dd < rr * rr and dd > 0.0001:
								var dl := sqrt(dd)
								out[j] += (pj - pb) / dl * (rr - dl) * 6.0
					j = nxt[j]
	return out

## Contagion's spread: SpatialGrid.spread_targets (one walk, the stack test first) against 0.11.8's grid query and
## Swarm.spread_targets (removed; copied below), for every foe as a source, on a packed crowd with mixed stacks, allies
## and the dead, the foes moved since the grid was built (as by the time Contagion runs in a tick).
func _r60_spread_tests() -> void:
	var w := _r60_crowd(51, 450, 160.0)
	var sw := w.sw
	var rng := RandomNumberGenerator.new()
	rng.seed = 52
	for i in sw.n:
		sw.set_burn(i, rng.randi_range(0, 6), 3.0, 1, 3.0)
		if i % 23 == 0: sw.set_flags(i, sw.flags[i] | Swarm.F_ALLY)
		if i % 31 == 0: sw.hp[i] = 0.0
	w.grid.build(sw)
	for i in sw.n: sw.pos[i] += Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	var a := PackedInt32Array([0, 0])
	var b := PackedInt32Array([0, 0])
	var differ := 0
	var picks := 0
	var t_new := 0
	var t_old := 0
	for i in sw.n:
		var t0 := Time.get_ticks_usec()
		var na := w.grid.spread_targets(i, Contagion.CONTAGION_R, sw, a)
		var t1 := Time.get_ticks_usec()
		var c := w.grid.query(sw.pos[i], Contagion.CONTAGION_R, sw)
		var nb := _r60_spread_targets_ref(sw, i, w.grid.results, c, b)
		var t2 := Time.get_ticks_usec()
		t_new += t1 - t0
		t_old += t2 - t1
		if na != nb or (na > 0 and a[0] != b[0]) or (na > 1 and a[1] != b[1]): differ += 1
		picks += na
	ok(differ == 0 and picks > 400, "R60: the spread's one walk picks 0.11.8's targets for every source (450 foes, %d picks, %d differ)" % [picks, differ])
	if OS.get_environment("PERF_BENCH") != "":
		print("  PERF the spread's pick: %.1f us a source (0.11.8's query and pick: %.1f us)" % [t_new / float(sw.n), t_old / float(sw.n)])

func _r60_spread_targets_ref(sw: Swarm, i: int, res: PackedInt32Array, count: int, out: PackedInt32Array) -> int:
	var s := sw.burn_stacks[i]
	var src := sw.pos[i]
	var a := -1
	var b := -1
	var ka := 0.0
	var kb2 := 0.0
	for q in count:
		var j := res[q]
		if j == i or j >= sw.n or sw.hp[j] <= 0.0 or (sw.flags[j] & Swarm.NO_TARGET) != 0 or sw.burn_stacks[j] >= s: continue
		var key := float(sw.burn_stacks[j]) * 1e7 + src.distance_squared_to(sw.pos[j])
		if a < 0 or key < ka:
			b = a; kb2 = ka
			a = j; ka = key
		elif b < 0 or key < kb2:
			b = j; kb2 = key
	var c := 0
	if a >= 0: out[0] = a; c = 1
	if b >= 0: out[1] = b; c = 2
	return c

## Foes alive carrying `flag`.
func _flag_n(w: World, flag: int) -> int:
	var c := 0
	for i in w.sw.n:
		if w.sw.hp[i] > 0.0 and (w.sw.flags[i] & flag) != 0: c += 1
	return c

func _ids(a: Array) -> String:
	return ",".join(PackedStringArray(a))

## Task 4 (spec B): Wardens, Mortars, Hunters, Firebrands and the closing seal, from threat_t, by act; telegraphed, on screen.
func _threat_tests() -> void:
	print("== mid-game intensity: threats")
	const ROLES := Swarm.F_WARDEN | Swarm.F_MORTAR | Swarm.F_HUNTER | Swarm.F_FIREBRAND
	const DT := 1.0 / 60.0
	# ---- when: threat_t, and which threats each act opens (pinnacle: no Warden, no seal)
	var wa := []
	for st in 5: wa.append(_world({"mode": "campaign", "stage": st, "hero": 0, "seed": 40 + st}))
	ok(wa[0].threat_t() == 320.0 and wa[1].threat_t() == 300.0 and wa[4].threat_t() == 300.0, "threat_t: 320 in Act I, 300 otherwise (%.0f, %.0f)" % [wa[0].threat_t(), wa[4].threat_t()])
	wa[0].t = 319.0
	wa[4].t = 299.0
	ok(wa[0].threats_open().is_empty() and wa[4].threats_open().is_empty(), "no threat is open before threat_t")
	var want_open := ["warden,hunter", "warden,hunter,mortar", "warden,hunter,mortar,firebrand", "warden,hunter,mortar,firebrand,seal", "warden,hunter,mortar,firebrand,seal"]
	var open_ok := true
	var open_s := ""
	for st in 5:
		wa[st].t = 330.0
		open_s += " A%d=%s" % [st + 1, _ids(wa[st].threats_open())]
		if _ids(wa[st].threats_open()) != want_open[st]: open_ok = false
	ok(open_ok, "threats by act: Act I only the Warden and the Hunters, then the Mortar, the Firebrand, the seal (%s)" % open_s)
	var wpn := _world({"mode": "pinnacle", "stage": 4, "hero": 0, "seed": 46})
	wpn.t = 400.0
	ok(_ids(wpn.threats_open()) == "hunter,mortar,firebrand", "R27: the pinnacle withholds the Warden and the seal (%s)" % _ids(wpn.threats_open()))
	wpn.terrain = null
	for k in 12: wpn._supply_foe(Content.E.BRUTE, Vector2(3000 + 40 * k, 0))
	wpn.director.phase = Director.Phase.BUILD
	wpn.director._step_seal()
	var pin_seal := 0
	for z in wpn.teles:
		if z.tag == World.SEAL_TAG: pin_seal += 1
	ok(_flag_n(wpn, Swarm.F_WARDEN) == 0 and pin_seal == 0, "R27: no Warden (%d) and no seal (%d) in the pinnacle" % [_flag_n(wpn, Swarm.F_WARDEN), pin_seal])

	# ---- roles through the supply: none before threat_t; caps (R26; Task 8: Wardens 3 alive / one per 25 s, Mortars 6, Firebrands 5)
	var ws := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 47})
	ws.terrain = null
	ws.t = 290.0
	for k in 20:
		for kind in [Content.E.BRUTE, Content.E.SPITTER, Content.E.CHARGER, Content.E.RUNNER]:
			ws._supply_foe(kind, Vector2(3000 + 30 * k, 200 * kind))
	ws.grid.build(ws.sw)
	ws._step_threats(DT)
	ok(_flag_n(ws, ROLES) == 0, "no role before threat_t: 80 foes supplied at t 290 and a threat step, %d roles" % _flag_n(ws, ROLES))
	ws.t = 310.0
	for k in 20:
		for kind in [Content.E.BRUTE, Content.E.SPITTER, Content.E.CHARGER]:
			ws._supply_foe(kind, Vector2(5000 + 30 * k, 200 * kind))
	var n_w := _flag_n(ws, Swarm.F_WARDEN)
	ok(n_w == 1 and _flag_n(ws, Swarm.F_MORTAR) == World.MORTAR_MAX and _flag_n(ws, Swarm.F_FIREBRAND) == World.FIREBRAND_MAX,
		"R26 caps at t 310: Wardens %d (one per 25 s), Mortars %d / %d, Firebrands %d / %d" % [n_w, _flag_n(ws, Swarm.F_MORTAR), World.MORTAR_MAX, _flag_n(ws, Swarm.F_FIREBRAND), World.FIREBRAND_MAX])
	ws.t = 334.0
	for k in 5: ws._supply_foe(Content.E.BRUTE, Vector2(7000 + 30 * k, 0))
	var n_w34 := _flag_n(ws, Swarm.F_WARDEN)
	ws.t = 336.0
	for k in 5: ws._supply_foe(Content.E.BRUTE, Vector2(7400 + 30 * k, 0))
	var n_w36 := _flag_n(ws, Swarm.F_WARDEN)
	ws.t = 362.0
	for k in 5: ws._supply_foe(Content.E.BRUTE, Vector2(7800 + 30 * k, 0))
	var n_w62 := _flag_n(ws, Swarm.F_WARDEN)
	ws.t = 400.0
	for k in 5: ws._supply_foe(Content.E.BRUTE, Vector2(8200 + 30 * k, 0))
	ok(n_w34 == 1 and n_w36 == 2 and n_w62 == 3 and _flag_n(ws, Swarm.F_WARDEN) == 3,
		"Wardens: one per 25 s (t 334: %d, t 336: %d, t 362: %d), at most 3 alive (t 400: %d)" % [n_w34, n_w36, n_w62, _flag_n(ws, Swarm.F_WARDEN)])
	var warden_i := -1
	for i in ws.sw.n:
		if (ws.sw.flags[i] & Swarm.F_WARDEN) != 0: warden_i = i
	ok(warden_i >= 0 and (ws.sw.flags[warden_i] & Swarm.F_ELITE) != 0 and ws.sw.kind[warden_i] == Content.E.BRUTE, "a Warden is an elite brute")
	# bosses and champions never take a role
	var bb := ws.spawn_foe(Content.E.BRUTE, Vector2(9000, 0), 0, Swarm.F_BOSS)
	var bs := ws.spawn_foe(Content.E.SPITTER, Vector2(9000, 100), 0, Swarm.F_HERALD)
	var bc := ws.spawn_foe(Content.E.CHARGER, Vector2(9000, 200), 0, Swarm.F_RIFTG)
	var ch := ws.spawn_foe(Content.E.BRUTE, Vector2(9000, 300), 1)
	ws.champ_uids.append(ws.sw.uid[ch])
	var made_any: bool = ws.make_warden(bb) or ws.make_mortar(bs) or ws.make_firebrand(bc) or ws.make_warden(ch)
	ok(not made_any and (ws.sw.flags[bb] & ROLES) == 0 and (ws.sw.flags[bs] & ROLES) == 0 and (ws.sw.flags[bc] & ROLES) == 0 and (ws.sw.flags[ch] & ROLES) == 0,
		"bosses (F_BOSS, F_HERALD, F_RIFTG) and a champion never take a role")
	# Act I: a spitter or a charger supplied after threat_t takes no role there
	var w1r := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 48})
	w1r.terrain = null
	w1r.t = 330.0
	for k in 10:
		w1r._supply_foe(Content.E.SPITTER, Vector2(3000 + 30 * k, 0))
		w1r._supply_foe(Content.E.CHARGER, Vector2(3000 + 30 * k, 200))
	ok(_flag_n(w1r, Swarm.F_MORTAR | Swarm.F_FIREBRAND) == 0, "Act I: no Mortar or Firebrand (%d)" % _flag_n(w1r, Swarm.F_MORTAR | Swarm.F_FIREBRAND))

	# ---- the Warden's ward: x0.3 damage taken inside its ring, never on a boss, gone soon after it dies
	var ww := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 49})
	ww.terrain = null
	ww.t = 330.0
	var wd := ww.spawn_foe(Content.E.BRUTE, Vector2(1000, 0), 0)
	ok(ww.make_warden(wd), "make_warden on a brute")
	var g_in := ww.spawn_foe(Content.E.GRUNT, Vector2(1060, 0), 0)
	var g_out := ww.spawn_foe(Content.E.GRUNT, Vector2(1400, 0), 0)
	var g_boss := ww.spawn_foe(Content.E.GRUNT, Vector2(1000, 60), 0, Swarm.F_BOSS)
	for i in [wd, g_in, g_out, g_boss]:
		ww.sw.hp[i] = 1.0e6
		ww.sw.mhp[i] = 1.0e6
	ww.grid.build(ww.sw)
	ww._step_threats(DT)
	ok(ww.sw.ward_t[g_in] > 0.0 and ww.sw.ward_t[g_out] == 0.0 and ww.sw.ward_t[g_boss] == 0.0 and ww.sw.ward_t[wd] == 0.0,
		"the ward pulse marks the grunt in the ring only: not the far one, the boss or the Warden itself (%.2f %.2f %.2f %.2f)" % [ww.sw.ward_t[g_in], ww.sw.ward_t[g_out], ww.sw.ward_t[g_boss], ww.sw.ward_t[wd]])
	var drops := []
	for i in [g_in, g_out, g_boss]:
		var h0: float = ww.sw.hp[i]
		ww.hit(i, 100.0, 0, Vector2.RIGHT, 0.0, 1)
		drops.append(h0 - ww.sw.hp[i])
	ok(absf(drops[0] - 30.0) < 0.01 and absf(drops[1] - 100.0) < 0.01 and absf(drops[2] - 100.0) < 0.01,
		"a hit of 100: warded grunt takes 30%% (%.2f), unwarded 100%% (%.2f), a boss inside the ring 100%% (%.2f)" % drops)
	ww.sw.ward_t[g_boss] = 0.6                                          # even if something marked it, a boss is never warded
	var hb: float = ww.sw.hp[g_boss]
	ww.hit(g_boss, 100.0, 0, Vector2.RIGHT, 0.0, 1)
	ok(absf(hb - ww.sw.hp[g_boss] - 100.0) < 0.01, "a boss with a ward mark still takes 100%% (%.2f)" % (hb - ww.sw.hp[g_boss]))
	var u_in := ww.sw.uid[g_in]
	ww.sw.remove(wd)                                                    # the Warden dies: its ward lapses within WARD_HOLD
	for k in 42: ww.sw.tick_timers(DT)
	var ug := ww.sw.index_of(u_in)
	var h1: float = ww.sw.hp[ug]
	ww.hit(ug, 100.0, 0, Vector2.RIGHT, 0.0, 1)
	ok(absf(h1 - ww.sw.hp[ug] - 100.0) < 0.01, "0.7 s after the Warden dies its grunt takes 100%% again (%.2f)" % (h1 - ww.sw.hp[ug]))

	# ---- the Mortar: never fires off screen (R12); a volley of 5 circles r 55 (Task 8: 3 before) that bite at 1.2 s, none before; shells land on screen
	var wm := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 50})
	wm.terrain = null
	wm.t = 330.0
	wm.pp = Vector2.ZERO
	wm.vel = Vector2.ZERO
	var mi := wm.spawn_foe(Content.E.SPITTER, Vector2(150, 0), 0)
	ok(wm.make_mortar(mi), "make_mortar on a spitter")
	wm.sw.pos[mi] = Vector2(0, 900)
	wm.sw.ai_t[mi] = -1.0
	wm.teles.clear()
	for k in 600: wm._step_threats(DT)
	ok(wm.teles.is_empty(), "R12: a Mortar off screen never fires (10 s due, %d telegraphs)" % wm.teles.size())
	wm.sw.pos[mi] = Vector2(150, 0)
	wm.sw.ai_t[mi] = -1.0                       # an unseen new Mortar holds its first wait (MORTAR_FIRST); due it again for this check
	wm._step_threats(DT)
	var shells := 0
	var shell_bad := 0
	for z in wm.teles:
		if z.tag != World.MORTAR_TAG: continue
		shells += 1
		if z.shape != 0 or z.r != 55.0 or absf(z.arm_max - 1.2) > 0.05 or not wm.on_screen(z.pos) or z.pos.distance_to(wm.pp) > 40.0 * sqrt(2.0) + 0.01 or not z.hostile: shell_bad += 1
	ok(shells == 5 and shell_bad == 0, "on screen, the Mortar fires a volley: %d circles r 55, arm 1.2, around pp + vel x 1.2 within 40 (%d bad)" % [shells, shell_bad])
	wm.hp = wm.max_hp
	wm.inv_t = 0.0
	var bite_t := -1.0
	for k in 90:
		wm._step_teles(DT)
		if bite_t < 0.0 and wm.hp < wm.max_hp: bite_t = (k + 1) * DT
	ok(bite_t >= 1.15 and bite_t <= 1.25, "the shells bite at 1.2 s +- 0.05 and never before (%.3f s)" % bite_t)
	wm.teles.clear()
	wm.vel = Vector2(1500, -900)                                            # aimed far past the edge: the shells still land on screen
	wm.sw.ai_t[mi] = -1.0
	wm._step_threats(DT)
	var on_n := 0
	for z in wm.teles:
		if z.tag == World.MORTAR_TAG and wm.on_screen(z.pos): on_n += 1
	ok(wm.teles.size() == 5 and on_n == 5, "a volley aimed off screen lands on screen (%d of %d)" % [on_n, wm.teles.size()])
	var ms := []
	wm.sw.ai_t[mi] = -1.0
	wm.sw.step_move(DT, wm.pp, ms, 1.0, null)
	ok(ms.is_empty(), "a Mortar no longer spits single shots")

	# ---- the Firebrand: its charge leaves a burning line (shape 2, width 36, life 4, arm 0.3, fire) that pushes the hero out
	var wf := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 51})
	wf.terrain = null
	wf.t = 330.0
	wf.pp = Vector2.ZERO
	var fi := wf.spawn_foe(Content.E.CHARGER, Vector2(200, 30), 0)
	ok(wf.make_firebrand(fi), "make_firebrand on a charger")
	wf.sw.set_ai(fi, 0, 0.0)
	var line: World.Tele = null
	var fshots := []
	for k in 180:
		wf.sw.step_move(DT, wf.pp, fshots, 1.0, null)
		wf._step_threats(DT)
		for z in wf.teles:
			if z.tag == World.FIRE_TAG: line = z
		if line != null: break
	var near_end := Vector2.INF
	if line != null:
		near_end = line.pos if line.pos.distance_to(wf.pp) <= (line.pos + line.dir * line.length).distance_to(wf.pp) else line.pos + line.dir * line.length
	ok(line != null and line.shape == 2 and line.width == 36.0 and absf(line.life - 4.0) < 0.001 and absf(line.arm_max - 0.3) < 0.001 and line.el == Content.El.FIRE
		and line.hostile and line.length > 100.0 and wf.on_screen(line.pos) and wf.on_screen(near_end),
		"a Firebrand's charge end leaves a burning line along its path, on screen (%s)" % (("len %.0f" % line.length) if line != null else "none"))
	if line != null:
		wf.pp = line.pos + line.dir * line.length * 0.5 + line.dir.orthogonal() * 5.0
		wf.prev_pp = wf.pp
		wf.hp = wf.max_hp
		wf.inv_t = 0.0
		for k in 24: wf._step_teles(DT)
		var ab := line.dir * line.length
		var tt := clampf((wf.pp - line.pos).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var dl := wf.pp.distance_to(line.pos + ab * tt)
		ok(dl >= line.width * 0.5 and wf.hp < wf.max_hp, "the line burns the hero standing in it when it arms and pushes it out (%.1f from its middle, half width 18)" % dl)
		ok(wf.inv_t == 0.0, "R31: the line's bite gives the hero no i-frames (inv_t %.2f)" % wf.inv_t)
		ok(line.col.h > 0.04 and absf(line.col.h - Content.WARN.h) > 0.05, "the burning line is orange, not the seal's warning red (hue %.2f vs %.2f)" % [line.col.h, Content.WARN.h])
		var pos_out := wf.pp
		for k in 30:
			wf.pp += -line.dir.orthogonal() * 150.0 * DT                   # walking into it: blocked
			wf._step_teles(DT)
		var ab2 := line.dir * line.length
		var tt2 := clampf((wf.pp - line.pos).dot(ab2) / ab2.length_squared(), 0.0, 1.0)
		ok(wf.pp.distance_to(line.pos + ab2 * tt2) >= line.width * 0.5 and (wf.pp - (line.pos + ab2 * tt2)).dot(pos_out - (line.pos + ab2 * tt2)) > 0.0, "walking into the burning line: the hero stays on its own side")

	# ---- the closing seal: arms harmlessly, then a band 40 wide shrinks 340 -> 80 over 6 s, 18% of max life a second (Task 8), no harm in the gap
	var wz := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 52})
	wz.terrain = null
	wz.t = 330.0
	wz.pp = Vector2(100, 50)
	var sz := wz.add_seal()
	ok(sz.shape == 1 and sz.pos == Vector2(100, 50) and sz.r == 340.0 and sz.r2 == 300.0 and absf(sz.arm_max - 1.0) < 0.001 and absf(sz.life - 7.0) < 0.001
		and absf(sz.slam - 1.0) < 0.001 and absf(sz.gap_ang - deg_to_rad(50.0)) < 0.001 and absf(sz.gap_dir.length() - 1.0) < 0.001 and wz.on_screen(sz.pos) and sz.hostile,
		"add_seal: a ring on the hero, r 340, band 40, arm 1.0 s, then 6 s shrinking and a 1 s slam (R29), a 50-degree gap")
	var c0 := sz.pos
	var side := sz.gap_dir.rotated(PI * 0.5)
	wz.hp = wz.max_hp
	wz.inv_t = 0.0
	for k in 54:                                                            # 0.9 s of arming, the hero standing in the band
		wz.pp = c0 + side * (sz.r - 20.0)
		wz._step_teles(DT)
	ok(wz.hp == wz.max_hp, "the seal is harmless while it arms (%.1f of %.1f)" % [wz.hp, wz.max_hp])
	for k in 6: wz._step_teles(DT)
	var hp_a := wz.hp
	var bites := []
	var lost := 0.0
	for k in 135:                                                           # 2.25 s in the band (moving with it): bites at +0.5, 1.0, 1.5, 2.0
		wz.pp = c0 + side * (sz.r - 20.0)
		var h0 := wz.hp
		wz._step_player_timers(DT)                                          # the hero's i-frames run out between bites
		wz._step_teles(DT)
		if wz.hp < h0: bites.append(h0 - wz.hp)
	lost = hp_a - wz.hp
	var bite_bad := 0
	for b in bites:
		if absf(float(b) - wz.max_hp * 0.09) > 0.01: bite_bad += 1
	ok(bites.size() == 4 and bite_bad == 0, "in the band: a bite of 9%% of max life every 0.5 s, 18%%/s (%d bites in 2.25 s, %.1f%% lost, %d off)" % [bites.size(), 100.0 * lost / wz.max_hp, bite_bad])
	ok(absf(sz.r - (340.0 - 260.0 * 2.25 / 6.0)) < 1.0 and absf(sz.r - sz.r2 - 40.0) < 0.01, "the seal shrinks 340 -> 80 over 6 s (r %.1f after 2.25 s, band %.1f)" % [sz.r, sz.r - sz.r2])
	# R31: a seal bite gives no i-frames, so a contact or a Mortar's shell in the same second still lands
	var b31 := false
	var inv31 := -1.0
	for k in 40:
		wz.pp = c0 + side * (sz.r - 20.0)
		var h31 := wz.hp
		wz._step_teles(DT)
		if wz.hp < h31:
			b31 = true
			inv31 = wz.inv_t
			break
	var h_contact := wz.hp
	var contact_in := wz.hurt_player(5.0, "a contact")
	var h_shell := wz.hp
	wz._step_player_timers(1.0)                                             # the contact's own i-frames run out
	var shell := wz.add_tele(0, wz.pp, World.MORTAR_R, 0.1, 0.0, 7.0, true, false, -1, Color(Content.WARN, 0.55), World.MORTAR_TAG)
	for k in 12:
		wz.pp = c0 + side * (sz.r - 20.0)
		shell.pos = wz.pp
		wz._step_teles(DT)
	ok(b31 and inv31 == 0.0 and contact_in and wz.hp < h_shell and h_contact - h_shell > 0.0,
		"R31: a seal bite leaves no i-frames (inv_t %.2f); a contact right after it lands (%.1f) and so does a shell (%.1f)" % [inv31, h_contact - h_shell, h_shell - wz.hp])
	var hp_g := wz.hp
	for k in 60:                                                            # 1 s in the gap, at the band's radius
		wz.pp = c0 + sz.gap_dir * (sz.r - 20.0)
		wz._step_player_timers(DT)
		wz._step_teles(DT)
	ok(wz.hp == hp_g, "never inside the gap (%.1f lost)" % (hp_g - wz.hp))
	var rr := sz.r - 20.0
	ok(not wz.tele_contains(sz, c0 + sz.gap_dir.rotated(0.40) * rr, 0.0) and wz.tele_contains(sz, c0 + sz.gap_dir.rotated(0.50) * rr, 0.0)
		and wz.tele_contains(sz, c0 + sz.gap_dir.rotated(-0.50) * rr, 0.0) and not wz.tele_contains(sz, c0, 0.0),
		"tele_contains: the gap is 50 degrees wide around gap_dir, the centre is clear")
	while sz.life > 0.9 and wz.teles.has(sz): wz._step_teles(DT)            # into the slam (its last second)
	ok(absf(sz.r - 80.0) < 0.1 and sz.r2 == 0.0 and wz.teles.has(sz), "R29: after the 6 s shrink the seal is at r 80 (%.2f) and slams: the whole disc (r2 %.1f)" % [sz.r, sz.r2])
	ok(wz.tele_contains(sz, c0 + sz.gap_dir * 10.0, 0.0) and not wz.tele_contains(sz, c0 + sz.gap_dir * 30.0, 0.0) and wz.tele_contains(sz, c0 - sz.gap_dir * 60.0, 0.0),
		"R29: in the slam the gap stays clear only from 20 out (10: hit, 30: clear, 60 on the far side: hit)")
	for k in 70: wz._step_teles(DT)
	ok(not wz.teles.has(sz), "the seal is gone after its slam")
	# R29: standing still at the centre is no longer safe; standing in the gap 60 out still is
	var slam_hp := func(at_gap: bool) -> Array:
		var w2 := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 57})
		w2.terrain = null
		w2.t = 330.0
		w2.pp = Vector2(-40, 20)
		var z2 := w2.add_seal()
		var c2 := z2.pos
		var spot := c2 + z2.gap_dir * 60.0 if at_gap else c2
		var lost_shrink := 0.0
		var lost_slam := 0.0
		while w2.teles.has(z2):
			w2.pp = spot
			var h2 := w2.hp
			var slamming := z2.arm <= 0.0 and z2.life <= z2.slam + 0.001
			w2._step_player_timers(DT)
			w2._step_teles(DT)
			if slamming or (z2.arm <= 0.0 and z2.life <= z2.slam): lost_slam += h2 - w2.hp
			else: lost_shrink += h2 - w2.hp
		return [lost_shrink, lost_slam, w2.max_hp]
	var at_c: Array = slam_hp.call(false)
	var at_g: Array = slam_hp.call(true)
	ok(float(at_c[0]) == 0.0 and float(at_c[1]) > 0.0, "R29: a hero standing still at the seal's centre is hit by the slam (%.0f%% of max life; %.0f during the shrink)" % [100.0 * float(at_c[1]) / float(at_c[2]), float(at_c[0])])
	ok(float(at_g[0]) + float(at_g[1]) == 0.0, "R29: a hero in the gap 60 out takes nothing, slam included (%.1f)" % (float(at_g[0]) + float(at_g[1])))
	# the Director: once per 45-60 s, never in a Peak, only where the seal is open
	var wd4 := _world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 53})
	var seals := func(w: World) -> int:
		var c := 0
		for z in w.teles:
			if z.tag == World.SEAL_TAG: c += 1
		return c
	wd4.t = 290.0
	wd4.director.phase = Director.Phase.BUILD
	wd4.director._step_seal()
	var s_before: int = seals.call(wd4)
	wd4.t = 345.0
	wd4.director.phase = Director.Phase.PEAK
	wd4.director._step_seal()
	var s_peak: int = seals.call(wd4)
	# R30: the first seal of a run comes at threat_t + 20-40 s (BUILD from t 300, one step every 0.1 s)
	var wf4 := _world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 58})
	wf4.director.phase = Director.Phase.BUILD
	var first_t := -1.0
	var tt4 := 299.0
	while tt4 < 360.0 and first_t < 0.0:
		wf4.t = tt4
		wf4.director._step_seal()
		if seals.call(wf4) > 0: first_t = tt4
		tt4 += 0.1
	ok(first_t >= 320.0 - 0.05 and first_t <= 340.0 + 0.11, "R30: the first seal comes at threat_t + 20-40 s (t %.1f)" % first_t)
	wd4.director.phase = Director.Phase.BUILD
	wd4.t = wd4.director.seal_t if wd4.director.seal_t > 0.0 else 345.0
	wd4.director._step_seal()
	wd4.director._step_seal()
	var s_one: int = seals.call(wd4)
	var t_one := wd4.t
	wd4.teles.clear()
	wd4.t = t_one + 44.0
	wd4.director._step_seal()
	var s_44: int = seals.call(wd4)
	wd4.t = t_one + 61.0
	wd4.director._step_seal()
	ok(s_before == 0 and s_peak == 0 and s_one == 1 and s_44 == 0 and seals.call(wd4) == 1, "Director: a seal in Act IV after threat_t, none in a Peak, one per 45-60 s (%d %d %d %d %d)" % [s_before, s_peak, s_one, s_44, seals.call(wd4)])
	wd4.teles.clear()
	wd4.boss_spawned = true
	wd4.t = t_one + 200.0
	wd4.director._step_seal()
	ok(seals.call(wd4) == 0, "R30: no new seal once the act boss is up (%d)" % seals.call(wd4))
	var wd3 := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 54})
	wd3.t = 400.0
	wd3.director.phase = Director.Phase.BUILD
	wd3.director._step_seal()
	ok(seals.call(wd3) == 0, "no seal in Act III")

	# ---- Hunters: 9 runners in a V past the edge ahead, first to pp + move_dir x 200, then homing; one pack per 25 s (Task 8: 7 per 35 s before)
	var wh := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 55})
	wh.terrain = null
	wh.pp = Vector2.ZERO
	wh.vel = Vector2(150, 0)
	wh.t = 310.0
	wh.grid.build(wh.sw)
	wh._step_threats(DT)
	var h_before := _flag_n(wh, Swarm.F_HUNTER)
	wh.t = 321.0
	wh._step_threats(DT)
	var h_ahead := 0
	var h_on := 0
	var goal := wh.pp + Vector2.RIGHT * 200.0
	var wp_far := 0
	var hunters: Array[int] = []
	for i in wh.sw.n:
		if (wh.sw.flags[i] & Swarm.F_HUNTER) == 0: continue
		hunters.append(wh.sw.uid[i])
		if wh.sw.pos[i].x > wh.pp.x: h_ahead += 1
		if wh.on_screen(wh.sw.pos[i]): h_on += 1
		if wh.sw.dir[i].distance_to(goal) > 150.0: wp_far += 1      # its place in the V: 34 x rank from the point (rank 4 of 9: 136)
	ok(h_before == 0 and hunters.size() == 9 and h_ahead == 9 and h_on == 0 and wp_far == 0 and wh.sw.kind[wh.sw.index_of(hunters[0])] == Content.E.RUNNER,
		"Hunters: none before threat_t (%d); 9 runners (%d) past the edge ahead (%d ahead, %d on screen), heading near pp + move_dir x 200 (%d far)" % [h_before, hunters.size(), h_ahead, h_on, wp_far])
	var d0 := {}
	for u in hunters:
		var i := wh.sw.index_of(u)
		d0[u] = wh.sw.pos[i].distance_to(wh.sw.dir[i])
	var hshots := []
	for k in 30: wh.sw.step_move(DT, wh.pp, hshots, 1.0, null)
	var closer := 0
	for u in hunters:
		var i := wh.sw.index_of(u)
		if wh.sw.pos[i].distance_to(wh.sw.dir[i]) < float(d0[u]) - 20.0: closer += 1
	for k in 600: wh.sw.step_move(DT, wh.pp, hshots, 1.0, null)
	var homing := 0
	for u in hunters:
		if wh.sw.ai_s[wh.sw.index_of(u)] == 1: homing += 1
	ok(closer == 9 and homing == 9, "Hunters run to their waypoint first (%d of 9 closer after 0.5 s), then home (%d of 9)" % [closer, homing])
	wh.t = 345.0
	wh._step_threats(DT)
	var h_345 := _flag_n(wh, Swarm.F_HUNTER)
	wh.t = 347.0
	wh._step_threats(DT)
	ok(h_345 == 9 and _flag_n(wh, Swarm.F_HUNTER) == 18, "one Hunter pack per 25 s (%d at t 345, %d at t 347)" % [h_345, _flag_n(wh, Swarm.F_HUNTER)])

	# ---- every role's telegraph is on screen when it is made (R6): a portrait screen, 40 s of a real Act V run at t 300
	var wo := _world({"mode": "campaign", "stage": 4, "hero": 1, "seed": 56})
	wo.set_view(_poly(250, 556))
	wo.t = 300.0
	wo.swarm_t = 1.0e9
	wo.champions_met = 2
	wo.need = 1.0e12
	wo.stats.set_source("test", [["invuln", "add", 1.0]])
	wo.director.seal_t = 300.0                                              # a seal due at once (the first seal's delay is tested above)
	wo.lockdown._next = 99                                                  # no Lockdown (it would hold the seal, R32)
	for k in 7:
		var a := TAU * k / 7.0
		var oi := wo.spawn_foe(Content.E.SPITTER if k < 4 else Content.E.CHARGER, wo.pp + Vector2(cos(a), sin(a)) * (160.0 + 90.0 * k), 0)
		if k < 4: wo.make_mortar(oi)
		else: wo.make_firebrand(oi)
		wo.sw.hp[oi] = 1.0e9
		wo.sw.mhp[oi] = 1.0e9
	var seen := {}
	var made := {World.MORTAR_TAG: 0, World.FIRE_TAG: 0, World.SEAL_TAG: 0}
	var off_n := 0
	for k in 2400:
		wo.in_move = Vector2.from_angle(wo.t * 0.35) * 0.8
		wo.step(DT)
		for z in wo.teles:
			if seen.has(z) or not made.has(z.tag): continue
			seen[z] = true
			made[z.tag] += 1
			var anchor_on := wo.on_screen(z.pos)
			if z.shape == 2:
				var e2 := z.pos + z.dir * z.length
				anchor_on = anchor_on and wo.on_screen(e2 if e2.distance_to(wo.pp) < z.pos.distance_to(wo.pp) else z.pos)
			if not anchor_on: off_n += 1
	ok(made[World.MORTAR_TAG] > 0 and made[World.FIRE_TAG] > 0 and made[World.SEAL_TAG] > 0 and off_n == 0,
		"every role's telegraph is on screen when made: %d shells, %d burning lines, %d seals, %d off screen" % [made[World.MORTAR_TAG], made[World.FIRE_TAG], made[World.SEAL_TAG], off_n])

## A world for a Lockdown test at run time t: both champions met, no event, Whisperer or Rift Gate to come, the schedule
## spent (a test starts its own Lockdown), the hero invulnerable and never levelling.
func _lock_world(cfg: Dictionary, t: float) -> World:
	var w := _world(cfg)
	w.t = t
	w.champions_met = 2
	w.director.next_t = 1.0e9
	w.director.whisper_t = 1.0e9
	w.director.gate_t = 1.0e9
	w.lockdown._next = 99
	w.need = 1.0e12
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	return w

## Kills every foe of the current Lockdown wave (through hit and the reap, as a weapon would).
func _kill_wave(w: World) -> int:
	var n := 0
	for i in w.sw.n:
		if w.sw.tag[i] == Lockdown.FOE_TAG:
			w.hit(i, 1.0e12, 0, Vector2.RIGHT, 0.0, 0)
			n += 1
	w._reap()
	return n

func _tagged(w: World) -> Array[int]:
	var out: Array[int] = []
	for i in w.sw.n:
		if w.sw.tag[i] == Lockdown.FOE_TAG and w.sw.hp[i] > 0.0: out.append(i)
	return out

## A walkable centre (body clear of props) with ground of terrain type `kind` where the ring's hold line (r - 10) and its
## spawn circle (r - 30) fall in one direction: [centre, direction], or [] when the search finds none.
func _lock_edge(w: World, rr: float, kind: int) -> Array:
	var T := w.terrain
	for ring in range(4, 30):
		for k in ring * 6:
			var c := Vector2.from_angle(TAU * k / (ring * 6)) * ring * 160.0
			if not T.passable(c) or not T.props_clear(c, World.HERO_R): continue
			for j in 24:
				var d := Vector2.from_angle(TAU * j / 24.0)
				var a := T.type_at(c + d * (rr - Lockdown.HOLD_IN))
				var b := T.type_at(c + d * (rr - Lockdown.SPAWN_IN))
				if a == kind and b == kind: return [c, d]
	return []

## Walls off a band three cells wide on a bearing from c, from r0 out to r1 (test only: writes CLIFF into the terrain's
## cached chunks; three wide, as a bearing along a cell edge samples the cells either side of it).
func _wall_ray(T: Terrain, c: Vector2, d: Vector2, r0: float, r1: float) -> void:
	var x := r0
	while x <= r1:
		for side in [-1.0, 0.0, 1.0]:
			var cc := T.cell_of(c + d * x + d.orthogonal() * Terrain.CELL * side)
			var ck := Vector2i(floori(float(cc.x) / Terrain.CN), floori(float(cc.y) / Terrain.CN))
			var ch := T.chunk(ck)
			var b: PackedByteArray = ch[1]
			b[(cc.y - ck.y * Terrain.CN) * Terrain.CN + (cc.x - ck.x * Terrain.CN)] = Terrain.CLIFF
			ch[1] = b
		x += 4.0

## Task 5 (spec C): Lockdowns, a ring sealed on the hero for three waves. The brief's checks, the one spawner switch (R32),
## the calm (R14), the timer (R13), the schedule (R33, R35), walkable ground at a lake, lava, the void or a cliff (review
## focus 3) and end_run's clean-up (review focus 1).
func _lockdown_tests() -> void:
	print("== mid-game intensity: Lockdowns")
	const DT := 1.0 / 60.0
	var titles: Array = []
	# ---- when: Act I at 390, the other acts at 270 and 390; campaign (the Daily Rift too) and atlas only
	var node := {"id": 0, "x": 0, "y": 0, "tier": 1, "biome": 1, "mods": [], "kind": "map", "done": false, "open": true}
	var when := [[{"mode": "campaign", "stage": 1}, [270.0, 390.0]], [{"mode": "campaign", "stage": 4}, [270.0, 390.0]],
		[{"mode": "campaign", "stage": 0}, [390.0]], [{"mode": "campaign", "stage": 0, "daily": true}, [390.0]],
		[{"mode": "atlas", "node": node}, [270.0, 390.0]], [{"mode": "rift", "gr": 1}, []], [{"mode": "pinnacle", "stage": 4}, []]]
	var when_bad := ""
	for c in when:
		var cfg: Dictionary = (c[0] as Dictionary).duplicate()
		cfg["hero"] = 0
		cfg["seed"] = 70
		var wt := _world(cfg)
		if wt.lockdown_times() != (c[1] as Array): when_bad += " %s/%d=%s" % [cfg.mode, wt.stage, str(wt.lockdown_times())]
		if (c[1] as Array).is_empty():
			wt.t = 300.0
			if wt.lockdown.start(wt): when_bad += " %s started" % cfg.mode
	ok(when_bad == "", "lockdown_times: Act II-V 270 and 390, Act I 390 (the daily too), atlas by its act, rift and pinnacle never and start() refuses there%s" % when_bad)
	ok(Lockdown.ring_r(_poly(557.8, 313.8)) == 260.0 and Lockdown.ring_r(_poly(300, 650)) == 260.0 and absf(Lockdown.ring_r(_poly(520, 1100)) - 416.0) < 0.01
		and absf(Lockdown.ring_r(PackedVector2Array([Vector2(-501, -330), Vector2(501, -330), Vector2(279, 227), Vector2(-279, 227)])) - 260.0) < 0.01,
		"ring r: 0.8 x the polygon's short half extent, at least 260 (16:9 %.0f, portrait %.0f, wide 520 x 1100 %.0f)" % [Lockdown.ring_r(_poly(557.8, 313.8)), Lockdown.ring_r(_poly(300, 650)), Lockdown.ring_r(_poly(520, 1100))])
	# the schedule runs inside World.step: Act II, a Lockdown at 270
	var ws := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 71}, 269.5)
	ws.lockdown._next = 0
	ws.weapons.clear()
	var start_t := -1.0
	for k in 60:
		ws.step(DT)
		if start_t < 0.0 and ws.lockdown.active: start_t = ws.t
	ok(ws.lockdown.active and absf(start_t - 270.0) < 0.05 and ws.lockdown.wave == 1 and ws.lockdown.center.distance_to(ws.pp) < 300.0,
		"World.step starts Act II's first Lockdown at 270 (%.2f) on the hero, wave 1" % start_t)

	# ---- R13: the timer counts sim time only
	var wt2 := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 72}, 300.0)
	wt2.weapons.clear()                                             # no kill, no hit-stop: every step is 1/60 s of sim time
	ok(wt2.lockdown.start(wt2) and wt2.lockdown.left == 75.0, "start(): left starts at 75")
	for k in 60: wt2.step(DT)
	var left60 := wt2.lockdown.left
	OS.delay_msec(300)                                              # a level-up screen open for 0.3 s: nothing steps the World
	ok(absf(left60 - 74.0) <= 0.02 and wt2.lockdown.left == left60, "R13: 60 steps of 1/60 s take left 75 -> %.3f (74 +- 0.02); 0.3 s of real time without a step leave it at %.3f" % [left60, wt2.lockdown.left])

	# ---- three waves, then a chest and full flasks; the calm (R14)
	var wv := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 73}, 330.0)
	wv.banner.connect(func(tt: String, _s: String, _c: Color) -> void: titles.append(tt))
	wv.lockdown.start(wv)
	var L := wv.lockdown
	_stream_out(wv)                                                 # 0.13 goal 2: a wave streams in from its breaches
	var by_breach := 0
	for i in _tagged(wv):
		var near := INF
		for bp in L.breaches: near = minf(near, wv.sw.pos[i].distance_to(bp))
		if near <= Lockdown.BREACH_LEN * 0.5 + 0.01 and L.inside(wv.sw.pos[i], Lockdown.SPAWN_IN - 0.01): by_breach += 1
	var n1 := _tagged(wv).size()
	ok(n1 == 54 and by_breach == 54, "wave 1, streamed out: 54 foes tagged to it (%d), each within 40 of a breach at r - 30 or nearer the centre (%d)" % [n1, by_breach])
	_kill_wave(wv)
	L.step(wv, DT)
	_stream_out(wv)
	var t2 := _tagged(wv)
	var wardens := 0
	for i in t2:
		if (wv.sw.flags[i] & Swarm.F_WARDEN) != 0: wardens += 1
	ok(L.wave == 2 and t2.size() == 67 and wardens >= 1, "wave 2 when wave 1's stream has ended and its foes are dead: 66 + a Warden (%d tagged, %d Wardens)" % [t2.size(), wardens])
	_kill_wave(wv)
	L.step(wv, DT)
	_stream_out(wv)
	var t3 := _tagged(wv)
	var mini := -1
	for i in t3:
		if wv.sw.kind[i] == Content.E.BRUTE and wv.sw.mhp[i] > float(Content.ENEMIES[Content.E.BRUTE].hp) * wv.hp_mult() * World.ELITE_LIFE * Lockdown.MINI_HP * 0.99: mini = i
	var want_hp := float(Content.ENEMIES[Content.E.BRUTE].hp) * wv.hp_mult() * World.ELITE_LIFE * Lockdown.MINI_HP
	ok(L.wave == 3 and t3.size() == 79 and mini >= 0 and (wv.sw.flags[mini] & Swarm.F_ELITE) != 0 and wv.sw.affix[mini] != 0
		and absf(wv.sw.mhp[mini] - want_hp) < want_hp * 0.001 and not wv.champ_uids.has(wv.sw.uid[mini]),
		"wave 3: 78 + a mini-champion, an elite brute with an affix and life x5 x MINI_HP (%d tagged, mhp %.0f vs %.0f), not a Rift Champion" % [t3.size(), wv.sw.mhp[mini] if mini >= 0 else -1.0, want_hp])
	for fl in wv.flasks: fl.c = 0.0
	var picks0 := wv.picks.size()
	_kill_wave(wv)
	L.step(wv, DT)
	var chest := {}
	for p in wv.picks.slice(picks0):
		if p.k == "item": chest = p
	var full := wv.flasks.all(func(fl): return float(fl.c) == float(fl.max))
	ok(not L.active and L.cleared == 1 and not chest.is_empty() and (chest.pos as Vector2).distance_to(L.center) < 15.0 and int(chest.data.rarity) >= Content.Rarity.RARE
		and full and titles.has("Lockdown broken"), "three waves cleared: inactive, a chest at the centre (rarity %s, %.1f off: add_pick scatters 10), every flask full (%s), \"Lockdown broken\"" % [str(chest.get("data", {}).get("rarity", -1)), (chest.get("pos", Vector2.INF) as Vector2).distance_to(L.center), str(full)])
	var calm_on := wv.spawner_paused()
	for k in 354: L.step(wv, DT)                                    # 5.9 s
	var calm_59 := wv.spawner_paused()
	for k in 12: L.step(wv, DT)
	ok(calm_on and calm_59 and not wv.spawner_paused(), "R14: a cleared Lockdown keeps the spawner off 6 s more (%s at 5.9 s, %s at 6.1 s)" % [str(calm_59), str(wv.spawner_paused())])
	# the chest: RARE in Acts I-II, LEGENDARY one time in four in Acts III-V
	var leg := [0, 0]
	for st in [1, 3]:
		var wr := _world({"mode": "campaign", "stage": st, "hero": 0, "seed": 74 + st})
		for k in 400:
			if wr.lockdown.chest_rarity(wr) == Content.Rarity.LEGENDARY: leg[0 if st == 1 else 1] += 1
	ok(leg[0] == 0 and absf(leg[1] / 400.0 - 0.25) < 0.06, "the chest: RARE in Act II (%d of 400 legendary), LEGENDARY 25%% in Act IV (%.2f)" % [leg[0], leg[1] / 400.0])

	# ---- 75 s without clearing: the seal fades, no chest, no calm; the wave's foes stay as ordinary foes
	var wo := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 76}, 300.0)
	wo.terrain = null
	titles.clear()
	wo.banner.connect(func(tt: String, _s: String, _c: Color) -> void: titles.append(tt))
	wo.lockdown.start(wo)
	var n_alive := wo.sw.n
	for k in 149: wo.lockdown.step(wo, 0.5)
	var at_745 := wo.lockdown.active
	wo.lockdown.step(wo, 0.5)
	var items := wo.picks.filter(func(p): return p.k == "item").size()
	ok(at_745 and not wo.lockdown.active and wo.lockdown.timed_out == 1 and wo.lockdown.cleared == 0 and items == 0 and titles.has("The seal fades")
		and not wo.spawner_paused() and _tagged(wo).is_empty() and wo.sw.n == n_alive + 54,
		"75 s without clearing: inactive (active at 74.5 s: %s), no chest (%d items), \"The seal fades\", no calm, wave 1's %d streamed foes alive and untagged" % [str(at_745), items,
		wo.sw.n - n_alive])

	# ---- the ring holds the hero: back to r - 10 toward the centre, a sting of 4% of max life at most once a 0.5 s
	var wh := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 77}, 300.0)
	wh.terrain = null
	wh.stats.set_source("t", [])
	wh.lockdown.start(wh)
	var LH := wh.lockdown
	var hp0 := wh.hp
	wh.pp = LH.center + Vector2(LH.r + 40.0, 0)
	wh.vel = Vector2(150, 0)
	LH.step(wh, DT)
	var put := wh.pp.distance_to(LH.center)
	var lost1 := hp0 - wh.hp
	ok(absf(put - (LH.r - 10.0)) < 0.01 and absf(lost1 - wh.max_hp * 0.04) < 0.001 and wh.vel.x <= 0.0 and LH.stings == 1,
		"a hero past the ring is put back at r - 10 (%.2f of %.0f), keeps no speed outward, loses 4%% of max life (%.2f)" % [put, LH.r, lost1])
	for k in 12:                                                     # 0.2 s: pushed out again each tick, no second sting yet
		wh.pp = LH.center + Vector2(0, LH.r + 20.0)
		LH.step(wh, DT)
	var lost2 := hp0 - wh.hp
	for k in 24:
		wh.pp = LH.center + Vector2(0, LH.r + 20.0)
		LH.step(wh, DT)
	ok(absf(lost2 - lost1) < 0.001 and LH.stings == 2 and wh.lockdown.inside(wh.pp, 9.99), "the sting comes at most once a 0.5 s (%d stings over 0.6 s)" % LH.stings)
	wh.roll_t = 0.2
	var hp_r := wh.hp
	for k in 40:
		wh.pp = LH.center + Vector2(-LH.r - 30.0, 0)
		LH.step(wh, DT)
	ok(wh.hp == hp_r and wh.lockdown.inside(wh.pp, 9.99) and wh.metrics.perfect == 0, "a hero rolling into the ring is put back but not stung (no perfect dodge off the wall)")
	wh.roll_t = 0.0
	wh.pp = LH.center + Vector2(LH.r - 60.0, 0)
	wh.jump_from = wh.pp
	wh.jump_to = wh.pp + Vector2(200, 0)
	wh.jump_t = World.JUMP_TIME
	LH.step(wh, DT)
	ok(wh.lockdown.inside(wh.jump_to, 9.99), "a jump across the ring comes down inside it (%.1f from the centre)" % wh.jump_to.distance_to(LH.center))

	# ---- review focus 3: a lake, lava, the void, a cliff where the ring reaches: the waves on walkable ground inside the ring,
	# the hero put back on walkable ground (the Mossglen seed has a lake inside the ring)
	for cs in [[0, 81, Terrain.DEEP, "Mossglen Hollow: a lake"], [1, 82, Terrain.DEEP, "Act II: lava"], [3, 83, Terrain.DEEP, "Act IV: the void"], [1, 84, Terrain.CLIFF, "Act II: a cliff"]]:
		var we := _lock_world({"mode": "campaign", "stage": cs[0], "hero": 0, "seed": cs[1]}, 300.0)
		var found := _lock_edge(we, Lockdown.R_MIN, cs[2])
		if found.is_empty():
			ok(false, "%s: no centre found with that ground where the ring reaches" % cs[3])
			continue
		we.pp = found[0]
		we.lockdown.start(we)
		_stream_out(we)
		var LE := we.lockdown
		var off := 0
		var tg := _tagged(we)
		for i in tg:
			if not we.terrain.passable(we.sw.pos[i]) or not LE.inside(we.sw.pos[i], 29.99): off += 1
		var holes := 0
		for j in 48:
			if not we.terrain.passable(found[0] + (found[1] as Vector2).rotated(TAU * j / 48.0) * (LE.r - 10.0)): holes += 1
		var bad_push := 0
		for j in 9:                                                  # the hero past the ring around that direction, even inside the hazard
			we.pp = found[0] + (found[1] as Vector2).rotated(deg_to_rad(-40.0 + 10.0 * j)) * (LE.r + 30.0)
			LE.step(we, DT)
			if not we.terrain.passable(we.pp) or not LE.inside(we.pp, 9.99): bad_push += 1
		ok(LE.active and tg.size() == 54 and off == 0 and holes > 0 and bad_push == 0,
			"%s inside the ring (%d of 48 points on the hold line impassable): 54 wave foes, %d off walkable ground or outside; the hero put back on walkable ground inside, %d of 9 not" % [cs[3], holes, off, bad_push])

	# ---- R32: one switch. While a Lockdown runs in Act I, _spawn only decays the kill rate: no rate path (spawn_acc frozen), no
	# floor pack, no straggler move, no 40 s swarm, no champion; no Hunter pack; no new seal. (0.13 goal 2: in Acts II-V the rate
	# path alone runs at LOCK_SUPPLY during a wave; _breach_tests checks that and that nothing else of the spawner comes.)
	var wp := _lock_world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 78}, 330.0)
	wp.terrain = null
	wp.champions_met = 1                                            # champion 2 (320 s) is due
	wp.lockdown.start(wp)
	wp.swarm_t = wp.t - 75.0                                        # the 40 s swarm fell due long ago
	wp._hunter_next = 0.0
	wp.spawn_acc = 0.5
	for k in 5: wp._note_kill()
	var stray := wp.spawn_foe(Content.E.GRUNT, wp.pp + Vector2(-2000, 0), 0)
	wp.sw.set_flags(stray, wp.sw.flags[stray] | Swarm.F_STRAY)       # moved at the next sweep, were the sweep running
	var stray_u := wp.sw.uid[stray]
	var stray_p := wp.sw.pos[stray]
	var n0 := wp.sw.n
	var kr0 := wp.kill_rate()
	for k in 180:
		wp.t += DT
		wp.grid.build(wp.sw)
		wp._spawn(DT)
		wp._step_threats(DT)
	ok(wp.sw.n == n0 and wp.spawn_acc == 0.5 and wp.champions_met == 1 and _flag_n(wp, Swarm.F_HUNTER) == 0 and wp.sw.pos[wp.sw.index_of(stray_u)] == stray_p and wp.kill_rate() < kr0,
		"R32: 3 s of an Act I Lockdown: no foe from the spawner (%d -> %d), spawn_acc held (%.2f), no champion, no Hunter pack, no straggler moved, the kill rate decays (%.2f -> %.2f)" % [n0, wp.sw.n, wp.spawn_acc, kr0, wp.kill_rate()])
	wp.lockdown.stop(wp, false)
	var runners0 := 0
	for i in wp.sw.n:
		if wp.sw.kind[i] == Content.E.RUNNER: runners0 += 1
	wp._spawn(DT)
	var runners1 := 0
	for i in wp.sw.n:
		if wp.sw.kind[i] == Content.E.RUNNER: runners1 += 1
	var swarm_next := wp.swarm_t
	wp.t += DT
	wp._spawn(DT)
	var runners2 := 0
	for i in wp.sw.n:
		if wp.sw.kind[i] == Content.E.RUNNER: runners2 += 1
	ok(runners1 - runners0 >= 22 and runners2 - runners1 < 22 and absf(swarm_next - (wp.t - DT + 40.0)) < 0.01 and wp.champions_met == 2,
		"R32 on resume: the overdue 40 s swarm comes once (+%d runners, then +%d), next due 40 s from now (%.1f), champion 2 comes" % [runners1 - runners0, runners2 - runners1, swarm_next - wp.t])
	var wd := _lock_world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 79}, 340.0)
	wd.terrain = null
	wd.director.phase = Director.Phase.BUILD
	wd.director.seal_t = 330.0
	wd.lockdown.start(wd)
	wd.director._step_seal()
	var seals_in := wd.teles.filter(func(z): return z.tag == World.SEAL_TAG).size()
	wd.lockdown.stop(wd, false)
	wd.director._step_seal()
	var seals_out := wd.teles.filter(func(z): return z.tag == World.SEAL_TAG).size()
	ok(seals_in == 0 and seals_out == 1, "R32: no seal while a Lockdown runs (%d); the overdue one comes once it ends (%d)" % [seals_in, seals_out])
	# R35: the boss is the one exception: it comes on time through the calm, and ends the calm
	var wb := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 80}, 476.0)
	wb.lockdown.start(wb)
	for k in 3:
		_stream_out(wb)
		_kill_wave(wb)
		wb.lockdown.step(wb, DT)
	var calm_at := wb.lockdown.calm
	var boss_t := -1.0
	while wb.t < 481.0:
		wb.t += DT
		wb.lockdown.step(wb, DT)
		wb._spawn(DT)
		if boss_t < 0.0 and wb.boss_spawned: boss_t = wb.t
	ok(wb.lockdown.cleared == 1 and calm_at > 5.9 and absf(boss_t - 480.0) < 0.05 and wb.lockdown.calm == 0.0 and not wb.spawner_paused(),
		"R35: the boss comes at 480 (%.2f) through a calm (%.1f s left at 476), and ends it (calm %.1f, paused %s)" % [boss_t, calm_at, wb.lockdown.calm, str(wb.spawner_paused())])
	var wb2 := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 85}, 470.0)
	wb2.lockdown.start(wb2)
	while wb2.t < 481.0:
		wb2.t += DT
		wb2.lockdown.step(wb2, DT)
		wb2._spawn(DT)
	ok(wb2.boss_spawned and not wb2.lockdown.active and wb2.lockdown.timed_out == 1 and wb2.picks.filter(func(p): return p.k == "item").is_empty() and _tagged(wb2).is_empty(),
		"R35: a Lockdown still running when the boss comes stops as a timeout, no chest")
	# fix round 1: the boss ends a running Lockdown quietly: its nameplate stays the last banner (no "The seal fades" over it),
	# whether the boss comes mid-Lockdown or on the very tick a Lockdown forced at 405 would run out (R36)
	for t0 in [470.0, 405.0]:
		var wbb := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 96}, t0)
		wbb.terrain = null
		var said: Array = []
		wbb.banner.connect(func(tt: String, _s: String, _c: Color) -> void: said.append(tt))
		wbb.lockdown.start(wbb)
		while wbb.t < 482.0:
			wbb.t += DT
			wbb.lockdown.step(wbb, DT)
			wbb._spawn(DT)
		var boss_name := String(Story.act(1).boss_name)
		ok(wbb.boss_spawned and not wbb.lockdown.active and wbb.lockdown.timed_out == 1 and not said.is_empty() and said[-1] == boss_name,
			"the boss over a Lockdown started at %.0f: it ends as a timeout and the boss's nameplate is the last banner (%s)" % [t0, str(said.slice(maxi(0, said.size() - 2)))])

	# ---- R33 / R36 / R38: postponed 10 s while a Rift Champion lives, a seal closes, or the Whisperer or a Rift Gate is open,
	# never past STAGE_TIME - 75 (405): there it starts anyway (the seal cancelled, the Whisperer or Rift Gate brought inside)
	for still_alive in [false, true]:
		var wc := _lock_world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 86}, 389.0)
		wc.lockdown._next = 0
		var ci := wc.spawn_foe(Content.E.BRUTE, wc.pp + Vector2(150, 0), 1, 0, 9.0)
		wc.champ_uids.append(wc.sw.uid[ci])
		var cu := wc.sw.uid[ci]
		var t_start := -1.0
		var t_drop := -1.0
		while wc.t < 420.0:
			wc.t += DT
			if not still_alive and wc.t >= 395.0 and wc.sw.index_of(cu) >= 0:
				wc.hit(wc.sw.index_of(cu), 1.0e12, 0, Vector2.RIGHT, 0.0, 0)
				wc._reap()
			wc.lockdown.step(wc, DT)
			if t_start < 0.0 and wc.lockdown.active: t_start = wc.t
			if t_drop < 0.0 and wc.lockdown.dropped > 0: t_drop = wc.t
		if not still_alive:
			ok(t_start >= 400.0 and t_start < 400.1 and wc.champ_uids.is_empty(), "R33: a champion alive at 390 puts it off: it starts at 400 (%.2f) once the champion is dead" % t_start)
		else:
			var LC := wc.lockdown
			var champ_i := wc.sw.index_of(cu)
			var untagged := champ_i >= 0 and wc.sw.tag[champ_i] != Lockdown.FOE_TAG and not _tagged(wc).has(champ_i)
			_kill_wave(wc)
			LC.step(wc, DT)
			ok(t_start >= 405.0 and t_start < 405.1 and t_drop < 0.0 and untagged and LC.wave == 2 and wc.sw.index_of(cu) >= 0,
				"R36: a champion alive at 390 and still at 405: it starts at 405 anyway (%.2f, dropped %d), the champion untagged, and wave 1 clears with it alive (wave %d)" % [t_start, LC.dropped, LC.wave])
	# R36: a seal still on the ground at 405 is cancelled (its telegraph gone, no bite to come) and the Lockdown starts
	var wsc := _lock_world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 92}, 389.0)
	wsc.terrain = null
	wsc.lockdown._next = 1                                            # the one at 390
	wsc.director.seal_t = 1.0e9
	wsc.add_seal()                                                    # on the ground 389-397: puts it off to 400
	var second_seal := false
	var t_sc := -1.0
	var seal_at_start := -1
	var seal_before := -1
	while wsc.t < 407.0:
		wsc.t += DT
		if not second_seal and wsc.t >= 398.0:
			second_seal = true
			wsc.add_seal()                                                # 398-406: on the ground at 400 and at 405
		wsc._step_teles(DT)
		var seals_pre := wsc.teles.filter(func(z): return z.tag == World.SEAL_TAG).size()
		wsc.lockdown.step(wsc, DT)
		if t_sc < 0.0 and wsc.lockdown.active:
			t_sc = wsc.t
			seal_before = seals_pre
			seal_at_start = wsc.teles.filter(func(z): return z.tag == World.SEAL_TAG).size()
	var seal_left := wsc.teles.filter(func(z): return z.tag == World.SEAL_TAG).size()
	ok(t_sc >= 405.0 and t_sc < 405.1 and seal_before == 1 and seal_at_start == 0 and seal_left == 0 and wsc.lockdown.active and wsc.lockdown.dropped == 0,
		"R36: a seal still closing at 405 is cancelled (%d seal telegraph before, %d when it starts, %d after) and the Lockdown starts (%.2f)" % [seal_before, seal_at_start, seal_left, t_sc])
	# R38: the Whisperer or a Rift Gate still open at 405 no longer drops it: it starts, and one outside the ring is brought in
	# along the waves' inward walk, onto walkable ground at least 60 from the hero, with the life it had left; one already
	# inside stays put. The Mossglen seed has a lake where the ring reaches: the gate's own bearing runs into it. "walled": a
	# cliff on its bearing from 52 out (a walk that ends too near the hero), so it comes in on another bearing.
	for kind in ["gate", "whisper", "walled", "inside"]:
		var wwd := _lock_world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 81}, 389.0)
		var fe := _lock_edge(wwd, Lockdown.R_MIN, Terrain.DEEP)
		if fe.is_empty():
			ok(false, "R38 %s: no centre with a lake where the ring reaches" % kind)
			continue
		wwd.pp = fe[0]
		wwd.lockdown._next = 0                                       # Act I: the one at 390
		var bear: Vector2 = -(fe[1] as Vector2) if kind == "walled" else fe[1]
		if kind == "walled": _wall_ray(wwd.terrain, fe[0], bear, 52.0, Lockdown.R_MIN + 140.0)
		var okind := "whisper" if kind == "whisper" else "gate"
		var at: Vector2 = fe[0] + bear * (150.0 if kind == "inside" else Lockdown.R_MIN + 120.0)
		wwd.director.objects.append({"pos": at, "kind": okind, "id": okind, "life": 30.0 if okind == "whisper" else 22.0})
		var t_wd := -1.0
		var life_was := -1.0
		while wwd.t < 407.0:
			wwd.t += DT
			for o in wwd.director.objects: o.life -= DT                # its own clock, as Director._step_objects runs it
			life_was = float(wwd.director.objects[0].life) if wwd.director.objects.size() == 1 else -1.0
			wwd.lockdown.step(wwd, DT)
			if t_wd < 0.0 and wwd.lockdown.active:
				t_wd = wwd.t
				break
		var LW := wwd.lockdown
		var obs := wwd.director.objects.filter(func(o): return o.kind == okind)
		var op: Vector2 = obs[0].pos if obs.size() == 1 else Vector2.INF
		var same_life := obs.size() == 1 and float(obs[0].life) == life_was and life_was > 0.0
		var started := t_wd >= 405.0 and t_wd < 405.1 and LW.started == 1 and LW.dropped == 0 and same_life
		if kind == "inside":
			ok(started and op == at and LW.moved == 0, "R38: a Rift Gate already inside the ring at 405: the Lockdown starts (%.2f) and it stays put (%s)" % [t_wd, str(op - at)])
			continue
		var walk := op.distance_to(LW.center)
		var on_ground := op != Vector2.INF and wwd.terrain.passable(op) and wwd.terrain.props_clear(op, World.HERO_R)
		var off_bear := rad_to_deg(absf(bear.angle_to(op - LW.center))) if op != Vector2.INF else 999.0
		var route := (walk < LW.r - Lockdown.SPAWN_IN - 1.0 and off_bear < 1.0) if kind != "walled" else off_bear > 1.0
		ok(started and LW.inside(op) and on_ground and op.distance_to(wwd.pp) >= 60.0 and route and LW.moved == 1,
			"R38: %s still open outside the ring at 405: the Lockdown starts (%.2f, dropped %d), and it is moved in onto walkable ground (%s), %.0f from the centre of a %.0f ring, %.0f from the hero, %.0f deg off its bearing, its life kept (%.2f s)" % [
			"a Rift Gate behind a cliff" if kind == "walled" else ("a Rift Gate" if kind == "gate" else "the Whisperer"), t_wd, LW.dropped, str(on_ground), walk, LW.r, op.distance_to(wwd.pp), off_bear, life_was])
	# R36: once the boss is up, any Lockdown still to come is dropped
	var wbd := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 94}, 300.0)
	wbd.terrain = null
	wbd.lockdown._next = 0
	wbd.boss_spawned = true
	for k in 3: wbd.lockdown.step(wbd, DT)
	ok(not wbd.lockdown.active and wbd.lockdown.started == 0 and wbd.lockdown.dropped == 2, "R36: the boss up: both of the act's Lockdowns dropped, none started (%d dropped)" % wbd.lockdown.dropped)
	# one that falls due while another runs (or calms) past 405 is dropped when that ends: 405 stays the last start (R35)
	var wlt := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 95}, 380.0)
	wlt.terrain = null
	wlt.lockdown._next = 1
	wlt.lockdown.start(wlt)                                            # runs 380-455, the 390 one waits behind it
	while wlt.t < 460.0:
		wlt.t += DT
		wlt.lockdown.step(wlt, DT)
	ok(wlt.lockdown.started == 1 and wlt.lockdown.timed_out == 1 and wlt.lockdown.dropped == 1 and not wlt.lockdown.active,
		"a Lockdown due behind another that ran past 405 is dropped when that one ends (started %d, dropped %d)" % [wlt.lockdown.started, wlt.lockdown.dropped])
	var wsl := _lock_world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 87}, 269.0)
	wsl.terrain = null
	wsl.lockdown._next = 0
	wsl.director.seal_t = 1.0e9
	wsl.add_seal()                                                    # 8 s on the ground: until 277
	var t_seal := -1.0
	while wsl.t < 290.0:
		wsl.t += DT
		wsl._step_teles(DT)
		wsl.lockdown.step(wsl, DT)
		if t_seal < 0.0 and wsl.lockdown.active: t_seal = wsl.t
	ok(t_seal >= 280.0 and t_seal < 280.1, "R33: a closing seal on the ground at 270 puts it off 10 s: it starts at %.2f" % t_seal)
	var wwh := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 88}, 269.0)
	wwh.terrain = null
	wwh.lockdown._next = 0
	wwh.director.objects.append({"pos": wwh.pp + Vector2(200, 0), "kind": "whisper", "id": "whisper", "life": 30.0})
	while wwh.t < 275.0:
		wwh.t += DT
		wwh.lockdown.step(wwh, DT)
	var held_whisper := not wwh.lockdown.active
	wwh.director.objects.clear()
	while wwh.t < 281.0:
		wwh.t += DT
		wwh.lockdown.step(wwh, DT)
	ok(held_whisper and wwh.lockdown.active, "the Whisperer waiting puts it off 10 s too (held at 275: %s, started by 281: %s)" % [str(held_whisper), str(wwh.lockdown.active)])

	# ---- R37: no Director event, Rift Gate or Whisperer opens during a Lockdown or its calm (outside the sealed ring); after
	# it they come back one at a time, each on its own tick and its banner clear of the last
	var wev := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 97}, 300.0)
	var ev_said: Array = []                                           # banner titles; their times are noted in the loop below
	wev.banner.connect(func(tt: String, _s: String, _c: Color) -> void: ev_said.append(tt))
	wev.lockdown.start(wev)
	var D := wev.director
	D.phase = Director.Phase.BUILD
	D.next_t = 300.0                                                   # an event, a Rift Gate and the Whisperer all due now
	D.gate_t = 300.0
	D.whisper_t = 300.0
	var opened_in := 0
	for k in 600:                                                      # 10 s of the Lockdown, then it is broken
		wev.t += DT
		wev.lockdown.step(wev, DT)
		D.phase_t = 0.0
		D.step(DT)
		opened_in += D.active.size() + D.objects.filter(func(o): return o.kind == "gate" or o.kind == "whisper").size()
	for k in 3:
		_stream_out(wev)
		_kill_wave(wev)
		wev.lockdown.step(wev, DT)
	var t_resume := -1.0
	var t_ev := -1.0
	var t_gate := -1.0
	var t_wh := -1.0
	ev_said.clear()
	var ban_t: Array = []
	while wev.t < 340.0:
		wev.t += DT
		wev.lockdown.step(wev, DT)
		D.phase_t = 0.0
		var said_n := ev_said.size()
		D.step(DT)
		for k in ev_said.size() - said_n: ban_t.append(wev.t)
		if t_resume < 0.0 and not wev.spawner_paused(): t_resume = wev.t
		if wev.spawner_paused(): opened_in += D.active.size() + D.objects.filter(func(o): return o.kind == "gate" or o.kind == "whisper").size()
		if t_ev < 0.0 and not D.active.is_empty(): t_ev = wev.t
		if t_gate < 0.0 and D.objects.any(func(o): return o.kind == "gate"): t_gate = wev.t
		if t_wh < 0.0 and D.objects.any(func(o): return o.kind == "whisper"): t_wh = wev.t
	var ticks := [t_ev, t_gate, t_wh]
	ticks.sort()
	var ban_gap := 1.0e9
	for k in range(1, ban_t.size()): ban_gap = minf(ban_gap, ban_t[k] - ban_t[k - 1])
	ok(wev.lockdown.cleared == 1 and opened_in == 0 and t_resume > 0.0 and ticks[0] > t_resume and ticks[1] - ticks[0] >= 2.8 and ticks[2] - ticks[1] >= 2.8
		and ban_t.size() >= 3 and ban_gap >= 2.8,
		"R37: nothing opens during the Lockdown or its calm (%d); after it (%.1f) the event, Rift Gate and Whisperer come one at a time (%.2f, %.2f, %.2f), banners %.1f s apart or more" % [opened_in, t_resume, t_ev, t_gate, t_wh, ban_gap])

	# ---- waves ignore foe_cap(): a screen at the cap still gets the whole wave (only a full swarm stops one)
	var wf := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 89}, 300.0)
	wf.terrain = null
	while wf.sw.n < wf.foe_cap(): wf.spawn_foe(Content.E.GRUNT, wf.pp + Vector2(3000, wf.sw.n), 0)
	wf.lockdown.start(wf)
	_stream_out(wf)
	ok(_tagged(wf).size() == 54, "a wave at the foe cap (%d) still streams out all 54 (%d)" % [wf.foe_cap(), _tagged(wf).size()])
	# a full swarm: the wave waits for room (an empty wave would count as beaten and hand out the chest)
	var wq := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 91}, 300.0)
	wq.terrain = null
	while not wq.sw.full(): wq.spawn_foe(Content.E.GRUNT, wq.pp + Vector2(3000, wq.sw.n), 0)
	wq.lockdown.start(wq)
	for k in 3: wq.lockdown.step(wq, DT)
	var waited := wq.lockdown.active and wq.lockdown.wave == 0 and wq.lockdown.cleared == 0
	for k in 60: wq.sw.remove(wq.sw.n - 1)
	wq.lockdown.step(wq, DT)
	_stream_out(wq)
	ok(waited and wq.lockdown.wave == 1 and _tagged(wq).size() == 54, "a full swarm: no wave and no clear (wave %d) until there is room, then wave 1 streams out (%d tagged)" % [wq.lockdown.wave, _tagged(wq).size()])

	# ---- review focus 1: a run that ends inside a Lockdown (death, win, leaving) leaves nothing of it behind
	for how in ["death", "win", "quit"]:
		var we := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 90}, 300.0)
		we.lockdown.start(we)
		while we.lockdown.streaming():                                 # the clock runs, so wave 1's tears lift as its stream ends
			we.t += DT
			we.lockdown.step(we, DT)
		_kill_wave(we)
		we.lockdown.step(we, DT)
		for k in 420:                                                  # wave 2, 7 s into its stream: its Warden (5.9 s) out, its breaches open
			we.t += DT
			we.lockdown.step(we, DT)
		var mid := we.lockdown.streaming() and we.lockdown.breaches.size() == 2 and _flag_n(we, Swarm.F_WARDEN) >= 1 and not _tagged(we).is_empty()
		var had_tele := we.teles.any(func(z): return z.tag == Lockdown.TAG)
		match how:
			"death":
				we.stats.set_source("t", [])
				we.hurt_player(1.0e9, "test", false)
			"win": we.end_run(true)
			"quit": we.end_run(false, true)
		var tele_left := we.teles.any(func(z): return z.tag == Lockdown.TAG)
		var open_tears := we.tears.filter(func(tr): return tr.fixed and tr.lift > we.t).size()
		ok(mid and we.over and had_tele and not we.lockdown.active and not tele_left and _tagged(we).is_empty() and not we.spawner_paused() and we.lockdown.died == (1 if how == "death" else 0)
			and not we.lockdown.streaming() and we.lockdown.breaches.is_empty() and open_tears == 0,
			"end_run inside a Lockdown mid-stream (%s): inactive, no \"lockdown\" telegraph, no foe tagged to it, no breach or tear left open (%d), no calm (deaths counted %d)" % [how,
			open_tears, we.lockdown.died])

## Review focus 1 and 4 in the app (main.tscn, headless): the HUD's wave line and the 3D view's crystal ring while a
## Lockdown runs; a level-up or the pause menu never step the World (its timer holds), a level-up arriving in the first of
## two ticks a frame stops the second; a death and a new run leave no line or crystal behind.
func _lockdown_main_tests() -> void:
	print("== mid-game intensity: Lockdowns in the app")
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	await get_tree().process_frame
	mn.start({"mode": "campaign", "stage": 1})
	var w: World = mn.world
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	w.need = 1.0e12
	w.weapons.clear()
	w.t = 274.0
	w.champions_met = 2
	w.director.next_t = 1.0e9
	w.lockdown._next = 99
	ok(w.lockdown.start(w), "a Lockdown starts in the app's run")
	for f in 3: await get_tree().process_frame
	var hud: Hud = mn.hud
	var V: WorldView3D = mn.view3d
	var L := w.lockdown
	var ring_ok := 0
	for k in V._lock_mm.multimesh.instance_count:                     # (the dummy renderer keeps no instance transforms to read back)
		var o := V.lock_xf(k).origin
		if absf(Vector2(o.x, o.z).distance_to(L.center) - L.r) < 0.5: ring_ok += 1
	ok(hud.lock_lbl.visible and hud.boss_box.visible and hud.lock_lbl.text.begins_with("Lockdown 1/3 · ") and hud.lock_lbl.text.ends_with(" s"),
		"HUD: the wave line under the plate (\"%s\")" % hud.lock_lbl.text)
	ok(V._lock_mm.visible and V._lock_mm.multimesh.mesh != null and V._lock_key == Vector3(L.center.x, L.center.y, L.r) and ring_ok == 24,
		"3D view: 24 shard crystals placed on the ring (%d on it)" % ring_ok)
	var t0 := w.t
	for k in 3: mn._process(1.0 / 30.0)
	ok(w.t > t0 + 0.09, "in play, main steps the World (%.3f s)" % (w.t - t0))
	mn._on_level()
	var t1 := w.t
	var l1 := L.left
	OS.delay_msec(300)
	for k in 5: mn._process(1.0 / 30.0)
	for f in 5: await get_tree().process_frame
	ok(mn.state == "levelup" and w.t == t1 and L.left == l1, "level-up open: 0.3 s of real time and 10 frames step nothing (t %.3f, left %.3f)" % [w.t - t1, L.left - l1])
	mn.screens.close()
	mn.state = "play"
	mn._pause()
	var t2 := w.t
	for k in 5: mn._process(1.0 / 30.0)
	for f in 5: await get_tree().process_frame
	ok(mn.state == "pause" and w.t == t2 and L.left == l1, "paused: nothing steps (t %.3f)" % (w.t - t2))
	mn._resume()
	w.hitstop = 0.0
	w.pending = 1                                                    # the next tick raises a level-up
	var t3 := w.t
	mn._process(2.0 / 60.0)                                          # two ticks due this frame
	ok(mn.state == "levelup" and absf(w.t - t3 - 1.0 / 60.0) < 1.0e-4, "a level-up raised in the first of two ticks: the second does not run (%.4f s stepped)" % (w.t - t3))
	mn.screens.close()
	mn.state = "play"
	w.pending = 0
	# death inside the Lockdown: the HUD line and the crystals go with it (main shows its end screen 0.8 s later)
	w.stats.set_source("t", [])
	w.hurt_player(1.0e9, "test", false)
	await get_tree().create_timer(1.0).timeout
	ok(mn.state == "end" and w.over and not L.active and not hud.lock_lbl.visible and not hud.boss_box.visible and not V._lock_mm.visible and _tagged(w).is_empty()
		and not w.teles.any(func(z): return z.tag == Lockdown.TAG), "a death inside it: no wave line, no crystal, no ring telegraph, no foe tagged")
	# a new run: nothing carried over
	mn.start({"mode": "campaign", "stage": 1})
	for f in 2: await get_tree().process_frame
	ok(not mn.hud.lock_lbl.visible and not mn.view3d._lock_mm.visible and not mn.world.lockdown.active, "the next run starts with no wave line and no crystal")
	mn._free_world()
	mn.queue_free()
	await get_tree().process_frame
	sv.data = keep

## Task 6 (spec D): executions and Fury.
## An elite brute at `frac` of its life, standing still (speed 0), its shield (Shielded) left full.
func _fury_elite(w: World, at: Vector2, frac: float, af: int = Content.Aff.SHIELDED, extra: int = 0) -> int:
	var e: Dictionary = Content.ENEMIES[Content.E.BRUTE]
	var h := float(e.hp) * 20.0
	var i := w.sw.add(Content.E.BRUTE, at, h, 0.0, float(e.r) * 1.35, float(e.dmg), float(e.xp), Swarm.F_ELITE | extra, af)
	w.sw.hp[i] = h * frac
	return i

## The foe step of one tick (the grid first, as World._step builds it).
## Berserk the way the game starts it: a full meter, then an execution of a staggered elite beside the hero.
func _go_berserk(w: World) -> void:
	w._add_fury(100.0)
	var xi := _fury_elite(w, w.pp + Vector2(40, 0), 0.1, 0)
	w.sw.set_flags(xi, w.sw.flags[xi] | Swarm.F_STAGGER)
	w.execute(xi)
	w._reap()
	w.hitstop = 0.0                      # the execution's hit-stop would hold the sim for the next frames of a UI test

func _fury_tick(w: World) -> void:
	w.grid.build(w.sw)
	w._step_foes(1.0 / 60.0)

func _orbs(w: World) -> int:
	var n := 0
	for p in w.picks:
		if p.k == "orb": n += 1
	return n

## n kills in one chain, each through the reap and _on_kill (grunts: the dummies the damage checks hit are brutes, so no
## bestiary bonus moves between two hits).
func _fury_kill(w: World, n: int) -> void:
	for k in n:
		var i := w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(260, 0), 0)
		w.sw.hp[i] = 0.0
		w._reap()

## R51 (Task 8): a weapon aims only at a foe inside the visible area grown by World.AIM_MARGIN: the target pick (every aim
## mode), the fire gate, a homing shot's re-aim (wisp, totem) and the Emberwitch's cast. A foe just past the short edge
## and still in reach is not taken; the same foe on screen is.
func _aim_tests() -> void:
	print("== mid-game intensity: weapons aim at what the player sees (R51)")
	const DT := 1.0 / 60.0
	var wa := _world({"mode": "campaign", "stage": 0, "hero": 1, "seed": 120})
	wa.terrain = null
	wa.pp = Vector2.ZERO
	wa.sw.n = 0
	wa.projs.clear()
	for id in ["bolt", "wisp", "totem"]:
		if not wa.weapons.has(id): wa._take_weapon(id)
	var down := Vector2(0.0, 1.0)
	var edge := wa.edge_point(down, 0.0)                                   # where the short side's edge is, straight down
	var fi := wa.spawn_foe(Content.E.BRUTE, Vector2(0.0, 400.0), 0)
	wa.grid.build(wa.sw)
	var off := not wa.on_screen(wa.sw.pos[fi], World.AIM_MARGIN) and wa.sw.pos[fi].length() < 460.0
	# R54: before PACK_T a weapon aims as in 0.11.8, at the same foe past the edge
	wa.t = World.PACK_T - 0.5
	var early := []
	for m in 3:
		wa.aim_mode = m
		early.append(wa._target(460.0))
	wa.aim_mode = 0
	var ne := wa.projs.size()
	var fired_early := wa._bolt(wa._wstat("bolt"), 1.0)
	ok(off and not wa.aim_seen() and early == [fi, fi, fi] and wa.nearest_target(wa.pp, 460.0) == fi and fired_early and wa.projs.size() > ne,
		"R54: at t %.1f (before PACK_T) the foe 400 below, past the edge, is taken by every aim mode (%s) and the bolt fires at it (%d shots)" % [wa.t, str(early), wa.projs.size() - ne])
	wa.projs.clear()
	wa.t = World.PACK_T                                                    # from PACK_T on: R51's on-screen aim
	var picks := []
	for m in 3:
		wa.aim_mode = m
		picks.append(wa._target(460.0))
	wa.aim_mode = 0
	var n0 := wa.projs.size()
	var fired := wa._bolt(wa._wstat("bolt"), 1.0)
	ok(off and edge.y < 400.0 - World.AIM_MARGIN and picks == [-1, -1, -1] and wa.nearest_target(wa.pp, 460.0) == -1 and not fired and wa.projs.size() == n0,
		"R51: a foe 400 below the hero, past the short edge (%.0f) and within the bolt's 460: no aim mode takes it (%s), the bolt does not fire (%s)" % [edge.y, str(picks), str(fired)])
	var inside := {}
	for at in [Vector2(0.0, 250.0), Vector2(400.0, 0.0), edge + down * (World.AIM_MARGIN - 4.0)]:
		wa.sw.pos[fi] = at
		wa.grid.build(wa.sw)
		var got := []
		for m in 3:
			wa.aim_mode = m
			wa.face = (at - wa.pp).normalized()
			got.append(wa._target(460.0))
		wa.aim_mode = 0
		inside[at] = got == [fi, fi, fi]
	wa.sw.pos[fi] = edge + down * (World.AIM_MARGIN + 4.0)
	wa.grid.build(wa.sw)
	var past := wa._target(460.0)
	wa.sw.pos[fi] = Vector2(0.0, 250.0)
	wa.grid.build(wa.sw)
	var n1 := wa.projs.size()
	var fired_in := wa._bolt(wa._wstat("bolt"), 1.0)
	ok(not inside.values().has(false) and past == -1 and fired_in and wa.projs.size() > n1,
		"R51: the same foe on screen is taken by every aim mode (250 below, 400 aside, %.0f inside the margin: %s), %.0f past it is not (%d); the bolt fires (%d shots)" % [World.AIM_MARGIN - 4.0, str(inside.values()), World.AIM_MARGIN + 4.0, past, wa.projs.size() - n1])
	# a homing wisp re-aims only at a foe on screen; a totem shoots only at one
	wa.projs.clear()
	wa.sw.pos[fi] = Vector2(0.0, 400.0)
	wa.grid.build(wa.sw)
	var wisp := wa._shot("wisp", Vector2(0.0, 200.0), Vector2(230.0, 0.0), 10.0, 5.0, 2.6, 0, Color.WHITE, 3)
	wisp.tick = 0.0
	wa._step_special(wisp, DT)
	var v_off := wisp.vel
	var tot := wa._shot("totem", Vector2(0.0, 200.0), Vector2.ZERO, 10.0, 9.0, 5.0, 0, Color.WHITE, 4)
	tot.aux = 0.5
	tot.tick = 0.0
	wa._step_special(tot, DT)
	var shards_off := wa.projs.size() - 2
	wa.sw.pos[fi] = Vector2(0.0, 280.0)
	wa.grid.build(wa.sw)
	wisp.tick = 0.0
	wa._step_special(wisp, DT)
	tot.tick = 0.0
	wa._step_special(tot, DT)
	var shards_on := wa.projs.size() - 2
	ok(v_off == Vector2(230.0, 0.0) and shards_off == 0 and wisp.vel.y > 50.0 and shards_on == 1,
		"R51: a wisp 200 from a foe past the edge flies on (%s) and a totem holds its fire (%d shards); on screen the wisp turns to it (vel.y %.0f) and the totem shoots (%d)" % [str(v_off), shards_off, wisp.vel.y, shards_on])
	# the Emberwitch's Incineration lands only on a pack the player can see
	var we := _world({"mode": "campaign", "stage": 0, "hero": 2, "seed": 121})          # keeps its terrain: a cast's hits read it
	we.sw.n = 0
	for k in 5:
		we.spawn_foe(Content.E.GRUNT, we.pp, 0)
		we.sw.pos[k] = we.pp + Vector2(-20.0 + 10.0 * k, 400.0)
	we.grid.build(we.sw)
	var cast_early := we.contagion.cast(10.0)                              # t 0: before PACK_T (R54)
	for k in 5: we.sw.pos[k] = we.pp + Vector2(-20.0 + 10.0 * k, 400.0)
	we.grid.build(we.sw)
	we.t = World.PACK_T
	var cast_off := we.contagion.cast(10.0)
	for k in 5: we.sw.pos[k] = we.pp + Vector2(-20.0 + 10.0 * k, 250.0)
	we.grid.build(we.sw)
	var cast_on := we.contagion.cast(10.0)
	ok(we.contagion.on and cast_early and not cast_off and cast_on, "R51/R54: the Emberwitch casts at a pack 400 below before PACK_T (%s); from PACK_T not past the edge (%s), and at it 250 below (%s)" % [str(cast_early), str(cast_off), str(cast_on)])
	# R55: Thunderdome's strikes pick a foe the player can see from PACK_T, any foe before it
	var wt := _world({"mode": "campaign", "stage": 0, "hero": 3, "seed": 122})
	wt.sw.n = 0
	var ft := wt.spawn_foe(Content.E.BRUTE, wt.pp, 0)
	var zaps := {}
	for when in [World.PACK_T, World.PACK_T - 1.0]:
		wt.t = when
		wt.sw.pos[ft] = wt.pp + Vector2(0.0, 345.0)                           # past the short edge + AIM_MARGIN (338)
		wt.sw.hp[ft] = 1e9
		wt.grid.build(wt.sw)
		wt.fx.clear()
		for k in 300: wt._thunderdome(0.1)
		zaps[when] = wt.fx.filter(func(e): return e.k == "zap").size()
	ok(not wt.on_screen(wt.sw.pos[ft], World.AIM_MARGIN) and zaps[World.PACK_T] == 0 and zaps[World.PACK_T - 1.0] > 0,
		"R55: 300 Thunderdome strikes with one foe 345 below, past the edge: none from PACK_T (%d), some before it (%d)" % [zaps[World.PACK_T], zaps[World.PACK_T - 1.0]])

## The brief's checks, the one boss mask (R39), every boss flag at 5% and shielded, warded and frozen elites (review
## focus 5), the R15 compare, every mode, a Lockdown's mini-champion, and end_run's clean-up (review focus 1, R5).
func _fury_tests() -> void:
	print("== mid-game intensity: executions and Fury")
	const DT := 1.0 / 60.0
	# ---- R39: one boss mask; the three masks built on it keep their bits (986, 506, 474 before)
	ok(Swarm.F_STAGGER == 8192 and Swarm.BOSSES == (Swarm.F_BOSS | Swarm.F_HERALD | Swarm.F_RIFTG | Swarm.F_EXILE | Swarm.F_GOBLIN)
		and Swarm.WARD_IMMUNE == 986 and World.STRAGGLE_SKIP == 506 and World.ROLE_NEVER == 474,
		"R39: F_STAGGER 8192; Swarm.BOSSES under WARD_IMMUNE (%d), STRAGGLE_SKIP (%d) and ROLE_NEVER (%d), their bits unchanged" % [Swarm.WARD_IMMUNE, World.STRAGGLE_SKIP, World.ROLE_NEVER])
	var bz: Dictionary = Content.BUFFS.get("berserk", {})
	ok(World.EXEC_R == 60.0 and World.STAGGER_FRAC == 0.2 and is_equal_approx(World.FURY_PER_KILL, 100.0 / 150.0) and World.FURY_EXEC == 15.0
		and World.FURY_DECAY == 10.0 and World.ORB_HEAL == 0.05 and String(bz.get("name", "")) == "Berserk" and float(bz.get("dur", 0.0)) == 10.0
		and int(bz.get("policy", -1)) == Content.Stack.REFRESH and String(bz.get("col", "")) == "d01a1a"
		and bz.get("mods", []) == [["damage", "more", 1.3], ["move_speed", "more", 1.2], ["leech", "add", 0.01]],
		"the brief's numbers: reach 60 + rad, stagger under 20%, Fury 100/150 a kill and 15 an execution, decay 10/s, orbs 5%; Berserk 10 s, x1.2 speed, d01a1a; Task 8 (R46): x1.3 damage, 1% leech")

	# ---- the threshold: 19% staggers, 21% does not, with the shield full (it reads life, not the shield)
	var w := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 101}, 200.0)
	var u19 := w.sw.uid[_fury_elite(w, w.pp + Vector2(300, 0), 0.19)]
	var u21 := w.sw.uid[_fury_elite(w, w.pp + Vector2(-300, 0), 0.21)]
	_fury_tick(w)
	var i19 := w.sw.index_of(u19)
	var i21 := w.sw.index_of(u21)
	ok(i19 >= 0 and (w.sw.flags[i19] & Swarm.F_STAGGER) != 0 and (w.sw.flags[i21] & Swarm.F_STAGGER) == 0 and absf(w.sw.shield[i19] - w.sw.mhp[i19] * 0.6) < 0.01,
		"an elite at 19% life, its shield full (60% of its life), staggers: the threshold reads life; at 21% it does not")
	w.sw.heal(i19, w.sw.mhp[i19] * 0.12)
	_fury_tick(w)
	ok((w.sw.flags[w.sw.index_of(u19)] & Swarm.F_STAGGER) == 0, "healed back over 20% (a Vampiric bite heals 12%), the stagger clears")

	# ---- review focus 5: shielded, warded and frozen elites at 19% each stagger and can be executed
	for how in ["shielded", "warded", "frozen"]:
		var wf := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 102}, 200.0)
		var fu := wf.sw.uid[_fury_elite(wf, wf.pp + Vector2(200, 0), 0.19, Content.Aff.SHIELDED if how == "shielded" else 0)]
		var fi := wf.sw.index_of(fu)
		match how:
			"warded": wf.sw.set_ward(fi, 5.0)
			"frozen": wf.sw.set_freeze(fi, 5.0)
		_fury_tick(wf)
		fi = wf.sw.index_of(fu)
		var st := (wf.sw.flags[fi] & Swarm.F_STAGGER) != 0
		var guard: bool = wf.sw.shield[fi] > 0.0 if how == "shielded" else (wf.sw.ward_mul(fi) == Swarm.WARD_TAKEN if how == "warded" else wf.sw.freeze_t[fi] > 0.0)
		var o0 := _orbs(wf)
		var k0 := wf.kills
		wf.pp = wf.sw.pos[fi] + Vector2(World.EXEC_R + wf.sw.rad[fi] - 2.0, 0)
		_fury_tick(wf)
		wf._reap()
		var orbs := _orbs(wf) - o0
		ok(st and guard and wf.sw.index_of(fu) < 0 and wf.kills == k0 + 1 and orbs >= 3 and orbs <= 5 and int(wf.metrics.get("executions", 0)) == 1,
			"a %s elite at 19%% staggers (%s, still %s) and the hero within 60 + rad executes it through _on_kill: %d orbs" % [how, str(st), how, orbs])

	# ---- the reach: EXEC_R + rad, 2 units either side
	var wd := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 103}, 200.0)
	var du := wd.sw.uid[_fury_elite(wd, wd.pp + Vector2(200, 0), 0.1, 0)]
	wd.sw.set_freeze(wd.sw.index_of(du), 10.0)
	var reach := World.EXEC_R + wd.sw.rad[wd.sw.index_of(du)]
	wd.pp = wd.sw.pos[wd.sw.index_of(du)] + Vector2(0, reach + 2.0)
	_fury_tick(wd)
	wd._reap()
	var out_alive := wd.sw.index_of(du) >= 0 and (wd.sw.flags[wd.sw.index_of(du)] & Swarm.F_STAGGER) != 0
	if out_alive: wd.pp = wd.sw.pos[wd.sw.index_of(du)] + Vector2(0, reach - 2.0)
	_fury_tick(wd)
	wd._reap()
	ok(out_alive and wd.sw.index_of(du) < 0, "the reach is EXEC_R + rad (%.0f): 2 units outside it the staggered foe lives, 2 inside it is executed" % reach)

	# ---- review focus 5: every boss flag at 5% life, the hero standing on it: never staggered, never executed
	var wb := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 104}, 200.0)
	var boss_bad := ""
	for fl in [Swarm.F_BOSS, Swarm.F_HERALD, Swarm.F_RIFTG, Swarm.F_EXILE, Swarm.F_GOBLIN]:
		var bu := wb.sw.uid[wb.sw.add(Content.E.BRUTE, wb.pp + Vector2(30, 0), 1000.0, 0.0, 30.0, 0.0, 1.0, fl | Swarm.F_ELITE, 0)]
		wb.sw.hp[wb.sw.index_of(bu)] = 50.0
		for k in 30: _fury_tick(wb)
		var bi := wb.sw.index_of(bu)
		var stg := bi >= 0 and (wb.sw.flags[bi] & Swarm.F_STAGGER) != 0
		if bi >= 0: wb.execute(bi)
		wb._reap()
		bi = wb.sw.index_of(bu)
		if bi < 0 or stg or (wb.sw.flags[bi] & Swarm.F_STAGGER) != 0 or wb.sw.hp[bi] != 50.0: boss_bad += " %d" % fl
		if bi >= 0: wb.sw.remove(bi)
	ok(boss_bad == "" and int(wb.metrics.get("executions", 0)) == 0 and _orbs(wb) == 0,
		"every boss flag (boss, herald, rift guardian, exile, goblin; elite bit set too) at 5%% with the hero on it: 30 ticks never stagger it, execute() refuses it%s" % boss_bad)

	# ---- what an execution gives: ult +8, Fury +15 (and the kill's share), hit-stop, a kill through the reap; champions count
	var wx := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 105}, 300.0)
	var xi := _fury_elite(wx, wx.pp + Vector2(40, 0), 0.1, 0)
	var xu := wx.sw.uid[xi]
	wx.sw.set_flags(xi, wx.sw.flags[xi] | Swarm.F_STAGGER)
	wx.champ_uids.append(xu)
	wx.ult = 0.0
	wx.hitstop = 0.0
	var xk := wx.kills
	wx.execute(xi)
	var ult1 := wx.ult
	var fury1 := wx.fury
	var hs := wx.hitstop
	var alive_before_reap := wx.sw.index_of(xu) >= 0
	wx._reap()
	ok(absf(ult1 - 8.0) < 1e-3 and absf(fury1 - World.FURY_EXEC) < 1e-4 and hs >= 0.08 and alive_before_reap and wx.sw.index_of(xu) < 0
		and wx.kills == xk + 1 and absf(wx.fury - (World.FURY_EXEC + World.FURY_PER_KILL)) < 1e-4 and wx.champions_slain == 1 and wx.champ_uids.is_empty(),
		"an execution: ult +8 (%.2f), Fury +15 (%.2f) then the kill's 100/150 at the reap (%.3f), hit-stop %.2f; a champion counts as slain" % [ult1, fury1, wx.fury, hs])
	var seen := {}
	for k in 24:
		var o0 := _orbs(wx)
		var j := _fury_elite(wx, wx.pp + Vector2(40, 0), 0.1, 0)
		wx.sw.set_flags(j, wx.sw.flags[j] | Swarm.F_STAGGER)
		wx.execute(j)
		seen[_orbs(wx) - o0] = true
		wx._reap()
	var counts := seen.keys()
	counts.sort()
	ok(counts == [3, 4, 5], "24 executions drop 3, 4 or 5 health orbs, every count seen (%s)" % str(counts))
	var S: Node = get_node("/root/Sfx")
	ok(S.players.has("execute") and S.streams.has("execute") and (S.streams["execute"] as Resource).resource_path == "res://audio/sfx/execute.wav",
		"the execute sound: a player, playing the synthesised res://audio/sfx/execute.wav")

	# ---- an orb heals 5% of max life (collected, and walked into), never past full
	var wo := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 106}, 200.0)
	wo.hp = wo.max_hp * 0.5
	wo.collect({"k": "orb", "v": 0.0, "data": null, "pos": wo.pp, "life": 20.0, "mag": true})
	var h1 := wo.hp
	wo.hp = wo.max_hp * 0.5
	wo.add_pick(wo.pp + Vector2(40, 0), "orb", 0.0, null, 20.0)
	for k in 30: wo._step_pickups(DT)
	var h2 := wo.hp
	wo.hp = wo.max_hp * 0.98
	wo.collect({"k": "orb", "v": 0.0, "data": null, "pos": wo.pp, "life": 20.0, "mag": true})
	ok(absf(h1 - wo.max_hp * 0.55) < 0.01 and absf(h2 - wo.max_hp * 0.55) < 0.01 and wo.hp == wo.max_hp and _orbs(wo) == 0,
		"an orb heals 5%% of max life (%.1f of %.0f; walked into, %.1f), never past full" % [h1 - wo.max_hp * 0.5, wo.max_hp, h2 - wo.max_hp * 0.5])

	# ---- 150 kills in a chain fill the meter (READY); an execution then starts Berserk: x1.3 damage on a hit, 1% leech, x1.2 speed, 10 s, no Fury in it
	var wz := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 107}, 200.0)
	wz.stats.set_source("nocrit", [["crit_chance", "more", 0.0]])
	var dummy := wz.sw.add(Content.E.BRUTE, wz.pp + Vector2(120, 0), 5000.0, 0.0, 20.0, 0.0, 1.0, 0, 0)      # life is float32: small, so a hit reads exactly
	var dmu := wz.sw.uid[dummy]
	var ms0 := wz.stats.value("move_speed", 1.0)
	var hp0 := wz.sw.hp[dummy]
	wz.hit(dummy, wz.weapon_damage_base(), 0, Vector2.RIGHT, 0.0, 0)
	var dealt0 := hp0 - wz.sw.hp[wz.sw.index_of(dmu)]
	_fury_kill(wz, 149)
	var f149 := wz.fury
	var r149 := wz.fury_ready()
	_fury_kill(wz, 1)
	ok(not r149 and absf(f149 - 149.0 * 100.0 / 150.0) < 1e-3 and wz.fury_ready() and not wz.berserk() and wz.fury >= 100.0 - 1e-4
		and int(wz.metrics.get("berserks", 0)) == 0,
		"149 kills in a chain: Fury %.2f, not READY; the 150th fills it (%.4f) and it waits READY, no Berserk (R15: within 1e-4 of 100 counts)" % [f149, wz.fury])
	_fury_kill(wz, 20)
	var xr := _fury_elite(wz, wz.pp + Vector2(40, 0), 0.1, 0)
	wz.sw.set_flags(xr, wz.sw.flags[xr] | Swarm.F_STAGGER)
	for k in 60: wz._step_fury(DT)
	ok(wz.fury_ready() and wz.fury >= 100.0 - 1e-4 and not wz.berserk(), "a READY meter waits: more kills and a second without a combo change nothing (%.4f)" % wz.fury)
	wz.execute(xr)
	wz._reap()
	ok(wz.berserk() and wz.fury == 0.0 and not wz.fury_ready() and absf(wz.buffs.remaining("berserk") - 10.0) < 1e-4
		and int(wz.metrics.get("berserks", 0)) == 1 and int(wz.metrics.get("executions", 0)) == 1,
		"an execution with a READY meter starts Berserk for 10 s and Fury returns to 0")
	var di := wz.sw.index_of(dmu)
	wz.hp = wz.max_hp * 0.5
	var hp1 := wz.sw.hp[di]
	wz.hit(di, wz.weapon_damage_base(), 0, Vector2.RIGHT, 0.0, 0)
	var dealt1 := hp1 - wz.sw.hp[wz.sw.index_of(dmu)]
	ok(dealt0 > 0.0 and absf(dealt1 / dealt0 - 1.3) < 1e-3 and absf(wz.hp - (wz.max_hp * 0.5 + dealt1 * 0.01)) < 0.01 and absf(wz.stats.value("move_speed", 1.0) / ms0 - 1.2) < 1e-4,
		"Berserk: a hit deals x%.3f (%.1f vs %.1f), leeches 1%% of it (%.2f life), moves x%.3f" % [dealt1 / dealt0, dealt1, dealt0, wz.hp - wz.max_hp * 0.5, wz.stats.value("move_speed", 1.0) / ms0])
	_fury_kill(wz, 30)
	var xj := _fury_elite(wz, wz.pp + Vector2(40, 0), 0.1, 0)
	wz.sw.set_flags(xj, wz.sw.flags[xj] | Swarm.F_STAGGER)
	wz.execute(xj)
	wz._reap()
	ok(wz.fury == 0.0 and wz.berserk() and int(wz.metrics.get("berserks", 0)) == 1, "no Fury gain during Berserk (30 kills and an execution: %.2f)" % wz.fury)
	wz._step_fury(DT)
	wz.buffs.step(9.9)
	var still := wz.berserk()
	wz.buffs.step(0.2)
	_fury_kill(wz, 3)
	ok(still and not wz.berserk() and absf(wz.stats.value("move_speed", 1.0) / ms0 - 1.0) < 1e-6 and wz.stats.value("leech", 0.0) == 0.0
		and absf(wz.fury - 2.0) < 1e-4,
		"Berserk ends after 10 s, its modifiers with it; no rest: kills fill the meter again at once (3 kills: %.3f)" % wz.fury)
	# an execution with the meter not full adds FURY_EXEC and starts nothing
	var wq := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 109}, 200.0)
	wq.fury = 50.0
	var xq := _fury_elite(wq, wq.pp + Vector2(40, 0), 0.1, 0)
	wq.sw.set_flags(xq, wq.sw.flags[xq] | Swarm.F_STAGGER)
	wq.execute(xq)
	wq._reap()
	ok(not wq.berserk() and not wq.fury_ready() and absf(wq.fury - (50.0 + World.FURY_EXEC + World.FURY_PER_KILL)) < 1e-3 and int(wq.metrics.get("berserks", 0)) == 0 and int(wq.metrics.get("executions", 0)) == 1,
		"an execution at Fury 50 adds FURY_EXEC (%.2f with the kill) and starts no Berserk" % wq.fury)
	var wy := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 110}, 200.0)
	_fury_kill(wy, 150)
	wy.end_run(false, true)
	ok(wy.fury == 0.0 and not wy.fury_ready() and not wy.berserk(), "end_run clears a READY meter")

	# ---- decay: none while the combo runs, 10 a second once it lapses, down to 0
	var wdc := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 108}, 200.0)
	wdc.weapons.clear()
	wdc.fury = 50.0
	wdc.combo = 10
	wdc.combo_t = 1.0
	for k in 30: wdc.step(DT)
	var f_hold := wdc.fury
	for k in 60: wdc.step(DT)
	var f_lapsed := wdc.fury
	for k in 600: wdc.step(DT)
	ok(f_hold == 50.0 and absf(f_lapsed - 45.0) < 0.2 and wdc.fury == 0.0,
		"Fury holds while the combo runs (%.2f after 0.5 s), decays 10 a second once it lapses (%.2f 0.5 s after), down to 0 (%.2f)" % [f_hold, f_lapsed, wdc.fury])

	# ---- every mode: executions and Berserk in campaign, atlas, the Daily Rift, a Greater Rift and the pinnacle
	var node := {"id": 0, "x": 0, "y": 0, "tier": 1, "biome": 1, "mods": [], "kind": "map", "done": false, "open": true}
	var modes_bad := ""
	for cfg in [{"mode": "campaign", "stage": 3}, {"mode": "campaign", "stage": 0, "daily": true}, {"mode": "atlas", "node": node}, {"mode": "rift", "gr": 3}, {"mode": "pinnacle", "stage": 4}]:
		var c: Dictionary = (cfg as Dictionary).duplicate()
		c["hero"] = 0
		c["seed"] = 109
		var wm := _lock_world(c, 200.0)
		_fury_kill(wm, 150)                              # a full meter first: the execution starts Berserk
		var mu := wm.sw.uid[_fury_elite(wm, wm.pp + Vector2(50, 0), 0.15, 0)]
		_fury_tick(wm)
		wm._reap()
		if wm.sw.index_of(mu) >= 0 or int(wm.metrics.get("executions", 0)) != 1 or not wm.berserk(): modes_bad += " " + String(c.mode)
	ok(modes_bad == "", "every mode executes and goes Berserk (campaign, daily, atlas, rift, pinnacle)%s" % modes_bad)

	# ---- a Lockdown's wave-3 mini-champion, executed, breaks the seal like a kill (its _prune drops the dead)
	var wl := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 73}, 330.0)
	wl.lockdown.start(wl)
	for k in 2:
		_stream_out(wl)
		_kill_wave(wl)
		wl.lockdown.step(wl, DT)
	_stream_out(wl)                                                  # wave 3 streams out: its mini-champion comes first
	var mini_u := -1
	for i in _tagged(wl):
		if wl.sw.kind[i] == Content.E.BRUTE and wl.sw.mhp[i] > float(Content.ENEMIES[Content.E.BRUTE].hp) * wl.hp_mult() * World.ELITE_LIFE * Lockdown.MINI_HP * 0.99: mini_u = wl.sw.uid[i]
	for i in _tagged(wl):
		if wl.sw.uid[i] != mini_u: wl.hit(i, 1.0e12, 0, Vector2.RIGHT, 0.0, 0)
	wl._reap()
	var mi := wl.sw.index_of(mini_u)
	var wave3 := wl.lockdown.wave == 3 and mi >= 0 and _tagged(wl).size() == 1
	if mi >= 0:
		wl.sw.hp[mi] = wl.sw.mhp[mi] * 0.15
		wl.pp = wl.sw.pos[mi] + (wl.lockdown.center - wl.sw.pos[mi]).normalized() * 30.0      # beside it, on the ring's inner side
	_fury_tick(wl)
	wl._reap()
	wl.lockdown.step(wl, DT)
	ok(wave3 and wl.sw.index_of(mini_u) < 0 and int(wl.metrics.get("executions", 0)) == 1 and not wl.lockdown.active and wl.lockdown.cleared == 1,
		"wave 3's mini-champion (an elite), the first foe of the wave, executed at 15%: the Lockdown is broken")

	# ---- review focus 1: a run ending in Berserk (death, win, quit) leaves no buff and no Fury; Fury 60 goes to 0 too
	for how in ["death", "win", "quit"]:
		var we := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 110}, 300.0)
		var dmg0 := we.weapon_damage_base()
		_go_berserk(we)
		var on := we.berserk()
		var wg := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 111}, 300.0)
		_fury_kill(wg, 90)
		var f60 := wg.fury
		for x in [we, wg]:
			var xw: World = x
			match how:
				"death":
					xw.stats.set_source("t", [])
					xw.hurt_player(1.0e9, "test", false)
				"win": xw.end_run(true)
				"quit": xw.end_run(false, true)
		# R5: the music force (Berserk forces the pulse and the drive) ends with the run too (also in _music_tests)
		ok(on and we.over and not we.berserk() and we.fury == 0.0 and absf(we.weapon_damage_base() - dmg0) < 1e-6 and we.stats.value("leech", 0.0) == 0.0
			and absf(f60 - 60.0) < 1e-3 and wg.over and wg.fury == 0.0 and not bool(MusicDirector.sense(we).get("force", true)),
			"end_run in Berserk (%s): no Berserk buff, damage and leech back to normal, Fury 0, no music force; Fury 60 ends at 0" % how)

	# ---- the stagger mark: a steady colour with reduce_flash, a pulse without
	var calm := [Overlay3D.stagger_alpha(0.0, true), Overlay3D.stagger_alpha(0.05, true), Overlay3D.stagger_alpha(0.1, true)]
	var pulse := [Overlay3D.stagger_alpha(0.0, false), Overlay3D.stagger_alpha(0.05, false), Overlay3D.stagger_alpha(0.1, false)]
	ok(calm[0] == calm[1] and calm[1] == calm[2] and calm[0] > 0.5 and absf(pulse[0] - pulse[2]) > 0.2 and pulse.min() > 0.3,
		"the stagger mark: steady with reduce_flash (%.2f), pulsing without (%.2f-%.2f)" % [calm[0], pulse.min(), pulse.max()])
	ok(absf(FX3D.berserk_alpha(5.0, 10.0, false) - 0.35) < 1e-6 and absf(FX3D.berserk_alpha(5.0, 10.0, true) - 0.15) < 1e-6 and FX3D.berserk_alpha(0.0, 10.0, false) == 0.0
		and FX3D.berserk_alpha(9.95, 10.0, false) < 0.35 and FX3D.berserk_alpha(0.5, 10.0, false) < 0.35,
		"the Berserk edge: 0.35 alpha, 0.15 with reduce_flash, faded in over its first 0.2 s and out over its last second")

## Review focus 1 in the app (main.tscn, headless): the Fury meter under the ultimate, the Berserk edge in the 3D view
## (after the world, under the telegraphs' top layer and the enemy shots), the stagger mark; a death, a new run and
## leaving to the title in Berserk leave no meter, edge or mark behind.
## Steps the world n fixed ticks, as main's clock would: a test that needs a tick must not count on the frames' wall-clock
## length (headless frames are about 6 ms, so 2-3 frames hold 0 to 2 ticks).
func _fury_ticks(w: World, n: int) -> void:
	for k in n:
		if not w.over: w.step(FixedStep.STEP)

func _fury_main_tests() -> void:
	print("== mid-game intensity: Fury in the app")
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	await get_tree().process_frame
	mn.start({"mode": "campaign", "stage": 1})
	var w: World = mn.world
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	w.need = 1.0e12
	w.weapons.clear()
	w.director.next_t = 1.0e9
	for f in 2: await get_tree().process_frame
	var hud: Hud = mn.hud
	var fx: FX3D = mn.view3d.fx
	var ov: Overlay3D = mn.overlay
	var em := fx.berserk_edge.material_override as ShaderMaterial
	var esh := fx.esh_mm.material_override as ShaderMaterial
	ok(em != null and em.render_priority > 0 and em.render_priority < fx.decal_top_mat.render_priority and fx.decal_top_mat.render_priority < esh.render_priority
		and em.shader.code.contains("depth_test_disabled") and em.shader.code.contains("blend_mix") and em.shader.code.contains("POSITION"),
		"the Berserk edge: a screen quad drawn after the world (priority %d), under the telegraphs' top layer (%d) and the enemy shots (%d)" % [em.render_priority if em != null else -1, fx.decal_top_mat.render_priority, esh.render_priority])
	ok(not hud.fury_bar.visible and not fx.berserk_edge.visible, "a fresh run: no Fury meter, no edge")
	w._add_fury(40.0)
	for f in 2: await get_tree().process_frame
	var under := hud.fury_bar.position.y >= hud.ultg.position.y + hud.ultg.size.y - 1.0 if hud.ultg.visible else hud.fury_bar.position.y > mn.get_viewport().get_visible_rect().size.y * 0.8
	ok(hud.fury_bar.visible and not fx.berserk_edge.visible and under, "Fury 40: the meter shows under the ultimate (the globe, or the touch ULT button), no edge yet")
	w._add_fury(100.0)
	for f in 2: await get_tree().process_frame
	ok(hud.fury_bar.state == "ready" and hud.fury_bar.label() == "READY" and not w.berserk() and not fx.berserk_edge.visible, "Fury full: the meter reads READY, Berserk waits for an execution, no edge")
	_go_berserk(w)
	w.buffs.step(0.5)
	for f in 2: await get_tree().process_frame
	var a_on := fx.edge_alpha()
	sv.data.options.reduce_flash = true
	for f in 2: await get_tree().process_frame
	# the drawn edge moves to its new alpha over FX3D.EDGE_SMOOTH (0.2 s): wait for it by frames, not by the clock
	for f in 600:
		if absf(fx._edge_cur - fx.edge_alpha()) < 1e-6: break
		await get_tree().process_frame
	var a_calm := fx.edge_alpha()
	var p_calm := float(em.get_shader_parameter("alpha")) if em != null else -1.0
	sv.data.options.reduce_flash = false
	ok(w.berserk() and hud.fury_bar.visible and fx.berserk_edge.visible and absf(a_on - 0.35) < 1e-3 and absf(a_calm - 0.15) < 1e-3
		and absf(p_calm - a_calm) < 1e-3,
		"Berserk: the meter shows it, the edge is on at %.2f (%.2f with reduce_flash, the shader's alpha %.2f)" % [a_on, a_calm, p_calm])
	var ei := w.spawn_foe(Content.E.BRUTE, w.pp + Vector2(240, 0), 1)
	var eu := w.sw.uid[ei]
	w.sw.hp[ei] = w.sw.mhp[ei] * 0.1
	w.sw.set_freeze(ei, 30.0)
	_fury_ticks(w, 2)                                    # the stagger flag is set by a foe step: step one, do not hope a frame brings it
	for f in 3: await get_tree().process_frame
	ov._rebuild_plates()
	ok(w.sw.index_of(eu) >= 0 and (w.sw.flags[w.sw.index_of(eu)] & Swarm.F_STAGGER) != 0 and ov._stag.has(eu), "a staggered elite in view: the overlay marks it")
	# death in Berserk: main shows its end screen 0.8 s later, the HUD stays up under it
	w.stats.set_source("t", [])
	w.hurt_player(1.0e9, "test", false)
	await get_tree().create_timer(1.0).timeout          # main's own 0.8 s end-screen timer must fire before the next run starts; the world is over, so nothing steps meanwhile
	ov._rebuild_plates()
	ok(mn.state == "end" and w.over and not w.berserk() and w.fury == 0.0 and not hud.fury_bar.visible and not fx.berserk_edge.visible and ov._stag.is_empty(),
		"a death in Berserk: no buff, Fury 0, no meter, no edge, no stagger mark")
	mn.start({"mode": "campaign", "stage": 1})
	for f in 2: await get_tree().process_frame
	var w2: World = mn.world
	ok(w2.fury == 0.0 and not w2.berserk() and not mn.hud.fury_bar.visible and not mn.view3d.fx.berserk_edge.visible, "the next run starts with no meter and no edge")
	w2.stats.set_source("t", [["invuln", "add", 1.0]])
	_go_berserk(w2)
	_fury_ticks(w2, 2)                                   # the edge's target is above 0 only once the buff has ticked
	for f in 2: await get_tree().process_frame
	var on2: bool = mn.view3d.fx.berserk_edge.visible and mn.hud.fury_bar.visible
	mn._leave_run()
	for f in 2: await get_tree().process_frame
	ok(on2 and w2.over and not w2.berserk() and w2.fury == 0.0 and not mn.hud.visible and not mn.view3d.fx.berserk_edge.is_visible_in_tree() and not mn.overlay.visible,
		"leaving to the title in Berserk: no buff, Fury 0; the HUD, the 3D view and the overlay are down")
	mn._leave_run()
	for f in 2: await get_tree().process_frame
	mn._free_world()
	mn.queue_free()
	await get_tree().process_frame
	sv.data = keep

var _worlds: Array[World] = []
func _world(cfg: Dictionary) -> World:
	cfg["headless"] = true
	cfg["season"] = cfg.get("season", "")
	var w := World.new()
	w.setup(cfg)
	_worlds.append(w)
	return w

func _save_backup_and_playlog_tests() -> void:
	print("== closed test: save backup, play log")
	var keep_path: String = Save.path
	var keep_data: Dictionary = Save.data
	var base := "user://test_backup_profile.json"
	var abs_base := ProjectSettings.globalize_path(base)
	for sfx in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(abs_base + sfx)
	Save.path = base
	Save.data = Save.defaults()
	Save.data.gold = 111
	Save.flush()
	ok(not FileAccess.file_exists(base + ".bak"), "the first save makes no backup")
	Save.data.gold = 222
	Save.flush()
	ok(FileAccess.file_exists(base + ".bak") and int(JSON.parse_string(FileAccess.get_file_as_string(base + ".bak")).gold) == 111, "a second save keeps the first as .bak")
	ok(int(JSON.parse_string(FileAccess.get_file_as_string(base)).gold) == 222, "the main profile holds the newest save")
	var f := FileAccess.open(base, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	Save.load_profile()
	ok(int(Save.data.gold) == 111, "a corrupt profile loads the backup's gold (%s)" % str(Save.data.gold))
	f = FileAccess.open(base + ".bak", FileAccess.WRITE)
	f.store_string("[1, 2")
	f.close()
	Save.load_profile()
	ok(int(Save.data.gold) == 0, "a corrupt profile and backup load the defaults")
	for sfx in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(abs_base + sfx)
	Save.path = keep_path
	# the play log
	Save.data = Save.defaults()
	Save.data.options.sound = false                       # a win starts the real MusicDirector's stinger; one playing at exit is counted as leaked
	ok(Save.data.has("playlog"), "defaults hold a playlog")
	ok(Diag.report_text().contains("no runs yet"), "an empty profile's report says no runs yet")
	var w1 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 81})
	w1.t = 120.0
	w1.end_run(true)
	var w2 := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 82, "torment": 1})
	w2.t = 60.0
	w2.killer = "brute"
	w2.end_run(false)
	var pl: Dictionary = Save.data.playlog
	ok(pl.runs.get("campaign A1 T0", []) == [1, 1], "the A1 T0 win is logged (%s)" % str(pl.runs))
	ok(pl.runs.get("campaign A3 T1", []) == [1, 0], "the A3 T1 death is logged (%s)" % str(pl.runs))
	ok(int(pl.deaths.get("brute", 0)) == 1 and pl.deaths.size() == 1, "the death is logged by cause")
	ok(pl.days.size() == 1 and absf(float(pl.minutes) - 3.0) < 0.01, "one day and the run minutes are logged (%s, %s)" % [str(pl.days), str(pl.minutes)])
	var rep := Diag.report_text()
	ok(rep.contains("-- play log --") and rep.contains("campaign A3 T1: runs 1, wins 0") and rep.contains("brute 1"), "the report holds the play log")
	print(rep.substr(rep.find("-- play log --")).get_slice("-- this session --", 0))
	var many: Array = []
	for i in 70: many.append("2000-01-%02d" % (i % 28 + 1))
	Save.data.playlog.days = many
	var w3 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 83})
	w3.end_run(true)
	ok(Save.data.playlog.days.size() == 60, "the play log keeps the newest 60 days")
	Save.data = keep_data

# ================================================================= the Camp (0.11.0)
## docs/superpowers/specs/2026-11-25-camp-tutorial-crafting-design.md: materials, the Weaponsmith, the Salvager's
## bench, the Fusion Furnace (gear and weapon pairs), the Trader, and the run's ore.
func _camp_item(d: Dictionary, slot: String, r: int, ilvl: int, rng: RandomNumberGenerator) -> Dictionary:
	var it := Items.make(slot, r, ilvl, rng)
	d.stash.append(it)
	return it

func _camp_tests() -> void:
	print("== the Camp")
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var d: Dictionary = Save.defaults()
	ok(d.has("materials") and int(d.materials.scrap) == 0 and int(d.materials.ore) == 0, "a new profile holds no scrap or ore")
	ok((d.temper as Dictionary).is_empty() and (d.kindled as Array).is_empty() and (d.locked as Array).is_empty(), "nothing tempered, kindled or locked")
	ok(bool(d.tutorial.on) and (d.tutorial.done as Array).is_empty(), "the tutorial starts on, no step done")
	# ---- materials and costs
	Camp.add_mat(d, "scrap", 5)
	ok(Camp.mat(d, "scrap") == 5, "materials add up")
	d.gold = 100
	ok(Camp.can_pay(d, {"gold": 100, "scrap": 5}) and not Camp.can_pay(d, {"gold": 101}), "can_pay checks every part of a cost")
	ok(not Camp.can_pay(d, {"ore": 1}) and not Camp.can_pay(d, {"divine": 1}), "can_pay checks ore and crafting shards")
	Camp.pay(d, {"gold": 40, "scrap": 2})
	ok(int(d.gold) == 60 and Camp.mat(d, "scrap") == 3, "pay takes gold and scrap")
	ok(Camp.cost_text({"gold": 120, "ore": 1, "scrap": 6}).contains("120") and Camp.cost_text({"gold": 120, "ore": 1, "scrap": 6}).contains("Ore"), "a cost reads as text")
	# ---- the Weaponsmith
	d.gold = 0
	ok(Camp.temper_rank(d, "bolt") == 0, "an untouched weapon is rank 0")
	ok(Camp.temper(d, "lance") != "", "a locked weapon cannot be tempered (lance is earned first)")
	# Doran's first temper is free (Camp.FIRST_TEMPER): bot newcomers falling at 1.5-4 min brought home 77-430 Gold, 0-3 Ore
	# and 0-4 Scrap, and 3 of 4 first visits could not pay rank 1's 500 Gold, 1 Ore and 6 Scrap
	var sc0 := Camp.mat(d, "scrap")
	ok(Camp.first_temper(d) and Camp.temper(d, "orbit") == "" and Camp.temper_rank(d, "orbit") == 1 and int(d.gold) == 0 and Camp.mat(d, "scrap") == sc0
		and Camp.mat(d, "ore") == 0, "a profile's first temper is free: rank 1 for no gold, ore or scrap")
	ok(not Camp.first_temper(d) and Camp.temper_cost(d, "bolt") == Camp.TEMPER_COST[0] and Camp.temper(d, "bolt") != "" and Camp.temper_rank(d, "bolt") == 0,
		"once: the next weapon's rank 1 costs %s, and tempering without it is refused and changes nothing" % Camp.cost_text(Camp.TEMPER_COST[0]))
	d.gold = 100000; d.materials.ore = 100; d.materials.scrap = 1000
	var g0 := int(d.gold)
	ok(Camp.temper(d, "bolt") == "" and Camp.temper_rank(d, "bolt") == 1, "tempering raises the rank")
	ok(int(d.gold) == g0 - int(Camp.TEMPER_COST[0].gold), "rank 1 costs its gold")
	for k in 6: Camp.temper(d, "bolt")
	ok(Camp.temper_rank(d, "bolt") == Camp.TEMPER_MAX, "ranks stop at %d" % Camp.TEMPER_MAX)
	ok(Camp.temper_cost(d, "bolt").is_empty() and Camp.temper(d, "bolt") != "", "a masterwork has no next rank")
	var st := Stats.new()
	st.set_source("temper", Camp.temper_mods(5))
	ok(absf(st.value("damage", 1.0) - 1.4 * 1.1) < 0.001, "rank 5: +40%% damage and a further 10%% more (%.3f)" % st.value("damage", 1.0))
	ok(absf(st.value("cooldown", 1.0) - 0.92) < 0.001, "rank 3 and up: 8% faster")
	ok(absf(Camp.temper_hit("bolt", 0) - 9.0) < 0.001 and absf(Camp.temper_hit("bolt", 5) - 9.0 * 1.4 * 1.1) < 0.001, "the smith's preview: Rime Bolt hits 9.0 untempered, 13.9 as a masterwork")
	var st2 := Stats.new()
	st2.set_source("temper", Camp.temper_mods(2))
	ok(absf(st2.value("damage", 1.0) - 1.16) < 0.001 and absf(st2.value("cooldown", 1.0) - 1.0) < 0.001, "rank 2: +16% damage only")
	# a run applies the ranks to the weapon's own stats: the hero's starting weapon and any taken later
	Save.data.temper = {"bolt": 3, "nova": 1}
	var w := _world({"mode": "campaign", "hero": 1, "seed": 31})
	var start_w: String = Content.HEROES[1].weapon
	if Save.data.temper.has(start_w):
		ok(w.wlocal[start_w].value("damage", 1.0) > 1.0, "the starting weapon carries its temper")
	w.apply_choice({"kind": "w", "id": "nova"})
	ok(absf(w.wlocal["nova"].value("damage", 1.0) - 1.08) < 0.001, "a weapon taken in the run carries its temper (%.3f)" % w.wlocal["nova"].value("damage", 1.0))
	ok(String(w.choice_text({"kind": "w", "id": "nova"}).tag).ends_with(Camp.RANK_NAME[1]), "its level-up card names its temper (%s)" % w.choice_text({"kind": "w", "id": "nova"}).tag)
	w.apply_choice({"kind": "w", "id": "orbit"})
	ok(absf(w.wlocal["orbit"].value("damage", 1.0) - 1.0) < 0.001, "an untempered weapon is unchanged")
	var wd := _world({"mode": "campaign", "hero": 0, "seed": 32, "daily": true, "code": "T", "date": "2026-11-25"})
	wd.apply_choice({"kind": "w", "id": "nova"})
	ok(absf(wd.wlocal["nova"].value("damage", 1.0) - 1.0) < 0.001, "the Daily Rift ignores tempering (everyone starts equal)")
	Save.data.temper = {}
	# ---- the Salvager's bench
	var dd: Dictionary = Save.defaults()
	var n1 := _camp_item(dd, "ring", 0, 10, rng)
	var m1 := _camp_item(dd, "ring", 1, 10, rng)
	var m2 := _camp_item(dd, "boots", 1, 12, rng)
	var r1 := _camp_item(dd, "amulet", 2, 14, rng)
	var l1 := _camp_item(dd, "relic", 3, 20, rng)
	var y := Camp.salvage_yield(m1)
	ok(int(y.scrap) == Camp.SCRAP[1] and int(y.augment) == 2, "a Magic item salvages to 4 scrap and 2 Augments")
	ok(int(Camp.salvage_yield(l1).scrap) == Camp.SCRAP[3] and int(Camp.salvage_yield(n1).transmute) == 1, "Legendary gives 20 scrap, Normal a Transmute")
	Camp.toggle_lock(dd, m2)
	ok(Camp.is_locked(dd, m2) and not Camp.is_locked(dd, m1), "items lock by uid")
	ok(Camp.bulk_list(dd, 1) == [m1], "bulk salvage skips locked items")
	ok(Camp.bulk_list(dd, 3).is_empty(), "bulk salvage never takes legendaries")
	dd.equipped.amulet = r1; dd.stash.erase(r1)
	ok(Camp.bulk_list(dd, 2).is_empty(), "bulk salvage never takes equipped gear")
	var cur0 := int(dd.currency.augment)
	var got := Camp.salvage_all(dd, 1)
	ok(int(got.scrap) == 4 and int(dd.currency.augment) == cur0 + 2 and Camp.mat(dd, "scrap") == 4, "salvage all Magic: the yield is paid")
	ok(not dd.stash.has(m1) and dd.stash.has(m2), "the salvaged item is gone, the locked one stays")
	var one := Camp.salvage(dd, n1)
	ok(int(one.scrap) == 2 and not dd.stash.has(n1), "salvaging one item pays its yield")
	ok(Camp.salvage(dd, m2).is_empty() and dd.stash.has(m2), "a locked item is not salvaged")
	Camp.toggle_lock(dd, m2)
	ok(not Camp.is_locked(dd, m2), "unlock")
	# ---- the Fusion Furnace: gear
	var df: Dictionary = Save.defaults()
	var a1 := _camp_item(df, "ring", 1, 10, rng)
	var a2 := _camp_item(df, "ring", 1, 18, rng)
	var a3 := _camp_item(df, "ring", 1, 12, rng)
	var b1 := _camp_item(df, "boots", 1, 12, rng)
	df.gold = 0
	var gr := Camp.fuse_groups(df)
	ok(gr.size() == 1 and gr[0].slot == "ring" and int(gr[0].rarity) == 1 and gr[0].items.size() == 3, "three Magic rings make a fusion group")
	ok(typeof(Camp.fuse_items(df, [a1, a2, a3], rng)) == TYPE_STRING and df.stash.size() == 4, "fusing without the cost is refused, nothing lost")
	ok(typeof(Camp.fuse_items(df, [a1, a2, b1], rng)) == TYPE_STRING, "fusion needs one slot")
	ok(typeof(Camp.fuse_items(df, [a1, a2], rng)) == TYPE_STRING, "fusion needs three items")
	df.gold = 10000; df.materials.scrap = 100
	Camp.toggle_lock(df, a3)
	ok(typeof(Camp.fuse_items(df, [a1, a2, a3], rng)) == TYPE_STRING, "a locked item cannot be fused")
	Camp.toggle_lock(df, a3)
	var out = Camp.fuse_items(df, [a1, a2, a3], rng)
	ok(typeof(out) == TYPE_DICTIONARY and int(out.rarity) == 2 and out.slot == "ring" and int(out.ilvl) == 18, "three Magic rings fuse into a Rare ring at the highest item level")
	ok(df.stash.has(out) and not df.stash.has(a1) and not df.stash.has(a2) and not df.stash.has(a3) and df.stash.size() == 2, "the three go in, the new one comes out")
	ok(Items.valid(out), "the fused item is valid")
	var rr: Array = []
	for k in 3: rr.append(_camp_item(df, "amulet", 2, 20, rng))
	df.currency.divine = 0
	ok(typeof(Camp.fuse_items(df, rr, rng)) == TYPE_STRING, "Rare into Legendary needs a Divine Shard")
	df.currency.divine = 1
	var lg = Camp.fuse_items(df, rr, rng)
	ok(typeof(lg) == TYPE_DICTIONARY and int(lg.rarity) == 3 and String(lg.leg) != "" and int(df.currency.divine) == 0, "three Rares and a Divine Shard make a Legendary")
	var dp: Dictionary = Save.defaults()
	_camp_item(dp, "ring", 1, 10, rng); _camp_item(dp, "ring", 1, 11, rng); _camp_item(dp, "boots", 2, 12, rng)
	var lk := _camp_item(dp, "amulet", 1, 12, rng)
	Camp.toggle_lock(dp, lk)
	var pa := Camp.fuse_partial(dp)
	ok(pa.size() == 2 and pa[0] == ["boots", 2, 1] and pa[1] == ["ring", 1, 2], "partial sets list what is being gathered, the rarest first, locked items left out (%s)" % str(pa))
	var ll: Array = []
	for k in 3: ll.append(_camp_item(df, "boots", 3, 20, rng))
	ok(typeof(Camp.fuse_items(df, ll, rng)) == TYPE_STRING, "Legendaries do not fuse")
	# ---- the Fusion Furnace: weapon pairs
	var dk: Dictionary = Save.defaults()
	dk.gold = 0
	ok(Camp.kindle(dk, "bolt", "nova") != "" and not Camp.kindled(dk, "bolt+nova"), "kindling without the cost is refused")
	dk.gold = 100000; dk.materials.ore = 100
	ok(Camp.kindle(dk, "bolt", "bolt") != "", "a weapon cannot be kindled with itself")
	ok(Camp.kindle(dk, "bolt", "lance") != "", "a locked weapon cannot be kindled")
	var c1 := Camp.kindle_cost(dk)
	ok(Camp.kindle(dk, "nova", "bolt") == "" and Camp.kindled(dk, "bolt+nova"), "kindling a pair records its sorted key")
	ok(int(Camp.kindle_cost(dk).gold) > int(c1.gold), "each kindled pair costs more than the last")
	ok(Camp.kindle(dk, "bolt", "nova") != "", "a pair is kindled once")
	Save.data.kindled = ["bolt+nova"]
	var wk := _world({"mode": "campaign", "hero": 0, "seed": 33})
	for id in ["bolt", "nova"]:
		wk.weapons[id] = {"lv": 5, "evo": false, "t": 0.0, "gems": []}
		wk.wlocal[id] = Stats.new()
	var fz := wk.make_choices().filter(func(c): return c.kind == "fuse")
	ok(fz.size() == 1 and fz[0].id == "bolt+nova", "a kindled pair offers its fusion at level 5, unevolved")
	wk.apply_choice(fz[0])
	ok(absf(wk.wlocal["bolt"].value("damage", 1.0) - Camp.KINDLED_MORE) < 0.001, "a kindled fusion deals 35% more damage")
	var wr := _world({"mode": "campaign", "hero": 0, "seed": 39})
	var toasts: Array = []
	wr.toast.connect(func(t, _c): toasts.append(t))
	wr.weapons["nova"] = {"lv": 5, "evo": false, "t": 0.0, "gems": []}
	wr.wlocal["nova"] = Stats.new()
	wr.weapons["bolt"] = {"lv": 4, "evo": false, "t": 0.0, "gems": []}
	wr.wlocal["bolt"] = Stats.new()
	wr.apply_choice({"kind": "w", "id": "bolt"})
	ok(toasts.any(func(t): return String(t).begins_with("Kindled pair ready")), "the kindled pair's second weapon at level 5 says the fusion is ready (%s)" % str(toasts))
	var wu := _world({"mode": "campaign", "hero": 0, "seed": 34})
	for id in ["bolt", "orbit"]:
		wu.weapons[id] = {"lv": 5, "evo": false, "t": 0.0, "gems": []}
		wu.wlocal[id] = Stats.new()
	ok(wu.make_choices().filter(func(c): return c.kind == "fuse").is_empty(), "an unkindled pair still needs both evolved")
	Save.data.kindled = []
	# ---- the Trader
	var dt: Dictionary = Save.defaults()
	var s1 := Camp.trader_stock(dt, "2026-11-25")
	ok(s1.size() == Camp.TRADER_SLOTS, "the trader shows %d items" % Camp.TRADER_SLOTS)
	var s1b := Camp.trader_stock(dt, "2026-11-25")
	ok(JSON.stringify(s1) == JSON.stringify(s1b), "the same day keeps the same stock")
	var ok_items := true
	for e in s1:
		if not Items.valid(e.it) or int(e.price) <= 0 or int(e.it.rarity) < 1: ok_items = false
	ok(ok_items, "stock items are valid, priced, and Magic or better")
	var pm := Items.make("ring", Content.Rarity.MAGIC, 10, rng)
	ok(Camp.price_of(pm) == 210 and Camp.price_of(Items.make("ring", Content.Rarity.RARE, 10, rng)) == 1080,
		"Sella's Magic item at item level 10 costs %d Gold (was 360; a lost second run's purse held 170-430), a Rare still 1080" % Camp.price_of(pm))
	var s2 := Camp.trader_stock(dt, "2026-11-26")
	ok(JSON.stringify(s1) != JSON.stringify(s2), "a new day brings new stock")
	dt.gold = 0
	ok(Camp.trader_buy(dt, 0, "2026-11-26") != "" and dt.stash.is_empty(), "buying without the gold is refused")
	dt.gold = 100000
	var price := int(Camp.trader_stock(dt, "2026-11-26")[0].price)
	ok(Camp.trader_buy(dt, 0, "2026-11-26") == "" and dt.stash.size() == 1 and int(dt.gold) == 100000 - price, "buying moves the item to the stash for its price")
	ok(Camp.trader_stock(dt, "2026-11-26").size() == Camp.TRADER_SLOTS - 1, "a bought item leaves the stock")
	var g1 := int(dt.gold)
	ok(Camp.restock(dt, "2026-11-26") == "" and Camp.trader_stock(dt, "2026-11-26").size() == Camp.TRADER_SLOTS and int(dt.gold) < g1, "a paid restock refills the stock")
	var rc2 := Camp.restock_cost(dt)
	ok(rc2 > Camp.RESTOCK_COST, "each restock costs more the same day")
	var a0 := int(dt.currency.augment)
	ok(Camp.buy_shard(dt, "augment") == "" and int(dt.currency.augment) == a0 + 1, "the trader sells crafting shards")
	ok(Camp.buy_shard(dt, "exalt") != "", "but not every shard")
	# ---- a full stash: the weakest unlocked find below Legendary is salvaged at Nim's rates, never a locked one
	var keep_d: Dictionary = Save.data
	Save.data = Save.defaults()
	var sd: Dictionary = Save.data
	var wst := _world({"mode": "campaign", "hero": 0, "seed": 38})
	for k in World.STASH_CAP - 1:
		var lm := Items.make(Content.SLOTS[k % 4], Content.Rarity.MAGIC, 10, rng)
		sd.stash.append(lm)
		Camp.toggle_lock(sd, lm)
	var junk := Items.make("ring", Content.Rarity.NORMAL, 5, rng)
	sd.stash.append(junk)
	var nm := Items.make("boots", Content.Rarity.MAGIC, 12, rng)
	wst.stash_add(nm)
	ok(sd.stash.size() == World.STASH_CAP and not sd.stash.has(junk) and sd.stash.has(nm) and Camp.mat(sd, "scrap") == Camp.SCRAP[0], "full: the unlocked Normal ring is salvaged for its scrap, the new find kept")
	var nm2 := Items.make("relic", Content.Rarity.MAGIC, 3, rng)
	Camp.toggle_lock(sd, nm)
	wst.stash_add(nm2)
	ok(sd.stash.size() == World.STASH_CAP and not sd.stash.has(nm2) and Camp.mat(sd, "scrap") == Camp.SCRAP[0] + Camp.SCRAP[1], "everything locked: the new Magic find is salvaged instead, nothing locked is lost")
	var lg2 := Items.make("amulet", Content.Rarity.LEGENDARY, 20, rng)
	wst.stash_add(lg2)
	ok(sd.stash.has(lg2) and sd.stash.size() == World.STASH_CAP + 1, "a Legendary is never salvaged unasked: the stash goes over the cap for it")
	Save.data = keep_d
	# ---- the Wayside Forge: Doran's apprentice hones each weapon carried once a forge, a rank for this run
	Save.data.temper = {"bolt": 2}
	var wf := _world({"mode": "campaign", "hero": 1, "seed": 40})
	var opened := [0]
	wf.forge_open.connect(func(): opened[0] += 1)
	wf.weapons["bolt"] = {"lv": 2, "evo": false, "t": 0.0, "gems": []}
	wf.wlocal["bolt"] = Stats.new()
	wf.wlocal["bolt"].set_source("temper", Camp.temper_mods(wf.temper_rank("bolt")))
	ok(wf.hone_weapon("bolt") != "", "no forge, no honing")
	var fev: Dictionary = wf.director.start("forge")
	fev.pos = wf.pp + Vector2(30, 0)
	wf.director._step_forge(fev, 0.1)
	ok(opened[0] == 1, "stepping to the forge opens it")
	wf.director._step_forge(fev, 0.1)
	ok(opened[0] == 1, "once, until the hero steps away")
	wf.gold = 0
	var c0 := wf.hone_cost("bolt")
	ok(c0 == World.HONE_BASE * 3 and wf.hone_weapon("bolt") != "" and wf.temper_rank("bolt") == 2, "honing a rank-2 weapon costs %d run gold, refused without it" % c0)
	wf.gold = 1000
	ok(wf.hone_weapon("bolt") == "" and wf.temper_rank("bolt") == 3 and int(wf.gold) == 1000 - c0, "honed: rank 3 for this run, the gold paid")
	ok(absf(wf.wlocal["bolt"].value("cooldown", 1.0) - Camp.TEMPER_CD) < 0.001, "rank 3's faster cooldown applies at once")
	ok(wf.hone_weapon("bolt") != "" and wf.temper_rank("bolt") == 3, "once a weapon a forge")
	ok(Camp.temper_rank(Save.data, "bolt") == 2, "the Camp's rank is untouched: honing lasts the run")
	ok(String(wf.choice_text({"kind": "w", "id": "bolt"}).tag).ends_with(Camp.RANK_NAME[3]), "the level-up card shows the honed rank")
	var wfd := _world({"mode": "campaign", "hero": 0, "seed": 41, "daily": true, "code": "T", "date": "2026-11-25"})
	ok(wfd.temper_rank("bolt") == 0, "the Daily Rift starts every weapon untempered")
	Save.data.temper = {}
	var wrift := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 42})
	wrift.t = 500.0
	var rift_forge := false
	for k in 200:
		if wrift.director.pick() == "forge": rift_forge = true
	ok(not rift_forge, "no forge in a Greater Rift")
	# ---- salvage on the way (Nim's option): finds below the chosen rarity that are no upgrade go straight to scrap
	var keep_s: Dictionary = Save.data
	Save.data = Save.defaults()
	var sa: Dictionary = Save.data
	var was_eq: bool = bool(sa.options.auto_equip)
	sa.options.auto_equip = false
	sa.equipped.ring = Items.make("ring", Content.Rarity.RARE, 30, rng)
	sa.options.auto_salvage = 1
	var ws := _world({"mode": "campaign", "hero": 0, "seed": 44})
	var weak_n := Items.make("ring", Content.Rarity.NORMAL, 2, rng)
	ws._take_item(weak_n)
	ok(sa.stash.is_empty() and Camp.mat(sa, "scrap") == Camp.SCRAP[0] and ws.salvaged_run == 1, "on Normal: a weak Normal find goes straight to scrap")
	var weak_m := Items.make("ring", Content.Rarity.MAGIC, 2, rng)
	ws._take_item(weak_m)
	ok(sa.stash.has(weak_m), "a Magic find is kept")
	var up_n := Items.make("boots", Content.Rarity.NORMAL, 9, rng)
	ws._take_item(up_n)
	ok(sa.stash.has(up_n), "an upgrade is never salvaged on the way (an empty slot: anything is)")
	sa.options.auto_salvage = 2
	var weak_m2 := Items.make("ring", Content.Rarity.MAGIC, 2, rng)
	ws._take_item(weak_m2)
	ok(not sa.stash.has(weak_m2) and ws.salvaged_run == 2, "on Normal and Magic: the weak Magic find is salvaged too")
	sa.options.auto_salvage = 0
	var weak_n2 := Items.make("ring", Content.Rarity.NORMAL, 2, rng)
	ws._take_item(weak_n2)
	ok(sa.stash.has(weak_n2), "off: every find is kept")
	sa.options.auto_equip = was_eq
	Save.data = keep_s
	# a new profile salvages Normal finds on the way (off, a won Act I's 57-85 finds filled the 80-slot stash); a profile
	# saved before that default keeps what it had, and a saved choice stays
	var keep_path: String = Save.path
	var sal_got: Array = []
	for opts in [{"sound": false}, {"sound": false, "auto_salvage": 2}]:
		Save.path = "user://test_auto_salvage_profile.json"
		var f := FileAccess.open(Save.path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"gold": 5, "options": opts}))
		f.close()
		Save.load_profile()
		sal_got.append(int(Save.data.options.auto_salvage))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path))
	Save.path = keep_path
	Save.data = keep_s
	ok(int(Save.defaults().options.auto_salvage) == 1 and sal_got == [0, 2], "salvage on the way: Normal finds for a new profile; an older profile keeps off, a saved choice stays (%s)" % str(sal_got))
	# ---- the run's ore
	var wo := _world({"mode": "campaign", "hero": 0, "seed": 35})
	wo.kills = 900; wo.champions_slain = 2
	ok(Camp.ore_for_run(wo, true) == 2 + 3 + 2, "ore: 1 a champion, 3 for the tyrant, 1 per 400 kills (%d)" % Camp.ore_for_run(wo, true))
	wo.kills = 100000; wo.champions_slain = 40
	ok(Camp.ore_for_run(wo, true) == Camp.ORE_CAP, "at most %d ore a run" % Camp.ORE_CAP)
	var wo2 := _world({"mode": "campaign", "hero": 0, "seed": 36, "daily": true, "code": "T", "date": "2026-11-25"})
	wo2.kills = 900; wo2.champions_slain = 2
	ok(Camp.ore_for_run(wo2, true) == 0, "no ore from the Daily Rift")
	var ore0 := Camp.mat(Save.data, "ore")
	var wo3 := _world({"mode": "campaign", "hero": 0, "seed": 37})
	wo3.kills = 800; wo3.champions_slain = 1
	wo3.end_run(false, true)
	ok(Camp.mat(Save.data, "ore") == ore0 + 3 and wo3.ore_run == 3, "a run banks its ore (%d)" % wo3.ore_run)
	# ---- the profile keeps the camp
	var sv := Save.defaults()
	sv.temper = {"bolt": 2.0}; sv.materials = {"scrap": 3.0, "ore": 1.0}; sv.locked = [5.0]; sv.kindled = ["bolt+nova"]
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	Save._merge(Save.data, JSON.parse_string(JSON.stringify(sv)))
	Save._normalise()
	ok(int(Save.data.temper.bolt) == 2 and typeof(Save.data.temper.bolt) == TYPE_INT, "temper ranks survive a save as ints")
	ok(Camp.mat(Save.data, "scrap") == 3 and int(Save.data.locked[0]) == 5 and typeof(Save.data.locked[0]) == TYPE_INT, "materials and locks survive a save")
	ok(Save.data.kindled == ["bolt+nova"], "kindled pairs survive a save")
	var bad := Save.defaults()
	bad.temper = {"bolt": 99, "nope": 2}
	Save.data = Save.defaults()
	Save._merge(Save.data, JSON.parse_string(JSON.stringify(bad)))
	Save._normalise()
	ok(int(Save.data.temper.bolt) == Camp.TEMPER_MAX and not Save.data.temper.has("nope"), "a bad save's ranks are clamped and unknown weapons dropped")
	var old_save := Save.defaults()
	old_save.erase("tutorial")
	old_save.stats.runs = 5
	Save.data = Save.defaults()
	ok(Save.import_text(Save.encode_save(old_save)) == "" and not bool(Save.data.tutorial.on), "a pasted save from before the coach, with runs played, starts with the tips off")
	var fresh_save := Save.defaults()
	fresh_save.erase("tutorial")
	ok(Save.import_text(Save.encode_save(fresh_save)) == "" and bool(Save.data.tutorial.on), "one with no runs keeps them on")
	Save.data = keep

## The first-run coach (Coach): which runs it rides, the drill's order, contextual steps taking the stage, a
## step finished by doing it, an ignored prompt stepping aside, and the profile keeping what was taught.
func _coach_tests() -> void:
	print("== the coach")
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	var d: Dictionary = Save.data
	ok(Coach.active_for({"mode": "campaign", "stage": 0}, d), "a fresh profile's campaign run gets the coach")
	ok(not Coach.active_for({"mode": "campaign", "daily": true}, d) and not Coach.active_for({"mode": "rift"}, d), "the Daily Rift and Greater Rifts do not")
	d.tutorial.on = false
	ok(not Coach.active_for({"mode": "campaign"}, d), "nor any run with the tips off")
	d.tutorial.on = true
	var w := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 51})
	var c := Coach.new()
	c.bind(w, null)
	c.tick(0.5)
	ok(c.active == "", "the first prompt waits a moment")
	c.tick(2.0)
	ok(c.active == "move", "then teaches moving first")
	w.pp += Vector2(80, 0); c.tick(0.1)
	ok(c.active == "move", "a short step is not enough")
	w.pp += Vector2(120, 0); c.tick(0.1)
	ok(c.active == "" and (d.tutorial.done as Array).has("move"), "moving 160 units finishes it, and the profile keeps it")
	c.tick(Coach.GAP + 0.1)
	ok(c.active == "fight", "then: the weapons fire on their own")
	w.kills += 8; c.tick(0.1)
	ok((d.tutorial.done as Array).has("fight"), "eight kills finish that")
	w.hp = w.max_hp * 0.5
	w.flasks[0].c = 40.0
	c.tick(Coach.GAP + 0.1)
	ok(c.active == "flask", "hurt with a full flask: the flask takes the stage")
	w.flasks[0].c = 50.0; c.tick(0.1)
	ok(c.active == "flask", "kills refilling the flask are not a drink")
	w.flasks[0].c = 30.0; c.tick(0.1)
	ok((d.tutorial.done as Array).has("flask") and c.active == "", "drinking finishes it")
	w.hp = w.max_hp
	w.ult = 100.0
	c.tick(Coach.GAP + 0.1)
	ok(c.active == "ult", "a charged ultimate takes the stage")
	w.ult = 0.0; c.tick(0.1)
	ok((d.tutorial.done as Array).has("ult"), "using it finishes it")
	# flask 2: a different utility flask each run, a bare "2" on touch; once flask 1 is learnt Brask names it and rings it
	c.tick(Coach.GAP + 0.1)
	var f2id := String(w.flasks[1].id)
	var f2 := Coach.prompt("flask2", true, w)
	var f2k := Coach.prompt("flask2", false, w)
	ok(c.active == "flask2" and Coach.STEPS.flask2.ring == "f1" and f2.contains(String(Content.FLASK_NAME[f2id]).trim_suffix(" Flask")) and f2.contains(String(Content.FLASK_EFFECT[f2id]))
		and f2.ends_with("Tap 2 to drink it.") and f2k.ends_with("Press 2 to drink it."), "with flask 1 learnt and flask 2 charged, Brask names it and what it does, ringing its button (%s)" % f2)
	var toasts: Array = []
	w.toast.connect(func(t, _c): toasts.append(t))
	w.use_flask(1)
	c.tick(0.1)
	ok((d.tutorial.done as Array).has("flask2") and c.active == "" and toasts.has("%s: %s" % [Content.FLASK_NAME[f2id], Content.FLASK_EFFECT[f2id]]),
		"drinking it finishes the step, and a toast says which flask it was and what it did (%s)" % str(toasts))
	# the goal follows the first fight: survive the clock, then the boss (the run never said it); it informs, then is done
	c.tick(Coach.GAP + 0.1)
	ok(c.active == "goal" and String(Coach.STEPS.goal.touch).contains("0:00") and String(Coach.STEPS.goal.touch).contains("boss"),
		"after the first fight Brask states the goal: survive until 0:00, then beat the boss (%s)" % c.active)
	c.tick(Coach.INFO_T + 0.1)
	ok((d.tutorial.done as Array).has("goal") and c.active == "", "it informs for %d s, then is done" % int(Coach.INFO_T))
	# an ignored prompt steps aside, then comes back
	w.gem_n = maxi(w.gem_n, 1)
	c.tick(Coach.GAP + 0.1)
	var ign := c.active
	ok(ign == "shards", "with shards on the ground: gather them (%s)" % ign)
	c.tick(Coach.SHOW_MAX + 0.1)
	ok(c.active == "" and c.snooze.has(ign) and not (d.tutorial.done as Array).has(ign), "ignored for %d s it steps aside, not done" % int(Coach.SHOW_MAX))
	Coach.mark(d, "roll")
	w.t = 60.0
	c.tick(Coach.GAP + 0.1)
	ok(c.active == "jump", "and the next ready step takes its place (%s)" % c.active)
	w.jump_t = 0.4
	c.tick(0.1)
	w.jump_t = 0.0
	ok((d.tutorial.done as Array).has("jump"), "a jump finishes it")
	c.tick(Coach.GAP + 0.1)
	ok(c.active == "", "the snoozed step waits out its %d s" % int(Coach.SNOOZE))
	c.tick(Coach.SNOOZE)
	c.tick(0.1)
	ok(c.active == "shards", "then comes back")
	# a Rift Gate opens: banking the hoard takes the stage (a hoard not banked is lost on death); a bank finishes it
	c.active = ""; c.gap = 0.0
	var gate_before := c.gate_open()
	c.tick(0.1)
	var no_gate := c.active != "gate"
	w.director.objects.append({"pos": w.pp + Vector2(200, 0), "kind": "gate", "id": "gate", "life": 22.0})
	c.active = ""; c.gap = 0.0
	c.tick(0.1)
	var gate_on := c.active == "gate" and String(Coach.STEPS.gate.touch).contains("Rift Gate") and String(Coach.STEPS.gate.touch).contains("lost")
	w.metrics.banked = int(w.metrics.get("banked", 0)) + 1
	c.tick(0.1)
	ok(not gate_before and no_gate and gate_on and (d.tutorial.done as Array).has("gate"),
		"a Rift Gate opening teaches banking the hoard (it waits for a gate), and banking finishes it (%s %s %s)" % [not gate_before, no_gate, gate_on])
	w.director.objects = w.director.objects.filter(func(o): return String(o.kind) != "gate")
	# the found item
	c.active = ""; c.gap = 0.0
	for k in Coach.ORDER: if k != "loot": Coach.mark(d, k)
	c._on_item({}, false)
	c.tick(0.1)
	ok(c.active == "loot", "a find teaches the loot")
	var ae0 := bool(Save.opt("auto_equip"))
	Save.set_opt("auto_equip", true)
	var p_on := Coach.prompt("loot", true)
	Save.set_opt("auto_equip", false)
	var p_off := Coach.prompt("loot", true)
	Save.set_opt("auto_equip", ae0)
	ok(p_on == Coach.LOOT_AUTO and p_on.begins_with("Better gear equips itself") and p_off.begins_with("Gear found. Equip it"),
		"with Auto-equip on (the default) the loot prompt says better gear equips itself; off, it says to equip it (%s | %s)" % [p_on, p_off])
	var banners: Array = []
	w.banner.connect(func(t, _s, _c): banners.append(t))
	c.tick(Coach.INFO_T + 0.1)
	ok((d.tutorial.done as Array).has("loot") and banners.has("Drills done"), "and with the drills done, Brask says so")
	ok(Coach.remaining(d) == [Coach.LEVELUP, Coach.TEAR], "only the level-up page's lesson and the tear tip (waiting for its first tear) are left")
	c.unbind()
	c.free()
	Save.data = keep

## The Camp's pages (CampPages): the title's bar opens the hub; each NPC's card opens their station, which keeps
## Back on screen sideways and upright, with every button touch-sized, and returns to the hub (Back, and Android
## Back via main.back); each station's main action works through its button; the end of a run offers the Camp.
## Not on a page that is being replaced (UIKit.clear frees a page's root at the end of the frame).
func _live(n: Node) -> bool:
	while n != null:
		if n.is_queued_for_deletion(): return false
		n = n.get_parent()
	return true

func _btn(root: Node, txt: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if String(b.text) == txt and (b as Control).is_visible_in_tree() and _live(b): return b
	return null

## The title's gold actions: a tile whose title is gold (the selected PLAY / CONTINUE) and a bar button lit because
## something waits there.
func _gold_actions(root: Node) -> Array:
	var out: Array = []
	for b in root.find_children("*", "Button", true, false):
		if not _live(b) or not (b as Control).is_visible_in_tree() or (b as BaseButton).disabled: continue
		if b.has_meta("title_label"):
			var tl: Label = b.get_meta("title_label")
			if tl.get_theme_color("font_color").is_equal_approx(UIKit.GOLD): out.append(String(tl.text))
		elif (b as Control).has_theme_color_override("font_color") and (b as Button).get_theme_color("font_color").is_equal_approx(Color("ffd27a")):
			out.append(String((b as Button).text))
	return out

func _tile_titles(root: Node) -> Array:
	var out: Array = []
	for b in root.find_children("*", "Button", true, false):
		if _live(b) and b.has_meta("title_label"): out.append(String((b.get_meta("title_label") as Label).text))
	return out

func _tile(root: Node, title: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if _live(b) and b.has_meta("title_label") and String((b.get_meta("title_label") as Label).text) == title: return b
	return null

## A tile's subline (UIKit.tile: the label under its title).
func _tile_sub(t: Button) -> String:
	for l in t.find_children("*", "Label", true, false):
		if l != t.get_meta("title_label"): return String(l.text)
	return ""

func _npc_card(root: Node, id: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.has_meta("npc") and String(b.get_meta("npc")) == id and _live(b): return b
	return null

func _press(root: Node, txt: String) -> bool:
	var b := _btn(root, txt)
	if b == null or b.disabled: return false
	b.pressed.emit()
	return true

func _camp_ui_tests() -> void:
	print("== the Camp pages")
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	Diag.crashed_last = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	var win := get_window()
	var size0 := win.size
	win.size = Vector2i(2340, 1080)
	await get_tree().process_frame
	mn._menu()
	ok(_btn(mn.screens, "Camp") != null and _btn(mn.screens, "Gear") == null, "the title's bar has Camp in place of Gear")
	# a new profile's title: one gold action, PLAY (it showed CONTINUE with nothing to continue, a gold Camp, and New
	# Campaign starting the very same run); the Daily Rift locked until Act I is cleared
	var gold0 := _gold_actions(mn.screens)
	var tiles0 := _tile_titles(mn.screens)
	var daily0 := _tile(mn.screens, "Daily Rift")
	ok(gold0 == ["PLAY"] and not tiles0.has("New Campaign") and not tiles0.has("Replay Act I") and daily0 != null and daily0.disabled and _tile_sub(daily0) == "Clear Act I to unlock",
		"a new profile's title has exactly one gold action, PLAY, no second way into the same run, and the Daily Rift locked (%s; %s)" % [str(gold0), _tile_sub(daily0) if daily0 != null else "no Daily tile"])
	_press(mn.screens, "Camp")
	await get_tree().process_frame
	var n_cards := 0
	for id in CampPages.NPC_ORDER:
		if _npc_card(mn.screens, id) != null: n_cards += 1
	ok(n_cards == CampPages.NPC_ORDER.size(), "the hub shows the %d friendly NPCs (%d)" % [CampPages.NPC_ORDER.size(), n_cards])
	ok(not bool(sv.data.camp_seen), "a visit before any run is not remembered: the end of the first run still points to the Camp")
	# after a run: CONTINUE, Replay Act I (what New Campaign did), the Camp lit until visited; the Daily opens with Act I
	sv.data.stats.runs = 1
	mn._menu()
	var gold1 := _gold_actions(mn.screens)
	var tiles1 := _tile_titles(mn.screens)
	var daily1 := _tile(mn.screens, "Daily Rift")
	var locked1: bool = daily1 != null and daily1.disabled
	sv.data.cleared[0] = true
	mn._menu()
	var daily2 := _tile(mn.screens, "Daily Rift")
	var open2: bool = daily2 != null and not daily2.disabled and _tile_sub(daily2).contains(Daily.today().code)
	sv.data.cleared[0] = false
	ok(gold1.has("CONTINUE") and gold1.has("Camp") and gold1.size() == 2 and tiles1.has("Replay Act I") and locked1 and open2,
		"after a run the title shows CONTINUE, Replay Act I and a lit Camp; the Daily Rift opens once Act I is cleared (%s %s %s)" % [str(gold1), locked1, open2])
	CampPages.show_camp(mn.screens)
	await get_tree().process_frame
	ok(bool(sv.data.camp_seen), "the first visit after a run is remembered")
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	sv.data.gold = 20000; sv.data.materials = {"scrap": 200, "ore": 40}
	for k in 3: sv.data.stash.append(Items.make("ring", Content.Rarity.MAGIC, 12, rng))
	for k in 2: sv.data.stash.append(Items.make("boots", Content.Rarity.NORMAL, 8, rng))
	var nav := ""
	var small: Array = []
	for id in ["smith", "kiln", "nim", "sella", "brask"]:
		var card := _npc_card(mn.screens, id)
		if card == null:
			nav += "  (%s: no card)" % id
			continue
		card.pressed.emit()
		await get_tree().process_frame
		if mn.screens.parent_page != "camp": nav += "  (%s: not a camp station)" % id
		nav += await _off_screen(mn.screens, ["Back"])
		small.append_array(_small_buttons(mn.screens, id))
		mn.back()                                          # Android Back: to the hub, not the title
		await get_tree().process_frame
		if _npc_card(mn.screens, "smith") == null: nav += "  (%s: Back did not return to the Camp)" % id
	ok(nav == "", "each station opens from its card, keeps Back on screen sideways and Android Back returns to the Camp%s" % nav)
	# the Chronicler and the Cartographer open the Codex and Modes; their Back returns to the Camp too
	var back_nav := ""
	for id in ["chronicler", "cartographer"]:
		var cc := _npc_card(mn.screens, id)
		if cc == null:
			back_nav += "  (%s: no card)" % id
			continue
		cc.pressed.emit()
		await get_tree().process_frame
		if not _press(mn.screens, "Back"): back_nav += "  (%s: no Back)" % id
		await get_tree().process_frame
		if _npc_card(mn.screens, "smith") == null: back_nav += "  (%s: Back did not return to the Camp)" % id
	ok(back_nav == "", "the Chronicler's Codex and Wend's Modes return to the Camp with Back%s" % back_nav)
	# the stations' actions, through their buttons
	CampPages.show_smith(mn.screens)
	ok(_press(mn.screens, "Temper") and Camp.temper_rank(sv.data, "bolt") == 1, "the smith's first Temper tempers Rime Bolt")
	CampPages.show_bench(mn.screens)
	var b_ok := _press(mn.screens, "Salvage all")                    # Normal: one tap
	var normals_gone := Camp.bulk_list(sv.data, 0).is_empty()
	CampPages.show_bench(mn.screens)
	var buttons: Array = mn.screens.find_children("*", "Button", true, false).filter(func(b): return String(b.text) == "Salvage all" and _live(b) and not b.disabled)
	var armed_ok := false
	if not buttons.is_empty():
		buttons[0].pressed.emit()                                    # Magic: the first tap arms
		armed_ok = Camp.bulk_list(sv.data, 1).size() == 3 and _btn(mn.screens, "Tap to confirm") != null
	var confirm_ok := _press(mn.screens, "Tap to confirm") and Camp.bulk_list(sv.data, 1).is_empty()
	ok(b_ok and normals_gone and armed_ok and confirm_ok, "the bench salvages Normal in one tap and asks twice for Magic (%s %s %s %s)" % [b_ok, normals_gone, armed_ok, confirm_ok])
	for k in 3: sv.data.stash.append(Items.make("amulet", Content.Rarity.MAGIC, 16, rng))
	CampPages._furnace_tab = 0
	CampPages.show_furnace(mn.screens)
	var n0: int = sv.data.stash.size()
	var fused := _press(mn.screens, "Fuse")
	var rare_amulet := false
	for it in sv.data.stash:
		if it.slot == "amulet" and int(it.rarity) == Content.Rarity.RARE: rare_amulet = true
	ok(fused and rare_amulet and sv.data.stash.size() == n0 - 2, "the furnace's Fuse turns three Magic amulets into a Rare one")
	CampPages._furnace_tab = 1
	CampPages._pick = ["orbit", "bolt"]
	CampPages.show_furnace(mn.screens)
	ok(_press(mn.screens, "Kindle") and Camp.kindled(sv.data, "bolt+orbit"), "the furnace kindles the picked pair")
	CampPages.show_trader(mn.screens)
	var s0: int = sv.data.stash.size()
	ok(_press(mn.screens, "Buy") and sv.data.stash.size() == s0 + 1, "the trader's Buy puts the item in the stash")
	CampPages.show_drill(mn.screens)
	var how := _texts(mn.screens, "Label")
	ok(how.has("The goal") and how.has("Rift Gates"), "Brask's How to play names the goal and the Rift Gates")
	var tips0 := bool(sv.data.tutorial.on)
	_press(mn.screens, "Tutorial tips: On")
	var tips1 := bool(sv.data.tutorial.on)
	sv.data.tutorial.done = ["move"]
	_press(mn.screens, "Replay tutorial")
	ok(tips0 and not tips1 and bool(sv.data.tutorial.on) and (sv.data.tutorial.done as Array).is_empty(), "the drillmaster turns the tips off, and Replay turns them back on from the start")
	# upright: every station keeps Back on screen, every button touch-sized
	win.size = Vector2i(1080, 2340)
	await get_tree().process_frame
	var up := ""
	for id in ["smith", "kiln", "nim", "sella", "brask"]:
		CampPages.show(mn.screens, id)
		var r_up := await _off_screen(mn.screens, ["Back"])
		if r_up != "":
			var widest := ""
			var ww := 0.0
			for c in mn.screens.find_children("*", "Control", true, false):
				if _live(c) and (c as Control).get_combined_minimum_size().x > ww and not (c is ScrollContainer) and (c as Control).get_parent() is VBoxContainer:
					ww = (c as Control).get_combined_minimum_size().x
					widest = "%s %s" % [c.get_class(), (c as Control).name]
			up += "  [%s: widest %s %.0f]%s" % [id, widest, ww, r_up]
		small.append_array(_small_buttons(mn.screens, id + " upright"))
	CampPages.show_camp(mn.screens)
	small.append_array(_small_buttons(mn.screens, "camp upright"))
	ok(up == "", "held upright, every station keeps Back on screen%s" % up)
	ok(small.is_empty(), "every Camp button is at least %d tall%s" % [UIKit.MIN_TOUCH, ("" if small.is_empty() else ": " + str(small.slice(0, 4)))])
	win.size = Vector2i(2340, 1080)
	await get_tree().process_frame
	# the Wayside Forge's page: Hone through its button, Leave resumes the run
	sv.data.tutorial = {"on": false, "done": []}
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	var fw: World = mn.world
	var sw0: String = fw.weapons.keys()[0]
	var fe: Dictionary = fw.director.start("forge")
	fe.pos = fw.pp
	fw.gold = 5000
	fw.director._step_forge(fe, 0.1)
	await get_tree().process_frame
	var on_page: bool = mn.state == "forge" and _btn(mn.screens, "Leave") != null
	var r0 := fw.temper_rank(sw0)
	var honed := _press(mn.screens, "Hone  \u00b7  %d gold" % fw.hone_cost(sw0)) and fw.temper_rank(sw0) == r0 + 1
	small = _small_buttons(mn.screens, "forge")
	var left: bool = _press(mn.screens, "Leave") and mn.state == "play"
	ok(on_page and honed and left and small.is_empty(), "the forge opens its page, Hone hones, Leave resumes (%s %s %s %s)" % [on_page, honed, left, str(small)])
	# Android Back on the run's NPC pages leaves them (it did nothing): the forge and the merchant resume the run, the
	# Whisperer's bargain is refused
	var fe2: Dictionary = fw.director.start("forge")
	fe2.pos = fw.pp
	fw.director._step_forge(fe2, 0.1)
	await get_tree().process_frame
	var fb_on: bool = mn.state == "forge"
	mn.back()
	var fb: bool = fb_on and mn.state == "play"
	fw.merchant_open.emit()
	var mb_on: bool = mn.state == "merchant"
	mn.back()
	var mb: bool = mb_on and mn.state == "play"
	fw.whisper_offer = ["blood_price", "long_night"]
	fw.whisper_open.emit()
	var wb_on: bool = mn.state == "whisper"
	mn.back()
	var wb: bool = wb_on and mn.state == "play" and fw.bargains.is_empty()
	ok(fb and mb and wb, "Android Back leaves the Wayside Forge and the Merchant and refuses the Whisperer's bargain (%s %s %s)" % [fb, mb, wb])
	mn._on_act("leave", null)
	# the Daily Rift's Back returns to the page that opened it: the title, or Modes
	sv.data.cleared[0] = true
	mn._menu()
	var dt1 := _tile(mn.screens, "Daily Rift")
	if dt1 != null: dt1.pressed.emit()
	var on_daily := _btn(mn.screens, "Enter today's rift") != null
	_press(mn.screens, "Back")
	var to_title: bool = mn.screens.page == "menu"
	mn._on_act("endgame", null)
	var dt2 := _tile(mn.screens, "Daily Rift")
	if dt2 != null: dt2.pressed.emit()
	var on_daily2 := _btn(mn.screens, "Enter today's rift") != null
	_press(mn.screens, "Copy code")                       # a redraw of the page keeps where Back goes
	_press(mn.screens, "Back")
	var to_modes: bool = _tile(mn.screens, "Atlas of Falls") != null and mn.screens.page != "menu"
	sv.data.cleared[0] = false
	mn._menu()
	ok(on_daily and to_title and on_daily2 and to_modes, "the Daily Rift's Back returns to the title when opened there, and to Modes from Modes (%s %s %s %s)" % [on_daily, to_title, on_daily2, to_modes])
	# the coach rides a fresh profile's campaign run, teaches the level-up page there, and stays out of the Daily Rift
	sv.data.tutorial = {"on": true, "done": []}
	VoiceBank.stop_all()
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	var rides: bool = mn.coach.w == mn.world
	var t_only: bool = mn.hud.banner_t.text != "" and mn.hud.banner_s.text == ""
	var no_line: bool = VoiceBank.current == null or VoiceBank.current.active_id() != "narrator_act_0_0"
	ok(t_only and no_line, "a new exile's first run opens on the act's title alone, the narrator's act line held back, so Brask's first prompt is the only text (%s %s)" % [t_only, no_line])
	mn.world.pending = 1
	mn._on_level()
	for k in 6: await get_tree().process_frame
	var tip := false
	for l in mn.screens.find_children("*", "Label", true, false):
		if String(l.text).begins_with("Captain Brask: \u201cPick one") and _live(l): tip = true
	var ch: Array = mn.world.make_choices()
	mn._on_act("pick", ch[0])
	ok(rides and tip and (sv.data.tutorial.done as Array).has(Coach.LEVELUP), "the coach rides the campaign run and teaches the level-up page (%s %s)" % [rides, tip])
	mn._on_act("leave", null)
	sv.data.tutorial.done.append("move")
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	# the banner's line is the act's short subtitle (its lore, 108-122 characters in 3.5 s, read at 31-35 a second, stays
	# in the Codex), up long enough to read at 15 characters a second
	var sub_line: String = Story.act(0).subtitle
	var full: bool = mn.hud.banner_s.text == sub_line and mn.hud.banner_dur >= VoiceBank.read_seconds(sub_line) - 0.01 and (VoiceBank.current == null or VoiceBank.current.active_id() == "narrator_act_0_0")
	ok(full, "once moving is learnt, a run opens with the act's place in the story (%d characters, %.1f s) and the narrator's line again" % [sub_line.length(), mn.hud.banner_dur])
	mn._on_act("leave", null)
	Entitlement.set_dev_unlock(true)         # today's daily may sit in a locked act
	mn._on_act("daily_go", Daily.today())
	Entitlement.set_dev_unlock(false)
	await get_tree().process_frame
	ok(mn.coach.w == null, "the Daily Rift runs without the coach")
	mn._on_act("leave", null)
	# the Gear page: finds from runs are marked NEW on the next visit only; the stash shows how full it is
	sv.data.stash = []
	sv.data.new_items = []
	sv.data.locked = []
	var gw := _world({"mode": "campaign", "hero": 0, "seed": 43})
	for k in 3: gw.stash_add(Items.make(Content.SLOTS[k], Content.Rarity.MAGIC, 10, rng))
	ok((sv.data.new_items as Array).size() == 3, "finds added in a run are marked new (%d)" % (sv.data.new_items as Array).size())
	CampPages.show_camp(mn.screens)
	var hub_new := false
	for l in mn.screens.find_children("*", "Label", true, false):
		if _live(l) and String(l.text).contains("3 new"): hub_new = true
	mn.screens.parent_page = "camp"
	mn.screens.show_stash(false)
	var news := 0
	var count_line := false
	for l in mn.screens.find_children("*", "Label", true, false):
		if not _live(l): continue
		if String(l.text).contains("NEW"): news += 1
		if String(l.text).contains("3 / %d" % World.STASH_CAP): count_line = true
	var cleared := (sv.data.new_items as Array).is_empty()
	mn.screens.show_stash(false)                   # a redraw on the same visit keeps the marks
	var news2 := 0
	for l in mn.screens.find_children("*", "Label", true, false):
		if _live(l) and String(l.text).contains("NEW"): news2 += 1
	CampPages.show_camp(mn.screens)
	mn.screens.show_stash(false)                   # the next visit: seen, no marks
	var news3 := 0
	for l in mn.screens.find_children("*", "Label", true, false):
		if _live(l) and String(l.text).contains("NEW"): news3 += 1
	ok(hub_new and news == 3 and count_line and cleared and news2 == 3 and news3 == 0,
		"the hub counts new finds, the Gear page marks them NEW with the stash count, keeps the marks while it is open and drops them after (%s %d %s %s %d %d)" % [hub_new, news, count_line, cleared, news2, news3])
	# the Gear page: what cannot be undone takes two taps (salvaging any item, extracting a power, applying a shard);
	# one tap leaves the stash as it was; a duplicate power cannot be extracted for nothing
	sv.data.stash = []
	sv.data.codex = []
	sv.data.locked = []
	var rare := Items.make("ring", Content.Rarity.RARE, 20, rng)
	var rare2 := Items.make("ring", Content.Rarity.RARE, 20, rng)
	var leg := Items.make("amulet", Content.Rarity.LEGENDARY, 20, rng)
	var magic := Items.make("boots", Content.Rarity.MAGIC, 20, rng)
	for it in [rare, rare2, leg, magic]: sv.data.stash.append(it)
	sv.data.currency.chaos = 2
	mn.screens.parent_page = "camp"
	var at := func(it: Dictionary) -> int:
		var gl: Array = mn.screens._gear_list()
		for k in gl.size():
			if int(gl[k].it.uid) == int(it.uid): return k
		return -1
	mn.screens._sel_item = at.call(rare)
	mn.screens.show_stash(false)
	var g0: int = sv.data.stash.size()
	var s1: bool = _press(mn.screens, "Salvage") and sv.data.stash.size() == g0 and (sv.data.stash as Array).has(rare) and _btn(mn.screens, "Tap to confirm") != null
	var s2: bool = _press(mn.screens, "Tap to confirm") and not (sv.data.stash as Array).has(rare)
	mn.screens._sel_item = at.call(leg)
	mn.screens.show_stash(false)
	var x1: bool = _press(mn.screens, "Extract power") and (sv.data.stash as Array).has(leg) and (sv.data.codex as Array).is_empty()
	var x2: bool = _press(mn.screens, "Tap to confirm") and not (sv.data.stash as Array).has(leg) and (sv.data.codex as Array).has(String(leg.leg))
	var dup := Items.make("amulet", Content.Rarity.LEGENDARY, 20, rng)
	dup.leg = leg.leg
	sv.data.stash.append(dup)
	mn.screens._sel_item = at.call(dup)
	mn.screens.show_stash(false)
	var pk := _btn(mn.screens, "Power known")
	var known_ok: bool = pk != null and pk.disabled and _btn(mn.screens, "Extract power") == null
	mn.screens._sel_item = at.call(rare2)
	mn.screens.show_stash(false)
	var aff0 := JSON.stringify(rare2.affixes)
	var ch0 := int(sv.data.currency.chaos)                 # the Rare salvaged above gave one more
	await get_tree().process_frame
	var sc0: ScrollContainer = mn.screens._body_sc
	sc0.scroll_vertical = 100000                           # down to the craft grid, as a thumb would
	var at_sv := sc0.scroll_vertical
	var c1: bool = _press(mn.screens, "%s  %d" % [Content.CURRENCY.chaos.name, ch0]) and int(sv.data.currency.chaos) == ch0 and JSON.stringify(rare2.affixes) == aff0
	await get_tree().process_frame
	await get_tree().process_frame
	var kept: bool = absi(mn.screens._body_sc.scroll_vertical - at_sv) <= 2         # the redraw keeps the page where it was
	var told := false
	for l in mn.screens.find_children("*", "Label", true, false):
		if _live(l) and String(l.text).begins_with("%s: %s" % [Content.CURRENCY.chaos.name, Content.CURRENCY.chaos.d]): told = true
	var c2: bool = _press(mn.screens, "Tap to apply") and int(sv.data.currency.chaos) == ch0 - 1
	mn.screens._sel_item = at.call(magic)
	mn.screens.show_stash(false)
	# a Magic (or Normal) item takes two taps too: Salvage sits 6 dp from Equip, and one stray tap lost the item
	var m1: bool = _press(mn.screens, "Salvage") and (sv.data.stash as Array).has(magic) and _press(mn.screens, "Tap to confirm") and not (sv.data.stash as Array).has(magic)
	ok(s1 and s2 and x1 and x2 and known_ok and c1 and told and c2 and m1 and kept,
		"Gear: one tap on Salvage (any rarity), Extract power or a shard leaves the stash unchanged and the second applies it; a shard's first tap shows its effect, the page staying where it was (scrolled %d); a known power cannot be extracted (%s %s %s %s %s %s %s %s %s %s)" % [at_sv, s1, s2, x1, x2, known_ok, c1, told, c2, m1, kept])
	# "What's new": due once after an update to a profile that has played; never for a new one
	var dw: Dictionary = Save.defaults()
	ok(not WhatsNew.due(dw, "0.11.2-alpha"), "a new profile never gets What's new")
	dw.stats.runs = 3
	ok(WhatsNew.due(dw, "0.11.2-alpha"), "a profile that has played, updated from before 0.11.0, does")
	dw.seen_version = "0.11.2-alpha"
	ok(not WhatsNew.due(dw, "0.11.2-alpha"), "once seen, not again")
	ok(WhatsNew.key("0.11.2-alpha") > WhatsNew.key("0.11.1-alpha") and WhatsNew.key("0.11.0") > WhatsNew.key("0.10.6-alpha"), "versions order by number")
	var sn := WhatsNew.since("0.11.0-alpha")
	ok(sn.size() >= 2 and sn[0][0] == WhatsNew.since("")[0][0] and sn[sn.size() - 1][0] == "0.11.1", "since 0.11.0: every newer version, newest first (%s)" % str(sn.map(func(e): return e[0])))
	sv.data.seen_version = "0.11.0-alpha"
	mn.screens.show_whats_new()
	var wn_ok := _btn(mn.screens, "Continue") != null and String(sv.data.seen_version) == Diag.version()
	var wn_sections := 0
	for l in mn.screens.find_children("*", "Label", true, false):
		if _live(l) and String(l.text).begins_with("ALPHA 0.11."): wn_sections += 1
	ok(wn_ok and wn_sections >= 1, "the page lists what changed since the version seen, and marks this one seen (%s %d)" % [wn_ok, wn_sections])
	_press(mn.screens, "Continue")
	# a campaign win with the next act open leads with "Next: Act II", which starts Act II; a loss, or the last act, has none
	sv.data.cleared = [false, false, false, false, false]
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	mn.world.end_run(true, true)
	mn.screens.show_end(mn.world)
	var foot_first := ""
	var nb := _btn(mn.screens, "Next: Act II")
	if nb != null and nb.get_parent() != null: foot_first = String((nb.get_parent().get_child(0) as Button).text)
	var next_ok: bool = _press(mn.screens, "Next: Act II") and mn.world != null and int(mn.world.stage) == 1 and mn.state == "play"
	mn._on_act("leave", null)
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	mn.world.end_run(false, true)
	mn.screens.show_end(mn.world)
	var none_on_loss := _btn(mn.screens, "Next: Act II") == null and _btn(mn.screens, "Play again") != null
	mn._on_act("leave", null)
	sv.data.cleared = [true, true, true, true, false]
	Entitlement.set_dev_unlock(true)
	mn._on_act("campaign", 4)
	Entitlement.set_dev_unlock(false)
	await get_tree().process_frame
	mn.world.end_run(true, true)
	mn.screens.show_end(mn.world)
	var none_last := true
	for b in mn.screens.find_children("*", "Button", true, false):
		if _live(b) and String(b.text).begins_with("Next:"): none_last = false
	mn._on_act("leave", null)
	sv.data.cleared = [false, false, false, false, false]
	ok(foot_first == "Next: Act II" and next_ok and none_on_loss and none_last, "a campaign win leads with Next: Act II, which starts Act II; a loss and the last act offer none (%s %s %s %s)" % [foot_first, next_ok, none_on_loss, none_last])
	# the end of a run offers the Camp, which frees the run
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	mn.world.end_run(false, true)
	mn.screens.show_end(mn.world)
	ok(_press(mn.screens, "Camp") and mn.world == null and mn.state == "menu" and _npc_card(mn.screens, "kiln") != null, "the end of a run's Camp button frees the run and opens the Camp")
	# after a first run (the review's tour: 404 gold, 1 ore, no scrap, three Magic finds of one slot) the hub said "1 fusion
	# ready" for a 500 Gold + 10 Scrap fusion, the end tip sent the exile to Doran, and his six Temper buttons were disabled
	var d0: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.gold = 404
	sv.data.materials = {"scrap": 0, "ore": 1}
	# before any temper the purse always has one: Doran's first is free (Camp.FIRST_TEMPER), and the end tip names him
	var next_free: Array = CampPages.next_station(sv.data)
	var free_status := CampPages._status(sv.data, "smith")
	sv.data.temper = {"orbit": 1}                     # that free temper taken: the rest cost their price
	var rng2 := RandomNumberGenerator.new(); rng2.seed = 4
	for k in 3: sv.data.stash.append(Items.make("ring", Content.Rarity.MAGIC, 8, rng2))
	var kiln0 := CampPages._status(sv.data, "kiln")
	var next0: Array = CampPages.next_station(sv.data)
	CampPages.show_smith(mn.screens)
	await get_tree().process_frame
	var note0 := false
	for b in mn.screens.find_children("*", "Button", true, false):
		if _live(b) and b.has_meta("nim_note"): note0 = true
	sv.data.gold = 900
	sv.data.materials = {"scrap": 12, "ore": 1}
	var kiln1 := CampPages._status(sv.data, "kiln")
	var next1: Array = CampPages.next_station(sv.data)
	CampPages.show_smith(mn.screens)
	await get_tree().process_frame
	var note1 := false
	for b in mn.screens.find_children("*", "Button", true, false):
		if _live(b) and b.has_meta("nim_note"): note1 = true
	sv.data = d0
	ok(next_free[0] == "smith" and free_status.ends_with("one is ready") and not kiln0.contains("ready") and kiln0.begins_with("Needs") and next0[0] == "nim" and note0
		and kiln1.begins_with("1 fusion ready") and next1[0] == "smith" and not note1,
		"the Camp says only what the purse can do: Doran's first temper is free (%s | %s), a fusion is ready when it is paid for, the end tip names Nim while there is no scrap, and the smith points to Nim's bench (%s | %s | %s %s; then %s | %s %s)" % [free_status, next_free[1], kiln0, next0[0], note0, next0[1], kiln1, next1[0], note1])
	# a first clear of Act I opens Act II, the Daily Rift, the Atlas, Greater Rifts and Torment I: the end screen named only
	# the new weapons, below the fold at an S22's scale; Modes was lit only for a prophecy; its Torment tile's tap did
	# nothing; the season, the sky and the fragments came first and pushed 4 of its 6 rows below the fold
	var d1: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	sv.data.seen_version = Diag.version()
	sv.data.stats.runs = 1
	sv.data.options.ui_scale = main_script().phone_ui_scale(Vector2(2340, 1080), 422.0)
	mn._ui_scale()
	Entitlement.set_dev_unlock(true)         # an unlocked player's first clear lists every mode as opened (a locked one: _unlock_fixes)
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	mn.world.end_run(true)
	var opened: Array = mn.world.opened
	mn.screens.show_end(mn.world)
	await get_tree().process_frame
	var ul_txt := ""
	for l in mn.screens.find_children("*", "Label", true, false):
		if _live(l) and l.has_meta("unlocked"): ul_txt = String(l.text)
	var ul_hid := _labels_out_of_view(mn.screens, ["Unlocked: "])
	mn._menu()
	var lit0 := _gold_actions(mn.screens).has("Modes")
	Entitlement.set_dev_unlock(true)         # the Torment stepper is the unlocked page's
	mn._on_act("endgame", null)
	await get_tree().process_frame
	var modes_hid := _labels_out_of_view(mn.screens, ["Daily Rift", "Atlas of Falls", "Greater Rift", "Normal"])
	var tt := _tile(mn.screens, "Normal")
	if tt != null: tt.pressed.emit()
	Entitlement.set_dev_unlock(false)
	var tm1 := int(sv.data.torment)
	mn._menu()
	var lit1 := _gold_actions(mn.screens).has("Modes")
	sv.data = d1
	sv.data.options.ui_scale = 1.0
	mn._ui_scale()
	ok(opened.has("Daily Rift") and opened.has("Torment I") and ul_txt.contains("Torment I") and ul_txt.contains("Greater Rifts") and ul_hid.is_empty(),
		"a first clear of Act I names what it opened under the end screen's subtitle, in view at an S22's scale (%s; hidden %s)" % [ul_txt, str(ul_hid)])
	ok(lit0 and not lit1 and modes_hid.is_empty() and tm1 == 1,
		"Modes is lit until visited after Act I falls; its Daily Rift, Atlas, Greater Rift and Torment rows are in view at an S22's scale; tapping the Torment tile steps the tier (%s %s hidden %s torment %d)" % [lit0, lit1, str(modes_hid), tm1])
	# the end of a run's Echoes tile opens the Shard Web (five taps away: Main menu, Upgrades, Shard Web, a node, Take);
	# Upgrades' Codex tile opens on the powers it names (tab 5 of 7, behind Story)
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	sv.data.echoes = 3
	mn.world.end_run(false, true)
	mn.screens.show_end(mn.world)
	await get_tree().process_frame
	var eb: Button = null
	for b in mn.screens.find_children("*", "Button", true, false):
		if _live(b) and b.has_meta("echoes_web"): eb = b
	var eb_ok := eb != null and (eb as Control).size.y >= UIKit.MIN_TOUCH
	if eb != null: eb.pressed.emit()
	await get_tree().process_frame
	var web_open := mn.world == null and _btn(mn.screens, "Reset web  (refund all)") != null
	sv.data.echoes = 0
	var tab_of := func(back: String) -> int:
		mn.screens.show_codex(back)
		for t in mn.screens.find_children("*", "TabContainer", true, false):
			if _live(t): return (t as TabContainer).current_tab
		return -1
	var tab_up: int = tab_of.call("upgrades")
	var tab_menu: int = tab_of.call("menu")
	ok(eb_ok and web_open and tab_up == Screens.CODEX_POWERS_TAB and tab_menu == 0,
		"the end of a run's Echoes tile (%s) opens the Shard Web and frees the run (%s); Upgrades' Codex opens on Powers (tab %d), the title's on Story (%d)" % [eb_ok, web_open, tab_up, tab_menu])
	# leaving a run loses its unbanked hoard (World.end_run): the confirm said only "You keep the gold and Echoes"
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	mn.world.hoard = 120.0
	mn.world.hoard_mult = 1.5
	mn._pause()
	_press(mn.screens, "Main Menu")
	await get_tree().process_frame
	var said := ""
	for l in mn.screens.find_children("*", "Label", true, false):
		if _live(l) and String(l.text).begins_with("You keep the gold"): said = String(l.text)
	mn.world.hoard = 0.0
	var none := Screens.hoard_loss(mn.world)
	mn._on_act("leave", null)
	ok(said.ends_with("Your unbanked hoard (180) is lost.") and none == "", "leaving or restarting a run names the unbanked hoard it loses (%s)" % said)
	win.size = size0
	await get_tree().process_frame
	mn.queue_free()
	await get_tree().process_frame
	sv.data = keep

## 0.11.4 readability (iteration 1 of the colour / beginner / shader-feel pass): text sizes measured in sp on a real phone,
## the phone UI scale, and every page's labels at or over UIKit.MIN_TEXT, with the key buttons still on screen when
## the UI is scaled up as on a dense phone.
func _labels_under(root: Node, floor_size: int) -> Array:
	var out: Array = []
	for l in root.find_children("*", "Label", true, false):
		if not _live(l) or not (l as Control).is_visible_in_tree() or String(l.text).strip_edges() == "": continue
		var fs := (l as Label).get_theme_font_size("font_size")
		if fs < floor_size: out.append("%s (%d)" % [String(l.text).left(24), fs])
	return out

## Tech-art review (0.11.4): the lighting and shader constants that regress silently.
func _look_render_tests() -> void:
	print("== 0.11.4 look: light, rims, crust, albedo floor")
	var w := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 64})
	w.stats.set_source("t", [["max_hp", "add", 1e6]]); w.hp = 1e6
	w.weapons.clear()
	var v := WorldView3D.new()
	add_child(v)
	v.bind(w)
	for k in 3: w.step(1.0 / 60.0)
	v._process(1.0 / 60.0)
	for k in 400: v._lighting(1.0 / 60.0)
	ok(is_equal_approx(v.sky_mat.energy_multiplier, WorldView3D.SKY_ENERGY) and WorldView3D.SKY_ENERGY >= 1.5 and v.env.ambient_light_sky_contribution == 1.0,
		"the sky's energy is the ambient (%.1f): at full sky contribution ambient_light_energy is ignored" % v.sky_mat.energy_multiplier)
	ok(absf(v.env.fog_density - WorldView3D.FOG_DENSITY) < 0.00002 and WorldView3D.FOG_DENSITY <= 0.0004 and WorldView3D.FOG_GLOOM <= 0.001
		and is_equal_approx(v.sun.shadow_opacity, 0.65), "fog %.5f (gloom %.4f), sun shadows at 0.65 opacity" % [v.env.fog_density, WorldView3D.FOG_GLOOM])
	var mp_ok := true
	var mp_n := 0
	for k in Models.FOE_KINDS.size():
		var mh: float = v._foe_h[k]
		var sc: float = v.foe_mats[k].get_shader_parameter("mp_scale")
		mp_ok = mp_ok and is_equal_approx(sc, WorldView3D.mp_scale(mh)) and (mh <= 10.0 or sc * mh < 5.0)
		if mh > 10.0: mp_n += 1
	ok(mp_ok and mp_n >= 4, "foe noise scaled per mesh (%d textured kinds): no foe tiles it more than ~2x, so the ember crust stays cracks" % mp_n)
	ok(v.hero.rim_col == Content.col(String(Content.HEROES[w.hero].col)) and v.hero.rim_col != v.foe_mats[0].get_shader_parameter("rim_col")
		and WorldView3D.RIM_FOE >= 0.6, "the hero's rim is the hero's colour, not the foes' rim (foe rim %.2f)" % WorldView3D.RIM_FOE)
	var lifted := false
	for mi in v.hero.find_children("*", "MeshInstance3D", true, false):
		var om := (mi as MeshInstance3D).get_surface_override_material(0)
		if om is BaseMaterial3D and (om as BaseMaterial3D).albedo_texture != null:
			lifted = (om as BaseMaterial3D).albedo_color.is_equal_approx(Models.albedo_gain_color(v.hero.hero_id))
			break
	var kept := true
	for id in ["grunt", "runner", "brute", "spitter", "charger", "tyrant", "tyrant_4", "herald", "guardian"]: kept = kept and not Models.ALBEDO_GAIN.has(id)
	ok(lifted and Models.albedo_gain_color("tree").r > 1.0 and kept, "generated heroes and props lifted to the albedo floor (foes and bosses kept: status, flash and telegraph contrast)")
	var gc: PackedColorArray = Models.prop_mesh("grass").surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var gmax := 0.0
	for c in gc: gmax = maxf(gmax, maxf(c.r, maxf(c.g, c.b)))
	ok(gc.size() > 0 and gmax <= 0.25, "grass clumps no brighter than the ground (vertex colour max %.2f)" % gmax)
	v.w = null                                        # the view stops drawing the freed world
	v.queue_free()

func _look_feel_tests() -> void:
	print("== 0.11.4 look and feel")
	var hb := UIKit.button("Tick", func(): pass)
	add_child(hb)
	var hsv: Node = get_node("/root/Save")
	var hkeep: bool = bool(hsv.opt("haptics"))
	var h0 := UIKit.haptic_taps
	hsv.data.options.haptics = true
	hb.button_down.emit()
	var h_on := UIKit.haptic_taps - h0
	hsv.data.options.haptics = false
	hb.button_down.emit()
	var h_off := UIKit.haptic_taps - h0 - h_on
	hsv.data.options.haptics = hkeep
	hb.free()
	ok(h_on == 1 and h_off == 0, "a menu press ticks the haptics once with Haptics on (%d), never with it off (%d)" % [h_on, h_off])
	var s22: float = main_script().phone_ui_scale(Vector2(2340, 1080), 422.0)
	ok(absf(s22 - 1.127) < 0.01, "an S22 held sideways scales the UI x%.3f (a unit 0.57 sp -> 0.64 sp)" % s22)
	ok(absf(main_script().phone_ui_scale(Vector2(1080, 2340), 422.0) - s22) < 0.001, "the same held upright")
	ok(main_script().phone_ui_scale(Vector2(1920, 1200), 224.0) == 1.0, "a 10-inch tablet is left at x1")
	ok(main_script().phone_ui_scale(Vector2(2340, 1080), 0.0) == 1.0 and main_script().phone_ui_scale(Vector2(0, 0), 400.0) == 1.0, "a bad dpi or window reading changes nothing")
	ok(main_script().phone_ui_scale(Vector2(2400, 1080), 640.0) == 1.2, "a very dense small phone stops at x1.2")
	var probe := UIKit.label("x", 12)
	ok(probe.get_theme_font_size("font_size") == UIKit.MIN_TEXT, "a label asked for 12 units gets the %d floor" % UIKit.MIN_TEXT)
	probe.free()
	_colour_literal_tests()
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	sv.data.stats.runs = 1
	sv.data.seen_version = Diag.version()
	var rng := RandomNumberGenerator.new(); rng.seed = 12
	for k in 6: sv.data.stash.append(Items.make(Content.SLOTS[k % 4], k % 4, 20, rng))
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	var win := get_window()
	var size0 := win.size
	win.size = Vector2i(2340, 1080)
	sv.data.options.ui_scale = 1.15                  # as main.phone_ui_scale gives an S22 (x1.13), a little over
	mn._ui_scale()
	await get_tree().process_frame
	var small: Array = []
	var off := ""
	mn._menu()
	small.append_array(_labels_under(mn.screens, UIKit.MIN_TEXT))
	var short: Array = []                          # page foot buttons under UIKit.FOOT_H
	for page in ["camp", "smith", "kiln", "nim", "sella", "brask"]:
		CampPages.show(mn.screens, page)
		small.append_array(_labels_under(mn.screens, UIKit.MIN_TEXT))
		short.append_array(_short_foot(mn.screens, page))
		off += await _off_screen(mn.screens, ["Back"])
	mn.screens._sel_item = 0
	mn.screens.show_stash(false)
	_selected_rarity_tests(mn)
	small.append_array(_labels_under(mn.screens, UIKit.MIN_TEXT))
	short.append_array(_short_foot(mn.screens, "gear"))
	off += await _off_screen(mn.screens, ["Equip", "Salvage", "Back"])
	for tab in 4:
		mn.screens._opt_tab = tab
		mn.screens.show_options("menu")
		small.append_array(_labels_under(mn.screens, UIKit.MIN_TEXT))
		short.append_array(_short_foot(mn.screens, "options %d" % tab))
		if tab == 2: _colourblind_option_tests(mn)
	mn.screens._opt_tab = 0
	mn.screens.show_whats_new(true)
	small.append_array(_labels_under(mn.screens, UIKit.MIN_TEXT))
	short.append_array(_short_foot(mn.screens, "what's new"))
	off += await _off_screen(mn.screens, ["Continue"])
	for pg in ["daily", "upgrades", "endgame", "codex", "web"]:
		mn._on_act(pg, null)
		short.append_array(_short_foot(mn.screens, pg))
	mn._on_act("campaign", 0)
	await get_tree().process_frame
	await get_tree().process_frame
	var pb: Button = mn.hud.pause_btn
	ok(pb.size.x >= Hud.PAUSE_SIDE - 0.5 and pb.size.y >= Hud.PAUSE_SIDE - 0.5 and pb.get_global_rect().end.x <= mn.hud.get_viewport_rect().size.x,
		"the HUD's pause button is %dx%d, inside the screen (%s)" % [Hud.PAUSE_SIDE, Hud.PAUSE_SIDE, str(pb.size)])
	_status_colour_tests(mn)
	mn.world.pending = 1
	mn._on_level()
	for k in 6: await get_tree().process_frame
	small.append_array(_labels_under(mn.screens, UIKit.MIN_TEXT))
	mn._on_act("pick", mn.world.make_choices()[0])
	mn._pause()
	small.append_array(_labels_under(mn.screens, UIKit.MIN_TEXT))
	off += await _off_screen(mn.screens, ["Resume", "Main Menu"])
	mn._resume()
	mn.world.end_run(false, true)
	sv.data.camp_seen = false                      # a new exile's first run: Brask's Camp tip shows
	mn.screens.show_end(mn.world)
	small.append_array(_labels_under(mn.screens, UIKit.MIN_TEXT))
	short.append_array(_short_foot(mn.screens, "end"))
	off += await _off_screen(mn.screens, ["Play again", "Camp", "Main menu"])
	ok(short.is_empty(), "every page's foot buttons (Back and its main actions) are %d tall or more%s" % [UIKit.FOOT_H, ("" if short.is_empty() else ": " + str(short.slice(0, 6)))])
	var hid := _labels_out_of_view(mn.screens, ["GOLD", "ECHOES", "RIFT ORE", "ITEMS", "Captain Brask: \u201c"])
	ok(hid.is_empty(), "held sideways at an S22's scale, the end of a run shows what it brought home and Brask's tip without scrolling%s" % ("" if hid.is_empty() else ": hidden " + str(hid)))
	ok(small.is_empty(), "every label on the title, the Camp, Gear, Options, What's new, level-up, pause and the end of a run is %d units or more%s" % [UIKit.MIN_TEXT, ("" if small.is_empty() else ": " + str(small.slice(0, 6)))])
	ok(off == "", "with the UI scaled x1.15 on an S22 held sideways, every page keeps its main buttons and Back on screen%s" % off)
	# a one-word button label never breaks inside the word (the pause button's "II" once split in two)
	var split: Array = []
	for b in mn.find_children("*", "Button", true, false):
		if not _live(b) or String(b.text) == "" or String(b.text).contains(" "): continue
		var f: Font = (b as Button).get_theme_font("font")
		var fs: int = (b as Button).get_theme_font_size("font_size")
		var tw := f.get_string_size(String(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var sb: StyleBox = (b as Button).get_theme_stylebox("normal")
		var room: float = (b as Control).size.x - (sb.get_content_margin(SIDE_LEFT) + sb.get_content_margin(SIDE_RIGHT) if sb != null else 0.0)
		if tw > room + 1.0: split.append("%s (%.0f > %.0f)" % [b.text, tw, room])
	ok(split.is_empty(), "every one-word button label fits on one line, the HUD's pause button too%s" % ("" if split.is_empty() else ": " + str(split.slice(0, 5))))
	sv.data.options.ui_scale = 1.0
	mn._ui_scale()
	mn._menu()                                     # frees the run's world (World.dispose) before main goes
	win.size = size0
	await get_tree().process_frame
	mn.queue_free()
	await get_tree().process_frame
	sv.data = keep
	await _frame_fit_tests()
	_evolve_pair_tests()
	_keystone_deal_tests()
	_words_tests()

## The frames whose text does not fit: every Button holding an anchored content box (UIKit.tile, the Camp's NPC cards,
## the level-up cards) whose box needs more room than the frame leaves it inside its insets. The 18-unit text floor
## (0.11.4) made a tile's title and subline need 55 units where a 62-high tile left 51: the sublines were cut by the
## frame and, at an S22's scale, wrapped out of the tile ("Veil" under Replay Intro).
func _frame_overflows(root: Node, tag: String) -> Array:
	var out: Array = []
	for b in root.find_children("*", "Button", true, false):
		if not _live(b) or not (b as Control).is_visible_in_tree(): continue
		for c in b.get_children():
			if not (c is Container) or (c as Control).anchor_right < 1.0 or (c as Control).anchor_bottom < 1.0: continue
			var box := c as Control
			var room: Vector2 = (b as Control).size - Vector2(box.offset_left - box.offset_right, box.offset_top - box.offset_bottom)
			var need := box.get_combined_minimum_size()
			if need.y > room.y + 0.5 or need.x > room.x + 0.5:
				var nm := ""
				for l in box.find_children("*", "Label", true, false):
					if String(l.text) != "":
						nm = String(l.text).left(28)
						break
				out.append("%s '%s' needs %.0fx%.0f, has %.0fx%.0f" % [tag, nm, need.x, need.y, room.x, room.y])
	return out

## At an S22's own scale (main.phone_ui_scale, x1.13), held sideways and upright, the text of every tile on the title
## (a new profile's and one that has played), every NPC card in the Camp and every level-up card fits inside its frame:
## the page's own cards, and one card of every kind and level the run can deal, at the width the page gives a card.
func _frame_fit_tests() -> void:
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	sv.data.seen_version = Diag.version()
	Diag.crashed_last = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	var win := get_window()
	var size0 := win.size
	var s22: float = main_script().phone_ui_scale(Vector2(2340, 1080), 422.0)
	sv.data.options.ui_scale = s22                   # on a phone main applies this itself; here Options' scale stands in
	var bad: Array = []
	var cards := 0
	var cw := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 77})
	var kinds: Array = []                            # one card of every kind and level a level-up can deal
	for id in Content.WEAPON_IDS:
		kinds.append({"kind": "w", "id": id, "lv": 0})
		for lv in range(1, 5): kinds.append({"kind": "w", "id": id, "lv": lv})
		kinds.append({"kind": "e", "id": id})
	for id in Content.PERK_IDS:
		kinds.append({"kind": "p", "id": id})
	for g in Content.GEM_IDS: kinds.append({"kind": "g", "id": g, "w": "cleave"})          # the longest weapon name
	for key in Content.FUSIONS: kinds.append({"kind": "fuse", "id": key, "a": String(key).split("+")[0], "b": String(key).split("+")[1]})
	for k in Content.KEYSTONE_IDS: kinds.append({"kind": "key", "id": k})
	kinds.append({"kind": "heal", "id": "heal"})
	for upright in [false, true]:
		win.size = Vector2i(1080, 2340) if upright else Vector2i(2340, 1080)
		mn._ui_scale()
		var tag := "upright" if upright else "sideways"
		for runs in [0, 1]:
			sv.data.stats.runs = runs
			sv.data.cleared = [runs > 0, false, false, false, false]
			mn._menu()
			await get_tree().process_frame
			await get_tree().process_frame
			bad.append_array(_frame_overflows(mn.screens, "%s title (%d runs)" % [tag, runs]))
		CampPages.show_camp(mn.screens)
		await get_tree().process_frame
		await get_tree().process_frame
		bad.append_array(_frame_overflows(mn.screens, tag + " Camp"))
		mn._on_act("campaign", 0)
		await get_tree().process_frame
		mn.world.pending = 1
		mn._on_level()
		for k in 8: await get_tree().process_frame
		bad.append_array(_frame_overflows(mn.screens, tag + " level-up"))
		var real: Button = null
		for b in mn.screens.find_children("*", "Button", true, false):
			if _live(b) and (b as Control).get_child_count() > 0 and (b as Control).get_child(0) is VBoxContainer and (b as Control).size.y >= 140.0: real = b
		ok(real != null, "%s: the level-up page deals its cards" % tag)
		if real != null:
			var host := Control.new()
			mn.screens.add_child(host)
			# upright: the page's own card width; sideways: the widths of a three-card row and of a four-card row (level 10+)
			var widths: Array = [real.size.x] if upright else [mn.screens._side_card_w(3), mn.screens._side_card_w(4)]
			for wd in widths:
				for c in kinds:
					if c.kind == "w":
						cw.weapons.erase(c.id)
						if int(c.lv) > 0: cw.weapons[c.id] = {"lv": int(c.lv), "evo": false, "t": 0.0, "gems": []}
					if c.kind == "fuse":
						for id in [c.a, c.b]: cw.weapons[id] = {"lv": 5, "evo": true, "t": 0.0, "gems": []}
					var card: Button = mn.screens._choice_card(cw, c, 0, upright, wd)
					host.add_child(card)
					card.size = Vector2(wd, Screens.CARD_UP_H if upright else Screens.CARD_SIDE_H)
					cards += 1
			await get_tree().process_frame
			await get_tree().process_frame
			bad.append_array(_frame_overflows(host, tag + " card"))
			if _verbose:                                 # the cards whose text grew them past the base height
				for cd in host.get_children():
					if (cd as Control).size.y > (Screens.CARD_UP_H if upright else Screens.CARD_SIDE_H) + 0.5:
						var nm := ""
						for l in cd.find_children("*", "Label", true, false):
							if String(l.text) != "":
								nm = String(l.text).left(30)
								break
						print("    grew: %s %.0fx%.0f %s" % [tag, (cd as Control).size.x, (cd as Control).size.y, nm])
			host.queue_free()
		mn._on_act("leave", null)
		await get_tree().process_frame
	if _verbose: for b in bad: print("    over: ", b)
	ok(bad.is_empty(), "at an S22's scale (x%.3f) sideways and upright, every title tile, Camp card and level-up card (%d dealt) fits its text inside its frame%s" % [s22, cards, ("" if bad.is_empty() else ": %d over, %s" % [bad.size(), str(bad.slice(0, 6))])])
	sv.data.options.ui_scale = 1.0
	mn._ui_scale()
	mn._menu()
	win.size = size0
	await get_tree().process_frame
	mn.queue_free()
	await get_tree().process_frame
	sv.data = keep

## One word for one thing (the review's "words disagree"): Shock Pulse was a Fire weapon while Shock is lightning's
## ailment; fire's ailment was "burn" on one card and "ignite" on another; the experience pickups were "blue shards"
## (shard also names the crafting currency, Shard Scrap and the Shard Web) and their perk "Gem Pull" (gem names the
## support gems); one currency was a Divine Orb at the furnace and a Divine Shard everywhere else; a prophecy paid
## "Exalted Shards", the Star Shard's old name. Ids stay (saves keep them); no script says the old words.
func _words_tests() -> void:
	var old := ["Shock Pulse", "shock pulse", "Gem Pull", "Divine Orb", "blue shards", "Hits also ignite", "Exalted Shard",
		"Gear & Crafting", "Gear & Stash", "Gear, Crafting", "Cube: extract", "in the Cube"]      # the Gear page had three names
	var files: Array = []
	_collect_sources("res://scripts", files)
	var hits: Array = []
	for p in files:
		var txt := FileAccess.get_file_as_string(p)
		for o in old:
			if txt.contains(o): hits.append("%s: %s" % [String(p).get_file(), o])
	ok(files.size() > 40 and hits.is_empty(), "no script says the old words (%s)%s" % [", ".join(old), ("" if hits.is_empty() else ": " + str(hits))])
	# the lore fragments are Rift Memories on screen (the currency is Echoes): no string a player reads says "Rift Echo"
	var lit := RegEx.create_from_string("\"[^\"\\n]*Rift Echo[^\"\\n]*\"")
	var echo_hits: Array = []
	for p in files:
		for m in lit.search_all(FileAccess.get_file_as_string(p)): echo_hits.append("%s: %s" % [String(p).get_file(), m.get_string().left(40)])
	ok(echo_hits.is_empty() and String(CampPages._status(Save.data, "chronicler")).contains("Rift Memories"), "the lore fragments are Rift Memories wherever a player reads them, apart from the Echoes they spend%s" % ("" if echo_hits.is_empty() else ": " + str(echo_hits)))
	ok(Content.WEAPONS.nova.name == "Flame Pulse" and Content.WEAPONS.nova.elem == Content.El.FIRE and String(Content.FUSIONS["nova+storm"].d).contains("flame pulse"),
		"the Emberwitch's fire weapon is the Flame Pulse, and Thunderclap detonates a flame pulse")
	ok(String(Content.GEMS.inf_fire.d).begins_with("Hits also %s." % Content.EL_STATUS[Content.El.FIRE]) and Content.PERKS.magnet.name == "Crystal Pull",
		"Fire Infusion applies Burn, the fire ailment's one name; the pickup perk is Crystal Pull")
	ok(String(Coach.STEPS.shards.touch).contains("crystals") and CampPages.HOW_TO.any(func(e): return e[0] == "Grow" and String(e[1]).contains("blue crystals")), "Brask calls the experience pickups crystals, on a run and in How to play")

## The evolution recipe on the cards: a weapon's card names the perk it evolves with at level 5, a perk's card names the
## carried weapons it would evolve, and the Codex's Arsenal lists every pair. The pair (Content.WEAPONS[id].pair) was read
## only by the simulation; Brask's tip spoke of "its paired perk" and no screen said which.
## Keystone levels (Content.KEYSTONE_LEVELS) deal keystones and Second Wind to skip them; a profile with fewer than three
## runs is not dealt the keystones that take away the roll, flask healing or regeneration (World.KEYSTONE_NOT_NEW). At
## level 8 of a first run 58% of the deals had offered Iron Reflexes or Blood Magic, and none could be skipped.
func _keystone_deal_tests() -> void:
	var sv: Node = get_node("/root/Save")
	var runs0 := int(sv.data.stats.get("runs", 0))
	var res := {}
	for runs in [0, World.KEYSTONE_NEW_RUNS]:
		sv.data.stats.runs = runs
		var hard := 0
		var skip := 0
		for k in 200:
			var w := _world({"mode": "campaign", "stage": 0, "hero": k % 4, "seed": 500 + k})
			w.lvl = Content.KEYSTONE_LEVELS[0]
			var ch: Array = w.make_choices()
			if ch.any(func(c): return c.kind == "key" and World.KEYSTONE_NOT_NEW.has(String(c.id))): hard += 1
			if ch.any(func(c): return c.kind == "heal" and String(w.choice_text(c).tag) == "Skip the keystone"): skip += 1
		res[runs] = [hard, skip]
	sv.data.stats.runs = runs0
	ok(res[0][0] == 0 and res[0][1] == 200, "a first run's keystone deal holds no roll-, flask- or regen-taking keystone and can be skipped (%d of 200 held one, %d had Second Wind)" % res[0])
	ok(res[World.KEYSTONE_NEW_RUNS][0] > 0 and res[World.KEYSTONE_NEW_RUNS][1] == 200, "from the third run they are dealt again, still with the skip (%d of 200, %d)" % res[World.KEYSTONE_NEW_RUNS])
	# a carried weapon below level 5 is in every ordinary deal (it was in 21% of them: eleven perks diluted the pool)
	var with_w := 0
	for k in 200:
		var w2 := _world({"mode": "campaign", "stage": 0, "hero": k % 4, "seed": 900 + k})
		w2.lvl = 2 + k % 5
		if w2.make_choices().any(func(c): return c.kind == "w" and w2.weapons.has(c.id)): with_w += 1
	ok(with_w == 200, "every ordinary level-up deals a level for a carried weapon below level 5 (%d of 200)" % with_w)

func _evolve_pair_tests() -> void:
	var w := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 81})
	var bad: Array = []
	for id in Content.WEAPON_IDS:
		var pair := String(Content.PERKS[String(Content.WEAPONS[id].pair)].name)
		if not String(w.choice_text({"kind": "w", "id": id}).d).contains("Evolves at Lv 5 with %s." % pair): bad.append(id)
	ok(bad.is_empty(), "every weapon's card names the perk it evolves with at level 5%s" % ("" if bad.is_empty() else ": " + str(bad)))
	# the numbers under the words: 27 of the 52 level lines had no number at all and none an amount ("More damage.")
	var dig := RegEx.create_from_string("\\d")
	var lines := 0
	var numbered := 0
	for id in Content.WEAPON_IDS:
		for lv in range(1, 5):
			lines += 1
			if dig.search(World.level_delta(id, lv)) != null: numbered += 1
	ok(lines == 52 and numbered == lines and World.level_delta("bolt", 1) == "2 bolts · every 0.9→0.8s" and World.level_delta("bolt", 2).begins_with("Damage 9→11"),
		"every weapon level card says what changes in numbers: %d of %d (Rime Bolt Lv 2: \"%s\")" % [numbered, lines, World.level_delta("bolt", 1)])
	var held: String = w.weapons.keys()[0]
	var pk := String(Content.WEAPONS[held].pair)
	var tag := String(w.choice_text({"kind": "p", "id": pk}).tag)
	var other := ""
	for p2 in Content.PERK_IDS:
		if w.evolved_by(p2).is_empty():
			other = p2
			break
	var tag2 := String(w.choice_text({"kind": "p", "id": other}).tag)
	w.weapons[held].evo = true
	var tag3 := String(w.choice_text({"kind": "p", "id": pk}).tag)
	w.weapons[held].evo = false
	ok(tag.contains("evolves " + String(Content.WEAPONS[held].name)) and not tag2.contains("evolves") and not tag3.contains("evolves"),
		"a perk's card says which carried weapon it evolves, and only while that weapon is unevolved (%s | %s | %s)" % [tag, tag2, tag3])
	var sc := Screens.new()
	add_child(sc)
	sc.show_codex("menu")
	for t in sc.find_children("*", "TabContainer", true, false):        # the Codex builds a tab when it is shown
		(t as TabContainer).current_tab = Screens.CODEX_TABS.find("Arsenal")
	var txts := _texts(sc, "Label")
	var miss: Array = []
	for id in Save.weapon_pool():
		var want := "with %s." % String(Content.PERKS[String(Content.WEAPONS[id].pair)].name)
		if not txts.any(func(t): return String(t).contains("Evolves into %s at Lv 5 %s" % [Content.WEAPONS[id].evo, want])): miss.append(id)
	ok(miss.is_empty(), "the Codex's Arsenal lists each weapon's evolution and its perk%s" % ("" if miss.is_empty() else ": missing " + str(miss)))
	sc.queue_free()

## Colour roles (0.11.4 art-director pass): a status on a foe glows in its element's own swatch, in both palettes. The
## shaders used to type sRGB numbers in as constants, which Godot reads as linear: vec3(1, .15, .2) rendered #ff6c7b, so
## Bleed glowed pink while its damage numbers were red. status_cols is a source_color array set from Content.
func _same_cols(a, b: PackedColorArray) -> bool:
	if not (a is PackedColorArray) or (a as PackedColorArray).size() != b.size(): return false
	for i in b.size():
		if not (a as PackedColorArray)[i].is_equal_approx(b[i]): return false
	return true

## Every element hue comes from Content (EL_COL via el_col / status_cols / World.el): no script or shader outside
## content.gd may type an element's hex in again (the old palette's too), so a palette change or the colour-blind option
## reaches every status glow, damage number, particle and nova. The review found 16 such sites; colours that shared those
## hexes with another meaning are Content.BETTER / DANGER / LIFE.
func _colour_literal_tests() -> void:
	var hexes: Array = []
	for h in Content.EL_COL + ["ff8a3c", "7dff6b", "ff4a5e", "e6d24a", "7fe6ff"]:
		if not hexes.has(String(h).to_lower()): hexes.append(String(h).to_lower())
	var files: Array = []
	_collect_sources("res://scripts", files)
	_collect_sources("res://shaders", files)
	var hits: Array = []
	for p in files:
		if p == "res://scripts/data/content.gd": continue
		var txt := FileAccess.get_file_as_string(p).to_lower()
		for h in hexes:
			if txt.contains(h): hits.append("%s: %s" % [String(p).get_file(), h])
	ok(files.size() > 40 and hits.is_empty(), "no script or shader outside content.gd types an element colour in (%d files read)%s" % [files.size(), ("" if hits.is_empty() else ": " + str(hits.slice(0, 6)))])

func _collect_sources(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		if f.ends_with(".gd") or f.ends_with(".gdshader") or f.ends_with(".gdshaderinc"): out.append(dir.path_join(f))
	for sub in d.get_directories(): _collect_sources(dir.path_join(sub), out)

## Selecting an item keeps its rarity colour: the gold frame shows the selection. UIKit.tile used to turn a selected
## title gold, so a selected Legendary (or Magic, or Normal) item in the stash read as a Rare.
func _selected_rarity_tests(mn: Node) -> void:
	var list: Array = mn.screens._gear_list()
	var it: Dictionary = list[0].it if not list.is_empty() else {}
	ok(not it.is_empty() and int(it.rarity) == Content.Rarity.LEGENDARY, "the test stash lists its Legendary first, and it is the selected item")
	if it.is_empty(): return
	var want := Content.col(Content.RARITY_COL[Content.Rarity.LEGENDARY]).lightened(0.15)
	var got := Color(0, 0, 0, 0)
	for b in mn.screens.find_children("*", "Button", true, false):
		if not _live(b) or not b.has_meta("title_label"): continue
		var tl: Label = b.get_meta("title_label")
		if tl.text == Items.name_of(it): got = tl.get_theme_color("font_color")
	ok(got.is_equal_approx(want), "a selected Legendary's title stays Legendary orange #%s, not the gold of selection (got #%s)" % [want.to_html(false), got.to_html(false)])

## The colour-blind option is the first row of Options > Game (it was the sixth; a phone held sideways shows four rows),
## and it stays off by default: the default palette now separates the elements for red-green colour blindness.
func _colourblind_option_tests(mn: Node) -> void:
	var first := ""
	for h in mn.screens.find_children("*", "HBoxContainer", true, false):
		if not _live(h) or h.get_child_count() < 2 or not (h.get_child(0) is Label): continue
		if not (h.get_child(1) is Button or h.get_child(1) is HSlider): continue
		first = String((h.get_child(0) as Label).text)
		break
	ok(first == "Colour-blind palette & patterns", "the colour-blind option is the first row of Options > Game (first row: %s)" % first)
	ok(not bool(get_node("/root/Save").defaults().options.colorblind), "and it is off by default")

func _status_colour_tests(mn: Node) -> void:
	for p in ["res://shaders/3d/foe.gdshader", "res://shaders/swarm.gdshader"]:
		var kinds := {}
		for u in (load(p) as Shader).get_shader_uniform_list(): kinds[String(u.name)] = int(u.type)
		ok(kinds.get("status_cols", -1) == TYPE_PACKED_COLOR_ARRAY and not kinds.has("colorblind"),
			"%s takes its status colours as a source_color array (no typed-in constants, no palette switch of its own)" % p.get_file())
	var sv: Node = get_node("/root/Save")
	var v3: Node = mn.view3d
	ok(v3 != null and not v3.foe_mats.is_empty(), "a run in the 3D view has its foe materials")
	if v3 == null or v3.foe_mats.is_empty(): return
	var bad := 0
	for fm in v3.foe_mats:
		if not _same_cols(fm.get_shader_parameter("status_cols"), Content.status_cols(false)): bad += 1
	ok(bad == 0, "every foe material glows a status in Content.status_cols(): Bleed #%s, Burn #%s, Chill #%s, Shock #%s, Poison #%s (%d wrong)" % [
		Content.EL_COL[Content.El.PHYS], Content.EL_COL[Content.El.FIRE], Content.EL_COL[Content.El.COLD], Content.EL_COL[Content.El.LIGHT], Content.EL_COL[Content.El.CHAOS], bad])
	var cb0: bool = bool(sv.data.options.get("colorblind", false))
	sv.data.options.colorblind = true
	mn._on_act("options_changed", null)
	ok(_same_cols(mn.view3d.foe_mats[0].get_shader_parameter("status_cols"), Content.status_cols(true)), "the colour-blind option switches the foes to the Okabe-Ito status colours")
	sv.data.options.colorblind = cb0
	mn._on_act("options_changed", null)
	ok(_same_cols(mn.view3d.foe_mats[0].get_shader_parameter("status_cols"), Content.status_cols(false)), "and back")

func main_script() -> GDScript:
	return load("res://scripts/main.gd")

# ================================================================= bot-played runs
func run_bot(cfg: Dictionary, max_t: float, bot_seed: int) -> Dictionary:
	var w := _world(cfg)
	var bot := Bot.new(w, bot_seed)
	var dt := 1.0 / 60.0
	var frames := 0
	var us := 0
	var worst := 0
	var hp_low := 1.0
	var lvl_t := {}
	while not w.over and w.t < max_t:
		bot.think()
		var t0 := Time.get_ticks_usec()
		w.step(dt)
		var el := Time.get_ticks_usec() - t0
		us += el
		worst = maxi(worst, el)
		frames += 1
		hp_low = minf(hp_low, w.hp / w.max_hp)
		if not w.whisper_offer.is_empty():
			w.accept_bargain(Bot.bargain(w.whisper_offer, bot_seed))
		while w.pending > 0:
			var ch := w.make_choices()
			w.apply_choice(Bot.pick(ch, w))
			if not lvl_t.has(w.lvl): lvl_t[w.lvl] = int(w.t)
	var dps: float = w.metrics.dmg_dealt / maxf(1.0, w.t)
	var lv := w.lvl
	var ore := Camp.ore_for_run(w, w.won)               # the Camp's economy (0.11.0): what a run brings back
	var champs := w.champions_slain
	var scrap := 0
	for it in w.loot_run: scrap += int(Camp.salvage_yield(it).scrap)
	w.dispose()
	return {"mode": cfg.mode, "hero": Content.HEROES[int(cfg.hero)].name, "won": w.won, "over": w.over, "t": snappedf(w.t, 0.1), "lvl": lv,
		"kills": w.kills, "killer": w.killer, "hp_low": snappedf(hp_low, 0.01), "dps": int(dps), "reactions": w.metrics.reactions,
		"react_dropped": w.metrics.react_dropped, "react_by": w.metrics.react_by, "cascade_max": w.metrics.cascade_max,
		"texts_per_s": snappedf(float(w.metrics.texts) / maxf(1.0, w.t), 0.1), "peak_foes": w.metrics.peak_foes,
		"perfect": w.metrics.perfect, "events": w.metrics.events, "items": w.metrics.items, "dmg_taken": int(w.metrics.dmg_taken),
		"ms_avg": snappedf(us / 1000.0 / maxf(1, frames), 0.01), "ms_worst": snappedf(worst / 1000.0, 0.01),
		"lvl10_t": lvl_t.get(10, -1), "progress": snappedf(w.progress, 0.1), "gold": int(w.gold), "ore": ore, "champions": champs, "scrap": scrap,
		"light_avg": snappedf(float(w.metrics.get("light_sum", 0.0)) / maxf(1.0, w.t), 0.01), "dark_s": int(w.metrics.get("dark_s", 0.0)), "bargains": w.bargains}

func _sims() -> void:
	print("== sim (bot-played runs)")
	Save.data.nemesis = {}            # unit tests end runs in defeat, which raises a nemesis the bots would then meet
	run_bot({"mode": "campaign", "hero": 0, "seed": 1}, 20.0, 0)     # warm-up: first-use script paths cost ~15 ms once
	var rows: Array = []
	for h in 4:
		rows.append(run_bot({"mode": "campaign", "hero": h, "stage": 0, "seed": 100 + h, "weapons_pool": Content.WEAPON_IDS}, 620.0, h))
	if OS.get_environment("SIM_ONE") != "":                 # one run, for A/B checks
		for sd in OS.get_environment("SIM_ONE").split(","):
			var r1 := run_bot({"mode": "campaign", "hero": 0, "stage": 0, "seed": int(sd), "weapons_pool": Content.WEAPON_IDS}, 620.0, int(sd))
			print("  ONE seed=%s won=%s t=%s lvl=%d killer=%s hp_low=%s" % [sd, r1.won, r1.t, r1.lvl, r1.killer, r1.hp_low])
		return
	if OS.get_environment("SIM_QUICK") != "":
		rows.append(run_bot({"mode": "campaign", "hero": 0, "stage": 3, "seed": 78}, 660.0, 5))
		for r in rows:
			print("  %-8s %-11s won=%-5s t=%6s lvl=%2d kills=%5d dps=%5d foes=%3d hp_low=%s killer=%s gold=%d ore=%d champs=%d items=%s scrap=%d" % [r.mode, r.hero, r.won, r.t, r.lvl, r.kills, r.dps, r.peak_foes, r.hp_low, r.killer, r.gold, r.ore, r.champions, str(r.items), r.scrap])
		return
	rows.append(run_bot({"mode": "campaign", "hero": 1, "stage": 2, "seed": 77}, 620.0, 5))
	rows.append(run_bot({"mode": "campaign", "hero": 0, "stage": 4, "seed": 55}, 660.0, 7))      # Act V: rising tide, Tide Bishop
	var at := Atlas.generate(99)
	var node: Dictionary = at.nodes[0]
	rows.append(run_bot({"mode": "atlas", "hero": 2, "node": node, "seed": 55}, 620.0, 6))
	rows.append(run_bot({"mode": "rift", "hero": 3, "gr": 1, "seed": 31}, 320.0, 7))
	rows.append(run_bot({"mode": "rift", "hero": 3, "gr": 8, "seed": 32}, 320.0, 8))
	rows.append(run_bot({"mode": "rift", "hero": 1, "gr": 15, "seed": 33}, 320.0, 10))
	rows.append(run_bot({"mode": "rift", "hero": 2, "gr": 25, "seed": 34}, 320.0, 11))
	rows.append(run_bot({"mode": "pinnacle", "hero": 0, "seed": 13}, 300.0, 9))
	for r in rows:
		print("  %-8s %-11s won=%-5s t=%6s lvl=%2d kills=%4d dps=%5d react=%4d drop=%3d casc=%d txt/s=%5s foes=%3d ms=%5s/%6s hp_low=%s killer=%s light=%s dark=%ds pact=%s ev=%s" % [
			r.mode, r.hero, r.won, r.t, r.lvl, r.kills, r.dps, r.reactions, r.react_dropped, r.cascade_max, r.texts_per_s, r.peak_foes, r.ms_avg, r.ms_worst, r.hp_low, r.killer, r.light_avg, r.dark_s, r.bargains, r.events])
	report["sim"] = rows

# ================================================================= stress benchmark
func _bench() -> void:
	print("== bench (full swarm, per-system cost)")
	var w := _world({"mode": "rift", "hero": 3, "gr": 1, "seed": 5})
	var cc := CrowdCompute.new()
	if cc.init():
		w.crowd = cc
	report["crowd"] = "gpu" if w.crowd != null else "cpu (" + cc.last_error + ")"
	print("  crowd separation: ", report["crowd"])
	for id in ["bolt", "nova", "orbit"]:
		w.weapons[id] = {"lv": 5, "evo": true, "t": 0.0, "gems": []}
		w.wlocal[id] = Stats.new()
	w.weapons.storm.lv = 5
	w.weapons.storm.evo = true
	w.stats.set_source("bench", [["apply_fire", "add", 1.0], ["apply_cold", "add", 1.0], ["max_hp", "add", 1e6], ["regen", "add", 1e5]])
	w.hp = w.stats.value("max_hp", 100.0)
	while w.sw.n < Swarm.CAP - 40:
		w.spawn_foe(Content.E.GRUNT, w.pp + Vector2(randf_range(-600, 600), randf_range(-400, 400)), 0, 0, 50.0)
	var probes := {"grid": 0, "foes": 0, "weapons": 0, "projs": 0, "dots": 0, "react": 0, "total": 0}
	var dt := 1.0 / 60.0
	var frames := 240
	for f in frames:
		while w.sw.n < Swarm.CAP - 40:
			w.spawn_foe(Content.E.GRUNT, w.ring_point(), 0, 0, 50.0)
		var t0 := Time.get_ticks_usec()
		w.grid.build(w.sw)
		var t1 := Time.get_ticks_usec()
		w._step_foes(dt)
		var t2 := Time.get_ticks_usec()
		w._step_weapons(dt)
		var t3 := Time.get_ticks_usec()
		w._step_projs(dt)
		var t4 := Time.get_ticks_usec()
		w._step_dots(dt)
		var t5 := Time.get_ticks_usec()
		w._resolve_reactions()
		var t6 := Time.get_ticks_usec()
		w._step_feed(dt)
		w._reap()
		w.t += dt
		probes.grid += t1 - t0; probes.foes += t2 - t1; probes.weapons += t3 - t2; probes.projs += t4 - t3; probes.dots += t5 - t4; probes.react += t6 - t5
		probes.total += Time.get_ticks_usec() - t0
	var line := "  foes=%d " % w.sw.n
	var out := {}
	for k in probes:
		out[k] = snappedf(probes[k] / 1000.0 / frames, 0.01)
		line += "%s=%.2fms " % [k, out[k]]
	print(line)
	# the foe step's own parts, through the same Swarm calls World._step_foes makes
	var fp := {"timers": 0, "separation": 0, "move": 0, "move_no_terrain": 0}
	var shots: Array = []
	for f in frames:
		w.grid.build(w.sw)
		var a0 := Time.get_ticks_usec()
		w.sw.tick_timers(dt)
		var a1 := Time.get_ticks_usec()
		w.sw.cpu_separation(w.grid, f % 2, w.pp, w.view_r + 40.0)
		var a2 := Time.get_ticks_usec()
		shots.clear()
		w.sw.step_move(dt, w.pp, shots, 1.0, w.terrain)
		var a3 := Time.get_ticks_usec()
		shots.clear()
		w.sw.step_move(dt, w.pp, shots, 1.0, null)
		var a4 := Time.get_ticks_usec()
		fp.timers += a1 - a0; fp.separation += a2 - a1; fp.move += a3 - a2; fp.move_no_terrain += a4 - a3
	if OS.get_environment("BENCH_EXP") != "":
		var vr2 := (w.view_r + 40.0) * (w.view_r + 40.0)
		var inside := 0
		for i in w.sw.n:
			if w.sw.pos[i].distance_squared_to(w.pp) <= vr2: inside += 1
		var e0 := Time.get_ticks_usec()
		for f in 60:
			shots.clear(); w.sw.step_move(dt, w.pp, shots, 1.0, w.terrain)
		var e1 := Time.get_ticks_usec()
		w.terrain.props_on = false
		for f in 60:
			shots.clear(); w.sw.step_move(dt, w.pp, shots, 1.0, w.terrain)
		var e2 := Time.get_ticks_usec()
		w.terrain.props_on = true
		print("  EXP view_r=%.0f inside=%d/%d move+terrain=%.2fms cells_only=%.2fms" % [w.view_r, inside, w.sw.n, (e1 - e0) / 60000.0, (e2 - e1) / 60000.0])
	var fl := "  foe step:"
	for k in fp:
		out["foe_" + k] = snappedf(fp[k] / 1000.0 / frames, 0.01)
		fl += " %s=%.2fms" % [k, out["foe_" + k]]
	print(fl)
	report["bench"] = out
	ok(true, "bench ran")

## Art review 2: the value bands, the acts' colour scripts, the title stage, the tone curve and the act accents. The
## numbers in the messages come from frozen combat frames (scratchpad ev2/art2: probe_art.gd, meas_an.py).
func _look_art2_tests() -> void:
	print("== art review 2: clutter, acts, title, tone curve, accents")
	# clutter: the trees' gain is a warm bark (their map is blue, median linear B/R 2.06) at 3x the 0.05 floor
	var tg: Color = Models.ALBEDO_GAIN["tree"]
	var bark := Vector3(0.0086 * tg.r, 0.0116 * tg.g, 0.0176 * tg.b)          # the tree map's median, linear
	var bark_y := 0.2126 * bark.x + 0.7152 * bark.y + 0.0722 * bark.z
	ok(bark.z / bark.x <= 0.8 and bark_y >= 0.13 and Models.ALBEDO_GAIN["tree_dead"] is Color and float(Models.ALBEDO_GAIN["rock"]) >= 5.0
		and float(Models.ALBEDO_GAIN["wall"]) >= 10.0 and float(Models.ALBEDO_GAIN["bush"]) >= 2.0,
		"clutter off black: tree bark Y %.3f B/R %.2f, rock x%.1f, wall x%.1f, bush x%.1f (trees and rocks drew at L* 2-6, 81-93%% of them under L* 15)"
		% [bark_y, bark.z / bark.x, float(Models.ALBEDO_GAIN["rock"]), float(Models.ALBEDO_GAIN["wall"]), float(Models.ALBEDO_GAIN["bush"])])
	# Act II tints its rocks and bushes toward its ground; the trees keep their bark; the title puts the shared materials back
	Models.tint_props(1, WorldView3D.STAGE_LOOK[1].get("clutter", Color(1, 1, 1)))
	var rmat := Models.prop_mesh("rock", 1).surface_get_material(0) as BaseMaterial3D
	var tmat := Models.prop_mesh("tree", 1).surface_get_material(0) as BaseMaterial3D
	var tinted := rmat.albedo_color
	var tree_kept := tmat.albedo_color.is_equal_approx(Models.albedo_gain_color("tree"))
	Models.tint_props(-1, Color(1, 1, 1))
	ok(tinted.r > tinted.b * 1.5 and tree_kept and rmat.albedo_color.is_equal_approx(Models.albedo_gain_color("rock")),
		"Act II's rocks take its ground's hue (%s), the trees keep their bark, the title resets them" % str(tinted))
	var ms := MenuStage3D.new()
	add_child(ms)
	var pbr := 0
	var over := 0
	for c in ms.get_children():
		if c is MeshInstance3D and Models.has_pbr((c as MeshInstance3D).mesh):
			pbr += 1
			if (c as MeshInstance3D).material_override != null: over += 1
	ms.queue_free()
	ok(pbr >= 3 and over == 0, "the title's imported props keep their maps (%d, %d overridden): the prop shader drew them white x tint, lilac at L* 31 round an exile at L* 8" % [pbr, over])
	# PLAY's sub-line at the 18-unit italic, every exile x act x torment, inside the tile's narrowest inside: 380 units
	# (blk_w's floor, the Largest UI scale) less the tile's 18 + 18 insets
	var fi := UIKit.font("italic")
	var sub_w := 0.0
	var sub_worst := ""
	for hi in Content.HEROES.size():
		for cur in Content.STAGES.size():
			for tm in Content.TORMENT.size():
				for fr in [true, false]:
					if fr and tm > 0: continue                  # a fresh profile has no torment
					var s := Screens.play_sub(fr, hi, cur, tm)
					var sw := fi.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.MIN_TEXT).x
					if sw > sub_w: sub_w = sw; sub_worst = s
	ok(sub_w <= 380.0 - 36.0, "PLAY's sub-line fits its tile: the widest is %d of 344 units (\"%s\"; \"Continue Campaign · ...\" was cut to \"Tor...\" on an S22)" % [int(sub_w), sub_worst])
	var ms5 := MenuStage3D.new()
	add_child(ms5)
	var moon_sh := false
	for c in ms5.get_children():
		if c is DirectionalLight3D and (c as DirectionalLight3D).shadow_enabled: moon_sh = true
	ms5.queue_free()
	ok(not moon_sh, "title stage: the moon casts no shadow (its 100-unit reach ended before the exile, 300 away: at most 4/255 on 0.01% of the pixels, for 2 draw calls and 3.5-8% of the GPU time)")
	var ms4 := MenuStage3D.new()
	add_child(ms4)
	var bones_at := Vector3.ZERO
	for c in ms4.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh == Models.prop_mesh("bones"): bones_at = (c as MeshInstance3D).position
	var hz := MenuStage3D.HERO_AT.y
	ok(ms4.spot != null and is_equal_approx(ms4.spot.light_energy, MenuStage3D.SPOT_E) and not ms4.spot.shadow_enabled and bones_at.z < hz,
		"title stage: a stage spot on the exile (they drew at L* 7-8 on a floor at 13-16), the bones behind them (z %.0f < %.0f; in front they hid 14-15%%)" % [bones_at.z, hz])
	ms4.queue_free()
	# a switch on Heroes loads the exile on a thread; the stage leaving before it lands (the app closing, a test's main
	# freed) collects it, as the run's view does: an uncollected request left the loader's token alive at exit (1 leak)
	var ms6 := MenuStage3D.new()
	add_child(ms6)
	ms6.show_stage(0)
	ms6.show_stage(1)
	var hp := Models.find_asset("heroes", String(Content.HEROES[1].id))
	var asked: bool = ms6._loading.has(hp)
	ms6.free()
	var held := ResourceLoader.load_threaded_get_status(hp) if hp != "" else -1
	ok(hp != "" and asked and held == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
		"title stage: an exile still loading when the stage goes is collected (asked %s, the loader's status after %d; 0 = nothing held)" % [asked, held])
	var lk: Array = WorldView3D.STAGE_LOOK
	var c4: Color = lk[3].get("clutter", Color(1, 1, 1))
	ok(float(lk[3].get("rim_k", WorldView3D.RIM_FOE)) >= 0.85,
		"Act IV's foes carry a 0.9 rim: with the clutter tint alone its rocks and bushes still stood out 0.86-1.10x as much as its foes (target 0.8)")
	ok(c4.b > c4.r * 4.0 and c4.b > c4.g * 2.0, "Act IV's rocks and bushes take its blue ground's hue (%s): they stood out 1.16-1.51x as much as its foes" % str(c4))
	var sky0: Color = lk[0].sky
	var sun4: Color = lk[4].sun
	var sun_y := 0.2126 * sun4.r + 0.7152 * sun4.g + 0.0722 * sun4.b
	ok(sky0.b / sky0.r <= 1.4 and sun4.r >= sun4.b * 1.5 and absf(sun_y - 0.748) < 0.03,
		"Act I's sky B/R %.2f (at 1.85 its blue pixels rose to 50%%); Act V's sun candle-warm at the old luma %.3f (Act V drew Act I's colours)" % [sky0.b / sky0.r, sun_y])
	ok(float(lk[1].get("sat", WorldView3D.SAT)) < WorldView3D.SAT and float(lk[3].get("sat", WorldView3D.SAT)) < WorldView3D.SAT and float(lk[0].get("sat", WorldView3D.SAT)) == WorldView3D.SAT
		and float(lk[4].get("rim_k", WorldView3D.RIM_FOE)) <= 0.35 and float(lk[0].get("rim_k", WorldView3D.RIM_FOE)) >= 0.6,
		"saturation below the default in Acts II and IV (C* 45; 76%% blue), Act V's foe rim 0.35 (its foes drew 15 L* above the hero)")
	var w5 := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 64})
	var v5 := WorldView3D.new()
	add_child(v5)
	v5.bind(w5)
	ok(is_equal_approx(float(v5.foe_mats[0].get_shader_parameter("rim_k")), 0.35) and v5.sun.light_color.is_equal_approx(sun4)
		and is_equal_approx(v5.env.adjustment_saturation, WorldView3D.SAT), "Act V binds its foe rim, its sun and the default saturation")
	v5.queue_free()
	var tc := WorldView3D.tone_curve()
	var mono := true
	var prev := -1.0
	for i in 101:
		var y := tc.gradient.sample(i / 100.0).r
		mono = mono and y >= prev
		prev = y
	var vc := WorldView3D.new()
	add_child(vc)
	var on := vc.env.adjustment_color_correction != null
	vc.queue_free()
	ok(on and mono and absf(tc.gradient.sample(0.05).r - 0.05) < 0.005 and tc.gradient.sample(0.12).r < 0.115 and tc.gradient.sample(0.46).r > 0.5,
		"the tone curve: toe kept, low mids pressed, upper mids opened (Act I's p5-p95 span had fallen 17%%, 85%% of the frame in the mid band)")
	var lab := func(c: Color) -> Vector3:
		var l := c.srgb_to_linear()
		var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 216.0 / 24389.0 else (24389.0 / 27.0 * t + 16.0) / 116.0
		var fx: float = f.call((0.4124 * l.r + 0.3576 * l.g + 0.1805 * l.b) / 0.95047)
		var fy: float = f.call(0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b)
		var fz: float = f.call((0.0193 * l.r + 0.1192 * l.g + 0.9505 * l.b) / 1.08883)
		return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))
	var d76 := func(a: Color, b: Color) -> float: return (lab.call(a) - lab.call(b)).length()
	var acc4 := Content.col(String(Content.STAGES[3].acc))
	var acc5 := Content.col(String(Content.STAGES[4].acc))
	var dg: float = d76.call(acc4, Color("6be8ff"))
	var dc: float = d76.call(acc4, Content.col(Content.EL_COL[2]))
	var dgold: float = d76.call(acc5, UIKit.GOLD)
	var dbig: float = d76.call(acc5, Color("ffd84a"))
	ok(dg >= 40.0 and dc >= 40.0 and dgold >= 20.0 and dbig >= 20.0,
		"act accents off the loot: Act IV vs the XP gem %.0f and Cold %.0f (were 8 and 12), Act V vs GOLD %.0f and the big gem %.0f (were 10 and 23)" % [dg, dc, dgold, dbig])
	# (art review 2 guards end)

func _look_vfx_tests() -> void:
	print("== 0.11.5 look: enemy shots, effect colours, telegraphs, hit squash, pooled shots")
	var w := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 65})
	w.stats.set_source("t", [["max_hp", "add", 1e6]]); w.hp = 1e6
	var v := WorldView3D.new()
	add_child(v)
	v.bind(w)
	var fx := v.fx
	var em := fx.esh_mm.material_override as ShaderMaterial
	ok(em.shader.code.contains("depth_test_disabled") and em.shader.code.contains("blend_mix") and em.render_priority >= 100,
		"enemy shots: their own alpha layer, never depth-tested, drawn after the other effects (they hid in the additive glow)")
	w.spawn_eshot(w.pp + Vector2(120, 0), Vector2(-170, 0), 5.0)
	fx._projectiles(0)
	ok(fx.esh_mm.multimesh.visible_instance_count == w.eshots.size() and w.eshots.size() > 0, "every enemy shot drawn in the shot layer (%d)" % w.eshots.size())
	var lin := true
	for m in [fx.glow_mm.material_override, fx.bolt_mat, fx.gem_mm.material_override, fx.pick_mm["disc"].material_override, fx.beam_mm.material_override]:
		lin = lin and (m as ShaderMaterial).shader.code.contains("lin(COLOR.rgb)")
	ok(lin and FX3D.GEM_EM <= 1.0 and FX3D.GEM_BIG != Color("ffd84a"),
		"effect shaders linearise their sRGB instance colours; crystals at emission %.1f; the big crystal is not the coin's colour" % FX3D.GEM_EM)
	w.teles.clear()
	w.add_tele(0, w.pp + Vector2(80, 0), 60.0, 1.0, 0.0, 10.0, true, false, -1, Color(1, 0.25, 0.3, 0.55), "a slam")
	var zl := w.add_tele(2, w.pp + Vector2(-200, 0), 0.0, 1.0, 0.0, 10.0, true, false, -1, Color(1, 0.3, 0.25, 0.5), "a dash-cleave")
	zl.dir = Vector2.RIGHT; zl.length = 200.0; zl.width = 60.0
	fx._decals()
	var top := 0
	var under := 0
	var dark := 0
	for d in fx.decals:
		if not d.visible: continue
		if d.material_override == fx.decal_dark_mat: dark += 1
		elif d.material_override == fx.decal_top_mat: top += 1
		elif d.material_override == fx.decal_mat: under += 1
	ok(top == 3 and dark == 1 and under >= 1 and fx.decals[2].material_override == fx.decal_top_mat and fx.decals[1].material_override == fx.decal_dark_mat and fx.decals[0].material_override == fx.decal_mat
		and (fx.decal_top_mat.shader.code.contains("depth_test_disabled")) and not fx.decal_mat.shader.code.contains("depth_test_disabled"),
		"hostile telegraphs and the hero's ring drawn over the bodies standing in them (%d), its dark outline (%d, subtracting) just before it, the hero's pool under them (%d)" % [top, dark, under])
	ok(fx.decal_top_mat.shader.code.contains("stencil_mode read, compare_not_equal, %d;" % HeroRig.XRAY_REF),
		"the top layer skips the hero (stencil %d): a slam on the hero repainted 84-97%% of its pixels" % HeroRig.XRAY_REF)
	ok(fx.decal_top_mat.render_priority > 0 and fx.decal_top_mat.render_priority < (fx.esh_mm.material_override as ShaderMaterial).render_priority,
		"the top layer draws after the hero's x-ray pass (its stencil) and under the enemy shots (priority %d)" % fx.decal_top_mat.render_priority)
	ok(fx.decal_dark_mat.render_priority > FX3D.EDGE_PRIORITY and fx.decal_dark_mat.render_priority < fx.decal_top_mat.render_priority,
		"F5 (0.13 final review): the ring's dark outline has its own priority (%d), after Berserk's edge (%d) and before the ring (%d), not by instance order alone" % [fx.decal_dark_mat.render_priority,
		FX3D.EDGE_PRIORITY, fx.decal_top_mat.render_priority])
	var fsh: String = (load("res://shaders/3d/foe.gdshader") as Shader).code
	var vat_at := fsh.find("if (has_vat) {")
	var proc_at := fsh.find("} else if (INSTANCE_CUSTOM.z < 6.5)")
	var sq := fsh.find("VERTEX.xz *= 1.0 + hf")
	ok(vat_at >= 0 and sq > vat_at and sq < proc_at and fsh.contains("fl * fl * 0.15;"), "animated foes squash on a hit; the hit pop eases in squares")
	var shown := 0
	w.inv_t = 0.5
	w.roll_t = 0.0
	for k in 12:
		v.time = k * 0.01
		v._hero(0.0)
		if v.hero.visible: shown += 1
	w.inv_t = 0.0
	ok(shown == 12, "the hero stays drawn through its i-frames (%d of 12 samples; it vanished 40 ms in every 120 ms)" % shown)
	var p0 := w._new_proj()
	p0.prev = Vector2(5, 5)
	w._pool.append(p0)
	var p1 := w._new_proj()
	ok(p1 == p0 and p1.prev == Vector2.INF, "a pooled shot starts with no previous position (it was drawn from its last life's)")
	v.w = null
	v.queue_free()

# ================================================================= 0.12.1: fit for the closed test
## docs/superpowers/specs/2026-12-09-closed-test-fixes-design.md. Standing on liquids: a body on a frozen cell (ice over
## water, an obsidian crust over lava) stands on its surface, not on the bed under it (it vanished under the ice, drawn
## 95% opaque); unfrozen shallows keep their wading height. Ground decals and zones never lie below a liquid's surface.
## Task 5: Berserk starts on an execution with a full meter (the meter waits, READY); the coach teaches executions, Fury
## and Lockdowns at their moment; How to play has the rows.
func _fury_execution_tests() -> void:
	print("== closed test: Fury by execution, and teaching it")
	var wf := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 511}, 200.0)
	_fury_kill(wf, 150)
	ok(wf.fury >= 100.0 - 1e-4 and wf.fury_ready() and not wf.berserk(), "150 chained kills leave Fury full, READY and no Berserk (%.5f)" % wf.fury)
	var xf := _fury_elite(wf, wf.pp + Vector2(40, 0), 0.1, 0)
	wf.sw.set_flags(xf, wf.sw.flags[xf] | Swarm.F_STAGGER)
	wf.execute(xf)
	wf._reap()
	ok(wf.berserk() and wf.fury == 0.0 and not wf.fury_ready(), "an execution then starts Berserk and sets Fury to 0")
	wf.end_run(false, true)
	var wn := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 512}, 200.0)
	ok(wf.fury == 0.0 and wn.fury == 0.0 and not wn.fury_ready(), "end_run, then a new run starts at Fury 0")
	ok(not ("fury_rest" in wf), "no FURY_REST variable is left")
	for id in ["execute", "fury", "lockdown"]:
		ok(Coach.STEPS.has(id) and Coach.ORDER.has(id) and Coach.CONTEXT.has(id) and String(Coach.STEPS[id].touch) != "" and String(Coach.STEPS[id].keys) != "",
			"Coach step %s exists, is in ORDER and CONTEXT, and has words for touch and keys" % id)
	var titles: Array = CampPages.HOW_TO.map(func(e): return e[0])
	var ia := titles.find("Survive")
	ok(titles.find("Executions and Fury") == ia + 1 and titles.find("Lockdowns") == ia + 2, "How to play: Executions and Fury, then Lockdowns, follow Survive")
	# the steps, at their moments
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	var d: Dictionary = Save.data
	var w := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 513})
	w.weapons.clear()
	var c := Coach.new()
	c.bind(w, null)
	for k in Coach.ORDER: if not ["execute", "fury", "lockdown"].has(k): Coach.mark(d, k)
	c.gap = 0.0
	c.tick(0.1)
	ok(c.active == "", "no staggered elite, no READY meter, no Lockdown: nothing is taught")
	var xe := _fury_elite(w, w.pp + Vector2(10000, 0), 0.1, 0)
	w.sw.set_flags(xe, w.sw.flags[xe] | Swarm.F_STAGGER)
	c.tick(0.1)
	ok(c.active == "", "a staggered elite far off screen does not teach it")
	w.sw.pos[xe] = w.pp + Vector2(120, 0)
	c.tick(0.1)
	ok(c.active == "execute" and Coach.prompt("execute", true).contains("execute"), "a staggered elite on screen teaches the execution (%s)" % c.active)
	w.execute(xe)
	w._reap()
	c.tick(0.1)
	ok(c.active == "" and (d.tutorial.done as Array).has("execute"), "executing it finishes the step; it is not taught again")
	w._add_fury(100.0)
	c.gap = 0.0
	c.tick(0.1)
	ok(c.active == "fury" and w.fury_ready(), "the meter first reading READY teaches Fury (%s)" % c.active)
	_go_berserk_exec(w)
	c.tick(0.1)
	ok(c.active == "" and (d.tutorial.done as Array).has("fury"), "going Berserk finishes it")
	c.gap = 0.0
	c.tick(0.1)
	var none_yet := c.active == ""
	w.lockdown.start(w)
	c.gap = 0.0
	c.tick(0.1)
	ok(none_yet and c.active == "lockdown", "the first Lockdown starting teaches Lockdowns (%s)" % c.active)
	c.unbind()
	c.free()
	Save.data = keep

func _go_berserk_exec(w: World) -> void:
	var xi := _fury_elite(w, w.pp + Vector2(40, 0), 0.1, 0)
	w.sw.set_flags(xi, w.sw.flags[xi] | Swarm.F_STAGGER)
	w.execute(xi)
	w._reap()

func _meta_pull_tests() -> void:
	print("== closed test: the meta pull lasts")
	var keep: Dictionary = Save.data.duplicate(true)
	Save.data.options.sound = false                       # a win starts the real MusicDirector's stinger; one playing at exit is counted as leaked
	# hoard Echoes are capped per run (6); the Daily first clear's +3 comes after
	var w := _world({"mode": "rift", "hero": 0, "gr": 1, "seed": 71})
	ok(World.HOARD_ECHO_MAX == 6, "a run banks at most 6 hoard Echoes")
	for k in 3:
		w.hoard = 3000.0
		w.hoard_mult = 1.0
		w.bank_hoard(w.pp, false)
	ok(w.hoard_echoes == 6, "banking hoards worth 30 Echoes yields 6 (%d)" % w.hoard_echoes)
	var w2 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 72, "daily": true})
	w2.daily_date = "20261201"
	Save.data.daily = {"best": {}, "claimed": ""}
	for k in 3:
		w2.hoard = 3000.0
		w2.hoard_mult = 1.0
		w2.bank_hoard(w2.pp, false)
	w2.end_run(true)
	ok(w2.hoard_echoes == 9, "with the Daily first clear the run yields 9 (%d)" % w2.hoard_echoes)
	# stats from a run
	Save.data = Save.defaults()
	Save.data.options.sound = false
	ok(int(Save.data.stats.lockdowns) == 0 and int(Save.data.stats.executions) == 0, "a fresh profile reads 0 Lockdowns and 0 executions")
	var w3 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 73})
	w3.lockdown.cleared = 2
	w3.metrics.executions = 4
	w3.end_run(false)
	ok(int(Save.data.stats.lockdowns) == 2 and int(Save.data.stats.executions) == 4, "end_run adds the run's cleared Lockdowns and executions (%s)" % str(Save.data.stats))
	Save.data = Save.defaults()
	Save.data.options.sound = false
	Save.data.stats.lockdowns = 1
	var wu: Dictionary = {}
	for u in Content.UNLOCKS: wu[u.w] = u
	ok(Save.unlock_progress(wu.wisp) == [1, 1], "one cleared Lockdown fills the wisp goal")
	ok(Save.unlock_progress(wu.arc) == [0, 10] and Save.unlock_progress(wu.aura) == [1, 5], "arc needs 10 executions, aura 5 Lockdowns")
	# an old profile: the new stats default to 0, unlocked weapons stay
	Save.data = Save.defaults()
	Save._merge(Save.data, {"stats": {"runs": 9, "kills": 9000}, "unlocked": ["wisp", "arc", "aura"]})
	ok(int(Save.data.stats.lockdowns) == 0 and int(Save.data.stats.executions) == 0 and int(Save.data.stats.runs) == 9, "an old profile reads the new stats as 0")
	ok(Save.weapon_pool().has("wisp") and Save.weapon_pool().has("arc") and Save.weapon_pool().has("aura") and not Save.check_unlocks().has("wisp"), "wisp, arc and aura stay unlocked")
	Save.check_unlocks()
	ok(Save.data.unlocked.has("wisp") and Save.data.unlocked.has("arc") and Save.data.unlocked.has("aura"), "and a check never takes them back")
	Save.data = keep

## Options > About: the three sections, what each must name, the compiled licence text matching the files it came from,
## and the page on the real Options screen (a button, a scrolling body, nothing under the text floor).
func _about_tests() -> void:
	print("== closed test: the About page")
	var secs: Array = About.sections()
	ok(secs.map(func(x): return x[0]) == ["Privacy", "Licences", "AI-made assets"], "About has Privacy, Licences and AI-made assets, in that order (%s)" % str(secs.map(func(x): return x[0])))
	var by := {}
	for x in secs: by[x[0]] = String(x[1])
	var lic: String = by.get("Licences", "")
	var ai: String = by.get("AI-made assets", "")
	var pv: String = by.get("Privacy", "")
	ok(lic.contains("Godot Engine") and lic.contains("MIT") and lic.contains("SIL Open Font License") and lic.contains("Permission is hereby granted"), "Licences hold Godot Engine's MIT text and the SIL Open Font License")
	for fam in ["Alegreya Sans", "Cinzel", "Cinzel Decorative", "EB Garamond", "Marcellus SC"]:
		ok(lic.contains(fam), "Licences name the font family " + fam)
	ok(lic.contains("CC0") and lic.contains("ambientCG") and lic.contains("Poly Haven") and lic.contains("KayKit") and lic.contains("Quaternius"), "Licences credit the CC0 textures and model packs")
	ok(lic.contains(Engine.get_copyright_info()[0].name) and lic.split("\n").size() > 100, "Licences carry the engine's copyright list (%d lines)" % lic.split("\n").size())
	for w in ["Meshy", "Hunyuan3D", "ElevenLabs", "fal"]:
		ok(ai.contains(w), "AI-made assets name " + w)
	ok(ai.contains("61 spoken lines") and ai.contains("Hunyuan3D 3.1"), "AI-made assets give the voice-line count and the Hunyuan3D version")
	ok(pv.contains("no data") and pv.contains("no network") and pv.contains("play log") and pv.contains("Copy report") and pv.contains("clipboard") and pv.contains("no ads") and pv.contains("no accounts"),
		"Privacy says: no data, no network, no ads, no accounts, the play log stays on the phone, Copy report only writes the clipboard")
	var priv_md := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../docs/PRIVACY.md"))
	ok(priv_md.contains("play log") and priv_md.contains("also in the game"), "docs/PRIVACY.md mentions the play log and that the same text is in the game")
	var mail := RegEx.new()
	mail.compile("[\\w.+-]+@[\\w.-]+")
	ok(mail.search(pv) == null and mail.search(ai) == null, "no email address in the Privacy and AI-made assets texts (third-party notices keep theirs)")
	# every licence the engine's component list uses has its full text on the page, under its own heading
	var info := Engine.get_license_info()
	var used := About.godot_licence_names()
	var missing: Array = []
	for n in used:
		var body := About.unwrap(String(info.get(n, "")))
		if body == "" or not lic.contains("Licence text: %s\n\n%s" % [n, body]): missing.append(n)
	ok(used.size() > 10 and missing.is_empty(), "the page has the full text of all %d licences the components use (missing %s)" % [used.size(), str(missing)])
	ok(lic.contains("Licence text: Apache-2.0") and lic.contains("Licence text: Zlib") and lic.contains("Licence text: FTL"), "the licence headings include Apache-2.0, Zlib and FTL")
	# the compiled OFL text and each notice are what fonts/LICENSE-<font>.txt say
	var ofl := _squash(About.unwrap(About.OFL))
	var files := {"Alegreya Sans": "alegreya-sans", "Cinzel": "cinzel", "Cinzel Decorative": "cinzel-decorative", "EB Garamond": "eb-garamond", "Marcellus SC": "marcellus-sc"}
	for f in About.FONTS:
		var txt := FileAccess.get_file_as_string("res://fonts/LICENSE-%s.txt" % files[f[0]])
		var norm := _squash(txt)
		ok(files.has(f[0]) and txt != "" and txt.split("\n")[0] == String(f[1]) and lic.contains(String(f[1])), "the notice for %s is exactly its LICENSE file's first line, and the page carries it" % f[0])
		ok(norm.contains(ofl), "the SIL OFL text matches fonts/LICENSE-%s.txt" % files[f[0]])
	var lic_files := Array(DirAccess.get_files_at("res://fonts")).filter(func(n): return n.begins_with("LICENSE-"))
	ok(lic_files.size() == About.FONTS.size(), "every fonts/LICENSE-*.txt has its family in About (%d files, %d families)" % [lic_files.size(), About.FONTS.size()])
	# the screen
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	mn.screens.show_options("menu")
	ok(_btn(mn.screens, "About") != null, "Options has an About button")
	ok(_press(mn.screens, "About"), "pressing About opens the page")
	for k in 3: await get_tree().process_frame
	var heads := _texts(mn.screens, "Label")
	ok(heads.has("PRIVACY") and heads.has("LICENCES") and heads.has("AI-MADE ASSETS"), "the About page shows its three sections")
	var low := 0
	for l in mn.screens.find_children("*", "Label", true, false):
		if (l as Label).get_theme_font_size("font_size") < 11.5: low += 1
	ok(low == 0, "no About label is under the 11.5 sp floor (%d)" % low)
	var sc: ScrollContainer = mn.screens.find_children("*", "ScrollContainer", true, false)[0]
	ok(sc.get_v_scroll_bar().max_value > sc.size.y + 200.0, "the About page scrolls (content %.0f in a %.0f view)" % [sc.get_v_scroll_bar().max_value, sc.size.y])
	ok(_press(mn.screens, "Back") and (await _about_back_to_options(mn)), "Back from About returns to Options")
	mn.queue_free()
	sv.data = keep

## all runs of whitespace as one space (a licence file's hard line breaks against the page's unwrapped text)
func _squash(t: String) -> String:
	var r := RegEx.new()
	r.compile("\\s+")
	return r.sub(t, " ", true).strip_edges()

func _about_back_to_options(mn: Node) -> bool:
	await get_tree().process_frame
	return _texts(mn.screens, "Label").has("OPTIONS")

## 0.12.1 final review: the play log survives load and import, flush never loses the good copy, a Daily logs as "daily".
func _final_fix_tests() -> void:
	print("== closed test: final review fixes")
	var keep_path: String = Save.path
	var keep_data: Dictionary = Save.data
	var base := "user://test_final_profile.json"
	var abs_base := ProjectSettings.globalize_path(base)
	for sfx in ["", ".bak", ".tmp", "_before_paste.json"]: DirAccess.remove_absolute(abs_base.get_basename() + (sfx if sfx.begins_with("_") else ".json" + sfx))
	Save.path = base
	Save.data = Save.defaults()
	Save.data.playlog = {"days": ["2026-12-09"], "minutes": 12.5, "runs": {"campaign A1 T0": [3, 2], "daily A4 T0": [1, 0]}, "deaths": {"brute": 1}}
	Save.flush()
	Save.data = Save.defaults()
	Save.load_profile()
	var pl: Dictionary = Save.data.playlog
	ok(str(pl.runs.get("campaign A1 T0", [])) == "[3.0, 2.0]" and pl.runs.size() == 2, "a loaded profile keeps its play log runs (%s)" % str(pl.runs))
	ok(int(pl.deaths.get("brute", 0)) == 1, "a loaded profile keeps its deaths (%s)" % str(pl.deaths))
	ok(pl.days == ["2026-12-09"] and absf(float(pl.minutes) - 12.5) < 0.001, "a loaded profile keeps its days and minutes")
	ok(Diag.report_text().contains("campaign A1 T0: runs 3, wins 2"), "the report shows the loaded runs")
	var text := Save.export_text()
	Save.data = Save.defaults()
	ok(Save.import_text(text) == "", "an exported save imports")
	pl = Save.data.playlog
	ok(str(pl.runs.get("daily A4 T0", [])) == "[1.0, 0.0]" and int(pl.deaths.get("brute", 0)) == 1 and pl.days.size() == 1 and absf(float(pl.minutes) - 12.5) < 0.001, "an imported profile keeps its whole play log (%s)" % str(pl))
	# a profile with no playlog keeps the defaults; a damaged one cannot break the report
	var f := FileAccess.open(base, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "gold": 5}))
	f.close()
	Save.load_profile()
	ok(Save.data.playlog.runs.is_empty() and Save.data.playlog.days.is_empty(), "a profile with no play log gets the defaults")
	for bad in ["oops", {"days": "x", "minutes": "y", "runs": [1], "deaths": 3}, {"days": [], "minutes": 1.0, "runs": {"a": "z", "b": [2, 1]}, "deaths": {"c": "q", "d": 2}}]:
		f = FileAccess.open(base, FileAccess.WRITE)
		f.store_string(JSON.stringify({"version": 2, "playlog": bad}))
		f.close()
		Save.load_profile()
		var rep := Diag.report_text()
		ok(rep.contains("-- play log --") and typeof(Save.data.playlog.runs) == TYPE_DICTIONARY, "a damaged play log (%s) loads and the report still builds" % str(bad).left(30))
	ok(Save.data.playlog.runs.has("b") and not Save.data.playlog.runs.has("a") and Save.data.playlog.deaths.has("d") and not Save.data.playlog.deaths.has("c"), "a damaged play log keeps its good rows only")
	# flush: a failed write rotates nothing
	for sfx in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(abs_base + sfx)
	Save.data = Save.defaults()
	Save.data.gold = 111
	Save.flush()
	Save.data.gold = 222
	Save.flush()
	DirAccess.make_dir_absolute(abs_base + ".tmp")           # the temp file cannot be opened (a folder with a file in it stays)
	FileAccess.open(abs_base + ".tmp/keep", FileAccess.WRITE).close()
	Save.data.gold = 333
	Save.flush()
	Save.flush()
	ok(int(JSON.parse_string(FileAccess.get_file_as_string(base)).gold) == 222, "a failed write leaves the profile untouched")
	ok(int(JSON.parse_string(FileAccess.get_file_as_string(base + ".bak")).gold) == 111, "repeated failed writes leave the backup untouched")
	ok(Save._dirty, "a failed write stays dirty so it is tried again")
	ok(not Save._write_tmp(abs_base + ".tmp", "{}"), "_write_tmp reports a path it cannot open")
	DirAccess.remove_absolute(abs_base + ".tmp/keep")
	DirAccess.remove_absolute(abs_base + ".tmp")
	# flush after a load that fell back to the backup keeps the good backup
	f = FileAccess.open(base, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	Save.load_profile()
	ok(int(Save.data.gold) == 111, "the corrupt main loads the backup")
	Save.data.gold = 444
	Save.flush()
	ok(int(JSON.parse_string(FileAccess.get_file_as_string(base + ".bak")).gold) == 111, "the first flush after a fallback keeps the good backup")
	ok(int(JSON.parse_string(FileAccess.get_file_as_string(base)).gold) == 444, "and writes the new main")
	Save.data.gold = 555
	Save.flush()
	ok(int(JSON.parse_string(FileAccess.get_file_as_string(base + ".bak")).gold) == 444, "the next flush rotates normally again")
	# a missing main: a complete .tmp is newest, then the .bak, then the defaults
	DirAccess.remove_absolute(abs_base)
	f = FileAccess.open(base + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "gold": 777}))
	f.close()
	Save.load_profile()
	ok(int(Save.data.gold) == 777, "a missing main loads a complete .tmp (%s)" % str(Save.data.gold))
	DirAccess.remove_absolute(abs_base + ".tmp")
	Save.load_profile()
	ok(int(Save.data.gold) == 444, "a missing main and no .tmp load the backup (%s)" % str(Save.data.gold))
	f = FileAccess.open(base + ".tmp", FileAccess.WRITE)
	f.store_string("{ \"version\": 2, \"go")
	f.close()
	Save.load_profile()
	ok(int(Save.data.gold) == 444, "a truncated .tmp is skipped for the backup")
	for sfx in [".tmp", ".bak"]: DirAccess.remove_absolute(abs_base + sfx)
	Save.load_profile()
	ok(int(Save.data.gold) == 0, "nothing at all loads the defaults")
	for sfx in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(abs_base + sfx)
	DirAccess.remove_absolute(abs_base.get_basename() + "_before_paste.json")
	Save.path = keep_path
	# a Daily Rift logs under its own key
	Save.data = Save.defaults()
	Save.data.options.sound = false
	var wd := _world(Daily.config(5))
	wd.t = 30.0
	wd.end_run(true)
	var wc := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 91})
	wc.end_run(false, true)
	var key := "daily A%d T0" % (wd.stage + 1)
	ok(wd.daily and Save.data.playlog.runs.get(key, []) == [1, 1], "a Daily run is logged as '%s' (%s)" % [key, str(Save.data.playlog.runs)])
	ok(Save.data.playlog.runs.get("campaign A1 T0", []) == [1, 0] and Save.data.playlog.runs.size() == 2, "a campaign run keeps its own key")
	# a capped bank says why it pays nothing
	var wb := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 92})
	var banners := []
	wb.banner.connect(func(a, b, _c): banners.append(a + " | " + b))
	wb.hoard = 3000.0
	wb.hoard_mult = 4.0
	wb.bank_hoard(wb.pp, false)
	wb.hoard = 3000.0
	wb.hoard_mult = 4.0
	wb.bank_hoard(wb.pp, false)
	ok(banners.size() == 2 and not banners[0].contains("cap") and banners[1].contains("+0 Echoes (cap reached)"), "the capped bank banner says why (%s)" % str(banners))
	Save.data = keep_data

func _closed_test_tests() -> void:
	_save_backup_and_playlog_tests()
	_final_fix_tests()
	await _about_tests()
	await _hud_cleanup_tests()
	await _low_life_tests()
	_fury_execution_tests()
	_role_life_tests()
	_meta_pull_tests()
	print("== closed test: standing on liquids")
	var w := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 4207})
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	w.weapons.clear()
	var T := w.terrain
	# Act V's nearest DEEP, SHALLOW and LAND cells to the start (cell_type), their ground at the cell centre
	var found := {}
	var best_d := {}
	for cy in range(-60, 61):
		for cx in range(-60, 61):
			var t := T.cell_type(cx, cy)
			var d := cx * cx + cy * cy
			if t == Terrain.CLIFF or d >= int(best_d.get(t, 1 << 30)): continue
			var p := (Vector2(cx, cy) + Vector2(0.5, 0.5)) * Terrain.CELL
			if t == Terrain.DEEP and T.height(p) >= T.level: continue
			if t == Terrain.LAND and T.height(p) <= T.level + 1.0: continue
			best_d[t] = d
			found[t] = p
	ok(found.has(Terrain.DEEP) and found.has(Terrain.SHALLOW) and found.has(Terrain.LAND) and T.liquid == "water",
		"Act V has deep water, shallows and dry land near the start (%s)" % str(found))
	if found.size() < 3: return
	var deep: Vector2 = found[Terrain.DEEP]
	var shallow: Vector2 = found[Terrain.SHALLOW]
	var dry: Vector2 = found[Terrain.LAND]
	var v := WorldView3D.new()
	add_child(v)
	v.bind(w)
	v._process(1.0 / 60.0)                          # composes the height window around the hero
	var bed := v.ground_y(deep)
	ok(bed < T.level - 1.0, "the deep cell's bed lies under the surface (%.1f, surface %.1f)" % [bed, T.level])
	T.freeze(deep, 40.0, 30.0)
	ok(T.is_frozen(deep) and absf(v.stand_y(deep) - T.level) < 0.001, "stand_y on a frozen deep cell is the surface (%.2f, level %.2f)" % [v.stand_y(deep), T.level])
	T.frozen.erase(T.cell_of(deep))
	ok(not T.is_frozen(deep) and absf(v.stand_y(deep) - bed) < 0.001, "and the bed the moment that cell thaws (frozen.erase): %.2f" % v.stand_y(deep))
	ok(absf(v.stand_y(dry) - v.ground_y(dry)) < 0.001, "stand_y on dry land is ground_y")
	ok(absf(v.stand_y(shallow) - v.ground_y(shallow)) < 0.001 and v.ground_y(shallow) < T.level, "unfrozen shallows keep the wading height (%.2f under %.2f)" % [v.stand_y(shallow), T.level])
	T.freeze(shallow, 4.0, 30.0)
	ok(absf(v.stand_y(shallow) - T.level) < 0.001, "frozen shallows lift a body to the surface")
	T.frozen.clear()
	T.frozen[T.cell_of(deep)] = 30.0
	T.liquid = "none"
	ok(absf(v.stand_y(deep) - bed) < 0.001, "stand_y with liquid \"none\" is ground_y, even on a cell marked frozen")
	ok(absf(v.zone_y(deep) - bed) < 0.001, "and so is zone_y")
	T.liquid = "water"
	T.frozen.clear()
	ok(v.zone_y(deep) >= T.level and absf(v.zone_y(deep) - T.level) < 0.001, "zone_y over unfrozen deep water is its surface (%.2f, level %.2f)" % [v.zone_y(deep), T.level])
	ok(v.zone_y(shallow) >= T.level and absf(v.zone_y(dry) - v.ground_y(dry)) < 0.001, "over the shallows too; over dry land the ground")
	# the hero: on the ice, its body and its contact shadow stand on the surface (a standing shadow, not a jump's)
	T.freeze(deep, 40.0, 30.0)
	w.pp = deep
	w.prev_pp = deep
	var fi := w.spawn_foe(Content.E.GRUNT, deep, 0, 0, 50.0)
	var fu := w.sw.uid[fi] if fi >= 0 else -1
	v._process(1.0 / 60.0)
	ok(absf(v.hero_y - T.level) < 0.001, "the hero on a frozen deep cell is drawn on the ice (%.2f, level %.2f, bed %.2f)" % [v.hero_y, T.level, bed])
	ok(absf(float(v._hero_blob_mat.get_shader_parameter("strength")) - 0.55) < 0.001 and absf(v._hero_blob.transform.basis.x.x - WorldView3D.HERO_BLOB_R) < 0.001,
		"its contact shadow is a standing one: full size and strength (not shrunk as if it jumped)")
	var fy := _foe_drawn_y(v, w, fu)
	ok(fi >= 0 and absf(fy - T.level) < 0.001, "a foe on the same ice is drawn on it (%.2f)" % fy)
	v.add_corpse(Content.E.GRUNT, deep, Vector2.RIGHT, 12.0, 3)
	ok(absf(float(v.corpses[-1][6]) - T.level) < 0.001, "and falls on the ice when it dies (its corpse at %.2f)" % float(v.corpses[-1][6]))
	T.frozen.clear()
	v._process(1.0 / 60.0)
	fy = _foe_drawn_y(v, w, fu)
	ok(absf(v.hero_y - bed) < 0.001 and absf(fy - bed) < 0.001, "the frame the ice thaws both drop to the bed, never above the surface (hero %.2f, foe %.2f)" % [v.hero_y, fy])
	w.pp = shallow
	w.prev_pp = shallow
	w.sw.pos[fi] = shallow
	w.sw.prev[fi] = shallow
	v._process(1.0 / 60.0)
	fy = _foe_drawn_y(v, w, fu)
	ok(absf(v.hero_y - v.ground_y(shallow)) < 0.001 and absf(fy - v.ground_y(shallow)) < 0.001, "in unfrozen shallows the hero and the foe wade (ground_y)")
	# drawing: the liquid plane is one see-through layer sorted by its centre's depth; it drew over a Lockdown ring whose
	# centre lay farther from the camera (the band vanished over the lake). It now comes first, under everything on it
	var wp := v.water_mat.render_priority
	var layers: Array[Material] = [v.fx.decal_mat, v.fx.decal_top_mat, v.fx.marks_mm.material_override, v._blob_mm.material_override, v._hero_blob_mat,
		v._aura_mm.material_override, v.fx.glow_mm.material_override, v.env_fx.fog_mat]
	ok(wp < 0 and layers.all(func(m: Material) -> bool: return m.render_priority > wp),
		"the liquid surface draws before the decals, marks, contact shadows, auras, glows and fog over it (priority %d)" % wp)
	var inc: String = (load("res://shaders/3d/decal.gdshaderinc") as ShaderInclude).code
	var mark_sh: String = (v.fx.marks_mm.material_override as ShaderMaterial).shader.code
	var blob_sh: String = (v._blob_mm.material_override as ShaderMaterial).shader.code
	ok(inc.contains("tzone(w.xz) + 0.5") and mark_sh.contains("tzone(w.xz) - tzone(MODEL_MATRIX[3].xz)") and blob_sh.contains("tstand(MODEL_MATRIX[3].xy)")
		and v._hero_blob_mat.shader == (v._blob_mm.material_override as ShaderMaterial).shader,
		"decals and marks lie at zone_y per vertex (tzone), contact shadows (the hero's too) at stand_y's floor (tstand)")
	v.w = null
	v.queue_free()
	_seal_exit_tests()

## 0.12.1 closed-test fixes, HUD clean-up: repeated toasts merge into one plate (at most 4), the world shows at most 12
## damage texts and one of each reaction label nearby, the flask-2 toast is said once a flask per run, and in a landscape
## run the coach's panel and the subtitles sit in a band under the top HUD row (timer, boss bar), the boss banner under the bar.
func _role_life_tests() -> void:
	print("== closed test: role foes live long enough to act")
	var w := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 612})
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	w.weapons.clear()
	var at := w.pp + Vector2(200, 0)
	var m := w.spawn_foe(Content.E.SPITTER, at, 0)
	var m0: float = w.sw.mhp[m]
	ok(w.make_mortar(m) and is_equal_approx(w.sw.mhp[m], m0 * 5.0) and is_equal_approx(w.sw.hp[m], m0 * 5.0), "a Mortar has 5x its life")
	ok(not w.make_mortar(m) and is_equal_approx(w.sw.mhp[m], m0 * 5.0), "and cannot take the role twice for more")
	var we := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 613})
	var em := we.spawn_foe(Content.E.SPITTER, we.pp + Vector2(200, 0), 1)
	var em0: float = we.sw.mhp[em]
	ok(we.make_mortar(em) and is_equal_approx(we.sw.mhp[em], em0 * maxf(1.0, World.ROLE_LIFE.mortar / World.ELITE_LIFE)), "an elite Mortar keeps the larger of its elite life and the role life, not the product (R11)")
	var f := w.spawn_foe(Content.E.CHARGER, at + Vector2(0, 60), 0)
	var f0: float = w.sw.mhp[f]
	ok(w.make_firebrand(f) and is_equal_approx(w.sw.mhp[f], f0 * 5.0), "a Firebrand has 5x its life")
	var h := w.spawn_foe(Content.E.RUNNER, at + Vector2(0, -60), 0)
	var h0: float = w.sw.mhp[h]
	ok(w.make_hunter(h, w.pp) and is_equal_approx(w.sw.mhp[h], h0 * 3.0) and is_equal_approx(w.sw.hp[h], h0 * 3.0), "a Hunter has 3x its life (Act II on)")
	var w1 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 614})
	var h1 := w1.spawn_foe(Content.E.RUNNER, w1.pp + Vector2(200, 0), 0)
	var h10: float = w1.sw.mhp[h1]
	ok(w1.make_hunter(h1, w1.pp) and is_equal_approx(w1.sw.mhp[h1], h10), "but Act I's Hunter keeps its life (a first run is no harder)")
	var b := w.spawn_foe(Content.E.BRUTE, at + Vector2(0, 120), 1)
	var b0: float = w.sw.mhp[b]
	ok(w.make_warden(b) and is_equal_approx(w.sw.mhp[b], b0), "a Warden that was an elite keeps its life")
	var b2 := w.spawn_foe(Content.E.BRUTE, at + Vector2(0, -120), 0)
	var b20: float = w.sw.mhp[b2]
	ok(w.make_warden(b2) and is_equal_approx(w.sw.mhp[b2], b20 * 5.0), "and one that was not takes an elite's life, as before")
	# the Mortar's first volley: 1.0 s after it is on screen, then every MORTAR_GAP
	var mu: int = w.sw.uid[m]
	var t0 := w.t
	var first := -1.0
	var gap := -1.0
	for k in 600:
		w.sw.pos[m] = at                              # it holds its place; the others are not under test
		w.step(1.0 / 60.0)
		var n := int(w.metrics.threats.get("volley", 0))
		if n >= 1 and first < 0.0: first = w.t - t0
		elif n >= 2 and gap < 0.0:
			gap = w.t - t0 - first
			break
	ok(first > 0.0 and first <= World.MORTAR_FIRST + 2.0 / 60.0 and first >= World.MORTAR_FIRST - 3.0 / 60.0, "a Mortar on screen fires its first volley %.2f s after taking the role" % first)
	ok(gap >= World.MORTAR_GAP - 2.0 / 60.0, "later volleys keep MORTAR_GAP (%.2f s)" % gap)
	# a Mortar off screen waits: its first volley counts from when it is first seen
	var w2 := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 613})
	w2.stats.set_source("t", [["invuln", "add", 1.0]])
	w2.weapons.clear()
	var far := w2.spawn_foe(Content.E.SPITTER, w2.pp + Vector2(2000, 0), 0)
	w2.make_mortar(far)
	for k in 240:
		w2.sw.pos[far] = w2.pp + Vector2(2000, 0)
		w2.step(1.0 / 60.0)
	ok(int(w2.metrics.threats.get("volley", 0)) == 0 and w2.sw.ai_t[far] >= World.MORTAR_FIRST - 0.001, "an unseen Mortar does not use up its first wait")
	# a Firebrand in range starts its charge at once: windup (ai_s 1) on the first tick, the run (ai_s 2) after it
	w.sw.pos[f] = w.pp + Vector2(200, 0)
	var f_u: int = w.sw.uid[f]
	ok(w.sw.ai_s[f] == 0 or w.sw.ai_s[f] == 1, "a new Firebrand has not charged yet")
	var s1 := false
	var s2 := -1.0
	var tf := w.t
	for k in 90:
		w.step(1.0 / 60.0)
		var fi := w.sw.index_of(f_u)
		if fi < 0: break
		if w.sw.ai_s[fi] == 1 and not s1:
			s1 = true
			ok(w.t - tf <= 2.0 / 60.0 + 0.001, "a Firebrand's charge begins within two ticks (%.3f s)" % (w.t - tf))
		if w.sw.ai_s[fi] == 2 and s2 < 0.0: s2 = w.t - tf
	ok(s1 and s2 > 0.0 and s2 <= 0.7 + 4.0 / 60.0, "and it is running 0.7 s later (%.2f s)" % s2)

func _low_life_tests() -> void:
	print("== closed test: low life shows through Berserk")
	var full := FX3D.EDGE_ALPHA
	ok(is_equal_approx(FX3D.berserk_edge_alpha(true, 1.0), full) and is_equal_approx(FX3D.berserk_edge_alpha(true, Hud.LOW_LIFE), full),
		"Berserk's edge is full at healthy life and at the threshold")
	ok(FX3D.berserk_edge_alpha(true, 0.2) <= 0.3 * full and FX3D.berserk_edge_alpha(true, 0.2) > 0.0, "below the threshold the edge gives way to at most 0.3 of full")
	ok(FX3D.berserk_edge_alpha(false, 1.0) == 0.0 and FX3D.berserk_edge_alpha(false, 0.2) == 0.0, "no Berserk, no edge")
	ok(Hud.low_life_amount(1.0) == 0.0 and Hud.low_life_amount(0.2) > 0.0, "the life globe's pulse amount is 0 at full life and above 0 at 20%")
	var h := Hud.new()
	var w := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 9})
	add_child(h)
	h.bind(w)
	h._process(0.016)
	ok(h.life.scale == Vector2.ONE, "at full life the globe does not pulse")
	w.hp = w.max_hp * 0.2
	h._process(0.016)
	var sc: Array[float] = []
	for i in 8:
		await get_tree().create_timer(0.07).timeout
		h._process(0.016)
		sc.append(h.life.scale.x)
	ok(sc.max() - sc.min() > 0.01 and sc.min() >= 1.0, "at 20%% life the globe's scale pulses (%.3f..%.3f)" % [sc.min(), sc.max()])
	h.queue_free()
	# the edge that is drawn (edge_alpha, through berserk_alpha) follows the rule: a Berserk world at full and at 20% life
	var fx := FX3D.new()
	add_child(fx)
	fx.bind(w)
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	_go_berserk(w)
	w.buffs.step(0.5)                           # past the 0.2 s fade-in
	w.hp = w.max_hp
	var e_full := fx.edge_alpha()
	w.hp = w.max_hp * 0.2
	var e_low := fx.edge_alpha()
	ok(w.berserk() and absf(e_full - FX3D.EDGE_ALPHA) < 1e-3 and e_low > 0.0 and e_low <= 0.3 * e_full,
		"the drawn Berserk edge is %.3f at full life and %.3f at 20%% life" % [e_full, e_low])
	fx.queue_free()

func _plates(h: Hud) -> Array:
	return h.toasts.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())

func _plate_text(p: Node) -> String:
	return (p.get_child(0) as Label).text

const BANNER_HERO_MARGIN := 40.0          # UI units between a banner's foot and the screen's centre (the hero)

func _hud_cleanup_tests() -> void:
	print("== closed test: HUD clean-up")
	var h := Hud.new()
	add_child(h)
	for k in 5: h.show_toast("Rift opens", Color.GOLD)
	var pl := _plates(h)
	ok(pl.size() == 1 and _plate_text(pl[0]) == "Rift opens  x5", "five equal toasts make one plate reading x5 (%d plates: %s)" % [pl.size(), str(pl.map(_plate_text))])
	h.show_toast("Other", Color.RED)
	pl = _plates(h)
	ok(pl.size() == 2 and _plate_text(pl[1]) == "Other", "a different toast is a plate of its own (%s)" % str(pl.map(_plate_text)))
	h.show_toast("Rift opens", Color.GOLD)
	pl = _plates(h)
	ok(pl.size() == 3 and _plate_text(pl[2]) == "Rift opens", "an equal toast that is not the newest plate does not merge into an older one (%s)" % str(pl.map(_plate_text)))
	UIKit.clear(h.toasts)
	h.show_toast("Gone", Color.GOLD)
	for c in _plates(h): c.free()                    # the plate has faded and been freed
	h.show_toast("Gone", Color.GOLD)
	pl = _plates(h)
	ok(pl.size() == 1 and _plate_text(pl[0]) == "Gone", "a toast equal to one whose plate was freed gives a new plate (%s)" % str(pl.map(_plate_text)))
	UIKit.clear(h.toasts)
	for k in 6: h.show_toast("Toast %d" % k, Color.GOLD)
	pl = _plates(h)
	ok(pl.size() == 4 and _plate_text(pl[0]) == "Toast 2" and _plate_text(pl[3]) == "Toast 5", "six different toasts leave 4 plates, the oldest dropped (%s)" % str(pl.map(_plate_text)))
	h.queue_free()
	# the world's texts
	var w := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 31})
	ok(World.MAX_TEXTS == 12, "at most 12 damage texts live at once (%d)" % World.MAX_TEXTS)
	for k in 40: w._text(Vector2(k * 9.0, 0), 5.0, Color.WHITE, 0, 5000 + k)
	ok(w.texts.size() <= 12, "40 hits leave at most 12 texts (%d)" % w.texts.size())
	w.texts.clear()
	w._text(Vector2(0, 0), 0.0, Color.ORANGE, 3, -1, "Scorch")
	w._text(Vector2(50, 0), 0.0, Color.ORANGE, 3, -1, "Scorch")
	ok(w.texts.size() == 1, "two equal reaction labels 50 units apart leave one (%d)" % w.texts.size())
	w._text(Vector2(300, 0), 0.0, Color.ORANGE, 3, -1, "Scorch")
	w._text(Vector2(0, 0), 0.0, Color.ORANGE, 3, -1, "Freeze")
	ok(w.texts.size() == 3, "one 300 units away and a different label each get their own (%d)" % w.texts.size())
	# flask 2's toast: the first drink of each flask id in a run only
	var wf := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 32})
	var says: Array = []
	wf.toast.connect(func(t, _c): says.append(t))
	for k in 3:
		wf.flasks[1].c = 40.0
		wf.use_flask(1)
	ok(says.size() == 1, "drinking flask 2 three times says its toast once (%d)" % says.size())
	var wf2 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 32})
	var says2: Array = []
	wf2.toast.connect(func(t, _c): says2.append(t))
	wf2.flasks[1].c = 40.0
	wf2.use_flask(1)
	ok(says2.size() == 1, "a new run says it again (%d)" % says2.size())
	# landscape layout: the coach's panel and the subtitles under the top row, the banner under the boss bar
	var touch0 := UIKit.touch_mode
	var safe0 := UIKit.safe_override
	for sz in [Vector2i(2340, 1080), Vector2i(1560, 720)]:
		for touch in [1, 0]:
			UIKit.touch_mode = touch
			UIKit.safe_override = Vector4(96, 0, 0, 0) if sz.x > 2000 else Vector4(0, 0, 0, 0)
			var tag := "%dx%d %s" % [sz.x, sz.y, "touch" if touch == 1 else "keys"]
			var vs := Vector2(sz)
			var sv := SubViewport.new()
			sv.size = sz
			sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
			add_child(sv)
			var wl := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 33})
			var hud := Hud.new()
			sv.add_child(hud)
			var co := Coach.new()
			sv.add_child(co)
			var subs := Subtitles.new()
			subs.manual_clock = true
			sv.add_child(subs)
			subs.in_run = true
			hud.bind(wl)
			wl.bosses.spawn_stage_boss(false)
			for k in 3: await get_tree().process_frame
			subs.hud = hud
			co._show_panel("Drag the stick to move. Keep moving: the weapons fire on their own, and that is the whole of it.")
			hud.show_banner("ACT ONE", "Where the first shard fell", Color.GOLD, 30.0)
			for k in 3: await get_tree().process_frame
			var plate := hud.top_plate.get_global_rect()
			var xp := hud.xp_bar.get_global_rect()
			var bb := hud.boss_bar.get_global_rect()
			var row_bottom := maxf(plate.end.y, bb.end.y)
			var band_end := row_bottom + 0.22 * vs.y
			ok(hud.boss_bar.visible and bb.size.y > 0.0 and row_bottom <= Hud.top_row_bottom(UIKit.safe_margins(vs)),
				"%s: the top HUD row (plate to boss bar) ends at %.0f, inside what the band keeps clear (%.0f)" % [tag, row_bottom, Hud.top_row_bottom(UIKit.safe_margins(vs))])
			var br := hud.banner_box.get_global_rect()
			var bn_bottom := br.position.y + hud.banner_box.get_combined_minimum_size().y
			ok(br.position.y >= bb.end.y and br.position.y >= row_bottom, "%s: the banner's top (%.0f) is at or below the boss bar's bottom (%.0f)" % [tag, br.position.y, bb.end.y])
			ok(bn_bottom <= vs.y * 0.5 - BANNER_HERO_MARGIN and bn_bottom <= band_end, "%s: the banner's bottom (%.0f) lies in the band and above the hero at the screen's centre (%.0f) by at least %.0f" % [tag, bn_bottom, vs.y * 0.5, BANNER_HERO_MARGIN])
			# the coach's tip alone with the banner, then with a subtitle too; the subtitle is never held back
			co._avoid(null, hud)
			var cr_b := co._panel.get_global_rect()
			var tip_fits_b := co._panel.visible
			subs.exchange([["Warden", UIKit.TEXT, "A long line said over the fight, long enough to need two lines of text across the band, and then some more words.", 4.0]])
			subs.step(0.5)
			await get_tree().process_frame
			await get_tree().process_frame
			co._avoid(subs._panel, hud)
			var sr := subs._panel.get_global_rect()
			var cr := co._panel.get_global_rect()
			br = hud.banner_box.get_global_rect()                    # the banner has shrunk to its title under a subtitle
			bn_bottom = br.position.y + hud.banner_box.get_combined_minimum_size().y
			var live: Array = [["banner", Rect2(br.position, Vector2(br.size.x, hud.banner_box.get_combined_minimum_size().y))], ["subtitles", sr]]
			if co._panel.visible: live.append(["coach panel", cr])
			print("   %s: row %.0f band_end %.0f banner %.0f..%.0f subtitle %.0f..%.0f coach h %.0f (alone under the banner: fits %s, with the subtitle: %s)" % [tag, row_bottom, band_end, br.position.y, bn_bottom, sr.position.y, sr.end.y, cr.size.y, str(tip_fits_b), str(co._panel.visible)])
			for i in live.size():
				var r: Rect2 = live[i][1]
				ok(r.size.y > 0.0 and r.position.y >= row_bottom and not r.intersects(plate) and not r.intersects(xp) and not r.intersects(bb),
					"%s: the %s %s starts under the top row and clears the timer, XP bar and boss bar" % [tag, live[i][0], str(r)])
				for j in range(i + 1, live.size()):
					ok(not r.intersects(live[j][1]), "%s: the %s and the %s do not overlap" % [tag, live[i][0], live[j][0]])
			ok(sr.position.y >= bn_bottom, "%s: the subtitle stacks under the banner (%.0f >= %.0f)" % [tag, sr.position.y, bn_bottom])
			var bn_live: Rect2 = live[0][1]
			ok(bn_live.end.y <= band_end and sr.end.y <= band_end and sr.position.y >= bn_live.end.y,
				"%s: a live banner (%.0f..%.0f) and a 2-line subtitle (%.0f..%.0f) lie in the band (to %.0f), the subtitle under the banner" % [tag, bn_live.position.y, bn_live.end.y, sr.position.y, sr.end.y, band_end])
			ok(sr.end.y <= hud.toasts.position.y and sr.end.y <= vs.y * 0.5 - BANNER_HERO_MARGIN,
				"%s: the subtitle's foot (%.0f) is above the toast plates (%.0f) and the hero (centre %.0f less %.0f)" % [tag, sr.end.y, hud.toasts.position.y, vs.y * 0.5, BANNER_HERO_MARGIN])
			ok(not co._panel.visible, "%s: a 3-line tip that does not fit under the banner and the subtitle waits, hidden" % tag)
			# the banner ends: the tip, under the subtitle, fits and shows; the subtitle ends too: it moves up to the band's top
			hud.banner_time = 0.0
			await get_tree().process_frame
			await get_tree().process_frame
			co._avoid(subs._panel, hud)
			cr = co._panel.get_global_rect()
			sr = subs._panel.get_global_rect()
			var shown_after := co._panel.visible
			# 1080 units: the tip fits under the 2-line subtitle (it shows); the shipping 720 units' band (158) holds only one of them: it waits
			ok(shown_after == (sz.y >= 1000) and (not shown_after or (cr.end.y <= band_end and cr.position.y >= sr.end.y)) and sr.position.y >= row_bottom,
				"%s: once the banner ends the tip %s under the subtitle (%s, %s, band to %.0f)" % [tag, "shows" if shown_after else "still waits", str(cr), str(sr), band_end])
			subs.step(10.0)
			await get_tree().process_frame
			co._avoid(subs._panel, hud)
			cr = co._panel.get_global_rect()
			ok(co._panel.visible and cr.end.y <= band_end and cr.position.y >= row_bottom and not cr.intersects(plate) and not cr.intersects(xp) and not cr.intersects(bb),
				"%s: with no banner or subtitle the tip sits at the band's top, clear of the top row (%s; band to %.0f; visible %s)" % [tag, str(cr), band_end, str(co._panel.visible)])
			sv.queue_free()
	# a banner's sub-line: posted once as a toast when a subtitle compacts the banner (it stays compact), else shown
	UIKit.touch_mode = 1
	UIKit.safe_override = Vector4(0, 0, 0, 0)
	var svb := SubViewport.new()
	svb.size = Vector2i(1560, 720)
	svb.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(svb)
	var wb := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 34})
	var hb := Hud.new()
	svb.add_child(hb)
	var sb2 := Subtitles.new()
	sb2.manual_clock = true
	svb.add_child(sb2)
	sb2.hud = hb
	sb2.in_run = true
	hb.bind(wb)
	for k in 3: await get_tree().process_frame
	hb.show_banner("A BARGAIN", "Step in to bank your hoard", Color.GOLD, 30.0)
	for k in 3: await get_tree().process_frame
	ok(_plates(hb).is_empty() and hb.banner_s.visible and hb.banner_rule.visible, "a banner with no subtitle live shows its sub-line and posts no toast (%d plates)" % _plates(hb).size())
	sb2.exchange([["Warden", UIKit.TEXT, "A line said over the banner.", 2.0]])
	sb2.step(0.5)
	for k in 3: await get_tree().process_frame
	var pl2 := _plates(hb)
	ok(not hb.banner_s.visible and pl2.size() == 1 and _plate_text(pl2[0]) == "Step in to bank your hoard",
		"a subtitle that comes under a live banner compacts it and posts exactly one toast with its sub-line (%s)" % str(pl2.map(_plate_text)))
	sb2.step(30.0)                                   # the subtitle ends, the banner is still live
	for k in 6: await get_tree().process_frame
	sb2.exchange([["Warden", UIKit.TEXT, "Another line.", 2.0]])
	sb2.step(0.5)
	for k in 3: await get_tree().process_frame
	ok(hb.banner_time > 0.0 and not hb.banner_s.visible and _plates(hb).size() == 1 and int(_plates(hb)[0].get_meta("n")) == 1,
		"the banner stays compact once its subtitle has ended, and no second toast follows (%d plates)" % _plates(hb).size())
	UIKit.clear(hb.toasts)
	hb.show_banner("NEXT", "Find it before it fades", Color.GOLD, 30.0)
	for k in 3: await get_tree().process_frame
	pl2 = _plates(hb)
	ok(not hb.banner_s.visible and pl2.size() == 1 and _plate_text(pl2[0]) == "Find it before it fades",
		"a banner arriving while a subtitle is live is compact from the start, with its sub-line as a toast (%s)" % str(pl2.map(_plate_text)))
	sb2.step(30.0)
	for k in 6: await get_tree().process_frame
	hb.show_banner("LATER", "Collect all three", Color.GOLD, 30.0)
	for k in 3: await get_tree().process_frame
	ok(hb.banner_s.visible and hb.banner_rule.visible, "the next banner starts fresh: full when no subtitle is live")
	svb.queue_free()
	# portrait keeps today's placement: the foot of the subtitle over the touch cluster, not the top band
	UIKit.touch_mode = 1
	UIKit.safe_override = Vector4(0, 0, 0, 0)
	var svp := SubViewport.new()
	svp.size = Vector2i(720, 1560)
	svp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(svp)
	var sp := Subtitles.new()
	sp.manual_clock = true
	svp.add_child(sp)
	sp.in_run = true
	sp.exchange([["Warden", UIKit.TEXT, "A line.", 2.0]])
	sp.step(0.5)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(sp._panel.get_global_rect().end.y > 1560.0 * 0.6, "portrait: the subtitle stays low, over the touch cluster (%s)" % str(sp._panel.get_global_rect()))
	svp.queue_free()
	UIKit.touch_mode = touch0
	UIKit.safe_override = safe0

## The drawn height (the instance transform's y origin) of the foe with this uid in the view's last frame; NAN if not drawn.
func _foe_drawn_y(v: WorldView3D, w: World, uid: int) -> float:
	var i := w.sw.index_of(uid)
	if i < 0: return NAN
	var kind := w.sw.kind[i]
	if kind >= v._fbk.size(): return NAN
	for j in range(v._start[kind], v._start[kind + 1]):
		if v._order[j] == i: return v._fbk[kind][(j - v._start[kind]) * WorldView3D.FOE_STRIDE + 7]
	return NAN

## The closing seal's exit faces along the screen's long axis (it often faced off-screen), within 15 degrees, and the seal
## has its own violet, apart from the Lockdown ring's and the Mortar's warning red.
func _seal_exit_tests() -> void:
	print("== closed test: the seal's exit")
	var lim := cos(deg_to_rad(15.0)) - 0.0001
	for portrait in [false, true]:
		var w := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 4208})
		w.set_view(_poly(300, 650) if portrait else _poly(650, 300))
		var bad := 0
		var pos := 0
		var neg := 0
		var col_ok := true
		for i in 100:
			var z := w.add_seal()
			var g := z.gap_dir
			if absf(g.y if portrait else g.x) < lim: bad += 1
			var s := g.y if portrait else g.x
			if s > 0.0: pos += 1
			else: neg += 1
			if not (is_equal_approx(z.col.r, World.SEAL_COL.r) and is_equal_approx(z.col.g, World.SEAL_COL.g) and is_equal_approx(z.col.b, World.SEAL_COL.b)): col_ok = false
			if not is_equal_approx(g.length(), 1.0): bad += 1
		ok(bad == 0, "100 seals in a %s view: the gap lies within 15 degrees of the long axis (%d off)" % ["portrait" if portrait else "landscape", bad])
		ok(pos > 10 and neg > 10, "both directions along it occur (%d, %d)" % [pos, neg])
		ok(col_ok, "the seal's telegraph is SEAL_COL")
	var w2 := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 4209})
	w2.set_view(PackedVector2Array())
	ok(absf(w2.seal_gap_dir().x) >= cos(deg_to_rad(15.0)) - 0.0001, "with no view the gap faces along x (landscape)")
	var wc := World.SEAL_COL
	var hd := absf(wc.h - Content.WARN.h)
	hd = minf(hd, 1.0 - hd)
	var rd := Vector3(wc.r - Content.WARN.r, wc.g - Content.WARN.g, wc.b - Content.WARN.b).length()
	ok(hd >= 0.25 or rd >= 0.3, "SEAL_COL is apart from Content.WARN (hue %.2f, rgb %.2f)" % [hd, rd])

# ================================================================= 0.13 goal 1: packs hold the edge
## One tick of the foes and their roles, in World._step's order: the grid, the foe step, the threat step.
func _edge_tick(w: World) -> void:
	w.grid.build(w.sw)
	w._step_foes(1.0 / 60.0)
	w._step_threats(1.0 / 60.0)

## A spot of terrain type `kind` (searched outward from the origin) and a walkable hero spot 165 units from it: [spot, hero],
## or [] when the search finds none.
func _edge_spot(w: World, kind: int) -> Array:
	var T := w.terrain
	for r in range(300, 4000, 32):
		for k in 24:
			var d := Vector2.from_angle(TAU * k / 24.0) * r
			if T.type_at(d) != kind: continue
			for j in 16:
				var h := d + Vector2.from_angle(TAU * j / 16.0) * 165.0
				if T.passable(h) and T.props_clear(h, World.HERO_R): return [d, h]
	return []

## Task 2 (0.13 goal 1, "The shroud" and "The charge"): a shrouded foe (Swarm.F_SHROUD) rides its landing offset from the
## hero, cannot be targeted, hit or caught by anything the hero does (Swarm.NO_TARGET), deals no contact damage and does not
## act. World.lift_foe starts it on walkable ground and sends it straight at the hero (Swarm.rush_t): a Mortar's first volley
## comes 1 s after the lift, a Firebrand charges at once.
func _edge_tests() -> void:
	print("== 0.13: the shroud and the charge")
	const DT := 1.0 / 60.0
	ok(Swarm.F_SHROUD == 32768 and Swarm.NO_TARGET == (Swarm.F_ALLY | Swarm.F_SHROUD), "F_SHROUD is 32768 and NO_TARGET is F_ALLY | F_SHROUD")
	var wk := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1300})
	wk.sw.rush_k = 9.0
	wk.step(DT)
	# 0.13 Task 6 tuned these from the start values 2.5, 1.5 and 1.5 (docs/BALANCE.md "Goal 1"); the test pins the committed ones
	# CHARGE_T 1.75 -> 2.0 in Task 8 (R14): goal 1's over-65% lever, pulled after streamed waves removed the Lockdown deaths
	ok(World.HOLD == 3.0 and World.CHARGE_K == 1.2 and World.CHARGE_T == 2.0 and wk.hold_s() == 3.0 and wk.charge_k() == 1.2 and wk.sw.rush_k == 1.2,
		"HOLD 3.0, CHARGE_K 1.2, CHARGE_T 2.0; hold_s() and charge_k() return them; a step hands charge_k() to the swarm (%.2f)" % wk.sw.rush_k)

	# ---- it rides the hero: its landing offset from pp every tick while the hero walks; a grunt dropped on its spot moves it not
	var wr := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1301})
	wr.terrain = null
	var off := Vector2(0.0, -165.0)
	var ri := wr.spawn_foe(Content.E.GRUNT, wr.pp + off, 0)
	wr.sw.shroud(ri, off)
	var ru := wr.sw.uid[ri]
	wr.spawn_foe(Content.E.GRUNT, wr.pp + off + Vector2(4.0, 0.0), 0)
	var ride_dev := 0.0
	for k in 60:
		wr.pp += Vector2(100.0 / 60.0, 0.0)
		_edge_tick(wr)
		var i := wr.sw.index_of(ru)
		ride_dev = maxf(ride_dev, wr.sw.pos[i].distance_to(wr.pp + off) if i >= 0 else INF)
	ok(ride_dev <= 0.5, "a shrouded grunt rides its offset (0, -165) while the hero walks 100 units in 60 ticks, a grunt dropped on its spot (%.3f off at most)" % ride_dev)

	# ---- no contact: a hero inside a shrouded brute for 2 s loses no life; the same brute unshrouded hurts
	var lost := []
	for shrouded in [true, false]:
		var wc := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1302})
		wc.terrain = null
		wc.stats.set_source("t", [["max_hp", "add", 1.0e4]])
		wc._refresh_max_hp()
		wc.hp = wc.max_hp
		var bi := wc.spawn_foe(Content.E.BRUTE, wc.pp + Vector2(10.0, 0.0), 0)
		if shrouded: wc.sw.shroud(bi, Vector2(10.0, 0.0))
		for k in 120:
			_edge_tick(wc)
			wc._contact()
			wc._step_player_timers(DT)
		lost.append(wc.max_hp - wc.hp)
	ok(lost[0] == 0.0 and lost[1] > 0.0, "a hero overlapping a shrouded brute for 2 s loses no life (%.1f); the brute unshrouded takes %.1f" % lost)

	# ---- not a target: alone on screen it is no weapon's aim in any aim mode, and the grid's nearest skips it by default
	var wn := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1303})
	wn.terrain = null
	var ni := wn.spawn_foe(Content.E.GRUNT, wn.pp + Vector2(100.0, 0.0), 0)
	wn.sw.shroud(ni, Vector2(100.0, 0.0))
	wn.grid.build(wn.sw)
	var aims := [wn.nearest_target(wn.pp, 520.0), wn.grid.nearest(wn.pp, 520.0, wn.sw)]
	for m in 3:
		wn.aim_mode = m
		aims.append(wn._target(520.0))
	wn.aim_mode = 0
	wn.sw.lift(ni, 0.0)
	var aims_lifted := [wn.nearest_target(wn.pp, 520.0), wn.grid.nearest(wn.pp, 520.0, wn.sw)]
	ok(wn.sw.n == 1 and aims == [-1, -1, -1, -1, -1] and aims_lifted == [ni, ni],
		"the only foe, shrouded, is no target: nearest_target, grid.nearest's default mask, aim modes 0-2 (%s); lifted, it is (%s)" % [str(aims), str(aims_lifted)])

	# ---- the battery: every weapon at its top level, the hero's ult, a nova of every element, a burning foe beside each brute
	# and 5 s of play hurt the control brute; the shrouded one comes through with full life, no status and no push
	for h in 4:
		var wb := _world({"mode": "campaign", "stage": 4, "hero": h, "seed": 1310 + h})
		wb.stats.set_source("t", [["invuln", "add", 1.0]])
		for id in Content.WEAPON_IDS:
			if not wb.weapons.has(id): wb._take_weapon(id)
			wb.weapons[id].lv = 5
			wb.weapons[id].evo = true
		var si := wb.spawn_foe(Content.E.BRUTE, wb.pp + Vector2(120.0, 0.0), 1)
		var ci := wb.spawn_foe(Content.E.BRUTE, wb.pp + Vector2(-120.0, 0.0), 1)
		for i in [si, ci]:
			wb.sw.affix[i] = 0
			wb.sw.shield[i] = 0.0
		wb.sw.shroud(si, wb.sw.pos[si] - wb.pp)
		var su := wb.sw.uid[si]
		var cu := wb.sw.uid[ci]
		for at in [wb.sw.pos[si], wb.sw.pos[ci]]:
			var bj := wb.spawn_foe(Content.E.GRUNT, at + Vector2(0.0, 26.0), 0)
			wb.sw.apply_status(bj, Content.El.FIRE, 5.0, 4.0)
			wb.sw.set_burn(bj, 4, 20.0, 0, Contagion.BURN_TIME)
		wb.grid.build(wb.sw)
		wb.ult = 100.0
		var ult_ok := wb.use_ult()
		wb.nova_at(wb.pp, 400.0, 50.0, 31, Color.WHITE)
		for k in 300: wb.step(DT)
		var S := wb.sw
		var s2 := S.index_of(su)
		var c2 := S.index_of(cu)
		var clean := s2 >= 0 and S.hp[s2] == S.mhp[s2] and S.freeze_t[s2] == 0.0 and S.shock_t[s2] == 0.0 and S.cond_t[s2] == 0.0 \
			and S.chill_t[s2] == 0.0 and S.burn[s2] == 0.0 and S.burn_stacks[s2] == 0 and S.kb[s2] == Vector2.ZERO
		var state := "gone" if s2 < 0 else "life %.0f/%.0f, freeze %.2f, shock %.2f, cond %.2f, chill %.2f, burn %.1f/%d, push %s" % [S.hp[s2], S.mhp[s2],
			S.freeze_t[s2], S.shock_t[s2], S.cond_t[s2], S.chill_t[s2], S.burn[s2], S.burn_stacks[s2], str(S.kb[s2])]
		ok(ult_ok and clean and (c2 < 0 or S.hp[c2] < S.mhp[c2]),
			"%s: every weapon at its top level, the ult, a nova and burning neighbours for 5 s: the shrouded brute untouched (%s), the control hurt (%s)" % [Content.HEROES[h].name,
			state, "slain" if c2 < 0 else "%.0f/%.0f" % [S.hp[c2], S.mhp[c2]]])

	# ---- no execution: a shrouded elite under STAGGER_FRAC beside the hero is neither staggered nor executed
	var we := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1320})
	we.terrain = null
	var xi := _fury_elite(we, we.pp + Vector2(30.0, 0.0), 0.1, 0)
	we.sw.shroud(xi, Vector2(30.0, 0.0))
	var xh := we.sw.hp[xi]
	var ex0 := int(we.metrics.executions)
	for k in 30: _edge_tick(we)
	var staggered := (we.sw.flags[xi] & Swarm.F_STAGGER) != 0
	we.sw.set_flags(xi, we.sw.flags[xi] | Swarm.F_STAGGER)
	we.execute(xi)
	ok(not staggered and int(we.metrics.executions) == ex0 and we.sw.hp[xi] == xh,
		"a shrouded elite at 10%% life beside the hero: not staggered in 0.5 s (%s), execute() refuses it even when marked (%d executions, life %.1f of %.1f)" % [str(staggered),
		int(we.metrics.executions) - ex0, we.sw.hp[xi], xh])

	# ---- it does not act: a shrouded Mortar on screen with its volley due fires none in 5 s; a shrouded Warden wards nothing in 3 s
	# (lifted, it wards); a shrouded spitter, an arcane elite with its shot and its orb due, fires nothing in 3 s (lifted, it does)
	var wm := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1321})
	wm.terrain = null
	var mi := wm.spawn_foe(Content.E.SPITTER, wm.pp + Vector2(0.0, -150.0), 0)
	var made_m := wm.make_mortar(mi)
	wm.sw.shroud(mi, Vector2(0.0, -150.0))
	wm._mortar_new.erase(wm.sw.uid[mi])                     # as if it had been seen already: only the shroud holds it
	wm.sw.ai_t[mi] = -1.0
	for k in 300: _edge_tick(wm)
	var volleys := int((wm.metrics.threats as Dictionary).get("volley", 0))
	ok(made_m and wm.on_screen(wm.sw.pos[mi]) and volleys == 0, "a shrouded Mortar on screen, its volley due, fires none in 5 s (%d)" % volleys)
	var ww := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1322})
	ww.terrain = null
	var wi := ww.spawn_foe(Content.E.BRUTE, ww.pp + Vector2(0.0, -150.0), 0)
	var made_w := ww.make_warden(wi)
	ww.sw.shroud(wi, Vector2(0.0, -150.0))
	var gi := ww.spawn_foe(Content.E.GRUNT, ww.pp + Vector2(40.0, -150.0), 0)
	ww.sw.set_speed(gi, 0.0)
	var ward_max := 0.0
	for k in 180:
		_edge_tick(ww)
		ward_max = maxf(ward_max, ww.sw.ward_t[gi])
	ww.sw.lift(wi, 0.0)
	for k in 40: _edge_tick(ww)
	ok(made_w and ward_max == 0.0 and ww.sw.ward_t[gi] > 0.0, "a shrouded Warden 40 from a grunt wards it not in 3 s (%.2f at most); lifted, it does (%.2f)" % [ward_max, ww.sw.ward_t[gi]])
	var wsp := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1323})
	wsp.terrain = null
	var pi := wsp.spawn_foe(Content.E.SPITTER, wsp.pp + Vector2(0.0, -200.0), 1)
	wsp.sw.affix[pi] = Content.Aff.ARCANE
	wsp.sw.shroud(pi, Vector2(0.0, -200.0))
	wsp.sw.ai_t[pi] = -1.0
	wsp.sw.arc_t[pi] = 0.0
	for k in 180: _edge_tick(wsp)
	var shots := wsp.eshots.size()
	wsp.sw.lift(pi, 0.0)
	for k in 30: _edge_tick(wsp)
	ok(shots == 0 and wsp.eshots.size() > 0, "a shrouded spitter, an arcane elite with its shot and its orb due, fires nothing in 3 s (%d); lifted, it does (%d)" % [shots, wsp.eshots.size()])

	# ---- the lift: rush_t = CHARGE_T, straight at the hero at spd x CHARGE_K through a crowd (no separation), stopping at contact
	var wl := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1330})
	wl.terrain = null
	var li := wl.spawn_foe(Content.E.GRUNT, wl.pp + Vector2(0.0, -165.0), 0)
	wl.sw.shroud(li, Vector2(0.0, -165.0))
	for k in 3: wl.spawn_foe(Content.E.GRUNT, wl.pp + Vector2(9.0 * (k - 1), -150.0 + 6.0 * k), 0)      # a crowd in its path
	_edge_tick(wl)
	wl.sw.rush_k = wl.charge_k()                  # _edge_tick does not run the step that hands it over
	wl.lift_foe(li)
	var l_rush := wl.sw.rush_t[li]
	var l_flags := wl.sw.flags[li]
	var p0 := wl.sw.pos[li]
	var d0 := p0.distance_to(wl.pp)
	var axis := (wl.pp - p0).normalized()
	var bend := 0.0
	for k in 30:
		_edge_tick(wl)
		bend = maxf(bend, absf((wl.sw.pos[li] - p0).cross(axis)))
	var drop := d0 - wl.sw.pos[li].distance_to(wl.pp)
	var want := 0.5 * wl.sw.spd[li] * World.CHARGE_K
	ok(l_rush == World.CHARGE_T and (l_flags & Swarm.F_SHROUD) == 0, "lift_foe on a grunt: unshrouded, rush_t %.3f (CHARGE_T)" % l_rush)
	ok(absf(drop - want) <= 0.05 * want and bend < 0.5,
		"its first 0.5 s of charge close %.1f on the hero (0.5 x spd x CHARGE_K = %.1f) along a straight line through a crowd (%.2f off it)" % [drop, want, bend])
	var ci2 := wl.spawn_foe(Content.E.GRUNT, wl.pp + Vector2(60.0, 0.0), 0)
	wl.sw.shroud(ci2, Vector2(60.0, 0.0))
	_edge_tick(wl)
	wl.lift_foe(ci2)
	var steps := 0
	while wl.sw.rush_t[ci2] > 0.0 and steps < 120:
		_edge_tick(wl)
		steps += 1
	var dc := wl.sw.pos[ci2].distance_to(wl.pp)
	var reach := wl.sw.rad[ci2] + World.HERO_R
	ok(wl.sw.rush_t[ci2] == 0.0 and steps * DT < World.CHARGE_T - 0.5 and dc <= reach + 0.01 and dc > reach - 3.0 * wl.sw.spd[ci2] * DT,
		"a grunt lifted 60 from the hero stops its charge at contact, %.2f s after the lift (%.1f from the hero, contact at %.1f)" % [steps * DT, dc, reach])

	# ---- a Mortar at lift: its first volley MORTAR_FIRST (1 s) after the lift, not before; a Firebrand at lift: no rush, its own
	# charge at once (the tear was its warning: no wind-up), and its burning line after
	var wm2 := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1331})
	wm2.terrain = null
	var m2 := wm2.spawn_foe(Content.E.SPITTER, wm2.pp + Vector2(0.0, -165.0), 0)
	wm2.make_mortar(m2)
	wm2.sw.shroud(m2, Vector2(0.0, -165.0))
	for k in 30: _edge_tick(wm2)
	var v_shrouded := int((wm2.metrics.threats as Dictionary).get("volley", 0))
	wm2.lift_foe(m2)
	var first := -1
	for k in 120:
		_edge_tick(wm2)
		if first < 0 and int((wm2.metrics.threats as Dictionary).get("volley", 0)) > 0: first = k + 1
	ok(v_shrouded == 0 and first >= 60 and first <= 61,
		"a Mortar shrouded 0.5 s on screen, then lifted: its first volley %d ticks (%.3f s) after the lift, at 1.0 s + one tick at most and not before" % [first, first * DT])
	var wf := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1332})
	wf.terrain = null
	var f2 := wf.spawn_foe(Content.E.CHARGER, wf.pp + Vector2(0.0, -165.0), 0)
	var made_f := wf.make_firebrand(f2)
	wf.sw.shroud(f2, Vector2(0.0, -165.0))
	for k in 30: _edge_tick(wf)
	var f_ai := wf.sw.ai_s[f2]
	wf.lift_foe(f2)
	var f_rush := wf.sw.rush_t[f2]
	var charging := false
	for k in 2:
		_edge_tick(wf)
		if wf.sw.ai_s[f2] == 2: charging = true
	var flames := 0
	for k in 60:
		_edge_tick(wf)
	for z in wf.teles:
		if z.tag == World.FIRE_TAG: flames += 1
	ok(made_f and f_ai == 0 and f_rush == 0.0 and charging and flames == 1,
		"a Firebrand shrouded 0.5 s does not wind up (ai_s %d); lifted, rush_t %.2f and ai_s 2 within two ticks (%s), then its burning line (%d)" % [f_ai, f_rush, str(charging), flames])

	# ---- ground at lift (review focus 3): a member standing in deep water, in a cliff or inside a solid prop starts its charge on
	# walkable ground clear of props, nearer the hero
	var cases := []
	var wd := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1333})
	var spot := _edge_spot(wd, Terrain.DEEP)
	if spot.is_empty(): ok(false, "a deep water spot for the lift's ground check (none found)")
	else: cases.append([wd, spot[0], spot[1], "in deep water"])
	var wcl := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1334})
	_wall_ray(wcl.terrain, wcl.pp, Vector2(0.0, -1.0), 130.0, 200.0)
	cases.append([wcl, wcl.pp + Vector2(0.0, -165.0), wcl.pp, "in a cliff"])
	var wpr := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1335})
	wpr.terrain.set_test_props(PackedFloat32Array([0.0, -165.0, 30.0, 1.0]))
	cases.append([wpr, Vector2(0.0, -165.0), wpr.pp, "inside a solid prop"])
	for cs in cases:
		var wg: World = cs[0]
		var at: Vector2 = cs[1]
		wg.pp = cs[2]
		var gj := wg.sw.add(Content.E.GRUNT, at, 10.0, 60.0, 11.0, 6.0, 1.0, 0, 0)
		wg.sw.shroud(gj, at - wg.pp)
		var bad_before := not (wg.terrain.passable(at) and wg.terrain.props_clear(at, 11.0))
		wg.lift_foe(gj)
		var q := wg.sw.pos[gj]
		ok(bad_before and wg.terrain.passable(q) and wg.terrain.props_clear(q, wg.sw.rad[gj]) and q.distance_to(wg.pp) < at.distance_to(wg.pp),
			"a member lifted %s starts its charge on walkable ground clear of props, toward the hero (%.0f from it, was %.0f)" % [cs[3], q.distance_to(wg.pp), at.distance_to(wg.pp)])

	# ---- the harness: bal_sim's count_onscreen counts a shrouded foe on screen; count_shroud counts it as shrouded, until it lifts
	var BS: GDScript = load("res://tests/bal_sim.gd")
	var wh := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1336})
	wh.terrain = null
	var hi := wh.spawn_foe(Content.E.GRUNT, wh.pp + Vector2(0.0, -165.0), 0)
	wh.sw.shroud(hi, Vector2(0.0, -165.0))
	var on_n: int = BS.count_onscreen(wh)
	var sh_n: int = BS.count_shroud(wh)
	wh.sw.lift(hi, 0.0)
	var sh_lifted: int = BS.count_shroud(wh)
	ok(on_n == 1 and sh_n == 1 and sh_lifted == 0, "bal_sim counts a shrouded foe on screen (%d) and as shrouded (%d); lifted, not shrouded (%d)" % [on_n, sh_n, sh_lifted])
	_edge_row_tests()

## The living members of tear tr (swarm indices).
func _tear_members(w: World, tr: World.Tear) -> Array[int]:
	var out: Array[int] = []
	for u in tr.uids:
		var i := w.sw.index_of(u)
		if i >= 0 and w.sw.hp[i] > 0.0: out.append(i)
	return out

## The shrouded foes' offsets from the hero.
func _shroud_offs(w: World) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in w.sw.n:
		if (w.sw.flags[i] & Swarm.F_SHROUD) != 0: out.append(w.sw.off[i])
	return out

## Row slots near the line y = y0 (within 0.5): [count, largest |x|, smallest gap between x-sorted neighbours, mean x].
func _row_line(slots: PackedVector2Array, y0: float) -> Array:
	var xs: Array[float] = []
	for q in slots:
		if absf(q.y - y0) <= 0.5: xs.append(q.x)
	xs.sort()
	var xmax := 0.0
	var gap := INF
	var mean := 0.0
	for k in xs.size():
		xmax = maxf(xmax, absf(xs[k]))
		mean += xs[k] / xs.size()
		if k > 0: gap = minf(gap, xs[k] - xs[k - 1])
	return [xs.size(), xmax, gap, mean]

## How far q stands inside the convex polygon poly: the least distance to its edges' lines, negative outside.
func _open_inside(poly: PackedVector2Array, q: Vector2) -> float:
	var c := Vector2.ZERO
	for p in poly: c += p / poly.size()
	var best := INF
	for i in poly.size():
		var a := poly[i]
		var e := poly[(i + 1) % poly.size()] - a
		var n := Vector2(e.y, -e.x).normalized()
		if n.dot(a - c) < 0.0: n = -n
		best = minf(best, (a - q).dot(n))
	return best

## Task 5 (0.13 goal 1, "Classic 2D view"): the wall in the 2D view: the shroud bit in the uploaded flags, the tear strip's outline
## (seeded by the tear, within the strip's reach of its segment) and the lift flash at most 0.3 of full with Reduce flashing.
func _edge_2d_tests() -> void:
	print("== 0.13: the wall in the Classic 2D view")
	var wr := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1500})
	wr.terrain = null
	wr.t = 250.0
	wr.director.next_t = 1.0e9
	var made := wr.spawn_row(8, Vector2.UP)
	var sv := SubViewport.new()
	sv.size = Vector2i(1560, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sv)
	var wv := WorldView.new()
	sv.add_child(wv)
	wv.bind(wr)
	await get_tree().process_frame
	await get_tree().process_frame
	var plain := wr.spawn_foe(Content.E.GRUNT, wr.pp + Vector2(60.0, 40.0), 0)
	wv._upload_swarm(false)
	var shrouded := 0
	for i in wr.sw.n:
		if (wr.sw.flags[i] & Swarm.F_SHROUD) != 0: shrouded += 1
	var lit := 0
	var unlit := 0
	var plain_p := wr.sw.pos[plain] if plain >= 0 else Vector2.INF
	var plain_flags := -1                                     # the plain grunt's own uploaded instance (found by its position)
	for j in wv.swarm_mm.multimesh.visible_instance_count:
		if (int(wv._buf[j * 16 + 15]) & 128) != 0: lit += 1
		else: unlit += 1
		if Vector2(wv._buf[j * 16 + 3], wv._buf[j * 16 + 7]).distance_to(plain_p) < 0.01: plain_flags = int(wv._buf[j * 16 + 15])
	ok(made == 8 and shrouded == 8 and lit == 8 and unlit >= 1 and plain_flags >= 0 and (plain_flags & 128) == 0,
		"2D view: every shrouded member's uploaded flags have bit 7 (%d of %d), an unshrouded foe's do not (%d; the plain grunt's own: %d)" % [lit, shrouded, unlit,
		plain_flags])
	ok(wr.tears.size() == 1, "2D view: the row has one tear (%d)" % wr.tears.size())
	var tr: World.Tear = wr.tears[0]
	wr.t = tr.born + World.TEAR_OPEN * 0.6
	var p1 := WorldView.tear_points(wr, tr)
	var p2 := WorldView.tear_points(wr, tr)
	var worst := 0.0
	for q in p1:
		var cp := Geometry2D.get_closest_point_to_segment(q, wr.pp + tr.a, wr.pp + tr.b)
		worst = maxf(worst, q.distance_to(cp))
	ok(not p1.is_empty() and p1 == p2 and worst <= TearStrips.HALF_W + 20.0,
		"2D view: tear_points gives %d points, the same twice, at most %.1f from the segment (limit %.0f)" % [p1.size(), worst, TearStrips.HALF_W + 20.0])
	var fx := World.Tear.new()
	fx.fixed = true
	fx.a = wr.pp + Vector2(-200.0, 120.0)
	fx.b = wr.pp + Vector2(150.0, 60.0)
	fx.born = wr.t - World.TEAR_OPEN
	fx.lift = wr.t + 5.0
	var pf := WorldView.tear_points(wr, fx)
	var worst_f := 0.0
	for q in pf:
		var cp := Geometry2D.get_closest_point_to_segment(q, fx.a, fx.b)
		worst_f = maxf(worst_f, q.distance_to(cp))
	wr.pp += Vector2(300.0, 0.0)
	ok(not pf.is_empty() and WorldView.tear_points(wr, fx) == pf and worst_f <= TearStrips.HALF_W + 20.0,
		"2D view: a fixed tear stays at its world points when the hero moves (%d points, at most %.1f from its segment)" % [pf.size(), worst_f])
	wr.pp -= Vector2(300.0, 0.0)
	# the flash: starts at the lift, at most FLASH_MAX_A opaque, at most 0.3 of that with Reduce flashing, and the strip does not widen
	wr.t = tr.lift
	var full := WorldView.tear_flash(wr, tr, false)
	var calm := WorldView.tear_flash(wr, tr, true)
	wr.t = tr.lift - 0.5
	var before := WorldView.tear_flash(wr, tr, false)
	ok(full.a > 0.0 and full.a <= TearStrips.FLASH_MAX_A + 1.0e-6 and calm.a <= 0.3 * full.a + 1.0e-6 and before.a == 0.0,
		"2D view: the lift flash is %.2f opaque at the lift (at most 0.6), %.2f with Reduce flashing, none before" % [full.a, calm.a])
	wr.t = tr.lift
	var w_lift := 0.0
	for q in WorldView.tear_points(wr, tr): w_lift = maxf(w_lift, absf((q - (wr.pp + tr.a)).cross((tr.b - tr.a).normalized())))
	ok(w_lift <= TearStrips.HALF_W + TearStrips.JAG + 1.0e-3, "2D view: the lift does not widen the strip (%.1f from the line at most)" % w_lift)
	var sh := FileAccess.get_file_as_string("res://shaders/swarm.gdshader")
	ok(sh.contains("shroud") and sh.contains("128 shrouded"), "swarm.gdshader: bit 128 is the shroud and the bits comment says so")
	sv.queue_free()
	await get_tree().process_frame

## Task 3 (0.13 goal 1, "When", "Which packs", "Where"): from EDGE_T in Acts II-V the supply's packs land as rows GATHER_IN inside a
## long edge of the open view (the view minus the top HUD row and a bottom thumb band), shrouded behind one rift tear a row,
## and lift hold_s() later. The headless 16:9 rectangle's half extents are 557.81 x 313.77.
## Task 4 (0.13 goal 1): the 3D view's side of the wall (open view, shroud bit, tear strips) and how the coach and How to play teach it.
func _edge_view_tests() -> void:
	print("== 0.13: the wall in the 3D view, and teaching it")
	ok(Swarm.shader_flags(Swarm.F_SHROUD) == 128 and Swarm.shader_flags(Swarm.F_ELITE | Swarm.F_SHROUD) == 129
		and Swarm.shader_flags(Swarm.F_RIFTG | Swarm.F_BOSS) == 2 and Swarm.shader_flags(Swarm.F_ALLY) == 64,
		"shader_flags: the shroud is bit 7, F_RIFTG never reaches it")
	var rays := WorldView3D.open_rays(Vector2(2340, 1080), 300.0)
	ok(rays.size() == 4 and rays[0].is_equal_approx(Vector2(0, 300)) and rays[1].is_equal_approx(Vector2(2340, 300))
		and rays[2].is_equal_approx(Vector2(2340, 950.4)) and rays[3].is_equal_approx(Vector2(0, 950.4)), "open_rays(2340 x 1080, 300) is the screen cut at the top row and 12% off the bottom")
	var half := TearStrips.flash_alpha(0.5, false)
	ok(half > 0.0 and TearStrips.flash_alpha(0.5, true) <= 0.3 * half + 1.0e-6 and TearStrips.flash_alpha(0.0, false) == 1.0
		and TearStrips.flash_alpha(-1.0, false) == 0.0 and TearStrips.flash_alpha(1.0, false) == 0.0,
		"the lift flash: full at the lift, gone when closed, at most 0.3 of full with Reduce flashing (%.2f)" % half)

	# ---- fix round 1: the flash is a partial violet-white wash with no widening; the shroud darkens
	var fc_full := TearStrips.flash_color(TearStrips.flash_alpha(0.0, false))
	var fc_calm := TearStrips.flash_color(TearStrips.flash_alpha(0.0, true))
	ok(fc_full.a <= 0.6 + 1.0e-6 and fc_full.a > 0.0 and fc_calm.a <= 0.3 * fc_full.a + 1.0e-6 and fc_full.b > fc_full.r and fc_full.r < 0.9,
		"the lift flash at the lift tick: violet-white, alpha %.2f (at most 0.6), %.2f with Reduce flashing" % [fc_full.a, fc_calm.a])
	ok(is_equal_approx(TearStrips.half_width(1.0, 1.0, 1.0 - 0.0), TearStrips.half_width(1.0, 1.0, 1.0)) and TearStrips.half_width(1.0, 1.0, 1.0) == TearStrips.HALF_W
		and TearStrips.half_width(1.0, 1.0, 0.5) < TearStrips.HALF_W, "no width boost at the lift tick (half width %.1f = the open one); it narrows as it closes" % TearStrips.half_width(1.0, 1.0, 1.0))
	var fsh := FileAccess.get_file_as_string("res://shaders/3d/foe.gdshader")
	var si := fsh.find("if (shroud) {")
	var sline := fsh.substr(si, fsh.find("\n", si) - si) if si >= 0 else ""
	var kf := sline.substr(sline.find("base *= ") + 8, 4).to_float() if sline.contains("base *= ") else 1.0
	ok(si >= 0 and kf <= 0.35 and fsh.contains("&& !shroud) em += rim_col") and not sline.contains("0.06"),
		"foe.gdshader: a shrouded foe's base is x%.2f, the act rim skips it and the violet rim is edge-only (fresnel squared)" % kf)

	# ---- the coach
	ok(Coach.STEPS.has("tear") and Coach.CONTEXT.has("tear") and not Coach.ORDER.has("tear")
		and Coach.STEPS.tear.touch == "Foes gather in rift tears at the edge. They charge when the tear closes."
		and Coach.STEPS.tear.keys == Coach.STEPS.tear.touch, "Coach step tear: in STEPS and CONTEXT, not ORDER, with the spec's words")
	var wo := Coach.walk_order()
	var seen := {}
	var dup := false
	for id in wo:
		if seen.has(id): dup = true
		seen[id] = true
	ok(not dup and wo.slice(0, Coach.CONTEXT.size()) == Coach.CONTEXT and wo.size() == seen.size() and Coach.ORDER.all(func(id): return seen.has(id)),
		"walk_order: CONTEXT first, then the rest of ORDER, no step twice")
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	var wc := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1400})
	var c := Coach.new()
	var sv := SubViewport.new()
	sv.size = Vector2i(1280, 720)
	add_child(sv)
	sv.add_child(c)
	c.bind(wc, null)
	wc.terrain = null
	wc.t = 320.0
	c.tick(0.1)
	ok(not wc.tears.is_empty() == false and c._ready_for("tear", Save.data) == false, "no tear on screen: the tear step is not ready")
	wc.spawn_row(10, Vector2.UP)
	ok(c._ready_for("tear", Save.data), "a tear on screen: the tear step is ready")
	c.active = "tear"
	ok(c._done("tear") == false, "the tear step is still up before INFO_T")
	c.shown_t = Coach.INFO_T + 0.1
	ok(c._done("tear"), "and done after INFO_T")
	# M4: a tip left waiting by the landscape band shows again once the view turns portrait, and its time runs
	c.active = "goal"
	c.shown_t = 0.0
	c._on = true
	c._fits = false
	sv.size = Vector2i(720, 1280)
	c._avoid(null, null)
	c.tick(1.0)
	ok(c._fits and absf(c.shown_t - 1.0) < 1.0e-4 and c._panel.visible, "M4: turned portrait, a waiting tip fits again and its shown_t runs (%.2f)" % c.shown_t)
	c.unbind()
	sv.queue_free()
	# a profile that finished the whole drill still gets the tear tip once, and nothing else; one that has seen it gets no coach
	Save.data = Save.defaults()
	var dd: Dictionary = Save.data
	for id in Coach.ORDER: Coach.mark(dd, id)
	Coach.mark(dd, Coach.LEVELUP)
	var cfg := {"mode": "campaign", "stage": 4}
	var wd := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1401})
	wd.terrain = null
	wd.t = 320.0
	var cd := Coach.new()
	cd.bind(wd, null)
	var shows := {}
	var started := Coach.active_for(cfg, dd)
	for k in 40:
		cd.tick(0.5)
		if cd.active != "": shows[cd.active] = true
	ok(started and shows.is_empty(), "a finished drill with no tear seen: the coach starts, and shows nothing before a tear")
	wd.spawn_row(10, Vector2.UP)
	for k in 12:
		cd.tick(0.5)
		if cd.active != "": shows[cd.active] = true
	ok(shows.keys() == ["tear"] and cd.active == "tear", "...then exactly the tear tip at the first tear (%s)" % str(shows.keys()))
	cd.unbind()
	cd.free()
	Coach.mark(dd, "tear")
	ok(not Coach.active_for(cfg, dd) and Coach.remaining(dd).is_empty(), "every step and the tear tip done: the coach does not start")
	var dn := Save.defaults()
	ok(not (Coach.ORDER.has("tear")) and Coach.remaining(dn).has("tear"), "a new profile's drill order is unchanged (tear stays out of ORDER)")
	Save.data = keep

	# ---- How to play
	var rt := CampPages.HOW_TO.filter(func(e): return e[0] == "Rift tears")
	var ti: Array = CampPages.HOW_TO.map(func(e): return e[0])
	ok(rt.size() == 1 and rt[0][1] == "Foes gather in rift tears at the edge. They charge when the tear closes." and ti.find("Rift tears") == ti.find("Lockdowns") + 1,
		"How to play: a Rift tears row with the spec's words, after Lockdowns")

	# ---- a 3D run in the app: Act V at 4:10 with a row standing
	var sv2: Node = get_node("/root/Save")
	var keep2: Dictionary = sv2.data
	sv2.data = sv2.defaults()
	sv2.data.options.sound = false
	sv2.data.intro_seen = true
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	await get_tree().process_frame
	Entitlement.set_dev_unlock(true)
	mn.start({"mode": "campaign", "stage": 4})
	Entitlement.set_dev_unlock(false)
	var w: World = mn.world
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	w.need = 1.0e12
	w.weapons.clear()
	w.t = 250.0
	w.director.next_t = 1.0e9
	for f in 2: await get_tree().process_frame
	var V: WorldView3D = mn.view3d
	# An empty field first: the jump to 4:10 makes the supply send a row on main's very first tick, before the view has cast its
	# rays into open_poly, so its slots lie outside the real view (some beyond the view's cull radius, which the view rightly never draws).
	for i in range(w.sw.n - 1, -1, -1): w.sw.remove(i)
	w.tears.clear()
	var made := w.spawn_row(8, Vector2.UP)
	for f in 3: await get_tree().process_frame
	var cut := PackedVector2Array([w.view_poly[0].lerp(w.view_poly[3], World.OPEN_TOP), w.view_poly[1].lerp(w.view_poly[2], World.OPEN_TOP),
		w.view_poly[1].lerp(w.view_poly[2], 1.0 - World.OPEN_BOTTOM), w.view_poly[0].lerp(w.view_poly[3], 1.0 - World.OPEN_BOTTOM)])
	var differs := false
	var bb := Rect2(w.view_poly[0], Vector2.ZERO)
	for q in w.view_poly: bb = bb.expand(q)
	bb = bb.grow(0.5)
	var inside := true
	for k in 4:
		if w.open_poly[k].distance_to(cut[k]) > 0.5: differs = true
		if not bb.has_point(w.open_poly[k]): inside = false
	ok(made == 8 and w.open_poly.size() == 4 and differs and inside, "3D run: the open view comes from the view's own rays, not the share cut, and lies inside the view")
	# Freeze main and the view: on the wall clock a tick (the supply's next row, a row's lift) can land after the view's last upload,
	# or several in one frame, and the sim's count and the uploaded buffer differ by a member or two under load. One tick and one
	# view update by hand, then both are counted from the same state (the tear strips below read that state too).
	mn.set_process(false)
	V.set_process(false)
	_fury_ticks(w, 1)
	V.alpha = 1.0
	V._process(FixedStep.STEP)
	var shrouded := 0
	for i in w.sw.n:
		if (w.sw.flags[i] & Swarm.F_SHROUD) != 0: shrouded += 1
	var lit := 0
	for k in V._fbk.size():
		var buf: PackedFloat32Array = V._fbk[k]
		for j in V._foe_n[k]:
			if (int(buf[j * WorldView3D.FOE_STRIDE + 19]) & 128) != 0: lit += 1
	ok(shrouded > 0 and lit == shrouded, "3D run: every shrouded member's flag float has bit 7 set (%d of %d)" % [lit, shrouded])
	ok(not w.tears.is_empty() and V.tear_strips.strips == w.tears.size(), "3D run: TearStrips holds one strip per tear (%d)" % V.tear_strips.strips)
	mn._free_world()
	mn.queue_free()
	await get_tree().process_frame
	sv2.data = keep2

## R12 (0.13 final review, F1): main.tscn held sideways, on a 2340 x 1080 phone (a 1560 x 720 canvas) or a 2048 x 1536 tablet
## (1280 x 960; the headless window is 64 x 64 otherwise, a square canvas), with main, its view, the HUD and the coach stopped and
## driven by hand (_r12_frame), so a test sets what stands in the top band and nothing moves under it: a fresh profile with the
## tips off (a test binds the coach itself), sound off, the hero unhurt and unarmed, no events, no supply, no Lockdown due, no
## level-ups. The caller puts Save.data back; _r12_end puts the window back.
var _r12_root := Vector2i.ZERO
func _r12_main(stage: int, renderer: int, t: float, sd: int, win: Vector2i = Vector2i(2340, 1080)) -> Node:
	_r12_root = get_tree().root.size
	get_tree().root.size = win
	var sv: Node = get_node("/root/Save")
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.options.renderer = renderer
	sv.data.intro_seen = true
	sv.data.tutorial.on = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	await get_tree().process_frame
	Entitlement.set_dev_unlock(true)
	mn.start({"mode": "campaign", "stage": stage, "seed": sd})
	Entitlement.set_dev_unlock(false)
	var w: World = mn.world
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	w.need = 1.0e12
	w.weapons.clear()
	w.t = t
	w.director.next_t = 1.0e9
	w.spawn_acc = -1.0e9
	w.lockdown._next = -1
	for n: Node in [mn, mn.hud, mn.coach, mn.voice_dir, _r12_view(mn)]: n.set_process(false)
	mn.subtitles.bind(null)                                   # only the test's own lines reach the subtitle
	for f in 4: await get_tree().process_frame
	for f in 30: _r12_frame(mn, 1.0 / 60.0)                   # the camera settles on the hero
	for i in range(w.sw.n - 1, -1, -1): w.sw.remove(i)       # an empty field: what the first ticks brought (no frame drew it)
	w.tears.clear()
	for f in 2: await get_tree().process_frame
	mn.hud.banner_time = 0.0                                  # the act's opening banner (and any since) gone ...
	_r12_unsay(mn)                                            # ... and its narrated line
	mn.feed_open()
	return mn

## Takes the subtitle down (and any written line queued after it).
func _r12_unsay(mn: Node) -> void:
	var S: Subtitles = mn.subtitles
	S._queue.clear()
	S._left = 0.0
	S._alpha = 0.0
	S._panel.visible = false
	mn.hud.set_subtitle_live(false)

func _r12_view(mn: Node) -> Node:
	return mn.view3d if mn.view3d != null else mn.view

## One frame by hand, in Godot's order: main (it feeds the open view, then ticks), the view, the HUD.
func _r12_frame(mn: Node, dt: float) -> void:
	mn._process(dt)
	_r12_view(mn)._process(dt)
	mn.hud._process(dt)

## Where the world point p is drawn on the canvas (the HUD's own projection: the 3D camera on the ground under p, or the 2D
## canvas transform).
func _r12_drawn(mn: Node, p: Vector2) -> Vector2:
	return mn.hud.project.call(p)

func _r12_end(mn: Node) -> void:
	mn._free_world()
	mn.queue_free()
	get_tree().root.size = _r12_root
	await get_tree().process_frame

## A row of 10 from above, as the supply sends one: [its tear (null when every member went off screen), every new foe's uid].
func _r12_row(w: World) -> Array:
	var n0 := w.sw.n
	var nt := w.tears.size()
	w.spawn_row(10, Vector2.UP)
	var uids: Array = []
	for i in range(n0, w.sw.n): uids.append(w.sw.uid[i])
	return [w.tears[w.tears.size() - 1] if w.tears.size() > nt else null, uids]

## Where the row's foes are drawn on the canvas: x, how many stand in its slots (its tear's members); y, how many of those are
## drawn at or above y1; z, how many of all its foes (a member with no slot takes the off-screen pack's path) are drawn in the
## band, the canvas's full width from y0 (the top row's foot) to y1. An off-screen pack member can be drawn at the very top of
## the canvas, behind the top row: the 3D ground there lies under the plane the sim's view is cut on.
func _r12_row_drawn(mn: Node, row: Array, y0: float, y1: float) -> Vector3i:
	var w: World = mn.world
	var band := Rect2(0.0, y0, mn.hud.get_viewport_rect().size.x, y1 - y0)
	var slot := 0
	var above := 0
	var in_band := 0
	for u in row[1]:
		var i := w.sw.index_of(u)
		if i < 0: continue
		var dp := _r12_drawn(mn, w.sw.pos[i])
		if band.has_point(dp): in_band += 1
		if row[0] != null and (row[0] as World.Tear).uids.has(u):
			slot += 1
			if dp.y <= y1: above += 1
	return Vector3i(slot, above, in_band)

## Where a tear's standing members are drawn on the canvas.
func _r12_members(mn: Node, tr: World.Tear) -> PackedVector2Array:
	var out := PackedVector2Array()
	var w: World = mn.world
	for u in tr.uids:
		var i := w.sw.index_of(u)
		if i >= 0: out.append(_r12_drawn(mn, w.sw.pos[i]))
	return out

## Takes a row away: its foes and its tear. The tests drop a row before the engine draws a frame: Classic 2D draws a tear's
## strip with quads that close to a point at its ends, which the engine's triangulation can report as invalid (an existing 2D
## draw item, left as it is in this wave).
func _r12_drop(mn: Node, row: Array) -> void:
	var w: World = mn.world
	for u in row[1]:
		var i := w.sw.index_of(u)
		if i >= 0: w.sw.remove(i)
	if row[0] != null: w.tears.erase(row[0])

## R12 a and c in the app, the 3D view (phone and tablet) and Classic 2D (tablet: on a phone its top rows never stand, the
## open view's top edge too near the hero for HERO_CLEAR): a row that comes while a banner, a subtitle or the coach's tip is up
## in the band stands under it, or, where that leaves no room, lands off screen; none of its foes is drawn in the band. A banner
## that comes while a row stands in the band hangs compact; a tip waits, hidden, holding its place, so the next row stands
## under that place, and shows when the standing row lifts.
func _r12_edge_tests() -> void:
	print("== R12: rows stand under the text in the top band (3D and Classic 2D)")
	var keep: Dictionary = Save.data
	const LOCK_SUB := "The rift seals you in. Break three waves."
	for cfg in [[0, Vector2i(2340, 1080), "3D phone"], [0, Vector2i(2048, 1536), "3D tablet"], [1, Vector2i(2048, 1536), "Classic 2D tablet"]]:
		var renderer: int = cfg[0]
		var mn: Node = await _r12_main(4, renderer, 250.0, 1520 + renderer, cfg[1])
		var w: World = mn.world
		var H: Hud = mn.hud
		var C: Coach = mn.coach
		var V: Node = _r12_view(mn)
		var vw: String = cfg[2]
		var vs := H.get_viewport_rect().size
		var trb := Hud.top_row_bottom(H._safe)
		var foot0 := H.band_foot()
		ok(vs.x > vs.y and absf(foot0 - trb) < 0.01 and (renderer == 0) == (mn.view3d != null) and V.open_top_px == trb,
			"%s (%s): held sideways with nothing up in the band, the band's foot is the top row's (%.1f, %.1f) and main feeds it to the view" % [vw, str(vs), foot0, trb])
		var covered := 0                                          # the cases where the text covers rows placed from the top row alone
		var under := 0                                            # ... and where a row stands on screen under the text
		for what in ["banner", "subtitle", "two-line subtitle", "tip"]:
			match what:
				"banner": w.banner.emit("Lockdown", LOCK_SUB, Content.WARN)        # main feeds the open view on it (_on_banner)
				"subtitle": mn.subtitles.exchange([["Captain Brask", Color("cfe8c0"), "Hold here. They gather at the edge, then charge.", 3.0]])
				"two-line subtitle": mn.subtitles.exchange([["Captain Brask", Color("cfe8c0"),
					"Hold here. They gather in the tears at the edge of what you can see, and when a tear closes they all charge at once.", 3.0]])
				"tip":
					C.bind(w, mn.touch)
					C.active = "goal"
					C._show_panel(Coach.prompt("goal", false, w))
			for f in 2: await get_tree().process_frame             # the panels' sizes settle (the subtitle runs its own clock)
			if what == "tip": C._avoid(mn.subtitles._panel, H)
			mn.feed_open()
			var foot := H.band_foot()
			# as before R12: the open view from the top row alone puts row slots in the band
			V.open_top_px = trb
			V.push_open()
			var old_in := 0
			for q in w.row_slots(10, 12.0, Vector2.UP):
				var dq := _r12_drawn(mn, w.pp + q)
				if dq.y <= foot: old_in += 1
			mn.feed_open()
			var room := not w.row_slots(10, 12.0, Vector2.UP).is_empty()
			var row := _r12_row(w)
			var d := _r12_row_drawn(mn, row, trb, foot)
			ok(foot > trb + 20.0 and d.y == 0 and d.z == 0 and (d.x >= 5) == room,
				"%s: a row under a live %s (the band's foot %.0f, the top row's %.0f): %d stand in slots (%s), %d of them drawn at or above the foot, %d of its foes drawn in the band (0, 0); from the top row alone %d of its slots stood in the band" % [vw,
				what, foot, trb, d.x, "under the text" if room else "no room: the row lands off screen", d.y, d.z, old_in])
			if old_in > 0: covered += 1
			if room and d.x >= 5: under += 1
			_r12_drop(mn, row)
			match what:
				"banner": H.banner_time = 0.0
				"tip": C.unbind()
				_: _r12_unsay(mn)
			mn.feed_open()
		ok(covered >= 3 and (under >= 1 or vw == "3D phone"),
			"%s: in %d of the 4 cases the text covered rows placed from the top row alone (as before R12); in %d a row stood on screen under the text (a phone's band leaves a 3D top row no room)" % [vw,
			covered, under])
		# R12 c: a row stands in the band's room (it came with nothing up); a banner then hangs compact, its sub-line a toast. The
		# tip's panel is laid out first, nothing standing: no frame is drawn while a row stands here (see _r12_drop).
		var tip := Coach.prompt("goal", false, w)
		C.bind(w, mn.touch)
		C.active = "goal"
		C._show_panel(tip)
		for f in 2: await get_tree().process_frame
		C.unbind()
		mn.feed_open()
		var foot1 := H.band_foot()
		var row1 := _r12_row(w)
		var stood := _r12_row_drawn(mn, row1, trb, foot1)
		var in_room := H.row_in_band(trb + Subtitles.BAND_GAP, trb + 110.0)
		w.banner.emit("Lockdown", LOCK_SUB, Content.WARN)
		var toast := H.toasts.get_children().any(func(ch): return String(ch.get_meta("base", "")) == LOCK_SUB)
		ok(absf(foot1 - trb) < 0.01 and row1[0] != null and stood.x >= 5 and in_room and H._compacted and not H.banner_s.visible and toast,
			"%s: a banner that comes while a row stands in the band (%d foes on screen) hangs compact (%s), its sub-line a toast (%s)" % [vw, stood.x, str(H._compacted), str(toast)])
		H.banner_time = 0.0
		mn.feed_open()
		# ... and the tip waits, hidden, holding its place; the next row stands under that place; the tip shows when the first lifts
		C.bind(w, mn.touch)
		C.active = "goal"
		C._show_panel(tip)
		C._avoid(mn.subtitles._panel, H)
		var held := C._panel.position.y + C._panel.size.y
		var waits := C.row_wait and not C._panel.visible and not C._fits and absf(C.band_foot() - held) < 0.01 and absf(H.band_foot() - held) < 0.01
		mn.feed_open()
		var room2 := not w.row_slots(10, 12.0, Vector2.UP).is_empty()
		var row2 := _r12_row(w)
		var d2 := _r12_row_drawn(mn, row2, trb, held)
		ok(waits and d2.y == 0 and d2.z == 0 and (d2.x >= 5) == room2,
			"%s: a tip that comes while a row stands where it would sit waits, hidden, its place held (foot %.0f); a row that comes meanwhile: %d stand in slots (%s), %d at or above that place, %d of its foes drawn in the band (0, 0)" % [vw,
			held, d2.x, "under it" if room2 else "no room: off screen", d2.y, d2.z])
		_r12_drop(mn, row1)
		C._avoid(mn.subtitles._panel, H)
		ok(not C.row_wait and C._panel.visible and C._fits and absf(C._panel.position.y + C._panel.size.y - held) < 0.01,
			"%s: and it shows in its place once the standing row lifts (the row that came under it does not hold it)" % vw)
		_r12_drop(mn, row2)
		C.unbind()
		await _r12_end(mn)
	Save.data = keep

## R12 b in the app: a Lockdown's banner and its first breaches come on the same tick, and main feeds the open view on the banner
## (main._on_banner), so every breach of wave 1 is drawn on the screen under the banner: 12 Act III starts in the 3D view. The
## same draws unturned would have hidden one in some of them.
func _r12_breach_tests() -> void:
	print("== R12: a Lockdown's first breaches show under its banner")
	var keep: Dictionary = Save.data
	var mn: Node = await _r12_main(2, 0, 200.0, 1530)
	var w: World = mn.world
	var H: Hud = mn.hud
	var LK := w.lockdown
	var vs := H.get_viewport_rect().size
	var trb := Hud.top_row_bottom(H._safe)
	var bad := 0
	var n_b := 0
	var raw_hid := 0
	var foot_min := INF
	var low := INF
	var nearer := 0
	var near_min := INF
	for j in 12:
		H.banner_time = 0.0
		mn.feed_open()
		var s0 := w.rng.state
		LK.start(w)
		var foot := H.band_foot()
		foot_min = minf(foot_min, foot)
		var shown := Rect2(0.0, foot, vs.x, vs.y * (1.0 - World.OPEN_BOTTOM) - foot)
		for bp in LK.breaches:
			n_b += 1
			if bp.distance_to(LK.center) < LK.r - Lockdown.SPAWN_IN - 1.0: nearer += 1
			near_min = minf(near_min, bp.distance_to(LK.center))
			var dp := _r12_drawn(mn, bp)
			low = minf(low, dp.y - foot)
			if not shown.has_point(dp): bad += 1
		var rr := RandomNumberGenerator.new()                     # the same draws, unturned
		rr.state = s0
		var n := LK.breaches.size()
		var sh := PackedFloat32Array()
		var sum := 0.0
		for k in n:
			sh.append(rr.randf() + 0.001)
			sum += sh[k]
		var a := rr.randf() * TAU
		var hid := false
		for k in n:
			if not shown.has_point(_r12_drawn(mn, LK._inner(w, Vector2.from_angle(a), LK.r - Lockdown.SPAWN_IN, 0.0))): hid = true
			a += deg_to_rad(Lockdown.BREACH_SEP) + (TAU - n * deg_to_rad(Lockdown.BREACH_SEP)) * sh[k] / sum
		if hid: raw_hid += 1
		LK.stop(w, false)
		w.tears.clear()
		_r12_frame(mn, 1.0 / 60.0)
	ok(n_b == 36 and bad == 0 and foot_min > trb + 40.0 and raw_hid > 0,
		"12 Act III Lockdowns: all %d first-wave breaches drawn on the screen under the LOCKDOWN banner (foot %.0f at least; the nearest %.1f under it), %d not; drawn unturned, %d of the 12 would hide one; %d stand nearer the centre than r - 30 (%.0f), the nearest %.0f from it" % [n_b,
		foot_min, low, bad, raw_hid, nearer, LK.r - Lockdown.SPAWN_IN, near_min])
	await _r12_end(mn)
	Save.data = keep

## R12 d in the app: "<boss> rages" is held ROAR_T, so it has gone (its last BANNER_CLEAR s, under a fifth opaque) when the
## roar ends and the turn's rows come (Acts II-V): they stand in a clear band, none drawn under a visible banner. Act II, the 3D
## view, driven by hand.
func _r12_turn_tests() -> void:
	print("== R12: the turn's rows come in a clear band")
	const DT := 1.0 / 60.0
	var keep: Dictionary = Save.data
	var mn: Node = await _r12_main(1, 0, 300.0, 1540)
	var w: World = mn.world
	var H: Hud = mn.hud
	var vs := H.get_viewport_rect().size
	var trb := Hud.top_row_bottom(H._safe)
	w.bosses.spawn_stage_boss(false)
	var u: int = w.bosses.stage_uids[0]
	for f in 20: _r12_frame(mn, DT)
	_boss_life(w, u, 0.49)
	var nt := w.tears.size()
	var dur := -1.0
	var b_rect := Rect2()
	var rows_f := -1
	var t_left := INF
	var alpha := INF
	var foot := INF
	var drawn := PackedVector2Array()
	for f in 240:
		_r12_frame(mn, DT)
		if dur < 0.0 and H.banner_t.text.ends_with("RAGES"):
			dur = H.banner_dur
			b_rect = Rect2(0.0, H.banner_box.position.y, vs.x, H.banner_foot() - H.banner_box.position.y)
		if w.tears.size() > nt:
			rows_f = f
			t_left = H.banner_time
			alpha = H.banner_box.modulate.a
			foot = H.band_foot()
			for k in range(nt, w.tears.size()): drawn.append_array(_r12_members(mn, w.tears[k]))
			break
	var under_b := 0
	var in_band := 0
	for dp in drawn:
		if b_rect.has_point(dp): under_b += 1
		if dp.y >= 0.0 and dp.y <= trb: in_band += 1
	ok(dur == Bosses.ROAR_T and rows_f > 0 and t_left <= Hud.BANNER_CLEAR and alpha <= 0.2 and absf(foot - trb) < 0.01 and drawn.size() >= 10 and in_band == 0,
		"\"Cindermaw rages\" is held %.1f s (ROAR_T); when the turn's rows come (frame %d) it has %.3f s left, %.2f opaque, the band's foot is the top row's (%.0f): %d members on screen, %d in the top row, %d where the banner hung" % [dur,
		rows_f, t_left, alpha, foot, drawn.size(), in_band, under_b])
	await _r12_end(mn)
	Save.data = keep

## A world whose rows stand at the 0.13 start depth (GATHER_IN 30): the geometry tests below pin that algorithm's numbers.
## Task 6 tuned the shipped depth to 52 (docs/BALANCE.md "Goal 1"); one test pins that value and one checks its second ranks.
func _world30(cfg: Dictionary) -> World:
	var w := _world(cfg)
	w.gather_in = 30.0
	return w

func _edge_row_tests() -> void:
	print("== 0.13: rows at the open edge")
	const DT := 1.0 / 60.0
	# GATHER_IN 30 at the start, 52 after Task 6's tuning (docs/BALANCE.md "Goal 1")
	ok(World.EDGE_T == 240.0 and World.GATHER_IN == 52.0 and World.HERO_CLEAR == 140.0 and World.ROW_GAP == 6.0 and World.ROW_CORNER == 40.0
		and World.OPEN_TOP == 136.0 / 720.0 and World.OPEN_BOTTOM == 0.12 and World.OPEN_MID == 0.6 and World.TEAR_OPEN == 0.4 and World.TEAR_CLOSE == 0.2,
		"EDGE_T 240, GATHER_IN 52, HERO_CLEAR 140, ROW_GAP 6, ROW_CORNER 40, OPEN_TOP 136/720, OPEN_BOTTOM 0.12, OPEN_MID 0.6, TEAR_OPEN 0.4, TEAR_CLOSE 0.2")

	# ---- the share cut: the open view is the view minus OPEN_TOP of its height at the top and OPEN_BOTTOM at the bottom
	var wv := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1340})
	wv.terrain = null
	var op := wv.open_poly
	ok(op.size() == 4 and absf(op[0].y + 195.24) <= 0.1 and absf(op[1].y + 195.24) <= 0.1 and absf(op[2].y - 238.47) <= 0.1 and absf(op[3].y - 238.47) <= 0.1
		and absf(op[0].x + 557.81) <= 0.1 and absf(op[1].x - 557.81) <= 0.1 and absf(op[2].x - 557.81) <= 0.1 and absf(op[3].x + 557.81) <= 0.1,
		"the share cut: open_poly %s runs TL, TR, BR, BL from y -195.24 to 238.47 across the full width" % str(op))
	var share := wv.open_poly.duplicate()
	var view := wv.view_poly.duplicate()
	var other := _poly(400.0, 200.0)
	wv.set_open_view(other)
	var took := wv.open_poly == other
	wv.set_open_view(PackedVector2Array([Vector2.ZERO, Vector2(10.0, 0.0), Vector2(0.0, 10.0)]))
	wv.set_open_view(PackedVector2Array([Vector2.ZERO, Vector2(10.0, 0.0), Vector2(20.0, 0.0), Vector2(30.0, 0.0)]))
	var kept := wv.open_poly == other
	wv.set_view(view)
	ok(took and kept and wv.open_poly == share and not wv.view_portrait(),
		"set_open_view replaces open_poly (%s) and ignores 3 points or a zero area (%s); set_view puts the share cut back (%s); 16:9 is landscape" % [str(took), str(kept), str(wv.open_poly == share)])

	# ---- top, bottom, the centre and two ranks (s = 2 x 12 + 6 = 30)
	var top := _row_line(wv.row_slots(10, 12.0, Vector2.UP), -165.24)
	ok(wv.row_slots(10, 12.0, Vector2.UP).size() == 10 and top[0] == 10 and top[2] >= 30.0 - 0.01 and top[1] <= 517.8,
		"top: row_slots(10, 12, UP) gives 10 slots at y -165.24 (%d), neighbours %.2f apart at least, |x| %.2f at most" % [top[0], top[2], top[1]])
	var bot := _row_line(wv.row_slots(10, 12.0, Vector2.DOWN), 208.47)
	var wide := wv.row_slots(30, 12.0, Vector2.DOWN)
	var wide1 := _row_line(wide, 208.47)
	ok(wv.row_slots(10, 12.0, Vector2.DOWN).size() == 10 and bot[0] == 10 and bot[1] <= 334.7 and wide1[0] == 23 and wide1[1] <= 334.7,
		"bottom: row_slots(10, 12, DOWN) gives 10 slots at y 208.47 (%d, |x| %.2f at most); 30 keep to the middle 60%%: 23 on the line, |x| %.2f at most" % [bot[0],
		bot[1], wide1[1]])
	var cen := _row_line(wv.row_slots(5, 12.0, Vector2(1.0, -1.0).normalized()), -165.24)
	ok(cen[0] == 5 and absf(cen[3] - 165.24) <= 1.0, "the centre: row_slots(5, 12, up-right) centres where the ray meets the line, x %.2f (165.24)" % cen[3])
	# two ranks (R3): the second stands s nearer the edge only where a whole body stays inside the open view, its centre at least r
	# inside the open edge. r 12 (s 30) would put its centres on the edge (0 inside), so 80 give the first rank alone; r 8 (s 22)
	# puts them exactly 8 inside, so 120 give two ranks of floor(1035.62 / 22) + 1 = 48
	var two := wv.row_slots(80, 12.0, Vector2.UP)
	var r1 := _row_line(two, -165.24)
	var r2 := _row_line(two, -195.24)
	var two8 := wv.row_slots(120, 8.0, Vector2.UP)
	var r81 := _row_line(two8, -165.24)
	var r82 := _row_line(two8, -187.24)
	var two_far := 0.0
	for q in two + two8: two_far = maxf(two_far, q.length())
	ok(two.size() == 35 and r1[0] == 35 and r2[0] == 0 and two8.size() == 96 and r81[0] == 48 and r82[0] == 48 and two_far < wv.view_r,
		"two ranks (R3): row_slots(80, 12, UP) gives %d at -165.24 and %d on the open edge (35, 0); row_slots(120, 8, UP) gives %d at -165.24 and %d at -187.24 (48, 48); the farthest %.0f from the hero, inside view_r %.0f" % [r1[0],
		r2[0], r81[0], r82[0], two_far, wv.view_r])
	var two18 := wv.row_slots(80, 18.0, Vector2.UP)
	var r18 := _row_line(two18, -165.24)
	ok(two18.size() == 25 and r18[0] == 25, "R3: row_slots(80, 18, UP) gives the first rank alone: %d slots, %d at -165.24 (floor(1035.62 / 42) + 1 = 25)" % [two18.size(), r18[0]])
	# a brute-led pack of 80 (Act V near the boss, where 80 picks hold a brute): the first rank stands, the rest lands off screen
	var wbr := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1353})
	wbr.terrain = null
	wbr.t = 470.0
	var b80 := wbr.spawn_row(80, Vector2.UP)
	var b_r := 0.0
	var b_sh := 0
	var b_on := 0
	for i in wbr.sw.n:
		b_r = maxf(b_r, float(Content.ENEMIES[wbr.sw.kind[i]].r))
		if (wbr.sw.flags[i] & Swarm.F_SHROUD) != 0: b_sh += 1
		elif wbr.on_screen(wbr.sw.pos[i]): b_on += 1
	ok(b80 == 80 and b_r == 18.0 and b_sh == 25 and b_on == 0 and wbr.tears.size() == 1,
		"R3: spawn_row(80, UP) led by a brute (r %.0f): %d shrouded in the first rank (25), the other %d off screen (%d on screen)" % [b_r, b_sh, b80 - b_sh, b_on])
	# review focus 2 (R3): with r 18, in landscape and portrait, from every side and behind a standing row, no slot's centre stands
	# within r of the open view's edges or past them (the top HUD row, the bottom thumb band, the portrait sides)
	var rf_n := 0
	var rf_in := INF
	for hv in [[557.81, 313.77], [313.77, 557.81]]:
		var wrf := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1354})
		wrf.terrain = null
		wrf.set_view(_poly(hv[0], hv[1]))
		for sweep in 2:
			for k in 8:
				for q in wrf.row_slots(80, 18.0, Vector2.from_angle(TAU * k / 8.0)):
					rf_n += 1
					rf_in = minf(rf_in, _open_inside(wrf.open_poly, q))
			for k in 4: wrf.spawn_row(14, Vector2.from_angle(TAU * k / 4.0 + 0.3))      # standing rows: the next pass meets them
	ok(rf_n > 0 and rf_in >= 18.0 - 0.01,
		"R3: %d slots of r 18 in landscape and portrait, every centre at least r inside the open view (%.2f at the nearest)" % [rf_n, rf_in])

	# the shipped depth (GATHER_IN 52 >= 3r + 6 for r 15): bodies of r 12 and r 8 get a second rank, and every centre stays at least r
	# inside the open view (R3); the second rank stands s nearer the edge than the first
	var wsh := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1356})
	wsh.terrain = null
	var sh12 := wsh.row_slots(80, 12.0, Vector2.UP)
	var sh_in := INF
	var sh_ys := {}
	for q in sh12:
		sh_in = minf(sh_in, _open_inside(wsh.open_poly, q))
		sh_ys[snappedf(q.y, 0.01)] = true
	ok(wsh.gather_in == World.GATHER_IN and sh_ys.size() == 2 and sh12.size() > 35 and sh_in >= 12.0 - 0.01,
		"shipped GATHER_IN %.0f: row_slots(80, 12, UP) stands %d slots on %d ranks (more than the 35 of one), every centre at least r inside the open view (%.2f at the nearest)" % [
		World.GATHER_IN, sh12.size(), sh_ys.size(), sh_in])

	# ---- a standing row (grunts at t 0: r 11, s 28, x -126 .. 126 at y -165.24): the next row's slots keep s from its members.
	# r 12 over it: every first-rank slot is taken and its second rank would not fit (R3), so none; shifted up-right, the free
	# half of the first rank stands; r 8 (s 22): the second rank fits, right behind it
	var wsr := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1341})
	wsr.terrain = null
	var first := wsr.spawn_row(10, Vector2.UP)
	var offs := _shroud_offs(wsr)
	var again := wsr.row_slots(10, 12.0, Vector2.UP)
	var aside := wsr.row_slots(10, 12.0, Vector2(1.0, -1.0).normalized())
	var behind := wsr.row_slots(10, 8.0, Vector2.UP)
	var clear := INF
	var clear8 := INF
	for q in again + aside:
		for o in offs: clear = minf(clear, q.distance_to(o))
	for q in behind:
		for o in offs: clear8 = minf(clear8, q.distance_to(o))
	ok(first == 10 and offs.size() == 10 and again.size() == 0 and aside.size() == 5 and clear >= 30.0 - 0.01 and behind.size() == 10
		and _row_line(behind, -187.24)[0] == 10 and clear8 >= 22.0 - 0.01,
		"a standing row of %d: row_slots(10, 12, UP) gives %d slots, up-right %d, none within 30 of its members (%.2f at the nearest); r 8 gives %d behind it, %.2f from it at the nearest" % [offs.size(),
		again.size(), aside.size(), clear, behind.size(), clear8])

	# ---- review focus 2: portrait uses the left and right edges, never the bottom thumb band; a narrow window lands off screen
	var wp := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1342})
	wp.terrain = null
	wp.set_view(_poly(313.77, 557.81))
	var pr := wp.row_slots(10, 12.0, Vector2.RIGHT)
	var px := INF if pr.is_empty() else 0.0
	for q in pr: px = maxf(px, absf(q.x - 283.77))
	var pd := wp.row_slots(10, 12.0, Vector2.DOWN)
	var thumb := wp.open_poly[2].y
	var pd_bad := 0
	var p_near := INF
	for q in pd:
		if absf(absf(q.x) - 283.77) > 0.5 or q.y > thumb - World.ROW_CORNER + 0.5: pd_bad += 1
	for q in pr + pd: p_near = minf(p_near, q.length())
	ok(wp.view_portrait() and pr.size() == 10 and px <= 0.5 and pd.size() == 10 and pd_bad == 0 and p_near >= World.HERO_CLEAR,
		"portrait: RIGHT stands at x 283.77 (%d slots, %.2f off); DOWN stands on a side edge above the thumb band (%d of %d astray); the nearest %.0f from the hero" % [pr.size(),
		px, pd_bad, pd.size(), p_near])
	var wnw := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1343})
	wnw.terrain = null
	var narrow_slots := 0
	for hx in [[150.0, 100.0], [100.0, 300.0]]:
		wnw.set_view(_poly(hx[0], hx[1]))
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2(1.0, -1.0).normalized()]:
			narrow_slots += wnw.row_slots(8, 12.0, d).size()
	wnw.set_view(_poly(150.0, 100.0))
	var n8 := wnw.spawn_row(8, Vector2.UP)
	var on8 := 0
	for i in wnw.sw.n:
		if wnw.on_screen(wnw.sw.pos[i]) or (wnw.sw.flags[i] & Swarm.F_SHROUD) != 0: on8 += 1
	ok(narrow_slots == 0 and n8 == 8 and wnw.sw.n == 8 and on8 == 0 and wnw.tears.is_empty(),
		"a narrow window (150 x 100, and 100 x 300 portrait): no slot (%d); spawn_row(8, UP) lands %d off screen (%d on screen or shrouded), no tear (%d)" % [narrow_slots, n8,
		on8, wnw.tears.size()])

	# ---- the row and its tear: shrouded until lift = born + hold_s(); the tear opens over TEAR_OPEN and closes over TEAR_CLOSE
	var wt := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1344})
	wt.terrain = null
	wt.t = 320.0
	var tn := wt.spawn_row(10, Vector2.UP)
	if wt.tears.size() != 1:
		ok(false, "spawn_row(10, UP) makes one tear (%d)" % wt.tears.size())
	else:
		var tr: World.Tear = wt.tears[0]
		var tm := _tear_members(wt, tr)
		var tsh := 0
		var tr_r := 0.0
		for i in tm:
			if (wt.sw.flags[i] & Swarm.F_SHROUD) != 0: tsh += 1
			tr_r = maxf(tr_r, float(Content.ENEMIES[wt.sw.kind[i]].r))
		var span := tr.a.distance_to(tr.b)
		var want := 9.0 * (2.0 * tr_r + World.ROW_GAP) + 2.0 * tr_r
		ok(tn == 10 and tm.size() == 10 and tsh == 10 and not tr.fixed and tr.born == 320.0 and absf(tr.lift - tr.born - World.HOLD) < 1.0e-6
			and absf(span - want) <= 0.5 and absf(tr.a.y + 165.24) <= 0.5 and absf(tr.b.y + 165.24) <= 0.5 and int(wt.metrics.row_foes) == 10,
			"spawn_row(10, UP): %d members, %d shrouded, one tear from born %.1f to lift %.2f, along the row %.1f long (9s + 2r = %.1f), row_foes %d" % [tm.size(), tsh,
			tr.born, tr.lift, span, want, int(wt.metrics.row_foes)])
		wt.t = tr.born + 0.2
		var ph := wt.tear_phase(tr)
		ok(absf(ph.x - 0.5) < 1.0e-4 and ph.y == 0.0, "tear_phase 0.2 s after born: (%.3f, %.3f), half open and not closing" % [ph.x, ph.y])
		wt.t = tr.lift - 0.01
		wt._step_rows(DT)
		_edge_tick(wt)
		var held := 0
		for i in _tear_members(wt, tr):
			if (wt.sw.flags[i] & Swarm.F_SHROUD) != 0: held += 1
		var ph_open := wt.tear_phase(tr)
		wt.t = tr.lift
		wt._step_rows(DT)
		_edge_tick(wt)
		var still := 0
		var no_rush := 0
		for i in _tear_members(wt, tr):
			if (wt.sw.flags[i] & Swarm.F_SHROUD) != 0: still += 1
			if (wt.sw.flags[i] & Swarm.F_FIREBRAND) == 0 and wt.sw.rush_t[i] <= 0.0: no_rush += 1
		var kept_at_lift := wt.tears.size()
		wt.t = tr.lift + 0.1
		wt._step_rows(DT)
		var ph_mid := wt.tear_phase(tr)
		var kept_mid := wt.tears.size()
		wt.t = tr.lift + World.TEAR_CLOSE + 1.0e-6
		wt._step_rows(DT)
		ok(held == 10 and ph_open == Vector2(1.0, 0.0) and still == 0 and no_rush == 0 and kept_at_lift == 1 and kept_mid == 1 and absf(ph_mid.y - 0.5) < 1.0e-3
			and wt.tears.is_empty(),
			"held to the lift (%d shrouded, tear %s); one tick after it none shrouded (%d), every non-Firebrand charging (%d not); closing at lift + 0.1 (%.2f); gone 0.2 s after (%d)" % [held,
			str(ph_open), still, no_rush, ph_mid.y, wt.tears.size()])

	# ---- the rows ride: every member stays at pp + off while the hero walks 200 units; inside view_r, so the far-ring recycle
	# (past view_r + 280) never takes one
	var wrd := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1345})
	wrd.terrain = null
	var m80 := wrd.spawn_row(80, Vector2.UP)                  # grunts at t 0: r 11, s 28: one rank of floor(1035.62 / 28) + 1 = 37 (R3: no second)
	var sh80 := _shroud_offs(wrd).size()
	var out80 := 0
	for i in wrd.sw.n:
		if (wrd.sw.flags[i] & Swarm.F_SHROUD) == 0 and not wrd.on_screen(wrd.sw.pos[i]): out80 += 1
	var m14 := wrd.spawn_row(14, Vector2.DOWN)
	var ride_offs := _shroud_offs(wrd)
	var ride_far := 0.0
	for o in ride_offs: ride_far = maxf(ride_far, o.length())
	var ride_dev := 0.0
	for k in 120:
		wrd.pp += Vector2(200.0 / 120.0, 0.0)
		_edge_tick(wrd)
		for i in wrd.sw.n:
			if (wrd.sw.flags[i] & Swarm.F_SHROUD) != 0: ride_dev = maxf(ride_dev, wrd.sw.pos[i].distance_to(wrd.pp + wrd.sw.off[i]))
	ok(m80 == 80 and sh80 == 37 and out80 == 43 and m14 == 14 and ride_offs.size() == 51 and ride_far < wrd.view_r and ride_dev <= 0.5 and _shroud_offs(wrd).size() == 51,
		"the rows ride: %d + 14 shrouded (37 + 14; the %d with no slot off screen), the farthest %.0f from the hero (view_r %.0f), %.3f off pp + off at most over 200 units" % [sh80,
		out80, ride_far, wrd.view_r, ride_dev])

	# ---- when: Acts II-V of campaign, Daily and atlas runs, from EDGE_T until the boss
	var node := {"id": 0, "x": 0, "y": 0, "tier": 1, "biome": 1, "mods": [], "kind": "map", "done": false, "open": true}
	var when_bad := ""
	for cfg in [{"mode": "campaign", "stage": 1}, {"mode": "campaign", "stage": 1, "daily": true}, {"mode": "atlas", "node": node}]:
		cfg["hero"] = 0
		cfg["seed"] = 1346
		var wo := _world30(cfg)
		wo.t = World.EDGE_T
		if not (wo.edge_rows_on() and wo.rows_now()): when_bad += " %s%s off at 240" % [cfg.mode, " daily" if wo.daily else ""]
		wo.t = World.EDGE_T - 0.1
		if wo.edge_rows_on() or wo.rows_now(): when_bad += " %s on before 240" % cfg.mode
		wo.t = World.EDGE_T
		wo.boss_spawned = true
		if wo.edge_rows_on() or wo.rows_now(): when_bad += " %s on after the boss" % cfg.mode
	for cfg in [{"mode": "campaign", "stage": 0}, {"mode": "campaign", "stage": 0, "daily": true}, {"mode": "rift", "gr": 1, "stage": 1}, {"mode": "pinnacle", "stage": 4}]:
		cfg["hero"] = 0
		cfg["seed"] = 1346
		var wo := _world30(cfg)
		wo.t = 300.0
		if wo.edge_rows_on() or wo.rows_now(): when_bad += " %s/%d on" % [cfg.mode, wo.stage]
	ok(when_bad == "", "edge_rows_on: stage >= 1 of campaign, Daily and atlas from t 240 until the boss; not stage 0, a rift or the pinnacle%s" % when_bad)

	# ---- the supply: in Act III at t 300 the alive floor's pack and a rate-path pack each come as a row; Act I keeps spawn_pack
	var hook := []
	for st in [2, 0]:
		var wsu := _world30({"mode": "campaign", "stage": st, "hero": 0, "seed": 1347})
		wsu.t = 300.0
		wsu.director.phase = Director.Phase.BUILD
		wsu.director.phase_t = 100.0
		var below := wsu.sw.n < wsu.alive_target()
		wsu._step_supply(DT)
		var floor_tears := wsu.tears.size()
		wsu.director.phase = Director.Phase.RELAX            # the floor rests: the rate path alone
		wsu.front_dir = -wsu.front_dir                       # from the other side, clear of the floor's standing row
		wsu._pack_next = 10
		wsu.spawn_acc = 10.0
		var p0 := wsu.supply_pack_foes
		wsu._spawn_supply(DT)
		hook.append([below, floor_tears, wsu.tears.size() - floor_tears, int(wsu.metrics.row_foes), wsu.supply_pack_foes - p0])
	ok(hook[0][0] and hook[0][1] == 1 and hook[0][2] == 1 and hook[0][3] > 0 and hook[0][4] == 10,
		"Act III at t 300 under alive_target: the floor's pack makes a tear (%d), a rate-path pack of 10 another (%d, %d supply pack foes), row_foes %d" % [hook[0][1],
		hook[0][2], hook[0][4], hook[0][3]])
	ok(hook[1][1] == 0 and hook[1][2] == 0 and hook[1][3] == 0 and hook[1][4] == 10,
		"Act I at t 300: no tears (%d, %d), row_foes %d; its rate-path pack still comes (%d)" % [hook[1][1], hook[1][2], hook[1][3], hook[1][4]])

	# ---- the rate path's single (_pack_next -1, the 20% roll): with rows on it is a row of one, a tear and a shrouded foe, counted
	# in supply_single_foes; at the foe cap it makes no foe and no tear. Act I's single stays the plain off-screen foe.
	var sgl := []
	for st in [2, 0]:
		var wsg := _world30({"mode": "campaign", "stage": st, "hero": 0, "seed": 1357})
		wsg.t = 300.0
		wsg.director.phase = Director.Phase.RELAX
		wsg.swarm_t = 1.0e9                                   # no runner swarm or champion in this tick
		wsg.champions_met = 2
		wsg._pack_next = -1
		wsg.spawn_acc = 1.0
		var n0 := wsg.sw.n
		var s0 := wsg.supply_single_foes
		wsg._spawn_supply(DT)
		var shrouded := 0
		for i in range(n0, wsg.sw.n):
			if (wsg.sw.flags[i] & Swarm.F_SHROUD) != 0: shrouded += 1
		sgl.append([wsg.supply_single_foes - s0, wsg.tears.size(), shrouded, wsg.sw.n - n0])
	var wsc := _world30({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1358})
	wsc.t = 300.0
	wsc.director.phase = Director.Phase.RELAX
	wsc.swarm_t = 1.0e9                                       # no runner swarm: it ignores the cap
	wsc.champions_met = 2
	while wsc.sw.n < wsc.foe_cap(): wsc.spawn_foe(Content.E.GRUNT)
	wsc._pack_next = -1
	wsc.spawn_acc = 1.0
	var sc_n := wsc.sw.n
	wsc._spawn_supply(DT)
	ok(sgl[0][0] == 1 and sgl[0][1] == 1 and sgl[0][2] == 1 and sgl[0][3] == 1 and wsc.supply_single_foes == 0 and wsc.tears.is_empty() and wsc.sw.n == sc_n,
		"a rate-path single in Act III at t 300: %d single counted, %d tear, %d shrouded of %d new foe; at the cap (%d): %d counted, %d tears, %d foes added" % [
		sgl[0][0], sgl[0][1], sgl[0][2], sgl[0][3], wsc.foe_cap(), wsc.supply_single_foes, wsc.tears.size(), wsc.sw.n - sc_n])
	ok(sgl[1][0] == 1 and sgl[1][1] == 0 and sgl[1][2] == 0, "Act I: a single is one plain foe, no tear (%d counted, %d tears, %d shrouded)" % [sgl[1][0], sgl[1][1], sgl[1][2]])

	# ---- review focus 4: at the cap a row comes partly, its tear over only the members that came; capped = false ignores the cap
	var wcap := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1348})
	wcap.terrain = null
	while wcap.sw.n < wcap.foe_cap() - 4: wcap.spawn_foe(Content.E.GRUNT)
	var c4 := wcap.spawn_row(10, Vector2.UP)
	var n_cap := wcap.sw.n
	var c0 := wcap.spawn_row(10, Vector2.UP)
	var c10 := wcap.spawn_row(10, Vector2.DOWN, 1.5, false)         # the clear bottom edge: all 10 have a slot
	if wcap.tears.size() != 2:
		ok(false, "at the cap: a partial row and an uncapped row make two tears (%d)" % wcap.tears.size())
	else:
		var ct: World.Tear = wcap.tears[0]
		var ut: World.Tear = wcap.tears[1]
		var ct_r := 0.0
		for i in _tear_members(wcap, ct): ct_r = maxf(ct_r, float(Content.ENEMIES[wcap.sw.kind[i]].r))
		var c_span := ct.a.distance_to(ct.b)
		var c_want := 3.0 * (2.0 * ct_r + World.ROW_GAP) + 2.0 * ct_r
		ok(c4 == 4 and n_cap == wcap.foe_cap() and ct.uids.size() == 4 and absf(c_span - c_want) <= 0.5 and c0 == 0,
			"foe_cap 4 below n + 10: spawn_row(10, UP) makes %d, its tear over those 4 (%.1f long, 3s + 2r = %.1f); at the cap another makes %d" % [c4, c_span, c_want, c0])
		ok(c10 == 10 and wcap.sw.n == wcap.foe_cap() + 10 and ut.uids.size() == 10 and absf(ut.lift - ut.born - 1.5) < 1.0e-6,
			"capped = false ignores foe_cap: %d more (n %d, cap %d), all shrouded (%d), lifting after the hold given (%.2f s)" % [c10, wcap.sw.n, wcap.foe_cap(),
			ut.uids.size(), ut.lift - ut.born])

	# ---- a row standing when the boss arrives lifts on schedule
	var wba := _lock_world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1349}, Content.STAGE_TIME - 1.0)
	var bn := wba.spawn_row(10, Vector2.UP)
	if wba.tears.size() != 1:
		ok(false, "a row before the boss makes one tear (%d)" % wba.tears.size())
	else:
		var bt: World.Tear = wba.tears[0]
		var b_uids := bt.uids.duplicate()
		var b_lift := bt.lift
		var b_lifted := -1.0
		var boss_at := -1.0
		for k in 240:
			wba.step(DT)
			if boss_at < 0.0 and wba.boss_spawned: boss_at = wba.t
			var sh := 0
			for u in b_uids:
				var i := wba.sw.index_of(u)
				if i >= 0 and (wba.sw.flags[i] & Swarm.F_SHROUD) != 0: sh += 1
			if sh == 0 and b_lifted < 0.0: b_lifted = wba.t
		ok(bn == 10 and boss_at > 0.0 and boss_at < b_lift and b_lifted >= b_lift and b_lifted < b_lift + 1.5 * DT and not wba.edge_rows_on(),
			"a row standing when the boss arrives (%.2f) lifts on schedule: at %.3f (lift %.3f); no rows after the boss" % [boss_at, b_lifted, b_lift])

	# ---- review focus 3: a row over a frozen-then-thawed lake and a wall; at lift every member starts on walkable ground clear of props
	var wg := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1351})
	var T := wg.terrain
	var lake := Vector2.INF
	for rr in range(300, 6000, 32):
		for k in 24:
			var d := Vector2.from_angle(TAU * k / 24.0) * rr
			var h := d + Vector2(0.0, 165.24)
			if T.type_at(d) == Terrain.DEEP and T.passable(h) and T.props_clear(h, World.HERO_R):
				lake = d
				break
		if lake != Vector2.INF: break
	if lake == Vector2.INF:
		ok(false, "a lake 165 above a walkable spot for the ground-at-lift check (none found)")
	else:
		wg.pp = lake + Vector2(0.0, 165.24)
		T.freeze(lake, 200.0, 30.0)
		_wall_ray(T, wg.pp + Vector2(56.0, -165.24), Vector2.RIGHT, 0.0, 60.0)
		var gn := wg.spawn_row(9, Vector2.UP)
		T.frozen.clear()                                       # it thaws while the row stands
		var gt: World.Tear = wg.tears[0] if wg.tears.size() == 1 else null
		var in_lake := 0
		var in_wall := 0
		if gt != null:
			for i in _tear_members(wg, gt):
				var p := wg.sw.pos[i]
				if T.type_at(p) == Terrain.DEEP: in_lake += 1
				elif not (T.passable(p) and T.props_clear(p, wg.sw.rad[i])): in_wall += 1
			wg.t = gt.lift
			wg._step_rows(DT)
		var g_bad := 0
		var g_shroud := 0
		if gt != null:
			for i in _tear_members(wg, gt):
				var q := wg.sw.pos[i]
				if not (T.passable(q) and T.props_clear(q, wg.sw.rad[i])): g_bad += 1
				if (wg.sw.flags[i] & Swarm.F_SHROUD) != 0: g_shroud += 1
		ok(gt != null and gn == 9 and in_lake >= 1 and in_wall >= 1 and g_bad == 0 and g_shroud == 0,
			"a row of %d over a thawed lake (%d members) and a wall (%d): at lift %d stand where they cannot, %d still shrouded" % [gn, in_lake, in_wall, g_bad, g_shroud])

	# ---- the hero's space: over 60 s of Act V from t 240 played by the bot, no member lands nearer the hero than HERO_CLEAR, and
	# every shrouded member ends each tick at pp + off
	var wh := _lock_world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1352}, World.EDGE_T)
	var hb := Bot.new(wh, 7)
	var h_rows := 0
	var h_near := INF
	var h_dev := 0.0
	while wh.t < World.EDGE_T + 60.0 and not wh.over:
		hb.think()
		wh.step(DT)
		for tr in wh.tears:
			if tr.born != wh.t: continue
			h_rows += 1
			for i in _tear_members(wh, tr): h_near = minf(h_near, wh.sw.pos[i].distance_to(wh.pp))
		for i in wh.sw.n:
			if (wh.sw.flags[i] & Swarm.F_SHROUD) != 0: h_dev = maxf(h_dev, wh.sw.pos[i].distance_to(wh.pp + wh.sw.off[i]))
	ok(h_rows >= 10 and h_near >= World.HERO_CLEAR and h_dev <= 0.5,
		"a 60 s Act V bot run from t 240: %d rows, the nearest member %.0f from the hero at its landing (>= 140), shrouded members %.3f off pp + off at most" % [h_rows,
		h_near, h_dev])

	# ---- the mirrored season: an elite member's twin (spawn_foe) joins its row: the next free slot, shrouded and in the tear, else
	# off screen; no foe a spawn_row makes stands on screen unshrouded. Act V at t 470 with the "elite" mod (x3 elites), rows of 14
	# from the four sides until the long edges are full, so twins meet both a free slot and none
	var wmi := _world30({"mode": "campaign", "stage": 4, "hero": 0, "seed": 1355, "season": "mirrored"})
	wmi.terrain = null
	wmi.t = 470.0
	wmi.map_mods = ["elite"]
	var mi_twins := 0
	var mi_slotted := 0
	var mi_bad := 0
	var mi_count := 0
	for k in 24:
		var n0 := wmi.sw.n
		var t0 := wmi.tears.size()
		var made := wmi.spawn_row(14, Vector2.from_angle(TAU * (k % 4) / 4.0), -1.0, false)
		var tear_uids := wmi.tears[t0].uids if wmi.tears.size() > t0 else PackedInt32Array()
		var extra := wmi.sw.n - n0 - made
		mi_twins += extra
		for i in range(n0, wmi.sw.n):
			mi_count += 1
			var shrouded := (wmi.sw.flags[i] & Swarm.F_SHROUD) != 0
			if shrouded and not tear_uids.has(wmi.sw.uid[i]): mi_bad += 1
			if not shrouded and wmi.on_screen(wmi.sw.pos[i]): mi_bad += 1
			if shrouded and i - n0 >= 1 and wmi.sw.kind[i] == wmi.sw.kind[i - 1] and (wmi.sw.flags[i] & Swarm.F_ELITE) != 0 and wmi.sw.uid[i] == wmi.sw.uid[i - 1] + 1 \
				and (wmi.sw.flags[i - 1] & Swarm.F_ELITE) != 0 and extra > 0: mi_slotted += 1
	ok(mi_twins >= 2 and mi_slotted >= 1 and mi_bad == 0,
		"the mirrored season: 24 rows of 14 made %d foes with %d twins (%d elite pairs standing in a row); every one shrouded and in its row's tear or off screen (%d astray)" % [mi_count,
		mi_twins, mi_slotted, mi_bad])

## Steps a Lockdown alone for `ticks` ticks of 1/60 s, the World's clock with it (nothing else runs: no foe moves). Each wave foe
## that steps out is noted in `seen` by uid: {t: seconds since t0, pos, wave, flags, kind, mhp, hpm: hp_mult() then}. kill: each
## of the wave's foes dies the tick it comes (_kill_wave).
func _breach_run(w: World, ticks: int, t0: float, seen: Dictionary, kill: bool = false) -> void:
	for k in ticks:
		var n0 := w.sw.n
		w.t += 1.0 / 60.0
		w.lockdown.step(w, 1.0 / 60.0)
		for i in range(n0, w.sw.n):                       # a new foe is appended (nothing is removed before the kill below)
			if w.sw.tag[i] == Lockdown.FOE_TAG and not seen.has(w.sw.uid[i]):
				seen[w.sw.uid[i]] = {"t": w.t - t0, "pos": w.sw.pos[i], "wave": w.lockdown.wave, "flags": w.sw.flags[i], "kind": w.sw.kind[i],
					"mhp": w.sw.mhp[i], "hpm": w.hp_mult()}
		if kill: _kill_wave(w)

## Steps a Lockdown alone, 1/60 s at a time, until its current wave has streamed out (every foe of it has stepped out and the
## stream has ended), the World's clock held. The tests that end a wave at once (_kill_wave) run its stream out first.
func _stream_out(w: World) -> void:
	var guard := 0
	while w.lockdown.streaming() and guard < 6000:
		w.lockdown.step(w, 1.0 / 60.0)
		guard += 1

## `seen`'s entries in the order they came (by uid).
func _seen_list(seen: Dictionary) -> Array:
	var ks := seen.keys()
	ks.sort()
	var out := []
	for u in ks: out.append(seen[u])
	return out

## The breach tears of w: its fixed tears still open (lift ahead of the clock).
func _breach_tears(w: World) -> Array:
	return w.tears.filter(func(tr): return tr.fixed and tr.lift > w.t)

## The lift of w's first open breach tear (-1 when there is none).
func _first_lift(w: World) -> float:
	var bt := _breach_tears(w)
	return float(bt[0].lift) if not bt.is_empty() else -1.0

## Task 7 (0.13 goal 2): a Lockdown's waves stream from breaches. A wave opens BREACHES[act] breaches on the ring at r - 30, at
## least BREACH_SEP apart, each a fixed rift tear BREACH_LEN long from the wave's start (R9). After WARN_T its foes step out in
## turn over STREAM_T, within BREACH_LEN / 2 of their breach. Wave 2's Warden comes halfway, wave 3's mini-champion first (the owner's call, Task 8b), and
## it slams (R10: the telegraph carries the brute's base damage x SLAM_K, scaled once at the bite). A full swarm holds the
## stream (review focus 4). The next wave waits for the stream's end. In Acts II-V the rate path runs at LOCK_SUPPLY while a
## wave runs, its packs as rows; nothing else of the spawner comes. make_warden reads ELITE_LIFE.
func _breach_tests() -> void:
	print("== 0.13: Lockdown waves stream from breaches")
	const DT := 1.0 / 60.0
	ok(Lockdown.BREACHES == [2, 2, 3, 3, 3] and Lockdown.BREACH_SEP == 100.0 and Lockdown.WARN_T == 1.0 and Lockdown.STREAM_T == 10.0
		and Lockdown.SLAM_R == 110.0 and Lockdown.SLAM_ARM == 1.0 and Lockdown.SLAM_GAP == Vector2(6.0, 8.0) and Lockdown.SLAM_K == 2.0
		and Lockdown.BREACH_LEN == 80.0 and Lockdown.WAVES == [54, 66, 78] and World.LOCK_SUPPLY == 0.5,
		"BREACHES [2, 2, 3, 3, 3], BREACH_SEP 100, WARN_T 1, STREAM_T 10, SLAM_R 110, SLAM_ARM 1, SLAM_GAP 6-8, SLAM_K 2, BREACH_LEN 80 (R9), WAVES 54/66/78, LOCK_SUPPLY 0.5")

	# ---- the breaches: 2 in Acts I-II, 3 in Acts III-V; over 50 Lockdowns every pair at least 100 deg apart around the centre,
	# each on walkable ground no farther out than r - 30, each with a fixed tear
	var counts := []
	var sep_min := INF
	var bad_pts := 0
	var tear_bad := 0
	var starts := 0
	var hidden := 0
	for st in 5:
		var wc := _lock_world({"mode": "campaign", "stage": st, "hero": 0, "seed": 1400 + st}, 330.0)
		for j in 10:
			wc.pp = wc.terrain.nearest_passable(Vector2(700.0 * j, -300.0 * j))
			wc.lockdown.start(wc)
			var LC := wc.lockdown
			var bs := LC.breaches
			if j == 0: counts.append(bs.size())
			elif bs.size() != counts[st]: counts[st] = -1
			for a in bs.size():
				if bs[a].distance_to(LC.center) > LC.r - Lockdown.SPAWN_IN + 0.01 or not wc.terrain.passable(bs[a]): bad_pts += 1
				if not wc.in_open(bs[a], Lockdown.BREACH_IN - 0.01): hidden += 1
				for b in range(a + 1, bs.size()):
					sep_min = minf(sep_min, rad_to_deg(absf(angle_difference((bs[a] - LC.center).angle(), (bs[b] - LC.center).angle()))))
			if _breach_tears(wc).size() != bs.size(): tear_bad += 1
			LC.stop(wc, false)
			wc.tears.clear()
			starts += 1
	ok(counts == [2, 2, 3, 3, 3], "a wave opens 2 breaches in Acts I-II and 3 in Acts III-V %s" % str(counts))
	ok(starts == 50 and sep_min >= 100.0 - 1.0e-3 and bad_pts == 0 and tear_bad == 0,
		"over %d Lockdowns every two breaches stand %.2f deg apart at least (100), %d off walkable ground or past r - 30, %d without a tear each" % [starts,
		sep_min, bad_pts, tear_bad])
	ok(starts == 50 and hidden == 0 and Lockdown.BREACH_IN == 10.0 and Lockdown.TURN_STEP == 2.5,
		"R12: and every breach stands BREACH_IN (10) inside the open view, where it shows (%d not); TURN_STEP 2.5" % hidden)

	# ---- R12: breach_points turns the set only when the drawn bearing would hide a breach, by the same n + 1 draws either way;
	# with a tall band over the top (a LOCKDOWN banner and a tip under the top row: the open view's top 30 / 40 % down) every
	# breach still shows, the spacing too where the open view leaves room for it (it walks in along its bearing where not)
	var wb := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1430}, 330.0)
	wb.lockdown.start(wb)
	var LB := wb.lockdown
	var nsb := wb.open_normals()
	var need := 0
	var turned := 0
	var draws_bad := 0
	var hid_b := 0
	for j in 40:
		var s0 := wb.rng.state
		var pts := LB.breach_points(wb, 3)
		var rr := RandomNumberGenerator.new()
		rr.state = s0
		var sh := PackedFloat32Array()
		var sum := 0.0
		for k in 3:
			sh.append(rr.randf() + 0.001)
			sum += sh[k]
		var a0 := rr.randf() * TAU
		if rr.state != wb.rng.state: draws_bad += 1
		var raw_hid := false                                       # the set as drawn, unturned
		var moved_b := false
		for k in 3:
			var p0 := LB._inner(wb, Vector2.from_angle(a0), LB.r - Lockdown.SPAWN_IN, 0.0)
			if not wb.in_open(p0, Lockdown.BREACH_IN, nsb): raw_hid = true
			if p0.distance_to(pts[k]) > 0.01: moved_b = true
			a0 += deg_to_rad(Lockdown.BREACH_SEP) + (TAU - 3.0 * deg_to_rad(Lockdown.BREACH_SEP)) * sh[k] / sum
		if raw_hid: need += 1
		if moved_b: turned += 1
		for p in pts:
			if not wb.in_open(p, Lockdown.BREACH_IN - 0.01, nsb): hid_b += 1
	ok(draws_bad == 0 and need > 0 and need < 40 and turned == need and hid_b == 0,
		"R12: of 40 drawn sets %d would hide a breach as drawn and exactly those turn (%d); each draws n + 1 numbers as before (%d not); none hides one (%d)" % [need,
		turned, draws_bad, hid_b])
	var vp := wb.view_poly
	var tall_bad := 0
	var tall_sep := INF
	var walked := 0
	for cut in [0.3, 0.4]:
		wb.set_open_view(PackedVector2Array([vp[0].lerp(vp[3], cut), vp[1].lerp(vp[2], cut), vp[1].lerp(vp[2], 1.0 - World.OPEN_BOTTOM),
			vp[0].lerp(vp[3], 1.0 - World.OPEN_BOTTOM)]))
		var nst := wb.open_normals()
		for j in 20:
			for n in [2, 3]:
				var pts := LB.breach_points(wb, n)
				for a in n:
					if not wb.in_open(pts[a], Lockdown.BREACH_IN - 0.01, nst) or not wb.terrain.passable(pts[a]): tall_bad += 1
					if pts[a].distance_to(LB.center) < LB.r - Lockdown.SPAWN_IN - 1.0: walked += 1
					for b in range(a + 1, n):
						tall_sep = minf(tall_sep, rad_to_deg(absf(angle_difference((pts[a] - LB.center).angle(), (pts[b] - LB.center).angle()))))
	ok(tall_bad == 0 and tall_sep >= 100.0 - 1.0e-3,
		"R12: under a band 30 / 40 %% deep every breach of 80 sets still shows on walkable ground (%d not), every two still %.1f deg apart (100); %d of 200 nearer the centre than r - 30" % [tall_bad,
		tall_sep, walked])
	LB.stop(wb, false)

	# ---- F3 (0.13 final review): a slam still arming when the Lockdown is won goes with it: it bites no one in the chest's calm
	var wsl := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1431}, 330.0)
	wsl.weapons.clear()
	wsl.lockdown.start(wsl)
	wsl.stats.set_source("t", [["max_hp", "add", 1.0e5]])
	wsl._refresh_max_hp()
	wsl.hp = wsl.max_hp
	wsl.inv_t = 0.0
	var ztele := wsl.add_tele(0, wsl.pp, Lockdown.SLAM_R, Lockdown.SLAM_ARM, 0.0, 24.0, true, false, -1, Color(Content.WARN, 0.55), Lockdown.SLAM_TAG)
	for k in 20: wsl._step_teles(DT)                                # a third of its arming
	var armed_on := wsl.teles.has(ztele)
	wsl.lockdown.stop(wsl, true)
	var hp_won := wsl.hp
	for k in 70: wsl._step_teles(DT)
	ok(armed_on and wsl.teles.filter(func(z): return z.tag == Lockdown.SLAM_TAG).is_empty() and wsl.hp == hp_won and wsl.lockdown.cleared == 1,
		"F3: a slam arming when the Lockdown is won goes with it (%s left), and bites nothing in the calm (%.1f lost)" % [str(wsl.teles.filter(func(z): return z.tag == Lockdown.SLAM_TAG).size()),
		hp_won - wsl.hp])

	# ---- the warning: for the first 1.0 s no wave foe; tears holds one fixed tear per breach, centred on it along the ring's
	# tangent, 80 long, born at the start, lifting at the stream's end (1.0 + 10 s)
	var ws := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1410}, 330.0)
	ws.weapons.clear()
	ws._warden_next = 1.0e9                                   # no Warden from the supply's roles: wave 2's own is the only one
	ws.lockdown.start(ws)
	var LS := ws.lockdown
	var t0 := ws.t
	var nb := LS.breaches.size()
	var bt := _breach_tears(ws)
	var bt_ok := 0
	for tr in bt:
		var mid: Vector2 = (tr.a + tr.b) * 0.5
		for bp in LS.breaches:
			if mid.distance_to(bp) < 0.01 and absf(tr.a.distance_to(tr.b) - Lockdown.BREACH_LEN) < 0.01 and absf((tr.b - tr.a).normalized().dot((bp - LS.center).normalized())) < 1.0e-3 \
				and tr.born == t0 and absf(tr.lift - t0 - 11.0) < 1.0e-6 and tr.uids.is_empty():
				bt_ok += 1
	var seen := {}
	_breach_run(ws, 59, t0, seen)
	ok(nb == 3 and bt.size() == 3 and bt_ok == 3 and seen.is_empty() and LS.streaming() and _tagged(ws).is_empty(),
		"the warning (Act III): %d breaches, %d fixed tears (%d centred on a breach along the tangent, 80 long, born at the start, lifting 11 s on); no wave foe for 0.98 s (%d)" % [nb,
		bt.size(), bt_ok, seen.size()])

	# ---- the stream: wave 1's 54 foes, the k-th within one tick of 1.0 + k x 10/54 s, from breach k % 3, within 40 of it
	var t_end := -1.0
	var guard := 0
	while guard < 1200:
		_breach_run(ws, 1, t0, seen)
		guard += 1
		if not LS.streaming():
			t_end = ws.t - t0
			break
	var s1 := _seen_list(seen)
	var late_lo := INF
	var late_hi := -INF
	var far := 0.0
	var off := 0
	for k in s1.size():
		var late: float = s1[k].t - (1.0 + k * 10.0 / 54.0)
		late_lo = minf(late_lo, late)
		late_hi = maxf(late_hi, late)
		var p: Vector2 = s1[k].pos
		far = maxf(far, p.distance_to(LS.breaches[k % nb]))
		if not ws.terrain.passable(p) or p.distance_to(LS.center) > LS.r - Lockdown.SPAWN_IN + 0.01: off += 1
	ok(s1.size() == 54 and late_lo >= -1.0e-6 and late_hi <= DT + 1.0e-6 and far <= Lockdown.BREACH_LEN * 0.5 + 0.01 and off == 0,
		"Act III wave 1: %d foes, the k-th %.4f to %.4f s after 1.0 + k x 10/54 (within a tick), %.1f at most from breach k %% 3 (40), %d off walkable ground or past r - 30" % [s1.size(),
		late_lo, late_hi, far, off])
	var lift_off := 0.0                                       # how far each tear's lift is from the stream's end
	for tr in bt: lift_off = maxf(lift_off, absf(tr.lift - (t0 + t_end)))
	ws.t += World.TEAR_CLOSE + 0.01
	ws._step_rows(DT)
	var left_fixed := ws.tears.filter(func(tr): return tr.fixed).size()
	ok(absf(t_end - 11.0) <= DT + 1.0e-6 and lift_off <= DT + 1.0e-6 and left_fixed == 0 and LS.wave == 1,
		"the stream ends at %.3f s (11.0): its tears lift then (%.4f s off at most) and are gone TEAR_CLOSE later (%d left); still wave %d" % [t_end, lift_off, left_fixed, LS.wave])

	# ---- wave 2: 67 foes; the Warden is spawn number 33 (67 / 2), at 1.0 + 33 x 10/67 = 5.93 s
	_kill_wave(ws)
	ws.t += DT
	LS.step(ws, DT)
	var t2 := ws.t
	var seen2 := {}
	guard = 0
	while LS.streaming() and guard < 1200:
		_breach_run(ws, 1, t2, seen2)
		guard += 1
	var s2 := _seen_list(seen2)
	var wardens := []
	for k in s2.size():
		if (int(s2[k].flags) & Swarm.F_WARDEN) != 0: wardens.append(k)
	var w_t: float = s2[33].t if s2.size() > 33 else -1.0
	ok(LS.wave == 2 and s2.size() == 67 and wardens == [33] and int(s2[33].kind) == Content.E.BRUTE and w_t - (1.0 + 33.0 * 10.0 / 67.0) >= -1.0e-6
		and w_t - (1.0 + 33.0 * 10.0 / 67.0) <= DT + 1.0e-6,
		"wave 2: %d foes, the Warden spawn number %s (33), a brute, at %.3f s (1.0 + 4.93)" % [s2.size(), str(wardens), w_t])

	# ---- wave 3: 79 foes, the FIRST the elite mini-champion: a brute with life x ELITE_LIFE x MINI_HP
	_kill_wave(ws)
	ws.t += DT
	LS.step(ws, DT)
	var t3 := ws.t
	var seen3 := {}
	guard = 0
	while LS.streaming() and guard < 1200:
		_breach_run(ws, 1, t3, seen3)
		guard += 1
	var s3 := _seen_list(seen3)
	var first: Dictionary = s3[0] if not s3.is_empty() else {}
	var want_hp: float = float(Content.ENEMIES[Content.E.BRUTE].hp) * float(first.get("hpm", 0.0)) * World.ELITE_LIFE * Lockdown.MINI_HP
	var elites := 0
	for e in s3:
		if (int(e.flags) & Swarm.F_ELITE) != 0 and absf(float(e.mhp) - want_hp) < want_hp * 1.0e-3: elites += 1
	ok(LS.wave == 3 and s3.size() == 79 and int(first.get("kind", -1)) == Content.E.BRUTE and (int(first.get("flags", 0)) & Swarm.F_ELITE) != 0
		and absf(float(first.get("mhp", 0.0)) - want_hp) < want_hp * 1.0e-3 and elites == 1 and float(first.get("t", -1.0)) <= 1.0 + DT + 1.0e-6,
		"wave 3: %d foes, the FIRST (at %.3f s) the elite mini-champion, life %.0f (x5 x MINI_HP = %.0f), the only one" % [s3.size(), float(first.get("t", -1.0)), float(first.get("mhp", 0.0)), want_hp])

	# ---- the slam: over 24 s alive the mini-champion makes 3-4 "slam" telegraphs, each r 110, arm 1.0, damage 24 (2 x the brute's
	# base 12, unscaled: R10); one bite on a hero with no armour takes 2 x 12 x dmg_mult()
	var mini_u := -1
	for i in _tagged(ws):
		if (ws.sw.flags[i] & Swarm.F_ELITE) != 0 and ws.sw.kind[i] == Content.E.BRUTE and absf(ws.sw.mhp[i] - want_hp) < want_hp * 1.0e-3: mini_u = ws.sw.uid[i]
	for i in _tagged(ws):
		if ws.sw.uid[i] != mini_u: ws.hit(i, 1.0e12, 0, Vector2.RIGHT, 0.0, 0)
	ws._reap()
	var slam_from := ws.t                                      # it has slammed since it stepped out first; count the next 24 s
	var mini_p := ws.sw.pos[ws.sw.index_of(mini_u)] if mini_u >= 0 else Vector2.INF
	var teles0 := ws.teles.size()
	while ws.t < slam_from + 24.0 - 1.0e-6 and LS.active:
		ws.t += DT
		LS.step(ws, DT)
	var slams := ws.teles.slice(teles0).filter(func(z): return z.tag == "slam")
	var slam_bad := 0
	for z in slams:
		if z.shape != 0 or z.r != 110.0 or z.arm != 1.0 or z.life != 0.0 or absf(z.dmg - 24.0) > 1.0e-6 or not z.hostile or z.friendly or z.pos.distance_to(mini_p) > 0.01: slam_bad += 1
	ok(mini_u >= 0 and LS.active and _tagged(ws).size() == 1 and slams.size() >= 3 and slams.size() <= 4 and slam_bad == 0,
		"the mini-champion alive 24 s makes %d \"slam\" telegraphs (3-4), each a circle of r 110 at it, arming 1.0 s, damage 24 unscaled (%d not)" % [slams.size(), slam_bad])
	var lost := -1.0
	var want_bite := 2.0 * 12.0 * ws.dmg_mult()
	var armour := -1.0
	if not slams.is_empty():
		var z: World.Tele = slams[0]
		ws.teles.clear()
		ws.teles.append(z)
		for s in Content.SLOTS: ws.stats.clear_source("item:" + s)      # gear an earlier test equipped (an Iron Ring) carries armour
		ws.stats.clear_source("passives")
		ws.stats.set_source("t", [["max_hp", "add", 1.0e5]])
		armour = ws.stats.value("armor", 0.0)
		want_bite = 2.0 * 12.0 * ws.dmg_mult()
		ws._refresh_max_hp()
		ws.hp = ws.max_hp
		ws.pp = z.pos
		ws.inv_t = 0.0
		var hp0 := ws.hp
		for k in 70: ws._step_teles(DT)
		lost = hp0 - ws.hp
	ok(armour == 0.0 and absf(lost - want_bite) <= want_bite * 1.0e-4,
		"a slam's bite on a hero with no armour takes %.2f: 2 x 12 x dmg_mult() = %.2f (scaled once, as a brute's hit)" % [lost, want_bite])

	# ---- R11: no slam in Act I (its Lockdown gains nothing): wave 3's mini-champion still comes first, alive 24 s it makes no "slam"
	var w1s := _lock_world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1421}, 390.0)
	w1s.weapons.clear()
	w1s.lockdown.start(w1s)
	for k in 2:
		_stream_out(w1s)
		_kill_wave(w1s)
		w1s.lockdown.step(w1s, DT)
	var s1s := {}
	_breach_run(w1s, 661, w1s.t, s1s)                              # wave 3's stream, its mini-champion first
	var first1: Dictionary = _seen_list(s1s)[0] if not s1s.is_empty() else {}
	var mini1 := -1
	for i in _tagged(w1s):
		if (w1s.sw.flags[i] & Swarm.F_ELITE) != 0 and w1s.sw.kind[i] == Content.E.BRUTE: mini1 = w1s.sw.uid[i]
	for i in _tagged(w1s):
		if w1s.sw.uid[i] != mini1: w1s.hit(i, 1.0e12, 0, Vector2.RIGHT, 0.0, 0)
	w1s._reap()
	var teles1 := w1s.teles.size()
	var t1s := w1s.t
	while w1s.t < t1s + 24.0 - 1.0e-6 and w1s.lockdown.active:
		w1s.t += DT
		w1s.lockdown.step(w1s, DT)
	var slams1 := w1s.teles.slice(teles1).filter(func(z): return z.tag == Lockdown.SLAM_TAG).size()
	ok(w1s.lockdown.wave == 3 and s1s.size() == 79 and (int(first1.get("flags", 0)) & Swarm.F_ELITE) != 0 and int(first1.get("kind", -1)) == Content.E.BRUTE
		and mini1 >= 0 and w1s.sw.index_of(mini1) >= 0 and w1s.lockdown.active and slams1 == 0,
		"R11: an Act I wave 3 (%d foes) still opens with the elite mini-champion; alive 24 s it makes %d \"slam\" telegraphs (0)" % [s1s.size(), slams1])

	# ---- the next wave waits: each foe killed as it comes, wave stays 1 until the stream ends (11 s), then wave 2 opens
	var wn := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1412}, 330.0)
	wn.lockdown.start(wn)
	var tn0 := wn.t
	var seenn := {}
	var t_w2 := -1.0
	var alive_max := 0
	while wn.t - tn0 < 12.0:
		_breach_run(wn, 1, tn0, seenn, true)
		alive_max = maxi(alive_max, _tagged(wn).size())
		if t_w2 < 0.0 and wn.lockdown.wave >= 2: t_w2 = wn.t - tn0
	var w1n := seenn.values().filter(func(e): return int(e.wave) == 1).size()
	ok(w1n == 54 and alive_max == 0 and t_w2 >= 11.0 - 1.0e-6 and t_w2 <= 11.0 + 2.0 * DT,
		"each foe killed as it comes (%d of wave 1, %d alive at most after a tick): wave 2 opens only at the stream's end, %.3f s (11.0)" % [w1n, alive_max, t_w2])

	# ---- review focus 4: a full swarm holds the stream; the tears lift later by the hold; with every wave foe dead the next wave
	# still waits; room again: it resumes at its spacing, and the Warden and the mini-champion still come
	var wq := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1411}, 330.0)
	wq._warden_next = 1.0e9
	wq.lockdown.start(wq)
	var LQ := wq.lockdown
	_stream_out(wq)
	_kill_wave(wq)
	wq.tears.clear()                                          # wave 1's tears (the clock held while it streamed out)
	wq.t += DT
	LQ.step(wq, DT)
	var tq2 := wq.t
	var seenq := {}
	_breach_run(wq, 240, tq2, seenq)                          # 4 s: about 20 of wave 2 out
	var sent0 := seenq.size()
	var lift0 := _first_lift(wq)
	var fillers := []
	while not wq.sw.full(): fillers.append(wq.sw.uid[wq.spawn_foe(Content.E.GRUNT, wq.pp + Vector2(3000.0, wq.sw.n), 0)])
	_kill_wave(wq)                                            # every wave foe dead ...
	while not wq.sw.full(): fillers.append(wq.sw.uid[wq.spawn_foe(Content.E.GRUNT, wq.pp + Vector2(3000.0, wq.sw.n), 0)])
	_breach_run(wq, 210, tq2, seenq)                          # ... and 3.5 s of a full swarm
	var held_n := seenq.size() - sent0
	var held_wave := LQ.wave
	var held_on := LQ.streaming()
	var push := _first_lift(wq) - lift0
	for u in fillers: wq.sw.remove(wq.sw.index_of(u))
	var t_res := wq.t - tq2
	var tq_end := -1.0
	var lift_q := _first_lift(wq)
	guard = 0
	while guard < 1200:
		_breach_run(wq, 1, tq2, seenq)
		guard += 1
		if not LQ.streaming():
			tq_end = wq.t - tq2
			break
	var sq := _seen_list(seenq)
	var wq_w := []
	var burst := 0
	for k in sq.size():
		if (int(sq[k].flags) & Swarm.F_WARDEN) != 0: wq_w.append(k)
		if k > 0 and float(sq[k].t) > t_res and float(sq[k].t) - float(sq[k - 1].t) < 0.5 * DT: burst += 1
	ok(sent0 > 15 and held_n == 0 and held_wave == 2 and held_on and push >= 3.5 - 10.0 / 67.0 - DT - 1.0e-6 and push <= 3.5 + 1.0e-6,
		"a full swarm mid-stream: %d out before it, %d during 3.5 s of it with every wave foe dead, still wave %d and streaming (%s); its tears lift %.3f s later" % [sent0,
		held_n, held_wave, str(held_on), push])
	ok(sq.size() == 67 and wq_w == [33] and burst == 0 and absf((tq2 + tq_end) - lift_q) <= 1.5 * DT,
		"room again: the stream resumes at its spacing (%d in one tick) and all %d come, the Warden spawn number %s (33); it ends at its tears' lift (%.3f, lift %.3f)" % [burst,
		sq.size(), str(wq_w), tq2 + tq_end, lift_q])
	_kill_wave(wq)
	wq.t += DT
	LQ.step(wq, DT)
	var tq3 := wq.t
	var seenq3 := {}
	var opened3 := LQ.wave == 3 and LQ._total == 79 and LQ._sent == 0     # wave 3 open, nothing out: the mini-champion the first due
	var fillers3 := []
	while not wq.sw.full(): fillers3.append(wq.sw.uid[wq.spawn_foe(Content.E.GRUNT, wq.pp + Vector2(3000.0, wq.sw.n), 0)])
	var full3 := wq.sw.full()                                 # ... and the swarm full before it
	_breach_run(wq, 120, tq3, seenq3)
	var mini_held := seenq3.size()
	var sent_held := LQ._sent
	for u in fillers3: wq.sw.remove(wq.sw.index_of(u))
	guard = 0
	while LQ.streaming() and guard < 1200:
		_breach_run(wq, 1, tq3, seenq3)
		guard += 1
	var sq3 := _seen_list(seenq3)
	var mq: Dictionary = sq3[0] if not sq3.is_empty() else {}
	ok(opened3 and full3 and mini_held == 0 and sent_held == 0 and sq3.size() == 79 and int(mq.get("kind", -1)) == Content.E.BRUTE and (int(mq.get("flags", 0)) & Swarm.F_ELITE) != 0
		and float(mq.get("mhp", 0.0)) > float(Content.ENEMIES[Content.E.BRUTE].hp) * float(mq.get("hpm", 1.0)) * World.ELITE_LIFE * Lockdown.MINI_HP * 0.99,
		"wave 3 (open %s) held by a full swarm (%s): the mini-champion waits (%d come in 2 s, %d sent), then comes first (%d foes)" % [str(opened3), str(full3), mini_held,
		sent_held, sq3.size()])

	# ---- the seal fading mid-stream: the breaches close (their tears lift now and go TEAR_CLOSE later), no more foes come
	var wt := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1419}, 330.0)
	wt.terrain = null
	wt.lockdown.start(wt)
	var LT := wt.lockdown
	var seent := {}
	_breach_run(wt, 300, wt.t, seent)
	LT.left = 0.0
	_breach_run(wt, 1, wt.t, seent)
	var lift_now := wt.tears.filter(func(tr): return tr.fixed and tr.lift <= wt.t).size()
	var n_fade := seent.size()
	_breach_run(wt, 120, wt.t, seent)
	wt._step_rows(DT)
	ok(not LT.active and LT.timed_out == 1 and LT.breaches.is_empty() and not LT.streaming() and lift_now == 3 and seent.size() == n_fade
		and wt.tears.filter(func(tr): return tr.fixed).is_empty(),
		"the seal fades mid-stream: no breaches, not streaming, its %d tears lifting at once and gone 2 s later; no foe comes after (%d then %d)" % [lift_now, n_fade,
		seent.size()])

	# ---- the record: a wave-3 timeout with the mini-champion alive counts in to_w3 and to_mini; a wave-1 timeout in to_w1 only
	var wrec3 := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1424}, 330.0)
	wrec3.terrain = null
	wrec3.weapons.clear()
	wrec3.lockdown.start(wrec3)
	var LREC := wrec3.lockdown
	LREC.wave = 2                                               # the next wave is the third
	LREC._next_wave(wrec3)
	var seenrec := {}
	var guardrec := 0
	while LREC._sent < LREC._total and guardrec < 1500:
		_breach_run(wrec3, 1, wrec3.t, seenrec)
		guardrec += 1
	var mini_up := LREC._mini_uid >= 0 and wrec3.sw.index_of(LREC._mini_uid) >= 0
	LREC.left = 0.0
	_breach_run(wrec3, 1, wrec3.t, seenrec)
	ok(mini_up and LREC.timed_out == 1 and LREC.to_w3 == 1 and LREC.to_mini == 1 and LREC.to_w1 == 0 and LREC.to_w2 == 0,
		"a wave-3 timeout with the mini-champion alive: to_w3 %d, to_mini %d, others %d %d" % [LREC.to_w3, LREC.to_mini, LREC.to_w1, LREC.to_w2])
	var wrec1 := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1425}, 330.0)
	wrec1.terrain = null
	wrec1.lockdown.start(wrec1)
	wrec1.lockdown.left = 0.0
	wrec1.lockdown._time_out(wrec1)
	ok(wrec1.lockdown.to_w1 == 1 and wrec1.lockdown.to_w3 == 0 and wrec1.lockdown.to_mini == 0, "a wave-1 timeout counts in to_w1 only")

	# ---- half supply: during an Act III wave one spawner step raises spawn_acc by 0.5 x spawn_rate() x dt; not in the calm, not
	# in an Act I wave
	var wh := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1413}, 330.0)
	wh.terrain = null
	wh.lockdown.start(wh)
	wh._pack_next = 14                                        # a pack the accumulator cannot pay for: nothing drawn from it
	wh.spawn_acc = 0.0
	var rate := wh.spawn_rate()
	wh._spawn(DT)
	var rise := wh.spawn_acc
	wh.lockdown.stop(wh, true)
	var calm_acc := wh.spawn_acc
	wh._spawn(DT)
	var calm_rise := wh.spawn_acc - calm_acc
	var w1 := _lock_world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1414}, 390.0)
	w1.terrain = null
	w1.lockdown.start(w1)
	w1.spawn_acc = 0.3
	w1._spawn(DT)
	ok(absf(rise - 0.5 * rate * DT) <= 1.0e-6 and wh.spawner_paused() and not wh.lockdown.active and calm_rise == 0.0 and w1.spawn_acc == 0.3,
		"half supply: an Act III wave's spawner step raises spawn_acc %.6f (0.5 x %.3f x dt = %.6f); in the calm by %.6f; in an Act I wave it stays %.2f" % [rise, rate,
		0.5 * rate * DT, calm_rise, w1.spawn_acc])

	# ---- 10 s of an Act IV wave, the World stepped: only the rate path's foes come. With each due, none of the alive floor, the
	# straggler sweep, the runner swarm, a champion, a Hunter pack or a new seal; the front holds; the kill rate decays
	var w4 := _lock_world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 1415}, 330.0)
	w4.weapons.clear()
	w4.champions_met = 1                                      # champion 2 (320 s) is due
	w4.lockdown.start(w4)
	w4.swarm_t = w4.t - 75.0                                  # the runner swarm fell due long ago
	w4._hunter_next = 0.0                                     # a Hunter pack is due
	w4._floor_t = 0.0                                         # the floor's next pack is due
	w4.director.phase = Director.Phase.BUILD
	w4.director.seal_t = w4.t                                 # a seal is due
	var stray := w4.spawn_foe(Content.E.GRUNT, w4.pp + Vector2(-2000.0, 0.0), 0)
	w4.sw.set_flags(stray, w4.sw.flags[stray] | Swarm.F_STRAY)
	for k in 5: w4._note_kill()
	var kr0 := w4.kill_rate()
	var n4 := w4.sw.n
	var sup0 := w4.supply_pack_foes + w4.supply_single_foes
	var swarm0 := w4.swarm_t
	var straggle0 := w4._straggle_t
	var front0 := w4._front_t
	for k in 600: w4.step(DT)
	var sup := w4.supply_pack_foes + w4.supply_single_foes - sup0
	var untagged := w4.sw.n - n4 - _tagged(w4).size()
	var seals := w4.teles.filter(func(z): return z.tag == World.SEAL_TAG).size()
	ok(w4.lockdown.active and sup > 0 and untagged == sup and w4._floor_t == 0.0 and w4._straggle_t == straggle0 and w4.swarm_t == swarm0 and w4.champions_met == 1
		and _flag_n(w4, Swarm.F_HUNTER) == 0 and w4._hunter_next == 0.0 and seals == 0 and w4._front_t == front0 and w4.kill_rate() < kr0,
		"10 s of an Act IV wave: %d new foes outside the wave, all the rate path's (%d); no floor pack, straggler sweep, runner swarm, champion, Hunter pack (%d) or seal (%d); kill rate %.2f -> %.2f" % [untagged,
		sup, _flag_n(w4, Swarm.F_HUNTER), seals, kr0, w4.kill_rate()])
	# R32 on resume, as in Act I: the seal fades (no calm) and the next spawner step brings the overdue runner swarm once, due again
	# 40 s on, and champion 2
	w4.lockdown.stop(w4, false)
	var run0 := 0
	for i in w4.sw.n:
		if w4.sw.kind[i] == Content.E.RUNNER: run0 += 1
	w4._spawn(DT)
	var run1 := 0
	for i in w4.sw.n:
		if w4.sw.kind[i] == Content.E.RUNNER: run1 += 1
	var swarm4 := w4.swarm_t - w4.t
	w4.t += DT
	w4._spawn(DT)
	var run2 := 0
	for i in w4.sw.n:
		if w4.sw.kind[i] == Content.E.RUNNER: run2 += 1
	ok(run1 - run0 >= 22 and run2 - run1 < 22 and absf(swarm4 - 40.0) < 0.01 and w4.champions_met == 2,
		"R32 on resume in Act IV: the overdue runner swarm comes once (+%d runners, then +%d), next due 40 s on (%.1f), champion 2 comes (%d met)" % [run1 - run0,
		run2 - run1, swarm4, w4.champions_met])

	# ---- rows in a wave: a rate-path pack during an Act III wave lands as a row in a tear; rows_now() holds for a Lockdown in Acts
	# II-V (even before EDGE_T), not in its calm and not in Act I
	var wr := _lock_world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1416}, 330.0)
	wr.terrain = null
	wr.lockdown.start(wr)
	var rows0 := wr.tears.filter(func(tr): return not tr.fixed).size()
	wr._pack_next = 10
	wr.spawn_acc = 10.0
	var p0 := wr.supply_pack_foes
	wr._spawn(DT)
	var rows1 := wr.tears.filter(func(tr): return not tr.fixed).size()
	var w2e := _lock_world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1417}, 200.0)
	w2e.terrain = null
	var pre := w2e.rows_now()
	w2e.lockdown.start(w2e)
	var during := w2e.rows_now()
	w2e.lockdown.stop(w2e, true)
	var in_calm := w2e.rows_now()
	var w1r := _lock_world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1414}, 390.0)
	w1r.terrain = null
	w1r.lockdown.start(w1r)
	ok(rows1 - rows0 == 1 and wr.supply_pack_foes - p0 == 10 and not pre and during and not in_calm and not w1r.rows_now(),
		"a rate-path pack in an Act III wave makes a tear (%d) of %d; rows_now in an Act II Lockdown at t 200: before %s, during %s, in the calm %s; an Act I wave %s" % [rows1 - rows0,
		wr.supply_pack_foes - p0, str(pre), str(during), str(in_calm), str(w1r.rows_now())])

	# ---- make_warden: a non-elite brute's life x World.ELITE_LIFE
	var wm := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1418})
	wm.terrain = null
	var bi := wm.spawn_foe(Content.E.BRUTE, wm.pp + Vector2(200.0, 0.0), 0)
	var mhp0 := wm.sw.mhp[bi]
	var made := wm.make_warden(bi)
	ok(made and absf(wm.sw.mhp[bi] - mhp0 * World.ELITE_LIFE) < 1.0e-3 and wm.sw.hp[bi] == wm.sw.mhp[bi] and (wm.sw.flags[bi] & Swarm.F_ELITE) != 0,
		"make_warden: a non-elite brute's life %.1f -> %.1f (x ELITE_LIFE %.0f)" % [mhp0, wm.sw.mhp[bi], World.ELITE_LIFE])

	# ---- the coach's tear tip ("Foes gather in rift tears at the edge. They charge when the tear closes.") waits for a row's tear: a
	# breach holds no row (Act I, where no row comes, has its Lockdown's breaches at 6:30)
	var wcc := _lock_world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1420}, 390.0)
	wcc.terrain = null
	var cc := Coach.new()
	cc.bind(wcc, null)
	var prof := Save.defaults()
	wcc.lockdown.start(wcc)
	var tip_breach := cc._ready_for("tear", prof)
	var n_breach := wcc.tears.size()
	wcc.spawn_row(5, Vector2.UP)
	var tip_row := cc._ready_for("tear", prof)
	cc.free()
	ok(n_breach == 2 and not tip_breach and tip_row, "the coach's tear tip: not at a Lockdown's %d breach tears in Act I (%s); at a row's tear (%s)" % [n_breach, str(tip_breach),
		str(tip_row)])


## ---- 0.13 goal 3: each threat has a face (Task 9)
## sRGB (D65) to CIELab.
func _lab(c: Color) -> Vector3:
	var lin := PackedFloat64Array()
	for v in [c.r, c.g, c.b]:
		lin.append(v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4))
	var x := (0.4124564 * lin[0] + 0.3575761 * lin[1] + 0.1804375 * lin[2]) / 0.95047
	var y := 0.2126729 * lin[0] + 0.7151522 * lin[1] + 0.0721750 * lin[2]
	var z := (0.0193339 * lin[0] + 0.1191920 * lin[1] + 0.9503041 * lin[2]) / 1.08883
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 216.0 / 24389.0 else (24389.0 / 27.0 * t + 16.0) / 116.0
	var fx: float = f.call(x)
	var fy: float = f.call(y)
	var fz: float = f.call(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))

## CIEDE2000 between two Lab colours (Sharma, Wu and Dalal 2005).
func _de00_lab(p: Vector3, q: Vector3) -> float:
	var c1 := Vector2(p.y, p.z).length()
	var c2 := Vector2(q.y, q.z).length()
	var cb := (c1 + c2) * 0.5
	var g := 0.5 * (1.0 - sqrt(pow(cb, 7.0) / (pow(cb, 7.0) + pow(25.0, 7.0))))
	var a1 := (1.0 + g) * p.y
	var a2 := (1.0 + g) * q.y
	var cp1 := Vector2(a1, p.z).length()
	var cp2 := Vector2(a2, q.z).length()
	var h1 := fposmod(rad_to_deg(atan2(p.z, a1)), 360.0) if cp1 > 0.0 else 0.0
	var h2 := fposmod(rad_to_deg(atan2(q.z, a2)), 360.0) if cp2 > 0.0 else 0.0
	var dl := q.x - p.x
	var dc := cp2 - cp1
	var dh := 0.0
	if cp1 * cp2 != 0.0:
		dh = h2 - h1
		if dh > 180.0: dh -= 360.0
		elif dh < -180.0: dh += 360.0
	var dH := 2.0 * sqrt(cp1 * cp2) * sin(deg_to_rad(dh * 0.5))
	var lb := (p.x + q.x) * 0.5
	var cpb := (cp1 + cp2) * 0.5
	var hb := h1 + h2
	if cp1 * cp2 != 0.0:
		if absf(h1 - h2) <= 180.0: hb = (h1 + h2) * 0.5
		elif h1 + h2 < 360.0: hb = (h1 + h2 + 360.0) * 0.5
		else: hb = (h1 + h2 - 360.0) * 0.5
	var T := 1.0 - 0.17 * cos(deg_to_rad(hb - 30.0)) + 0.24 * cos(deg_to_rad(2.0 * hb)) + 0.32 * cos(deg_to_rad(3.0 * hb + 6.0)) - 0.2 * cos(deg_to_rad(4.0 * hb - 63.0))
	var dth := 30.0 * exp(-pow((hb - 275.0) / 25.0, 2.0))
	var rc := 2.0 * sqrt(pow(cpb, 7.0) / (pow(cpb, 7.0) + pow(25.0, 7.0)))
	var sl := 1.0 + 0.015 * pow(lb - 50.0, 2.0) / sqrt(20.0 + pow(lb - 50.0, 2.0))
	var sc := 1.0 + 0.045 * cpb
	var sh := 1.0 + 0.015 * cpb * T
	var rt := -sin(deg_to_rad(2.0 * dth)) * rc
	return sqrt(pow(dl / sl, 2.0) + pow(dc / sc, 2.0) + pow(dH / sh, 2.0) + rt * (dc / sc) * (dH / sh))

func _de00(a: Color, b: Color) -> float:
	return _de00_lab(_lab(a), _lab(b))

## 0.13 goal 4: a campaign boss takes its life from a table (gentler than the foes' Torment), and the play log records each
## won act's phone minutes. The atlas, the Rift Guardian and the Herald keep their own life.
## 0.13 goal 6: the late screen is not washed white. Act-tinted hit pops, a hero-coloured HUD flash, and the heights that
## stand on ice (M1, the camera's first snap) as 0.12.1's stand_y tests build them.
func _white_tests() -> void:
	print("== white: hit_col, flash_color, standing on ice")
	for st in Content.STAGES.size():
		var acc := Content.col(String(Content.STAGES[st].acc))
		var hc := WorldView3D.hit_col(st)
		ok(absf(hc.v - acc.v * 0.7) <= 0.01 and absf(hc.s - acc.s) <= 0.01 and (acc.s < 0.05 or absf(hc.h - acc.h) <= 0.01),
			"hit_col of stage %d is the accent at 0.7 of its value, same hue (%s from %s)" % [st, str(hc), str(acc)])
	for h in Content.HEROES.size():
		var hcol := Content.col(String(Content.HEROES[h].col))
		var worst := 0.0
		var worst_calm := 0.0
		var rgb_ok := true
		for k in 101:
			var fl := k * 0.1
			var c := Hud.flash_color(h, fl, false)
			var cr := Hud.flash_color(h, fl, true)
			rgb_ok = rgb_ok and absf(c.r - hcol.r) < 0.004 and absf(c.g - hcol.g) < 0.004 and absf(c.b - hcol.b) < 0.004
			worst = maxf(worst, c.a)
			worst_calm = maxf(worst_calm, cr.a)
		ok(rgb_ok, "the flash of hero %d is that hero's colour" % h)
		ok(worst <= 0.35 + 0.0001 and worst > 0.3, "its alpha stops at 0.35 for fl in 0..10 (%.3f)" % worst)
		ok(worst_calm <= 0.105 + 0.0001, "and at 0.105 with reduce flashing (%.3f)" % worst_calm)
	ok(Hud.flash_color(0, 0.0, false).a == 0.0, "no flash, no alpha")
	var w := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 4207})
	w.stats.set_source("t", [["invuln", "add", 1.0]])
	w.weapons.clear()
	var T := w.terrain
	var deep := Vector2.INF
	var best := 1 << 30
	for cy in range(-60, 61):
		for cx in range(-60, 61):
			var p := (Vector2(cx, cy) + Vector2(0.5, 0.5)) * Terrain.CELL
			if T.cell_type(cx, cy) == Terrain.DEEP and T.height(p) < T.level - 1.0 and cx * cx + cy * cy < best:
				best = cx * cx + cy * cy
				deep = p
	ok(deep != Vector2.INF, "Act V has a deep cell near the start")
	if deep == Vector2.INF: return
	T.freeze(deep, 40.0, 30.0)
	w.pp = deep
	w.prev_pp = deep
	var v := WorldView3D.new()
	add_child(v)
	v.bind(w)
	ok(T.is_frozen(deep) and absf(v._cam_y - v.stand_y(w.pp)) < 0.001 and absf(v._cam_y - T.level) < 0.001,
		"the camera's first snap is stand_y: the ice surface, not the lake bed (%.2f, level %.2f)" % [v._cam_y, T.level])
	v._process(1.0 / 60.0)
	w.add_gem(deep, 1.0)
	w.add_gem(deep + Vector2(6, 0), 5.0)
	v.fx._gems(1.0 / 60.0)
	var gm := v.fx.gem_mm.multimesh
	ok(gm.visible_instance_count >= 2, "gems are drawn (%d)" % gm.visible_instance_count)
	var low := 1e9
	for i in gm.visible_instance_count: low = minf(low, gm.get_instance_transform(i).origin.y)
	ok(low >= T.level, "a gem on a frozen deep cell is drawn at the ice or higher (%.2f, level %.2f)" % [low, T.level])
	v.queue_free()
	# Step 7's fallback: plain (tier 0) numbers stay hidden from 4:00 unless the option is on; crits and reaction names show
	var keep_opts: Dictionary = Save.data.options.duplicate()
	Save.data.options.erase("late_numbers")
	Save.data.options["dmg_numbers"] = 2
	ok(Save.opt("late_numbers") == false and Save.DEFAULT_OPTIONS.has("late_numbers"), "late_numbers defaults to off (a saved profile without it too)")
	var wt := _world({"mode": "campaign", "stage": 4, "hero": 0, "seed": 4207})
	wt.texts.clear()
	wt.t = 100.0
	wt._text(Vector2.ZERO, 5.0, Color.WHITE, 0, -1)
	ok(wt.texts.size() == 1, "a plain number shows before 4:00")
	wt.texts.clear()
	wt.t = 241.0
	wt._text(Vector2.ZERO, 5.0, Color.WHITE, 0, -1)
	wt._text(Vector2.ZERO, 5.0, Color.WHITE, 4, -1)
	ok(wt.texts.size() == 1 and int(wt.texts[0].tier) == 4, "from 4:00 a plain number is hidden (a damage-over-time tick still shows)")
	wt._text(Vector2.ZERO, 50.0, Color.WHITE, 1, -1)
	ok(wt.texts.size() == 2, "and a crit shows")
	Save.set_opt("late_numbers", true)
	wt.texts.clear()
	wt._text(Vector2.ZERO, 5.0, Color.WHITE, 0, -1)
	ok(wt.texts.size() == 1, "turned on, the plain number shows after 4:00 again")
	Save.data.options = keep_opts

## The owner's calls (15 Dec 2026), 0.13.0. Later tasks append their checks here.
func _calls_tests() -> void:
	ok(World.DMG_LATE_K == 3.5, "Act V late damage is the owner's 3.5")
	await _fragment_tests()
	_quiet_warning_tests()

## The owner's calls, fragments: a fragment (Rupture, Greed, Dread) reads as a fragment, and as its kind, at a glance (a white-cored shard, a ring at
## its feet, an icon and a beam in its kind's colour, in 3D and in Classic 2D), and picking one up is a moment (a banner saying how
## many kinds are held, a burst, a ring and a chime) that draws nothing from w.rng. A Breach splinter keeps its violet octahedron.
func _fragment_tests() -> void:
	print("== calls: fragments read at a glance")
	var kinds := ["rupture", "greed", "dread"]
	var violet := Color("c48aff")                          # the Breach splinters' and the Rift Echoes' violet
	# ---- the banner's line: how many of the three kinds are held
	var l1 := World.fragment_line({"rupture": 1, "greed": 0, "dread": 0})
	var l2 := World.fragment_line({"rupture": 2, "greed": 1, "dread": 0})
	var l3 := World.fragment_line({"rupture": 1, "greed": 1, "dread": 1})
	ok(l1 == "1 of 3: Rupture. Collect all three to summon the Shard Herald.", "fragment_line, one kind held: %s" % l1)
	ok(l2 == "2 of 3: Rupture and Greed. Collect all three to summon the Shard Herald.", "fragment_line, two kinds held (two Ruptures count once): %s" % l2)
	ok(l3 == "3 of 3: Rupture, Greed and Dread. Offer them to summon the Shard Herald.", "fragment_line, all three held: %s" % l3)
	# ---- the pickup: the banner in the kind's colour and the held count, a burst and a ring at the hero, and no w.rng draw
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	Save.data.options.sound = false
	var w := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1215})
	w.bursts.clear()
	w.fx.clear()
	var said: Array = []
	var said_hold: Array = []
	w.banner.connect(func(tt: String, s: String, c: Color, hold: float = 0.0) -> void:
		said.append([tt, s, c])
		said_hold.append(hold))
	var p := w.add_pick(w.pp, "fragment", 0.0, "greed")
	var gc := Content.fragment_col("greed")
	var st0: int = w.rng.state
	w.collect(p)
	ok(said.size() == 1 and said[0][0] == "Fragment of Greed" and said[0][1] == "1 of 3: Greed. Collect all three to summon the Shard Herald."
		and (said[0][2] as Color).is_equal_approx(gc), "picking up a Greed fragment: the banner %s" % str(said))
	ok(said_hold == [4.5], "the fragment banner is held 4.5 s (%s)" % str(said_hold))
	ok(w.bursts.size() == 1 and (w.bursts[0][1] as Color).is_equal_approx(gc), "a burst at the hero in Greed's colour (%s)" % str(w.bursts))
	var rings := w.fx.filter(func(f: Dictionary) -> bool: return f.k == "ring" and (f.col as Color).is_equal_approx(gc))
	ok(rings.size() == 1 and (rings[0].pos as Vector2) == w.pp and float(rings[0].max) == 150.0, "a ring at the hero in Greed's colour (%s)" % str(w.fx))
	ok(w.rng.state == st0, "the pickup draws nothing from w.rng (state %d, was %d)" % [w.rng.state, st0])
	ok(int(Save.data.fragments.greed) == 1, "the profile holds the Greed fragment (%s)" % str(Save.data.fragments))
	var fr: Array = Sfx.DEFS.get("fragment", [])
	var rising := fr.size() == 3
	for k in range(1, fr.size()): rising = rising and float(fr[k][0]) > float(fr[k - 1][0]) and float(fr[k][5]) > float(fr[k - 1][5])
	var own := true
	for nm in ["pylon", "drop_magic", "drop_rare", "drop_legendary", "drop_currency", "pick_currency", "pick_power"]: own = own and Sfx.DEFS[nm] != fr
	ok(rising and own and Sfx.players.has("fragment"), "the pickup's chime: three notes, each higher and later, not the pylon's or an item drop's (%s)" % str(fr))
	# ---- each kind against the splinter violet and against each other (dE00, the 0.12.1 helper)
	var dv: Array = []
	for k in kinds: dv.append(_de00(Content.fragment_col(k), violet))
	var dp := [_de00(Content.fragment_col("rupture"), Content.fragment_col("greed")), _de00(Content.fragment_col("rupture"), Content.fragment_col("dread")),
		_de00(Content.fragment_col("greed"), Content.fragment_col("dread"))]
	ok(dv.min() >= 20.0 and dp.min() >= 20.0,
		"kind against the splinter violet: Rupture %.1f, Greed %.1f, Dread %.1f; against each other: Rupture-Greed %.1f, Rupture-Dread %.1f, Greed-Dread %.1f (each at least 20)" % (dv + dp))
	ok(Content.FRAGMENT_COL.size() == 3 and Content.fragment_col("rupture") == Color("ff6a4a") and Content.fragment_col("greed") == Color("ffd24a")
		and Content.fragment_col("dread") == Color("4aa8ff") and Content.fragment_col("nope") == violet, "the kind colours, and violet for an unknown kind")
	# ---- the icons: three glyphs of their own, none the Hunter's (the default strokes)
	var gl: Array = []
	for k in kinds: gl.append(Overlay3D.glyph_strokes(k))
	var hunter := Overlay3D.glyph_strokes("hunter")
	ok(not gl[0].is_empty() and not gl[1].is_empty() and not gl[2].is_empty() and gl[0] != gl[1] and gl[0] != gl[2] and gl[1] != gl[2]
		and not gl.has(hunter), "the kinds' icons: a cracked diamond, a coin and an eye, each its own and none the Hunter's chevrons")
	# ---- 3D: three fragments of three kinds and a splinter in one frame. Each shard and its white core in the shard layer, in its
	# own kind's colour (none carried over a shared slot), and a ring at its feet; the splinter alone in the octahedra, violet
	var w3 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1216})
	w3.picks.clear()
	var v3 := WorldView3D.new()
	add_child(v3)
	v3.bind(w3)
	var fx := v3.fx
	var at3: Array = []
	for i in 3: at3.append(w3.add_pick(w3.pp + Vector2(-90 + 90 * i, 70), "fragment", 0.0, kinds[i]).pos)
	w3.add_pick(w3.pp + Vector2(0, -80), "splinter", 1.0)
	fx._pickups(0)
	var sm: MultiMesh = fx.pick_mm["shard"].multimesh
	var om: MultiMesh = fx.pick_mm["octa"].multimesh
	var sb := sm.buffer
	var got: Array = []
	for i in sm.visible_instance_count: got.append(Color(sb[i * 20 + 12], sb[i * 20 + 13], sb[i * 20 + 14]))
	var want: Array = []
	for k in kinds: want.append_array([Content.fragment_col(k), Color(1, 1, 1)])
	var same := got.size() == want.size()
	for i in mini(got.size(), want.size()): same = same and (got[i] as Color).is_equal_approx(want[i])
	ok(sm.visible_instance_count == 6 and same, "3D: the shard layer holds 3 shards and 3 white cores, each in its own kind's colour (%s)" % str(got))
	# fix round 1: at emission 2.0, with its beam crossing it, a shard's body read near-white at play zoom (ACES; 21-28 dE00 from its
	# kind in three_3d_before.png). Its body is lit colour with a little emission, its core the bright part, its beam over its tip
	var ems: Array = []
	for i in sm.visible_instance_count: ems.append(snappedf(sb[i * 20 + 16], 0.001))
	var em_ok := ems.size() == 6 and FX3D.SHARD_EM <= 0.5 and FX3D.SHARD_CORE_EM >= 4.0 * FX3D.SHARD_EM
	for i in ems.size(): em_ok = em_ok and is_equal_approx(float(ems[i]), FX3D.SHARD_CORE_EM if i % 2 == 1 else FX3D.SHARD_EM)
	var tip_h := 0.0
	for i in range(0, sm.visible_instance_count, 2):
		tip_h = maxf(tip_h, sb[i * 20 + 7] + Vector3(sb[i * 20 + 1], sb[i * 20 + 5], sb[i * 20 + 9]).length() - v3.ground_y(at3[i / 2]))
	ok(em_ok and tip_h > 0.0 and tip_h <= FX3D.SHARD_TOP + 0.01,
		"3D: each shard's body glows at %.2f and its core at %.2f (%s); its tip %.1f over the ground, its beam from %.0f" % [FX3D.SHARD_EM, FX3D.SHARD_CORE_EM, str(ems), tip_h, FX3D.SHARD_TOP])
	var ob := om.buffer
	ok(om.visible_instance_count == 1 and ob.size() >= 20 and Color(ob[12], ob[13], ob[14]).is_equal_approx(violet), "3D: the octahedra hold the splinter alone, in violet")
	var sa := sm.mesh.get_aabb()
	var oa := om.mesh.get_aabb()
	ok(sm.mesh != om.mesh and sa.size.y >= 1.8 * sa.size.x and oa.size.y < 1.5 * oa.size.x and sm.instance_count == 30,
		"3D: the shard is its own mesh, %.1f times as tall as wide (the splinter's octahedron %.1f), 30 a frame" % [sa.size.y / sa.size.x, oa.size.y / oa.size.x])
	fx._decals()
	var ringed := 0
	for q in at3:
		for d in fx.decals:
			if d.visible and Vector2(d.transform.origin.x, d.transform.origin.z).distance_to(q) < 0.01 and is_equal_approx(d.transform.basis.x.length(), 26.0):
				ringed += 1
				break
	ok(ringed == 3, "3D: a ring of radius 26 at each fragment's feet (%d of 3)" % ringed)
	v3.queue_free()
	# ---- Classic 2D: the same four picks draw without an error, each fragment as a tall six-point shard in its kind's colour round
	# a white inner shard (WorldView.shard_2d, which the draw path takes for a fragment)
	var w2 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1217})
	w2.terrain = null
	w2.picks.clear()
	for i in 3: w2.add_pick(w2.pp + Vector2(-90 + 90 * i, 70), "fragment", 0.0, kinds[i])
	w2.add_pick(w2.pp + Vector2(0, -80), "splinter", 1.0)
	var sv := SubViewport.new()
	sv.size = Vector2i(1560, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sv)
	var wv := WorldView.new()
	sv.add_child(wv)
	wv.bind(w2)
	var drawn := [0]
	wv.under.draw.connect(func() -> void: drawn[0] += 1)
	var errs := ErrCount.new()
	OS.add_logger(errs)
	await get_tree().process_frame
	await get_tree().process_frame
	OS.remove_logger(errs)
	ok(drawn[0] >= 1 and errs.n == 0, "2D: three fragments and a splinter drawn (%d draws), %d errors %s" % [drawn[0], errs.n, str(errs.seen)])
	var shapes_ok := true
	for k in kinds:
		var parts := WorldView.shard_2d(k, Vector2(100, 50))
		var box := Rect2(parts[0][0][0], Vector2.ZERO) if not parts.is_empty() else Rect2()
		if not parts.is_empty():
			for q in parts[0][0]: box = box.expand(q)
		shapes_ok = shapes_ok and parts.size() == 2 and (parts[0][0] as PackedVector2Array).size() == 6 and (parts[0][1] as Color).is_equal_approx(Content.fragment_col(k))
		shapes_ok = shapes_ok and (parts[1][1] as Color).is_equal_approx(Color(1, 1, 1)) and box.size.y >= 1.8 * box.size.x
		if parts.size() == 2:
			for q in parts[1][0]: shapes_ok = shapes_ok and Geometry2D.is_point_in_polygon(q, parts[0][0])
	ok(shapes_ok, "2D: each kind's shard has six points, is taller than wide, in its kind's colour, round a white inner shard")
	sv.queue_free()
	await get_tree().process_frame
	# ---- Reduce flashing: the sim still queues the burst and the ring (it never reads a display option); the views draw the ring calm
	Save.data.options.reduce_flash = true
	var wf := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1218})
	wf.bursts.clear()
	wf.fx.clear()
	var rc := Content.fragment_col("dread")
	wf.collect(wf.add_pick(wf.pp, "fragment", 0.0, "dread"))
	var rf := wf.fx.filter(func(f: Dictionary) -> bool: return f.k == "ring" and (f.col as Color).is_equal_approx(rc))
	ok(wf.bursts.size() == 1 and rf.size() == 1, "with Reduce flashing the sim still queues the burst (%d) and the ring (%d)" % [wf.bursts.size(), rf.size()])
	if rf.size() == 1:
		var vf := WorldView3D.new()
		add_child(vf)
		vf.bind(wf)
		vf.fx._lights.clear()
		vf.fx._consume_feed()
		var lit := vf.fx._lights.filter(func(l: Array) -> bool: return (l[1] as Color).is_equal_approx(rc))
		var f0: Dictionary = rf[0]
		f0.t = 0.1
		var calm3 := FX3D.ring_color(f0, 1.0, true)
		var full3 := FX3D.ring_color(f0, 1.0, false)
		var calm2 := WorldView.ring_color(f0, true)
		var full2 := WorldView.ring_color(f0, false)
		ok(lit.size() == 1 and is_equal_approx(float(lit[0][2]), FX3D.RING_LIGHT_CALM) and FX3D.RING_LIGHT_CALM < FX3D.RING_LIGHT,
			"3D, Reduce flashing: the pickup's ring lights the ground at %.1f, not %.1f (%s)" % [FX3D.RING_LIGHT_CALM, FX3D.RING_LIGHT, str(lit)])
		ok(calm3.a > 0.0 and calm3.a <= FX3D.RING_CALM * full3.a + 1.0e-6 and calm2.a > 0.0 and calm2.a <= FX3D.RING_CALM * full2.a + 1.0e-6,
			"Reduce flashing: the ring is drawn at %.2f of its alpha in 3D (%.2f, was %.2f) and Classic 2D (%.2f, was %.2f)" % [FX3D.RING_CALM, calm3.a, full3.a, calm2.a, full2.a])
		Save.data.options.reduce_flash = false
		vf.fx._lights.clear()
		f0.erase("seen")
		vf.fx._consume_feed()
		var lit2 := vf.fx._lights.filter(func(l: Array) -> bool: return (l[1] as Color).is_equal_approx(rc))
		ok(lit2.size() == 1 and is_equal_approx(float(lit2[0][2]), FX3D.RING_LIGHT), "3D, without it: the ring lights the ground at %.1f (%s)" % [FX3D.RING_LIGHT, str(lit2)])
		vf.free()                    # now: the runner disposes the worlds before a queued free would come
	Save.data = keep

## The owner's calls, quieter threat warnings (0.13 goal 6: the late screen under 15% near-white). View-side only: the sim's Tele.col
## stays. Stacked hostile discs share their strength (one is drawn at full strength), hostile fills, lines, boss rings and cones are
## lighter, and the hero's own blast rings are capped. Each warning must still read on Act V's ice and its ground (dE00 floors).
func _quiet_warning_tests() -> void:
	print("== calls: quieter threat warnings")
	# ---- the stack rule (restored from 0134856): one disc at full strength, n discs 1.5 / n each, never under 0.3
	ok(FX3D.tele_stack_k(0) == 1.0 and FX3D.tele_stack_k(1) == 1.0, "one hostile disc is drawn at full strength (tele_stack_k(1) = %.3f)" % FX3D.tele_stack_k(1))
	ok(is_equal_approx(FX3D.tele_stack_k(2), 0.75) and is_equal_approx(FX3D.tele_stack_k(4), 0.375) and is_equal_approx(FX3D.tele_stack_k(10), 0.3)
		and is_equal_approx(FX3D.TELE_STACK_MIN, 0.3) and is_equal_approx(FX3D.tele_stack_k(40), 0.3),
		"the stack rule: two discs 0.75 each, four 0.375, ten and forty at the floor 0.3 (%.3f, %.3f, %.3f, %.3f)" % [FX3D.tele_stack_k(2), FX3D.tele_stack_k(4),
		FX3D.tele_stack_k(10), FX3D.tele_stack_k(40)])
	var ks := [FX3D.HOSTILE_FILL_K, FX3D.FIRE_LINE_K, FX3D.BOSS_RING_K]
	ok(ks.all(func(k: float) -> bool: return k > 0.0 and k <= 1.0) and FX3D.HERO_GLOW_CAP > 0.0,
		"each factor in (0, 1]: fill %.2f, line %.2f, boss ring %.2f; the hero blast cap %.2f > 0" % (ks + [FX3D.HERO_GLOW_CAP]))
	# ---- the shader bodies the floors read (decal.gdshaderinc): a disc's fill once armed 0.55 + 0.18 (fill_k scales it, not the
	# edge or the hatching), a line's 0.3 + 0.45, a ring's band 0.25 + 0.5 x its pulse (0.8 held steady, the pulse's mean)
	var src := FileAccess.get_file_as_string("res://shaders/3d/decal.gdshaderinc")
	ok(src.contains("float fill = (step(r, prog) * 0.55 + 0.18) * fill_k;") and src.contains("a = (r < 1.0 ? fill : 0.0) + edge * (1.4 + pulse * step(0.8, prog));")
		and src.contains("a += step(0.5, fract((p.x + p.y) * 6.0 + time)) * 0.25;") and src.contains("a = step(side, 1.0) * (0.3 + 0.45 * step(UV.x, prog))")
		and src.contains("a = band * (0.25 + 0.5 * step(0.999, prog) * pulse) + rim;") and src.contains("float pulse = mix(0.6 + 0.4 * sin(time * 10.0), 0.8, calm);"),
		"the decal shader's bodies are the ones the floors below read (fill_k on the fill alone)")
	const DISC_BODY := 0.55 + 0.18
	const LINE_BODY := 0.3 + 0.45
	const RING_BODY := 0.25 + 0.5 * 0.8
	# ---- drawn through _decals in Act V: a lone Mortar disc, a Firebrand line, the Tide Bishop's ring, your own ground, the seal and a
	# fragment; then four Mortar discs on the hero and the same fragment
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	Save.data.options.sound = false
	var w := _world({"mode": "campaign", "stage": 4, "hero": 2, "seed": 4207})
	w.teles.clear()
	w.fx.clear()
	w.picks.clear()
	var v := WorldView3D.new()
	add_child(v)
	v.bind(w)
	var fx := v.fx
	var at := func(q: Vector2) -> int:                     # the pool slot drawn at q (each decal below has its own centre)
		for i in fx._decal_used:
			if Vector2(fx.decals[i].transform.origin.x, fx.decals[i].transform.origin.z).distance_to(q) < 0.01: return i
		return -1
	var o := w.pp
	var mortar := w.add_tele(0, o + Vector2(-300, 0), World.MORTAR_R, 1.0, 0.0, 1.0, true, false, -1, Color(Content.WARN, 0.55), World.MORTAR_TAG)
	var fire := w.add_tele(2, o + Vector2(0, 200), 0.0, 1.0, 1.0, 1.0, true, false, Content.El.FIRE, Color(World.FIRE_COL, 0.5), World.FIRE_TAG)
	fire.length = 300.0; fire.width = 40.0; fire.dir = Vector2.RIGHT
	var bell := w.add_tele(1, o + Vector2(300, -300), 260.0, 1.0, 0.0, 1.0, true, false, Content.El.COLD, Color(0.5, 0.95, 0.85, 0.5), "the tolling bell")
	bell.r2 = 150.0
	var own := w.add_tele(0, o + Vector2(-300, -300), 120.0, 0.0, 5.0, 1.0, false, true, Content.El.FIRE, Color(w.el(Content.El.FIRE), 0.5), "ground")
	var frag := w.add_pick(o + Vector2(0, -200), "fragment", 0.0, "rupture")
	fx._decals()
	var sm := at.call(mortar.pos) as int
	var sf := at.call(fire.pos + fire.dir * fire.length * 0.5) as int
	var sb := at.call(bell.pos) as int
	var sg := at.call(own.pos) as int
	var sr := at.call(frag.pos) as int
	ok(sm >= 0 and sf >= 0 and sb >= 0 and sg >= 0 and sr >= 0, "each is drawn (slots %d %d %d %d %d)" % [sm, sf, sb, sg, sr])
	if sm < 0 or sf < 0 or sb < 0 or sg < 0 or sr < 0:
		v.free()
		Save.data = keep
		return
	var one: Color = fx._decal_col[sm]
	ok(is_equal_approx(one.a, 0.85) and is_equal_approx(fx._decal_fill[sm], FX3D.HOSTILE_FILL_K),
		"a lone Mortar disc keeps today's 0.85 (its edge and hatching as strong as before); its fill alone at %.2f (%.3f, fill %.2f)" % [FX3D.HOSTILE_FILL_K, one.a, fx._decal_fill[sm]])
	var fl: Color = fx._decal_col[sf]
	var bl: Color = fx._decal_col[sb]
	ok(is_equal_approx(fl.a, 0.8 * FX3D.FIRE_LINE_K) and is_equal_approx(fx._decal_fill[sf], 1.0), "a Firebrand line at 0.8 x %.2f (%.3f)" % [FX3D.FIRE_LINE_K, fl.a])
	ok(is_equal_approx(bl.a, 0.8 * FX3D.BOSS_RING_K), "the Tide Bishop's ring at 0.8 x %.2f (%.3f)" % [FX3D.BOSS_RING_K, bl.a])
	ok(is_equal_approx((fx._decal_col[sg] as Color).a, 0.22) and is_equal_approx(fx._decal_fill[sg], 1.0), "your own burning ground is as before (%.3f)" % (fx._decal_col[sg] as Color).a)
	var ring_frag: Color = fx._decal_col[sr]
	ok(ring_frag == Color(Content.fragment_col("rupture"), 0.8) and is_equal_approx(fx._decal_fill[sr], 1.0),
		"a fragment's ring keeps Task 2's colour and 0.8 with the factors in place (%s)" % str(ring_frag))
	# the closing seal is the seal's own (its slam and posts), not a boss ring: drawn as before
	w.teles.clear()
	var seal := w.add_tele(1, o + Vector2(600, 600), 200.0, 1.0, 1.0, 0.0, true, false, -1, Color(World.SEAL_COL, 0.5), World.SEAL_TAG)
	seal.gap_ang = 0.6; seal.r2 = 170.0
	fx._decals()
	var ss := at.call(seal.pos) as int
	ok(ss >= 0 and is_equal_approx((fx._decal_col[ss] as Color).a, 0.8), "the closing seal keeps its 0.8 (%.3f)" % ((fx._decal_col[ss] as Color).a if ss >= 0 else -1.0))
	# four Mortar discs on the hero: each at 1.5 / 4 of the lone one's alpha, the fill at the fill factor on top; the fragment's ring unchanged
	w.teles.clear()
	var four: Array = []
	for k in 4: four.append(w.add_tele(0, o + Vector2(20 * k - 30, 15 * (k % 2)), World.MORTAR_R, 1.0, 0.0, 1.0, true, false, -1, Color(Content.WARN, 0.55), World.MORTAR_TAG))
	fx._decals()
	var four_ok := true
	var stacked := 1.0
	for z in four:
		var s4 := at.call(z.pos) as int
		four_ok = four_ok and s4 >= 0 and is_equal_approx(fx._decal_fill[s4], FX3D.HOSTILE_FILL_K)
		if s4 >= 0:
			stacked = minf(stacked, (fx._decal_col[s4] as Color).a)
	ok(four_ok and is_equal_approx(stacked, 0.85 * 0.375), "four stacked Mortar discs: each at 0.85 x 0.375 (%.3f)" % stacked)
	var sr2 := at.call(frag.pos) as int
	ok(sr2 >= 0 and fx._decal_col[sr2] == ring_frag, "and the fragment's ring is the same beside them (%s)" % str(fx._decal_col[sr2] if sr2 >= 0 else null))
	# ---- the hero's own blast: two Incineration rings round the hero share HERO_GLOW_CAP; a fragment pickup's ring at the hero and a
	# blast far off keep their strength. Four rings: ring_dim stays 1
	w.teles.clear()
	var ring := func(q: Vector2, c: Color) -> Dictionary: return {"k": "ring", "pos": q, "r": 0.0, "max": 120.0, "col": c, "life": 0.35, "t": 0.1}
	var blasts := [ring.call(o + Vector2(12, 5), Contagion.COL), ring.call(o + Vector2(-14, 9), Color("ff7b50"))]
	var pick_ring: Dictionary = ring.call(o + Vector2(3, -11), Content.fragment_col("greed"))
	var far: Dictionary = ring.call(o + Vector2(w.view_r * 0.8, 0), Color("ff7b50"))
	var blast_a := func() -> Array:                         # the drawn alphas: the blasts' sum, each blast's, the pickup's, the far one's
		fx._decals()
		var each: Array = []
		for f in blasts: each.append((fx._decal_col[at.call(f.pos)] as Color).a)
		return [each.reduce(func(s: float, x: float) -> float: return s + x, 0.0), each, (fx._decal_col[at.call(pick_ring.pos)] as Color).a,
			(fx._decal_col[at.call(far.pos)] as Color).a]
	w.fx.clear()
	w.fx.append_array(blasts + [pick_ring, far])
	var full: Array = blast_a.call()
	ok(is_equal_approx(full[0], FX3D.HERO_GLOW_CAP) and is_equal_approx(full[1][0], FX3D.HERO_GLOW_CAP * 0.5) and is_equal_approx(full[1][1], FX3D.HERO_GLOW_CAP * 0.5),
		"two blast rings at the hero (alpha 1 each) share the cap %.2f (%s)" % [FX3D.HERO_GLOW_CAP, str(full)])
	ok(is_equal_approx(full[2], 1.0) and is_equal_approx(full[3], 1.0), "a fragment pickup's ring at the hero and a blast at 0.8 view_r keep 1.0 (%.3f, %.3f)" % [full[2], full[3]])
	# the Incineration's burning ground near the hero is the hero's blast glow too: its fill joins the sum, its fill and edge take the factor
	var cg := w.contagion
	ok(cg != null, "the Emberwitch has an Incineration")
	if cg != null:
		var keep_zones: Array = cg.zones.duplicate()
		cg.zones.clear()
		var zfar := o + Vector2(w.view_r * 0.8, 120)
		for q in [o + Vector2(40, -30), o + Vector2(-40, 30), zfar]: cg.zones.append({"pos": q, "r": 85.0, "t": 0.0, "next": 1.0, "power": 1.0})
		w.fx.clear()
		w.fx.append_array(blasts)
		fx._decals()
		var zsum := 0.0
		for f in blasts: zsum += (fx._decal_col[at.call(f.pos)] as Color).a
		var z0 := at.call(o + Vector2(40, -30)) as int
		var z1 := at.call(o + Vector2(-40, 30)) as int
		zsum += (fx._decal_col[z0] as Color).a + (fx._decal_col[z1] as Color).a
		var want_k := FX3D.HERO_GLOW_CAP / (2.0 + 2.0 * FX3D.zone_alpha(0.0))
		ok(is_equal_approx(zsum, FX3D.HERO_GLOW_CAP) and is_equal_approx((fx._decal_col[z0 + 1] as Color).a, 0.7 * want_k)
			and is_equal_approx((fx._decal_col[at.call(zfar)] as Color).a, 0.3),
			"two burning grounds and two blast rings at the hero share the cap (sum %.3f, each ground's edge at 0.7 x %.3f); one far off keeps 0.3" % [zsum, want_k])
		cg.zones.clear()
		cg.zones.append_array(keep_zones)
	w.fx.clear()
	w.fx.append(ring.call(o + Vector2(12, 5), Color(Contagion.COL, 0.5)))
	fx._decals()
	ok(is_equal_approx((fx._decal_col[at.call(o + Vector2(12, 5))] as Color).a, 0.5), "a lone blast under the cap is drawn as before (0.5)")
	# with Reduce flashing (Task 2's RING_CALM on every ring) and the cap together: each ring calm, and the blasts' sum still at most the cap
	Save.data.options.reduce_flash = true
	w.fx.clear()
	w.fx.append_array(blasts + [pick_ring, far])
	var calm: Array = blast_a.call()
	ok(calm[0] <= FX3D.HERO_GLOW_CAP + 1e-6 and calm[1].all(func(x: float) -> bool: return x <= FX3D.RING_CALM + 1e-6)
		and is_equal_approx(calm[2], FX3D.RING_CALM) and is_equal_approx(calm[3], FX3D.RING_CALM),
		"Reduce flashing and the cap: blasts %s (sum %.3f, at most %.2f), the pickup's ring and the far one at RING_CALM %.2f (%.3f, %.3f)" % [str(calm[1]), calm[0],
		FX3D.HERO_GLOW_CAP, FX3D.RING_CALM, calm[2], calm[3]])
	Save.data.options.reduce_flash = false
	# ---- the floors: each warning drawn over Act V's ice and its ground (ground.lerp(colour, alpha) against the ground, CIEDE2000).
	# Ice: water.gdshader's mid ice albedo (linear 0.32, 0.43, 0.51) at the lit median L* 58 (docs/OPTIMIZATION.md goal 6). Ground:
	# Act V's terrain palette (Content.STAGES[4] g0, g1, g2). Act V's liquid is water: it has no lava ground
	var alb := Vector3(0.32, 0.43, 0.51)
	var lo := 0.0
	var hi := 3.0
	for it in 50:
		var m := (lo + hi) * 0.5
		if _lab(Color(alb.x * m, alb.y * m, alb.z * m).linear_to_srgb()).x < 58.0: lo = m
		else: hi = m
	var ice := Color(alb.x * lo, alb.y * lo, alb.z * lo).linear_to_srgb()
	var st: Dictionary = Content.STAGES[4]
	var grounds := [ice, Content.col(String(st.g0)), Content.col(String(st.g1)), Content.col(String(st.g2))]
	ok(String(Content.TERRAIN[4].liquid) == "water" and absf(_lab(ice).x - 58.0) < 0.1, "the grounds: Act V's ice at L* %.1f and its palette (its liquid is water)" % _lab(ice).x)
	var floor_de := func(c: Color, a: float) -> float:
		var lowest := 1e9
		for g in grounds: lowest = minf(lowest, _de00(g, g.lerp(Color(c.r, c.g, c.b), a)))
		return lowest
	var d_one: float = floor_de.call(one, one.a * FX3D.HOSTILE_FILL_K * DISC_BODY)
	var d_four: float = floor_de.call(one, stacked * FX3D.HOSTILE_FILL_K * DISC_BODY)
	var d_line: float = floor_de.call(fl, fl.a * LINE_BODY)
	var d_ring: float = floor_de.call(bl, bl.a * RING_BODY)
	ok(d_one >= 10.0, "floor: a lone Mortar's fill reads at %.1f dE00 at least on ice and ground (>= 10)" % d_one)
	ok(d_four >= 5.0, "floor: one of four stacked Mortar fills at %.1f (>= 5)" % d_four)
	ok(d_line >= 10.0, "floor: a Firebrand line at %.1f (>= 10)" % d_line)
	ok(d_ring >= 10.0, "floor: the Tide Bishop's ring at %.1f (>= 10)" % d_ring)
	print("  floors (dE00, the lowest of ice and ground): Mortar %.1f, one of four %.1f, Firebrand line %.1f, boss ring %.1f" % [d_one, d_four, d_line, d_ring])
	v.free()
	Save.data = keep

func _rules_tests() -> void:
	print("== 0.13: Torment flattens for the campaign and each tier adds a rule")
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	Save.data.options.sound = false
	# ---- the tables
	var hp_want := [1.0, 1.35, 1.7, 2.1, 2.8, 3.2, 3.9]
	var dmg_want := [1.0, 1.1, 1.2, 1.3, 1.5, 1.5, 1.6]
	var tc_ok: bool = Content.TORMENT_CAMPAIGN.size() == 7
	for n in mini(7, Content.TORMENT_CAMPAIGN.size()):
		tc_ok = tc_ok and absf(float(Content.TORMENT_CAMPAIGN[n].hp) - hp_want[n]) < 1e-6 and absf(float(Content.TORMENT_CAMPAIGN[n].dmg) - dmg_want[n]) < 1e-6
	ok(tc_ok, "TORMENT_CAMPAIGN holds the flatter hp and dmg values")
	var th := [1.0, 1.6, 2.4, 3.6, 5.2, 7.4, 10.5]
	var td := [1.0, 1.25, 1.5, 1.8, 2.15, 2.55, 3.0]
	var t_ok := true
	for n in 7: t_ok = t_ok and absf(float(Content.TORMENT[n].hp) - th[n]) < 1e-6 and absf(float(Content.TORMENT[n].dmg) - td[n]) < 1e-6
	ok(t_ok, "Content.TORMENT is unchanged")
	ok(Content.TORMENT_RULES == ["Threats come sooner.", "Elites lead some packs.", "A third Lockdown comes.", "Elites burst when they die.", "Seals close in every act.", "Packs charge sooner."], "TORMENT_RULES holds the six sentences")
	# ---- which table applies
	var c0 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1401, "torment": 0})
	var c3 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1401, "torment": 3})
	ok(absf(c3.hp_mult() / c0.hp_mult() - 2.1) < 1e-4, "a campaign T3 hp_mult is 2.1 x T0 (%.4f)" % (c3.hp_mult() / c0.hp_mult()))
	ok(absf(c3.dmg_mult() / c0.dmg_mult() - 1.3) < 1e-4, "a campaign T3 dmg_mult is 1.3 x T0")
	ok(absf(c3.torment_hp() - 2.1) < 1e-6 and absf(c3.torment_dmg() - 1.3) < 1e-6, "torment_hp and torment_dmg read the campaign table")
	var node := {"id": 0, "x": 0, "y": 0, "tier": 2, "biome": 1, "mods": [], "kind": "map", "done": false, "open": true}
	var a0 := _world({"mode": "atlas", "node": node, "hero": 0, "seed": 1402, "torment": 0})
	var a3 := _world({"mode": "atlas", "node": node, "hero": 0, "seed": 1402, "torment": 3})
	ok(absf(a3.hp_mult() / a0.hp_mult() - 3.6) < 1e-4, "an atlas T3 hp_mult is 3.6 x T0")
	var d3 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1403, "daily": true, "mods": [], "torment": 3})
	ok(absf(d3.torment_hp() - 3.6) < 1e-6 and absf(d3.torment_dmg() - 1.8) < 1e-6, "a Daily reads Content.TORMENT")
	# ---- rule()
	var any0 := false
	for n in range(1, 7): any0 = any0 or c0.rule(n)
	ok(not any0, "at T0 no rule applies")
	ok(c3.rule(1) and c3.rule(2) and c3.rule(3) and not c3.rule(4), "in a campaign T3 rules 1-3 are true and rule 4 is false")
	var anyx := false
	for n in range(1, 7): anyx = anyx or d3.rule(n) or a3.rule(n)
	ok(not anyx, "a Daily or an atlas run applies no rule")
	# ---- rule I
	var ca := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1404, "torment": 0})
	var ca1 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1404, "torment": 1})
	var c1 := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1404, "torment": 1})
	var c00 := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1404, "torment": 0})
	ok(ca.threat_t() == 320.0 and c00.threat_t() == 300.0 and ca1.threat_t() == 230.0 and c1.threat_t() == 210.0, "rule I: threats come at 210 s, 230 s in Act I (%.0f %.0f %.0f %.0f)" % [ca.threat_t(), c00.threat_t(), ca1.threat_t(), c1.threat_t()])
	# ---- rule II
	var toasts: Array = []
	var w2 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1405, "torment": 2})
	w2.toast.connect(func(t, _c): toasts.append(t))
	w2.t = 100.0
	for n in 40: w2.spawn_pack(3, Vector2.RIGHT)
	ok(int(w2.metrics.get("elite_packs", 0)) == 10, "rule II: 40 packs at T2 give 10 elite-led ones (%d)" % int(w2.metrics.get("elite_packs", 0)))
	ok(toasts.count("Elites lead some packs.") == 1, "two or more elite-led packs give one toast (%d)" % toasts.count("Elites lead some packs."))
	ok(int(w2.metrics.get("rules", {}).get(2, 0)) >= 1, "metrics.rules counts rule II")
	var w2b := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1405, "torment": 1})
	w2b.t = 100.0
	for n in 40: w2b.spawn_pack(3, Vector2.RIGHT)
	ok(int(w2b.metrics.get("elite_packs", 0)) == 0, "at T1 no pack is elite-led")
	var w2c := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1405, "torment": 2})
	w2c.t = 100.0
	for n in 40: w2c.spawn_row(1, Vector2.RIGHT)
	ok(int(w2c.metrics.get("elite_packs", 0)) == 0, "a row of one is not a pack")
	# ---- rule III
	var l3 := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1406, "torment": 3})
	var l3a := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1406, "torment": 3})
	var l2 := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1406, "torment": 2})
	var l2a := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1406, "torment": 2})
	ok(l3.lockdown_times() == [180.0, 270.0, 390.0] and l3a.lockdown_times() == [270.0, 390.0], "rule III: T3 lockdown times (%s %s)" % [str(l3.lockdown_times()), str(l3a.lockdown_times())])
	ok(l2.lockdown_times() == [270.0, 390.0] and l2a.lockdown_times() == [390.0], "at T2 the Lockdown times stay")
	var la := _world({"mode": "atlas", "node": node, "hero": 0, "seed": 1406, "torment": 3})
	ok(la.lockdown_times() == [270.0, 390.0], "an atlas run keeps its Lockdown times")
	# ---- rule IV
	for tm in [4, 3]:
		var w4 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1407, "torment": tm})
		w4.t = 100.0
		var tl: Array = []
		w4.toast.connect(func(t, _c): tl.append(t))
		var i := w4.spawn_foe(Content.E.BRUTE, w4.pp + Vector2(400, 0), 1)
		w4.sw.affix[i] = 0
		w4.sw.hp[i] = 0.0
		var before := w4.teles.size()
		w4._on_kill(i)
		var vt := 0
		for z in w4.teles: if z.tag == "volatile" and absf(z.r - 60.0) < 0.01 and absf(z.arm_max - 0.7) < 0.01: vt += 1
		if tm == 4: ok(vt == 1 and tl.has("Elites burst when they die."), "rule IV: a plain elite bursts at T4 (%d)" % vt)
		else: ok(vt == 0 and w4.teles.size() == before, "at T3 a plain elite does not burst")
	# ---- rule V
	var w5 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1408, "torment": 5})
	var w4a := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1408, "torment": 4})
	w5.t = 230.0
	w4a.t = 230.0
	ok(w5.threat_open("seal") and not w4a.threat_open("seal"), "rule V: the seal is open in Act I at T5 and not at T4")
	w5.t = 100.0
	ok(not w5.threat_open("seal"), "the seal stays shut before threat_t")
	ok(Director.SEAL_EVERY_RULE == Vector2(30, 40) and Director.SEAL_EVERY == Vector2(45.0, 60.0), "SEAL_EVERY_RULE is 30 to 40 s")
	w5.t = 240.0
	w5.director.seal_t = -1.0
	w5.director._step_seal()
	var gap: float = w5.director.seal_t - 240.0
	ok(w5.director.seal_t > 0.0, "the Director plans a seal at T5 in Act I")
	w5.t = w5.director.seal_t + 0.01
	w5.director._step_seal()
	gap = w5.director.seal_t - w5.t
	ok(gap >= 30.0 - 0.02 and gap <= 40.0 + 0.02, "the seal gap at T5 is in [30, 40] (%.1f)" % gap)
	# ---- rule VI
	var w6 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1409, "torment": 6})
	var w65 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1409, "torment": 5})
	ok(w6.hold_s() == 1.5 and w6.charge_k() == 1.8, "rule VI: T6 holds 1.5 s and charges x1.8")
	ok(w65.hold_s() == World.HOLD and w65.charge_k() == World.CHARGE_K, "at T5 the hold and the charge are the constants")
	# ---- the teaching
	var w3 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1410, "torment": 3})
	var st: Array = []
	w3.toast.connect(func(t, _c): st.append(t))
	w3.step(1.0 / 60.0)
	var starts: Array = st.filter(func(x): return String(x).begins_with("Torment III: "))
	ok(starts.size() == 1 and String(starts[0]).contains("Threats come sooner.") and String(starts[0]).contains("Elites lead some packs.") and String(starts[0]).contains("A third Lockdown comes."), "the start toast at T3 holds all three rules (%s)" % str(starts))
	var w0t := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1410, "torment": 0})
	var s0: Array = []
	w0t.toast.connect(func(t, _c): s0.append(t))
	w0t.step(1.0 / 60.0)
	ok(s0.filter(func(x): return String(x).begins_with("Torment")).is_empty(), "Normal has no start toast")
	ok(Screens.torment_sub(2).contains("Elites lead some packs.") and Screens.torment_sub(2).contains("+30% loot"), "the T2 tile sub-line names the rule (%s)" % Screens.torment_sub(2))
	ok(Screens.opened_text("Torment III") == "Torment III (Modes): A third Lockdown comes." and Screens.opened_text("Act II") == "Act II", "an opened Torment entry names its rule (%s)" % Screens.opened_text("Torment III"))
	ok(CampPages.HOW_TO.any(func(e): return e[0] == "Torment rules" and e[1] == "Each Torment tier adds one rule. The rules stack."), "How to play has the Torment rules row")
	# ---- the notes of rules I, III, V and VI: once per run, counted every time, and not at their boundaries
	var nt := func(w: World, sentence: String, bag: Array) -> void: w.toast.connect(func(t, _c): if t == sentence: bag.append(t))
	var rn := func(w: World, n: int) -> int: return int(w.metrics.rules.get(n, 0))
	# rule I: a threat note before the tier-0 threat time
	var b1: Array = []
	var n1 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1420, "torment": 1})
	nt.call(n1, "Threats come sooner.", b1)
	n1.t = 250.0
	for q in 2: n1.make_warden(n1.spawn_foe(Content.E.BRUTE, n1.pp + Vector2(400, 0), 0))
	ok(rn.call(n1, 1) == 2 and b1.size() == 1, "rule I: two threat notes before 300 s count 2 and toast once (%d, %d)" % [rn.call(n1, 1), b1.size()])
	var n1b := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1420, "torment": 1})
	n1b.t = 300.0
	n1b.make_warden(n1b.spawn_foe(Content.E.BRUTE, n1b.pp + Vector2(400, 0), 0))
	ok(rn.call(n1b, 1) == 0, "rule I: a threat note at the tier-0 threat time does not note")
	var n1c := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1420, "torment": 1})
	n1c.t = 321.0
	n1c.make_warden(n1c.spawn_foe(Content.E.BRUTE, n1c.pp + Vector2(400, 0), 0))
	ok(rn.call(n1c, 1) == 0, "rule I: nor in Act I after 320 s")
	# rule III: the added Lockdown is the first one to start
	var b3: Array = []
	var n3 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1421, "torment": 3})
	nt.call(n3, "A third Lockdown comes.", b3)
	var s3: bool = n3.lockdown.start(n3)
	n3.lockdown.stop(n3, false)
	var s3b: bool = n3.lockdown.start(n3)
	ok(s3 and s3b and rn.call(n3, 3) == 2 and b3.size() == 1, "rule III: the first Lockdown (_next 0) twice counts 2 and toasts once (%d, %d)" % [rn.call(n3, 3), b3.size()])
	var n3b := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1421, "torment": 3})
	n3b.lockdown._next = 1
	n3b.lockdown.start(n3b)
	ok(rn.call(n3b, 3) == 0, "rule III: the second Lockdown's start does not note")
	var n3c := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1421, "torment": 2})
	n3c.lockdown.start(n3c)
	ok(rn.call(n3c, 3) == 0, "rule III: nothing at T2")
	# rule V: a seal in Acts I-III
	var b5: Array = []
	var n5 := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1422, "torment": 5})
	nt.call(n5, "Seals close in every act.", b5)
	n5.t = 250.0
	n5.add_seal()
	n5.add_seal()
	ok(rn.call(n5, 5) == 2 and b5.size() == 1, "rule V: two seals in Act I count 2 and toast once (%d, %d)" % [rn.call(n5, 5), b5.size()])
	var n5b := _world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 1422, "torment": 5})
	n5b.t = 250.0
	n5b.add_seal()
	ok(rn.call(n5b, 5) == 0, "rule V: a seal in Act IV does not note")
	var n5c := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1422, "torment": 5})
	n5c.t = 250.0
	n5c.add_seal()
	ok(rn.call(n5c, 5) == 1, "rule V: a seal in Act III notes")
	# rule VI: a row lifts
	var b6: Array = []
	var n6 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1423, "torment": 6})
	nt.call(n6, "Packs charge sooner.", b6)
	n6.t = 300.0
	var made6 := n6.spawn_row(3, Vector2.RIGHT)
	n6.lift_foe(0)
	n6.lift_foe(1)
	ok(made6 >= 2 and rn.call(n6, 6) == 2 and b6.size() == 1, "rule VI: two lifts count 2 and toast once (%d made, %d, %d)" % [made6, rn.call(n6, 6), b6.size()])
	var n65 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1423, "torment": 5})
	n65.t = 300.0
	n65.spawn_row(3, Vector2.RIGHT)
	n65.lift_foe(0)
	ok(rn.call(n65, 6) == 0, "rule VI: a lift at T5 does not note")
	# ---- Normal
	var nm := _world({"mode": "campaign", "stage": 3, "hero": 0, "seed": 1411, "torment": 0})
	nm.t = 150.0
	var s: Dictionary = Content.STAGES[3]
	var want_h := float(s.hp) * (1.0 + nm.rt() / 110.0) * float(Content.TORMENT[0].hp) * nm.stats.value("foe_hp", 1.0)
	if nm.pace < 1.0: want_h = float(s.hp) * (1.0 + nm.rt() / 110.0) * (1.0 + World.HP_LATE_K * pow(clampf(nm.t / Content.STAGE_TIME, 0.0, 1.0), World.HP_LATE_P)) * nm.stats.value("foe_hp", 1.0)
	ok(absf(nm.hp_mult() - want_h) < want_h * 1e-5, "at T0 hp_mult is 0.12.2's expression")
	Save.data = keep

func _bossturn_tests() -> void:
	print("== 0.13: boss life and the act's length on the phone")
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	Save.data.options.sound = false
	# ---- the tables
	var hps := [1.0, 1.5, 2.2, 3.0, 4.0]
	var shares := [1.0, 1.2, 1.1, 0.8, 0.8]
	var table_ok := Bosses.BOSS_LIFE.size() == 5
	for a in 5: table_ok = table_ok and absf(float(Bosses.BOSS_LIFE[a]) - 80080.0 * hps[a] * shares[a]) < 0.5
	ok(table_ok, "BOSS_LIFE is 80,080 x the act's foe life x [1.0, 1.2, 1.1, 0.8, 0.8] (%s)" % str(Bosses.BOSS_LIFE))
	ok(Bosses.BOSS_TORMENT == [1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2], "BOSS_TORMENT runs 1.0 to 2.2 (%s)" % str(Bosses.BOSS_TORMENT))
	# ---- boss life in play
	var w := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1101, "torment": 2})
	w.bosses.spawn_stage_boss(false)
	var mh: float = w.sw.mhp[w.sw.index_of(w.bosses.stage_uids[0])]
	ok(absf(mh - 193793.6 * 1.4) < 1.0 and absf(w.boss_max - mh) < 0.01, "a campaign boss in act 3 at Torment II has the table's life x1.4 (%.1f)" % mh)
	var wt := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1102, "torment": 2})
	wt.bosses.spawn_stage_boss(true)
	var twin_ok: bool = wt.bosses.stage_uids.size() == 2
	for u in wt.bosses.stage_uids: twin_ok = twin_ok and absf(wt.sw.mhp[wt.sw.index_of(u)] - 193793.6 * 1.4 * 0.62) < 1.0
	ok(twin_ok, "twinned: two bosses, each x0.62 (%d)" % wt.bosses.stage_uids.size())
	var wh := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1103, "torment": 2})
	wh.map_mods = ["hardened"]
	wh.bosses.spawn_stage_boss(false)
	var hh: float = wh.sw.mhp[wh.sw.index_of(wh.bosses.stage_uids[0])]
	ok(absf(hh - 193793.6 * 1.4 * 1.4) < 1.0, "hardened: x1.4 (%.1f)" % hh)
	var wd := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1104, "daily": true, "mods": []})
	wd.bosses.spawn_stage_boss(false)
	ok(wd.daily and absf(wd.sw.mhp[wd.sw.index_of(wd.bosses.stage_uids[0])] - 80080.0) < 0.5, "the Daily takes the table's life too")
	# ---- the atlas, the Guardian and the Herald keep their own life
	var node := {"id": 0, "x": 0, "y": 0, "tier": 3, "biome": 1, "mods": [], "kind": "map", "done": false, "open": true}
	var wa := _world({"mode": "atlas", "node": node, "hero": 0, "seed": 1105})
	wa.t = 480.0
	wa.bosses.spawn_stage_boss(false)
	var ah: float = wa.sw.mhp[wa.sw.index_of(wa.bosses.stage_uids[0])]
	var want_a := 1400.0 * wa.hp_mult() * 2.2
	ok(absf(ah - want_a) < want_a * 1e-4, "an atlas boss keeps today's expression (%.1f vs %.1f)" % [ah, want_a])
	var wg := _world({"mode": "rift", "gr": 3, "hero": 0, "seed": 1106})
	wg.bosses.spawn_guardian()
	var gh: float = wg.sw.mhp[wg.sw.index_of(wg.bosses.guardian_uid)]
	ok(absf(gh - 2600.0 * wg.hp_mult()) < 1.0, "the Rift Guardian keeps its life (%.1f)" % gh)
	var wp := _world({"mode": "pinnacle", "stage": 4, "hero": 0, "seed": 1107})
	wp.bosses._do_spawn_herald()
	var ph: float = wp.sw.mhp[wp.sw.index_of(wp.bosses.herald_uid)]
	ok(absf(ph - 24000.0 * (0.5 + 0.05 * maxf(1.0, float(wp.lvl)))) < 1.0, "the Herald keeps its life (%.1f)" % ph)
	# ---- a won act records its phone minutes
	Save.data.playlog = Save.defaults().playlog
	var ww := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1108})
	ww.wall0_ms = Time.get_ticks_msec() - 630000
	ww.t = 480.0
	ww.end_run(true)
	var won: Array = Save.data.playlog.won
	ok(won.size() == 1 and int(won[0][0]) == 3 and absf(float(won[0][1]) - 8.0) < 0.01 and absf(float(won[0][2]) - 10.5) < 0.05,
		"a won act appends [act, game minutes, phone minutes] (%s)" % str(won))
	ok(int(Save.data.playlog.abandoned) == 0, "a win is not an abandon")
	# ---- an abandon
	var wq := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1109})
	wq.end_run(false, true)
	ok(int(Save.data.playlog.abandoned) == 1 and Save.data.playlog.won.size() == 1, "a quiet end adds 1 to abandoned and no won entry")
	var wl := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1110})
	wl.end_run(false)
	ok(int(Save.data.playlog.abandoned) == 1 and Save.data.playlog.won.size() == 1, "a death is neither a win nor an abandon")
	# ---- an atlas win is not a campaign act: no won entry (R24)
	var wat := _world({"mode": "atlas", "node": {"id": 0, "x": 0, "y": 0, "tier": 1, "biome": 1, "mods": [], "kind": "map", "done": false, "open": true}, "hero": 0, "seed": 1114})
	wat.t = 300.0
	wat.end_run(true)
	ok(Save.data.playlog.won.size() == 1, "an atlas win adds no won entry (%s)" % str(Save.data.playlog.won))
	# ---- the newest 60 are kept
	Save.data.playlog.won = []
	for k in 65: Save.data.playlog.won.append([1, float(k), 1.0])
	var wn := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1111})
	wn.t = 60.0
	wn.end_run(true)
	var wk: Array = Save.data.playlog.won
	ok(wk.size() == 60 and absf(float(wk[0][1]) - 6.0) < 0.01 and absf(float(wk[59][1]) - 1.0) < 0.01, "the play log keeps the newest 60 won acts (%d)" % wk.size())
	# ---- an old profile: days that are not strings, no won, no abandoned
	Save.data.playlog = {"days": [3, "2026-12-10", null], "minutes": 12.5, "runs": {"campaign A1 T0": [3, 2]}, "deaths": {"brute": 1}}
	Save._normalise_playlog()
	var pl: Dictionary = Save.data.playlog
	ok(pl.days == ["2026-12-10"], "days keep only the strings (%s)" % str(pl.days))
	ok(pl.won == [] and int(pl.abandoned) == 0 and absf(float(pl.minutes) - 12.5) < 0.001, "a play log without won or abandoned gets both (%s)" % str(pl))
	var wo := _world({"mode": "campaign", "stage": 2, "hero": 0, "seed": 1112})
	wo.t = 300.0
	wo.end_run(true)
	var wz := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 1113})
	wz.end_run(false, true)
	var rep := Diag.report_text()
	ok(rep.contains("-- play log --") and rep.contains("won acts (median game / phone minutes):") and rep.contains("A3: 1 won") and rep.contains("abandoned 1"),
		"the report prints the won acts and the abandons")
	# ---- RF1 through the real load path (0.13 final review F6): a 0.12.x profile file on disk (its play log has no won and no
	# abandoned, and a day that is not a string) loads through Save.load_profile; a run then adds to it and Copy report prints it
	var keep_path: String = Save.path
	Save.path = "user://test_rf1_profile.json"
	for sfx in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path + sfx))
	var f12 := FileAccess.open(Save.path, FileAccess.WRITE)
	f12.store_string(JSON.stringify({"gold": 40, "seen_version": "0.12.2", "options": {"sound": false},
		"playlog": {"days": [20261201, "2026-12-02", "2026-12-05"], "minutes": 95.5, "runs": {"campaign A1 T0": [4, 3], "campaign A2 T0": [2, 1]},
			"deaths": {"brute": 2}}}))
	f12.close()
	Save.load_profile()
	var pl12: Dictionary = Save.data.playlog
	var days12 := str(pl12.days)
	var loaded_ok: bool = pl12.days == ["2026-12-02", "2026-12-05"] and pl12.won == [] and int(pl12.abandoned) == 0 and absf(float(pl12.minutes) - 95.5) < 0.001 \
		and pl12.runs.has("campaign A2 T0") and int(Save.data.gold) == 40
	var w12 := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 1115})
	w12.t = 420.0
	w12.end_run(true)
	var won12: Array = Save.data.playlog.won
	var runs12: Array = Save.data.playlog.runs.get("campaign A2 T0", [])
	var rep12 := Diag.report_text()
	ok(loaded_ok and won12.size() == 1 and int(won12[0][0]) == 2 and absf(float(won12[0][1]) - 7.0) < 0.01 and runs12.size() == 2 and int(runs12[0]) == 3
		and int(runs12[1]) == 2,
		"RF1: a 0.12.x profile file loads through Save.load_profile (days %s, a won list, abandoned 0) and a won Act II then adds to it (%s, runs %s)" % [days12,
		str(won12), str(runs12)])
	ok(rep12.contains("-- play log --") and rep12.contains("first 2026-12-02") and rep12.contains("campaign A2 T0: runs 3, wins 2") and rep12.contains("A2: 1 won")
		and rep12.contains("abandoned 0") and rep12.contains("deaths by cause: brute 2"),
		"RF1: and Copy report (Diag.report_text) prints the loaded log with the new run")
	for sfx in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.path + sfx))
	Save.path = keep_path
	Save.data = keep
	_turn_tests()
	Save.data = keep

## A campaign boss fight to test the turn on: no props, a hero who cannot die and has no weapons (the boss's life moves only
## when a test sets it), the act's boss (or twins) spawned.
func _turn_world(stage: int, sd: int, twin: bool = false) -> World:
	var w := _world({"mode": "campaign", "stage": stage, "hero": 0, "seed": sd})
	w.terrain.props_on = false
	w.stats.set_source("t", [["max_hp", "add", 1e7], ["regen", "add", 1e6]])
	w.hp = 1e7
	w.weapons.clear()
	w.bosses.spawn_stage_boss(twin)
	return w

## Sets boss u's life to `frac` of its most.
func _boss_life(w: World, u: int, frac: float) -> void:
	var i := w.sw.index_of(u)
	w.sw.hp[i] = w.sw.mhp[i] * frac

## How many "<boss> rages" banners a test caught.
func _rages(got: Array) -> int:
	var c := 0
	for b in got:
		if String(b[0]).ends_with(" rages"): c += 1
	return c

## The attacks a tyrant is offered (weight above 0) at range d.
func _offered(w: World, st: Dictionary, guardian: bool, d: float) -> Array:
	var out := []
	for o in w.bosses.attack_opts(st, guardian, d):
		if float(o[1]) > 0.0: out.append(String(o[0]))
	return out

## 0.13 goal 4, the turn: the first time a stage tyrant falls under half life it roars for ROAR_T (it stands, hittable; a
## banner and a shake). In Acts II-V two rows of 10 then come, once a fight. A turned boss has its act's new attack.
func _turn_tests() -> void:
	print("== 0.13: the turn at half life")
	const DT := 1.0 / 60.0
	# ---- the roar
	var w := _turn_world(1, 1201)
	var got: Array = []
	w.banner.connect(func(t: String, s: String, _c: Color, h: float = 2.8) -> void: got.append([t, s, h]))
	var u: int = w.bosses.stage_uids[0]
	for k in 30: w.step(DT)
	var st: Dictionary = w.bosses.bstate[u]
	ok(Bosses.ROAR_T == 1.2 and st.has("turned") and not bool(st.turned), "ROAR_T is 1.2; a boss at full life has not turned")
	_boss_life(w, u, 0.49)
	w.shake = 0.0
	w.step(DT)
	var i := w.sw.index_of(u)
	ok(bool(st.get("turned", false)) and int(st.s) == Bosses.ROAR, "within one tick of half life the boss roars (state %d)" % int(st.s))
	ok(got.has(["Cindermaw rages", "It calls its pack.", Bosses.ROAR_T]), "Act II's banner: \"Cindermaw rages\", \"It calls its pack.\", held ROAR_T (%s)" % str(got))
	# R36 (0.13 final review): Act I's turn calls no pack; its line says what its half life does (Bosses._tyrant: it walks faster,
	# winds up sooner, rests less)
	var w1t := _turn_world(0, 1204)
	var got1: Array = []
	w1t.banner.connect(func(t: String, s: String, _c: Color, h: float = 2.8) -> void: got1.append([t, s, h]))
	var u1t: int = w1t.bosses.stage_uids[0]
	w1t.step(DT)
	var st1t: Dictionary = w1t.bosses.bstate[u1t]
	var spd1 := w1t.sw.spd[w1t.sw.index_of(u1t)] if int(st1t.s) == Bosses.CHASE else -1.0
	_boss_life(w1t, u1t, 0.49)
	w1t.step(DT)
	var spd2 := -1.0
	for k in 240:
		w1t.step(DT)
		if bool(st1t.turned) and int(st1t.s) == Bosses.CHASE:
			spd2 = w1t.sw.spd[w1t.sw.index_of(u1t)]
			break
	ok(got1.has(["Elder Thornback rages", "It moves and strikes faster.", Bosses.ROAR_T]) and Bosses.TURN_SAY == ["It moves and strikes faster.", "It calls its pack."]
		and not got1.any(func(b): return String(b[1]).contains("pack")) and w1t.tears.is_empty(),
		"Act I's banner: \"Elder Thornback rages\", \"It moves and strikes faster.\", held ROAR_T, no pack named and none comes (%s)" % str(got1))
	ok(spd1 > 0.0 and spd2 > spd1, "and it does move faster once it chases again after its roar (speed %.1f, then %.1f)" % [spd1, spd2])
	ok(w.shake > 0.0, "the screen shakes (%.2f)" % w.shake)
	var h0 := w.sw.hp[i]
	w.hit(i, 100.0, 0, Vector2.ZERO, 0.0, 1)
	ok(w.sw.hp[w.sw.index_of(u)] < h0, "a hit during the roar lowers its life: it is not invulnerable")
	var p0 := w.sw.pos[w.sw.index_of(u)]
	var still := 0
	for k in 120:
		w.step(DT)
		if w.sw.pos[w.sw.index_of(u)].distance_to(p0) > 0.01: break
		still += 1
	ok(absi(still - roundi(Bosses.ROAR_T / DT)) <= 1 and int(st.s) != Bosses.ROAR, "it stands still for 1.2 s (%d ticks), then fights on" % still)
	# ---- only once
	_boss_life(w, u, 0.9)
	for k in 5: w.step(DT)
	_boss_life(w, u, 0.4)
	for k in 90: w.step(DT)
	ok(_rages(got) == 1, "raised over half and dropped under again: no second banner (%d)" % _rages(got))
	var wk := _turn_world(1, 1203)
	var gk: Array = []
	wk.banner.connect(func(t: String, s: String, _c: Color, _h: float = 2.8) -> void: gk.append([t, s]))
	var uk: int = wk.bosses.stage_uids[0]
	wk.step(DT)
	_boss_life(wk, uk, 0.0)
	wk.step(DT)
	ok(_rages(gk) == 0 and wk.sw.index_of(uk) < 0, "a boss killed outright from full life does not roar (%s)" % str(gk))

	# ---- a wind-up in hand at the turn is called off: its telegraph is taken back
	var wc := _turn_world(4, 1202)
	var uc: int = wc.bosses.stage_uids[0]
	wc.step(DT)
	var sc: Dictionary = wc.bosses.bstate[uc]
	wc.teles.clear()
	wc.bosses._begin_attack(sc, "slam", false, false, wc.sw.pos[wc.sw.index_of(uc)])
	var had := wc.teles.size()
	_boss_life(wc, uc, 0.45)
	wc.step(DT)
	var stray := 0
	for z in wc.teles:
		if z.tag == "a slam": stray += 1
	ok(had == 1 and stray == 0 and int(sc.s) == Bosses.ROAR and String(sc.atk) == "", "a slam winding up at the turn is called off, its circle gone (%d then %d)" % [had, stray])

	# ---- the rows: at the roar's end in Acts II-V, two tears of 10 shrouded foes, lifting 1.5 s later; none in Act I
	for stg in 5:
		var wr := _turn_world(stg, 1210 + stg)
		var ur: int = wr.bosses.stage_uids[0]
		wr.step(DT)
		_boss_life(wr, ur, 0.45)
		var in_roar := 0
		var flood_in_roar := false
		var ended := false
		for k in 100:
			wr.step(DT)
			var sr: Dictionary = wr.bosses.bstate[ur]
			if int(sr.s) == Bosses.ROAR:
				in_roar = maxi(in_roar, wr.tears.size())
				flood_in_roar = flood_in_roar or bool(sr.get("flood", false))
			elif bool(sr.get("turned", false)):
				ended = true
				break
		if stg == 4:
			ok(not flood_in_roar and bool(wr.bosses.bstate[ur].get("flood", false)), "the Tide Bishop floods the nave at its roar's end, not over its banner")
		if stg == 0:
			ok(ended and wr.tears.is_empty() and int(wr.metrics.row_foes) == 0, "Act I: the roar brings no rows (%d tears)" % wr.tears.size())
			continue
		var sizes: Array = []
		var rows_ok := wr.tears.size() == 2
		var above := 0
		for tr in wr.tears:
			sizes.append(tr.uids.size())
			rows_ok = rows_ok and absf(tr.born - wr.t) < 1e-6 and absf(tr.lift - tr.born - 1.5) < 1e-4
			if (tr.a + tr.b).y < 0.0: above += 1
			for m in tr.uids:
				var j := wr.sw.index_of(m)
				rows_ok = rows_ok and j >= 0 and (wr.sw.flags[j] & Swarm.F_SHROUD) != 0
		ok(ended and in_roar == 0 and rows_ok and sizes == [10, 10] and above == 1,
			"act %d: the roar's end leaves 2 tears of 10 shrouded foes, one on each long edge, lifting 1.5 s later (%s)" % [stg + 1, str(sizes)])
		if stg == 1:
			var members: Array = []
			for tr in wr.tears: members.append_array(Array(tr.uids))
			for k in 88: wr.step(DT)
			var held := 0
			for m in members:
				var j := wr.sw.index_of(m)
				if j >= 0 and (wr.sw.flags[j] & Swarm.F_SHROUD) != 0: held += 1
			for k in 3: wr.step(DT)
			var lifted := 0
			for m in members:
				var j := wr.sw.index_of(m)
				if j >= 0 and (wr.sw.flags[j] & Swarm.F_SHROUD) == 0: lifted += 1
			ok(held == 20 and lifted == 20, "the rows stand shrouded until 1.5 s, then lift (%d held, %d lifted)" % [held, lifted])

	# ---- twins: each roars at its own half life; one pair of rows a fight
	var wt := _turn_world(1, 1220, true)
	var gt: Array = []
	wt.banner.connect(func(t: String, s: String, _c: Color, _h: float = 2.8) -> void: gt.append([t, s]))
	var ua: int = wt.bosses.stage_uids[0]
	var ub: int = wt.bosses.stage_uids[1]
	wt.step(DT)
	_boss_life(wt, ua, 0.45)
	for k in 80: wt.step(DT)
	var rows_a := int(wt.metrics.row_foes)
	var b_waits := not bool(wt.bosses.bstate[ub].get("turned", true))
	_boss_life(wt, ub, 0.45)
	for k in 80: wt.step(DT)
	ok(b_waits and bool(wt.bosses.bstate[ub].get("turned", false)) and _rages(gt) == 2 and rows_a == 20 and int(wt.metrics.row_foes) == 20,
		"twins: two banners (%d), one pair of rows (%d foes, then %d)" % [_rages(gt), rows_a, int(wt.metrics.row_foes)])

	# ---- a full swarm at the turn: the rows come partly, nothing breaks
	var wf := _turn_world(2, 1230)
	var uf: int = wf.bosses.stage_uids[0]
	wf.bosses.step(DT)
	while wf.sw.n < Swarm.CAP - 13: wf.sw.add(Content.E.GRUNT, wf.pp + Vector2(3000, 3000), 10.0, 0.0, 8.0, 0.0, 0.0, 0, 0)
	_boss_life(wf, uf, 0.45)
	for k in 80: wf.bosses.step(DT)
	var fsz: Array = []
	for tr in wf.tears: fsz.append(tr.uids.size())
	ok(wf.sw.n == Swarm.CAP and fsz == [10, 3] and int(wf.metrics.row_foes) == 13 and bool(wf.bosses.bstate[uf].get("turned", false)),
		"13 places left in the swarm at the turn: the rows come partly (%s), the swarm full" % str(fsz))
	var wff := _turn_world(3, 1231)
	var uff: int = wff.bosses.stage_uids[0]
	wff.bosses.step(DT)
	while not wff.sw.full(): wff.sw.add(Content.E.GRUNT, wff.pp + Vector2(3000, 3000), 10.0, 0.0, 8.0, 0.0, 0.0, 0, 0)
	_boss_life(wff, uff, 0.45)
	for k in 80: wff.bosses.step(DT)
	ok(wff.tears.is_empty() and bool(wff.bosses.bstate[uff].get("turned", false)) and int(wff.bosses.bstate[uff].s) != Bosses.ROAR,
		"a full swarm at the turn: no rows, the roar ends and the fight goes on (%d tears)" % wff.tears.size())

	# ---- nothing new before the turn: 60 s of forced wind-ups at full life
	for stg in range(1, 5):
		var wn := _turn_world(stg, 1240 + stg)
		var un: int = wn.bosses.stage_uids[0]
		var seen := {}
		var bad := ""
		var prev := -1
		for k in 60 * 60:
			var jn := wn.sw.index_of(un)
			if k % 150 == 0: wn.pp = wn.sw.pos[jn] + Vector2.from_angle(wn.rng.randf() * TAU) * wn.rng.randf_range(80.0, 380.0)
			var sn: Dictionary = wn.bosses.bstate[un]
			if sn.has("s") and int(sn.s) == Bosses.CHASE: sn.t = minf(float(sn.t), 0.0)     # a wind-up at every chance
			if sn.has("beam_cd"): sn.beam_cd = 0.0                                          # the beam would always be ready
			wn.step(DT)
			if int(sn.s) == Bosses.WINDUP and prev != Bosses.WINDUP: seen[String(sn.atk)] = int(seen.get(String(sn.atk), 0)) + 1
			prev = int(sn.s)
			for z in wn.teles:
				if z.tag == World.FIRE_TAG: bad = "a fire line"
				elif z.tag == Bosses.RING_TAG: bad = "a ring's gap"
				elif z.shape == 1 and z.r > 200.0: bad = "a second toll"
				elif z.shape == 2 and z.length > 600.0: bad = "a beam"
		var jl := wn.sw.index_of(un)
		var n_atk := 0
		for a in seen: n_atk += int(seen[a])
		ok(n_atk >= 20 and not seen.has("ring") and not seen.has("beam") and bad == "" and not bool(wn.bosses.bstate[un].get("turned", false)) and wn.sw.hp[jl] > wn.sw.mhp[jl] * 0.5,
			"act %d before the turn: no ring, beam, fire line or second toll in 60 s of forced wind-ups (%s%s)" % [stg + 1, str(seen), (", " + bad) if bad != "" else ""])

	# ---- Act II turned: a dash-cleave leaves an ember trail, a Firebrand's burning line along the dash
	var w1 := _turn_world(1, 1250)
	var u1: int = w1.bosses.stage_uids[0]
	var s1: Dictionary = w1.bosses.bstate[u1]
	w1.step(DT)
	_boss_life(w1, u1, 0.45)
	for k in 80: w1.step(DT)
	w1.teles.clear()
	w1.pp = w1.sw.pos[w1.sw.index_of(u1)] + Vector2(200, 0)
	w1.bosses._begin_attack(s1, "cleave", true, false, w1.sw.pos[w1.sw.index_of(u1)])
	var from := Vector2.INF
	var to := Vector2.INF
	for k in 120:
		w1.step(DT)
		var p1 := w1.sw.pos[w1.sw.index_of(u1)]
		if int(s1.s) == Bosses.EXECUTE and from == Vector2.INF: from = p1
		if int(s1.s) == Bosses.EXECUTE and float(s1.dash_t) <= 0.0 and to == Vector2.INF: to = p1
		if int(s1.s) == Bosses.RECOVER: break
	var fl: World.Tele = null
	for z in w1.teles:
		if z.tag == World.FIRE_TAG: fl = z
	ok(fl != null and to != Vector2.INF and fl.pos.distance_to(to) < 20.0 and (fl.pos + fl.dir * fl.length).distance_to(from) < 20.0,
		"Cindermaw turned: its cleave leaves a fire line from the dash's start to its end (%s)" % (("%s to %s, dash %s to %s" % [str(fl.pos + fl.dir * fl.length), str(fl.pos), str(from), str(to)]) if fl != null else "none"))
	var fb := w1.spawn_foe(Content.E.CHARGER, w1.pp + Vector2(0, 300), 0)
	w1.make_firebrand(fb)
	ok(fl != null and absf(fl.dmg - w1.bosses.ember_dmg()) < 1e-6 and absf(w1.bosses.ember_dmg() - w1.sw.dmg[fb]) < 1e-6 and fl.block,
		"the ember trail carries a Firebrand's line damage (%.1f, a Firebrand %.1f) and blocks like one" % [fl.dmg if fl != null else -1.0, w1.sw.dmg[fb]])
	var thr: Dictionary = w1.metrics.threats
	ok(int(thr.get("ember", 0)) == 1 and int(thr.get("line", 0)) == 0, "the ember trail counts apart from the Firebrands' lines (%s)" % str(thr))

	# ---- Act III turned: the ring
	var w2 := _turn_world(2, 1260)
	var u2: int = w2.bosses.stage_uids[0]
	var s2: Dictionary = w2.bosses.bstate[u2]
	w2.step(DT)
	_boss_life(w2, u2, 0.45)
	for k in 80: w2.step(DT)
	ok(_offered(w2, s2, false, 250.0).has("ring"), "the Pale Regent turned is offered the ring (%s)" % str(_offered(w2, s2, false, 250.0)))
	var apart_ok := true
	for k in 20:
		w2.teles.clear()
		w2.bosses._begin_attack(s2, "ring", true, false, w2.sw.pos[w2.sw.index_of(u2)])
		var gz: Array = []
		for z in w2.teles:
			if z.tag == Bosses.RING_TAG: gz.append(z)
		apart_ok = apart_ok and gz.size() == 2 and absf((gz[0] as World.Tele).dir.angle_to((gz[1] as World.Tele).dir)) >= PI * 0.5 - 1e-4
	ok(apart_ok, "in 20 rings the two gaps are always at least 90 degrees apart")
	w2.teles.clear()
	w2.eshots.clear()
	var p2 := w2.sw.pos[w2.sw.index_of(u2)]
	w2.bosses._begin_attack(s2, "ring", true, false, p2)
	var gaps: Array = []
	for z in w2.teles:
		if z.tag == Bosses.RING_TAG: gaps.append(z)
	var gap_ok := gaps.size() == 2
	for z in gaps:
		var g := z as World.Tele
		gap_ok = gap_ok and g.shape == 2 and absf(g.arm - 0.8) < 1e-6 and g.pos.distance_to(p2) < 0.01 and not g.hostile
	var early := 0
	for k in 47:
		w2.bosses.step(DT)
		early = maxi(early, w2.eshots.size())
	for k in 3: w2.bosses.step(DT)
	ok(gap_ok and early == 0 and w2.eshots.size() == Bosses.RING_N - 2 * Bosses.RING_GAP and Bosses.RING_N == 24 and Bosses.RING_GAP == 3,
		"the ring: two gap lines from the boss 0.8 s before, then 18 shots (%d gaps, %d early, %d shots)" % [gaps.size(), early, w2.eshots.size()])
	var half_gap := Bosses.RING_GAP * PI / Bosses.RING_N           # half a gap's width: RING_GAP slots of TAU / RING_N
	var vspd := 170.0 * float(Content.STAGES[2].spd)
	var in_gap := 0
	var spd_ok := w2.eshots.size() > 0
	for q in w2.eshots:
		spd_ok = spd_ok and absf(q.vel.length() - vspd * 0.5) < 0.01 and q.pos.distance_to(p2) < 0.01
		for z in gaps:
			if absf(q.vel.angle_to((z as World.Tele).dir)) < half_gap - 1e-4: in_gap += 1
	ok(w2.eshots.size() > 0 and in_gap == 0, "no shot heads inside a gap (%d of %d)" % [in_gap, w2.eshots.size()])
	ok(spd_ok, "the ring's shots fly at half the volley's speed (%.1f)" % (vspd * 0.5))

	# ---- Act IV: the beam, only once turned
	var w3 := _turn_world(3, 1270)
	var u3: int = w3.bosses.stage_uids[0]
	var s3: Dictionary = w3.bosses.bstate[u3]
	w3.step(DT)
	s3.beam_cd = 0.0
	var before := false
	for d in [100.0, 250.0, 400.0]: before = before or _offered(w3, s3, false, d).has("beam")
	_boss_life(w3, u3, 0.45)
	for k in 80: w3.step(DT)
	s3.beam_cd = 0.0
	ok(not before and _offered(w3, s3, false, 250.0).has("beam"), "Overclock Prime is offered the beam once turned, never before (%s)" % str(_offered(w3, s3, false, 250.0)))
	w3.teles.clear()
	w3.bosses._begin_attack(s3, "beam", true, false, w3.sw.pos[w3.sw.index_of(u3)])
	var bz: World.Tele = null
	for z in w3.teles:
		if z.shape == 2: bz = z
	ok(bz != null and bz.length == 620.0 and bz.width == 36.0 and absf(bz.spin - 0.9) < 1e-6 and absf(bz.tick - 0.25) < 1e-6 and absf(bz.arm - 1.0) < 1e-6 and absf(bz.life - 3.5) < 1e-6,
		"its beam: a 1.0 s wind-up, length 620, width 36, spin 0.9, tick 0.25, a 3.5 s channel")
	ok(bz != null and bz.tag == "Overclock Prime's beam", "it is Overclock Prime's beam, not the guardian's (%s)" % (bz.tag if bz != null else "none"))
	for k in 70: w3.bosses.step(DT)
	ok(String(s3.atk) == "beam" and int(s3.s) == Bosses.EXECUTE and absf(float(s3.beam_cd) - 9.0) < 0.2, "then it channels, the beam on a 9 s cooldown (%.2f)" % float(s3.beam_cd))

	# ---- Act V: the double toll, only once turned
	var w4 := _turn_world(4, 1280)
	var u4: int = w4.bosses.stage_uids[0]
	var s4: Dictionary = w4.bosses.bstate[u4]
	w4.step(DT)
	w4.teles.clear()
	w4.bosses._begin_attack(s4, "bell", false, false, w4.sw.pos[w4.sw.index_of(u4)])
	var one_toll := w4.teles.size() == 1 and w4.teles[0].shape == 0 and w4.teles[0].r == 150.0
	_boss_life(w4, u4, 0.45)
	for k in 80: w4.step(DT)
	w4.teles.clear()
	w4.bosses._begin_attack(s4, "bell", true, false, w4.sw.pos[w4.sw.index_of(u4)])
	var disc: World.Tele = null
	var ring: World.Tele = null
	for z in w4.teles:
		if z.shape == 0 and z.r == 150.0: disc = z
		if z.shape == 1: ring = z
	ok(one_toll and disc != null and ring != null and ring.r == 260.0 and ring.r2 == 150.0 and absf(ring.arm - (disc.arm + 0.8)) < 1e-6 and ring.pos == disc.pos and ring.hostile,
		"the Tide Bishop turned tolls twice: the disc (150), then a ring from 150 to 260 armed 0.8 s after it")

	# ---- an atlas boss turns too; the Rift Guardian does not (it keeps its beam on its cooldown)
	var node := {"id": 0, "x": 0, "y": 0, "tier": 2, "biome": 1, "mods": [], "kind": "map", "done": false, "open": true}
	var wa := _world({"mode": "atlas", "node": node, "hero": 0, "seed": 1290})
	wa.terrain.props_on = false
	wa.stats.set_source("t", [["max_hp", "add", 1e7], ["regen", "add", 1e6]])
	wa.hp = 1e7
	wa.weapons.clear()
	wa.bosses.spawn_stage_boss(false)
	var uat: int = wa.bosses.stage_uids[0]
	wa.step(DT)
	_boss_life(wa, uat, 0.45)
	for k in 80: wa.step(DT)
	ok(bool(wa.bosses.bstate[uat].get("turned", false)) and wa.tears.size() == 2, "an atlas boss turns too: the roar, then the rows (%d tears)" % wa.tears.size())
	var wg := _world({"mode": "rift", "gr": 3, "hero": 0, "seed": 1291})
	wg.terrain.props_on = false
	wg.stats.set_source("t", [["max_hp", "add", 1e7], ["regen", "add", 1e6]])
	wg.hp = 1e7
	wg.weapons.clear()
	var gg: Array = []
	wg.banner.connect(func(t: String, s: String, _c: Color, _h: float = 2.8) -> void: gg.append([t, s]))
	wg.bosses.spawn_guardian()
	var ug: int = wg.bosses.guardian_uid
	wg.step(DT)
	_boss_life(wg, ug, 0.45)
	for k in 80: wg.step(DT)
	var sg: Dictionary = wg.bosses.bstate[ug]
	sg.beam_cd = 0.0
	ok(not bool(sg.get("turned", false)) and _rages(gg) == 0 and wg.tears.is_empty() and int(sg.s) != Bosses.ROAR and _offered(wg, sg, true, 250.0).has("beam"),
		"the Rift Guardian never turns: no roar, no rows; its beam stays on its cooldown")

	# ---- the rows' directions: the open view's long edges (those spawn_row stands rows on), whatever the window
	var wv := _turn_world(1, 1296)
	var land := wv.bosses.turn_dirs()
	wv.set_view(PackedVector2Array([Vector2(-315, -560), Vector2(315, -560), Vector2(315, 560), Vector2(-315, 560)]))
	var port := wv.bosses.turn_dirs()
	wv.set_view(PackedVector2Array([Vector2(-300, -330), Vector2(300, -330), Vector2(300, 330), Vector2(-300, 330)]))
	var squarish := wv.bosses.turn_dirs()
	var sq_open := wv.open_poly
	wv.open_poly = PackedVector2Array()
	var none := wv.bosses.turn_dirs()
	wv.open_poly = sq_open
	ok(land.size() == 2 and land[0].distance_to(Vector2.UP) < 1e-4 and land[1].distance_to(Vector2.DOWN) < 1e-4, "landscape: up and down (%s)" % str(land))
	ok(port.size() == 2 and port[0].distance_to(Vector2.RIGHT) < 1e-4 and port[1].distance_to(Vector2.LEFT) < 1e-4, "portrait: right and left (%s)" % str(port))
	ok(squarish.size() == 2 and squarish[0].distance_to(Vector2.RIGHT) < 1e-4 and squarish[1].distance_to(Vector2.LEFT) < 1e-4
		and sq_open[1].distance_to(sq_open[0]) > sq_open[2].distance_to(sq_open[1]),
		"a near-square portrait window, its open view wider than tall: still right and left, the edges rows stand on (%s)" % str(squarish))
	ok(none == [Vector2.UP, Vector2.DOWN], "no open view yet: the 16:9 default's up and down")
	var uv: int = wv.bosses.stage_uids[0]
	wv.step(DT)
	_boss_life(wv, uv, 0.45)
	for k in 80: wv.step(DT)
	var sides: Array = []
	for tr in wv.tears: sides.append(signf((tr.a + tr.b).x))
	sides.sort()
	ok(sides == [-1.0, 1.0], "in that window the two rows stand on opposite edges, left and right (%s)" % str(sides))

func _faces_tests() -> void:
	print("== 0.13: each threat has a face")
	const DT := 1.0 / 60.0
	# ---- the colour measure itself, against Sharma's published pairs and the review's figure for the seal
	var s1 := _de00_lab(Vector3(50.0, 2.6772, -79.7751), Vector3(50.0, 0.0, -82.7485))
	var s2 := _de00_lab(Vector3(50.0, 0.0, 0.0), Vector3(50.0, -1.0, 2.0))
	var s3 := _de00(World.SEAL_COL, Color("b890ff"))
	ok(absf(s1 - 2.0425) < 0.001 and absf(s2 - 2.3669) < 0.001 and absf(s3 - 13.4) < 0.1,
		"dE00: Sharma pairs 2.0425 (%.4f) and 2.3669 (%.4f); the seal against the Stormwright's violet 13.4 (%.2f)" % [s1, s2, s3])

	# ---- role colours: far from each other and from every colour they could be taken for
	var roles := ["warden", "mortar", "firebrand", "hunter"]
	var others := {"seal": World.SEAL_COL, "ward ring": Content.WARN, "gold elite": Color("ffb02e"), "blue elite": Color("4f86ff"), "stagger": Content.STAGGER}
	var pair_min := INF
	var other_min := INF
	var other_at := ""
	for a in roles.size():
		ok(World.ROLE_COL.has(roles[a]), "ROLE_COL has %s" % roles[a])
		var ca: Color = World.ROLE_COL.get(roles[a], Color.BLACK)
		for b in range(a + 1, roles.size()):
			pair_min = minf(pair_min, _de00(ca, World.ROLE_COL.get(roles[b], Color.BLACK)))
		for k in others:
			var d := _de00(ca, others[k])
			if d < other_min:
				other_min = d
				other_at = "%s/%s" % [roles[a], k]
	ok(World.ROLE_COL.size() == 4 and pair_min >= 15.0, "the four role colours are at least 15 dE00 apart (%.1f)" % pair_min)
	ok(other_min >= 10.0, "each role colour is at least 10 dE00 from the seal, the ward ring, the elite auras and the stagger mark (%.1f at %s)" % [other_min, other_at])
	var sd1 := _de00(World.SEAL_COL, Content.col(String(Content.HEROES[3].col)))
	var sd2 := _de00(World.SEAL_COL, Color(Content.EVENTS.breach.col))
	ok(sd1 >= 10.0 and sd2 >= 10.0, "the seal's violet is at least 10 dE00 from the Stormwright (%.1f) and the breach (%.1f)" % [sd1, sd2])

	# ---- sizes
	ok(Overlay3D.icon_px() >= 24.0 * UIKit.UNITS_PER_DP and absf(Overlay3D.icon_px() - 26.0 * UIKit.UNITS_PER_DP) < 1e-4 and Overlay3D.WARD_W >= 6.25
		and absf(UIKit.UNITS_PER_DP - 2.64 / 1.688) < 1e-6 and Hud.ARROW_DP == 48.0,
		"icons %.1f units (24 dp is 37.5), ward lines %.2f units (6.25), the arrow %.0f dp" % [Overlay3D.icon_px(), Overlay3D.WARD_W, Hud.ARROW_DP])
	ok(World.SEAL_POST_R == 13.0, "the seal posts' radius is World.SEAL_POST_R, 13")

	# ---- icons: a pack of 9 has one lead, the next member takes over; a shrouded Mortar's icon is half as strong
	var wh := _world({"mode": "campaign", "stage": 0, "hero": 0, "seed": 55})
	wh.terrain = null
	wh.pp = Vector2.ZERO
	wh.vel = Vector2(150, 0)
	wh.t = 310.0
	wh.grid.build(wh.sw)
	ok(wh.hunter_alert() == Vector2.INF and wh.hunter_leads().is_empty(), "no Hunter alert and no lead before a pack")
	wh.t = 321.0
	wh._step_threats(DT)
	var lead_n := 0
	var lead_i := -1
	var hunters: Array[int] = []
	for i in wh.sw.n:
		if (wh.sw.flags[i] & Swarm.F_HUNTER) != 0: hunters.append(i)
		if Overlay3D.icon_role(wh, i) == "hunter":
			lead_n += 1
			lead_i = i
	ok(hunters.size() == 9 and lead_n == 1 and wh.hunter_leads().size() == 1 and wh.hunter_leads()[0] == lead_i, "a pack of 9 shows one Hunter icon (%d of %d)" % [lead_n, hunters.size()])
	var alert := wh.hunter_alert()
	ok(alert != Vector2.INF and alert == wh.sw.pos[lead_i] and not wh.on_screen(alert), "right after the pack comes the alert is the lead's position, off screen")
	var lead_uid := wh.sw.uid[lead_i]
	wh.sw.hp[lead_i] = 0.0
	var next_i := wh.hunter_leads()[0] if wh.hunter_leads().size() == 1 else -1
	ok(next_i >= 0 and wh.sw.uid[next_i] != lead_uid and Overlay3D.icon_role(wh, next_i) == "hunter" and Overlay3D.icon_role(wh, lead_i) == "",
		"when the lead dies the next member wears the icon")
	var keep := wh.sw.pos[next_i]
	wh.sw.pos[next_i] = wh.pp
	ok(wh.hunter_alert() == Vector2.INF, "no alert once the lead is on screen")
	wh.sw.pos[next_i] = keep
	ok(wh.hunter_alert() != Vector2.INF, "the alert is back when it is off screen again")
	wh.t += 3.1
	ok(wh.hunter_alert() == Vector2.INF, "no alert 3 s after the pack came")

	var wm := _world({"mode": "campaign", "stage": 1, "hero": 0, "seed": 57})
	wm.terrain = null
	wm.pp = Vector2.ZERO
	var mi := wm.spawn_foe(Content.E.SPITTER, Vector2(100, 0), 0)
	ok(mi >= 0 and wm.make_mortar(mi), "a Mortar to look at")
	ok(Overlay3D.icon_role(wm, mi) == "mortar" and Overlay3D.icon_alpha(wm.sw.flags[mi]) == 1.0, "a Mortar wears the Mortar icon at full strength")
	wm.sw.set_flags(mi, wm.sw.flags[mi] | Swarm.F_SHROUD)
	ok(Overlay3D.icon_alpha(wm.sw.flags[mi]) == 0.5, "a shrouded Mortar's icon is at half strength")
	var plain := wm.spawn_foe(Content.E.RUNNER, Vector2(-100, 0), 0)
	ok(Overlay3D.icon_role(wm, plain) == "", "a plain foe wears no icon")

	# ---- the Berserk edge: smoothed over 0.2 s, to the 0.12.1 rule at rest
	var cur := FX3D.EDGE_ALPHA
	for k in 12: cur = FX3D.smooth_edge(cur, 0.0, DT)
	var half := FX3D.EDGE_ALPHA
	for k in 6: half = FX3D.smooth_edge(half, 0.0, DT)
	ok(FX3D.EDGE_SMOOTH == 0.2 and cur < 1e-4 and half > 0.1, "the edge's full drop takes 0.2 s (%.5f), not 0.1 s (%.3f)" % [cur, half])
	var steady_ok := true
	for life in [1.0, 0.2]:
		for calm in [false, true]:
			var e := 0.0
			for k in 60: e = FX3D.smooth_edge(e, FX3D.berserk_edge_alpha(true, life, calm), DT)
			if absf(e - FX3D.berserk_edge_alpha(true, life, calm)) > 1e-6: steady_ok = false
	ok(steady_ok, "the smoothed edge settles on the 0.12.1 rule (life, calm)")

	# ---- the Fury READY pulse
	var pk := 0.0
	var pz := true
	for k in 100:
		var tt := k * 0.01
		pk = maxf(pk, Hud.FuryBar.pulse("ready", tt, false))
		if Hud.FuryBar.pulse("fury", tt, false) != 0.0 or Hud.FuryBar.pulse("berserk", tt, false) != 0.0 or Hud.FuryBar.pulse("ready", tt, true) != 0.0: pz = false
	ok(pz and pk > 0.3 and pk <= 0.35 + 1e-6 and absf(Hud.FuryBar.pulse("ready", 0.13, false) - Hud.FuryBar.pulse("ready", 0.13 + 1.0 / 1.5, false)) < 1e-6,
		"the Fury pulse: only when READY (peak %.3f), 1.5 Hz, none with reduce flashing" % pk)

	# ---- cues: each threat has its own voice (the boss horn means a boss only)
	var cues := ["tele_mortar", "tele_firebrand", "tele_hunter", "tele_seal", "lockdown"]
	for c in cues:
		ok(Sfx.DEFS.has(c) and Sfx.CRITICAL.has(c), "%s has a layer fallback and is critical" % c)
		ok(load("res://audio/sfx/%s.wav" % c) is AudioStream, "res://audio/sfx/%s.wav loads as an AudioStream" % c)
	ok(World.CUE_GAP == {"tele_mortar": 0.4, "tele_firebrand": 0.5}, "CUE_GAP: mortar 0.4 s, Firebrand 0.5 s")
	var wc := _world({"mode": "campaign", "hero": 0, "seed": 5})
	wc.t = 10.0
	var m1 := wc.cue_ok("tele_mortar")
	wc.t = 10.2
	var m2 := wc.cue_ok("tele_mortar")
	wc.t = 10.4
	var m3 := wc.cue_ok("tele_mortar")
	ok(m1 and not m2 and m3, "cue_ok(tele_mortar): true, false at +0.2 s, true at +0.4 s (%s %s %s)" % [m1, m2, m3])
	wc.t = 20.0
	var f1 := wc.cue_ok("tele_firebrand")
	wc.t = 20.4
	var f2 := wc.cue_ok("tele_firebrand")
	wc.t = 20.5
	var f3 := wc.cue_ok("tele_firebrand")
	ok(f1 and not f2 and f3, "cue_ok(tele_firebrand): true, false at +0.4 s, true at +0.5 s (%s %s %s)" % [f1, f2, f3])
	ok(wc.cue_ok("tele_seal") and wc.cue_ok("tele_seal"), "a cue with no gap is always ok")

## 0.13 Task 17: the privacy text names what Copy report holds, Back from About returns to Options (menu and pause), and
## the texture credits name the sets that ship.
func _carried13_tests() -> void:
	print("== carried13: privacy text, About's Back, texture credits")
	var doc := FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://") + "../docs/PRIVACY.md").replace("\n  ", " ")
	for want in ["including", "app version", "OS name", "graphics self-test", "startup line"]:
		ok(About.PRIVACY.contains(want), "the About privacy text holds \"%s\"" % want)
		ok(doc.contains(want), "docs/PRIVACY.md holds \"%s\"" % want)
	var sentence := "Copy report writes information including"
	ok(About.PRIVACY.contains(sentence) and doc.contains(sentence), "both say Copy report writes information including the list")
	# About's Back: the real main scene, from the main menu and from the pause menu
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	mn.intro.skip()
	mn._on_act("options", null)
	mn.screens.show_about("menu")
	ok(mn.screens.parent_page == "options" and mn.screens.about_back == "menu", "About from the menu notes Options as its parent")
	mn.back()
	ok(mn.screens.page == "sub" and mn.screens.parent_page == "" and mn.state == "menu" and _page_has(mn.screens, "Audio"), "menu route: Back from About shows Options")
	mn.back()
	ok(mn.screens.page == "menu", "menu route: the next Back shows the main menu")
	mn._on_act("options", null)
	mn.screens.show_about("menu")
	var about_back_btn := _find_button(mn.screens, "Back")
	if about_back_btn != null: about_back_btn.pressed.emit()
	ok(mn.screens.parent_page == "" and _page_has(mn.screens, "About"), "About's own Back shows Options and restores the parent")
	mn.back()
	ok(mn.screens.page == "menu", "after About's own Back, Back leaves Options for the menu")
	mn._on_act("campaign", 0)
	for k in 30: mn._process(1.0 / 60.0)
	mn._pause()
	mn.screens.show_options("resume_pause")
	mn.screens.show_about("resume_pause")
	mn.back()
	ok(mn.state == "pause" and mn.screens.page == "sub" and mn.screens.parent_page == "" and _page_has(mn.screens, "Audio"), "pause route: Back from About shows Options")
	mn.back()
	ok(mn.state == "pause" and mn.screens.page == "pause", "pause route: the next Back shows the pause menu")
	mn._on_act("leave", null)                       # frees the run's world; freeing the scene with it live leaks it at exit
	mn.free()
	await get_tree().process_frame
	await get_tree().process_frame
	sv.data = keep
	# the texture credits
	var dir := "res://models/textures/"
	var cred := FileAccess.get_file_as_string(dir + "CREDITS.md")
	var shipped: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with("_col.jpg"): shipped.append(f.trim_suffix("_col.jpg"))
	var named: Array = []
	for line in cred.split("\n"):
		if line.begins_with("| ") and not line.begins_with("| Set") and not line.begins_with("|---"):
			named.append(line.split("|")[1].strip_edges())
	shipped.sort()
	named.sort()
	ok(shipped == named and not named.is_empty(), "CREDITS.md names exactly the shipped sets (named %s, shipped %s)" % [str(named), str(shipped)])
	for n in named: ok(FileAccess.file_exists(dir + n + "_col.jpg"), "%s has a %s_col.jpg" % [n, n])

## the first Label or Button text under n, searched for a word (a page's identity in these tests)
func _page_has(n: Node, word: String) -> bool:
	if (n is Label and (n as Label).text.contains(word)) or (n is Button and (n as Button).text.contains(word)): return true
	for c in n.get_children():
		if _page_has(c, word): return true
	return false

func _find_button(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text == text: return n as Button
	for c in n.get_children():
		var r := _find_button(c, text)
		if r != null: return r
	return null


## The coffee unlock: the pure access rules and the Entitlement autoload (cache, backend signals), with a fake backend.
class FakeBilling extends RefCounted:
	signal connected
	signal disconnected
	signal product(id: String, price: String)
	signal owned(ids: PackedStringArray)
	signal owned_failed(code: int)
	signal purchase_result(code: int, message: String)
	var calls: Array = []
	func startConnection() -> void: calls.append("start")
	func queryProduct(id: String) -> void: calls.append("product:" + id)
	func purchase(id: String) -> void: calls.append("purchase:" + id)
	func queryOwned() -> void: calls.append("owned")

const _UNLOCK_CACHE := "user://test_entitlement.cfg"

func _unlock_tests() -> void:
	print("== unlock: access rules and entitlement")
	_unlock_clear()
	_unlock_rules()
	await _unlock_entitlement()
	await _unlock_gate()
	await _unlock_fixes()
	_unlock_clear()

func _unlock_clear() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_UNLOCK_CACHE))

func _unlock_new(cached: bool) -> Node:
	_unlock_clear()
	if cached:
		var cf := ConfigFile.new()
		cf.set_value("entitlement", Entitlement.PRODUCT, true)
		cf.save(_UNLOCK_CACHE)
	var e: Node = load("res://scripts/autoload/entitlement.gd").new()
	e.cache_path = _UNLOCK_CACHE
	add_child(e)
	return e

func _unlock_rules() -> void:
	var dt := func(wd: int) -> Dictionary: return {"weekday": wd, "hour": 0, "minute": 0}
	# test_weekend_bounds: Fri 23:59, Sat 00:00, Sun 23:59, Mon 00:00
	ok(not Access.is_weekend({"weekday": 5, "hour": 23, "minute": 59}), "Friday 23:59 is not the weekend")
	ok(Access.is_weekend({"weekday": 6, "hour": 0, "minute": 0}), "Saturday 00:00 is the weekend")
	ok(Access.is_weekend({"weekday": 0, "hour": 23, "minute": 59}), "Sunday 23:59 is the weekend")
	ok(not Access.is_weekend(dt.call(1)), "Monday 00:00 is not the weekend")
	# test_act_table
	for u in [false, true]:
		for wk in [false, true]:
			ok(Access.act_open(0, u, wk) and Access.act_open(1, u, wk), "Acts I-II open (unlocked %s, weekend %s)" % [u, wk])
			for st in [2, 3]:
				ok(Access.act_open(st, u, wk) == (u or wk), "stage %d open only when unlocked or weekend (%s, %s)" % [st, u, wk])
			ok(Access.act_open(4, u, wk) == u, "Act V open only when unlocked (%s, %s)" % [u, wk])
	# test_run_block
	ok(Access.run_block({"mode": "campaign", "stage": 4}, false, false) == "act", "locked Act V campaign blocked as act")
	ok(Access.run_block({"mode": "campaign", "stage": 4}, false, true) == "act", "the weekend does not open Act V")
	ok(Access.run_block({"mode": "rift", "gr": 3}, false, true) == "rift", "locked rift blocked")
	ok(Access.run_block({"mode": "atlas"}, false, true) == "atlas", "locked atlas blocked")
	ok(Access.run_block({"mode": "pinnacle"}, false, true) == "pinnacle", "locked pinnacle blocked")
	for m in ["campaign", "rift", "atlas", "pinnacle"]:
		ok(Access.run_block({"mode": m, "stage": 4}, true, false) == "", "%s allowed when unlocked" % m)
	ok(Access.run_block({"mode": "bench"}, false, false) == "", "bench is never gated")
	ok(Access.run_block({"mode": "campaign", "stage": 2, "daily": true}, false, true) == "", "a daily on stage 2 at the weekend is allowed")
	ok(Access.run_block({"mode": "campaign", "stage": 2, "daily": true}, false, false) == "act", "a daily on stage 2 on a weekday is blocked")
	# test_locked_torment_kept: only the pure rule here; the run-start gate (Task 2) asserts Save.data is untouched
	var keep: Dictionary = Save.data
	Save.data = Save.defaults()
	Save.data.torment = 3
	ok(Access.run_torment(3, false) == 0, "a locked run uses Torment 0")
	ok(Access.run_torment(3, true) == 3, "an unlocked run uses the saved Torment")
	Access.run_block({"mode": "campaign", "stage": 4}, false, false)
	ok(int(Save.data.torment) == 3, "evaluating a block leaves the saved Torment alone")
	Save.data = keep

func _unlock_entitlement() -> void:
	var e: Node = _unlock_new(false)
	var fake := FakeBilling.new()
	e.attach(fake)
	fake.connected.emit()
	ok(e.store_ready() and "owned" in fake.calls and ("product:" + Entitlement.PRODUCT) in fake.calls, "connecting queries the product and the owned list")
	fake.product.emit(Entitlement.PRODUCT, "$2.99")
	ok(e.price_text() == "$2.99", "price comes from the backend")
	# test_pending_not_unlocked
	fake.calls.clear()
	fake.purchase_result.emit(0, "pending")
	ok(not e.unlocked(), "a pending purchase does not unlock")
	ok("owned" in fake.calls, "a finished purchase re-queries the owned list")
	# test_cache_round_trip
	fake.owned.emit(PackedStringArray([Entitlement.PRODUCT]))
	ok(e.unlocked(), "owned coffee_unlock unlocks")
	var cf := ConfigFile.new()
	ok(cf.load(_UNLOCK_CACHE) == OK and bool(cf.get_value("entitlement", Entitlement.PRODUCT, false)), "the cache file says unlocked")
	# test_not_in_save_text
	var txt: String = Save.export_text()
	var dec: Variant = Save.decode_save(txt)
	var bad := false
	if dec is Dictionary:
		for k in dec.keys():
			var ks := String(k).to_lower()
			if "coffee" in ks or "entitlement" in ks: bad = true      # (the save's own "unlocked" is the weapon track)
		bad = bad or Entitlement.PRODUCT in JSON.stringify(dec)
	ok(dec is Dictionary and not bad, "the save text carries no coffee/entitlement key or product id")
	e.queue_free()
	var e2: Node = load("res://scripts/autoload/entitlement.gd").new()
	e2.cache_path = _UNLOCK_CACHE
	add_child(e2)
	ok(e2.unlocked() and not e2.store_ready(), "a fresh Entitlement with no backend reads the cache")
	e2.queue_free()
	# test_offline_keeps_unlock
	var e3: Node = _unlock_new(true)
	var f3 := FakeBilling.new()
	e3.attach(f3)
	f3.owned_failed.emit(2)
	ok(e3.unlocked(), "a failed query never relocks")
	# test_refund_relocks
	var n := [0]
	e3.changed.connect(func() -> void: n[0] += 1)
	f3.owned.emit(PackedStringArray())
	ok(not e3.unlocked() and n[0] == 1, "an owned list without the product relocks, changed once (%d)" % n[0])
	var cf2 := ConfigFile.new()
	ok(cf2.load(_UNLOCK_CACHE) == OK and not bool(cf2.get_value("entitlement", Entitlement.PRODUCT, true)), "the refund is cached")
	# dev toggle (debug builds only)
	e3.set_dev_unlock(true)
	ok(e3.unlocked() == OS.is_debug_build(), "the dev toggle unlocks only in a debug build")
	e3.queue_free()
	_unlock_clear()


## Task 2: the gate at run start, the locks and the offer page, through a real main.tscn.
func _unlock_gate() -> void:
	print("== unlock: the gate and the offer page")
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	sv.data.cleared = [true, true, true, true, true]
	sv.data.torment = 3
	sv.data.torment_max = 3
	Entitlement.cache_path = _UNLOCK_CACHE
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	await get_tree().process_frame
	mn._menu()
	await get_tree().process_frame
	var sc: Screens = mn.screens
	# test_start_blocked_opens_offer (weekday, locked): Act V, a rift, the atlas and the pinnacle do not start
	Entitlement.clock_override = {"weekday": 3}
	ok(not Entitlement.unlocked() and not Entitlement.weekend_now(), "the test starts locked on a weekday")
	for cfg in [{"mode": "campaign", "stage": 4}, {"mode": "campaign", "stage": 2}, {"mode": "rift", "gr": 1}, {"mode": "pinnacle"}]:
		mn.start(cfg)
		await get_tree().process_frame
		ok(mn.world == null and sc.page == "sub" and _btn(sc, "Back") != null and _any_text(sc, "COFFEE UNLOCK"), "a blocked %s start opens the offer page and no world" % str(cfg))
		ok(int(sv.data.torment) == 3 and int(sv.data.torment_max) == 3, "a blocked start leaves the saved Torment alone")
	# a blocked pinnacle offering keeps its fragments
	sv.data.fragments = {"rupture": 1, "greed": 1, "dread": 1}
	mn._on_act("pinnacle", null)
	ok(int(sv.data.fragments.rupture) == 1 and mn.world == null, "a blocked pinnacle keeps the fragments")
	# test_start_allowed_weekend
	Entitlement.clock_override = {"weekday": 6}
	mn.start({"mode": "campaign", "stage": 3})
	ok(mn.world != null and mn.world.stage == 3, "Act IV starts on a Saturday")
	ok(mn.world != null and mn.world.torment == 0, "a locked run uses Torment 0 (the save keeps 3: %d)" % int(sv.data.torment))
	mn._free_world()
	mn.start({"mode": "campaign", "stage": 4})
	ok(mn.world == null, "the weekend does not open Act V")
	# a daily config as the game builds it, on a weekday
	Entitlement.clock_override = {"weekday": 2}
	var dc := Daily.config(1)
	for s in range(1, 60):
		dc = Daily.config(s)
		if int(dc.stage) >= 2: break
	mn.start(dc)
	ok(mn.world == null, "a daily on Act III-V is blocked on a weekday")
	# bench and selftest are never gated
	mn.start_bench()
	ok(mn.world != null and mn.world.mode == "rift" and mn.state == "bench", "the benchmark runs locked")
	mn._free_world()
	# unlocked: the saved Torment is used
	Entitlement.set_dev_unlock(true)
	if OS.is_debug_build():
		mn.start({"mode": "campaign", "stage": 4})
		ok(mn.world != null and mn.world.torment == 3, "an unlocked run uses the saved Torment")
		mn._free_world()
	Entitlement.set_dev_unlock(false)
	# test_offer_without_billing
	mn._menu()
	sc.show_unlock("act")
	ok(_btn(sc, "Restore purchase") == null and not _has_buy(sc), "no backend: no Buy or Restore button")
	ok(_any_text(sc, "Buy the unlock in the Play Store version of Rift Survivors."), "no backend: the Play Store sentence")
	ok(_any_text(sc, "Free on Saturday and Sunday") or _any_text(sc, "every Saturday and Sunday"), "the offer says Acts III and IV are free at the weekend")
	# test_offer_refreshes
	var fake := FakeBilling.new()
	Entitlement.attach(fake)
	fake.connected.emit()
	fake.product.emit(Entitlement.PRODUCT, "$1.23")
	await get_tree().process_frame
	ok(_has_buy(sc) and _btn(sc, "Restore purchase") != null and _btn(sc, "Buy for $1.23") != null, "a ready store shows Buy for <price> and Restore purchase")
	fake.owned.emit(PackedStringArray([Entitlement.PRODUCT]))
	await get_tree().process_frame
	ok(_any_text(sc, "Unlocked. Thank you for the coffee.") and not _has_buy(sc), "the open page refreshes to Unlocked without reopening")
	# CONTINUE on a locked act leads to the offer page; a lock shows on the tile
	fake.owned.emit(PackedStringArray())
	Entitlement.attach(null)
	Entitlement.clock_override = {"weekday": 3}
	mn._menu()
	await get_tree().process_frame
	var play: Button = _tile(sc, "CONTINUE") if _tile(sc, "CONTINUE") != null else _tile(sc, "PLAY")
	ok(play != null and not play.disabled and "Coffee unlock" in _tile_sub(play), "the PLAY tile on locked Act V says Coffee unlock (%s)" % (_tile_sub(play) if play != null else "none"))
	play.pressed.emit()
	await get_tree().process_frame
	ok(mn.world == null and _any_text(sc, "COFFEE UNLOCK"), "CONTINUE on a locked act opens the offer page")
	ok(int(sv.data.torment) == 3, "nothing is wiped: the saved Torment is still 3")
	# the other lock paths (weekday, locked)
	var lp := func(what: String) -> bool:
		return mn.world == null and sc.page == "sub" and _any_text(sc, "COFFEE UNLOCK") and _any_text(sc, "Play Store")
	# end of run: "Next: Act III" after winning Act II
	mn._menu()
	mn.start({"mode": "campaign", "stage": 1})
	mn.world.end_run(true, true)
	sc.show_end(mn.world)
	await get_tree().process_frame
	var nb := _btn(sc, "Next: Act III")
	ok(nb != null, "the end of a won Act II offers Next: Act III")
	if nb != null: nb.pressed.emit()
	await get_tree().process_frame
	ok(lp.call("next"), "Next: Act III on a weekday opens the offer page and leaves no world")
	# the endgame page: Atlas, Shard Herald, Greater Rift, Torment
	sv.data.fragments = {"rupture": 1, "greed": 1, "dread": 1}
	for t in ["Atlas of Falls", "The Shard Herald", "Greater Rift"]:
		mn._menu()
		mn._on_act("endgame", null)
		await get_tree().process_frame
		var tl: Button = null
		for b in sc.find_children("*", "Button", true, false):
			if _live(b) and b.has_meta("title_label") and String((b.get_meta("title_label") as Label).text).begins_with(t): tl = b
		ok(tl != null and not tl.disabled and "Coffee unlock" in _tile_sub(tl), "the %s tile shows Coffee unlock and stays tappable" % t)
		if tl != null: tl.pressed.emit()
		await get_tree().process_frame
		ok(lp.call(t), "the %s tile opens the offer page and leaves no world" % t)
	mn._menu()
	mn._on_act("endgame", null)
	await get_tree().process_frame
	var steppers := 0
	var live_steppers := 0
	for b in sc.find_children("*", "Button", true, false):
		if _live(b) and (String(b.text) == "\u2212" or String(b.text) == "+"):
			steppers += 1
			if not b.disabled: live_steppers += 1
	ok(steppers == 4 and live_steppers == 0, "the Greater Rift and Torment steppers are all disabled while locked (%d of %d live)" % [live_steppers, steppers])
	var ttile := _tile(sc, "Normal")
	ok(ttile != null and "Coffee unlock" in _tile_sub(ttile), "the Torment tile shows Normal and Coffee unlock while the save sits at Torment 3")
	if ttile != null: ttile.pressed.emit()
	await get_tree().process_frame
	ok(lp.call("torment") and int(sv.data.torment) == 3, "the Torment tile opens the offer and the save keeps Torment 3")
	# the Daily page: a locked act for today shows its note and the button opens the offer
	var td := Daily.today()
	var locked_today := int(td.stage) >= 2
	mn._menu()
	sc.show_daily("", "menu")
	await get_tree().process_frame
	ok(_any_text(sc, "Today's act:") == locked_today, "the Daily page notes a locked act exactly when today's act is III-V (stage %d)" % int(td.stage))
	if locked_today:
		_press(sc, "Enter today's rift")
		await get_tree().process_frame
		ok(lp.call("daily"), "Enter today's rift on a locked act opens the offer page and leaves no world")
	# cleanup
	Entitlement.clock_override = {}
	_unlock_clear()
	mn.queue_free()
	await get_tree().process_frame
	sv.data = keep

## The final-review fixes: back targets, the gated restart, the store states, the purchase outcome, the end screen's
## lines and the open pages redrawing on an unlock.
func _unlock_fixes() -> void:
	print("== unlock: final review fixes")
	var sv: Node = get_node("/root/Save")
	var keep: Dictionary = sv.data
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.intro_seen = true
	sv.data.cleared = [true, true, true, true, true]
	Entitlement.cache_path = _UNLOCK_CACHE
	Entitlement.attach(null)
	var mn: Node = load("res://scenes/main.tscn").instantiate()
	add_child(mn)
	await get_tree().process_frame
	mn._menu()
	await get_tree().process_frame
	var sc: Screens = mn.screens
	Entitlement.clock_override = {"weekday": 3}
	# 1: Pause > Options > Game > Coffee unlock > Back > Back lands in the pause menu, the run alive
	mn.start({"mode": "campaign", "stage": 0})
	mn._pause()
	sc.show_options("resume_pause")
	sc._opt_tab = 2
	sc.show_options("resume_pause")
	await get_tree().process_frame
	_press(sc, "See what it opens")
	await get_tree().process_frame
	ok(_any_text(sc, "COFFEE UNLOCK"), "the Options row opens the offer page")
	_press(sc, "Back")
	await get_tree().process_frame
	ok(_any_text(sc, "OPTIONS") and mn.world != null, "Back from the offer reopens Options")
	_press(sc, "Back")
	await get_tree().process_frame
	ok(mn.world != null and mn.state == "pause" and sc.page == "pause", "Options > offer > Back > Back ends in the pause menu with the world alive (state %s, page %s)" % [mn.state, sc.page])
	mn._free_world()
	mn._menu()
	# 1b: from the main menu's Options the same path ends on the menu
	sc.show_options("menu")
	sc._opt_tab = 2
	sc.show_options("menu")
	_press(sc, "See what it opens")
	await get_tree().process_frame
	_press(sc, "Back")
	await get_tree().process_frame
	_press(sc, "Back")
	await get_tree().process_frame
	ok(sc.page == "menu", "the main menu's Options path still ends on the menu")
	# 7: Enter today's rift on a locked act, Back: the Daily page again
	sc.show_daily("", "menu")
	await get_tree().process_frame
	mn._on_act("daily_go", {"mode": "campaign", "stage": 2, "daily": true})
	await get_tree().process_frame
	ok(_any_text(sc, "COFFEE UNLOCK"), "a blocked daily opens the offer")
	_press(sc, "Back")
	await get_tree().process_frame
	ok(_btn(sc, "Enter today's rift") != null, "Back from the offer opened by the Daily page returns to the Daily page")
	# 2: a gated Restart Run leaves main in the menu state
	mn._menu()
	Entitlement.clock_override = {"weekday": 6}
	mn.start({"mode": "campaign", "stage": 2})
	ok(mn.world != null, "the weekend run starts")
	mn._pause()
	Entitlement.clock_override = {"weekday": 1}
	mn._restart_run()
	await get_tree().process_frame
	ok(mn.state == "menu" and mn.world == null and not mn.hud.visible and not mn.touch.visible and _any_text(sc, "COFFEE UNLOCK"),
		"a blocked Restart Run: menu state, no HUD or touch, offer open (state %s)" % mn.state)
	mn.back()
	await get_tree().process_frame
	ok(mn.state == "menu" and sc.page == "menu", "Back from the blocked restart's offer goes to the menu")
	# 3: no store vs a store that is not reachable
	Entitlement.clock_override = {"weekday": 3}
	sc.show_unlock("act")
	ok(_any_text(sc, "Play Store version") and not _any_text(sc, "reach Google Play"), "no backend: the Play Store sentence only")
	var fb := FakeBilling.new()
	Entitlement.attach(fb)
	sc.show_unlock("act")
	ok(_any_text(sc, "Can't reach Google Play right now. Try again in a moment.") and not _any_text(sc, "Play Store version") and not _has_buy(sc) and _btn(sc, "Restore purchase") == null,
		"a backend that is not connected: Can't reach Google Play, no Buy")
	fb.connected.emit()
	fb.product.emit(Entitlement.PRODUCT, "$1.23")
	await get_tree().process_frame
	ok(_has_buy(sc) and not _any_text(sc, "reach Google Play"), "connected: Buy shows and the sentence goes")
	fb.disconnected.emit()
	await get_tree().process_frame
	ok(_any_text(sc, "Can't reach Google Play") and not _has_buy(sc), "a dropped connection brings the sentence back")
	fb.connected.emit()
	# 4: the purchase outcome
	fb.purchase_result.emit(1, "user cancelled")
	await get_tree().process_frame
	ok(not _any_text(sc, "Payment pending") and not _any_text(sc, "didn't go through"), "a cancelled purchase says nothing")
	fb.purchase_result.emit(0, "pending")
	await get_tree().process_frame
	ok(_any_text(sc, "Payment pending. The unlock opens when Google Play confirms it."), "a pending purchase says so")
	fb.purchase_result.emit(6, "error")
	await get_tree().process_frame
	ok(_any_text(sc, "Purchase didn't go through. Try again later.") and not _any_text(sc, "Payment pending"), "a failed purchase says so")
	fb.purchase_result.emit(1, "user cancelled")
	await get_tree().process_frame
	ok(not _any_text(sc, "didn't go through"), "a later cancel clears the message")
	fb.owned.emit(PackedStringArray())
	Entitlement.attach(null)
	# 5: the end screen of a locked first clear does not list the coffee modes as unlocked
	sv.data.cleared = [false, false, false, false, false]
	sv.data.torment_max = 0
	mn._menu()
	mn.start({"mode": "campaign", "stage": 0})
	mn.world.end_run(true, true)
	sc.show_end(mn.world)
	await get_tree().process_frame
	var up := ""
	var cu := ""
	for l in sc.find_children("*", "Label", true, false):
		if not _live(l): continue
		if String(l.text).begins_with("Unlocked: "): up = String(l.text)
		if String(l.text).begins_with("With the coffee unlock: "): cu = String(l.text)
	ok(up.contains("Cinder Wastes") and not up.contains("Atlas") and not up.contains("Greater Rifts") and not up.contains("Torment"), "Unlocked: names only what is open (%s)" % up)
	ok(cu.contains("Atlas") and cu.contains("Greater Rifts") and cu.contains("Torment I"), "the coffee modes get their own line (%s)" % cu)
	# 8: a Modes page and a menu already on screen redraw on an unlock
	sv.data.cleared = [true, true, true, true, true]
	sv.data.stage_sel = 4
	mn._menu()
	await get_tree().process_frame
	mn._on_act("endgame", null)
	await get_tree().process_frame
	var at := _tile(sc, "Atlas of Falls")
	ok(at != null and "Coffee unlock" in _tile_sub(at), "the Modes page shows the Atlas locked")
	Entitlement.set_dev_unlock(true)
	await get_tree().process_frame
	at = _tile(sc, "Atlas of Falls")
	ok(at != null and not ("Coffee unlock" in _tile_sub(at)), "the open Modes page redraws unlocked")
	Entitlement.set_dev_unlock(false)
	await get_tree().process_frame
	mn._menu()
	await get_tree().process_frame
	var pl: Button = _tile(sc, "CONTINUE") if _tile(sc, "CONTINUE") != null else _tile(sc, "PLAY")
	var was_locked := pl != null and "Coffee unlock" in _tile_sub(pl)
	Entitlement.set_dev_unlock(true)
	await get_tree().process_frame
	pl = _tile(sc, "CONTINUE") if _tile(sc, "CONTINUE") != null else _tile(sc, "PLAY")
	ok(was_locked and pl != null and not ("Coffee unlock" in _tile_sub(pl)), "the open menu redraws its PLAY tile on an unlock (was locked: %s)" % str(was_locked))
	Entitlement.set_dev_unlock(false)
	Entitlement.clock_override = {}
	mn.queue_free()
	await get_tree().process_frame
	sv.data = keep

func _any_text(root: Node, needle: String) -> bool:
	for l in root.find_children("*", "Label", true, false):
		if _live(l) and String(l.text).contains(needle): return true
	for b in root.find_children("*", "Button", true, false):
		if _live(b) and String(b.text).contains(needle): return true
	return false

func _has_buy(root: Node) -> bool:
	for b in root.find_children("*", "Button", true, false):
		if _live(b) and String(b.text).begins_with("Buy for"): return true
	return false
