class_name MenuStage3D
extends Node3D
## Character-select backdrop (PoE2 / Diablo IV style): the chosen hero idles on cracked flagstones
## between two braziers, a rift crystal hangs behind them, fog drifts and embers rise. It sits far
## from the play field and has its own camera and environment, so it never touches a run.

const ORIGIN := Vector3(200000, 0, 0)
const HERO_AT := Vector2(-45, 30)     # sim-space spot the hero stands on, between the braziers
## Light energies, 40% under what they were (10, 9 and 7) now that the glow threshold is 1.25 and the
## ambient comes from the sky: the hero's armour and the ground by the braziers no longer burn out.
const BRAZIER_E := 6.0
const RIFT_E := 5.4
const KEY_E := 4.2
const SPOT_E := 12.0
var frame_x := 0.62                   # where on screen (0..1) the hero should stand; set by the menu layout
var frame_y := 0.5                    # and how far down (0 top, 1 bottom): portrait menus raise the hero
## The framing on screen, easing toward frame_x / frame_y (frame_to): the title holds the exile at 0.507 of the width,
## Heroes at 0.693, and a cut between them jumped the exile 237 units (18.5% of the screen) in one frame.
var _fx := 0.62
var _fy := 0.5
var _snap_frame := -1                 # the frame the stage appeared on: a framing asked for then snaps
const FRAME_TAU := 0.12               # seconds: 95% of the way in 0.36 s
var cam: Camera3D
var hero: HeroRig
var hero_id := ""
var crystal: MeshInstance3D
var crystal_mat: StandardMaterial3D
var rift_light: OmniLight3D
var key_light: OmniLight3D
var spot: SpotLight3D
var braziers: Array[OmniLight3D] = []
var fog_mat: ShaderMaterial
var terrain_mat: ShaderMaterial
var t := 0.0
var _cast_t := 0.0

func _ready() -> void:
	position = ORIGIN
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.near = 2.0
	cam.far = 4000.0
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.018, 0.03)
	# ambient from the sky as in the run (WorldView3D): a cool sky over a dark warm ground
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	# the run's glow: only what is brighter than 1.25 (flames, the crystal, the rift), screen-blended, no bloom
	e.glow_enabled = true
	e.glow_intensity = 0.45
	e.glow_strength = 0.85
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.25
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.fog_enabled = true
	e.fog_light_color = Color(0.08, 0.07, 0.12)
	e.fog_density = 0.0016
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.3, 0.44); sm.sky_horizon_color = Color(0.17, 0.16, 0.24)
	sm.ground_bottom_color = Color(0.07, 0.05, 0.035); sm.ground_horizon_color = Color(0.12, 0.09, 0.08)
	var sky := Sky.new(); sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	e.sky = sky
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	cam.environment = e
	add_child(cam)
	var moon := DirectionalLight3D.new()
	moon.rotation = Vector3(deg_to_rad(-38), deg_to_rad(28), 0)
	moon.light_color = Color(0.55, 0.62, 0.9)
	moon.light_energy = 0.35
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	# no shadow: at the defaults (4 splits, 100 units deep) it ended long before the exile, ~300 units from the camera;
	# on, it changed at most 4/255 of a channel in 0.01% of an S22's pixels for 2 draw calls and 3.5-8% of the GPU time
	moon.shadow_enabled = false
	add_child(moon)
	# ground
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://shaders/3d/terrain.gdshader")
	terrain_mat.set_shader_parameter("c0", Color("15131f")); terrain_mat.set_shader_parameter("c1", Color("2c2942"))
	terrain_mat.set_shader_parameter("c2", Color("3a3658")); terrain_mat.set_shader_parameter("acc", Color("8fd8ff"))
	WorldView3D.apply_ground(terrain_mat, 2)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(1600, 1600)
	g.mesh = pm
	g.material_override = terrain_mat
	add_child(g)
	# ruins and rocks framing the scene
	var prop_mat := ShaderMaterial.new()
	prop_mat.shader = load("res://shaders/3d/prop.gdshader")
	prop_mat.set_shader_parameter("tint", Color(0.7, 0.68, 0.75))
	prop_mat.set_shader_parameter("glow_col", Color("8fd8ff"))
	for spec in [["pillar", Vector3(-190, 0, -90), 1.4, 0.3], ["pillar", Vector3(150, 0, -150), 1.7, 1.2], ["pillar", Vector3(-60, 0, -220), 1.2, 2.0],
			["rock", Vector3(90, 0, 40), 1.2, 0.5], ["rock", Vector3(-150, 0, 30), 1.0, 2.2], ["crystal", Vector3(110, 0, -60), 1.0, 0.4], ["bones", Vector3(-95, 0, -40), 1.0, 1.0]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Models.prop_mesh(spec[0])
		# imported PBR props keep their own maps, as in the run (WorldView3D._build_cell): the pillar, rock and bones
		# meshes carry no vertex colour, so the prop shader drew them white x tint, pale lilac at L* 31 (L*90 55)
		# around an exile at L* 8
		if not Models.has_pbr(mi.mesh): mi.material_override = prop_mat
		mi.position = spec[1]
		mi.scale = Vector3.ONE * float(spec[2])
		mi.rotation.y = spec[3]
		add_child(mi)
	# the rift crystal hanging behind the hero
	crystal = MeshInstance3D.new()
	var oct := SphereMesh.new(); oct.radial_segments = 6; oct.rings = 2; oct.radius = 0.5; oct.height = 1.0
	crystal.mesh = oct
	crystal_mat = StandardMaterial3D.new()             # faceted, self-lit shard: glow picks it up
	crystal_mat.albedo_color = Color("3a2470")
	crystal_mat.metallic = 0.4
	crystal_mat.roughness = 0.15
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color("9a7aff")
	crystal_mat.emission_energy_multiplier = 1.6
	crystal_mat.rim_enabled = true
	crystal_mat.rim = 0.8
	crystal.material_override = crystal_mat
	crystal.scale = Vector3(20, 58, 20)
	crystal.position = Vector3(-25, 112, -150)
	add_child(crystal)
	rift_light = _omni(Vector3(-25, 108, -110), Color("9a7aff"), 260.0, RIFT_E)
	# braziers: stone bowl, embers, flickering firelight
	for x in [-118.0, 28.0]:                              # either side of the hero, slightly behind
		var bz := MeshInstance3D.new()
		var k := MeshKit.new()
		k.add("cyl", Vector3(0, 14, 0), Vector3(10, 28, 10), Color(0.35, 0.33, 0.36), 0, 0, Vector3.ZERO, 10)
		k.add("cyl", Vector3(0, 30, 0), Vector3(26, 6, 26), Color(0.3, 0.28, 0.3), 0, 0, Vector3.ZERO, 12)
		k.add("sphere", Vector3(0, 33, 0), Vector3(20, 8, 20), Color(1.0, 0.55, 0.2), MeshKit.PART_GLOW, 0, Vector3.ZERO, 10)
		bz.mesh = k.commit()
		var bm := ShaderMaterial.new()
		bm.shader = load("res://shaders/3d/prop.gdshader")
		bm.set_shader_parameter("glow_col", Color(1.0, 0.5, 0.15))
		bm.set_shader_parameter("tint", Color(0.8, 0.78, 0.8))
		bz.material_override = bm
		bz.position = Vector3(x, 0, -15)
		add_child(bz)
		braziers.append(_omni(Vector3(x, 50, -11), Color(1.0, 0.6, 0.3), 240.0, BRAZIER_E))
		add_child(_flames(Vector3(x, 34, -15)))
	add_child(_embers())
	# warm key light from the camera side and a cool rim from behind, so textured heroes read on the dark stage
	key_light = _omni(Vector3(HERO_AT.x + 70, 90, HERO_AT.y + 110), Color(1.0, 0.82, 0.62), 260.0, KEY_E)
	_omni(Vector3(HERO_AT.x - 40, 70, HERO_AT.y - 80), Color(0.55, 0.65, 1.0), 200.0, 5.0)
	# the stage spot: the exile drew at L* 7-8 on a floor at 13-16 (a dark silhouette); lit from above the camera side
	# they stand at L* 14-16 over it (the bones beside, no longer 30 units in front hiding 14-15% of them)
	spot = SpotLight3D.new()
	spot.position = Vector3(HERO_AT.x + 30, 190, HERO_AT.y + 110)
	spot.light_color = Color(1.0, 0.86, 0.7)
	spot.light_energy = SPOT_E
	spot.spot_range = 320.0
	spot.spot_angle = 13.0
	spot.spot_attenuation = 0.5
	spot.spot_angle_attenuation = 2.0
	add_child(spot)
	spot.look_at(global_position + Vector3(HERO_AT.x, 30, HERO_AT.y), Vector3.UP)
	fog_mat = ShaderMaterial.new()
	fog_mat.shader = load("res://shaders/3d/fog.gdshader")
	fog_mat.set_shader_parameter("fog_col", Color(0.35, 0.33, 0.45))
	fog_mat.set_shader_parameter("density", 0.4)
	# the fog parts around the hero and glows at it, like the run's (pushers[0] is the hero there too);
	# the shader works in world space and this stage sits at ORIGIN
	var push := PackedVector4Array()
	push.resize(6)
	push[0] = Vector4(ORIGIN.x + HERO_AT.x, ORIGIN.z + HERO_AT.y, 48.0, 14.0)
	fog_mat.set_shader_parameter("pushers", push)
	var fog := MeshInstance3D.new()
	var fp := PlaneMesh.new(); fp.size = Vector2(1400, 1400)
	fog.mesh = fp
	fog.material_override = fog_mat
	fog.position.y = 6.0
	add_child(fog)
	visible = false

func _omni(p: Vector3, c: Color, r: float, e: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.omni_range = r
	l.omni_attenuation = 0.5
	l.light_energy = e
	add_child(l)
	return l

func _spark_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(0.5, 0.0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1)); gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	m.albedo_texture = gt
	return m

func _flames(p: Vector3) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.position = p
	f.amount = 40
	f.lifetime = 0.7
	var q := QuadMesh.new(); q.size = Vector2(9, 9)
	q.material = _spark_mat(Color(1.0, 0.55, 0.2))
	f.mesh = q
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 7.0
	f.direction = Vector3.UP
	f.spread = 15.0
	f.gravity = Vector3(0, 30, 0)
	f.initial_velocity_min = 20.0; f.initial_velocity_max = 45.0
	f.scale_amount_min = 0.6; f.scale_amount_max = 1.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.4, 1.0)); ramp.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	f.color_ramp = ramp
	return f

func _embers() -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.position = Vector3(-40, 10, 0)
	f.amount = 70
	f.lifetime = 6.0
	f.preprocess = 6.0
	var q := QuadMesh.new(); q.size = Vector2(2.2, 2.2)
	q.material = _spark_mat(Color(1.0, 0.6, 0.25))
	f.mesh = q
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	f.emission_box_extents = Vector3(220, 10, 120)
	f.direction = Vector3.UP
	f.spread = 25.0
	f.gravity = Vector3(4, 6, 0)
	f.initial_velocity_min = 8.0; f.initial_velocity_max = 22.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.7, 0.3, 0.0)); ramp.add_point(0.2, Color(1.0, 0.65, 0.3, 1.0)); ramp.set_color(ramp.get_point_count() - 1, Color(1.0, 0.3, 0.1, 0.0))
	f.color_ramp = ramp
	return f

## Aim the camera at the hero, then yaw it so the hero lands at `frame_x` across the screen.
func _frame() -> void:
	var hero_c := Vector3(HERO_AT.x, 42.0, HERO_AT.y)
	cam.position = hero_c + Vector3(40.0, 46.0, 300.0)
	cam.look_at(global_position + hero_c, Vector3.UP)
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(1.0, vs.y)
	var half_h := atan(tan(deg_to_rad(cam.fov) * 0.5) * aspect)
	cam.rotate_y(atan((_fx - 0.5) * 2.0 * tan(half_h)))
	# looking down by the angle of a point _fy down the screen puts the hero there (fov is vertical)
	cam.rotate_object_local(Vector3.RIGHT, -atan((0.5 - _fy) * 2.0 * tan(deg_to_rad(cam.fov) * 0.5)))
	# upright the crystal (112 units up, behind) can only be cut: at frame_y 0.3 it spanned y -415..102 px of 2340, a
	# bright wedge on the top edge that drew the first fixation
	crystal.visible = aspect >= 1.0

## A page's framing (the title, Heroes; portrait raises the exile): the camera eases there over FRAME_TAU instead of
## cutting. Asked on the frame the stage appears, or while it is hidden, it snaps.
func frame_to(x: float, y: float) -> void:
	frame_x = x
	frame_y = y
	if not visible or Engine.get_process_frames() == _snap_frame:
		_fx = x
		_fy = y
	_frame()

## Upright: the exile as low as frame_y `cap` puts them, but with their feet above y_frac of the screen (the top of the
## page's column, which hangs from the screen's foot: at 0.3 the title's logo covered the feet, 29% of the exile).
func frame_feet_above(y_frac: float, cap: float) -> void:
	var feet := global_position + Vector3(HERO_AT.x, 0.0, HERO_AT.y)
	var h := get_viewport().get_visible_rect().size.y
	var lo := 0.08
	var hi := cap
	var keep := Vector2(_fx, _fy)                          # the glide's current framing (frame_to eases from it)
	_fx = frame_x                                          # the search places the camera at the target framing itself
	frame_y = cap
	_fy = frame_y
	_frame()
	if cam.unproject_position(feet).y > y_frac * h:
		for i in 14:
			frame_y = (lo + hi) * 0.5
			_fy = frame_y
			_frame()
			if cam.unproject_position(feet).y > y_frac * h: hi = frame_y
			else: lo = frame_y
		frame_y = lo
	if visible and Engine.get_process_frames() != _snap_frame:   # shown: glide to it from where the camera was
		_fx = keep.x
		_fy = keep.y
	else:
		_fy = frame_y
	_frame()

func show_stage(hero_index: int) -> void:
	if not visible:                                      # appearing: this frame's framing snaps (frame_to)
		_snap_frame = Engine.get_process_frames()
		_fx = frame_x
		_fy = frame_y
	visible = true
	Models.tint_props(-1, Color(1, 1, 1))                 # a run in Act II leaves the shared prop materials tinted
	_frame()
	cam.make_current()
	var h: Dictionary = Content.HEROES[hero_index]
	_want_id = String(h.id)
	_want_col = Content.col(h.col)
	if _want_id == hero_id: return
	var p := Models.find_asset("heroes", _want_id)
	if hero == null or p == "":                          # nothing on the stage yet (the boot): build now
		_swap()
		return
	if not _loading.has(p):
		if ResourceLoader.load_threaded_request(p) != OK:
			_swap()
			return
		_loading[p] = true

## Heroes: the exile asked for (their model loads on a thread; the one on the stage idles on until it is in). Building
## the rig in the tap's frame reloaded the .glb scene every switch (the previous one is dropped with its rig): 9-15 ms of
## a 25-36 ms tap handler on the review machine, before the GPU upload a phone adds.
var _want_id := ""
var _want_col := Color.WHITE
var _loading := {}                    # path -> true: threaded loads in flight, each collected once (load_threaded_get)
var _cast_on_swap := false            # showcase() asked while the model loaded: the new exile casts as they appear

func _swap() -> void:
	hero_id = _want_id
	if hero != null: hero.queue_free()
	hero = HeroRig.new()
	add_child(hero)
	hero.build(hero_id, _want_col)
	hero.set_rim(_want_col, WorldView3D.RIM_OWN)       # the run's own-colour rim (the title had none)
	hero.scale = Vector3.ONE * 1.5
	_cast_t = 0.0 if _cast_on_swap else 0.6          # 0.6: no cast on a plain show (the cast every 5 s follows)
	_cast_on_swap = false

func _collect_loads() -> void:
	for p in _loading.keys():
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		_loading.erase(p)
		var res: Resource = ResourceLoader.load_threaded_get(p) if st == ResourceLoader.THREAD_LOAD_LOADED else null
		# the scene is cached while `res` holds it: HeroRig.build's load() takes it from there (a failed load builds the
		# procedural rig, as before)
		if _want_id != hero_id and Models.find_asset("heroes", _want_id) == p: _swap()
		res = null

## The stage leaving (the app closing, a test's main freed): a load still running is collected, never left behind, as
## WorldView3D does. An uncollected request kept the loader's token alive at exit (1 leaked RefCounted).
func _exit_tree() -> void:
	for p in _loading: ResourceLoader.load_threaded_get(p)
	_loading.clear()

## Hero select: the exile casts at once, then settles back to idle (alongside their intro line).
func showcase() -> void:
	if _want_id != hero_id: _cast_on_swap = true      # still loading: they cast when they appear
	else: _cast_t = 0.0

## The idle flourish and the rift's swell keep the bed's time: its chords change every PHRASE_BARS bars (5.33 s at the
## title bed's 90 BPM). They ran on their own 5.0 s and 3.7 s clocks and drifted through the bed (a cast 0.33 s later in
## each phrase). Without music (sound off, the Safe engine) the phrase runs on the stage's own clock.
const PHRASE_BARS := 2
const PHRASE_GAP := 2.0               # seconds: a showcase cast (Heroes) is not followed by a phrase cast sooner
var _last_idx := -1
var _mclock := -1.0                   # the bed's clock as the stage keeps it (see _bed_clock)

## A phrase of what the director plays: the title bed's on the title and in the Camp (MusicDirector.phrase_bar_s).
func _phrase_len() -> float:
	return (Sfx.music.phrase_bar_s() if Sfx.music != null else 240.0 / MusicDirector.TITLE_BPM) * PHRASE_BARS

## The stems' position moves in mix-sized steps and can step back a little: the stage advances its own copy by dt and
## eases it toward the stems' (a few ms a frame, so it never runs backwards), and snaps on a jump (the start, the loop).
func _bed_clock(dt: float) -> float:
	var c: float = Sfx.music.clock() if Sfx.music != null else -1.0
	if c < 0.0:
		_mclock = -1.0
		return t
	if _mclock < 0.0 or absf(c - _mclock) > 0.5: _mclock = c
	else: _mclock += dt + (c - _mclock) * minf(1.0, dt * 4.0)
	return _mclock

func hide_stage() -> void:
	visible = false

func _process(dt: float) -> void:
	if not _loading.is_empty(): _collect_loads()
	if not visible: return
	t += dt
	_cast_t += dt
	var phr := _phrase_len()
	var ck := _bed_clock(dt)
	var ph := fposmod(ck, phr)
	var idx := int(floor(ck / phr))
	if idx != _last_idx and ph < 0.5 * phr and _cast_t > PHRASE_GAP: _cast_t = 0.0   # a chord change: the exile casts on it
	_last_idx = idx
	if hero != null:
		var face := Vector2(0.55, 1.0).normalized()
		# HeroRig positions in its parent's space; the stage itself is offset to ORIGIN
		hero.animate({"pos": HERO_AT, "face": face, "mv": 0.0, "ph": 0.0, "cast_age": _cast_t, "cast_dir": face,
			"roll": -1.0, "hit": 0.0, "dead": false, "t": t}, dt)
	if absf(_fx - frame_x) + absf(_fy - frame_y) > 0.0001:
		var k := 1.0 - exp(-dt / FRAME_TAU)
		_fx = lerpf(_fx, frame_x, k)
		_fy = lerpf(_fy, frame_y, k)
		if absf(_fx - frame_x) + absf(_fy - frame_y) < 0.0005:
			_fx = frame_x
			_fy = frame_y
		_frame()
	crystal.position.y = 112.0 + sin(t * 0.8) * 6.0
	crystal.rotation.y = t * 0.3
	var sw := cos(TAU * ph / phr)                       # 1 on the chord change: the rift swells with the bed's phrase
	crystal_mat.emission_energy_multiplier = 1.4 + 0.6 * sw
	rift_light.light_energy = RIFT_E * (0.89 + 0.22 * sw)
	for i in braziers.size():
		braziers[i].light_energy = BRAZIER_E * (1.0 + 0.12 * sin(t * 9.0 + i * 2.0) + 0.07 * sin(t * 23.0 + i))
	terrain_mat.set_shader_parameter("time", t)
	fog_mat.set_shader_parameter("time", t)
