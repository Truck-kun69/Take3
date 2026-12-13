extends Node
## Balance harness: bot-played campaign runs with the real World and the test Bot, recorded as jsonl rows that
## tools/balance/report.py summarises. Launched through bal_launch.gd once the autoloads exist:
##   godot --headless --path godot -s res://tests/bal_launch.gd -- res://tests/bal_sim.gd matrix <out.jsonl> <shard> <nshards> <seeds> <mid.var>
##       profile (fresh, mid) x act 0-4 x torment 0-2 x seed; jobs split over shards (restart-safe: rows already written are skipped)
##   godot ... -- res://tests/bal_sim.gd fresh1 <out.jsonl> <shard> <nshards> <seed0> <nseeds>
##       a first run, many seeds: fresh profile, Act I, Normal
##   godot ... -- res://tests/bal_sim.gd cell <out.jsonl> <shard> <nshards> <prof fresh|mid> <act 0-4> <torment 0-6> <nseeds> <hero -1..3> <mid.var>
##       one cell, seeds 0 .. nseeds-1 (the matrix's seed formula; hero -1 rotates sd % 4); restart-safe like matrix
##   godot ... -- res://tests/bal_sim.gd tiers <out.jsonl> <shard> <nshards> <seeds> <mid.var>
##       Torment III-VI: acts 0, 2, 4 x torment 3-6 x seeds 0 .. seeds-1 on the mid profile (the matrix's seed formula, hero = sd % 4); restart-safe
##   godot ... -- res://tests/bal_sim.gd one <out.jsonl> <act> <torment> <hero> <seed> [profile.var]
## Rows carry `onscreen` (live foes inside the visible area, one sample per sim second from t >= 180), `onscreen_low_s`
## (longest run of consecutive samples under ONSCREEN_LOW foes after t >= 240) and `foe_cap` (w.foe_cap() at t = 0: 0.11.8's
## cap, which World keeps until PACK_T); `foe_cap_late` is w.foe_cap() at the first onscreen sample (the cap from PACK_T on).
## `lock` (0.13) is the Lockdown state at each onscreen sample (same index): 0 none, 1 w.lockdown.active, 2 calm > 0.
## `shroud` (0.13) is, at each onscreen sample (same index), how many of those on-screen foes are still shrouded
## (Swarm.F_SHROUD: standing in a row's tear, untouchable); report.py counts onscreen - shroud as the unshrouded ones.
## `near` (live foes within w.view_r of the hero) is sampled beside `onscreen`, at the same moments; `threats` is
## World.metrics.threats: roles given (warden, mortar, firebrand), Hunter packs (hunter), Mortar volleys (volley),
## burning lines (line) and seals (seal). `lockdown` is the run's Lockdowns (World.lockdown, R34): started, cleared,
## timeout (the seal faded), dropped (never started: the boss came first, it waited behind another past 405 s, or ...),
## open (... the Whisperer or a Rift Gate was still open at 405 s, R36), died (deaths while one ran) and stings (ring
## stings that landed). `executions`, `berserks` and `berserk_s` (Task 6, R40): staggered elites executed, Berserks
## started and seconds spent in Berserk.
const ONSCREEN_FROM := 180.0
const ONSCREEN_LOW_FROM := 240.0
const ONSCREEN_LOW := 25

var sv: Node
var _r: Dictionary = {}
var _w: World = null

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	sv = get_node("/root/Save")
	sv.path = "user://bal_%d.json" % OS.get_process_id()
	sv.data = sv.defaults()
	sv.data.options.sound = false
	Quality.cap_pin = Quality.CAP_LIMIT[2]       # R10: the High and Medium limit, whatever this machine's tier
	var prof_arg := 6 if String(a[1]) in ["matrix", "tiers"] else 7 if String(a[1]) == "one" else 10 if String(a[1]) == "cell" else -1
	if prof_arg > 0 and a.size() > prof_arg and not FileAccess.file_exists(String(a[prof_arg])):
		printerr("bal_sim: profile not found: ", a[prof_arg])
		get_tree().quit(1)
		return
	match String(a[1]):
		"matrix": _matrix(a)
		"fresh1": _fresh1(a)
		"cell": _cell(a)
		"tiers": _tiers(a)
		"one":
			if a.size() > 7: sv.data = load_prof(a[7])
			var r := play({"mode": "campaign", "stage": int(a[3]), "torment": int(a[4]), "hero": int(a[5]), "seed": int(a[6])}, 1.0, 900.0, 0.0)
			_emit(a[2], r)
	get_tree().quit()

static func load_prof(p: String) -> Dictionary:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		printerr("bal_sim: cannot read profile ", p)
		return {}
	var d: Dictionary = str_to_var(f.get_as_text())
	f.close()
	return d

func _emit(path: String, r: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	f.seek_end()
	if f.get_position() > 0:
		f.seek(f.get_position() - 1)
		var last := f.get_8()
		if last != 10: f.store_8(10)      # end a half-written last line so this row starts on its own line
	f.store_line(JSON.stringify(r))
	f.close()
	print("ROW ", JSON.stringify(r).left(400))

## Live foes inside the visible area (World.on_screen).
static func count_onscreen(w: World) -> int:
	var n := 0
	for i in w.sw.n:
		if w.sw.hp[i] <= 0.0 or (w.sw.flags[i] & Swarm.F_ALLY) != 0: continue
		if w.on_screen(w.sw.pos[i]): n += 1
	return n

## Of count_onscreen's foes, those still shrouded (0.13: a row at the screen's edge that has not lifted yet).
static func count_shroud(w: World) -> int:
	var n := 0
	for i in w.sw.n:
		if w.sw.hp[i] <= 0.0 or (w.sw.flags[i] & Swarm.F_ALLY) != 0 or (w.sw.flags[i] & Swarm.F_SHROUD) == 0: continue
		if w.on_screen(w.sw.pos[i]): n += 1
	return n

## Live foes within w.view_r of the hero (R25: the near ring, beside the visible area).
static func count_near(w: World) -> int:
	var n := 0
	var r2 := w.view_r * w.view_r
	for i in w.sw.n:
		if w.sw.hp[i] <= 0.0 or (w.sw.flags[i] & Swarm.F_ALLY) != 0: continue
		if w.sw.pos[i].distance_squared_to(w.pp) <= r2: n += 1
	return n

func _on_moment(k: String, info: Dictionary) -> void:
	if k == "boss_die" and String(info.get("boss", "")) == "tyrant" and float(_r.boss_end) < 0.0: _r.boss_end = snappedf(_w.t, 0.1)

## One bot-played run. die_at > 0: the run ends as a death at that time (a newcomer who falls sooner than the bot).
func play(cfg: Dictionary, skill: float, cap: float, die_at: float) -> Dictionary:
	cfg["headless"] = true
	cfg["season"] = ""
	var w := World.new()
	w.setup(cfg)
	_w = w
	var sd := int(cfg.seed)
	var bot := Bot.new(w, sd)
	bot.skill = skill
	var start := String(Content.HEROES[int(cfg.hero)].weapon)
	_r = {"act": int(cfg.stage), "torment": w.torment, "hero": int(cfg.hero), "seed": sd, "skill": skill,
		"boss_t": -1.0, "boss_lvl": -1, "boss_end": -1.0, "evo_t": -1.0, "evo_lvl": -1, "w5_t": -1.0, "w5_lvl": -1,
		"lv_t": [], "item_t": [], "snaps": [], "keydeals": 0, "lv10_t": -1.0,
		"onscreen": [], "lock": [], "shroud": [], "tears_max": 0, "near": [], "onscreen_low_s": 0.0, "foe_cap": w.foe_cap()}
	w.moment.connect(_on_moment)
	var dt := 1.0 / 60.0
	var next_snap := 60.0
	var next_sample := ONSCREEN_FROM
	var low_run := 0
	var items_prev := 0
	var hp_low := 1.0
	while not w.over and w.t < cap:
		bot.think()
		w.step(dt)
		if w.tears.size() > int(_r.tears_max): _r.tears_max = w.tears.size()      # the most rift tears alive at once (the strips' cost)
		hp_low = minf(hp_low, w.hp / maxf(1.0, w.max_hp))
		if not w.whisper_offer.is_empty(): w.accept_bargain(Bot.bargain(w.whisper_offer, sd))
		while w.pending > 0:
			var ch: Array = w.make_choices()
			if ch.any(func(c): return String(c.kind) == "key"): _r.keydeals += 1
			w.apply_choice(Bot.pick(ch, w))
			(_r.lv_t as Array).append(snappedf(w.t, 0.1))
		if w.t >= next_sample:
			next_sample += 1.0
			var on := count_onscreen(w)
			if not _r.has("foe_cap_late"): _r.foe_cap_late = w.foe_cap()
			(_r.onscreen as Array).append(on)
			(_r.near as Array).append(count_near(w))
			(_r.lock as Array).append(1 if w.lockdown.active else 2 if w.lockdown.calm > 0.0 else 0)
			(_r.shroud as Array).append(count_shroud(w))
			if w.t >= ONSCREEN_LOW_FROM:
				low_run = low_run + 1 if on < ONSCREEN_LOW else 0
				_r.onscreen_low_s = maxf(float(_r.onscreen_low_s), float(low_run))
		if _r.lv10_t < 0.0 and w.lvl >= 10: _r.lv10_t = snappedf(w.t, 0.1)
		if int(w.metrics.items) > items_prev:
			items_prev = int(w.metrics.items)
			(_r.item_t as Array).append(snappedf(w.t, 0.1))
		if _r.boss_t < 0.0 and w.boss_spawned:
			_r.boss_t = snappedf(w.t, 0.1); _r.boss_lvl = w.lvl
		if _r.evo_t < 0.0 and w.weapons.values().any(func(x): return bool(x.evo)):
			_r.evo_t = snappedf(w.t, 0.1); _r.evo_lvl = w.lvl
		if _r.w5_t < 0.0 and w.weapons.has(start) and int(w.weapons[start].lv) >= 5:
			_r.w5_t = snappedf(w.t, 0.1); _r.w5_lvl = w.lvl
		if w.t >= next_snap:
			next_snap += 60.0
			# what the run would bring home if it ended in a death now (World.end_run, Camp.ore_for_run)
			(_r.snaps as Array).append({"t": int(w.t), "lvl": w.lvl, "gold": int(w.gold * float(Content.STAGES[w.stage].gold)) + int(w.t / 10.0),
				"ore": mini(Camp.ORE_CAP, w.champions_slain + w.kills / 400), "items": int(w.metrics.items), "auto_scrap": w.salvaged_scrap,
				"echoes": mini(12, w.kills / 250 + w.bargains.size()) + w.hoard_echoes, "kills": w.kills, "hp": snappedf(w.hp / maxf(1.0, w.max_hp), 0.01)})
		if die_at > 0.0 and w.t >= die_at and not w.over:
			w.killer = "newcomer model"
			w.end_run(false)
	var timeout := not w.over
	if timeout: w.end_run(false, true)
	var r := _r
	r.won = w.won; r.timeout = timeout; r.t = snappedf(w.t, 0.1); r.lvl = w.lvl; r.killer = w.killer; r.kills = w.kills
	r.gold = int(w.gold); r.ore = w.ore_run; r.echoes = w.echoes_run; r.items = int(w.metrics.items); r.champions = w.champions_slain
	r.auto_scrap = w.salvaged_scrap; r.hp_low = snappedf(hp_low, 0.01); r.dmg_taken = int(w.metrics.dmg_taken)
	r.boss_fight = snappedf((float(r.boss_end) if float(r.boss_end) > 0.0 else w.t) - float(r.boss_t), 0.1) if float(r.boss_t) > 0.0 else -1.0
	r.threats = (w.metrics.threats as Dictionary).duplicate()
	r.executions = int(w.metrics.executions); r.berserks = int(w.metrics.berserks); r.berserk_s = snappedf(float(w.metrics.berserk_s), 0.1)
	var L := w.lockdown
	r.lockdown = {"started": L.started, "cleared": L.cleared, "timeout": L.timed_out, "to_w1": L.to_w1, "to_w2": L.to_w2, "to_w3": L.to_w3, "to_mini": L.to_mini, "dropped": L.dropped, "moved": L.moved, "died": L.died, "stings": L.stings}
	r.keystones = w.keystones.duplicate()
	r.weapons = {}
	for id in w.weapons: r.weapons[id] = [int(w.weapons[id].lv), bool(w.weapons[id].evo)]
	r.nemesis = not (Save.data.nemesis as Dictionary).is_empty()
	w.moment.disconnect(_on_moment)
	w.dispose()
	_w = null
	return r

# ================================================================= the matrix: profile x act x torment x seed
func _matrix(a: PackedStringArray) -> void:
	var out := String(a[2])
	var shard := int(a[3])
	var nsh := int(a[4])
	var seeds := int(a[5])
	var mid := load_prof(String(a[6]))
	var jobs: Array = []
	for sd in seeds:
		for prof in ["fresh", "mid"]:
			for act in 5:
				for tm in 3:
					jobs.append([prof, act, tm, sd])
	# a restart skips the jobs already written by any shard; from seed 1 a fresh profile plays Acts I-II only (in seed 0
	# it died inside 200 s in every later act and tier)
	var done := _done_keys(out)
	var todo: Array = []
	for J in jobs:
		if done.has("%s|%d|%d|%d" % [J[0], J[1], J[2], J[3]]): continue
		if J[0] == "fresh" and int(J[1]) >= 2 and int(J[3]) >= 1: continue
		todo.append(J)
	jobs = todo
	for j in jobs.size():
		if j % nsh != shard: continue
		var J: Array = jobs[j]
		sv.data = sv.defaults() if J[0] == "fresh" else mid.duplicate(true)
		sv.data.options.sound = false
		sv.data.nemesis = {}
		sv.data.prophecy.active = {}
		var hero := int(J[3]) % 4
		var cfg := {"mode": "campaign", "stage": int(J[1]), "torment": int(J[2]), "hero": hero, "seed": 9000 + 97 * int(J[3]) + 13 * int(J[1]) + int(J[2])}
		var r := play(cfg, 1.0, 900.0, 0.0)
		r.erase("snaps"); r.erase("item_t")
		r.prof = J[0]
		r.mseed = int(J[3])
		_emit(out, r)

## The jobs already written by any shard in out's directory, keyed "prof|act|torment|mseed".
func _done_keys(out: String) -> Dictionary:
	var done := {}
	for f in DirAccess.get_files_at(out.get_base_dir()):
		if not f.ends_with(".jsonl"): continue
		var fa := FileAccess.open(out.get_base_dir().path_join(f), FileAccess.READ)
		while not fa.eof_reached():
			var ln := fa.get_line()
			if ln == "": continue
			var js := JSON.new()
			if js.parse(ln) != OK or not (js.data is Dictionary): continue      # a half-written last line from a killed shard
			var o: Dictionary = js.data
			done["%s|%d|%d|%d" % [o.prof, int(o.act), int(o.torment), int(o.mseed)]] = true
		fa.close()
	return done

# ================================================================= one cell: profile x act x torment, seeds 0 .. nseeds-1
func _cell(a: PackedStringArray) -> void:
	var out := String(a[2])
	var shard := int(a[3])
	var nsh := int(a[4])
	var prof := String(a[5])
	var act := int(a[6])
	var tm := int(a[7])
	var hero_arg := int(a[9])
	var mid := load_prof(String(a[10]))
	var done := _done_keys(out)
	for sd in int(a[8]):
		if sd % nsh != shard or done.has("%s|%d|%d|%d" % [prof, act, tm, sd]): continue
		sv.data = sv.defaults() if prof == "fresh" else mid.duplicate(true)
		sv.data.options.sound = false
		sv.data.nemesis = {}
		sv.data.prophecy.active = {}
		var hero := sd % 4 if hero_arg < 0 else hero_arg
		var r := play({"mode": "campaign", "stage": act, "torment": tm, "hero": hero, "seed": 9000 + 97 * sd + 13 * act + tm}, 1.0, 900.0, 0.0)
		r.erase("snaps"); r.erase("item_t")
		r.prof = prof
		r.mseed = sd
		_emit(out, r)

# ================================================================= Torment III-VI on Acts I, III and V (mid profile)
func _tiers(a: PackedStringArray) -> void:
	var out := String(a[2])
	var shard := int(a[3])
	var nsh := int(a[4])
	var seeds := int(a[5])
	var mid := load_prof(String(a[6]))
	var done := _done_keys(out)
	var todo: Array = []
	for sd in seeds:
		for act in [0, 2, 4]:
			for tm in [3, 4, 5, 6]:
				if not done.has("mid|%d|%d|%d" % [act, tm, sd]): todo.append([act, tm, sd])
	for j in todo.size():
		if j % nsh != shard: continue
		var J: Array = todo[j]
		sv.data = mid.duplicate(true)
		sv.data.options.sound = false
		sv.data.nemesis = {}
		sv.data.prophecy.active = {}
		var r := play({"mode": "campaign", "stage": int(J[0]), "torment": int(J[1]), "hero": int(J[2]) % 4, "seed": 9000 + 97 * int(J[2]) + 13 * int(J[0]) + int(J[1])}, 1.0, 900.0, 0.0)
		r.erase("snaps"); r.erase("item_t")
		r.prof = "mid"
		r.mseed = int(J[2])
		_emit(out, r)

# ================================================================= a first run, many seeds: fresh profile, Act I, Normal
func _fresh1(a: PackedStringArray) -> void:
	var k := 0
	for sd in range(int(a[5]), int(a[5]) + int(a[6])):
		k += 1
		if k % int(a[4]) != int(a[3]): continue
		sv.data = sv.defaults()
		sv.data.options.sound = false
		var r := play({"mode": "campaign", "stage": 0, "torment": 0, "hero": sd % 4, "seed": 5000 + sd}, 1.0, 900.0, 0.0)
		r.erase("snaps"); r.erase("item_t")
		r.prof = "fresh"
		r.mseed = sd
		_emit(String(a[2]), r)
