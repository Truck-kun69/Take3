class_name World
extends RefCounted
## The run simulation. Pure logic: no nodes, no rendering, so it runs headless at any speed for
## tests and balance bots. Rendering (WorldView) and UI only read from it and push input into it.
##
## Frame order: buffs/stats -> input/move/roll -> spawn -> grid -> foe AI + separation -> contact
## -> weapons -> projectiles -> telegraphs -> DoTs -> reactions -> director/bosses -> pickups -> reap -> level.

signal level_up
signal toast(text: String, col: Color)
signal banner(title: String, sub: String, col: Color, hold: float)   # hold: seconds on screen; most emits leave it out (the HUD's 2.8)
signal ended(win: bool)
signal merchant_open
signal forge_open            # the hero stepped to a Wayside Forge (Director): main opens Screens.show_forge
signal whisper_open          # the hero touched the Whisperer: whisper_offer holds two bargain ids
signal item_found(item: Dictionary, upgrade: bool)
signal moment(kind: String, info: Dictionary)   # boss_spawn, boss_die, ult, ricochet, conduct (VoiceDirector); echo (main)

class Proj:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var life := 0.0
	var r := 5.0
	var dmg := 0.0
	var pierce := 0
	var chain := 0
	var el := 0
	var wid := ""
	var hits: Array[int] = []
	var dead := false
	var col := Color.WHITE
	var kind := 0             # 0 shot, 1 mine, 2 returning glaive, 3 homing wisp, 4 totem
	var prev := Vector2.INF   # position at the start of the latest tick (INF: fired during it), see _snapshot
	var age := 0.0
	var aux := 0.0            # mine/totem: blast radius or fire interval; glaive: 1 once it has turned back
	var tick := 0.0
	var bounces := 0          # Sparkcaller bolts: ricochets off stone so far (World._ricochet)

class Tele:
	var shape := 0            # 0 circle, 1 ring, 2 line (pos -> pos + dir * len), 3 cone
	var pos := Vector2.ZERO
	var dir := Vector2.RIGHT
	var r := 50.0
	var r2 := 0.0
	var length := 0.0
	var width := 30.0
	var ang := 0.6
	var arm := 1.0
	var arm_max := 1.0
	var life := 0.0           # persistent zones keep biting this long after arming
	var dmg := 10.0
	var hostile := true       # hurts the player
	var friendly := false     # hurts foes
	var el := -1
	var tick := 0.5
	var tk := 0.0
	var col := Color(1, 0.3, 0.3)
	var tag := ""
	var spin := 0.0
	var done := false
	var follow := false
	var gap_dir := Vector2.RIGHT  # ring (shape 1) only: the middle of its gap
	var gap_ang := 0.0            # ring only: the gap's full width in radians (0: no gap); no harm inside it
	var shrink := 0.0             # ring only: r and r2 shrink this many units a second once armed (the closing seal)
	var block := false            # line (shape 2) only: once armed, a hero on the ground is pushed out of it
	var true_dmg := false         # dmg is final: not scaled by the act's foe damage or the hero's armour
	var slam := 0.0               # ring only: for the last `slam` s of its life the whole disc bites (r2 0: the seal's slam)
	var iframes := true           # a bite gives the hero its usual i-frames (false: the seal, a Firebrand's flames; R31)
	var slam_cued := false        # ring only: the slam's cue has played (Sfx only, nothing in the sim reads it)

## A rift tear (0.13 goal 1): the strip a row stands in at the screen's edge, or (fixed, goal 2) a Lockdown's breach on its ring,
## no row in it (Lockdown._next_wave). It opens over TEAR_OPEN from born, stays open until lift (its row lifts then: _step_rows),
## then closes over TEAR_CLOSE and is removed (tear_phase).
class Tear:
	var a := Vector2.ZERO         # the strip's ends: offsets from pp, or world points when fixed
	var b := Vector2.ZERO
	var fixed := false            # a, b are world points (a Lockdown's breach), not offsets that ride with the hero
	var born := 0.0
	var lift := 0.0
	var uids := PackedInt32Array()  # the row's members

const VIEW_R_DEFAULT := 640.0
const STASH_CAP := 80

# ---------------------------------------------------------------- config
var mode := "campaign"        # campaign | atlas | rift | pinnacle
var stage := 0
var hero := 0
var gr_level := 1
var node: Dictionary = {}
var map_mods: Array = []
var season := ""
var rng := RandomNumberGenerator.new()
var headless := false         # tests: no profile writes beyond the in-memory dict
var view_r := VIEW_R_DEFAULT
## The visible ground, four points relative to pp in screen order TL, TR, BR, BL (WorldView3D sets it every frame from
## the camera's corner rays, the Classic 2D WorldView from its camera's rectangle). view_r stays the culling / separation /
## despawn radius: the polygon's farthest corner.
var view_poly := PackedVector2Array()
var _view_n := PackedVector2Array()     # outward unit normal of edge i (view_poly[i] -> view_poly[i + 1])
## The open view (0.13 goal 1): the ground a row may stand on, relative to pp in view_poly's screen order. The view minus the
## top HUD row and a bottom thumb band: set_view cuts view_poly by OPEN_TOP and OPEN_BOTTOM; a view may replace it (set_open_view).
var open_poly := PackedVector2Array()
var tears: Array[Tear] = []             # the rows' and the breaches' rift tears, oldest first (drawn by the views; _step_rows lifts and drops them)
var terrain: Terrain = null      # set by setup(); heights, water and passability
var torment := 0                 # difficulty tier (Content.TORMENT); 0 in rifts, which scale by level
var echoes_run := 0              # Echoes earned (set at the end of the run)
var ore_run := 0                 # Rift Ore earned (set at the end of the run; Camp.ore_for_run)
var hone := {}                   # weapon id -> temper ranks honed at Wayside Forges this run
var moon := -1.0                 # real-world lunar phase 0..1 (0 new, 0.5 full); < 0 = no sky (tests)
var sky_date: Array = []         # [month, day] for the calendar omens
var light := 1.0                 # the lantern: fades over time, kills relight it (see _step_light)
var light_cap := 1.0
var bargains: Array = []         # the Whisperer's bargains accepted this run (Content.WHISPERS ids)
var hoard := 0.0                 # bank-or-push: fills with kills/elites/events; banked at Rift Gates
var hoard_mult := 1.0            # grows each time a gate is walked past (x1 .. x3)
var hoard_banked := 0.0          # total banked this run (after multipliers)
var hoard_lost := 0.0            # unbanked hoard lost on death
const HOARD_ECHO_MAX := 6          # Echoes banked hoards pay over one run (the Daily first clear's +3 comes after)
var hoard_echoes := 0            # Echoes earned by banking, capped at HOARD_ECHO_MAX, plus the Daily first clear (added at end_run)
var _bank_echoes := 0            # the banked part of hoard_echoes: what the cap counts
var daily := false               # the Daily Rift (or a shared code): no gear, passives, legendaries or sky
var daily_code := ""
var daily_date := ""
var daily_score := 0
var daily_best := false
var prophecy := {}               # the active prophecy {id, reward} (from the profile; cleared when fulfilled)
var prophecy_done := false
var whisper_offer: Array = []    # two ids while the bargain screen is open
var _night_q := -1
var colorblind := false
var aim_mode := 0

# ---------------------------------------------------------------- subsystems
var sw := Swarm.new()
var grid := SpatialGrid.new()
var stats := Stats.new()
var buffs: Buffs
var director: Director
var lockdown := Lockdown.new()     # a ring sealed on the hero for three waves (spec C): see Lockdown
var bosses: Bosses
var contagion: Contagion           # the Emberwitch's fire (inert for the other heroes)
var hero_id := ""                  # Content.HEROES[hero].id
var crowd: CrowdCompute = null

# ---------------------------------------------------------------- player
var pp := Vector2.ZERO
var face := Vector2.RIGHT
var hp := 100.0
var max_hp := 100.0
var lvl := 1
var xp := 0.0
var need := 9.0
var inv_t := 0.0
var hit_t := 0.0
var mv := 0.0
var walk_ph := 0.0
var roll_t := 0.0
var roll_age := 9.0
var roll_cd := 0.0
var roll_dir := Vector2.RIGHT
var roll_buffer := 0.0
## Jump: a leap of up to JUMP_DIST over cliffs, ledges and deep water, which block walking and the roll.
## The arc is drawn by the renderer; in the simulation the hero moves in a straight line and does not
## collide with the terrain on the way. Airborne, nothing on the ground reaches the hero: melee
## contact, ground telegraphs (slams, cleaves, beams' strips, pools), shallow lava, burning oil and
## poison (_step_surfaces), and shallow water's slow (the flight ignores Terrain.speed_mul). Spikes and
## plain oil only ever touch foes. Projectiles still hit. The landing is chosen at take-off: the spot
## JUMP_DIST ahead, or just past it when that is a cliff face or deep water, or else the farthest solid
## ground short of it.
const JUMP_TIME := 0.55
const HERO_R := 14.0             # the hero's body against solid props (walking, rolling, where a jump lands)
const JUMP_DIST := 200.0
const JUMP_CD := 2.0
var jump_t := 0.0               # seconds left in the air (0: on the ground)
var jump_cd := 0.0
var jump_buffer := 0.0
var jump_from := Vector2.ZERO
var jump_to := Vector2.ZERO
var jump_vaulted := false        # the Warden's flight crosses a boulder or wall: the landing is a crater
var in_jump := false
var vel := Vector2.ZERO            # walking velocity (the roll moves the hero directly)
const ACCEL_T := 0.06
const DECEL_T := 0.05
const ACTION_BUFFER := 0.12
var ult_buffer := 0.0
var flask_buffer := [0.0, 0.0]
var _flask_named := {}          # flask ids whose toast this run has said
const ROLL_TIME := 0.26
var roll_perfect_used := false
var ult := 0.0
var ult_cd := 0.0
var _ult_lock := 0.0
const ULT_RATE_CAP := 8.0          # max charge per second (a full bar takes >= 12.5 s of fighting)
var flasks: Array = []
var heal_hot := 0.0
var phoenix_used := false
var momentum := 0.0
var hit_count := 0
var regen_acc := 0.0
var cast_t := -9.0                # renderer feed: last weapon cast (hero turns and thrusts toward it)
var cast_dir := Vector2.RIGHT
var breakables: Array = []        # {pos, kind 0 urn / 1 barrel, r}; skills shatter them for small loot (PoE2)
var rift_echoes: Array = []       # the act's two Echo Shards (Story): {pos, k, taken}, beside its nearest arches
var broken: Array = []            # renderer feed: [pos, kind]
var _brk_t := 6.0
var deaths: Array = []            # renderer feed: [pos, colour, radius, elite] per kill, consumed by the 3D view

# input written by the controller (touch, keyboard, gamepad or test bot)
var in_move := Vector2.ZERO
var in_roll := false
var in_ult := false
var in_flask := [false, false]

# ---------------------------------------------------------------- build
var weapons := {}             # id -> {lv, evo, t, gems: [ids]}
var wlocal := {}              # id -> Stats (gem modifiers local to that weapon)
var perks := {}
var keystones: Array = []
var _elmask_cache := {}
var _elmask_ver := -1

# ---------------------------------------------------------------- entities
var projs: Array[Proj] = []
var eshots: Array[Proj] = []
var _pool: Array[Proj] = []
var teles: Array[Tele] = []
var gem_pos := PackedVector2Array()
var gem_val := PackedFloat32Array()
var gem_mag := PackedByteArray()
var gem_age := PackedFloat32Array()
var gem_n := 0
const GEM_CAP := 400
var picks: Array = []         # {pos, k, v, life, mag, data}
var blades := PackedVector2Array()
var delayed: Array = []       # [time, callable] (echo casts)
var react_q: Array = []

# ---------------------------------------------------------------- run state
var t := 0.0
var kills := 0
var gold := 0.0
var combo := 0
var combo_t := 0.0
var best_combo := 0
var pending := 0
var over := false
var won := false
var killer := ""
var shake := 0.0
var hitstop := 0.0
var slow_t := 0.0
var flash := 0.0
var recent_dmg := 0.0
var boss_spawned := false
var boss_uids: Array[int] = []
var boss_max := 0.0
var progress := 0.0
var arena_r := 0.0
var spawn_acc := 0.0
var swarm_t := 35.0
var bestiary_run := {}
var loot_run: Array = []
var currency_run := {}
var lore_run: Array = []
var frags_run := {}

# ---------------------------------------------------------------- render feed (sim owns the lifetimes)
var texts: Array = []         # {pos, v, col, tier, t, uid}
var fx: Array = []            # {k, pos, r, col, life, t, pts, to}
var bursts: Array = []        # [pos, col, n, speed] consumed by the renderer each frame
var _agg := {}
var _label_t := {}
var _crit_stop := -9.0
var metrics := {"reactions": 0, "react_by": {}, "texts": 0, "peak_foes": 0, "dmg_taken": 0.0, "perfect": 0, "events": {}, "dmg_dealt": 0.0,
	"react_dropped": 0, "cascade_max": 0, "items": 0, "deaths_by": "", "high_ground": 0, "terrain": {"freeze": 0, "shock": 0, "steam": 0},
	"threats": {}, "executions": 0, "berserks": 0, "berserk_s": 0.0, "row_foes": 0, "rules": {}, "elite_packs": 0}
var _pack_count := 0              # packs spawned (spawn_pack, and spawn_row of two or more): Torment II leads every fourth with an elite
var _start_toast := false

# ================================================================= setup
func setup(cfg: Dictionary) -> void:
	var vh := VIEW_R_DEFAULT / sqrt(1.0 + (9.0 / 16.0) * (9.0 / 16.0))      # half extents of the 16:9 rectangle with that half diagonal
	set_view(PackedVector2Array([Vector2(-vh, -vh * 0.5625), Vector2(vh, -vh * 0.5625), Vector2(vh, vh * 0.5625), Vector2(-vh, vh * 0.5625)]))
	wall0_ms = Time.get_ticks_msec()
	mode = cfg.get("mode", "campaign")
	pace = Content.PACE_REF / Content.STAGE_TIME if (mode == "campaign" or mode == "atlas") else 1.0
	xp_scale = 3.0 if pace < 1.0 else 1.0
	stage = int(cfg.get("stage", 0))
	hero = int(cfg.get("hero", 0))
	weapon_pool = cfg.get("weapons_pool", Content.WEAPON_IDS if cfg.get("daily", false) else Save.weapon_pool())
	gr_level = int(cfg.get("gr", 1))
	node = cfg.get("node", {})
	map_mods = node.get("mods", []) if not node.is_empty() else []
	daily = bool(cfg.get("daily", false))
	if daily:
		map_mods = cfg.get("mods", [])
		daily_code = String(cfg.get("code", ""))
		daily_date = String(cfg.get("date", ""))
	if not node.is_empty():
		stage = int(node.biome)
	season = cfg.get("season", Save.season().id) if not daily else ""
	moon = float(cfg.get("moon", -1.0))
	prophecy = (cfg.get("prophecy", Save.data.prophecy.active) as Dictionary).duplicate() if mode != "pinnacle" else {}
	sky_date = cfg.get("sky_date", [])
	headless = cfg.get("headless", false)
	torment = 0 if mode == "rift" else clampi(int(cfg.get("torment", Save.data.get("torment", 0))), 0, Content.TORMENT.size() - 1)
	if cfg.has("seed"):
		rng.seed = int(cfg.seed)
	else:
		rng.randomize()
	seed(rng.randi())
	colorblind = bool(Save.opt("colorblind"))
	aim_mode = int(Save.opt("aim"))
	buffs = Buffs.new(stats)
	director = Director.new(self)
	bosses = Bosses.new(self)
	var h: Dictionary = Content.HEROES[hero]
	hero_id = String(h.id)
	_take_weapon(h.weapon)
	contagion = Contagion.new(self)
	flasks = [{"id": "life", "c": 40.0, "max": 60.0, "cost": 20.0}, {"id": Content.UTIL_FLASKS[rng.randi_range(0, 3)], "c": 30.0, "max": 40.0, "cost": 20.0}]
	_apply_meta()
	max_hp = stats.value("max_hp", float(h.hp))
	hp = max_hp
	need = _need(1)
	if mode == "atlas":                        # map head start: two extra picks per tier above 1
		var bonus := mini(10, 2 * (int(node.tier) - 1))
		lvl += bonus
		pending += bonus
		need = _need(lvl)
	if mode == "pinnacle":
		arena_r = 520.0
	var tp: Dictionary = Content.TERRAIN[mini(stage, Content.TERRAIN.size() - 1)]
	terrain = Terrain.new(stage, rng.randi(), tp, (arena_r + 160.0) if mode == "pinnacle" else 260.0)
	if mode == "pinnacle":
		bosses.spawn_herald()
	if Save.has_nemesis() and mode != "pinnacle":
		director.nemesis_pending = true
	if mode == "campaign" and not daily: place_echoes()

# ================================================================= Rift Echoes (Story)
## Two Echo Shards per act, beside the act's arches nearest the start (but at least ECHO_MIN out): ECHO_IN
## units in front of the gateway, on open ground. The arches come from PropLayout over this run's terrain, so
## the same act and run seed put the shards in the same places. Touching one, or vaulting over it, takes it: a
## Rift Surge (Content.BUFFS.rift_surge), the "echo" moment (main runs the hero/narrator exchange from Story)
## and the fragment kept in the profile for the Codex.
const ECHO_R := 40.0
const ECHO_MIN := 420.0
const ECHO_IN := 55.0
const ECHO_SEARCH := 3              # chunk rings around the start searched for arches
func place_echoes() -> void:
	rift_echoes.clear()
	var arches: Array = []
	for cy in range(-ECHO_SEARCH, ECHO_SEARCH + 1):
		for cx in range(-ECHO_SEARCH, ECHO_SEARCH + 1):
			for a in PropLayout.chunk(Vector2i(cx, cy), stage, terrain, 1.0, false).arches: arches.append(a)
	arches.sort_custom(func(a, b): return (a[0] as Vector2).length_squared() < (b[0] as Vector2).length_squared())
	for a in arches:
		if rift_echoes.size() >= 2: break
		var c: Vector2 = a[0]
		if c.length() < ECHO_MIN: continue
		var far := true
		for e in rift_echoes:
			if (e.pos as Vector2).distance_to(c) < 600.0: far = false
		if not far: continue
		var fwd := Vector2(0, 1).rotated(float(a[1]))       # across the gateway (the posts stand on its local x)
		for side in [1.0, -1.0]:
			var q: Vector2 = c + fwd * (ECHO_IN * float(side))
			if terrain.passable(q) and terrain.props_clear(q, 20.0):          # at setup: no tide yet, so every run agrees
				rift_echoes.append({"pos": q, "k": rift_echoes.size(), "taken": false})
				break
	var k := rift_echoes.size()
	while k < 2:                                         # an act with too few arches: two fixed spots on open ground
		var q2 := terrain.nearest_passable(Vector2.from_angle(1.1 + PI * k) * 700.0)
		rift_echoes.append({"pos": q2, "k": k, "taken": false})
		k += 1

func _step_echoes() -> void:
	for e in rift_echoes:
		if e.taken or pp.distance_squared_to(e.pos) > ECHO_R * ECHO_R: continue
		e.taken = true
		buffs.add("rift_surge")
		var frag: Dictionary = Story.echo(stage, int(e.k))
		banner.emit("Rift Memory", String(frag.title), Color("c48aff"))
		var key := Story.echo_key(stage, int(e.k))
		var found: Array = Save.data.get("rift_echoes", [])
		if not found.has(key):
			found.append(key)
			Save.data.rift_echoes = found
			Save.mark_dirty()
		metrics.echoes = int(metrics.get("echoes", 0)) + 1
		_burst(e.pos, Color("c48aff"), 14, 220.0)
		fx.append({"k": "ring", "pos": e.pos, "r": 0.0, "max": 140.0, "col": Color("c48aff"), "life": 0.5, "t": 0.0})
		Sfx.play("pylon")
		moment.emit("echo", {"act": stage, "k": int(e.k), "hero": hero_id})

## Profile-driven modifiers: meta gold upgrades are folded into gear in this version; equipped
## items, codex legendary powers, bestiary bonuses, lore sets and map mods.
func _apply_meta() -> void:
	if daily:                                  # everyone starts equal: map modifiers only
		var dm: Array = []
		for m in map_mods:
			if m == "hexed": dm.append(["regen", "more", 0.5]); dm.append(["flask_charge", "more", 0.5])
		stats.set_source("map", dm)
		return
	for s in Content.SLOTS:
		var it: Dictionary = Save.data.equipped.get(s, {})
		if not it.is_empty():
			stats.set_source("item:" + s, Items.mods(it))
	var sets := Save.lore_sets()
	if sets > 0:
		stats.set_source("lore", [["damage", "inc", 0.05], ["max_hp", "add", 10.0]], float(sets))
	var mm: Array = []
	for m in map_mods:
		match m:
			"hexed": mm.append(["regen", "more", 0.5]); mm.append(["flask_charge", "more", 0.5])
	var rw := Atlas.rewards(node) if not node.is_empty() else Vector2.ZERO
	mm.append(["item_quantity", "inc", rw.x])
	mm.append(["item_rarity", "inc", rw.y])
	if season == "blight": mm.append(["item_quantity", "inc", 0.25])
	if mode == "rift":
		mm.append(["item_rarity", "inc", 0.04 * gr_level])
		mm.append(["xp_gain", "more", 0.6])     # cycle 3: dense rift spawns out-levelled the +17%/level curve
	var T: Dictionary = Content.TORMENT[torment]
	if torment > 0:
		mm.append(["item_quantity", "inc", float(T.loot)])
		mm.append(["item_rarity", "inc", float(T.loot) * 0.7])
		mm.append(["gold_find", "inc", float(T.gold)])
	stats.set_source("map", mm)
	stats.set_source("passives", Content.passive_mods(Save.data.get("passives", [])))
	stats.set_source("sky", Moon.mods(moon, sky_date))

func has_leg(id: String) -> bool:
	if daily: return false
	var d: Dictionary = Save.data                  # read once (R60: hit() asks for two legendaries a hit)
	if (d.codex_active as Array).has(id):
		return true
	var eq: Dictionary = d.equipped
	for s in Content.SLOTS:
		var it = eq.get(s)
		if it != null and not (it as Dictionary).is_empty() and it.leg == id:
			return true
	return false

func has_mod(id: String) -> bool:
	return map_mods.has(id)

## Superlinear past ~level 20 so long rifts do not snowball (cycle 1: bots hit level 50+).
func _need(l: int) -> float:
	# long acts: quick early levels (a build forms in the first two minutes), then a steepening climb,
	# so a run that snowballs ends near level 45 rather than 65
	return (5.0 + l * 4.0 + 0.15 * l * l) * (xp_scale if pace >= 1.0 else 1.5 + 0.12 * l)

## Acts last Content.STAGE_TIME; the difficulty ramps (spawn rate, foe mix, foe life) were tuned on
## PACE_REF-second acts, so campaign and atlas runs read them through rt(): the same curve, stretched.
## Rifts and the pinnacle fight keep real time.
var pace := 1.0
var wall0_ms := 0                        # Time.get_ticks_msec() at setup: the play log's phone minutes for a won act
var xp_scale := 1.0
func rt() -> float:
	return t * pace

# ================================================================= difficulty
## hp_mult's late clock term in long acts (campaign, atlas): x(1 + HP_LATE_K * (t / STAGE_TIME)^HP_LATE_P), on the run clock
## only (never on the player's damage), the Tyrant included (its life is read as it comes, at STAGE_TIME). Task 8: 2.2 and a
## square before. The steeper curve keeps the first two minutes under 0.11.8 (x1.08 at 2:00 against x1.14, equal at 3:00)
## while the last third carries more (x2.9 at 5:00 against x1.9, x11 at the boss against x3.2): the bot killed foes within
## about a second of arriving, so none stayed on screen, and Tyrant fights lasted a median 20 s.
const HP_LATE_K := 10.0
const HP_LATE_P := 3.5

## 0.13 goal 5: a campaign run that is not a Daily reads Content.TORMENT_CAMPAIGN; every other run reads Content.TORMENT.
func torment_hp() -> float:
	if mode == "campaign" and not daily: return float(Content.TORMENT_CAMPAIGN[torment].hp)
	return float(Content.TORMENT[torment].hp)

func torment_dmg() -> float:
	if mode == "campaign" and not daily: return float(Content.TORMENT_CAMPAIGN[torment].dmg)
	return float(Content.TORMENT[torment].dmg)

## Torment rule n (1-6, Content.TORMENT_RULES[n - 1]) applies: a campaign run, not the Daily, at tier n or above.
func rule(n: int) -> bool:
	return mode == "campaign" and not daily and torment >= n

## The first time rule n acts in a run its sentence is a toast; metrics.rules counts every time.
func _rule_note(n: int) -> void:
	var m: Dictionary = metrics.rules
	m[n] = int(m.get(n, 0)) + 1
	if int(m[n]) == 1: toast.emit(Content.TORMENT_RULES[n - 1], Content.WARN)

func hp_mult() -> float:
	var s: Dictionary = Content.STAGES[stage]
	var m := float(s.hp) * (1.0 + rt() / 110.0)
	if mode == "atlas":
		# cycle 3: full tier pressure ramps in over ~60 s so a fresh level-1 hero can draft first
		m = (1.0 + 0.35 * (int(node.tier) - 1) * minf(1.0, 0.4 + rt() / 100.0)) * (1.0 + rt() / 110.0)
	if mode == "rift": m = 1.5 * float(s.hp) * Content.gr_hp_mult(gr_level) * (1.0 + t / 240.0)
	if pace < 1.0: m *= 1.0 + HP_LATE_K * pow(clampf(t / Content.STAGE_TIME, 0.0, 1.0), HP_LATE_P)     # long acts: builds grow further, so do foes
	if has_mod("hardened"): m *= 1.4
	return m * torment_hp() * stats.value("foe_hp", 1.0)

func dmg_mult() -> float:
	var s: Dictionary = Content.STAGES[stage]
	var m := float(s.dmg) * (1.0 + rt() / 300.0)     # cycle 2: late-run foes barely scratched the bot
	if mode == "atlas": m = (1.0 + 0.12 * (int(node.tier) - 1)) * (1.0 + rt() / 300.0)
	if mode == "rift": m *= Content.gr_dmg_mult(gr_level)
	if has_mod("lethal"): m *= 1.3
	return m * dmg_late() * torment_dmg() * stats.value("foe_dmg", 1.0) * (1.0 + 0.3 * engulfed())

## R52 (Task 8): foe damage's late clock term in a campaign act from Act II on:
## x(1 + DMG_LATE_K x act / 4 x ((t - DMG_LATE_T) / (STAGE_TIME - DMG_LATE_T))^DMG_LATE_P), exactly 1 before DMG_LATE_T
## (3:00) and in all of Act I (so a first run and Act I's opening are 0.11.8's), at its top from the boss's arrival on.
## The run clock and the act only, never the hero's stats. Every lever before it raised the mid bot's damage taken but
## left its lowest life at a median 72%: Act III and Act V were won every time.
## DMG_LATE_K 3.5 is the owner's call (15 Dec 2026), raised from 3.0.
const DMG_LATE_T := 180.0
const DMG_LATE_K := 3.5
const DMG_LATE_P := 1.0

func dmg_late() -> float:
	if mode != "campaign" or stage == 0 or t <= DMG_LATE_T: return 1.0
	var x := clampf((t - DMG_LATE_T) / (Content.STAGE_TIME - DMG_LATE_T), 0.0, 1.0)
	return 1.0 + DMG_LATE_K * float(stage) / 4.0 * pow(x, DMG_LATE_P)

func spd_mult() -> float:
	return float(Content.STAGES[stage].spd) * (1.0 + minf(0.25, rt() / 600.0)) * (1.2 if has_mod("swift") else 1.0)

# ================================================================= main step
var step_us := 0.0               # smoothed cost of step() (diagnostics: CPU sim vs render)

func step(dt: float) -> void:
	if over:
		return
	if not _start_toast:
		_start_toast = true
		if rule(1): toast.emit("%s: %s" % [Content.TORMENT[torment].name, " ".join(Content.TORMENT_RULES.slice(0, torment))], Content.WARN)
	var _t0 := Time.get_ticks_usec()
	_snapshot()
	if profile:
		_pt = _t0
		_pp("snapshot")
		prof_tick["ticks"] = float(prof_tick.get("ticks", 0.0)) + 1000.0      # counted in thousands (printed as ms)
	_step(dt)
	step_us = lerpf(step_us, float(Time.get_ticks_usec() - _t0), 0.1)

## Where things stood at the start of the latest tick. The simulation runs at a fixed 60 Hz while frames
## come at any rate; the 3D view draws the hero, the camera target, foes, both sides' shots and the
## orbiting blades at prev.lerp(now, FixedStep.alpha()), so motion is smooth between ticks.
var prev_pp := Vector2.ZERO
var blades_prev := PackedVector2Array()
var jump_t_prev := 0.0             # jump_t at the start of the latest tick (the view's drawn arc)
func _snapshot() -> void:
	prev_pp = pp
	jump_t_prev = jump_t
	sw.prev = sw.pos.duplicate()
	blades_prev = blades.duplicate()
	for p in projs: p.prev = p.pos
	for q in eshots: q.prev = q.pos

## With profile on (tests/soak.gd, the benchmarks), each part of a tick is timed: prof_tick sums the parts of
## the ticks since its owner last cleared it (the soak: a frame), prof_us all of them. Off, it costs a branch a
## part (docs/OPTIMIZATION.md O7).
var profile := false
var prof_us := {}
var prof_tick := {}
var _pt := 0
func _pp(part: String) -> void:
	var now := Time.get_ticks_usec()
	var d := float(now - _pt)
	_pt = now
	prof_tick[part] = float(prof_tick.get(part, 0.0)) + d
	prof_us[part] = float(prof_us.get(part, 0.0)) + d

func _step(dt: float) -> void:
	if over:
		return
	var prof := profile
	if prof: _pt = Time.get_ticks_usec()
	if hitstop > 0.0:
		hitstop -= dt
		shake = maxf(0.0, shake - dt * 1.5)
		return
	if slow_t > 0.0:                         # perfect-dodge slow motion
		slow_t -= dt
		dt *= 0.4
	t += dt
	sw.clock = t
	sw.rush_k = charge_k()
	Sfx.listener = pp
	terrain.step(dt)
	if prof: _pp("terrain:step")
	terrain.prefetch(pp, 4, 1)      # one chunk a tick, one ring past the 3D view's 7 x 7 window: a crossing finds it ready (O6)
	if prof: _pp("terrain:prefetch")
	if terrain.tide > 0.0:
		_step_tide()
	_trim_t -= dt
	if _trim_t <= 0.0:
		_trim_t += 7.0
		terrain.trim(pp)
	if prof: _pp("terrain")
	buffs.step(dt)
	_step_echoes()
	_step_light(dt)
	_step_surfaces(dt)
	_step_prophecy(dt)
	_refresh_max_hp()
	shake = maxf(0.0, shake - dt * 1.8)
	flash = maxf(0.0, flash - dt)
	recent_dmg = maxf(0.0, recent_dmg - dt * max_hp * 0.08)
	if combo_t > 0.0:
		combo_t -= dt
		if combo_t <= 0.0: combo = 0
	_step_fury(dt)
	if prof: _pp("misc")
	_step_player(dt)
	lockdown.step(self, dt)
	if prof: _pp("player")
	_spawn(dt)
	_step_rows(dt)
	if prof: _pp("spawn")
	grid.build(sw)
	if prof: _pp("grid")
	_step_foes(dt)
	if prof: _pp("foes")
	_step_threats(dt)
	if prof: _pp("threats")
	_contact()
	if prof: _pp("contact")
	_step_weapons(dt)
	if prof: _pp("weapons")
	_step_delayed()
	_step_meteors()
	_step_projs(dt)
	if prof: _pp("projs")
	_step_eshots(dt)
	_step_teles(dt)
	_step_dots(dt)
	if prof: _pp("eshots_dots")
	if contagion != null: contagion.step(dt)
	if prof: _pp("contagion")
	_resolve_reactions()
	if prof: _pp("reactions")
	director.step(dt)
	if prof: _pp("director")
	bosses.step(dt)
	if prof: _pp("bosses")
	_step_breakables(dt)
	_step_pickups(dt)
	if prof: _pp("pickups")
	_step_feed(dt)
	_reap()
	if prof: _pp("feed_reap")
	metrics.peak_foes = maxi(metrics.peak_foes, sw.n)
	while xp >= need:
		xp -= need
		lvl += 1
		need = _need(lvl)
		pending += 1
	if pending > 0:
		level_up.emit()

func _refresh_max_hp() -> void:
	var m := stats.value("max_hp", float(Content.HEROES[hero].hp))
	if absf(m - max_hp) > 0.01:
		var frac := hp / max_hp
		max_hp = m
		hp = clampf(frac * max_hp, 1.0, max_hp)

# ================================================================= player
func _step_player(dt: float) -> void:
	var spd := stats.value("move_speed", float(Content.HEROES[hero].spd))
	var mvv := in_move.limit_length(1.0)
	var tm := terrain.speed_mul(pp)
	var np := pp
	var flying := jump_t > 0.0
	var rolling := roll_t > 0.0
	if flying:
		_step_jump(dt, spd)                           # replaces walking and rolling this tick
	elif rolling:
		roll_t -= dt
		# a burst that eases out: 3.1x speed for the first 45% of the roll, tapering to 1.3x at the end.
		# The average is the old flat 2.6x, so the distance (and every dodge tuned around it) is unchanged,
		# but most of it is covered early. A roll is not slowed by shallows
		var rp := clampf(1.0 - roll_t / ROLL_TIME, 0.0, 1.0)
		np += roll_dir * spd * lerpf(3.1, 1.3, smoothstep(0.45, 1.0, rp)) * dt
		vel = roll_dir * spd * tm                      # leave the roll already running
	else:
		# walking: full speed in ACCEL_T, a stop (or a reversal) in DECEL_T. The roll above stays an instant impulse
		var want := mvv * spd * tm
		var stopping := want.length_squared() < 1.0 or want.dot(vel) < 0.0
		vel = vel.move_toward(want, spd / (DECEL_T if stopping else ACCEL_T) * dt)
		np += vel * dt
	var before := pp
	if not flying: pp = terrain.move(pp, np, HERO_R)
	if not rolling and not flying and dt > 0.0:
		var moved := (pp - before) / dt                   # a wall or cliff stopped us: keep no stored speed
		if moved.length_squared() < vel.length_squared(): vel = moved
	if terrain.burns(pp) and jump_t <= 0.0:
		_lava_t -= dt
		if _lava_t <= 0.0:
			_lava_t = 0.5
			hurt_player(max_hp * 0.05, "Molten shallows")
	else:
		_lava_t = 0.0
	roll_age += dt
	if arena_r > 0.0 and pp.length() > arena_r - 14.0:
		pp = pp.normalized() * (arena_r - 14.0)
	if mvv.length() > 0.05 and roll_t <= 0.0 and not flying:
		face = mvv.normalized()
	mv = lerpf(mv, mvv.length(), minf(1.0, 12.0 * dt))
	walk_ph += dt * (7.0 + 9.0 * mv)
	if keystones.has("momentum"):
		momentum = minf(10.0, momentum + dt) if mvv.length() > 0.3 else 0.0
	_step_player_timers(dt)
	# dodge roll with a 0.15s input buffer
	if in_roll:
		roll_buffer = 0.15
		in_roll = false
	if roll_buffer > 0.0:
		roll_buffer -= dt
		if roll_cd <= 0.0 and jump_t <= 0.0 and not stats.flag("no_roll"):
			_roll(mvv)
			roll_buffer = 0.0
	# jump, with the same 0.15 s buffer (not out of a roll: the roll finishes first)
	if in_jump:
		jump_buffer = 0.15
		in_jump = false
	if jump_buffer > 0.0:
		jump_buffer -= dt
		if jump_cd <= 0.0 and roll_t <= 0.0 and jump_t <= 0.0:
			_jump(mvv)
			jump_buffer = 0.0
	# ultimate and flasks: a 0.12 s buffer, so a press a moment before the charge fills still fires
	if in_ult:
		in_ult = false
		ult_buffer = ACTION_BUFFER
	if ult_buffer > 0.0:
		ult_buffer -= dt
		if use_ult(): ult_buffer = 0.0
	for f in 2:
		if in_flask[f]:
			in_flask[f] = false
			flask_buffer[f] = ACTION_BUFFER
		if flask_buffer[f] > 0.0:
			flask_buffer[f] -= dt
			if use_flask(f): flask_buffer[f] = 0.0
	# regeneration
	var rg := stats.value("regen", 0.0) + stats.value("regen_pct", 0.0) * max_hp
	if heal_hot > 0.0:
		var h := minf(heal_hot, max_hp * 0.25 * dt)
		heal_hot -= h
		rg += h / dt
	if rg > 0.0:
		hp = minf(max_hp, hp + rg * dt)
	if buffs.has("conduit"):
		_conduit(dt)
	if buffs.has("thunderdome"):          # was nested inside _conduit: the Stormwright's ultimate only struck with a Conduit pylon active
		_thunderdome(dt)

var _lava_t := 0.0
var _tide_step := 0

## Act V: the water climbs over the act (and keeps climbing while its boss lives); a banner marks each third.
func _step_tide() -> void:
	var k := clampf(t / Content.STAGE_TIME, 0.0, 1.0)
	if boss_spawned: k = 1.0 + minf(0.6, (t - Content.STAGE_TIME) / 120.0)
	terrain.set_level(terrain.level0 + terrain.tide * k)
	var step := int(k * 3.0)
	if step > _tide_step and step <= 3:
		_tide_step = step
		banner.emit("The tide rises", "Deep water spreads; cold makes a road across it.", Color("7fe0c0"))

## Cooldowns and grace timers that run on the ground and in the air alike.
func _step_player_timers(dt: float) -> void:
	if inv_t > 0.0: inv_t -= dt
	if hit_t > 0.0: hit_t -= dt
	if roll_cd > 0.0: roll_cd -= dt
	if ult_cd > 0.0: ult_cd -= dt
	if jump_cd > 0.0: jump_cd -= dt

func airborne() -> bool:
	return jump_t > 0.0

## Jump progress 0..1 while airborne, -1 on the ground (the renderer draws the arc from it).
func jump_progress() -> float:
	return clampf(1.0 - jump_t / JUMP_TIME, 0.0, 1.0) if jump_t > 0.0 else -1.0

func _jump(mvv: Vector2) -> void:
	var dir := mvv.normalized() if mvv.length() > 0.1 else face
	jump_from = pp
	jump_to = jump_landing(pp, dir)
	jump_vaulted = hero_id == "warden" and terrain.props_path_low(jump_from, jump_to, HERO_R)
	jump_t = JUMP_TIME
	jump_cd = JUMP_CD
	face = dir
	_burst(pp, Color(0.75, 0.7, 0.62), 6, 110.0)
	Sfx.play("roll", 1.25, 0.8)

## Where a jump from `from` toward `dir` comes down. Exactly JUMP_DIST ahead when that is solid ground;
## past a cliff face or deep water, up to 5 cells further; otherwise the farthest solid ground short of
## it (a jump at a wall it cannot clear lands at its foot). Inside the pinnacle arena, never outside it.
## Props: the flight clears boulders and walls (low) but not trunks, pillars or arch posts (high), so the
## path must pass those; the landing is never inside any of them (the hero vaults a boulder and lands
## past it, or comes down short of a tree).
func jump_landing(from: Vector2, dir: Vector2) -> Vector2:
	var ok := func(q: Vector2) -> bool:
		if arena_r > 0.0 and q.length() > arena_r - 14.0: return false
		return terrain.passable(q) and terrain.props_clear(q, HERO_R) and terrain.props_path_clear(from, q, HERO_R)
	var to := from + dir * JUMP_DIST
	if ok.call(to): return to
	for k in range(1, 6):
		var q := to + dir * (Terrain.CELL * k)
		if ok.call(q): return q
	var d := JUMP_DIST - Terrain.CELL
	while d >= Terrain.CELL:
		var q2 := from + dir * d
		if ok.call(q2): return q2
		d -= Terrain.CELL
	return from

func _step_jump(dt: float, spd: float) -> void:
	jump_t -= dt
	var p := clampf(1.0 - jump_t / JUMP_TIME, 0.0, 1.0)
	pp = jump_from.lerp(jump_to, p)                      # straight over the terrain: nothing blocks a jump
	if jump_t <= 0.0:
		jump_t = 0.0
		pp = jump_to
		var d := jump_to - jump_from
		vel = d.normalized() * spd * terrain.speed_mul(pp) if d.length() > 1.0 else Vector2.ZERO
		_burst(pp, Color(0.75, 0.7, 0.62), 12, 160.0)
		fx.append({"k": "ring", "pos": pp, "r": 0.0, "max": 70.0, "col": Color(0.85, 0.8, 0.7, 0.6), "life": 0.3, "t": 0.0})
		shake = minf(1.0, shake + 0.08)
		Sfx.play("impact", 0.8, 0.7)
		if jump_vaulted:
			jump_vaulted = false
			_vault_slam(pp)

## The Warden's vault slam (0.10.0): a jump that clears a boulder or wall (Terrain.props_path_low) comes
## down in a crater VAULT_R across, for VAULT_K x her blades' damage, hurling the pack back.
const VAULT_R := 110.0
const VAULT_K := 1.5
const VAULT_KB := 420.0
func _vault_slam(at: Vector2) -> void:
	var base := weapon_damage_base()
	if weapons.has("orbit"): base = float(_wstat("orbit").dmg) * _dmg_scale("orbit")
	var em := elmask("orbit") if weapons.has("orbit") else 0
	grid.build(sw)                                     # this runs before the tick's own build: foes were reaped since
	var c := grid.query(at, VAULT_R, sw)
	var hl := grid.results.slice(0, c)
	for q in hl.size():
		var i := hl[q]
		if i >= sw.n or (sw.flags[i] & Swarm.NO_TARGET) != 0: continue
		hit(i, base * VAULT_K, em, (sw.pos[i] - at).normalized(), VAULT_KB, 0)
	shatter(at, VAULT_R)
	fx.append({"k": "crater", "pos": at, "r": VAULT_R, "col": Color("f0b94d"), "life": 0.5, "t": 0.0})
	fx.append({"k": "ring", "pos": at, "r": 0.0, "max": VAULT_R, "col": Color("ffd27a"), "life": 0.35, "t": 0.0})
	shake = minf(1.0, shake + 0.22)
	hitstop = maxf(hitstop, 0.05)
	metrics.warden_vaults = int(metrics.get("warden_vaults", 0)) + 1
	Sfx.play("explode", 0.9, 0.8)

func _roll(mvv: Vector2) -> void:
	roll_dir = mvv.normalized() if mvv.length() > 0.1 else face
	roll_t = ROLL_TIME
	roll_age = 0.0
	roll_perfect_used = false
	roll_cd = 1.4 * stats.value("dodge_cd", 1.0)
	_burst(pp, Color(0.8, 0.8, 0.9), 6, 90.0)
	Sfx.play("roll")
	if has_leg("ouroboros"):
		nova_at(pp, 110.0, weapon_damage_base() * 1.5, 1 << Content.El.FIRE, el(Content.El.FIRE))

func invulnerable() -> bool:
	return roll_t > 0.0 or inv_t > 0.0 or stats.flag("invuln")

## Returns true when the hit landed. scaled: the act's foe damage and the hero's armour apply (false: d is final).
## iframes: the hit gives the usual 0.5 s of invulnerability (false: a seal or burning-line tick, R31).
func hurt_player(d: float, src: String = "", scaled: bool = true, iframes: bool = true) -> bool:
	if over:
		return false
	if roll_t > 0.0:
		if roll_age < 0.2 and not roll_perfect_used:      # perfect dodge: slow-mo + guaranteed crits
			roll_perfect_used = true
			slow_t = 0.35
			buffs.add("riposte")
			metrics.perfect += 1
			fx.append({"k": "ring", "pos": pp, "r": 0.0, "max": 120.0, "col": Color(1, 1, 1, 0.9), "life": 0.35, "t": 0.0})
			toast.emit("Perfect dodge!", Color.WHITE)
			Sfx.play("perfect")
		return false
	if inv_t > 0.0 or stats.flag("invuln"):
		return false
	if scaled:
		var armor := stats.value("armor", 0.0)
		d *= dmg_mult() * 100.0 / (100.0 + maxf(0.0, armor))
	hp -= d
	if iframes: inv_t = 0.5
	hit_t = 0.15                                    # the hero's flinch and the life globe's flash only
	shake = minf(1.0, shake + 0.35)
	recent_dmg += d
	metrics.dmg_taken += d
	_burst(pp, Color("ee5a5f"), 8, 160.0)
	Sfx.play("hurt")
	if hp <= 0.0:
		if has_leg("phoenix") and not phoenix_used:
			phoenix_used = true
			hp = max_hp * 0.5
			inv_t = 2.0
			nova_at(pp, 240.0, weapon_damage_base() * 8.0, 1 << Content.El.FIRE, Color("ffb24a"))
			banner.emit("Phoenix Ember", "You rise from the ashes.", Color("ffb24a"))
		else:
			hp = 0.0
			killer = src
			metrics.deaths_by = src
			end_run(false)
	return true

func use_flask(f: int) -> bool:
	var fl: Dictionary = flasks[f]
	if fl.c < fl.cost:
		return false
	if f == 0 and has_bargain("blood_price"):          # the Whisperer's price: the flask is poison now
		fl.c -= fl.cost
		Sfx.play("flask")
		nova_at(pp, 190.0, weapon_damage_base() * 6.0, 1 << Content.El.CHAOS, el(Content.El.CHAOS), 260.0)
		var pz := add_tele(0, pp, 150.0, 0.0, 4.0, weapon_damage_base() * 0.9, false, true, Content.El.CHAOS, Color(el(Content.El.CHAOS), 0.45), "ground")
		pz.follow = true
		pz.tick = 0.4
		return false
	if f == 0 and stats.value("flask_heal", 1.0) <= 0.0:
		return false
	fl.c -= fl.cost
	Sfx.play("flask")
	if f == 1 and not _flask_named.has(fl.id):         # flask 2 is a different one each run: say which, and what it did, the first time
		_flask_named[fl.id] = true
		toast.emit("%s: %s" % [Content.FLASK_NAME.get(fl.id, String(fl.id)), Content.FLASK_EFFECT.get(fl.id, "")],
			Content.col(Content.BUFFS[fl.id].col) if Content.BUFFS.has(fl.id) else el(Content.El.FIRE))
	match fl.id:
		"life": heal_hot += max_hp * 0.45 * stats.value("flask_heal", 1.0)
		"sulphur":
			var z := add_tele(0, pp, 120.0, 0.0, 5.0, weapon_damage_base() * 0.8, false, true, Content.El.FIRE, Color(el(Content.El.FIRE), 0.5), "ground")
			z.follow = true
			z.tick = 0.4
		_: buffs.add(fl.id)
	return true

func gain_flask(v: float) -> void:
	var m := stats.value("flask_charge", 1.0)
	for fl in flasks:
		fl.c = minf(fl.max, fl.c + v * m)

func use_ult() -> bool:
	var blood := keystones.has("bloodmagic")
	if blood:
		if ult_cd > 0.0 or hp <= max_hp * 0.31: return false
		hp -= max_hp * 0.3
		ult_cd = 10.0
	elif ult < 100.0:
		return false
	else:
		ult = 0.0
	var h: String = Content.HEROES[hero].id
	_ult_lock = t + 6.0
	shake = 1.0
	flash = 0.25
	Sfx.play("ult")
	banner.emit(Content.HEROES[hero].ult, "", Content.col(Content.HEROES[hero].col))
	moment.emit("ult", {"hero": h})
	match h:
		"warden": buffs.add("cyclone")
		"spark":
			for i in sw.n:
				if (sw.flags[i] & Swarm.NO_TARGET) == 0 and on_screen(sw.pos[i]):
					sw.set_freeze(i, 2.5)
					hit(i, weapon_damage_base() * 6.0, 1 << Content.El.COLD, (sw.pos[i] - pp).normalized(), 0.0, 0)
			fx.append({"k": "ring", "pos": pp, "r": 0.0, "max": view_r, "col": Color("aef4ff"), "life": 0.6, "t": 0.0})
			terrain.freeze(pp, view_r, 9.0)             # every lake on screen becomes a road
		"ember":
			nova_at(pp, view_r * 0.9, weapon_damage_base() * 10.0, 1 << Content.El.FIRE, el(Content.El.FIRE), 200.0, true)
			for k in 6:
				var a := TAU * k / 6.0
				var z := add_tele(0, pp + Vector2(cos(a), sin(a)) * 160.0, 70.0, 0.0, 6.0, weapon_damage_base() * 0.7, false, true, Content.El.FIRE, Color(el(Content.El.FIRE), 0.45), "ground")
				z.tick = 0.4
		"storm": buffs.add("thunderdome")
	return true

## Cycle 3: a screen-wide ultimate used to refund itself (its own damage and kills charged it),
## looping forever at GR25. Charge is now blocked for 6 s after a cast and rate-capped per second.
var _ult_gain_window := 0.0
var _ult_gain := 0.0

func charge_ult(v: float) -> void:
	if t < _ult_lock:
		return
	if t - _ult_gain_window >= 1.0:
		_ult_gain_window = t
		_ult_gain = 0.0
	if _hs_ver != stats.version or _hs_of != stats: _hit_stats()
	var add := minf(v * _ult_charge, maxf(0.0, ULT_RATE_CAP - _ult_gain))
	_ult_gain += add
	ult = minf(100.0, ult + add)

# ================================================================= spawning
## Supply follows the player's kills (an exponential average, tau KILL_TAU) and arrives as packs from a "front".
## Everything here starts at PACK_T: the first two minutes of an act stay 0.11.8's single trickle.
const CAP_BASE := 240
const CAP_STEP := 40
const DEMAND_K := 1.1
const PACK_MIN := 6
const PACK_MAX := 14
const PACK_GAP := 1.5               # Task 8: 0.75 tried (denser floor); back to 1.5 with R51, for the first run (BALANCE.md)
const AHEAD_SHARE := 0.3
const PACK_SHARE := 0.8             # the share of the rate path's FOES that arrive in packs
## The chance a rate-path unit is a pack, so that packs carry PACK_SHARE of the foes: s / (s + (1 - s) * mean pack size).
const PACK_ROLL := PACK_SHARE / (PACK_SHARE + (1.0 - PACK_SHARE) * (PACK_MIN + PACK_MAX) * 0.5)
const PACK_T := 120.0
const KILL_TAU := 10.0
const SUPPLY_MAX := 2.0             # the rate path never exceeds this x the clock rate (a perfect killer cannot run it away)
## R25/R50: from PACK_T a foe of the supply carries this share of its experience. The supply runs up to SUPPLY_MAX x the
## clock plus the alive floor, so a full experience per kill made the hero stronger the more foes came (Task 6's bot reached
## level 36 at the boss against 0.11.8's 30): more supply must not mean a stronger hero. A constant, not a kill-rate term.
const SUPPLY_XP := 0.4
var front_dir := Vector2.RIGHT      # where packs come from; turns 50-130 degrees every 20 s (seeded rng)
var _front_t := PACK_T
var _kill_rate := 0.0
var supply_pack_foes := 0           # foes the rate path brought in as packs / as singles (the 80% share is tested on these)
var supply_single_foes := 0
var _pack_next := 0                 # pending rate-path unit: 0 none rolled, -1 a single foe, else a pack of that size
var _floor_t := 0.0
const STRAGGLE_SWEEP := 1.0         # a foe more than STRAGGLE_MARGIN outside the view at two sweeps in a row is moved ahead
const STRAGGLE_MARGIN := 160.0
const STRAGGLE_MAX := 40
const STRAGGLE_SKIP := Swarm.BOSSES | Swarm.F_EVENT | Swarm.F_ALLY
var _straggle_t := 0.0
## 0.13 goal 1, rows at the open edge: from EDGE_T on the act's clock (Acts II-V of campaign, Daily and atlas runs, until the
## boss) the floor's and the rate path's packs land as rows (spawn_row) GATHER_IN inside a long edge of the open view, their
## members 2r + ROW_GAP apart and ROW_CORNER from its corners, never nearer the hero than HERO_CLEAR (or the pack lands off
## screen, as before). The open view is the view minus the top HUD row (OPEN_TOP of its height: Hud.top_row_bottom on a
## 720-unit canvas) and a bottom thumb band (OPEN_BOTTOM); on the landscape bottom edge a row keeps to the middle OPEN_MID,
## between the thumb clusters. A row's tear opens over TEAR_OPEN and closes over TEAR_CLOSE from its lift.
const EDGE_T := 240.0
const GATHER_IN := 52.0
var gather_in := GATHER_IN              # what row_slots uses; a test seam (the geometry tests stand rows at the 0.13 start value, 30)
const HERO_CLEAR := 140.0
const ROW_GAP := 6.0
const ROW_CORNER := 40.0
const OPEN_TOP := 136.0 / 720.0
const OPEN_BOTTOM := 0.12
const OPEN_MID := 0.6
const TEAR_OPEN := 0.4
const TEAR_CLOSE := 0.2
## 0.13 goal 2, half supply: in Acts II-V, while a Lockdown's wave runs (not in its calm), the rate path keeps coming at this share
## of spawn_rate() (_spawn), its packs as rows (rows_now), on screen and so mostly inside the ring. The alive floor, stragglers,
## the runner swarm, champions, Hunter packs and new seals stay paused (spawner_paused). In Act I only the stream comes.
const LOCK_SUPPLY := 0.5

## Kills a second, averaged over KILL_TAU seconds.
func kill_rate() -> float:
	return _kill_rate

func _note_kill() -> void:
	_kill_rate += 1.0 / KILL_TAU

func _decay_kill_rate(dt: float) -> void:
	_kill_rate *= exp(-dt / KILL_TAU)

func spawn_rate() -> float:
	var base := 1.4 + rt() * 0.045
	if mode == "rift": base = 2.6 + t * 0.05
	var rm := director.rate_mult()
	var r := base * rm
	if t >= PACK_T and mode != "pinnacle":
		# the demand term, clamped: foes that die as they arrive must not feed the rate without bound
		r = minf((base + kill_rate() * DEMAND_K) * rm, base * rm * SUPPLY_MAX)
	if mode == "pinnacle": r = 1.8 if bosses.herald_uid < 0 else (0.6 if bosses.herald_phase() < 3 else 1.4)
	if boss_spawned and mode != "rift": r *= 0.5
	if has_mod("packed"): r *= 1.4
	return r * Moon.spawn_mult(moon)

func foe_cap() -> int:
	var rift := 40 if mode == "rift" else 0
	var c := (190 + stage * 25 + rift) if t < PACK_T else (CAP_BASE + CAP_STEP * stage + rift)      # before PACK_T: 0.11.8's cap
	return mini(mini(Swarm.CAP - 60, c), Quality.foe_cap_limit(daily))     # a Daily Rift: one limit on every tier (R64)

## How many foes the screen should hold: nothing before PACK_T, then 40% of the cap rising to 85% over four minutes.
func alive_target() -> int:
	if t < PACK_T: return 0
	return int(foe_cap() * lerpf(0.40, 0.85, clampf((t - PACK_T) / 240.0, 0.0, 1.0)))

## Spawns up to `size` foes around the point just past the screen edge along dir (within +-60 units). A member that
## would land on screen or in a wall moves outward along dir, or is dropped. Never past foe_cap(). Returns the count.
func spawn_pack(size: int, dir: Vector2) -> int:
	var d := dir.normalized()
	if d == Vector2.ZERO: d = Vector2.RIGHT
	var made := 0
	var lead := _pack_leader(size)
	for k in size:
		if sw.n >= foe_cap() or sw.full(): break
		if _pack_offscreen(d, -1, 1 if lead else -1) >= 0:
			made += 1
			if lead:
				lead = false
				_elite_pack_note()
	return made

## Counts a pack (a spawn_pack call, or a spawn_row of two or more); true when Torment II has this one lead with an elite.
func _pack_leader(size: int) -> bool:
	if size < 2: return false
	_pack_count += 1
	return rule(2) and _pack_count % 4 == 0

func _elite_pack_note() -> void:
	metrics.elite_packs += 1
	_rule_note(2)

## One pack member around the point just past the screen edge along d (within +-60 units): of kind k, or of a _pick_type()
## drawn after the point, as spawn_pack always drew it. Its index, or -1 when the point stays on screen or the swarm is full.
func _pack_offscreen(d: Vector2, k: int = -1, elite: int = -1) -> int:
	var p := _pack_point(d)
	if on_screen(p): return -1
	return _supply_foe(k if k >= 0 else _pick_type(), p, elite)

## A pack member's spot just past the screen edge along d, jittered within +-60 units (it may still be on screen: a lake).
func _pack_point(d: Vector2) -> Vector2:
	return offscreen_point(d, 30.0, Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(-60.0, 60.0)))

## Rows at the open edge: Acts II-V (stage >= 1) of campaign (the Daily Rift too) and atlas runs, from EDGE_T until the boss.
func edge_rows_on() -> bool:
	return (mode == "campaign" or mode == "atlas") and stage >= 1 and t >= EDGE_T and not boss_spawned

## Whether the supply's packs land as rows now (spawn_row) rather than off screen (spawn_pack): edge_rows_on(), or a Lockdown
## running in Acts II-V (its half supply's packs, LOCK_SUPPLY).
func rows_now() -> bool:
	return edge_rows_on() or (lockdown.active and stage >= 1)

## A pack of up to `size` supply foes as a row on the open view's edge on dir's side (row_slots): each member stands shrouded at
## its slot (Swarm.shroud) under one Tear that lifts `hold` s from now (hold_s() when hold < 0). The kinds come from _pick_type
## and the largest radius spaces the row. A member with no slot takes spawn_pack's off-screen path. A mirrored-season elite's
## twin (spawn_foe) joins the row like a member: the next free slot, else off screen (never on screen unshrouded). Capped, it
## never goes past foe_cap() (a twin counts toward it, as everywhere); uncapped, only the swarm's capacity stops it. The tear
## spans only the members that came, plus r. Adds the shrouded members to metrics.row_foes. Returns the count spawned (twins
## not counted, as in spawn_pack).
func spawn_row(size: int, dir: Vector2, hold: float = -1.0, capped: bool = true) -> int:
	var d := dir.normalized()
	if d == Vector2.ZERO: d = Vector2.RIGHT
	var m := mini(size, (foe_cap() if capped else Swarm.CAP) - sw.n)
	if m <= 0: return 0
	var kinds := PackedInt32Array()
	var r := 0.0
	for k in m:
		kinds.append(_pick_type())
		r = maxf(r, float(Content.ENEMIES[kinds[k]].r))
	var slots := row_slots(m, r, d)
	var lead := _pack_leader(size)                          # Torment II: the first member is an elite
	var next := 0                                           # the next free slot
	var stood := PackedVector2Array()                       # the slots taken
	var uids := PackedInt32Array()
	var made := 0
	for k in m:
		if (capped and sw.n >= foe_cap()) or sw.full(): break
		var n0 := sw.n
		if next < slots.size():
			var i := _supply_foe(kinds[k], pp + slots[next], 1 if lead else -1)
			if i < 0: continue
			if lead:
				lead = false
				_elite_pack_note()
			sw.set_pos(i, pp + slots[next])
			sw.shroud(i, slots[next])
			stood.append(slots[next])
			uids.append(sw.uid[i])
			next += 1
		elif _pack_offscreen(d, kinds[k], 1 if lead else -1) < 0:
			continue
		elif lead:
			lead = false
			_elite_pack_note()
		made += 1
		if sw.n > n0 + 1:                                   # spawn_foe added a mirrored-season twin, at index n0 + 1
			var tw := n0 + 1
			if next < slots.size():
				sw.set_pos(tw, pp + slots[next])
				sw.shroud(tw, slots[next])
				stood.append(slots[next])
				uids.append(sw.uid[tw])
				next += 1
			elif on_screen(sw.pos[tw]):                     # no free slot and on screen beside its sibling: the off-screen path
				var q := _pack_point(d)
				if on_screen(q):
					sw.remove(tw)                           # the last foe added: nothing swaps into its place
				else:
					sw.set_pos(tw, q)
					sw.prev[tw] = q
	if not uids.is_empty():
		var e := _row_edge(d)
		var u := (open_poly[(e + 1) % 4] - open_poly[e]).normalized()      # along the row's edge; the tear's ends lie on it
		var nu := u.orthogonal()
		var lo := INF
		var hi := -INF
		var c_lo := INF
		var c_hi := -INF
		for off in stood:
			lo = minf(lo, off.dot(u))
			hi = maxf(hi, off.dot(u))
			c_lo = minf(c_lo, off.dot(nu))
			c_hi = maxf(c_hi, off.dot(nu))
		var tr := Tear.new()
		var mid := nu * (c_lo + c_hi) * 0.5                 # between the ranks (on the one rank's line when there is one)
		tr.a = u * (lo - r) + mid
		tr.b = u * (hi + r) + mid
		tr.born = t
		tr.lift = t + (hold if hold >= 0.0 else hold_s())
		tr.uids = uids
		tears.append(tr)
		metrics.row_foes += uids.size()
	return made

## Where a row of n bodies of radius r stands for a pack coming from dir: offsets from pp; empty means it lands off screen.
##  - The edge (_row_edge): the open view's top or bottom edge in landscape, its left or right edge in portrait, whichever's
##    outward normal is nearer dir.
##  - The line: that edge moved GATHER_IN inward, used from ROW_CORNER inside where it meets the open view's sides (on the
##    landscape bottom edge only its middle OPEN_MID). Slots stand s = 2r + ROW_GAP apart, at most floor(L / s) + 1 on a line of
##    length L, centred where the ray from the hero along dir meets the line (the line's end on dir's side when it misses),
##    then shifted to fit.
##  - A slot nearer than s to a standing shrouded member is skipped. What is skipped or does not fit stands in a second rank,
##    s nearer the edge, by the same rules, but only where a member's whole body stays inside the open view: its centre at
##    least r inside the edge (R3: never into the top HUD row or the bottom thumb band; with GATHER_IN 30 only bodies of r 8 or
##    less had one; at 52, r 16 or less have one: GATHER_IN >= 3r + 6). Whatever still does not fit is left out.
##  - Any slot nearer the hero than HERO_CLEAR (a narrow window) empties the result.
## Every slot lies inside the view, within view_r of the hero, so the far-ring recycle (_step_foes, past view_r + 280) never
## takes a shrouded member.
func row_slots(n: int, r: float, dir: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if n <= 0 or open_poly.size() != 4: return out
	var d := dir.normalized()
	if d == Vector2.ZERO: d = Vector2.RIGHT
	var P := open_poly
	var e := _row_edge(d)
	var A := P[e]
	var B := P[(e + 1) % 4]
	var u := (B - A).normalized()
	var no := _open_normal(e)
	var s := 2.0 * r + ROW_GAP
	var stand := PackedVector2Array()
	for i in sw.n:
		if (sw.flags[i] & Swarm.F_SHROUD) != 0: stand.append(sw.off[i])
	var near2 := (s - 0.01) * (s - 0.01)                   # "within s": a member exactly s away (the rank behind) stands clear
	var left := n
	for rank in 2:
		if left <= 0: break
		var depth := gather_in - s * rank                   # how far inside the open edge this rank's centres stand
		if rank > 0 and depth < r: break                    # R3: a second rank only where a whole body stays inside the open view
		var o := A - no * depth                             # a point of this rank's line
		var ta := _line_hit(o, u, P[(e + 3) % 4], A)        # where it meets the open view's side at A, and the side at B
		var tb := _line_hit(o, u, B, P[(e + 2) % 4])
		var lo := ta + ROW_CORNER
		var hi := tb - ROW_CORNER
		if e == 2:                                          # the landscape bottom edge (portrait never takes it): between the thumbs
			var mid := (ta + tb) * 0.5
			lo = maxf(lo, mid - (tb - ta) * OPEN_MID * 0.5)
			hi = minf(hi, mid + (tb - ta) * OPEN_MID * 0.5)
		if hi < lo: continue
		var m := mini(left, floori((hi - lo) / s) + 1)
		var dn := d.dot(no)
		var dist := o.dot(no)                               # how far the line is from the hero
		var tc := hi if d.dot(u) >= 0.0 else lo             # the ray misses the line: its end on dir's side
		if dn > 0.0001 and dist > 0.0: tc = (d * (dist / dn) - o).dot(u)
		var half := (m - 1) * s * 0.5
		tc = clampf(tc, lo + half, hi - half)
		for j in m:
			var q := o + u * (tc - half + s * j)
			var free := true
			for p in stand:
				if q.distance_squared_to(p) < near2:
					free = false
					break
			if free:
				out.append(q)
				left -= 1
	for q in out:
		if q.length() < HERO_CLEAR: return PackedVector2Array()
	return out

## The open view's edge (open_poly[e] -> open_poly[e + 1]) a row from dir d stands on: top (0) or bottom (2) in landscape, right
## (1) or left (3) in portrait, whichever's outward normal has the larger dot product with d (the first on a tie).
func _row_edge(d: Vector2) -> int:
	var e := 1 if view_portrait() else 0
	if _open_normal(e + 2).dot(d) > _open_normal(e).dot(d): e += 2
	return e

## The outward unit normal of open_poly's edge e (open_poly[e] -> open_poly[e + 1]), whichever way the corners wind.
func _open_normal(e: int) -> Vector2:
	var P := open_poly
	var a := P[e]
	var ed := P[(e + 1) % 4] - a
	var nrm := Vector2(ed.y, -ed.x).normalized()
	if nrm.dot(a - (P[0] + P[1] + P[2] + P[3]) * 0.25) < 0.0: nrm = -nrm
	return nrm

## How far along the line o + u * x the line through p and q crosses it (p's projection onto it when the two are parallel).
static func _line_hit(o: Vector2, u: Vector2, p: Vector2, q: Vector2) -> float:
	var ed := q - p
	var den := u.cross(ed)
	if absf(den) < 1.0e-6: return (p - o).dot(u)
	return (p - o).cross(ed) / den

## A tear's phase: x opens 0 -> 1 over TEAR_OPEN from born; y closes 0 -> 1 over TEAR_CLOSE from lift, and is 0 before it.
func tear_phase(tr: Tear) -> Vector2:
	var x := clampf((t - tr.born) / TEAR_OPEN, 0.0, 1.0)
	var y := 0.0 if t < tr.lift else clampf((t - tr.lift) / TEAR_CLOSE, 0.0, 1.0)
	return Vector2(x, y)

## Every tick, whatever else waits (a Lockdown, the boss): from a tear's lift its living members still shrouded lift (lift_foe);
## a tear whose close is done (tear_phase y 1) is dropped.
func _step_rows(_dt: float) -> void:
	for k in range(tears.size() - 1, -1, -1):
		var tr := tears[k]
		if t < tr.lift: continue
		for u in tr.uids:
			var i := sw.index_of(u)
			if i >= 0 and sw.hp[i] > 0.0 and (sw.flags[i] & Swarm.F_SHROUD) != 0: lift_foe(i)
		if tear_phase(tr).y >= 1.0: tears.remove_at(k)

func _roll_pack_dir() -> Vector2:
	if vel.length() > 10.0 and rng.randf() < AHEAD_SHARE: return vel.normalized()
	return front_dir

func _step_supply(dt: float) -> void:
	if t >= _front_t:
		_front_t += 20.0
		if _front_t <= t: _front_t = t + 20.0             # overdue after a pause: once, then from now (R32)
		front_dir = front_dir.rotated(deg_to_rad(rng.randf_range(50.0, 130.0)) * (1.0 if rng.randf() < 0.5 else -1.0))
	if mode != "pinnacle" and not boss_spawned and director.phase != Director.Phase.RELAX and sw.n < alive_target():
		_floor_t -= dt
		if _floor_t <= 0.0:
			_floor_t = PACK_GAP
			var pack_n := rng.randi_range(PACK_MIN, PACK_MAX)
			if rows_now(): spawn_row(pack_n, front_dir)
			else: spawn_pack(pack_n, front_dir)

## Foes left far behind a moving hero hold the cap and no new pack comes: every STRAGGLE_SWEEP seconds one that was
## already outside the view (plus the margin) at the last sweep is moved to a spot just past the edge ahead of the hero.
func _step_stragglers(dt: float) -> void:
	_straggle_t -= dt
	if _straggle_t > 0.0: return
	_straggle_t = STRAGGLE_SWEEP
	var moved := 0
	for i in sw.n:
		var f := sw.flags[i]
		if (f & (STRAGGLE_SKIP | Swarm.F_SHROUD)) != 0 or sw.hp[i] <= 0.0: continue     # a shrouded foe holds its offset from the hero
		if on_screen(sw.pos[i], STRAGGLE_MARGIN):
			if (f & Swarm.F_STRAY) != 0: sw.flags[i] = f & ~Swarm.F_STRAY
			continue
		if (f & Swarm.F_STRAY) == 0:
			sw.flags[i] = f | Swarm.F_STRAY
			continue
		if moved >= STRAGGLE_MAX or champ_uids.has(sw.uid[i]): continue
		var d := (vel if vel.length() > 20.0 else front_dir).normalized().rotated(deg_to_rad(rng.randf_range(-70.0, 70.0)))
		var p := offscreen_point(d, 30.0)
		if on_screen(p): continue
		sw.set_pos(i, p)
		sw.prev[i] = p
		sw.kb[i] = Vector2.ZERO
		sw.flags[i] = f & ~Swarm.F_STRAY
		moved += 1

## The one switch (R8, R32): a Lockdown running, or the calm after one was broken (R14). While it holds, the normal spawner
## (the trickle, packs, singles, the alive floor, the straggler sweep, the 40 s swarm, champions), Hunter packs and new seals
## wait, and the spawn accumulator does not fill; a schedule that fell due meanwhile fires once after, then runs from then.
## 0.13 goal 2: the one exception is the rate path at LOCK_SUPPLY while a Lockdown runs in Acts II-V (_spawn).
func spawner_paused() -> bool:
	return lockdown.paused()

## Lockdown start times on the run clock: Act I once, the other acts twice; campaign (the Daily Rift too) and atlas only.
func lockdown_times() -> Array[float]:
	var times: Array[float] = []
	if mode == "campaign" or mode == "atlas":
		if stage > 0: times.append(270.0)
		times.append(390.0)
		if rule(3):                                 # Torment III: a third Lockdown, before the others
			times.append(180.0 if stage > 0 else 270.0)
			times.sort()
	return times

## The normal supply unless spawner_paused(); while a Lockdown runs in Acts II-V, its rate path alone at LOCK_SUPPLY (0.13 goal 2);
## the act boss comes on time regardless (R35).
func _spawn(dt: float) -> void:
	_decay_kill_rate(dt)
	if not spawner_paused(): _spawn_supply(dt)
	elif lockdown.active and stage >= 1 and t >= PACK_T: _rate_path(dt, LOCK_SUPPLY)
	if (mode == "campaign" or mode == "atlas") and not boss_spawned and t >= Content.STAGE_TIME:
		bosses.spawn_stage_boss(has_mod("twinned"))

func _spawn_supply(dt: float) -> void:
	if t < PACK_T or mode == "pinnacle":
		spawn_acc += spawn_rate() * dt
		while spawn_acc >= 1.0:
			spawn_acc -= 1.0
			if sw.n < foe_cap():
				_supply_foe(_pick_type())
	else:
		_step_supply(dt)
		_step_stragglers(dt)
		_rate_path(dt, 1.0)
	if mode != "pinnacle" and not boss_spawned and t >= swarm_t:
		swarm_t += 40.0
		if swarm_t <= t: swarm_t = t + 40.0               # overdue after a pause: once, then from now (R32)
		for k in 22:
			var a := TAU * k / 22.0
			spawn_foe(Content.E.RUNNER, edge_point(Vector2(cos(a), sin(a)), 40.0))
	if (mode == "campaign" or mode == "atlas") and not boss_spawned and champions_met < 2 and t >= Content.STAGE_TIME * (champions_met + 1) / 3.0:
		_spawn_champion()

## The rate path (from PACK_T): the accumulator fills at k x spawn_rate() (k 1, or LOCK_SUPPLY in a Lockdown's wave); PACK_SHARE
## of its foes arrives as packs drawn from it, so the total a second still equals k x spawn_rate().
func _rate_path(dt: float, k: float) -> void:
	spawn_acc += spawn_rate() * k * dt
	while true:
		if _pack_next == 0:
			_pack_next = rng.randi_range(PACK_MIN, PACK_MAX) if rng.randf() < PACK_ROLL else -1
		var need := float(maxi(_pack_next, 1))
		if spawn_acc < need: break
		spawn_acc -= need
		if _pack_next > 0:
			var d := _roll_pack_dir()
			supply_pack_foes += spawn_row(_pack_next, d) if rows_now() else spawn_pack(_pack_next, d)
		elif rows_now():
			if spawn_row(1, _roll_pack_dir()) > 0: supply_single_foes += 1      # 0.13 goal 1: a single stands in a tear too (a row of one)
		elif sw.n < foe_cap() and _supply_foe(_pick_type()) >= 0: supply_single_foes += 1
		_pack_next = 0

## Rift Champions: a mid-boss at each third of an act. A giant twin-affix elite with an escort; it
## pays out a burst of experience, pulls every crystal in, and counts toward the unlock track.
var new_unlocks: Array = []        # weapon ids earned by this run (shown on the end screen)
var opened: Array = []             # what else this run opened, by name: the next act, the endgame modes, a Torment tier
var champions_met := 0
var champions_slain := 0
var champ_uids: Array[int] = []
const CHAMP_NAMES := ["Gorehowl the Unbroken", "Ashmaw, Hunger of the Rift", "Skarn the Many-Scarred", "Vexa Hollowcrown", "The Pale Warden", "Mordrath Rimebound"]
func _spawn_champion() -> void:
	champions_met += 1
	var kind: int = [Content.E.BRUTE, Content.E.CHARGER][champions_met % 2]
	var at := ring_point(60.0)
	var i := spawn_foe(kind, at, 1, 0, 9.0 + 5.0 * champions_met)
	if i < 0: return
	sw.affix[i] |= _roll_affix() | Content.Aff.SHIELDED
	sw.rad[i] *= 1.7
	sw.dmg[i] *= 1.3
	champ_uids.append(sw.uid[i])
	for k in 6 + 3 * champions_met:
		spawn_foe(Content.E.GRUNT if k % 3 != 0 else Content.E.RUNNER, at + Vector2(randf_range(-70, 70), randf_range(-70, 70)), 0)
	banner.emit(CHAMP_NAMES[(stage * 2 + champions_met - 1) % CHAMP_NAMES.size()], "A Rift Champion hunts you.", Color("ffb02e"))
	shake = maxf(shake, 0.5)
	Sfx.play("boss")

func _pick_type() -> int:
	var r := rng.randf()
	var t := rt()                                   # the foe mix follows the act's pace
	var a := 0.0
	var pb := 0.0 if t < 35.0 else minf(0.12, (t - 35.0) / 800.0)
	var pr := 0.0 if t < 10.0 else minf(0.28, (t - 10.0) / 320.0 + 0.05)
	var ps := 0.0 if t < 45.0 else minf(0.09, (t - 45.0) / 900.0 + 0.02)
	var psp := 0.0 if t < 30.0 else minf(0.08, (t - 30.0) / 900.0 + 0.02)
	var pc := 0.0 if t < 60.0 else minf(0.07, (t - 60.0) / 1000.0 + 0.02)
	if mode == "rift":
		pb += 0.05; ps += 0.03; pc += 0.03
	a += pb
	if r < a: return Content.E.BRUTE
	a += pr
	if r < a: return Content.E.RUNNER
	a += ps
	if r < a: return Content.E.SPITTER
	a += psp
	if r < a: return Content.E.SPLITTER
	a += pc
	if r < a: return Content.E.CHARGER
	return Content.E.GRUNT

## --- the visible area: a convex ground polygon relative to pp (set by the view; the 16:9 default until it does)
## Replaces the polygon; fewer than 4 points or a zero area (a camera glitch) is ignored and the last good one kept. The open
## view (open_poly) becomes its share cut: the sides from OPEN_TOP of the way down to OPEN_BOTTOM short of the bottom.
func set_view(poly: PackedVector2Array) -> void:
	if not _poly_ok(poly): return
	var c := Vector2.ZERO
	for q in poly: c += q
	c /= float(poly.size())
	var ns := PackedVector2Array()
	for i in poly.size():
		var a := poly[i]
		var e := poly[(i + 1) % poly.size()] - a
		var n := Vector2(e.y, -e.x).normalized()
		if n.dot(a - c) < 0.0: n = -n                    # outward, whichever way the corners wind
		ns.append(n)
	view_poly = poly
	_view_n = ns
	open_poly = PackedVector2Array([poly[0].lerp(poly[3], OPEN_TOP), poly[1].lerp(poly[2], OPEN_TOP), poly[1].lerp(poly[2], 1.0 - OPEN_BOTTOM),
		poly[0].lerp(poly[3], 1.0 - OPEN_BOTTOM)])

## Replaces the open view (a view that knows its HUD and thumb bands better than set_view's shares); a bad polygon is ignored.
## A view gives the screen under whatever text stands in the top band (main feeds it Hud.band_foot), so rows and breaches
## stand under a banner, a subtitle or a tip, never behind it (R12, 0.13 final review). The sim knows only this polygon.
func set_open_view(poly: PackedVector2Array) -> void:
	if _poly_ok(poly): open_poly = poly

## Is the ground point p (world coordinates) at least `margin` inside the open view? True with no open view (no 4 points).
## ns: open_normals(), when the caller checks many points against one open view.
func in_open(p: Vector2, margin: float = 0.0, ns: PackedVector2Array = PackedVector2Array()) -> bool:
	if open_poly.size() != 4: return true
	if ns.size() != 4: ns = open_normals()
	var q := p - pp
	for e in 4:
		if (q - open_poly[e]).dot(ns[e]) > -margin: return false
	return true

## The open view's four outward unit normals, edge e = open_poly[e] -> open_poly[e + 1] (_open_normal).
func open_normals() -> PackedVector2Array:
	var ns := PackedVector2Array()
	if open_poly.size() != 4: return ns
	for e in 4: ns.append(_open_normal(e))
	return ns

## At least 4 points and an area: a camera glitch gives neither.
static func _poly_ok(poly: PackedVector2Array) -> bool:
	if poly.size() < 4: return false
	var area := 0.0
	for i in poly.size():
		area += poly[i].cross(poly[(i + 1) % poly.size()]) * 0.5
	return absf(area) >= 1.0

## The view's long axis: true when view_poly's bounding box is taller than it is wide (portrait); landscape with no view.
func view_portrait() -> bool:
	if view_poly.size() < 3: return false
	var lo := view_poly[0]
	var hi := view_poly[0]
	for q in view_poly:
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return (hi.y - lo.y) > (hi.x - lo.x)

## Is the ground point p (world coordinates) inside the visible area grown by margin?
func on_screen(p: Vector2, margin: float = 0.0) -> bool:
	var q := p - pp
	for i in view_poly.size():
		if (q - view_poly[i]).dot(_view_n[i]) > margin: return false
	return true

## Where the ray from pp along dir leaves the visible area, then `extra` units past the exited edge's line (the point
## is moved along dir by extra / dot(dir, edge normal), the dot floored at 0.25 so a grazing ray cannot fling it away).
## dir need not be unit length; a zero dir picks a random direction. Returns a world point.
func edge_point(dir: Vector2, extra: float = 30.0) -> Vector2:
	var d := dir.normalized()
	if d == Vector2.ZERO:
		var a := rng.randf() * TAU
		d = Vector2(cos(a), sin(a))
	var best_t := INF
	var best_n := d
	for i in view_poly.size():
		var n := _view_n[i]
		var dn := d.dot(n)
		if dn <= 0.0001: continue                         # moving parallel to or away from this edge
		var t := (view_poly[i] - Vector2.ZERO).dot(n) / dn  # the ray's origin is pp, so the edge line's distance is a.n
		if t > 0.0 and t < best_t:
			best_t = t
			best_n = n
	if best_t == INF:                                     # the hero is outside the polygon (a glitched view): fall back to a circle
		return pp + d * (view_r + extra)
	return pp + d * (best_t + extra / maxf(d.dot(best_n), 0.25))

## A walkable point just past the visible area. If the passable search drags it back on screen (a lake at the edge),
## it keeps looking farther out along the same direction, so a spawn is never visible; failing that the nearest walkable
## point is returned (the terrain is padded 260 units past the screen, so that only happens on a map-edge lake).
func ring_point(extra: float = 30.0) -> Vector2:
	var a := rng.randf() * TAU
	return offscreen_point(Vector2(cos(a), sin(a)), extra)

## A passable point past the visible area along dir (edge_point plus jitter), inside the arena. If the walkable point is
## on screen (a lake at the edge, a cliff), it looks farther out along dir, 24 units a step, so nothing lands in view.
func offscreen_point(dir: Vector2, extra: float = 30.0, jitter: Vector2 = Vector2.ZERO) -> Vector2:
	var p := _fit_point(edge_point(dir, extra) + jitter)
	var k := 0
	while on_screen(p) and k < 8:
		k += 1
		p = _fit_point(edge_point(dir, extra + 24.0 * k) + jitter)
	return p

func _fit_point(p: Vector2) -> Vector2:
	if arena_r > 0.0 and p.length() > arena_r:
		p = p.normalized() * (arena_r - 30.0)
	if terrain != null and not terrain.passable(p):
		p = terrain.nearest_passable(p)
	return p

## Spawns a foe. elite: -1 roll, 0 never, 1 always. Returns the swarm index or -1.
func spawn_foe(k: int, at: Vector2 = Vector2.INF, elite: int = -1, extra_flags: int = 0, hp_m: float = 1.0) -> int:
	var e: Dictionary = Content.ENEMIES[k]
	var p := at if at != Vector2.INF else ring_point()
	if terrain != null and at != Vector2.INF and (extra_flags & (Swarm.F_BOSS | Swarm.F_HERALD)) == 0:
		p = terrain.nearest_passable(p)
	var el := false
	if elite == 1:
		el = true
	elif elite == -1 and k != Content.E.MINI and k != Content.E.RUNNER and rt() >= 35.0:
		var ch := 0.025 * (3.0 if has_mod("elite") else 1.0) * (1.6 if mode == "rift" else 1.0)
		el = rng.randf() < ch
	var af := 0
	if el:
		af = _roll_affix()
		if mode == "rift" or (mode == "atlas" and int(node.tier) >= 4):
			af |= _roll_affix()
	var h := float(e.hp) * hp_mult() * (ELITE_LIFE if el else 1.0) * hp_m
	var s := float(e.spd) * spd_mult() * randf_range(0.92, 1.08) * (1.4 if (af & Content.Aff.HASTED) else 1.0)
	var r := float(e.r) * (1.35 if el else 1.0)
	var d := float(e.dmg) * (1.4 if el else 1.0)
	var fl := extra_flags | (Swarm.F_ELITE if el else 0)
	var i := sw.add(k, p, h, s, r, d, float(e.xp), fl, af)
	if i >= 0 and el and season == "mirrored" and (extra_flags & Swarm.F_EVENT) == 0 and not sw.full():
		sw.add(k, p + Vector2(20, 0), h, s, r, d, float(e.xp), fl, af)
	return i

func _roll_affix() -> int:
	var pool := [Content.Aff.HASTED, Content.Aff.SHIELDED]
	if rt() >= 40.0 or stage >= 1: pool.append(Content.Aff.VOLATILE)
	if rt() >= 70.0 or stage >= 2: pool.append(Content.Aff.VAMPIRIC)
	if rt() >= 90.0 or stage >= 2: pool.append(Content.Aff.ARCANE)
	return pool[rng.randi_range(0, pool.size() - 1)]

# ================================================================= the shroud and the charge (0.13, goal 1)
## A pack lands as a row at the screen's edge, its members shrouded (Swarm.shroud): each rides its landing offset from the hero,
## cannot be targeted, hit or caught by anything the hero does (Swarm.NO_TARGET), deals no contact damage and does not act (a
## role foe waits: _step_threats). hold_s() after it lands the row lifts (lift_foe): each member charges straight at the hero at
## charge_k() x its speed for CHARGE_T s, or until it touches the hero (Swarm.step_move), then takes its kind's AI.
const HOLD := 3.0
const CHARGE_K := 1.2
const CHARGE_T := 2.0

## How long a row stands shrouded before it lifts.
func hold_s() -> float:
	return 1.5 if rule(6) else HOLD

## The lift's charge speed, x a member's own (_step hands it to the swarm each tick).
func charge_k() -> float:
	return 1.8 if rule(6) else CHARGE_K

## The first walkable point (passable, and clear of solid props for a body of radius body_r) from p toward `toward`, half a
## cell at a time; `toward` itself (or the passable point nearest it) if there is none. Lockdown._inner's walk.
func walkable_toward(p: Vector2, toward: Vector2, body_r: float) -> Vector2:
	var T := terrain
	if T == null: return p
	var v := toward - p
	var ln := v.length()
	var d := v / ln if ln > 0.001 else Vector2.ZERO
	var x := 0.0
	while x <= ln:
		var q := p + d * x
		if T.passable(q) and (body_r <= 0.0 or T.props_clear(q, body_r)): return q
		x += Terrain.CELL * 0.5
	return toward if T.passable(toward) else T.nearest_passable(toward)

## Lifts shrouded foe i. One standing where it cannot stand (deep water, a cliff, inside a solid prop) first moves to walkable
## ground toward the hero. A Firebrand charges with its own charge at once, its wind-up over (the closing tear was the
## warning); every other foe charges the hero for CHARGE_T.
func lift_foe(i: int) -> void:
	if i < 0 or i >= sw.n: return
	var p := sw.pos[i]
	var r := sw.rad[i]
	if terrain != null and not (terrain.passable(p) and terrain.props_clear(p, r)):
		p = walkable_toward(p, pp, r)
		sw.set_pos(i, p)
	if (sw.flags[i] & Swarm.F_FIREBRAND) != 0:
		sw.lift(i, 0.0)
		sw.set_dir(i, (pp - p).normalized())
		sw.set_ai(i, 1, 0.0)
	else:
		sw.lift(i, CHARGE_T)
	if rule(6): _rule_note(6)

# ================================================================= threats (an act's last third)
## From threat_t() on the run clock, the act's open threats (Content.THREATS, by act) give foes of the existing kinds a role
## (Swarm F_WARDEN, F_MORTAR, F_HUNTER, F_FIREBRAND). Each is telegraphed, and nothing hurts from off screen:
##  - Warden: an elite brute; every WARD_PULSE s the foes within WARD_R of it take x Swarm.WARD_TAKEN damage for WARD_HOLD s.
##  - Mortar: a spitter that, while it is on screen, lobs MORTAR_SHELLS circles at where the hero will be, landing on screen.
##  - Hunters: HUNTER_N runners in a V just past the edge ahead, running to a point HUNTER_AHEAD ahead of the hero, then homing.
##  - Firebrand: a charger whose charge leaves a burning line that blocks the hero.
##  - the closing seal (Director): a ring on the hero that arms, shrinks, then slams its whole disc, with a gap to step out through.
## Newly supplied foes take a role (_supply_foe); Hunter packs come on their own clock. Bosses and champions never take a
## role and are never warded; the pinnacle (the Herald's arena) has no Warden and no seal (R27).
## Task 8: more of each (Task 4's values left the bot unhurt: it killed most role foes as they arrived, and the mid bot won
## 58 of 60 runs): Wardens 3 alive, one per 25 s (2, 40); Mortars 6 (4), a volley of 5 shells (3) every 3 s (4.5), each
## shell x3 the Mortar's damage (x1.6); Hunter packs of 9 (7) every 25 s (35); Firebrands 5 (3); the seal's band 18% of max
## life a second (12%).
const THREAT_T := 300.0
const THREAT_T_ACT1 := 320.0
const THREAT_T_RULE := 210.0          # Torment I (rule 1): the threats come sooner
const THREAT_T_RULE_ACT1 := 230.0
const WARD_R := 120.0
const WARD_PULSE := 0.5
const WARD_HOLD := 0.6
const WARDEN_MAX := 3
const WARDEN_GAP := 25.0            # at most one new Warden per WARDEN_GAP s
const MORTAR_MAX := 6
## Seconds between plays of a cue that a crowd of Mortars or Firebrands would stack into noise (cosmetic, cue_ok).
const CUE_GAP := {"tele_mortar": 0.4, "tele_firebrand": 0.5}
const MORTAR_GAP := 3.0             # seconds between a Mortar's volleys (its ai_t)
const MORTAR_FIRST := 1.0           # a new Mortar's first volley comes this long after it is first on screen
const ELITE_LIFE := 5.0             # an elite foe's life multiplier (spawn_foe)
## Life a foe gains when it takes the role (sw.scale_hp, once: a foe cannot take a role twice). A Warden keeps its elite's life.
## Act I's Hunter keeps x1 (a first run must not get harder; closed-test ruling R8): its x3 starts in Act II.
const ROLE_LIFE := {"mortar": 5.0, "firebrand": 5.0, "hunter": 3.0}
const HUNTER_LIFE_ACT1 := 1.0
const MORTAR_SHELLS := 5
const MORTAR_R := 55.0
const MORTAR_ARM := 1.2
const MORTAR_LEAD := 1.2            # aimed at pp + vel * MORTAR_LEAD ...
const MORTAR_SPREAD := 40.0         # ... +- this on each axis
const MORTAR_K := 3.0               # a shell's damage, x the Mortar's own
const HUNTER_N := 9
const HUNTER_EVERY := 25.0
const HUNTER_AHEAD := 200.0
const HUNTER_SPACE := 34.0          # between ranks of the V
const HUNTER_HALF := deg_to_rad(35.0)     # the V's half-angle
const HUNT_T := 5.0                 # a Hunter homes after this long even if it never reached its waypoint
const FIREBRAND_MAX := 5
const FIRE_W := 36.0
const FIRE_LIFE := 4.0
const FIRE_ARM := 0.3
const SEAL_R0 := 340.0
const SEAL_R1 := 80.0
const SEAL_BAND := 40.0
const SEAL_ARM := 1.0               # harmless while it arms (drawn), then it shrinks
const SEAL_SHRINK := 6.0            # seconds from SEAL_R0 to SEAL_R1
const SEAL_SLAM := 1.0              # then the whole disc inside SEAL_R1 bites for this long (R29)
const SEAL_GAP := deg_to_rad(50.0)  # the gap's full width
const GAP_CORE := 20.0              # a ring's gap is clear only this far out of its centre and beyond (R29)
const FIRE_COL := Color(1.0, 0.62, 0.12)  # the Firebrand's line: amber, apart from the seal's warning red
const SEAL_PCT := 0.18              # of max life a second in the band (a share of the hero's life: unscaled)
const MORTAR_TAG := "a Mortar's shell"
const FIRE_TAG := "a Firebrand's flames"
const SEAL_TAG := "the closing seal"
const SEAL_COL := Color(0.62, 0.36, 1.0)  # the seal's own violet, apart from the Lockdown ring's and the Mortar's warning red (Content.WARN)
const SEAL_POST_R := 13.0                 # the seal's gap-end posts (FX3D and WorldView draw them)
## Each threat role's own colour, apart from each other (dE00 >= 15) and from the seal, the ward ring (Content.WARN), the
## elite auras and the stagger mark (>= 10): the aura and the icon take it (Overlay3D, WorldView3D).
const ROLE_COL := {"warden": Color("2fd6c8"), "mortar": Color("ff5fc8"), "firebrand": Color("ff7a1a"), "hunter": Color("9be03a")}
const HUNTER_ALERT_T := 3.0               # how long after a pack comes the HUD points at it while it is off screen
const SEAL_JITTER := deg_to_rad(15.0)     # how far the gap may turn off the view's long axis
const ROLE_FLAGS := Swarm.F_WARDEN | Swarm.F_MORTAR | Swarm.F_HUNTER | Swarm.F_FIREBRAND
const ROLE_NEVER := Swarm.BOSSES | Swarm.F_ALLY
const THREAT_NOTE := {"warden": "A Warden shields the foes around it: kill it first", "mortar": "Mortar shells: step out of the circles",
	"hunter": "Hunters cut across your path", "firebrand": "Firebrands leave burning lines", "seal": "The rift seals around you: leave through the gap"}
var role_uids: Array[int] = []      # Wardens, Mortars and Firebrands (their roles act each tick); the overlay draws the Wardens' wards
var _ward_t := 0.0
var _warden_next := 0.0
var _hunter_next := 0.0
var _hunter_packs: Array = []       # each pack's member uids, in the order they came (the first living one wears the icon)
var _hunter_came := -1.0e9          # t when the newest pack came
var _mortar_new := {}               # Mortar uid -> true until it has been on screen (its first volley waits for that)
var _fire_from := {}                # Firebrand uid -> where its charge began
var _fire_wound := {}               # Firebrand uid -> true while it winds up (ai_s 1): its cue plays once per wind-up
var _cue_at := {}                   # cue name -> t of its last play (CUE_GAP)

func threat_t() -> float:
	if rule(1): return THREAT_T_RULE_ACT1 if stage == 0 else THREAT_T_RULE
	return THREAT_T_ACT1 if stage == 0 else THREAT_T

func threat_open(id: String) -> bool:
	if t < threat_t() or not Content.THREATS.has(id): return false
	if mode == "pinnacle" and (id == "warden" or id == "seal"): return false
	if id == "seal" and rule(5): return true            # Torment V: seals close in every act
	return stage >= int(Content.THREATS[id].act)

func threats_open() -> Array[String]:
	var out: Array[String] = []
	for id in Content.THREATS:
		if threat_open(id): out.append(id)
	return out

## A foe of the normal supply (the trickle, the rate path's singles and its packs, the alive floor, a Lockdown's waves);
## from PACK_T (not in the pinnacle, which keeps 0.11.8's supply) it carries SUPPLY_XP of its experience, and from
## threat_t it may take a role.
func _supply_foe(k: int, at: Vector2 = Vector2.INF, elite: int = -1) -> int:
	var i := spawn_foe(k, at, elite)
	if i >= 0 and t >= PACK_T and mode != "pinnacle": sw.xp[i] *= SUPPLY_XP
	if i >= 0 and t >= threat_t(): _assign_role(i)
	return i

## Brutes become Wardens (WARDEN_MAX alive, one per WARDEN_GAP s), spitters Mortars (under MORTAR_MAX), chargers
## Firebrands (under FIREBRAND_MAX), each while the act has that threat open (R26).
func _assign_role(i: int) -> void:
	match sw.kind[i]:
		Content.E.BRUTE:
			if t >= _warden_next and threat_open("warden") and role_count(Swarm.F_WARDEN) < WARDEN_MAX and make_warden(i):
				_warden_next = t + WARDEN_GAP
		Content.E.SPITTER:
			if threat_open("mortar") and role_count(Swarm.F_MORTAR) < MORTAR_MAX: make_mortar(i)
		Content.E.CHARGER:
			if threat_open("firebrand") and role_count(Swarm.F_FIREBRAND) < FIREBRAND_MAX: make_firebrand(i)

## Wardens, Mortars or Firebrands alive with `flag` (Hunters are not tracked).
func role_count(flag: int) -> int:
	var c := 0
	for u in role_uids:
		var i := _role_index(u)
		if i >= 0 and (sw.flags[i] & flag) != 0: c += 1
	return c

## The index of role foe u while it is alive, else -1.
func _role_index(u: int) -> int:
	var i := sw.index_of(u)
	return i if i >= 0 and i < sw.n and sw.uid[i] == u and sw.hp[i] > 0.0 else -1

func _role_ok(i: int, kind: int) -> bool:
	return i >= 0 and i < sw.n and sw.kind[i] == kind and (sw.flags[i] & (ROLE_NEVER | ROLE_FLAGS)) == 0 and not champ_uids.has(sw.uid[i])

## The role setters (R7: a Lockdown's Warden reuses make_warden). Each returns false when foe i cannot take the role:
## the wrong kind, a boss, a champion, an ally, or a role already. A Warden is an elite brute: one that was not an elite
## gets an elite's life (x ELITE_LIFE), size and damage (as spawn_foe gives them).
func make_warden(i: int) -> bool:
	if not _role_ok(i, Content.E.BRUTE): return false
	if (sw.flags[i] & Swarm.F_ELITE) == 0:
		sw.scale_hp(i, ELITE_LIFE)
		sw.rad[i] *= 1.35
		sw.dmg[i] *= 1.4
	sw.set_flags(i, sw.flags[i] | Swarm.F_ELITE | Swarm.F_WARDEN)
	role_uids.append(sw.uid[i])
	_threat_note("warden")
	return true

## A foe takes a role's life (ruling R11): an elite already has x ELITE_LIFE, so it ends with the larger of the two, not the product.
func _role_life(i: int, life: float) -> void:
	sw.scale_hp(i, maxf(1.0, life / ELITE_LIFE) if (sw.flags[i] & Swarm.F_ELITE) != 0 else life)

func make_mortar(i: int) -> bool:
	if not _role_ok(i, Content.E.SPITTER): return false
	_role_life(i, ROLE_LIFE.mortar)
	sw.set_flags(i, sw.flags[i] | Swarm.F_MORTAR)
	sw.set_ai(i, sw.ai_s[i], MORTAR_FIRST)
	_mortar_new[sw.uid[i]] = true
	role_uids.append(sw.uid[i])
	_threat_note("mortar")
	return true

func make_firebrand(i: int) -> bool:
	if not _role_ok(i, Content.E.CHARGER): return false
	_role_life(i, ROLE_LIFE.firebrand)
	sw.set_flags(i, sw.flags[i] | Swarm.F_FIREBRAND)
	sw.set_ai(i, sw.ai_s[i], 0.0)                     # no wait: its charge begins (Swarm.step_move) the first tick it is in range
	role_uids.append(sw.uid[i])
	_threat_note("firebrand")
	return true

## A Hunter: runner i runs to `waypoint` first (Swarm.step_move), then homes.
func make_hunter(i: int, waypoint: Vector2) -> bool:
	if not _role_ok(i, Content.E.RUNNER): return false
	sw.scale_hp(i, ROLE_LIFE.hunter if stage >= 1 else HUNTER_LIFE_ACT1)
	sw.set_flags(i, sw.flags[i] | Swarm.F_HUNTER)
	sw.set_dir(i, waypoint)
	sw.set_ai(i, 0, HUNT_T)
	return true

## A Hunter pack: HUNTER_N runners in a V whose point is just past the edge the hero walks toward (where it faces if it
## stands), its arms trailing farther out; each runs to its place in the V around pp + move_dir * HUNTER_AHEAD, then homes.
## A member that a lake or the arena would pull on screen is left out. Returns how many came.
func spawn_hunters() -> int:
	var md := vel.normalized() if vel.length() > 20.0 else face.normalized()
	if md == Vector2.ZERO: md = front_dir
	var side := md.orthogonal()
	var apex := edge_point(md, 40.0)
	var goal := pp + md * HUNTER_AHEAD
	var made := 0
	var pack := []
	for k in HUNTER_N:
		var rank := float((k + 1) / 2)
		var off := (md * cos(HUNTER_HALF) + side * (sin(HUNTER_HALF) * (1.0 if k % 2 == 1 else -1.0))) * (HUNTER_SPACE * rank)
		var p := _fit_point(apex + off)
		if on_screen(p) or sw.full(): continue
		var i := spawn_foe(Content.E.RUNNER, p, 0)
		if i >= 0 and make_hunter(i, goal + off):
			made += 1
			pack.append(sw.uid[i])
	if made > 0:
		for k in range(_hunter_packs.size() - 1, -1, -1):
			if _pack_lead(_hunter_packs[k]) < 0: _hunter_packs.remove_at(k)
		_hunter_packs.append(pack)
		_hunter_came = t
	return made

## The swarm index of a pack's first living member, -1 when none lives.
func _pack_lead(pack: Array) -> int:
	for u in pack:
		var i := _role_index(u)
		if i >= 0: return i
	return -1

## The swarm index of each living Hunter pack's first living member: the one that wears the pack's icon.
func hunter_leads() -> PackedInt32Array:
	var out := PackedInt32Array()
	for pack in _hunter_packs:
		var i := _pack_lead(pack)
		if i >= 0: out.append(i)
	return out

## Where the newest pack's lead is while it is off screen and at most HUNTER_ALERT_T have passed since the pack came
## (the HUD's arrow points there); Vector2.INF otherwise.
func hunter_alert() -> Vector2:
	if _hunter_packs.is_empty() or t - _hunter_came > HUNTER_ALERT_T: return Vector2.INF
	var i := _pack_lead(_hunter_packs[_hunter_packs.size() - 1])
	if i < 0 or on_screen(sw.pos[i]): return Vector2.INF
	return sw.pos[i]

## Each tick, after the foes move: a Hunter pack when one is due, then the roles act: the Wardens' ward pulse, Mortar
## volleys, Firebrand lines. Roles act whenever they exist (a Lockdown's Warden too); new roles and packs wait for threat_t,
## and no pack comes while spawner_paused(). A shrouded role foe is inactive: a Warden does not pulse, a Mortar counts as off
## screen (so its first volley comes MORTAR_FIRST after the lift), a Firebrand does not step.
func _step_threats(dt: float) -> void:
	if t >= _hunter_next and threat_open("hunter") and not spawner_paused():
		_hunter_next = t + HUNTER_EVERY
		if spawn_hunters() > 0:
			_threat_note("hunter")
			Sfx.play("tele_hunter")
	if role_uids.is_empty():
		return
	_ward_t -= dt
	var pulse := _ward_t <= 0.0
	if pulse: _ward_t = WARD_PULSE
	var k := role_uids.size() - 1
	while k >= 0:
		var u := role_uids[k]
		var i := _role_index(u)
		if i < 0:
			var j := sw.index_of(u)
			if j < 0 or j >= sw.n or sw.uid[j] != u:          # gone: forget it (one dying this tick is reaped first)
				role_uids.remove_at(k)
				_fire_from.erase(u)
				_fire_wound.erase(u)
				_mortar_new.erase(u)
			k -= 1
			continue
		var f := sw.flags[i]
		var shrouded := (f & Swarm.F_SHROUD) != 0
		if (f & Swarm.F_WARDEN) != 0:
			if pulse and not shrouded: _ward_pulse(i)
		elif (f & Swarm.F_MORTAR) != 0:
			var seen := not shrouded and on_screen(sw.pos[i])
			if _mortar_new.has(u):
				if not seen: sw.set_ai(i, sw.ai_s[i], MORTAR_FIRST)     # its first volley counts from the first time it is on screen
				else: _mortar_new.erase(u)
			if sw.ai_t[i] <= 0.0 and sw.freeze_t[i] <= 0.0 and seen: _mortar_volley(i)     # R12
		elif (f & Swarm.F_FIREBRAND) != 0 and not shrouded:
			_firebrand_step(i)
		k -= 1

## Warden wi wards every foe within WARD_R of it (not itself, other Wardens or bosses) for WARD_HOLD s.
func _ward_pulse(wi: int) -> void:
	var c := grid.query(sw.pos[wi], WARD_R, sw)
	var res := grid.results
	for q in c:
		var j := res[q]
		if j != wi and j < sw.n and (sw.flags[j] & Swarm.WARD_IMMUNE) == 0: sw.set_ward(j, WARD_HOLD)

## A Mortar's volley: MORTAR_SHELLS circles MORTAR_R across, aimed at where the hero will be (pp + vel * MORTAR_LEAD) +-
## MORTAR_SPREAD, drawn in toward the hero until they land on screen (R12); each bites once, when it arms (MORTAR_ARM).
func _mortar_volley(i: int) -> void:
	sw.set_ai(i, sw.ai_s[i], MORTAR_GAP)
	sw.atk_t[i] = t                                   # animation feed: it attacks
	var aim := pp + vel * MORTAR_LEAD
	for k in MORTAR_SHELLS:
		var at := aim + Vector2(rng.randf_range(-MORTAR_SPREAD, MORTAR_SPREAD), rng.randf_range(-MORTAR_SPREAD, MORTAR_SPREAD))
		var g := 0
		while not on_screen(at) and g < 12:
			at = pp + (at - pp) * 0.8
			g += 1
		if not on_screen(at): at = pp
		add_tele(0, at, MORTAR_R, MORTAR_ARM, 0.0, sw.dmg[i] * MORTAR_K, true, false, -1, Color(Content.WARN, 0.55), MORTAR_TAG)
	_threat_note("volley")
	if cue_ok("tele_mortar"): Sfx.play_at("tele_mortar", aim)

## True (and the time stamped) when the cue's CUE_GAP has passed since its last play, or when it has no gap.
func cue_ok(cue: String) -> bool:
	if not CUE_GAP.has(cue): return true
	if t - float(_cue_at.get(cue, -1.0e9)) < float(CUE_GAP[cue]): return false
	_cue_at[cue] = t
	return true

## A Firebrand's charge (Swarm.step_move: ai_s 2) runs from where it began to where it ends; then it leaves its line.
func _firebrand_step(i: int) -> void:
	var u := sw.uid[i]
	if sw.ai_s[i] == 1:                                # the wind-up (Swarm.step_move sets it; World only reads it)
		if not _fire_wound.has(u):
			_fire_wound[u] = true
			if on_screen(sw.pos[i]) and cue_ok("tele_firebrand"): Sfx.play_at("tele_firebrand", sw.pos[i])
	else:
		_fire_wound.erase(u)
	if sw.ai_s[i] == 2:
		if not _fire_from.has(u): _fire_from[u] = sw.pos[i]
	elif _fire_from.has(u):
		_fire_line(_fire_from[u], sw.pos[i], sw.dmg[i])
		_fire_from.erase(u)

## A burning line along a charge from a to b: anchored at b, where the charge stopped, pointing back along the path; made only
## when b and the end nearer the hero are on screen (R6). It burns a hero in it when it arms and each tick after, and blocks:
## a hero on the ground is pushed back out of it (_tele_block). It counts in metrics.threats under `note` (a Firebrand's,
## "line", is what the harness's lines per Firebrand reads; Cindermaw's ember trail counts apart, Bosses._tyrant_execute_step).
func _fire_line(a: Vector2, b: Vector2, dmg: float, note: String = "line") -> Tele:
	var ln := a.distance_to(b)
	if ln < 24.0: return null
	var near_end := a if a.distance_squared_to(pp) < b.distance_squared_to(pp) else b
	if not on_screen(b) or not on_screen(near_end): return null
	var z := add_tele(2, b, 0.0, FIRE_ARM, FIRE_LIFE, dmg, true, false, Content.El.FIRE, Color(FIRE_COL, 0.5), FIRE_TAG)
	z.dir = (a - b) / ln
	z.length = ln
	z.width = FIRE_W
	z.tk = z.tick                                     # the first burning tick comes a tick after the arming bite
	z.block = true
	z.iframes = false                                 # its ticks never shield the hero from other hits (R31)
	_threat_note(note)
	return z

## The closing seal (Director._step_seal): a ring centred where the hero stands, harmless while it arms (SEAL_ARM, drawn),
## then for SEAL_SHRINK s it shrinks from SEAL_R0 to SEAL_R1, its SEAL_BAND-wide band burning SEAL_PCT of max life a second
## (dmg per 0.5 s tick, unscaled, no i-frames), then for SEAL_SLAM s the whole disc inside SEAL_R1 burns (R29). Never inside
## its SEAL_GAP-wide gap, which faces along the screen's long axis (seal_gap_dir), past GAP_CORE from the centre.
func add_seal() -> Tele:
	var z := add_tele(1, pp, SEAL_R0, SEAL_ARM, SEAL_SHRINK + SEAL_SLAM, 0.0, true, false, -1, Color(SEAL_COL, 0.5), SEAL_TAG)
	z.r2 = SEAL_R0 - SEAL_BAND
	z.tick = 0.5
	z.tk = z.tick
	z.dmg = max_hp * SEAL_PCT * z.tick
	z.true_dmg = true
	z.iframes = false
	z.shrink = (SEAL_R0 - SEAL_R1) / SEAL_SHRINK
	z.slam = SEAL_SLAM
	z.gap_dir = seal_gap_dir()
	z.gap_ang = SEAL_GAP
	_threat_note("seal")
	Sfx.play("tele_seal")
	return z

## The closing seal's gap direction: a unit vector along the view's long axis (world x in landscape, y in portrait; either sign),
## turned by up to SEAL_JITTER either way, so the way out is on screen when the seal arms (a random way often faced off it).
## The long axis is view_portrait()'s.
func seal_gap_dir() -> Vector2:
	var base := (PI * 0.5 if view_portrait() else 0.0) + (PI if rng.randf() < 0.5 else 0.0)
	return Vector2.from_angle(base + rng.randf_range(-SEAL_JITTER, SEAL_JITTER))

## Counts a threat in metrics.threats (the balance harness reads it); the first of each role in a run is named in a toast.
func _threat_note(id: String) -> void:
	var m: Dictionary = metrics.threats
	m[id] = int(m.get(id, 0)) + 1
	if int(m[id]) == 1 and THREAT_NOTE.has(id): toast.emit(THREAT_NOTE[id], Content.WARN)
	if rule(1) and t < (THREAT_T_ACT1 if stage == 0 else THREAT_T): _rule_note(1)
	if id == "seal" and rule(5) and stage <= 2: _rule_note(5)

# ================================================================= foes
var _shots_req: Array = []
var _sep_parity := 0
const CROWD_GPU_MIN := 80
func _step_foes(dt: float) -> void:
	var prof := profile
	sw.tick_timers(dt)
	if prof: _pp("foes:timers")
	if crowd != null and crowd.ready and (sw.n >= CROWD_GPU_MIN or crowd.in_flight):
		crowd.collect(sw)          # last frame's GPU separation result
		if sw.n >= CROWD_GPU_MIN: crowd.dispatch(sw)         # kick off this frame's
	else:                           # small packs: the grid pass costs less than a buffer upload, submit and read-back
		_sep_parity = 1 - _sep_parity
		sw.cpu_separation(grid, _sep_parity, pp, view_r + 40.0)
	if prof: _pp("foes:sep")
	_shots_req.clear()
	var target := pp
	sw.step_move(dt, target, _shots_req, 1.0, terrain)
	if prof: _pp("foes:move")
	for q in range(0, _shots_req.size(), 3):
		var sp: Proj = _new_proj()
		sp.pos = _shots_req[q]; sp.vel = _shots_req[q + 1] * 170.0; sp.life = 4.0; sp.r = 5.0
		sp.dmg = _shots_req[q + 2]; sp.col = Color("e9f7a0")
		eshots.append(sp)
	# recycle stragglers onto the spawn ring; arcane elites fire slow orbs
	var far := view_r + 280.0
	for i in sw.n:
		var f := sw.flags[i]
		if (f & (Swarm.F_BOSS | Swarm.F_EVENT | Swarm.F_EXILE | Swarm.F_GOBLIN | Swarm.F_HERALD | Swarm.F_RIFTG)) == 0 and sw.pos[i].distance_squared_to(pp) > far * far:
			sw.set_pos(i, ring_point(40.0))
		if (sw.affix[i] & Content.Aff.ARCANE) != 0 and (f & Swarm.F_SHROUD) == 0 and sw.arcane_due(i, dt) and sw.ai_s[i] == 0:
			var o: Proj = _new_proj()
			o.pos = sw.pos[i]; o.vel = (pp - sw.pos[i]).normalized() * 90.0; o.life = 6.0; o.r = 9.0; o.dmg = sw.dmg[i] * 1.2; o.col = Color("d070ff")
			eshots.append(o)
		if (f & Swarm.F_ELITE) != 0: _stagger(i, sw.flags[i])

func _contact() -> void:
	if invulnerable() and roll_t <= 0.0:
		return
	if jump_t > 0.0:                      # over their heads
		return
	var c := grid.query(pp, 30.0, sw)
	var res := grid.results
	for q in c:
		var i := res[q]
		if (sw.flags[i] & Swarm.NO_TARGET) != 0 or sw.freeze_t[i] > 0.0 or sw.dmg[i] <= 0.0 or sw.hp[i] <= 0.0:      # executed, awaiting the reap
			continue
		if pp.distance_to(sw.pos[i]) < sw.rad[i] + 11.0:
			if t - sw.atk_t[i] > 0.9: sw.atk_t[i] = t          # animation feed: it swings
			var d := sw.dmg[i] * (0.8 if sw.pois[i] > 0.0 else 1.0)
			if hurt_player(d, _src_name(i)) and (sw.affix[i] & Content.Aff.VAMPIRIC) != 0:
				sw.heal(i, sw.mhp[i] * 0.12)
			return

func _src_name(i: int) -> String:
	if (sw.flags[i] & Swarm.F_EXILE) != 0:
		return bosses.exile_name
	return Content.ENEMIES[sw.kind[i]].name

# ================================================================= weapons
func weapon_damage_base() -> float:
	return 10.0 * stats.value("damage", 1.0) * (1.0 + 0.03 * lvl)

var weapon_pool: Array = Content.WEAPON_IDS      # what level-ups may offer this run (the unlock track)

func _wstat(id: String) -> Dictionary:
	var w: Dictionary = weapons[id]
	var def: Dictionary = Content.WEAPONS[id]
	return def.evo_s if w.evo else def.lv[int(w.lv) - 1]

## Element bitmask a weapon applies, from its native element, infusions and perks.
func elmask(id: String) -> int:
	if _elmask_ver != stats.version:
		_elmask_cache.clear()
		_elmask_ver = stats.version
	if _elmask_cache.has(id):
		return _elmask_cache[id]
	var loc: Stats = wlocal[id]
	var m := 0
	if not stats.flag("no_status", loc):
		m = 1 << int(Content.WEAPONS[id].elem)
		if fused(id) != "": m |= 1 << int(Content.WEAPONS[fused(id)].elem)     # fusion: the partner's element too
		if stats.flag("apply_fire", loc): m |= 1 << Content.El.FIRE
		if stats.flag("apply_cold", loc): m |= 1 << Content.El.COLD
		if stats.flag("apply_light", loc): m |= 1 << Content.El.LIGHT
		if stats.flag("apply_chaos", loc): m |= 1 << Content.El.CHAOS
		if stats.flag("apply_phys", loc): m |= 1 << Content.El.PHYS
	_elmask_cache[id] = m
	return m

## A weapon joins the run: its slot, its own stats, and the Camp's temper on them (not in the Daily Rift,
## where everyone starts equal).
func _take_weapon(id: String) -> void:
	weapons[id] = {"lv": 1, "evo": false, "t": 0.0, "gems": []}
	wlocal[id] = Stats.new()
	var rank := temper_rank(id)
	if rank > 0: wlocal[id].set_source("temper", Camp.temper_mods(rank))

## The temper rank a weapon fights at this run: the Camp's (none in the Daily Rift) plus what Wayside Forges honed.
func temper_rank(id: String) -> int:
	return mini(Camp.TEMPER_MAX, (0 if daily else Camp.temper_rank(Save.data, id)) + int(hone.get(id, 0)))

## Honing at a Wayside Forge: run gold for one more temper rank this run, once a weapon a forge.
const HONE_BASE := 80
func hone_cost(id: String) -> int:
	return HONE_BASE * (temper_rank(id) + 1)

## "" when honed, else why not (nothing changes then).
func hone_weapon(id: String) -> String:
	var ev := director.forge()
	if ev.is_empty(): return "The forge has gone."
	if not weapons.has(id): return "You do not carry that."
	if (ev.honed as Array).has(id): return "Already honed here."
	if temper_rank(id) >= Camp.TEMPER_MAX: return "A masterwork already."
	var c := hone_cost(id)
	if gold < c: return "%d gold needed." % c
	gold -= c
	hone[id] = int(hone.get(id, 0)) + 1
	ev.honed.append(id)
	wlocal[id].set_source("temper", Camp.temper_mods(temper_rank(id)))
	return ""

## The pair was kindled at the Camp's Fusion Furnace: it may fuse at level 5 unevolved, and hits harder.
func _kindled(a: String, b: String) -> bool:
	return not daily and Camp.kindled(Save.data, Content.fusion_key(a, b))

## A weapon just reached level 5: if a kindled partner already stands there, unfused, say the pair is ready.
func _kindled_ready(id: String) -> void:
	if int(weapons[id].lv) < 5 or fused(id) != "": return
	for b in weapons:
		if b != id and int(weapons[b].lv) >= 5 and fused(b) == "" and _kindled(id, b):
			var F: Dictionary = Content.fusion_def(Content.fusion_key(id, b))
			toast.emit("Kindled pair ready: %s at your next level-up" % F.name, Content.col(F.col))
			return

## The weapon this one is fused with, or "".
func fused(id: String) -> String:
	return String(weapons[id].get("fuse", "")) if weapons.has(id) else ""

func _fused_pair(a: String, b: String) -> bool:
	return fused(a) == b

## A ring of frost bolts from a point (Glacial Nova, Hailstorm, Frost Halo).
func _bolt_ring(at: Vector2, n: int, dmg: float, a0: float = 0.0, spd: float = 420.0) -> void:
	var em := elmask("bolt")
	for k in n:
		var a := a0 + TAU * k / n
		var p: Proj = _new_proj()
		p.pos = at; p.vel = Vector2(cos(a), sin(a)) * spd; p.life = 0.8; p.r = 6.0
		p.dmg = dmg; p.pierce = 1; p.chain = 0; p.el = em; p.wid = "bolt"; p.col = Color("c8f6ff")
		projs.append(p)

var _nova_t := -9.0
var _halo_t := 0.0
var _tempest_t := 0.0

func _dmg_scale(id: String) -> float:
	var s := stats.value("damage", 1.0, wlocal[id])
	if keystones.has("pain") and hp < max_hp * 0.5: s *= 1.5
	if keystones.has("momentum"): s *= 1.0 + 0.04 * momentum
	return s

func _cd(id: String, base: float) -> float:
	return maxf(0.08, base * stats.value("cooldown", 1.0, wlocal[id]))

func _step_weapons(dt: float) -> void:
	var prof := profile
	for id in weapons:
		var w: Dictionary = weapons[id]
		var s: Dictionary = _wstat(id)
		if id == "orbit":
			_orbit(dt, s)
			if prof: _pp("weapons:orbit")
			continue
		w.t += dt
		if w.t >= _cd(id, float(s.cd)):
			if _fire(id, s, 1.0):
				w.t = 0.0
				var echoes := int(stats.value("echo", 0.0, wlocal[id]))
				for e in echoes:
					delayed.append([t + 0.25 * (e + 1), id, s])
		if prof: _pp("weapons:" + id)

func _step_delayed() -> void:
	var i := delayed.size() - 1
	while i >= 0:
		if t >= float(delayed[i][0]):
			_fire(delayed[i][1], delayed[i][2], 0.7)
			delayed.remove_at(i)
		i -= 1

func _fire(id: String, s: Dictionary, mul: float) -> bool:
	match id:
		"bolt": return _bolt(s, mul)
		"nova": return _nova(s, mul)
		"storm": return _storm(s, mul)
		"lance": return _lance(s, mul)
		"mine": return _mine(s, mul)
		"glaive": return _glaive(s, mul)
		"wisp": return _wisp(s, mul)
		"arc": return _arc(s, mul)
		"aura": return _aura_tick(s, mul)
		"cleave": return _cleave(s, mul)
		"meteor": return _meteor(s, mul)
		"totem": return _totem(s, mul)
	return false

# ----------------------------------------------------------------- the alpha weapons
func _shot(id: String, at: Vector2, vel: Vector2, dmg: float, r: float, life: float, pierce: int, col: Color, kind: int = 0) -> Proj:
	var p: Proj = _new_proj()
	p.pos = at; p.vel = vel; p.life = life; p.r = r; p.dmg = dmg; p.pierce = pierce
	p.chain = int(stats.value("chain", 0.0, wlocal[id])) if kind == 0 else 0
	p.el = elmask(id); p.wid = id; p.col = col; p.kind = kind
	projs.append(p)
	return p

## Storm Lance: a heavy bolt that goes through everything in a line.
func _lance(s: Dictionary, mul: float) -> bool:
	var tg := _target(520.0)
	if tg < 0: return false
	var n := int(s.n) + int(stats.value("proj_count", 0.0, wlocal["lance"]))
	var base := (sw.pos[tg] - pp).angle()
	_cast(sw.pos[tg] - pp)
	for k in n:
		var a := base + (k - (n - 1) * 0.5) * 0.2
		_shot("lance", pp, Vector2(cos(a), sin(a)) * 640.0, float(s.dmg) * _dmg_scale("lance") * mul, 11.0, 0.95, 99, Color("fff0a0"))
	Sfx.play("w_lance")
	return true

## Ember Mines: dropped where you stand; a foe stepping near sets one off.
func _mine(s: Dictionary, mul: float) -> bool:
	if nearest_target(pp, 520.0) < 0: return false
	var live := 0
	for p in projs:
		if p.kind == 1: live += 1
	var n := int(s.n) + int(stats.value("proj_count", 0.0, wlocal["mine"]))
	for k in n:
		if live >= 18: break
		var off := Vector2.ZERO if k == 0 else Vector2(cos(TAU * k / n + t), sin(TAU * k / n + t)) * 46.0
		var m := _shot("mine", pp + off, Vector2.ZERO, float(s.dmg) * _dmg_scale("mine") * mul, 6.0, 10.0, 0, Color("ff9a4a"), 1)
		m.aux = float(s.rad) * stats.value("area", 1.0, wlocal["mine"])
		live += 1
	Sfx.play("w_mine")                    # was "pickup": no such sound, the mines were silent
	return true

## Frost Glaive: flies out, turns, and comes home, cutting on both passes.
func _glaive(s: Dictionary, mul: float) -> bool:
	var tg := _target(420.0)
	if tg < 0: return false
	var n := int(s.n) + int(stats.value("proj_count", 0.0, wlocal["glaive"]))
	var base := (sw.pos[tg] - pp).angle()
	_cast(sw.pos[tg] - pp)
	for k in n:
		var a := base + (k - (n - 1) * 0.5) * 0.5
		_shot("glaive", pp, Vector2(cos(a), sin(a)) * 520.0, float(s.dmg) * _dmg_scale("glaive") * mul, 13.0 if weapons.glaive.evo else 10.0, 2.4, 99, Color("bfefff"), 2)
	Sfx.play("w_glaive")
	return true

## Grave Wisps: slow seekers that find their own targets.
func _wisp(s: Dictionary, mul: float) -> bool:
	if nearest_target(pp, 480.0) < 0: return false
	var n := int(s.n) + int(stats.value("proj_count", 0.0, wlocal["wisp"]))
	var a0 := rng.randf() * TAU
	for k in n:
		var a := a0 + TAU * k / n
		_shot("wisp", pp, Vector2(cos(a), sin(a)) * 230.0, float(s.dmg) * _dmg_scale("wisp") * mul, 5.0, 2.6, int(s.pierce) + int(stats.value("pierce", 0.0, wlocal["wisp"])), Color("a8ff8c"), 3)
	Sfx.play("w_wisp")
	return true

## Chain Arc: lightning that leaps from foe to foe, weakening a little at each hop.
func _arc(s: Dictionary, mul: float) -> bool:
	var i := _target(380.0)
	if i < 0: return false
	_cast(sw.pos[i] - pp)
	var dmg := float(s.dmg) * _dmg_scale("arc") * mul
	var em := elmask("arc")
	var seen: Array[int] = []
	var pts := PackedVector2Array([pp])
	var jumps := int(s.n) + int(stats.value("chain", 0.0, wlocal["arc"]))
	var at := sw.pos[i]
	for j in jumps:
		var u := sw.uid[i]
		seen.append(u)
		at = sw.pos[i]
		pts.append(at + Vector2(randf_range(-6, 6), randf_range(-6, 6)))
		hit(i, dmg, em, Vector2.ZERO, 0.0, 0)
		dmg *= 0.9
		var c := grid.query(at, 170.0, sw)
		var best := -1
		var bd := INF
		for q in c:
			var k := grid.results[q]
			if k >= sw.n or sw.hp[k] <= 0.0 or (sw.flags[k] & Swarm.NO_TARGET) != 0 or seen.has(sw.uid[k]): continue
			var d := sw.pos[k].distance_squared_to(at)
			if d < bd:
				bd = d; best = k
		if best < 0: break
		i = best
	fx.append({"k": "arc", "pos": pp, "col": Color("e2d4ff"), "life": 0.16, "t": 0.0, "pts": pts})
	Sfx.play("w_arc")
	return true

## Withering Aura: everything close to you takes damage on every tick.
func _aura_tick(s: Dictionary, mul: float) -> bool:
	var r := float(s.rad) * stats.value("area", 1.0, wlocal["aura"])
	aura_r = r
	var c := grid.query(pp, r, sw)
	if c == 0: return true
	var hl := grid.results.slice(0, c)
	var dmg := float(s.dmg) * _dmg_scale("aura") * mul
	var em := elmask("aura")
	var slow: bool = weapons.aura.evo
	for q in hl.size():
		var i := hl[q]
		if i >= sw.n or (sw.flags[i] & Swarm.NO_TARGET) != 0: continue
		if slow: sw.chill_t[i] = maxf(sw.chill_t[i], 0.6)
		hit(i, dmg, em, Vector2.ZERO, 0.0, 0)
	if t - _aura_fx_t > 0.8:
		_aura_fx_t = t
		fx.append({"k": "ring", "pos": pp, "r": r * 0.5, "max": r, "col": Color("b86bff"), "life": 0.5, "t": 0.0})
	return true
var aura_r := 0.0
var _aura_fx_t := -9.0

## Reaper's Cleave: a wide sweep toward the nearest foe, with a hard shove.
func _cleave(s: Dictionary, mul: float) -> bool:
	var r := float(s.rad) * stats.value("area", 1.0, wlocal["cleave"])
	var tg := nearest_target(pp, r + 30.0)
	if tg < 0: return false
	var dir := (sw.pos[tg] - pp).normalized()
	_cast(dir)
	var half := 1.25 if weapons.cleave.evo else 0.95
	var c := grid.query(pp, r, sw)
	var hl := grid.results.slice(0, c)
	var dmg := float(s.dmg) * _dmg_scale("cleave") * mul
	var em := elmask("cleave")
	for q in hl.size():
		var i := hl[q]
		if i >= sw.n or (sw.flags[i] & Swarm.NO_TARGET) != 0: continue
		var dv := sw.pos[i] - pp
		if dv.length() > 1.0 and absf(dir.angle_to(dv)) > half: continue
		hit(i, dmg, em, dv.normalized(), 420.0 if weapons.cleave.evo else 240.0, 0)
	var pts := PackedVector2Array()
	for k in 9:
		var a := dir.angle() + lerpf(-half, half, k / 8.0)
		pts.append(pp + Vector2(cos(a), sin(a)) * r)
	fx.append({"k": "arc", "pos": pp, "col": Color("ff8a96"), "life": 0.16, "t": 0.0, "pts": pts})
	shatter(pp + dir * r * 0.6, r * 0.5)
	Sfx.play("w_cleave")
	return true

## Meteor: marks a foe's position, lands a moment later.
var meteors: Array = []            # [land time, pos, radius, damage, element mask]
func _meteor(s: Dictionary, mul: float) -> bool:
	var picks_i := _screen_foes(view_r)
	var cands := picks_i.size()
	if cands == 0: return false
	var r := float(s.rad) * stats.value("area", 1.0, wlocal["meteor"])
	_cast(sw.pos[picks_i[0]] - pp if picks_i[0] < sw.n else face)
	for k in int(s.n):
		var i := picks_i[rng.randi_range(0, cands - 1)]
		if i >= sw.n: continue
		var at := sw.pos[i]
		meteors.append([t + 0.85, at, r, float(s.dmg) * _dmg_scale("meteor") * mul, elmask("meteor")])
		fx.append({"k": "ring", "pos": at, "r": r, "max": r * 0.2, "col": el(Content.El.FIRE), "life": 0.85, "t": 0.0})
	return true

func _step_meteors() -> void:
	var k := meteors.size() - 1
	while k >= 0:
		var m: Array = meteors[k]
		if t >= float(m[0]):
			nova_at(m[1], float(m[2]), float(m[3]), int(m[4]), Color("ffb060"), 320.0)
			_burst(m[1], Color("ff9a4a"), 16, 260.0)
			shake = minf(1.0, shake + 0.12)
			Sfx.play_at("meteor", m[1])
			meteors.remove_at(k)
		k -= 1

## Rime Totem: stays where it was planted and shoots what comes near.
func _totem(s: Dictionary, mul: float) -> bool:
	if nearest_target(pp, 520.0) < 0: return false
	var cap := int(s.n)
	var live: Array = []
	for p in projs:
		if p.kind == 4: live.append(p)
	while live.size() >= cap:
		var oldest: Proj = live[0]
		for p in live:
			if p.life < oldest.life: oldest = p
		oldest.dead = true
		live.erase(oldest)
	var tot := _shot("totem", pp + face * 26.0, Vector2.ZERO, float(s.dmg) * _dmg_scale("totem") * mul, 9.0, float(s.dur), 0, Color("9fe8ff"), 4)
	tot.aux = float(s.rate)
	fx.append({"k": "ring", "pos": tot.pos, "r": 0.0, "max": 60.0, "col": Color("9fe8ff"), "life": 0.3, "t": 0.0})
	Sfx.play("w_totem")
	return true

## R51 (Task 8): a weapon takes aim only at a foe inside the visible area grown by AIM_MARGIN (on_screen), so ranged kits
## no longer kill foes the player never saw (reach 380-520 against the 16:9 view's short half-extent of 314). Every
## weapon's target pick and fire gate goes through nearest_target or _target, and so does a homing shot's re-aim; a shot
## already in flight still hits whatever it meets, and area blasts are unchanged. R54: the filter starts at PACK_T, like
## everything else that changes an act (R17); before it a weapon aims as in 0.11.8, at any foe in reach, through the same
## code with the filter off. R55: Thunderdome's strike pick goes through nearest_target too.
const AIM_MARGIN := 24.0

## True when a weapon may aim only at foes on screen (R51): from PACK_T on (R54).
func aim_seen() -> bool:
	return t >= PACK_T

## The nearest foe to p within max_d that a weapon may aim at: grid.nearest's query, its candidates filtered by
## on_screen(pos, AIM_MARGIN) from PACK_T (tested only for a candidate nearer than the best so far). -1 if none.
## With profile on, nt_calls counts the calls and nt_us their time (tests/late_bench.gd: R58's cost a tick, with
## LATE_KIT=proj and LATE_OPEN=1).
var nt_calls := 0
var nt_us := 0
func nearest_target(p: Vector2, max_d: float) -> int:
	var t0 := Time.get_ticks_usec() if profile else 0
	var seen := aim_seen()
	var c := grid.query(p, max_d, sw)
	var res := grid.results
	var best := -1
	var bd := INF
	for q in c:
		var i := res[q]
		if (sw.flags[i] & Swarm.NO_TARGET) != 0: continue
		var d := p.distance_squared_to(sw.pos[i])
		if d < bd and (not seen or on_screen(sw.pos[i], AIM_MARGIN)):
			bd = d
			best = i
	if profile:
		nt_calls += 1
		nt_us += Time.get_ticks_usec() - t0
	return best

## The hero's weapon target within max_d by the aim mode (nearest, strongest, facing); from PACK_T only foes on screen
## (R51, R54).
func _target(max_d: float) -> int:
	var seen := aim_seen()
	match aim_mode:
		1:  # strongest: highest current life in range
			var c := grid.query(pp, max_d, sw)
			var res := grid.results
			var best := -1
			var bh := -1.0
			for q in c:
				var i := res[q]
				if (sw.flags[i] & Swarm.NO_TARGET) == 0 and sw.hp[i] > bh and (not seen or on_screen(sw.pos[i], AIM_MARGIN)):
					bh = sw.hp[i]
					best = i
			return best
		2:  # facing: nearest inside a 70-degree cone ahead, else nearest
			var c2 := grid.query(pp, max_d, sw)
			var res2 := grid.results
			var best2 := -1
			var bd := INF
			for q in c2:
				var i := res2[q]
				if (sw.flags[i] & Swarm.NO_TARGET) != 0: continue
				var dv := sw.pos[i] - pp
				if dv.normalized().dot(face) > 0.57 and dv.length_squared() < bd and (not seen or on_screen(sw.pos[i], AIM_MARGIN)):
					bd = dv.length_squared()
					best2 = i
			if best2 >= 0: return best2
	return nearest_target(pp, max_d)

func _cast(d: Vector2) -> void:
	if t - cast_t > 0.12:
		cast_t = t
		cast_dir = d.normalized() if d.length() > 0.01 else face

func _bolt(s: Dictionary, mul: float) -> bool:
	var tg := _target(460.0)
	if tg < 0:
		return false
	var loc: Stats = wlocal["bolt"]
	var n := int(s.n) + int(stats.value("proj_count", 0.0, loc))
	var base := (sw.pos[tg] - pp).angle()
	var dmg := float(s.dmg) * _dmg_scale("bolt") * mul
	_cast(sw.pos[tg] - pp)
	var em := elmask("bolt")
	var ch := int(stats.value("chain", 0.0, loc))
	var pc := int(s.pierce) + int(stats.value("pierce", 0.0, loc))
	for k in n:
		var a := base + (k - (n - 1) * 0.5) * 0.13
		var p: Proj = _new_proj()
		p.pos = pp; p.vel = Vector2(cos(a), sin(a)) * 440.0; p.life = 1.15; p.r = 7.0 if weapons.bolt.evo else 5.0
		p.dmg = dmg; p.pierce = pc; p.chain = ch; p.el = em; p.wid = "bolt"; p.col = Color("aef4ff")
		projs.append(p)
	Sfx.play("shoot")
	Sfx.play("ice", 1.0, 0.5)
	return true

func _nova(s: Dictionary, mul: float) -> bool:
	if contagion != null and contagion.on:
		# the Emberwitch: Incineration on the densest cluster in range, and the fire it starts (Contagion)
		var power := float(s.dmg) * _dmg_scale("nova") * mul
		if not contagion.cast(power): return false
		_cast(contagion.last_at - pp)
		_nova_t = t
		if _fused_pair("nova", "bolt"):                              # Glacial Nova: frost bolts burst from the blaze
			_bolt_ring(contagion.last_at, 8, float(s.dmg) * 0.45 * _dmg_scale("bolt") * mul, rng.randf() * TAU)
		Sfx.play("nova")
		Sfx.play("fire", 1.0, 0.7)
		return true
	var r := float(s.rad) * stats.value("area", 1.0, wlocal["nova"])
	if nearest_target(pp, r + 40.0) < 0:
		return false
	_cast(face)
	nova_at(pp, r, float(s.dmg) * _dmg_scale("nova") * mul, elmask("nova"), Color("ff7b50"), 520.0 if weapons.nova.evo else 260.0)
	_nova_t = t
	if _fused_pair("nova", "bolt"):                                  # Glacial Nova
		_bolt_ring(pp, 8, float(s.dmg) * 0.45 * _dmg_scale("bolt") * mul, rng.randf() * TAU)
	Sfx.play("nova")
	Sfx.play("fire", 1.0, 0.7)
	return true

## Area hit used by the nova weapon, ultimates and legendary powers.
## screen_only: the blast reaches only foes inside the visible area (a screen-wide ult), r then just bounds the search.
func nova_at(at: Vector2, r: float, dmg: float, em: int, col: Color, kb: float = 200.0, screen_only: bool = false) -> void:
	shatter(at, r)
	var c := grid.query(at, r, sw)
	var hit_list := grid.results.slice(0, c)
	for q in hit_list.size():
		var i := hit_list[q]
		if i >= sw.n or (sw.flags[i] & Swarm.NO_TARGET) != 0: continue
		if screen_only and not on_screen(sw.pos[i]): continue
		hit(i, dmg, em, (sw.pos[i] - at).normalized(), kb, 0)
	fx.append({"k": "ring", "pos": at, "r": 0.0, "max": r, "col": col, "life": 0.3, "t": 0.0})

## Swarm indices of the foes the player can see (inside the visible area, within reach of pp) for a screen-wide pick
## (never an ally or a shrouded foe).
func _screen_foes(reach: float) -> PackedInt32Array:
	var c := grid.query(pp, reach, sw)
	var out := PackedInt32Array()
	for q in range(c):
		var i: int = grid.results[q]
		if i < sw.n and (sw.flags[i] & Swarm.NO_TARGET) == 0 and on_screen(sw.pos[i]): out.append(i)
	return out

func _storm(s: Dictionary, mul: float) -> bool:
	if sw.n == 0:
		return false
	var picks_i := _screen_foes(view_r)
	var cands := picks_i.size()
	if cands == 0:
		return false
	var r := float(s.rad) * stats.value("area", 1.0, wlocal["storm"])
	var dmg := float(s.dmg) * _dmg_scale("storm") * mul
	var em := elmask("storm")
	_cast(sw.pos[picks_i[0]] - pp if picks_i[0] < sw.n else face)
	for k in int(s.n):
		var i := picks_i[rng.randi_range(0, cands - 1)]
		if i >= sw.n: continue
		if hero_id == "storm" and conducts(sw.pos[i]):
			_conduct(i, r, dmg, em)
			continue
		strike_at(sw.pos[i], r, dmg, em)
		if _fused_pair("storm", "bolt"):                             # Hailstorm
			_bolt_ring(sw.pos[i] if i < sw.n else pp, 4, dmg * 0.3, rng.randf() * TAU, 360.0)
		elif _fused_pair("storm", "nova") and i < sw.n:              # Thunderclap
			nova_at(sw.pos[i], 75.0, dmg * 0.5, elmask("nova"), Color("ff9ae0"), 160.0)
	Sfx.play("thunder")
	shake = minf(1.0, shake + 0.05)
	return true

## The Stormwright's conduction (0.10.0): a strike into shallow water or within CONDUCT_CRYSTAL of a crystal
## spreads: twice the radius, and BRANCHES arcs leap from it to the foes just outside the blast.
const CONDUCT_CRYSTAL := 60.0
const BRANCHES := 3
const BRANCH_REACH := 150.0
func conducts(at: Vector2) -> bool:
	if terrain.liquid == "water" and terrain.type_at(at) == Terrain.SHALLOW and not terrain.is_frozen(at): return true
	return terrain.crystals_near(at, CONDUCT_CRYSTAL) > 0

func _conduct(i: int, r: float, dmg: float, em: int) -> void:
	var at := sw.pos[i]
	var r2 := r * 2.0
	strike_at(at, r2, dmg, em)
	var c := grid.query(at, r2 + BRANCH_REACH, sw)
	var outer: Array = []
	for q in c:
		var j := grid.results[q]
		if j >= sw.n or (sw.flags[j] & Swarm.NO_TARGET) != 0 or sw.hp[j] <= 0.0: continue
		var d2 := at.distance_squared_to(sw.pos[j])
		if d2 > r2 * r2: outer.append([d2, j])
	outer.sort()
	var n := 0
	for e in outer:
		if n >= BRANCHES: break
		var j2: int = e[1]
		var mid := at.lerp(sw.pos[j2], 0.5) + Vector2(randf_range(-18, 18), randf_range(-18, 18))
		fx.append({"k": "arc", "pos": at, "col": Color("d9c8ff"), "life": 0.22, "t": 0.0, "pts": PackedVector2Array([at, mid, sw.pos[j2]])})
		hit(j2, dmg * 0.5, em, Vector2.ZERO, 0.0, 1)
		n += 1
	metrics.storm_conducts = int(metrics.get("storm_conducts", 0)) + 1
	moment.emit("conduct", {})

func strike_at(at: Vector2, r: float, dmg: float, em: int) -> void:
	shatter(at, r)
	var c := grid.query(at, r, sw)
	var hl := grid.results.slice(0, c)
	for q in hl.size():
		var j := hl[q]
		if j < sw.n and (sw.flags[j] & Swarm.NO_TARGET) == 0:
			hit(j, dmg, em, Vector2.ZERO, 0.0, 0)
	var pts := PackedVector2Array()
	var y := at.y - 380.0
	while y < at.y:
		pts.append(Vector2(at.x + randf_range(-14, 14), y))
		y += 40.0
	pts.append(at)
	fx.append({"k": "zap", "pos": at, "r": r, "col": Color("d9c8ff"), "life": 0.25, "t": 0.0, "pts": pts})

func _orbit(dt: float, s: Dictionary) -> void:
	var w: Dictionary = weapons.orbit
	var cyc := buffs.has("cyclone")
	var rad := float(s.rad) * stats.value("area", 1.0, wlocal["orbit"]) * (2.0 if cyc else 1.0)
	if _fused_pair("orbit", "nova"):                                  # Solar Wheel: each pulse flings the blades wide
		rad *= 1.0 + 0.7 * clampf(1.0 - (t - _nova_t) / 0.6, 0.0, 1.0)
	var spd := float(s.spd) / maxf(0.2, stats.value("cooldown", 1.0, wlocal["orbit"]))
	w.t += spd * dt
	var n := int(s.n) + int(stats.value("proj_count", 0.0, wlocal["orbit"]))
	blades.resize(n)
	for k in n:
		var a: float = w.t + TAU * k / n
		blades[k] = pp + Vector2(cos(a), sin(a)) * rad
	var dmg := float(s.dmg) * _dmg_scale("orbit") * (3.0 if cyc else 1.0)
	var em := elmask("orbit")
	if _fused_pair("orbit", "bolt"):                                  # Frost Halo
		_halo_t += dt
		if _halo_t >= 0.55:
			_halo_t = 0.0
			for b in mini(n, 4):
				var bp: Vector2 = blades[(b * n) / mini(n, 4)]
				_bolt_ring(bp, 1, dmg * 0.6, (bp - pp).angle(), 380.0)
	if not breakables.is_empty():
		for b in n: shatter(blades[b], 12.0)
	var c := grid.query(pp, rad + 30.0, sw)
	var hl := grid.results.slice(0, c)
	for q in hl.size():
		var i := hl[q]
		if i >= sw.n or (sw.flags[i] & Swarm.NO_TARGET) != 0 or t - sw.hit_t[i] < 0.25:
			continue
		var p := sw.pos[i]
		var rr := sw.rad[i] + 14.0
		for b in n:
			if p.distance_squared_to(blades[b]) < rr * rr:
				sw.set_hit_t(i, t)
				hit(i, dmg, em, (p - pp).normalized(), 120.0, 0)
				if _fused_pair("orbit", "storm") and t - _tempest_t > 0.4 and i < sw.n:   # Tempest Blades
					_tempest_t = t
					strike_at(sw.pos[i], 42.0, dmg * 1.6, elmask("storm"))
				Sfx.play("impact", 1.0, 0.55)
				break

## Countdown timers for periodic effects. They replace `fmod(t, period) < dt`, which skipped or
## double-fired whenever dt changed (slow motion, hit-stop, frame hiccups) or t drifted in float.
var _trim_t := 7.0
var _conduit_t := 0.0
var _dome_t := 0.0

func _conduit(dt: float) -> void:
	_conduit_t -= dt
	if _conduit_t <= 0.0:
		_conduit_t += 0.25
		var c := grid.query(pp, 220.0, sw)
		var hl := PackedInt32Array()                 # copied: hit() can run other grid queries
		for q in c:
			var j := grid.results[q]
			if j < sw.n and (sw.flags[j] & Swarm.NO_TARGET) == 0:
				hl.append(j)
				if hl.size() >= 3: break
		for q in hl.size():
			var i := hl[q]
			if i < sw.n:
				var pts := PackedVector2Array([pp, (pp + sw.pos[i]) * 0.5 + Vector2(randf_range(-12, 12), randf_range(-12, 12)), sw.pos[i]])
				fx.append({"k": "arc", "pos": pp, "col": Color("fff07a"), "life": 0.12, "t": 0.0, "pts": pts})
				hit(i, weapon_damage_base() * 2.0, 1 << Content.El.LIGHT, Vector2.ZERO, 0.0, 0)

func _thunderdome(dt: float) -> void:
	_dome_t -= dt
	if _dome_t <= 0.0:
		_dome_t += 0.1
		var j := nearest_target(pp + Vector2(randf_range(-260, 260), randf_range(-200, 200)), 200.0)      # R55: on screen from PACK_T
		if j >= 0: strike_at(sw.pos[j], 48.0, weapon_damage_base() * 2.5, 1 << Content.El.LIGHT)

# ================================================================= damage pipeline
## Every hit on a foe goes through here. depth > 0 marks reaction damage (cascade level).
func hit(i: int, dmg: float, em: int, kdir: Vector2, kb: float, depth: int) -> void:
	if i < 0 or i >= sw.n or sw.hp[i] <= 0.0:
		return
	if _hs_ver != stats.version or _hs_of != stats: _hit_stats()
	var f := sw.flags[i]
	var crit := false
	if depth == 0:
		if rng.randf() < _crit_chance:
			crit = true
			dmg *= _crit_mult
			Sfx.play("crit")
			if t - _crit_stop > 0.6:                  # PoE2-style weight: a 25 ms freeze on crits, at most ~4% of the time
				_crit_stop = t
				hitstop = maxf(hitstop, 0.025)
				shake = minf(1.0, shake + 0.06)
		if not crit and em > 1 and t - _hit_sfx_t > HIT_SFX_GAP:     # an element hit: fire, cold, lightning or chaos
			_hit_sfx_t = t
			Sfx.play("hit_fire" if (em & 2) != 0 else ("hit_cold" if (em & 4) != 0 else ("hit_light" if (em & 8) != 0 else "hit_chaos")))
		if sw.freeze_t[i] > 0.0 and has_leg("rimeheart"):
			dmg *= 1.2
		if terrain.height(pp) - terrain.height(sw.pos[i]) > HIGH_GROUND:
			dmg *= 1.15                               # striking down from a ridge or ledge
			metrics.high_ground += 1
	if sw.shock_t[i] > 0.0: dmg *= 1.15
	if sw.cond_t[i] > 0.0: dmg *= 1.3
	if keystones.has("equilibrium") and sw.ee_t[i] > 0.0 and em != 0 and (em & (1 << sw.ee_el[i])) == 0:
		dmg *= 1.4
	if (f & (Swarm.F_ELITE | Swarm.F_BOSS | Swarm.F_EXILE | Swarm.F_HERALD | Swarm.F_RIFTG)) != 0 and has_leg("furnace"):
		dmg *= 1.5
	var bt := _bestiary_bonus(sw.kind[i])
	if bt > 0.0: dmg *= 1.0 + bt
	if (f & (Swarm.F_BOSS | Swarm.F_RIFTG)) != 0 and bosses.exposed(sw.uid[i]):
		dmg *= 1.3                                  # a tyrant recovering from a cleave or slam (Bosses)
	dmg *= sw.ward_mul(i)                           # inside a Warden's ward: x Swarm.WARD_TAKEN (never a boss)
	var absorbed := sw.take(i, dmg)
	metrics.dmg_dealt += dmg
	if kb > 0.0 and (f & (Swarm.F_BOSS | Swarm.F_HERALD | Swarm.F_RIFTG)) == 0:
		sw.push(i, kdir * kb)
	_text(sw.pos[i], dmg - absorbed, Color("7fd8ff") if absorbed > 0.0 else Color.WHITE, 1 if crit else (2 if depth > 0 else 0), sw.uid[i])
	charge_ult(dmg * 0.012)
	var leech := _leech
	if leech > 0.0: hp = minf(max_hp, hp + dmg * leech)
	if depth == 0:
		hit_count += 1
		if hit_count % 12 == 0 and has_leg("stormherald"):          # (has_leg reads the profile: the cheap test first)
			_chain_arc(i, 5, weapon_damage_base() * 2.0)
		if keystones.has("avatar"):
			em |= 1 << rng.randi_range(0, 4)
		if sw.chill_t[i] > 0.0 and has_leg("rimeheart") and rng.randf() < 0.12:
			sw.set_freeze(i, 1.5)
	if em != 0 and sw.hp[i] > 0.0:
		apply_elements(i, em, depth)

const HIGH_GROUND := 24.0
const HIT_SFX_GAP := 0.09
var _hit_sfx_t := -9.0

## The stats hit() reads on every call, read again only when the stats change (Stats.version; R60: stats.value is a
## dictionary walk, and a packed Act V fight makes 250 hits a tick).
var _hs_ver := -1
var _hs_of: Stats = null
var _crit_chance := 0.0
var _crit_mult := 0.0
var _leech := 0.0
var _ult_charge := 0.0
var _react_cap := 0
func _hit_stats() -> void:
	_hs_ver = stats.version
	_hs_of = stats
	_crit_chance = stats.value("crit_chance", 0.05)
	_crit_mult = stats.value("crit_mult", 1.8)
	_leech = stats.value("leech", 0.0)
	_ult_charge = stats.value("ult_charge", 1.0)
	_react_cap = Content.REACT_DEPTH + int(stats.value("react_depth", 0.0))

## A kind's bestiary bonus, read once a kind (R60). The bestiary changes only in end_run, which empties this for every
## world (it is shared), and a new profile brings a new dictionary.
static var _best := PackedFloat64Array()          # (64-bit: the bonus multiplies damage as the float it was)
static var _best_of = null
func _bestiary_bonus(k: int) -> float:
	if not is_same(_best_of, Save.data.bestiary):
		_best_of = Save.data.bestiary
		_best.resize(Content.ENEMIES.size())
		_best.fill(-1.0)
	var b := _best[k]
	if b < 0.0:
		var id: String = Content.ENEMIES[k].id
		b = 0.03 * Save.bestiary_tier(id)
		_best[k] = b
	return b

## Per element, the reactions it can set off as [index in Content.REACTIONS, the partner element] pairs, in the table's
## order (apply_elements takes the first whose partner status the foe carries).
static var _partners: Array = []
static func _react_partners() -> Array:
	if _partners.is_empty():
		for el in 5:
			var pl := PackedInt32Array()
			for ri in Content.REACTIONS.size():
				var R: Dictionary = Content.REACTIONS[ri]
				var other := -1
				if R.a == el: other = R.b
				elif R.b == el: other = R.a
				if other >= 0:
					pl.append(ri)
					pl.append(other)
			_partners.append(pl)
	return _partners

## Applies statuses for each element in `em`; when a foe already carries the partner status of
## a reaction, the reaction is queued (resolved after all hits this frame, within a budget).
func apply_elements(i: int, em: int, depth: int) -> void:
	if depth == 0 and terrain.liquid != "none":
		_terrain_react(i, em)
	if depth == 0 and not terrain.surf.is_empty():
		_surface_react(i, em)
	if _hs_ver != stats.version or _hs_of != stats: _hit_stats()
	var cap := _react_cap
	var partners := _react_partners()
	for el in 5:
		if (em & (1 << el)) == 0:
			continue
		if sw.react_cd[i] <= 0.0 and depth < cap:
			var pl: PackedInt32Array = partners[el]
			for k in range(0, pl.size(), 2):
				var other := pl[k + 1]
				if sw.has_status(i, other):
					react_q.append([sw.uid[i], pl[k], depth, false])
					sw.set_react_cd(i, 0.45)
					sw.consume_status(i, other, 0.5)
					break
		sw.apply_status(i, el, 1.0, 3.0)
		if keystones.has("equilibrium"):
			sw.set_ee(i, el, 3.0)

## The ground reacts to elements (elevation pass):
##   cold on a foe in water or lava freezes it into a walkable ice sheet or obsidian crust for 6 s
##   lightning on a foe in water electrifies the pool: the charge leaps to every foe wading in it
##   fire on a foe in water or on ice raises steam and melts the ice
var _shock_water_t := -9.0
func _terrain_react(i: int, em: int) -> void:
	var fp := sw.pos[i]
	if not terrain.is_liquid(fp):
		return
	if (em & (1 << Content.El.COLD)) != 0:
		if terrain.freeze(fp, 60.0, 6.0 * stats.value("ice_dur", 1.0)) > 0:
			metrics.terrain.freeze += 1
			fx.append({"k": "ring", "pos": fp, "r": 0.0, "max": 70.0, "col": Color("c8f4ff"), "life": 0.35, "t": 0.0})
	if (em & (1 << Content.El.LIGHT)) != 0 and terrain.liquid == "water" and not terrain.is_frozen(fp) and t - _shock_water_t > 0.3:
		_shock_water_t = t
		_water_chain(i)
	if (em & (1 << Content.El.FIRE)) != 0 and terrain.liquid == "water":
		terrain.scald(fp, 44.0)
		metrics.terrain.steam += 1
		_burst(fp, Color(0.85, 0.88, 0.9, 0.6), 10, 70.0)

# ================================================================= surfaces (oil, poison, blood)
## Elements meeting a pool under the struck foe:
##   fire + oil      -> the pool ignites (and the fire runs along connected oil)
##   fire + poison   -> the pool detonates in a toxic blast and is spent
##   cold + poison   -> crystal spikes that cut and slow whatever stands in them
##   lightning+blood -> the charge arcs through every foe standing in blood nearby
var _surf_react_t := -9.0
var _blood_t := -9.0
func _surface_react(i: int, em: int) -> void:
	var fp := sw.pos[i]
	var s := terrain.surf_at(fp)
	if s == Terrain.Surf.NONE: return
	if s == Terrain.Surf.OIL and (em & (1 << Content.El.FIRE)) != 0:
		if terrain.convert(fp, 48.0, Terrain.Surf.OIL, Terrain.Surf.FIRE, 4.0) > 0:
			metrics.terrain.ignite = int(metrics.terrain.get("ignite", 0)) + 1
			Diag.first("surface: oil ignites")
			fx.append({"k": "ring", "pos": fp, "r": 0.0, "max": 80.0, "col": Color("ff9a3c"), "life": 0.35, "t": 0.0})
			Sfx.play_at("fire", fp)
	elif s == Terrain.Surf.POISON and (em & (1 << Content.El.FIRE)) != 0 and t - _surf_react_t > 0.15:
		_surf_react_t = t
		terrain.clear_surf(fp, 40.0, Terrain.Surf.POISON)
		nova_at(fp, 110.0, weapon_damage_base() * 3.0, (1 << Content.El.CHAOS) | (1 << Content.El.FIRE), Color("8aff4a"), 220.0)
		_burst(fp, Color("8aff4a"), 18, 220.0)
		shake = minf(1.0, shake + 0.25)
		Sfx.play_at("explode", fp)
		metrics.terrain.blast = int(metrics.terrain.get("blast", 0)) + 1
		Diag.first("surface: poison blast")
	elif s == Terrain.Surf.POISON and (em & (1 << Content.El.COLD)) != 0:
		if terrain.convert(fp, 48.0, Terrain.Surf.POISON, Terrain.Surf.SPIKES, 6.0) > 0:
			metrics.terrain.spikes = int(metrics.terrain.get("spikes", 0)) + 1
			Diag.first("surface: poison spikes")
			fx.append({"k": "ring", "pos": fp, "r": 0.0, "max": 60.0, "col": Color("d8ffb0"), "life": 0.3, "t": 0.0})
			Sfx.play_at("ice", fp)
	elif s == Terrain.Surf.BLOOD and (em & (1 << Content.El.LIGHT)) != 0 and t - _blood_t > 0.3:
		_blood_t = t
		_blood_chain(i)

func _blood_chain(i: int) -> void:
	var fp := sw.pos[i]
	var c := grid.query(fp, 280.0, sw)
	var near := []
	for q in c: near.append(grid.results[q])
	var pts := PackedVector2Array([fp])
	var hits := 0
	for j in near:
		if j == i or j >= sw.n or sw.hp[j] <= 0.0 or (sw.flags[j] & Swarm.NO_TARGET) != 0: continue
		if terrain.surf_at(sw.pos[j]) != Terrain.Surf.BLOOD: continue
		hit(j, weapon_damage_base() * 1.1, 1 << Content.El.LIGHT, Vector2.ZERO, 0.0, 1)
		sw.apply_status(j, Content.El.LIGHT, 1.0, 2.0)
		pts.append(sw.pos[j])
		hits += 1
		if hits >= 12: break
	if hits > 0:
		fx.append({"k": "arc", "pos": fp, "col": Color("ff6b6b"), "life": 0.2, "t": 0.0, "pts": pts})
		metrics.terrain.conduct = int(metrics.terrain.get("conduct", 0)) + 1
		Diag.first("surface: blood conducts")
		Sfx.play_at("zap", fp)

## Standing in a pool, four times a second: fire burns (foes and the hero), spikes cut and chill,
## poison poisons, oil slows. Act II's tar seeps open on their own every few seconds.
var _surf_t := 0.0
var _seep_t := 6.0
func _step_surfaces(dt: float) -> void:
	if stage == 1 and mode != "pinnacle":
		_seep_t -= dt
		if _seep_t <= 0.0:
			_seep_t = rng.randf_range(7.0, 11.0)
			var a := rng.randf() * TAU
			terrain.pour(pp + Vector2(cos(a), sin(a)) * rng.randf_range(140.0, 300.0), rng.randf_range(36.0, 60.0), Terrain.Surf.OIL, 30.0)
	if terrain.surf.is_empty(): return
	_surf_t += dt
	if _surf_t < 0.25: return
	_surf_t = 0.0
	var base := weapon_damage_base()
	for i in sw.n:
		if sw.hp[i] <= 0.0 or (sw.flags[i] & Swarm.NO_TARGET) != 0: continue
		match terrain.surf_at(sw.pos[i]):
			Terrain.Surf.FIRE:
				hit(i, base * 0.6, 1 << Content.El.FIRE, Vector2.ZERO, 0.0, 1)
			Terrain.Surf.SPIKES:
				hit(i, base * 0.45, 1 << Content.El.COLD, Vector2.ZERO, 0.0, 1)
				sw.apply_status(i, Content.El.COLD, 1.0, 1.0)
			Terrain.Surf.POISON:
				sw.apply_status(i, Content.El.CHAOS, 1.0, 2.0)
			Terrain.Surf.OIL:
				sw.apply_status(i, Content.El.COLD, 0.5, 0.6)       # sticky: a light chill
	if jump_t <= 0.0:
		match terrain.surf_at(pp):
			Terrain.Surf.FIRE: hurt_player(5.0, "burning oil")
			Terrain.Surf.POISON: hurt_player(1.5, "poison")

func _water_chain(i: int) -> void:
	var fp := sw.pos[i]
	terrain.electrify(fp, 130.0, 1.4)
	var c := grid.query(fp, 260.0, sw)
	var near := []                                    # copied: hit() can run other grid queries
	for q in c: near.append(grid.results[q])
	var hits := 0
	var pts := PackedVector2Array([fp])
	var dmg := weapon_damage_base() * 0.8
	for j in near:
		if j == i or sw.hp[j] <= 0.0 or (sw.flags[j] & Swarm.NO_TARGET) != 0: continue
		if not terrain.is_liquid(sw.pos[j]) or terrain.is_frozen(sw.pos[j]): continue
		hit(j, dmg, 1 << Content.El.LIGHT, Vector2.ZERO, 0.0, 1)
		sw.apply_status(j, Content.El.LIGHT, 1.0, 2.0)
		terrain.electrify(sw.pos[j], 40.0, 1.0)
		pts.append(sw.pos[j])
		hits += 1
		if hits >= 10: break
	if hits > 0:
		metrics.terrain.shock += 1
		for k in range(1, pts.size()):
			fx.append({"k": "arc", "pos": fp, "col": Color("bfe8ff"), "life": 0.22, "t": 0.0, "pts": PackedVector2Array([fp, pts[k]])})

func _resolve_reactions() -> void:
	var budget := Content.REACT_BUDGET
	var guard := 0
	while not react_q.is_empty() and guard < 200:
		guard += 1
		var job: Array = react_q.pop_front()
		if budget <= 0:
			metrics.react_dropped += 1
			continue
		var i := sw.index_of(job[0])
		if i < 0:
			continue
		budget -= 1
		_react(i, Content.REACTIONS[job[1]], int(job[2]), bool(job[3]))
	react_q.clear()

func _react(i: int, R: Dictionary, depth: int, echo: bool) -> void:
	metrics.reactions += 1
	metrics.react_by[R.id] = int(metrics.react_by.get(R.id, 0)) + 1
	metrics.cascade_max = maxi(metrics.cascade_max, depth + 1)
	var at := sw.pos[i]
	var scale := (1.0 + 0.05 * lvl) * stats.value("reaction_damage", 1.0) * pow(Content.REACT_FALLOFF, depth) * (0.5 if echo else 1.0)
	var col := Content.col(R.col)
	var spread_m := (1 << int(R.spread)) if int(R.spread) >= 0 else 0
	if t - float(_label_t.get(R.id, -9.0)) > 0.35:       # one label per reaction kind per 0.35 s
		_label_t[R.id] = t
		_text(at + Vector2(0, -18), 0.0, col, 3, -1, R.name)
		Sfx.play("react" if R.id == "thermal" else "r_" + String(R.id))
	match R.id:
		"septic":
			var pay: float = sw.dot_dps(i) * maxf(sw.pois_t[i], sw.bleed_t[i]) * float(R.payout) * scale
			sw.consume_status(i, Content.El.CHAOS)
			sw.consume_status(i, Content.El.PHYS)
			hit(i, pay, 0, Vector2.ZERO, 0.0, depth + 1)
		"frostbite":
			sw.set_freeze(i, float(R.freeze))
			hit(i, float(R.dmg) * scale, 0, Vector2.ZERO, 0.0, depth + 1)
		"hemoarc":
			_chain_arc(i, int(R.arc), float(R.dmg) * scale + sw.bleed[i] * 6.0 * scale, spread_m, depth + 1)
		_:
			var c := grid.query(at, float(R.r), sw)
			var hl := grid.results.slice(0, c)
			var debuff := R.has("debuff")                     # the reaction's fields read once, not per foe (R60)
			var cond := float(R.get("debuff", 0.0))
			var rd := float(R.dmg) * scale
			var rkb := float(R.get("kb", 0.0))
			for q in hl.size():
				var j := hl[q]
				if j >= sw.n or (sw.flags[j] & Swarm.NO_TARGET) != 0: continue
				if debuff: sw.set_cond(j, cond)
				var kd := (sw.pos[j] - at).normalized()
				hit(j, rd, spread_m, kd, rkb, depth + 1)
	fx.append({"k": "ring", "pos": at, "r": 0.0, "max": maxf(40.0, float(R.r)), "col": col, "life": 0.3, "t": 0.0})
	_burst(at, col, 10, 200.0)
	if not echo and has_leg("cascade"):
		react_q.append([sw.uid[i], Content.REACTIONS.find(R), depth, true])

func _chain_arc(i: int, count: int, dmg: float, em: int = 1 << Content.El.LIGHT, depth: int = 0) -> void:
	var cur := i
	var seen := {sw.uid[i]: true}
	var pts := PackedVector2Array([sw.pos[i]])
	for k in count:
		var c := grid.query(sw.pos[cur], 170.0, sw)
		var best := -1
		var bd := INF
		for q in c:
			var j := grid.results[q]
			if seen.has(sw.uid[j]) or (sw.flags[j] & Swarm.NO_TARGET) != 0: continue
			var d := sw.pos[j].distance_squared_to(sw.pos[cur])
			if d < bd:
				bd = d; best = j
		if best < 0: break
		seen[sw.uid[best]] = true
		pts.append(sw.pos[best])
		hit(best, dmg, em, Vector2.ZERO, 0.0, maxi(1, depth))
		cur = best
	if pts.size() > 1:
		fx.append({"k": "arc", "pos": pts[0], "col": Color("fff07a"), "life": 0.18, "t": 0.0, "pts": pts})

## DoT payout every 0.5s per foe.
var _dot_t := 0.0
func _step_dots(dt: float) -> void:
	_dot_t += dt
	if _dot_t < 0.5:
		return
	_dot_t -= 0.5
	var scale := (1.0 + 0.06 * lvl) * stats.value("dot_damage", 1.0) * 0.5
	for i in sw.n:
		var dps := sw.dot_dps(i)
		if dps <= 0.0:
			continue
		if sw.bleed[i] > 0.0 and sw.kb[i].length() > 60.0:
			dps += sw.bleed[i] * 1.1        # bleeding foes being thrown around bleed twice as hard
		var d := dps * scale * sw.ward_mul(i)
		sw.take(i, d)
		# tiny ticks (< 3 damage and < 2% of the foe's life) are pure noise on screen
		if d >= 3.0 or d >= sw.mhp[i] * 0.02:
			var col := el(Content.El.FIRE) if sw.burn[i] >= sw.pois[i] and sw.burn[i] >= sw.bleed[i] else (el(Content.El.CHAOS) if sw.pois[i] >= sw.bleed[i] else el(Content.El.PHYS))
			_text(sw.pos[i], d, col, 4, sw.uid[i])
		metrics.dmg_dealt += d

# ================================================================= projectiles & hostile shots
func _new_proj() -> Proj:
	var p: Proj = _pool.pop_back() if not _pool.is_empty() else Proj.new()
	p.dead = false
	p.bounces = 0
	p.hits.clear()
	p.pierce = 0
	p.chain = 0
	p.el = 0
	p.wid = ""
	p.kind = 0; p.age = 0.0; p.aux = 0.0; p.tick = 0.0
	p.prev = Vector2.INF                     # fired this tick: a pooled shot kept its last life's prev, and was drawn
	                                          # between that old position and its new one until the next tick
	return p

func _step_projs(dt: float) -> void:
	var k := 0
	while k < projs.size():
		var p: Proj = projs[k]
		p.pos += p.vel * dt
		p.life -= dt
		if p.kind != 0 and not p.dead:
			p.age += dt
			if _step_special(p, dt):
				if p.dead:
					_pool.append(p)
					projs[k] = projs[projs.size() - 1]
					projs.pop_back()
				else:
					k += 1
				continue
		if not breakables.is_empty() and shatter(p.pos, p.r):
			p.dead = p.pierce <= 0
		if p.wid == "bolt" and hero_id == "spark" and not p.dead: _ricochet(p)
		if p.life <= 0.0:
			p.dead = true
		else:
			var c := grid.query(p.pos, p.r, sw)
			var hl := grid.results.slice(0, c) if c > 0 else PackedInt32Array()
			for q in hl.size():
				var i := hl[q]
				if (sw.flags[i] & Swarm.NO_TARGET) != 0 or p.hits.has(sw.uid[i]):
					continue
				p.hits.append(sw.uid[i])
				hit(i, p.dmg, p.el, p.vel.normalized(), 140.0, 0)
				_burst(p.pos, Color("bff1ff"), 2, 90.0)
				if p.chain > 0:
					p.chain -= 1
					var nx := _chain_target(p, i)
					if nx >= 0:
						p.vel = (sw.pos[nx] - p.pos).normalized() * p.vel.length()
						p.life = maxf(p.life, 0.6)
						break
				if p.pierce <= 0:
					p.dead = true
					break
				p.pierce -= 1
		if p.dead:
			_pool.append(p)
			projs[k] = projs[projs.size() - 1]
			projs.pop_back()
		else:
			k += 1

## The Sparkcaller's ricochet (0.10.0): a Rime Bolt that meets a STONE prop (rock, wall, pillar:
## PropLayout.TAG_STONE) glances off it, RICOCHET_MAX times at most, each bounce RICOCHET_K x its damage and
## a spark burst; the next stone it meets shatters it.
const RICOCHET_MAX := 2
const RICOCHET_K := 1.25
func _ricochet(p: Proj) -> void:
	var arr := terrain.props_near(p.pos)
	if arr.is_empty(): return
	var tags := terrain.props_near_tags(p.pos)
	for j in range(0, arr.size(), 4):
		if tags[j / 4] != PropLayout.TAG_STONE: continue
		var c := Vector2(arr[j], arr[j + 1])
		var rr := arr[j + 2] + p.r
		var d := p.pos - c
		if d.length_squared() >= rr * rr: continue
		var nrm := d.normalized() if d.length_squared() > 1e-6 else -p.vel.normalized()
		if p.vel.dot(nrm) >= 0.0: continue                # already flying out of it
		if p.bounces >= RICOCHET_MAX:
			p.dead = true
			_burst(p.pos, Color("bff1ff"), 4, 120.0)
			return
		p.vel = p.vel.bounce(nrm)
		p.pos = c + nrm * (rr + 0.5)
		p.dmg *= RICOCHET_K
		p.bounces += 1
		p.hits.clear()                                     # the glancing bolt can strike again
		p.life = maxf(p.life, 0.5)
		metrics.spark_ricochets = int(metrics.get("spark_ricochets", 0)) + 1
		if p.bounces == RICOCHET_MAX: moment.emit("ricochet", {"bounces": p.bounces})
		fx.append({"k": "spark_burst", "pos": p.pos, "col": Color("aef4ff"), "life": 0.25, "t": 0.0})
		_burst(p.pos, Color("d8fbff"), 6, 170.0)
		Sfx.play_at("ice", p.pos, 1.4)
		return

## Mines, glaives, wisps and totems. Returns true when the shot handled its own collisions this frame.
func _step_special(p: Proj, dt: float) -> bool:
	match p.kind:
		1:  # mine: arms after a moment, bursts when a foe is close or its time runs out near foes
			if p.life <= 0.0: p.dead = true
			elif p.age > 0.35 and grid.nearest(p.pos, 24.0, sw) >= 0:
				nova_at(p.pos, p.aux, p.dmg, p.el, Color("ff9a4a"), 220.0)
				_burst(p.pos, Color("ff9a4a"), 8, 180.0)
				Sfx.play_at("mine_pop", p.pos)
				p.dead = true
			return true
		2:  # glaive: slows, turns back at the top of its arc, forgets who it cut, flies home
			if p.aux < 0.5:
				p.vel *= maxf(0.0, 1.0 - 2.6 * dt)
				if p.age > 0.55:
					p.aux = 1.0
					p.hits.clear()
			else:
				var home := pp - p.pos
				if home.length() < 22.0 or p.life <= 0.0:
					p.dead = true
					return true
				p.vel = p.vel.lerp(home.normalized() * 560.0, minf(1.0, dt * 9.0))
			return false                     # ordinary collisions (it pierces everything)
		3:  # wisp: steers toward the nearest foe
			p.tick -= dt
			if p.tick <= 0.0:
				p.tick = 0.12
				var j := nearest_target(p.pos, 300.0)
				if j >= 0:
					var want := (sw.pos[j] - p.pos).normalized() * 330.0
					p.vel = p.vel.lerp(want, 0.45)
			return false
		4:  # totem: fires a shard at the nearest foe in range
			if p.life <= 0.0:
				p.dead = true
				return true
			p.tick -= dt
			if p.tick <= 0.0:
				p.tick = maxf(0.12, p.aux * stats.value("cooldown", 1.0, wlocal["totem"]))
				var j := nearest_target(p.pos, 300.0)
				if j >= 0:
					var d := (sw.pos[j] - p.pos).normalized()
					var sh := _shot("totem", p.pos, d * 460.0, p.dmg, 5.0, 0.8, int(stats.value("pierce", 0.0, wlocal["totem"])), Color("c8f6ff"))
					sh.el = p.el
			return true
	return false

func _chain_target(p: Proj, from_i: int) -> int:
	var c := grid.query(sw.pos[from_i], 220.0, sw)
	var best := -1
	var bd := INF
	for q in c:
		var j := grid.results[q]
		if p.hits.has(sw.uid[j]) or (sw.flags[j] & Swarm.NO_TARGET) != 0: continue
		var d := sw.pos[j].distance_squared_to(p.pos)
		if d < bd:
			bd = d; best = j
	return best

func _step_eshots(dt: float) -> void:
	var k := 0
	while k < eshots.size():
		var q: Proj = eshots[k]
		q.pos += q.vel * dt
		q.life -= dt
		if q.life <= 0.0:
			q.dead = true
		elif q.pos.distance_squared_to(pp) < (q.r + 10.0) * (q.r + 10.0):
			q.dead = hurt_player(q.dmg, "a projectile") or roll_t <= 0.0
		if q.dead:
			_pool.append(q)
			eshots[k] = eshots[eshots.size() - 1]
			eshots.pop_back()
		else:
			k += 1

func spawn_eshot(at: Vector2, vel: Vector2, dmg: float, r: float = 6.0, col: Color = Color("ff6a6a"), life: float = 5.0) -> void:
	if eshots.size() >= 360:
		return
	var q: Proj = _new_proj()
	q.pos = at; q.vel = vel; q.dmg = dmg; q.r = r; q.col = col; q.life = life
	eshots.append(q)

# ================================================================= telegraphs (unified hazard system)
func add_tele(shape: int, at: Vector2, r: float, arm: float, life: float, dmg: float, hostile: bool, friendly: bool, el: int, col: Color, tag: String) -> Tele:
	var z := Tele.new()
	z.shape = shape; z.pos = at; z.r = r; z.arm = arm; z.arm_max = maxf(0.001, arm); z.life = life; z.dmg = dmg
	z.hostile = hostile; z.friendly = friendly; z.el = el; z.col = col; z.tag = tag
	if teles.size() < 64:
		teles.append(z)
	return z

func tele_contains(z: Tele, p: Vector2, pad: float) -> bool:
	match z.shape:
		0: return p.distance_to(z.pos) < z.r + pad
		1:
			var v1 := p - z.pos
			var d := v1.length()
			if d >= z.r + pad or d <= z.r2 - pad: return false
			return z.gap_ang <= 0.0 or d < GAP_CORE or absf(v1.angle_to(z.gap_dir)) >= z.gap_ang * 0.5    # no harm inside the gap
		2:
			var a := z.pos
			var b := z.pos + z.dir * z.length
			var ab := b - a
			var tt := clampf((p - a).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
			return p.distance_to(a + ab * tt) < z.width * 0.5 + pad
		3:
			var v := p - z.pos
			return v.length() < z.r + pad and absf(v.angle_to(z.dir)) < z.ang
	return false

func _step_teles(dt: float) -> void:
	var k := 0
	while k < teles.size():
		var z: Tele = teles[k]
		if z.follow: z.pos = pp
		if z.spin != 0.0: z.dir = z.dir.rotated(z.spin * dt)
		if z.arm > 0.0:
			z.arm -= dt
			if z.arm <= 0.0:
				_tele_bite(z)
				if z.life <= 0.0: z.done = true
		else:
			if z.shrink != 0.0:
				var sh := z.shrink * clampf(z.life - z.slam, 0.0, dt)      # never past where the shrink ends
				z.r -= sh
				z.r2 = maxf(0.0, z.r2 - sh)
			z.life -= dt
			if z.slam > 0.0 and z.life <= z.slam:
				z.r2 = 0.0                                             # the slam: the whole disc
				if not z.slam_cued:
					z.slam_cued = true
					Sfx.play("tele_seal", 0.7)
			z.tk -= dt
			if z.tk <= 0.0:
				z.tk = z.tick
				_tele_bite(z)
			if z.life <= 0.0: z.done = true
		if k >= teles.size() or teles[k] != z:         # a bite changed the list: a death's end_run takes the Lockdown ring
			k = teles.find(z)                          # out (remove_at: z moves down, those before it were stepped), a
			if k < 0: return                           # boss's death clears every telegraph (z is gone)
		if z.block and z.arm <= 0.0 and not z.done: _tele_block(z)
		if z.done:
			teles[k] = teles[teles.size() - 1]
			teles.pop_back()
		else:
			k += 1

func _tele_bite(z: Tele) -> void:
	if z.hostile and jump_t <= 0.0 and tele_contains(z, pp, 8.0):     # ground hazards miss a hero in the air
		hurt_player(z.dmg, z.tag, not z.true_dmg, z.iframes)
	if z.friendly:
		var reach := z.r if z.shape != 2 else z.length
		var c := grid.query(z.pos, reach, sw)
		var hl := grid.results.slice(0, c)
		for q in hl.size():
			var i := hl[q]
			if i < sw.n and (sw.flags[i] & Swarm.NO_TARGET) == 0 and tele_contains(z, sw.pos[i], sw.rad[i]):
				hit(i, z.dmg, (1 << z.el) if z.el >= 0 else 0, (sw.pos[i] - z.pos).normalized(), 60.0, 0)
	if z.arm_max > 0.05 and z.life <= 0.0 and z.gap_ang <= 0.0 and not z.block:     # one-shot slams leave a mark (a seal or flames just fade)
		_burst(z.pos, z.col, 12, 220.0)
		shake = minf(1.0, shake + 0.25)

## A blocking line (a Firebrand's flames), once armed: a hero on the ground in it, body included, is put back out on the side
## it stands on (the side it came from if it stands on the middle line), and keeps no walking speed into it.
func _tele_block(z: Tele) -> void:
	if jump_t > 0.0 or z.shape != 2:
		return
	var ab := z.dir * z.length
	var c := z.pos + ab * clampf((pp - z.pos).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
	var v := pp - c
	var need := z.width * 0.5 + HERO_R
	var d := v.length()
	if d >= need:
		return
	var out := v / d if d > 0.5 else (prev_pp - c).normalized()
	if out == Vector2.ZERO: out = z.dir.orthogonal()
	var q := c + out * (need + 0.5)
	pp = terrain.move(pp, q, HERO_R) if terrain != null else q
	if vel.dot(out) < 0.0: vel -= out * vel.dot(out)

# ================================================================= pickups & gems
func add_gem(at: Vector2, v: float) -> void:
	if gem_n >= GEM_CAP:
		gem_val[rng.randi_range(0, GEM_CAP - 1)] += v
		return
	if gem_pos.size() < GEM_CAP:
		gem_pos.resize(GEM_CAP); gem_val.resize(GEM_CAP); gem_mag.resize(GEM_CAP); gem_age.resize(GEM_CAP)
	gem_pos[gem_n] = at
	gem_val[gem_n] = v
	gem_mag[gem_n] = 0
	gem_age[gem_n] = 0.0
	gem_n += 1

func add_pick(at: Vector2, k: String, v: float = 0.0, data = null, life: float = 30.0) -> Dictionary:
	var d := {"pos": at + Vector2(randf_range(-10, 10), randf_range(-10, 10)), "k": k, "v": v, "life": life, "mag": false, "data": data}
	picks.append(d)
	return d

func vacuum() -> void:
	for i in gem_n: gem_mag[i] = 2
	for p in picks: p.mag = true

func _step_pickups(dt: float) -> void:
	var rad := 70.0 * stats.value("pickup", 1.0)
	var xm := stats.value("xp_gain", 1.0) * (1.0 + minf(0.5, combo * 0.002))
	var i := 0
	while i < gem_n:
		var g := gem_pos[i]
		var d := g.distance_to(pp)
		gem_age[i] += dt
		if d < rad and gem_mag[i] == 0: gem_mag[i] = 1
		if gem_mag[i] > 0:
			var sp := (850.0 if gem_mag[i] == 2 else 380.0) * dt
			gem_pos[i] = g.move_toward(pp, sp)
		elif gem_age[i] > 3.0:
			# shard gravity: XP left behind by distant kills drifts home, accelerating with age,
			# so ranged builds are not punished for killing far away
			gem_pos[i] = g.move_toward(pp, (60.0 + 45.0 * (gem_age[i] - 3.0)) * dt)
		if d < 14.0:
			xp += gem_val[i] * xm
			Sfx.play("gem")
			gem_n -= 1
			gem_pos[i] = gem_pos[gem_n]; gem_val[i] = gem_val[gem_n]; gem_mag[i] = gem_mag[gem_n]; gem_age[i] = gem_age[gem_n]
		else:
			i += 1
	var k := picks.size() - 1
	while k >= 0:
		var p: Dictionary = picks[k]
		p.life -= dt
		var d2: float = p.pos.distance_to(pp)
		if d2 < rad: p.mag = true
		if not p.mag and p.k in DRIFT and p.get("age", 0.0) > 3.0:
			p.pos = p.pos.move_toward(pp, (60.0 + 45.0 * (p.age - 3.0)) * dt)
		p.age = p.get("age", 0.0) + dt
		if p.mag:
			p.pos = p.pos.move_toward(pp, (850.0 if d2 > rad else 360.0) * dt)
		if d2 < 18.0:
			picks.remove_at(k)
			collect(p)
		elif p.life <= 0.0 and p.k != "item" and p.k != "lore" and p.k != "fragment":
			picks.remove_at(k)
		k -= 1

const DRIFT := ["coin", "currency", "progress", "splinter"]

## A fragment pickup's banner line: how many of the three kinds `have` (Save.data.fragments) holds, named in the order Rupture,
## Greed, Dread ("2 of 3: Rupture and Greed. Collect all three to summon the Shard Herald.").
static func fragment_line(have: Dictionary) -> String:
	var names := PackedStringArray()
	for k in ["rupture", "greed", "dread"]:
		if int(have.get(k, 0)) > 0: names.append(String(k).capitalize())
	if names.size() >= 3: return "3 of 3: Rupture, Greed and Dread. Offer them to summon the Shard Herald."
	if names.is_empty(): return "Collect all three to summon the Shard Herald."
	return "%d of 3: %s. Collect all three to summon the Shard Herald." % [names.size(), " and ".join(names)]

func collect(p: Dictionary) -> void:
	match p.k:
		"coin":
			gold += p.v * stats.value("gold_find", 1.0) * (2.0 if has_leg("greed") else 1.0)
			Sfx.play("coin")
		"heart": hp = minf(max_hp, hp + max_hp * 0.25); Sfx.play("heal")
		"orb": hp = minf(max_hp, hp + max_hp * ORB_HEAL); Sfx.play("heal", 1.3, 0.6)
		"magnet": vacuum(); toast.emit("Vacuum Orb", Color("8b6bff")); Sfx.play("pick_power")
		"frenzy": buffs.add("frenzy"); toast.emit("Overclock", Content.col(Content.BUFFS.frenzy.col)); Sfx.play("pick_power")
		"aegis": buffs.add("aegis"); toast.emit("Aegis", Color("ffd24a")); Sfx.play("pick_power")
		"vital": buffs.add("vital"); toast.emit("Vital Surge", Color("5dff6b")); Sfx.play("pick_power")
		"nuke":
			nova_at(pp, view_r, weapon_damage_base() * 9.0, (1 << Content.El.FIRE) | (1 << Content.El.PHYS), Color("e9fbff"), 380.0, true)     # on screen only (R51)
			eshots.clear()
			flash = 0.3; shake = 1.0
			toast.emit("Shard Nova", Color("9fefff"))
			Sfx.play("pick_power")
		"item": _take_item(p.data)
		"currency":
			currency_run[p.data] = int(currency_run.get(p.data, 0)) + 1
			Save.add_currency(p.data)
			toast.emit(Content.CURRENCY[p.data].name, Content.col(Content.CURRENCY[p.data].col))
			Sfx.play("pick_currency")
		"lore":
			var id: int = int(p.data)
			if not Save.data.lore.has(id):
				Save.data.lore.append(id)
				Save.mark_dirty()
				lore_run.append(id)
				banner.emit(Content.LORE[id][0], Content.LORE[id][1], Color("e8dcc0"))
				if Save.data.lore.size() % Content.LORE_SET == 0:
					toast.emit("Lore set complete: +5% damage, +10 life", Color("e8dcc0"))
					_apply_meta()
		"fragment":
			Save.data.fragments[p.data] = int(Save.data.fragments.get(p.data, 0)) + 1
			frags_run[p.data] = int(frags_run.get(p.data, 0)) + 1
			Save.mark_dirty()
			# a moment (0.13, the owner's call): the banner in the kind's colour with how many kinds are held, a burst and a ring at the
			# hero and a chime. Feed only, no w.rng draw: Reduce flashing is the views' to apply (they never reach the sim)
			var kc := Content.fragment_col(String(p.data))
			banner.emit("Fragment of " + String(p.data).capitalize(), fragment_line(Save.data.fragments), kc, 4.5)   # 4.5 s: the 59-72 character line is read, not glimpsed
			_burst(pp, kc, 18, 240.0)
			fx.append({"k": "ring", "pos": pp, "r": 0.0, "max": 150.0, "col": kc, "life": 0.5, "t": 0.0})
			Sfx.play("fragment")
		"splinter":
			Save.data.splinters = int(Save.data.splinters) + int(p.v)
			if Save.data.splinters >= 10:
				Save.data.splinters -= 10
				add_pick(pp, "fragment", 0.0, "rupture")
			Save.mark_dirty()
		"flask":
			flasks[1] = {"id": p.data, "c": 40.0, "max": 40.0, "cost": 20.0}
			toast.emit(Content.FLASK_NAME[p.data], Color("c9f3ff"))
		"progress": progress = minf(Content.GR_PROGRESS, progress + p.v)
		"pylon", "shrine": pass        # world objects handled by the Director

func _take_item(it: Dictionary) -> void:
	metrics.items += 1
	loot_run.append(it)
	var cur: Dictionary = Save.data.equipped.get(it.slot, {})
	var upgrade := Items.score(it) > Items.score(cur) + 0.5
	if upgrade and Save.opt("auto_equip"):
		if not cur.is_empty(): stash_add(cur)
		equip(it)
		toast.emit("Equipped " + Items.name_of(it), Content.col(Content.RARITY_COL[it.rarity]))
	elif not upgrade and int(it.rarity) < int(Save.opt("auto_salvage")):
		_salvage_found(it)                           # Nim's "salvage on the way": no upgrade, below the chosen rarity
	else:
		stash_add(it)
	item_found.emit(it, upgrade and not Save.opt("auto_equip"))

## Salvage on the way (Nim's bench, option "auto_salvage"): a find is broken down as it is picked up.
var salvaged_run := 0
var salvaged_scrap := 0
func _salvage_found(it: Dictionary) -> void:
	var y := Camp.salvage_yield(it)
	Camp.add_yield(Save.data, y)
	salvaged_run += 1
	salvaged_scrap += int(y.get("scrap", 0))
	Save.mark_dirty()

## A full stash (STASH_CAP) makes room by salvaging, at Nim's rates (Camp.salvage_yield: shards and scrap), the
## weakest unlocked item below Legendary, the new one included: the lowest rarity first, then the lowest score.
## A locked item or a Legendary is never salvaged unasked; with nothing else to give up, the stash goes over the cap.
var _stash_full_told := false
func stash_add(it: Dictionary) -> void:
	var d: Dictionary = Save.data
	var st: Array = d.stash
	if st.size() >= STASH_CAP:
		var worst: Dictionary = {}
		var wk := INF
		for c in st + [it]:
			if int(c.rarity) >= Content.Rarity.LEGENDARY or Camp.is_locked(d, c): continue
			var k := float(c.rarity) * 1.0e6 + Items.score(c)
			if k < wk:
				wk = k
				worst = c
		if not worst.is_empty():
			Camp.add_yield(d, Camp.salvage_yield(worst))
			if not _stash_full_told:
				_stash_full_told = true
				toast.emit("Stash full: the weakest finds are salvaged", Color("c9b79a"))
			if worst == it:
				Save.mark_dirty()
				return
			st.erase(worst)
	st.append(it)
	if not d.has("new_items"): d["new_items"] = []
	d.new_items.append(int(it.uid))                  # marked NEW on the Gear page until seen there
	Save.mark_dirty()

func equip(it: Dictionary) -> void:
	Save.data.equipped[it.slot] = it
	stats.set_source("item:" + it.slot, Items.mods(it))
	Save.mark_dirty()

# ================================================================= drops
func ilvl() -> int:
	var b := 1 + stage * 6 + int(rt() / 30.0)
	if mode == "atlas": b += int(node.tier) * 4
	if mode == "rift": b += gr_level * 2
	if mode == "pinnacle": b = 45
	return clampi(b, 1, 50)

func drop_item(at: Vector2, rarity_floor: int = 0, slot: String = "") -> void:
	var r := Items.roll_rarity(rng, stats.value("item_rarity", 1.0) - 1.0 + (0.5 if director.eclipse() else 0.0), rarity_floor)
	var lf := int(Save.opt("loot_filter"))
	if (lf == 1 and r == Content.Rarity.NORMAL) or (lf == 2 and r < Content.Rarity.RARE):
		gold += 2.0 * (r + 1)      # filtered items are auto-sold
		return
	var it := Items.make(slot if slot != "" else Items.random_slot(rng), r, ilvl(), rng)
	add_pick(at, "item", 0.0, it, 999.0)
	match r:
		Content.Rarity.MAGIC: Sfx.play_at("drop_magic", at)
		Content.Rarity.RARE: Sfx.play("drop_rare")
		Content.Rarity.LEGENDARY:
			Sfx.play("drop_legendary")
			banner.emit("Legendary drop!", Items.name_of(it), Content.col(Content.RARITY_COL[3]))

func drop_currency(at: Vector2, n: int = 1) -> void:
	for k in n:
		var tot := 0
		for c in Content.CURRENCY_WEIGHT: tot += Content.CURRENCY_WEIGHT[c]
		var r := rng.randi_range(0, tot - 1)
		for c in Content.CURRENCY_IDS:
			r -= Content.CURRENCY_WEIGHT[c]
			if r < 0:
				add_pick(at, "currency", 0.0, c, 60.0)
				Sfx.play_at("drop_currency", at)
				break

func drop_lore(at: Vector2) -> void:
	var missing: Array = []
	for k in Content.LORE.size():
		if not Save.data.lore.has(k): missing.append(k)
	if not missing.is_empty():
		add_pick(at, "lore", 0.0, missing[rng.randi_range(0, missing.size() - 1)], 999.0)

func drop_powerup(at: Vector2) -> void:
	var n := 0
	for p in picks:
		if ["magnet", "frenzy", "aegis", "vital", "nuke"].has(p.k): n += 1
	if n >= 3: return
	var opts := [["magnet", 30], ["vital", 26], ["frenzy", 22], ["nuke", 14], ["aegis", 8]]
	var r := rng.randi_range(0, 99)
	for o in opts:
		r -= o[1]
		if r < 0:
			add_pick(at, o[0], 0.0, null, 25.0)
			return

func loot_shower(at: Vector2, items: int, cur: int, coins: int, floor_r: int = 1) -> void:
	for k in items: drop_item(at + Vector2(randf_range(-40, 40), randf_range(-40, 40)), floor_r)
	drop_currency(at, cur)
	for k in coins: add_pick(at + Vector2(randf_range(-50, 50), randf_range(-50, 50)), "coin", 3.0)

# ================================================================= kills
func _reap() -> void:
	var i := sw.n - 1
	while i >= 0:
		if sw.hp[i] <= 0.0:
			_on_kill(i)
			sw.remove(i)
		i -= 1

func _on_kill(i: int) -> void:
	var f := sw.flags[i]
	var k := sw.kind[i]
	var at := sw.pos[i]
	if (f & Swarm.F_ALLY) != 0:
		return
	_note_kill()
	if contagion != null: contagion.on_kill(i)
	kills += 1
	var kid: String = Content.ENEMIES[k].id
	bestiary_run[kid] = int(bestiary_run.get(kid, 0)) + 1
	combo += 1
	combo_t = 3.5
	best_combo = maxi(best_combo, combo)
	_add_fury(FURY_PER_KILL)
	charge_ult(0.6)
	var elite := (f & Swarm.F_ELITE) != 0
	if deaths.size() < 48:
		deaths.append([at, _foe_col(k), sw.rad[i], elite or (f & (Swarm.F_EXILE | Swarm.F_GOBLIN)) != 0, k, (pp - at).normalized(), sw.uid[i]])
	gain_flask(4.0 if elite else 1.0)
	relight(0.5 if (f & (Swarm.F_BOSS | Swarm.F_EXILE | Swarm.F_RIFTG)) != 0 else (0.05 if elite else LIGHT_PER_KILL))
	_burst(at, _foe_col(k), 14 if elite else 5, 200.0 if elite else 120.0)
	director.on_kill(i, at)
	hoard += 15.0 if elite else (60.0 if (f & (Swarm.F_BOSS | Swarm.F_EXILE | Swarm.F_RIFTG)) != 0 else 1.0)
	if elite and sw.burn[i] > 0.0: metrics.burn_elites = int(metrics.get("burn_elites", 0)) + 1
	if sw.freeze_t[i] > 0.0: metrics.frozen_kills = int(metrics.get("frozen_kills", 0)) + 1
	# the fight leaves its marks: blood where the big ones fall, poison where spitters burst
	if k == Content.E.SPITTER: terrain.pour(at, 30.0, Terrain.Surf.POISON, 12.0)
	elif elite or k == Content.E.BRUTE: terrain.pour(at, 32.0 if elite else 18.0, Terrain.Surf.BLOOD, 14.0)
	elif rng.randf() < 0.06: terrain.pour(at, 12.0, Terrain.Surf.BLOOD, 10.0)
	if (f & (Swarm.F_BOSS | Swarm.F_HERALD | Swarm.F_RIFTG | Swarm.F_EXILE | Swarm.F_GOBLIN)) != 0:
		bosses.on_kill(i, at)
		return
	add_gem(at, sw.xp[i] * (4.0 if elite else 1.0))
	if champ_uids.has(sw.uid[i]):
		champ_uids.erase(sw.uid[i])
		champions_slain += 1
		for g in 10: add_gem(at + Vector2(randf_range(-40, 40), randf_range(-40, 40)), need * 0.12)
		vacuum()
		hoard += 80.0
		gain_flask(40.0)
		hitstop = maxf(hitstop, 0.12)
		banner.emit("Champion slain", "Its hoard is yours.", Color("ffd84a"))
	if mode == "rift":
		progress = minf(Content.GR_PROGRESS, progress + (1.2 if elite else 0.07))
		if elite: add_pick(at, "progress", 2.5, null, 20.0)
	if k == Content.E.SPLITTER:
		for s in 3:
			if not sw.full(): spawn_foe(Content.E.MINI, at + Vector2(randf_range(-14, 14), randf_range(-14, 14)), 0)
	var qty := stats.value("item_quantity", 1.0)
	if elite:
		hitstop = maxf(hitstop, 0.04)
		Sfx.play_at("kill_elite", at)
		for c in 3: add_pick(at, "coin", 2.0 * (1.5 if season == "avarice" else 1.0))
		if rng.randf() < 0.35: add_pick(at, "heart")
		if rng.randf() < 0.4: drop_powerup(at)
		if rng.randf() < 0.18 * qty * (1.4 if season == "mirrored" else 1.0): drop_item(at, Content.Rarity.MAGIC)
		if rng.randf() < 0.12 * qty: drop_currency(at)
		if rng.randf() < 0.05: add_pick(at, "flask", 0.0, Content.UTIL_FLASKS[rng.randi_range(0, 3)])
		if (sw.affix[i] & Content.Aff.VOLATILE) != 0 or has_mod("volatile"):
			add_tele(0, at, 60.0, 0.7, 0.0, 9.0 * sw.dmg[i] / 6.0, true, false, -1, Color(1, 0.55, 0.2, 0.6), "volatile")
		elif rule(4):                               # Torment IV: every elite bursts
			add_tele(0, at, 60.0, 0.7, 0.0, 9.0 * sw.dmg[i] / 6.0, true, false, -1, Color(1, 0.55, 0.2, 0.6), "volatile")
			_rule_note(4)
		if season == "ethereal": _ethereal(k, at)
		if season == "avarice":
			add_tele(0, at, 50.0, 0.8, 0.0, 6.0, true, false, -1, Color(1, 0.85, 0.2, 0.6), "avarice")
	else:
		if rng.randf() < 0.012: drop_powerup(at)
		if rng.randf() < 0.004 * qty: drop_item(at)
		if rng.randf() < 0.006 * qty: drop_currency(at)
		var rc := rng.randf()
		if k == Content.E.BRUTE:
			if rc < 0.45: add_pick(at, "coin", 3.0)
		elif rc < 0.05 * (1.5 if season == "avarice" else 1.0): add_pick(at, "coin", 1.0)
		elif rc > 0.988: add_pick(at, "heart")
	if season == "soulharvest": buffs.add("soulharvest")
	if season == "blight" and rng.randf() < 0.15:
		add_tele(0, at, 40.0, 0.4, 3.0, 3.0, true, false, -1, Color(0.4, 1.0, 0.3, 0.35), "blight")
	if sw.bleed[i] > 0.0 and has_leg("gorefeast"):
		hp = minf(max_hp, hp + max_hp * 0.01)
	if not elite: Sfx.play("kill_big" if k == Content.E.BRUTE or k == Content.E.CHARGER or k == Content.E.BREACH else "kill")

# ================================================================= executions and Fury (spec D)
## An elite or champion under STAGGER_FRAC of its life (life only: a full shield does not hold it up) staggers, and the
## hero within EXEC_R + its radius executes it. Never a boss flag (Swarm.BOSSES), an echo or a shrouded foe (Swarm.NO_TARGET).
## Every mode.
const EXEC_R := 60.0
const STAGGER_FRAC := 0.2
## Fury: every kill adds FURY_PER_KILL (full at 150 in a chain), an execution FURY_EXEC more. A full meter waits (it reads
## READY, fury_ready()) and does not drain; Berserk starts (Content.BUFFS.berserk) when the hero executes a staggered foe
## with it full, and Fury returns to 0. None is gained in Berserk. A meter not full drains FURY_DECAY a second once the combo
## has lapsed.
const FURY_PER_KILL := 100.0 / 150.0
const FURY_EXEC := 15.0
const FURY_DECAY := 10.0
const ORB_HEAL := 0.05            # a health orb (collect "orb"): 5% of max life; an execution drops 3-5
const EXEC_HAPTIC_MS := 30
var fury := 0.0

## The foe step: foe i's stagger follows its life (a Vampiric bite can lift it back out), and the hero in reach executes it.
## Nothing once the run is over (R43: a death earlier in the same foe step ends it).
func _stagger(i: int, f: int) -> void:
	if over or (f & (Swarm.BOSSES | Swarm.NO_TARGET)) != 0 or sw.hp[i] <= 0.0: return
	var low := sw.hp[i] < sw.mhp[i] * STAGGER_FRAC
	if low != ((f & Swarm.F_STAGGER) != 0): sw.set_flags(i, f ^ Swarm.F_STAGGER)
	var r := EXEC_R + sw.rad[i]
	if low and sw.pos[i].distance_squared_to(pp) <= r * r: execute(i)

## Kills staggered foe i: its life goes to 0 and the reap at the end of the tick runs _on_kill (the grid and the foe
## loops hold indices, so nothing is removed mid-tick). 3-5 health orbs, ultimate charge, Fury, a hit-stop, the sound.
func execute(i: int) -> void:
	if i < 0 or i >= sw.n or sw.hp[i] <= 0.0: return
	var f := sw.flags[i]
	if (f & Swarm.F_STAGGER) == 0 or (f & (Swarm.BOSSES | Swarm.NO_TARGET)) != 0: return
	var at := sw.pos[i]
	sw.set_hp(i, 0.0)
	var n := rng.randi_range(3, 5)
	for k in n:
		var o := add_pick(at + Vector2.from_angle(TAU * k / n) * 18.0, "orb", 0.0, null, 20.0)
		o.mag = true                  # they fly to the hero, who stands within reach
	charge_ult(8.0)
	if fury_ready(): _start_berserk()
	else: _add_fury(FURY_EXEC)
	hitstop = maxf(hitstop, 0.08)
	shake = minf(1.0, shake + 0.3)   # the view scales shake by Options' screen shake
	metrics.executions += 1
	fx.append({"k": "ring", "pos": at, "r": 0.0, "max": 90.0, "col": Content.STAGGER, "life": 0.3, "t": 0.0})
	_burst(at, Content.STAGGER, 16, 240.0)
	Sfx.play("execute")
	if not headless and bool(Save.opt("haptics")): Input.vibrate_handheld(EXEC_HAPTIC_MS)

func berserk() -> bool:
	return buffs.has("berserk")

## The meter is full and Berserk is not running: the next execution starts it. The meter is a float sum, so full is
## within 1e-4 of 100 (R15: 150 kills of 100/150 sum to 99.99999...).
func fury_ready() -> bool:
	return not over and not berserk() and fury >= 100.0 - 1.0e-4

## No Fury once the run is over (R43): kills reaped after a death in the same tick would refill the meter that end_run
## had cleared. A full meter only waits: Berserk starts in execute.
func _add_fury(v: float) -> void:
	if over or berserk(): return
	fury = minf(100.0, fury + v)

func _start_berserk() -> void:
	fury = 0.0
	buffs.add("berserk")
	metrics.berserks += 1
	toast.emit("Berserk", Content.col(Content.BUFFS.berserk.col))
	Sfx.play("pick_power", 0.7)

## After the combo update in _step: an unfilled meter drains once the chain has lapsed (a READY one waits for its
## execution); Berserk's seconds are counted (bal_sim).
func _step_fury(dt: float) -> void:
	if combo_t <= 0.0 and fury > 0.0 and not fury_ready(): fury = maxf(0.0, fury - FURY_DECAY * dt)
	if berserk(): metrics.berserk_s += dt

func _ethereal(k: int, at: Vector2) -> void:
	var j := sw.add(k, at, 80.0 * lvl, 150.0, 12.0, 0.0, 0.0, Swarm.F_ALLY, 0)
	if j >= 0:
		sw.set_ai(j, 0, 10.0)

func _foe_col(k: int) -> Color:
	return Content.col(Content.STAGES[stage].acc).lerp(Color.WHITE, 0.2)

# ================================================================= render feed bookkeeping
func _burst(at: Vector2, col: Color, n: int, spd: float) -> void:
	if bursts.size() < 64:
		bursts.append([at, col, n, spd])

## tier: 0 normal, 1 crit, 2 reaction damage, 3 reaction label, 4 DoT tick. At most MAX_TEXTS live at once:
## past ~12 the numbers overlap into an unreadable cloud that hides the hero and the telegraphs.
const MAX_TEXTS := 12
const REACT_LABEL_NEAR := 160.0
const LATE_NUMBERS_T := 240.0                # from 4:00 the plain numbers stay hidden unless Options > Plain damage numbers late is on
func _text(at: Vector2, v: float, col: Color, tier: int, u: int, label: String = "") -> void:
	var opt := int(Save.opt("dmg_numbers"))
	if opt == 0 or (opt == 1 and tier != 1 and tier != 3):
		return
	if tier == 0 and t >= LATE_NUMBERS_T and not bool(Save.opt("late_numbers")):
		return
	if u >= 0 and _agg.has(u):                   # merge hits on one foe within 0.12s into one number
		var e: Dictionary = _agg[u]
		if e.t < 0.12 and e.tier == tier:
			e.v += v
			return
	if tier == 3 and label != "":                # a reaction name already up nearby: that one starts over, none is added
		for t3: Dictionary in texts:
			if t3.tier == 3 and t3.label == label and (t3.pos as Vector2).distance_to(at) < REACT_LABEL_NEAR:
				t3.t = 0.0
				return
	if texts.size() >= MAX_TEXTS:
		# full: a new plain number is simply not shown (O(1); in a big fight hundreds arrive per tick). A crit
		# or a reaction name takes the place of the oldest plain number, or of the oldest entry if none is left
		if tier != 1 and tier != 3:
			return
		var drop := 0
		for j in texts.size():
			var tj: int = texts[j].tier
			if tj != 1 and tj != 3:
				drop = j
				break
		var old: Dictionary = texts[drop]
		if _agg.get(old.uid) == old: _agg.erase(old.uid)
		texts.remove_at(drop)
	var e2 := {"pos": at + Vector2(randf_range(-6, 6), 0), "v": v, "col": col, "tier": tier, "t": 0.0, "uid": u, "label": label}
	texts.append(e2)
	if u >= 0: _agg[u] = e2
	metrics.texts += 1

## A damage-over-time number (Contagion's Burn ticks share _step_dots' colour and tier).
func text_dot(at: Vector2, v: float, u: int) -> void:
	_text(at, v, el(Content.El.FIRE), 4, u)

## An element's colour in the palette the player chose (Content.el_col; the colour-blind option swaps it), for
## damage-over-time numbers, novas and the ground a hero's own fire or poison leaves: one source for every element hue.
func el(e: int) -> Color:
	return Content.el_col(e, colorblind)

func _step_feed(dt: float) -> void:
	var k := texts.size() - 1
	while k >= 0:
		var e: Dictionary = texts[k]
		e.t += dt
		if e.t > (1.0 if e.tier == 3 else 0.65):
			if _agg.get(e.uid) == e: _agg.erase(e.uid)
			texts.remove_at(k)
		k -= 1
	k = fx.size() - 1
	while k >= 0:
		var f: Dictionary = fx[k]
		f.t += dt
		if f.t >= f.life: fx.remove_at(k)
		k -= 1

# ================================================================= level-up choices
## Keystones that take away a control the coach teaches (the roll, flask healing) or all life regeneration: not dealt
## to a profile with fewer than KEYSTONE_NEW_RUNS runs.
const KEYSTONE_NOT_NEW := ["bloodmagic", "ironreflex", "vaal"]
const KEYSTONE_NEW_RUNS := 3
func make_choices() -> Array:
	if lvl in Content.KEYSTONE_LEVELS and keystones.size() < Content.KEYSTONE_LEVELS.find(lvl) + 1:
		# a keystone level dealt three keystones and nothing else: at level 8 of a first run 24% of the deals held only
		# hard drawbacks and 58% offered one that takes away the roll or flask healing the coach had just taught. Until a
		# profile has three runs those three are not dealt, and Second Wind is always there to skip the keystone.
		var newcomer := int((Save.data.get("stats", {}) as Dictionary).get("runs", 0)) < KEYSTONE_NEW_RUNS
		var ks: Array = []
		for id in Content.KEYSTONE_IDS:
			if not keystones.has(id) and not (newcomer and KEYSTONE_NOT_NEW.has(id)): ks.append({"kind": "key", "id": id})
		ks.shuffle()
		return ks.slice(0, 3) + [{"kind": "heal", "id": "skip"}]
	var pool: Array = []
	var evos: Array = []
	var fresh: Array = []                                   # weapons not held yet: at most two offered per level-up
	for id in Content.WEAPON_IDS:
		if not weapons.has(id):
			if weapons.size() < Content.MAX_WEAPONS and weapon_pool.has(id): fresh.append({"kind": "w", "id": id})
		elif int(weapons[id].lv) < 5:
			pool.append({"kind": "w", "id": id})
		elif not weapons[id].evo and int(perks.get(Content.WEAPONS[id].pair, 0)) >= 1:
			evos.append({"kind": "e", "id": id})
	for a in weapons:                                       # fusions: two evolved, unfused weapons (a kindled pair: both at level 5)
		for b in weapons:
			if a < b and fused(a) == "" and fused(b) == "" and ((weapons[a].evo and weapons[b].evo) or (_kindled(a, b) and int(weapons[a].lv) >= 5 and int(weapons[b].lv) >= 5)):
				evos.append({"kind": "fuse", "id": Content.fusion_key(a, b), "a": a, "b": b})
	for id in Content.WEAPON_IDS:
		if weapons.has(id) and weapons[id].gems.size() < Content.SOCKETS:
			for g in Content.GEM_IDS:
				var req: String = Content.GEMS[g].req
				if weapons[id].gems.has(g): continue
				if req == "" or Content.WEAPONS[id].tags.has(req):
					if rng.randf() < 0.22: pool.append({"kind": "g", "id": g, "w": id})
	for id in Content.PERK_IDS:
		if int(perks.get(id, 0)) < 5: pool.append({"kind": "p", "id": id})
	fresh.shuffle()
	pool.append_array(fresh.slice(0, 2))
	pool.shuffle()
	var out: Array = evos.slice(0, 2)
	var seen := {}
	for c in pool:
		if out.size() >= 3 + (1 if lvl >= 10 else 0): break
		var key: String = c.kind + c.id
		if seen.has(key): continue
		seen[key] = true
		out.append(c)
	# a carried weapon below level 5 is always offered: eleven perks diluted the pool, so the starting weapon's level
	# was in 21% of the deals and a player taking it whenever it came evolved at a median level of 20
	var carried := pool.filter(func(c): return c.kind == "w" and weapons.has(c.id))
	if not carried.is_empty() and not out.any(func(c): return c.kind == "w" and weapons.has(c.id)):
		for kind in ["p", "g", "w"]:
			var at := -1
			for i in range(out.size() - 1, -1, -1):
				if out[i].kind == kind:
					at = i
					break
			if at >= 0:
				out[at] = carried[0]
				break
	if out.is_empty(): out.append({"kind": "heal", "id": "heal"})
	return out

## What a weapon's card adds, in numbers: lv is the weapon's level now (0: not carried). A new weapon gives its damage
## and cooldown; a level gives what changes from Content.WEAPONS[id].lv[lv - 1] to lv[lv]: "Damage 9→11 · 2 bolts".
const COUNT_NOUN := {"bolt": "bolts", "orbit": "blades", "storm": "strikes", "lance": "lances", "mine": "mines", "glaive": "glaives",
	"wisp": "wisps", "arc": "foes chained", "meteor": "meteors", "totem": "totems"}
static func level_delta(wid: String, lv: int) -> String:
	var L: Array = Content.WEAPONS[wid].lv
	var b: Dictionary = L[mini(lv, L.size() - 1)]
	var g := func(v: float) -> String: return ("%d" % int(v)) if is_equal_approx(v, roundf(v)) else ("%.2f" % v).trim_suffix("0")
	var out := PackedStringArray()
	if lv <= 0:
		out.append("Damage %s" % g.call(float(b.dmg)))
		if b.has("n") and int(b.n) > 1: out.append("%d %s" % [int(b.n), String(COUNT_NOUN.get(wid, "hits"))])
		if b.has("cd"): out.append("every %ss" % g.call(float(b.cd)))
		return " · ".join(out)
	var a: Dictionary = L[lv - 1]
	if float(b.dmg) != float(a.dmg): out.append("Damage %s→%s" % [g.call(float(a.dmg)), g.call(float(b.dmg))])
	if b.has("n") and int(b.n) != int(a.n): out.append("%d %s" % [int(b.n), String(COUNT_NOUN.get(wid, "hits"))])
	if b.has("cd") and float(b.cd) != float(a.cd): out.append("every %s→%ss" % [g.call(float(a.cd)), g.call(float(b.cd))])
	if b.has("rad") and float(b.rad) != float(a.rad): out.append("radius +%d%%" % roundi((float(b.rad) / float(a.rad) - 1.0) * 100.0))
	if b.has("pierce") and int(b.pierce) != int(a.pierce): out.append("pierce %d" % int(b.pierce))
	if b.has("spd") and float(b.spd) != float(a.spd): out.append("spin +%d%%" % roundi((float(b.spd) / float(a.spd) - 1.0) * 100.0))
	if b.has("rate") and float(b.rate) != float(a.rate): out.append("fires every %s→%ss" % [g.call(float(a.rate)), g.call(float(b.rate))])
	if b.has("dur") and float(b.dur) != float(a.dur): out.append("lasts %ss" % g.call(float(b.dur)))
	return " · ".join(out)

## "Evolves at Lv 5 with <its paired perk>." for a weapon's card.
static func evolve_hint(wid: String) -> String:
	var pair := String(Content.WEAPONS[wid].get("pair", ""))
	return ("Evolves at Lv 5 with %s." % Content.PERKS[pair].name) if Content.PERKS.has(pair) else ""

## The names of the carried, not yet evolved weapons a perk evolves (its card's tag says so).
func evolved_by(perk: String) -> Array:
	var out: Array = []
	for id in weapons:
		if String(Content.WEAPONS[id].get("pair", "")) == perk and not bool(weapons[id].evo): out.append(String(Content.WEAPONS[id].name))
	return out

func choice_text(c: Dictionary) -> Dictionary:
	match c.kind:
		"w":
			var lv := int(weapons[c.id].lv) if weapons.has(c.id) else 0
			var W: Dictionary = Content.WEAPONS[c.id]
			var rank := temper_rank(c.id)
			var tag := "New weapon" if lv == 0 else "Weapon Lv %d -> %d" % [lv, lv + 1]
			if rank > 0: tag += "  \u00b7  " + Camp.RANK_NAME[rank]          # tempered at the Camp's smith
			# the evolution recipe on the card (Brask: "a weapon at level 5 with its paired perk"): the pair was nowhere in the UI
			# the numbers under the words: 27 of the 52 level lines had no number and none an amount ("More damage.")
			return {"tag": tag, "name": W.name, "d": W.d[lv] + "\n" + level_delta(String(c.id), lv) + "  [%s]  %s" % [Content.EL_NAME[W.elem], evolve_hint(String(c.id))], "col": W.col}
		"e": return {"tag": "Evolution", "name": Content.WEAPONS[c.id].evo, "d": Content.WEAPONS[c.id].evo_d, "col": "f4c04e"}
		"fuse":
			var kin := _kindled(c.a, c.b)
			var na: String = Content.WEAPONS[c.a].evo if bool(weapons[c.a].evo) else Content.WEAPONS[c.a].name
			var nb: String = Content.WEAPONS[c.b].evo if bool(weapons[c.b].evo) else Content.WEAPONS[c.b].name
			return {"tag": ("Kindled fusion: %s + %s" if kin else "Fusion: %s + %s") % [na, nb], "name": Content.fusion_def(c.id).name,
				"d": Content.fusion_def(c.id).d + (" Both deal %d%% more damage and carry each other's element." % (35 if kin else 25)), "col": Content.fusion_def(c.id).col}
		"p":
			var pl := int(perks.get(c.id, 0))
			var tag := "New perk" if pl == 0 else "Perk Lv %d -> %d" % [pl, pl + 1]
			var evolves := evolved_by(String(c.id))
			if not evolves.is_empty(): tag += "  \u00b7  evolves " + ", ".join(evolves)
			return {"tag": tag, "name": Content.PERKS[c.id].name, "d": Content.PERKS[c.id].d, "col": "ece8dd"}
		"g": return {"tag": "Support gem -> " + Content.WEAPONS[c.w].name, "name": Content.GEMS[c.id].name, "d": Content.GEMS[c.id].d, "col": "8ad6a0"}
		"key": return {"tag": "Keystone", "name": Content.KEYSTONES[c.id].name, "d": Content.KEYSTONES[c.id].d, "col": "ff6bd6"}
	if String(c.get("id", "")) == "skip": return {"tag": "Skip the keystone", "name": "Second Wind", "d": "Heal 30% of your life instead.", "col": "5dff6b"}
	return {"tag": "Fully upgraded", "name": "Second Wind", "d": "Heal 30% of your life.", "col": "5dff6b"}

func apply_choice(c: Dictionary) -> void:
	match c.kind:
		"w":
			if weapons.has(c.id): weapons[c.id].lv += 1
			else: _take_weapon(c.id)
			_kindled_ready(c.id)
		"fuse":
			weapons[c.a].fuse = c.b
			weapons[c.b].fuse = c.a
			var more := Camp.KINDLED_MORE if _kindled(c.a, c.b) else 1.25        # a pair kindled at the Camp's furnace hits harder
			for id in [c.a, c.b]: wlocal[id].set_source("fusion", [["damage", "more", more]])
			_elmask_ver = -1
			shake = 1.0
			fx.append({"k": "ring", "pos": pp, "r": 0.0, "max": 240.0, "col": Content.col(Content.fusion_def(c.id).col), "life": 0.5, "t": 0.0})
			banner.emit(Content.fusion_def(c.id).name, Content.fusion_def(c.id).d, Content.col(Content.fusion_def(c.id).col))
			metrics.fusions = int(metrics.get("fusions", 0)) + 1
		"e":
			weapons[c.id].evo = true
			shake = 0.8
			fx.append({"k": "ring", "pos": pp, "r": 0.0, "max": 170.0, "col": Color("f4c04e"), "life": 0.4, "t": 0.0})
		"p":
			perks[c.id] = int(perks.get(c.id, 0)) + 1
			stats.set_source("perk:" + c.id, Content.PERKS[c.id].mods, float(perks[c.id]))
		"g":
			weapons[c.w].gems.append(c.id)
			wlocal[c.w].set_source("gem:" + c.id, Content.GEMS[c.id].mods)
		"key":
			keystones.append(c.id)
			stats.set_source("key:" + c.id, Content.KEYSTONES[c.id].get("mods", []))
		_: hp = minf(max_hp, hp + max_hp * 0.3)
	pending = maxi(0, pending - 1)
	inv_t = maxf(inv_t, 0.8)

# ================================================================= end
## quiet: the player left from the pause menu (Main Menu or Restart Run): the run is banked like an abandoned
## one, but it is not a death (no nemesis, no death count), and no sound or `ended` signal follows.
func end_run(win: bool, quiet: bool = false) -> void:
	if over:
		return
	lockdown.abort(self, not win and not quiet)          # no ring, wave tags or calm outlive the run
	buffs.remove("berserk")                              # no Berserk (its edge, its music) or Fury outlives the run
	fury = 0.0
	if win and hoard > 0.0 and mode != "pinnacle":
		bank_hoard(pp, false)
	elif not win:
		hoard_lost = hoard * hoard_mult
		hoard = 0.0
	over = true
	won = win
	var d: Dictionary = Save.data
	for kid in bestiary_run:
		d.bestiary[kid] = int(d.bestiary.get(kid, 0)) + int(bestiary_run[kid])
	_best_of = null
	var g := int(gold * float(Content.STAGES[stage].gold)) + int(t / 10.0) + (40 * (stage + 1) if win else 0)
	d.gold = int(d.gold) + g
	gold = g
	d.stats.runs = int(d.stats.runs) + 1
	d.stats.kills = int(d.stats.kills) + kills
	d.stats.playtime = float(d.stats.playtime) + t
	d.stats.best_combo = maxi(int(d.stats.best_combo), best_combo)
	d.stats.champions = int(d.stats.get("champions", 0)) + champions_slain
	d.stats["lockdowns"] = int(d.stats.get("lockdowns", 0)) + lockdown.cleared          # the skill goals of wisp, arc and aura
	d.stats["executions"] = int(d.stats.get("executions", 0)) + int(metrics.executions)
	_playlog(d, win, quiet)
	if not win and not quiet:
		d.stats.deaths = int(d.stats.deaths) + 1
		bosses.on_player_death()
	if daily:
		_daily_end(d)
	elif win and mode == "campaign":
		while d.cleared.size() <= stage: d.cleared.append(false)
		if not bool(d.cleared[stage]):               # a first clear: the end screen lists what it opened (it named weapons only)
			if stage + 1 < Content.STAGES.size(): opened.append(String(Content.STAGES[stage + 1].name))
			if stage == 0: opened.append_array(["Daily Rift", "Atlas", "Greater Rifts"])
		d.cleared[stage] = true
	new_unlocks = Save.check_unlocks()
	# Echoes for the Shard Web: a share of kills, a win bonus, rift depth and the torment tier
	echoes_run = mini(12, kills / 250 + (2 if win else 0) + (gr_level / 3 if mode == "rift" else 0) + (int(Content.TORMENT[torment].echo) if win else 0) + bargains.size()) + hoard_echoes
	if not bargains.is_empty():
		d.stats["bargains"] = int(d.stats.get("bargains", 0)) + bargains.size()
	d.echoes = int(d.get("echoes", 0)) + echoes_run
	ore_run = Camp.ore_for_run(self, win)             # Rift Ore for the Camp's smith and furnace
	Camp.add_mat(d, "ore", ore_run)
	if win and not daily and mode != "rift" and torment >= int(d.get("torment_max", 0)) and torment < Content.TORMENT.size() - 1:
		d.torment_max = torment + 1                  # beating a tier opens the next
		opened.append(String(Content.TORMENT[torment + 1].name))
	Save.mark_dirty()
	if not headless:
		Save.flush()
	if quiet: return
	Sfx.play("win" if win else "lose")
	ended.emit(win)

## The closed test's play log (Save.data.playlog, shown by Diag.report_text): today once in days (newest 60), the run's
## minutes, runs and wins per "<mode> A<act> T<torment>", the cause of a death (killer, "unknown" when none), each won campaign act's
## (the Daily's included, never an atlas map) [act, game minutes, phone minutes] (newest 60) and the runs abandoned (a quiet end).
func _playlog(d: Dictionary, win: bool, quiet: bool) -> void:
	var pl: Dictionary = d.get("playlog", {})
	var today := Time.get_date_string_from_system()
	var days: Array = pl.get("days", [])
	if not days.has(today): days.append(today)
	pl["days"] = days.slice(maxi(0, days.size() - 60))
	pl["minutes"] = float(pl.get("minutes", 0.0)) + t / 60.0
	var runs: Dictionary = pl.get("runs", {})
	var key := "%s A%d T%d" % ["daily" if daily else mode, stage + 1, torment]
	var rw: Array = runs.get(key, [0, 0])
	runs[key] = [int(rw[0]) + 1, int(rw[1]) + (1 if win else 0)]
	pl["runs"] = runs
	if win and mode == "campaign":            # a campaign act (the Daily's included; atlas wins are not logged): its game minutes and the phone's own
		var wins: Array = pl.get("won", [])
		wins.append([stage + 1, snappedf(t / 60.0, 0.01), snappedf((Time.get_ticks_msec() - wall0_ms) / 60000.0, 0.01)])
		pl["won"] = wins.slice(maxi(0, wins.size() - 60))
	if quiet and not win:
		pl["abandoned"] = int(pl.get("abandoned", 0)) + 1
	if not win and not quiet:
		var deaths: Dictionary = pl.get("deaths", {})
		var cause := killer if killer != "" else "unknown"
		deaths[cause] = int(deaths.get(cause, 0)) + 1
		pl["deaths"] = deaths
	d["playlog"] = pl

# ================================================================= the lantern (darkness meter)
## Light fades over the run and kills relight it: a hero who keeps killing keeps the dark back;
## one who kites or stalls watches the world close in. Below LIGHT_ENGULF the hero is Engulfed:
## foes hit 30% harder and drop 30% rarer loot. Pylons and shrines refill it; the Eclipse
## event drains it 2.5x as fast; the Moon, the calendar and some bargains scale the rate (dark_rate).
const LIGHT_PER_KILL := 0.003
const LIGHT_ENGULF := 0.2

func _step_light(dt: float) -> void:
	light_cap = 0.5 if has_bargain("long_night") else 1.0
	if mode == "pinnacle":
		light = light_cap
	else:
		var rate := (0.018 + 0.027 * minf(1.0, t / Content.STAGE_TIME)) * stats.value("dark_rate", 1.0)
		if director.eclipse(): rate *= 2.5
		var was := light
		light = clampf(light - rate * dt, 0.0, light_cap)
		if was >= LIGHT_ENGULF and light < LIGHT_ENGULF:
			banner.emit("Engulfed", "The dark closes in. Foes hit harder; their loot is richer. Kill to relight.", Color("6a5a9a"))
			stats.set_source("engulfed", [["item_rarity", "inc", 0.3]])
		elif was < LIGHT_ENGULF and light >= LIGHT_ENGULF:
			stats.clear_source("engulfed")
	if light < LIGHT_ENGULF: metrics.dark_s = float(metrics.get("dark_s", 0.0)) + dt
	metrics.light_sum = float(metrics.get("light_sum", 0.0)) + light * dt
	if has_bargain("long_night"):
		var q := int(gloom() * 10.0)
		if q != _night_q:
			_night_q = q
			stats.set_source("night", [["damage", "more", 1.0 + 0.08 * q]])

func relight(v: float) -> void:
	light = minf(light_cap, light + v)

## 0 in full light, 1 in full dark (Eclipse counts as full dark). The renderers dim by this.
func gloom() -> float:
	if director.eclipse(): return 1.0
	return clampf((0.6 - light) / 0.6, 0.0, 1.0)

## 0..1: how far below the Engulfed line the light has fallen.
func engulfed() -> float:
	return clampf((LIGHT_ENGULF - light) / LIGHT_ENGULF, 0.0, 1.0) if light < LIGHT_ENGULF else 0.0

# ================================================================= the Daily Rift
func _daily_end(d: Dictionary) -> void:
	daily_score = Daily.score(self)
	var D: Dictionary = d.daily
	var prev := int(D.best.get(daily_code, -1))
	daily_best = daily_score > prev
	if daily_best:
		D.best.erase(daily_code)
		D.best[daily_code] = daily_score                  # re-inserted: the dict stays in recency order
		while D.best.size() > 30: D.best.erase(D.best.keys()[0])
	if won and daily_date != "" and D.claimed != daily_date:   # today's rift, first clear: a small reward
		D.claimed = daily_date
		hoard_echoes += 3
		metrics.daily_reward = true

# ================================================================= prophecies
## [current, target] for the active prophecy, from this run's metrics.
func prophecy_progress() -> Vector2:
	if prophecy.is_empty(): return Vector2.ZERO
	var P: Dictionary = Content.PROPHECIES[prophecy.id]
	var tg := float(P.target)
	var tm: Dictionary = metrics.terrain
	var cur := 0.0
	match String(prophecy.id):
		"pyre": cur = metrics.get("burn_elites", 0)
		"rime": cur = metrics.get("frozen_kills", 0)
		"conduit": cur = int(tm.get("shock", 0)) + int(tm.get("conduct", 0))
		"reaper": cur = kills
		"unscathed": cur = 1.0 if boss_spawned and metrics.dmg_taken < 150.0 else 0.0
		"hoarder": cur = metrics.get("best_bank", 0.0)
		"gambler": cur = 1.0 if float(metrics.get("best_mult", 0.0)) >= 2.0 else 0.0
		"alloy": cur = metrics.get("fusions", 0)
		"pilgrim": cur = metrics.get("events_done", 0)
		"kindling": cur = int(tm.get("ignite", 0)) + int(tm.get("blast", 0))
	return Vector2(minf(float(cur), tg), tg)

var _proph_t := 0.0
func _step_prophecy(dt: float) -> void:
	if prophecy.is_empty() or prophecy_done: return
	_proph_t -= dt
	if _proph_t > 0.0: return
	_proph_t = 0.5
	var pr := prophecy_progress()
	if pr.x >= pr.y: fulfil_prophecy()

## Pays the chosen reward now (items drop at the hero's feet) and clears it from the profile.
func fulfil_prophecy() -> void:
	prophecy_done = true
	var P: Dictionary = Content.PROPHECIES[prophecy.id]
	match String(prophecy.reward):
		"legendary": drop_item(pp + Vector2(0, 30), Content.Rarity.LEGENDARY)
		"rare3":
			for k in 3: drop_item(pp + Vector2(cos(k * 2.1), sin(k * 2.1)) * 34.0, Content.Rarity.RARE)
		"chaos": Save.add_currency("chaos", 4)
		"exalt": Save.add_currency("exalt", 2)
		"echoes": Save.data.echoes = int(Save.data.echoes) + 6
		"gold": Save.data.gold = int(Save.data.gold) + 600
	if not headless or Save.data.prophecy.active.get("id", "") == prophecy.id:
		Save.data.prophecy.active = {}
		Save.data.prophecy.offers = []
		Save.data.prophecy.done = int(Save.data.prophecy.done) + 1
	Save.mark_dirty()
	metrics.prophecy = prophecy.id
	banner.emit("Prophecy fulfilled: " + P.name, Content.PROPHECY_REWARDS[prophecy.reward], Color("ffd27a"))
	fx.append({"k": "ring", "pos": pp, "r": 0.0, "max": 200.0, "col": Color("ffd27a"), "life": 0.5, "t": 0.0})
	Sfx.play("level")

# ================================================================= bank or push (Rift Gates)
## Banks the hoard at the current multiplier: gold now, Echoes at the end of the run, and rare items
## that spill out of the gate (one per 150 banked, at most four). Resets the multiplier.
func bank_hoard(at: Vector2, drop: bool = true) -> Dictionary:
	var v := hoard * hoard_mult
	var g := v * 0.5
	var e := clampi(int(v / 300.0), 0, HOARD_ECHO_MAX - _bank_echoes)
	var items := mini(4, int(v / 150.0))
	gold += g
	_bank_echoes += e
	hoard_echoes += e
	hoard_banked += v
	if drop:
		for k in items: drop_item(at + Vector2(cos(k * 1.9), sin(k * 1.9)) * 30.0, Content.Rarity.RARE)
	var res := {"value": v, "gold": g, "echoes": e, "items": items if drop else 0, "mult": hoard_mult}
	metrics.banked = int(metrics.get("banked", 0)) + 1
	metrics.best_bank = maxf(float(metrics.get("best_bank", 0.0)), v)
	if v > 0.0: metrics.best_mult = maxf(float(metrics.get("best_mult", 0.0)), hoard_mult)
	if v > 0.0:
		banner.emit("Hoard banked", "+%d gold   +%d Echoes%s   %d rare items   (x%.1f)" % [int(g), e, " (cap reached)" if e == 0 and _bank_echoes >= HOARD_ECHO_MAX else "", res.items, hoard_mult], Color("7fd8ff"))
	hoard = 0.0
	hoard_mult = 1.0
	return res

## A gate closed without being used: the unbanked hoard grows more valuable, and more at risk.
func gate_passed() -> void:
	hoard_mult = minf(3.0, hoard_mult + 0.5)
	metrics.pushed = int(metrics.get("pushed", 0)) + 1
	toast.emit("You walked past the gate: hoard x%.1f" % hoard_mult, Color("7fd8ff"))

# ================================================================= the Whisperer
func has_bargain(id: String) -> bool:
	return bargains.has(id)

## Called by the Director when the hero touches the Whisperer: two bargains not yet taken.
func offer_whisper() -> void:
	var pool: Array = []
	for id in Content.WHISPER_IDS:
		if not bargains.has(id): pool.append(id)
	if pool.size() < 2:
		return
	whisper_offer = []
	for k in 2:
		var j := rng.randi_range(0, pool.size() - 1)
		whisper_offer.append(pool[j])
		pool.remove_at(j)
	whisper_open.emit()

## Accept one of the offered bargains ("" refuses). The boon and the price apply for the rest of the run.
func accept_bargain(id: String) -> void:
	whisper_offer = []
	if id == "" or bargains.has(id) or not Content.WHISPERS.has(id):
		toast.emit("The whisper fades, unanswered", Color("9a6bff"))
		return
	bargains.append(id)
	var B: Dictionary = Content.WHISPERS[id]
	stats.set_source("whisper:" + id, B.mods)
	_refresh_max_hp()
	if id == "long_night": light = minf(light, 0.5)
	metrics.bargains = bargains.duplicate()
	banner.emit(B.name, "%s.  %s." % [B.boon, B.cost], Color("b48aff"))
	Sfx.play("event")

# ================================================================= breakables (urns and barrels)
## Clusters of 3-5 appear near the hero every 18-30 s (never more than 10 nearby). Any skill area or
## projectile touching one shatters it: coins mostly, sometimes a heart, power-up or currency.
func _step_breakables(dt: float) -> void:
	if mode == "pinnacle":
		return
	_brk_t -= dt
	var k := breakables.size() - 1
	var near := 0
	while k >= 0:
		var d: float = breakables[k].pos.distance_to(pp)
		if d > 1300.0: breakables.remove_at(k)
		elif d < 700.0: near += 1
		k -= 1
	if _brk_t <= 0.0:
		_brk_t = rng.randf_range(18.0, 30.0)
		if near < 10:
			var a := rng.randf() * TAU
			var c := terrain.nearest_passable(pp + Vector2(cos(a), sin(a)) * rng.randf_range(260.0, 420.0))
			var kind := rng.randi_range(0, 1)
			for i in rng.randi_range(3, 5):
				var bp := c + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))
				if terrain.type_at(bp) == Terrain.LAND:
					breakables.append({"pos": bp, "kind": kind, "r": 10.0 if kind == 0 else 13.0})

## Returns true if anything broke.
func shatter(at: Vector2, r: float) -> bool:
	if breakables.is_empty():
		return false
	var any := false
	var k := breakables.size() - 1
	while k >= 0:
		var b: Dictionary = breakables[k]
		if b.pos.distance_to(at) < r + b.r:
			breakables.remove_at(k)
			any = true
			if broken.size() < 32: broken.append([b.pos, b.kind])
			if int(b.kind) == 1: terrain.pour(b.pos, 40.0, Terrain.Surf.OIL, 18.0)     # barrels spill oil
			Sfx.play_at("break", b.pos)
			var roll := rng.randf()
			if mode == "rift" and roll >= 0.65: roll = 1.0       # rifts: urns pay coins only, no sustain from pots
			if roll < 0.65:
				for c in rng.randi_range(1, 3): add_pick(b.pos, "coin", 1.0)
			elif roll < 0.73: add_pick(b.pos, "heart")
			elif roll < 0.77: drop_powerup(b.pos)
			elif roll < 0.80: drop_currency(b.pos)
		k -= 1
	return any

## Breaks the World <-> Director/Bosses reference cycle so RefCounted can free the run.
func dispose() -> void:
	if contagion != null: contagion.w = null
	contagion = null
	if director != null: director.w = null
	if bosses != null: bosses.w = null
	director = null
	bosses = null
	crowd = null
	level_up.get_connections().map(func(c): level_up.disconnect(c.callable))
