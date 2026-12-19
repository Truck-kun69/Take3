extends Node
## Rupture fragments on a run's ground (the owner's calls, 0.13), for judging by eye that each reads as a fragment and as its kind,
## and apart from the Breach splinters' violet beside it. The hero stands still and unharmed, its weapons put away.
##   xvfb-run -a godot --path godot --rendering-method mobile --resolution 2340x1080 res://tests/frag_shot.tscn -- <out.png> [three|pickup] [stage] [classic2d]
## three: a fragment of each kind (Rupture dropped among three splinters), a splinter alone, a small pack coming in.
## pickup: a Greed fragment taken at the hero with Rupture already held; the frame 0.12 s after (the burst, the ring, the banner).
## classic2d: the Classic 2D view (Options > View), else 3D. Prints "FRAGSHOT <out> ..." before it quits, and in 3D first
## "FRAGPOS <i> <centre x y> <tip x y> <side x y>" for each shard as drawn, in w.picks order.
var main: Node
var out := "user://frag.png"
var mode := "three"
var stage := 1
var t := 0.0
var phase := 0
var t_stage := 0.0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: mode = a[1]
	if a.size() > 2: stage = int(a[2])
	var sv := get_node("/root/Save")
	sv.path = "user://frag_shot_profile.json"
	sv.data = sv.defaults()
	sv.data.options.sound = false
	sv.data.options.gfx = 2
	sv.data.options.renderer = 1 if a.has("classic2d") else 0
	sv.data.intro_seen = true
	sv.data.tutorial = {"on": false, "done": []}
	sv.data.fragments = {"rupture": 1, "greed": 0, "dread": 0}
	main = load("res://scenes/main.tscn").instantiate()
	main.bot_drive = false
	add_child(main)

func _process(dt: float) -> void:
	t += dt
	if phase == 0 and t > 0.8:
		phase = 1
		Entitlement.set_dev_unlock(true)        # a tool, not a player: never gated
		main.start({"mode": "campaign", "stage": stage, "seed": 3})
		var w: World = main.world
		w.stats.set_source("shot", [["invuln", "add", 1.0]])
		w.need = 1e12                                    # no level-up screen
		w.weapons.clear()
		w.director.next_t = 1.0e9                        # no event over the frame
		return
	if phase == 0 or phase >= 3: return
	var w: World = main.world
	w.in_move = Vector2.ZERO
	for p in w.picks:
		if p.k == "splinter": p.age = 0.0               # they hold still (splinters drift to the hero after 3 s)
	# game time: under a software renderer a frame is long and the fixed clock runs at most two ticks a frame. From 4.5 s the act's
	# banner has gone.
	if phase == 1 and w.t > 4.5:
		phase = 2
		t_stage = w.t
		if mode == "pickup":
			var fp := w.add_pick(w.pp, "fragment", 0.0, "greed")
			w.picks.erase(fp)                            # as the sim does before it collects (else the next tick takes it again)
			w.collect(fp)
		else:
			w.picks.clear()
			var pp := w.pp
			w.add_pick(pp + Vector2(-250, -30), "fragment", 0.0, "rupture")
			for d in [Vector2(-290, 0), Vector2(-212, 12), Vector2(-272, -72)]: w.add_pick(pp + d, "splinter", 1.0)
			w.add_pick(pp + Vector2(30, -160), "fragment", 0.0, "greed")
			w.add_pick(pp + Vector2(260, -40), "fragment", 0.0, "dread")
			w.add_pick(pp + Vector2(140, 60), "splinter", 1.0)
			for k in 10: w.spawn_foe(Content.E.GRUNT + k % 4, pp + Vector2.from_angle(TAU * k / 10.0 + 0.3) * 430.0, 0)
	elif phase == 2 and w.t - t_stage >= (0.12 if mode == "pickup" else 0.8):
		phase = 3
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out)
		var kinds: Array = []
		for p in w.picks:
			if p.k == "fragment": kinds.append(p.data)
		if main.use_3d():   # each shard's centre, tip and side on screen, as drawn (for sampling its body's colour). Under xvfb
			# unproject_position has answered both in the window's pixels and in the 1280x720 base: a sampler checks the scale.
			var v3: WorldView3D = main.view3d
			var sm: MultiMesh = v3.fx.pick_mm["shard"].multimesh
			var b := sm.buffer
			for i in range(0, sm.visible_instance_count, 2):        # a shard, then its core
				var o := i * 20
				var org := Vector3(b[o + 3], b[o + 7], b[o + 11])
				var up := Vector3(b[o + 1], b[o + 5], b[o + 9])       # the basis' y column: centre to tip
				var side: Vector3 = v3.cam.global_basis.x * Vector3(b[o], b[o + 4], b[o + 8]).length() * 0.5   # its ring's radius, across the screen
				var c := v3.cam.unproject_position(org)
				var tip := v3.cam.unproject_position(org + up)
				var sd := v3.cam.unproject_position(org + side)
				print("FRAGPOS %d %d %d %d %d %d %d" % [i / 2, roundi(c.x), roundi(c.y), roundi(tip.x), roundi(tip.y), roundi(sd.x), roundi(sd.y)])
		print("FRAGSHOT %s mode=%s view=%s t=%.2f fragments=%s held=%s" % [out, mode, "3D" if main.use_3d() else "Classic 2D", w.t, str(kinds), str(Save.data.fragments)])
		main._free_world()
		main.queue_free()
		await get_tree().process_frame
		get_tree().quit()
