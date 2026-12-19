extends Node
## Persistent profile: meta currency, stash, equipped gear, crafting currency, codex (extracted
## legendary powers), bestiary, lore pages, pinnacle fragments, nemesis, rift keys, atlas and options.
## Writes are atomic (temp file + rename) and debounced, so a crash mid-write cannot corrupt the save.

const VERSION := 2
var path := "user://profile.json"
var data: Dictionary = {}
var _dirty := false
var _main_bad := false          # load_profile fell back to the backup because the main file was unreadable
var _write_failed := false      # the last flush could not write its temp file (marked once, not every second)
var _t := 0.0

const DEFAULT_OPTIONS := {
	"sound": true, "volume": 0.8, "voice_volume": 1.0, "shake": 1.0, "dmg_numbers": 2,   # 0 off, 1 crits/reactions only, 2 all
	"late_numbers": false,                         # 0.13 goal 6: plain damage numbers (tier 0) from 4:00 on; off by default, they washed the late screen
	"colorblind": false, "reduce_flash": false, "haptics": true, "aim": 0,   # 0 nearest, 1 strongest, 2 facing
	"joy_mode": 0, "left_handed": false, "auto_equip": true, "loot_filter": 0,   # 0 all, 1 hide normal, 2 rare+
	"show_fps": false, "quality": 1, "gfx": 0, "gpu_crowd": 0, "ambient": true, "sfx_safe": false, "frame_cap": 0, "gfx_off": [], "ui_scale": 1.0, "force_touch_ui": false, "renderer": 0, "render_scale": 0,
	"gfx_api": 0,                                   # 0 Vulkan (Mobile renderer), 1 OpenGL Safe Mode (Compatibility); applies on launch
	"auto_salvage": 1,                              # Nim's bench: 0 off, 1 Normal finds, 2 Normal and Magic finds salvaged as found
	                                                # (1 for a new profile: off, a won Act I filled the 80-slot stash; load_profile
	                                                # keeps an older profile's choice)
	"music_volume": 1.0, "sfx_volume": 1.0,         # Options > Audio: volume = the Master bus, voice_volume = the Voice bus,
	                                                # music_volume and sfx_volume scale those players (apply_audio)
}

func _ready() -> void:
	load_profile()
	apply_audio()

func defaults() -> Dictionary:
	var cur := {}
	for c in Content.CURRENCY_IDS:
		cur[c] = 0
	cur["transmute"] = 4
	cur["augment"] = 2
	var eq := {}
	for s in Content.SLOTS:
		eq[s] = {}
	return {
		"version": VERSION, "gold": 0, "hero": 0, "intro_seen": false, "cleared": [false, false, false, false, false],
		"options": DEFAULT_OPTIONS.duplicate(), "stash": [], "equipped": eq, "currency": cur,
		"codex": [], "codex_active": [], "bestiary": {}, "lore": [],
		"fragments": {"rupture": 0, "greed": 0, "dread": 0}, "splinters": 0,
		"passives": ["start"], "echoes": 0, "torment": 0, "torment_max": 0,
		"nemesis": {}, "gr_key": 1, "gr_best": 0, "atlas": {}, "herald_kills": 0,
		"stats": {"runs": 0, "kills": 0, "deaths": 0, "playtime": 0.0, "best_combo": 0, "champions": 0, "lockdowns": 0, "executions": 0},
		"unlocked": [],                                  # weapon ids earned on the unlock track (Content.UNLOCKS)
		"selftest": {}, "bench": {},                     # graphics self-test progress (survives a crash), last benchmark
		"prophecy": {"offers": [], "active": {}, "done": 0},   # offers: [[id, [reward ids]]], active: {id, reward}
		"daily": {"best": {}, "claimed": ""},            # best: code -> score (newest 30); claimed: date of the last first-clear reward
		"rift_echoes": [],                               # Story.echo_key of every Rift Echo found (the Codex's Story page)
		# the Camp (0.11.0, scripts/sim/camp.gd): materials, the smith's ranks, the furnace's kindled pairs, stash locks,
		# the trader's stock of the day, and the first-run coach (scripts/ui/coach.gd)
		"materials": {"scrap": 0, "ore": 0}, "temper": {}, "kindled": [], "locked": [],
		"trader": {"day": "", "rolls": 0, "stock": []},
		"tutorial": {"on": true, "done": []}, "camp_seen": false, "modes_seen": false,
		"new_items": [],                                 # uids of stash finds not yet seen on the Gear page (World.stash_add)
		"playlog": {"days": [], "minutes": 0.0, "runs": {}, "deaths": {}, "won": [], "abandoned": 0},   # the closed test's play log (Diag.report_text): days, minutes, runs per mode/act/Torment as [runs, wins], deaths by cause, won acts as [act, game min, phone min] (newest 60), quiet ends
		"seen_version": "",                              # the last version whose "What's new" this profile saw (WhatsNew)
	}

func load_profile() -> void:
	data = defaults()
	_main_bad = false
	var parsed = _read_profile(path)
	if typeof(parsed) != TYPE_DICTIONARY:
		var main_there := FileAccess.file_exists(path)
		# the crash window between flush's two renames: no main, and a complete .tmp holds the newest save
		if not main_there:
			parsed = _read_profile(path + ".tmp")
			if typeof(parsed) == TYPE_DICTIONARY:
				Diag.mark("warning: profile missing, loaded the unfinished save (profile.json.tmp)")
		if typeof(parsed) != TYPE_DICTIONARY:
			if not FileAccess.file_exists(path + ".bak"):
				if main_there: push_warning("profile unreadable, starting fresh")
				return
			parsed = _read_profile(path + ".bak")
			if typeof(parsed) != TYPE_DICTIONARY:
				Diag.mark("warning: profile and its backup both unreadable, starting fresh")
				push_warning("profile unreadable, starting fresh")
				return
			if main_there:
				_main_bad = true                       # flush must not rotate this bad main over the good backup
				Diag.mark("warning: profile unreadable, loaded the backup (profile.json.bak)")
			else:
				Diag.mark("warning: profile missing, loaded the backup (profile.json.bak)")
	_merge(data, parsed)
	# a profile saved before the default became 1 keeps what it had: off (one that chose a setting saved it)
	if not ((parsed.get("options", {}) as Dictionary).has("auto_salvage")): data.options.auto_salvage = 0
	_veteran(parsed)
	_normalise()

## The parsed profile at p, or null when the file is missing, cannot be opened or is not a dictionary.
func _read_profile(p: String):
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var j := JSON.new()                                     # not parse_string: that logs an engine error for each bad file
	var e := j.parse(f.get_as_text())
	f.close()
	return j.data if e == OK and typeof(j.data) == TYPE_DICTIONARY else null

## A profile from before the coach (0.11.0) that has played two runs or more starts with the tutorial tips off.
func _veteran(src: Dictionary) -> void:
	if not src.has("tutorial") and int((src.get("stats", {}) as Dictionary).get("runs", 0)) >= 2:
		data.tutorial.on = false

## Copy keys from src into dst where dst has the key (forward compatible: unknown keys are dropped,
## missing keys keep their defaults).
func _merge(dst: Dictionary, src: Dictionary) -> void:
	for k in dst:
		if not src.has(k):
			continue
		if typeof(dst[k]) == TYPE_DICTIONARY and typeof(src[k]) == TYPE_DICTIONARY and not ["atlas", "bestiary", "nemesis", "equipped", "selftest", "bench", "prophecy", "daily", "temper", "playlog"].has(k):
			_merge(dst[k], src[k])
		else:
			dst[k] = src[k]

func _normalise() -> void:
	_normalise_playlog()
	data.gold = int(data.gold); data.hero = clampi(int(data.hero), 0, 3)
	while data.cleared.size() < Content.STAGES.size(): data.cleared.append(false)      # profiles from before Act V
	data.echoes = int(data.echoes); data.torment_max = clampi(int(data.torment_max), 0, Content.TORMENT.size() - 1)
	data.torment = clampi(int(data.torment), 0, int(data.torment_max))
	var pv: Array = []
	for id in data.passives:
		if Content.PASSIVES.has(String(id)) and not pv.has(String(id)): pv.append(String(id))
	if not pv.has("start"): pv.push_front("start")
	data.passives = pv
	data.gr_key = maxi(1, int(data.gr_key)); data.gr_best = int(data.gr_best); data.splinters = int(data.splinters)
	for c in data.currency: data.currency[c] = int(data.currency[c])
	for k in data.fragments: data.fragments[k] = int(data.fragments[k])
	for k in data.bestiary: data.bestiary[k] = int(data.bestiary[k])
	var lore: Array = []
	for p in data.lore: lore.append(int(p))
	data.lore = lore
	var st: Array = []
	for it in data.stash:
		var n := Items.normalise(it)
		if Items.valid(n): st.append(n)
	data.stash = st
	var eq := {}
	for s in Content.SLOTS:
		var it = data.equipped.get(s, {})
		eq[s] = Items.normalise(it) if (typeof(it) == TYPE_DICTIONARY and not it.is_empty() and Items.valid(Items.normalise(it))) else {}
	data.equipped = eq
	# the Camp
	var mats := {}
	for k in Camp.MATERIAL_IDS: mats[k] = maxi(0, int((data.materials as Dictionary).get(k, 0)))
	data.materials = mats
	var tp := {}
	for k in data.temper:
		if Content.WEAPONS.has(String(k)): tp[String(k)] = clampi(int(data.temper[k]), 0, Camp.TEMPER_MAX)
	data.temper = tp
	var kin: Array = []
	for k in data.kindled:
		var ab := String(k).split("+")
		if ab.size() == 2 and Content.WEAPONS.has(ab[0]) and Content.WEAPONS.has(ab[1]) and ab[0] != ab[1]:
			var key := Content.fusion_key(ab[0], ab[1])
			if not kin.has(key): kin.append(key)
	data.kindled = kin
	var lk: Array = []
	for u in data.locked:
		if not lk.has(int(u)): lk.append(int(u))
	data.locked = lk
	var T: Dictionary = data.trader
	T.day = String(T.get("day", "")); T.rolls = maxi(0, int(T.get("rolls", 0)))
	var stock: Array = []
	for e in T.get("stock", []):
		if typeof(e) != TYPE_DICTIONARY or typeof(e.get("it")) != TYPE_DICTIONARY: continue
		var it2 := Items.normalise(e.it)
		if Items.valid(it2): stock.append({"it": it2, "price": maxi(1, int(e.get("price", 1)))})
	T.stock = stock
	data.tutorial.on = bool(data.tutorial.get("on", true))
	var dn: Array = []
	for s2 in data.tutorial.get("done", []): dn.append(String(s2))
	data.tutorial.done = dn
	data.camp_seen = bool(data.camp_seen)
	data.seen_version = String(data.seen_version)
	var have := {}
	for it in data.stash: have[int(it.uid)] = true
	var nw: Array = []
	for u in data.new_items:
		if have.has(int(u)) and not nw.has(int(u)): nw.append(int(u))
	data.new_items = nw

## The play log is copied whole (its runs and deaths have dynamic keys), so make sure a damaged one cannot break Diag.report_text.
func _normalise_playlog() -> void:
	var base: Dictionary = defaults().playlog
	var pl = data.get("playlog")
	if typeof(pl) != TYPE_DICTIONARY:
		data.playlog = base
		return
	for k in base:
		if typeof(pl.get(k)) != typeof(base[k]) and not (k in ["minutes", "abandoned"] and typeof(pl.get(k)) in [TYPE_INT, TYPE_FLOAT]):
			pl[k] = base[k]
	pl.minutes = float(pl.minutes)
	pl.abandoned = int(pl.abandoned) if typeof(pl.abandoned) in [TYPE_INT, TYPE_FLOAT] else 0
	var days: Array = []
	for d in pl.days:
		if typeof(d) == TYPE_STRING: days.append(d)                 # a 0.12.x day that is not a string would break the report
	pl.days = days
	var won: Array = []
	for e in pl.won:
		if typeof(e) == TYPE_ARRAY and e.size() >= 3 and e.slice(0, 3).all(func(v): return typeof(v) in [TYPE_INT, TYPE_FLOAT]):
			won.append([int(e[0]), float(e[1]), float(e[2])])
	pl.won = won.slice(maxi(0, won.size() - 60))
	for k in pl.runs.keys():
		var rw = pl.runs[k]
		if typeof(rw) != TYPE_ARRAY or rw.size() < 2 or typeof(rw[0]) not in [TYPE_INT, TYPE_FLOAT] or typeof(rw[1]) not in [TYPE_INT, TYPE_FLOAT]:
			pl.runs.erase(k)
	for k in pl.deaths.keys():
		if typeof(pl.deaths[k]) not in [TYPE_INT, TYPE_FLOAT]: pl.deaths.erase(k)

func mark_dirty() -> void:
	_dirty = true

func _process(dt: float) -> void:
	_t += dt
	if _dirty and _t > 1.0:
		flush()

func flush() -> void:
	_dirty = false
	_t = 0.0
	var tmp := path + ".tmp"
	var text := JSON.stringify(data)
	if not _write_tmp(tmp, text):
		# nothing is rotated: the profile and its backup stay as they were, and the next flush tries again
		_dirty = true
		DirAccess.remove_absolute(tmp)
		if not _write_failed: Diag.mark("warning: profile could not be written, the last save is kept")
		_write_failed = true
		push_warning("cannot write profile")
		return
	_write_failed = false
	# keep the previous good profile as <path>.bak; if that move fails the new profile is still written
	if FileAccess.file_exists(path):
		var bak := path + ".bak"
		if _main_bad:
			DirAccess.remove_absolute(path)                 # a main known to be bad never replaces the good backup
		else:
			if FileAccess.file_exists(bak): DirAccess.remove_absolute(bak)
			var e := DirAccess.rename_absolute(path, bak)
			if e != OK: Diag.mark("warning: profile backup failed (error %d)" % e)
	var d := DirAccess.open("user://")
	if d:
		d.rename(tmp.get_file(), path.get_file())
	_main_bad = false

## Writes text to p and checks it: the open, the store, the file error, and that the file reads back whole.
func _write_tmp(p: String, text: String) -> bool:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null: return false
	var stored := f.store_string(text)
	var err := f.get_error()
	f.close()
	if not stored or err != OK: return false
	var back = _read_profile(p)
	return typeof(back) == TYPE_DICTIONARY

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if _dirty: flush()

# ---------------------------------------------------------------- helpers
## Weapons a run may offer: the four starters plus everything earned.
func weapon_pool() -> Array:
	var out: Array = []
	var locked := {}
	for u in Content.UNLOCKS: locked[u.w] = true
	for id in Content.WEAPON_IDS:
		if not locked.has(id) or data.unlocked.has(id): out.append(id)
	return out

## Progress toward one unlock: [have, need].
func unlock_progress(u: Dictionary) -> Array:
	var have := 0
	if u.stat == "cleared":
		for c in data.cleared:
			if c: have += 1
	else:
		have = int(data.stats.get(u.stat, 0))
	return [mini(have, int(u.need)), int(u.need)]

## Grants every unlock whose condition is now met; returns the newly earned weapon ids.
func check_unlocks() -> Array:
	var got: Array = []
	for u in Content.UNLOCKS:
		if data.unlocked.has(u.w): continue
		var pr := unlock_progress(u)
		if pr[0] >= pr[1]:
			data.unlocked.append(u.w)
			got.append(u.w)
	if not got.is_empty(): mark_dirty()
	return got

# ---------------------------------------------------------------- moving a profile (Copy save / Paste save)
## Options > Copy save / Paste save carry a profile across a reinstall: a change of signing key (the release key,
## with the Play Store) means uninstalling, and that wipes the app's data. The profile travels as one line of text:
##   RIFTSURVIVORS-SAVE:1:<JSON size>:<checksum>:<base64 of the gzipped JSON>
## The checksum catches a paste that was cut short or mangled; spaces and line breaks a chat app adds are ignored.
## NOT_TRANSFERRED stays with the phone: its own benchmark and self-test results, and purchases. The coffee unlock
## lives in user://entitlement.cfg, never in the save, and only Google Play can restore it, so a pasted save can never grant one.
const SAVE_TAG := "RIFTSURVIVORS-SAVE"
## Saves copied from 0.12.x, when the game was called Shardfall, still import, so a profile can move to the new package.
const OLD_SAVE_TAG := "SHARDFALL-SAVE"
const NOT_TRANSFERRED := ["selftest", "bench", "purchases"]

static func encode_save(d: Dictionary) -> String:
	var raw := JSON.stringify(d).to_utf8_buffer()
	var b64 := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_GZIP))
	return "%s:1:%d:%s:%s" % [SAVE_TAG, raw.size(), b64.sha256_text().left(12), b64]

func export_text() -> String:
	var d := data.duplicate(true)
	for k in NOT_TRANSFERRED: d.erase(k)
	return encode_save(d)

## The profile inside a pasted text, or why there is none (a String).
static func decode_save(text: String) -> Variant:
	var t := text.replace(" ", "").replace("\n", "").replace("\r", "").replace("\t", "")
	var parts := t.split(":")
	if parts.size() != 5 or (parts[0] != SAVE_TAG and parts[0] != OLD_SAVE_TAG): return "That is not a Rift Survivors save."
	if parts[1] != "1": return "That save comes from a newer version of the game."
	var size := int(parts[2])
	if parts[4].sha256_text().left(12) != parts[3] or size <= 0 or size > 50000000:
		return "The save is incomplete or damaged: copy all of it and try again."
	var raw := Marshalls.base64_to_raw(parts[4]).decompress(size, FileAccess.COMPRESSION_GZIP)
	var parsed = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() == size else null
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("version"): return "The save is damaged."
	return parsed

## Replaces the profile with a pasted one: "" when done, else why it was refused (and nothing changed). The
## profile it replaces is kept beside it (<profile>_before_paste.json).
func import_text(text: String) -> String:
	var got = decode_save(text)
	if typeof(got) == TYPE_STRING: return got
	var keep := {}
	for k in NOT_TRANSFERRED:
		if data.has(k): keep[k] = data[k]
	var bk := FileAccess.open(path.get_basename() + "_before_paste.json", FileAccess.WRITE)
	if bk != null:
		bk.store_string(JSON.stringify(data))
		bk.close()
	var base := defaults()
	data = defaults()
	_merge(data, got)
	_veteran(got)
	_normalise()
	for k in NOT_TRANSFERRED:
		if keep.has(k): data[k] = keep[k]
		elif base.has(k): data[k] = base[k]
		else: data.erase(k)
	flush()
	return ""

func opt(k: String):
	return data.options.get(k, DEFAULT_OPTIONS.get(k))

func set_opt(k: String, v) -> void:
	data.options[k] = v
	mark_dirty()
	if k == "volume" or k == "voice_volume": apply_audio()

## Options > Audio. Master and Voice are bus levels (VoiceBank's lines play on VoiceHero, VoiceNarrator and
## VoiceBoss, which all feed Voice); 0 mutes the bus. Music and SFX are not: VoiceBank ducks those two buses
## under a line and returns them to 0 dB, so their sliders scale the players instead (Sfx: the ambience by
## music_volume, every effect and the fire bed by sfx_volume).
func apply_audio() -> void:
	for b in [["Master", "volume"], ["Voice", "voice_volume"]]:
		var i := AudioServer.get_bus_index(b[0])
		if i < 0: continue
		var v := clampf(float(opt(b[1])), 0.0, 1.0)
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))

## The Voice bus alone (kept for the voice tests and callers from 0.10.0's first pass).
func apply_voice_volume() -> void:
	apply_audio()

func add_currency(id: String, n: int = 1) -> void:
	data.currency[id] = int(data.currency.get(id, 0)) + n
	mark_dirty()

func bestiary_count(kind_id: String) -> int:
	return int(data.bestiary.get(kind_id, 0))

func bestiary_tier(kind_id: String) -> int:
	var c := bestiary_count(kind_id)
	var t := 0
	for th in Content.BESTIARY_TIERS:
		if c >= th: t += 1
	return t

func lore_sets() -> int:
	return data.lore.size() / Content.LORE_SET

func season() -> Dictionary:
	var week := int(Time.get_unix_time_from_system() / 604800.0)
	return Content.SEASONS[week % Content.SEASONS.size()]

## Three prophecies on offer, each with three reward choices; rerolled after one is fulfilled or abandoned.
func prophecy_offers() -> Array:
	var P: Dictionary = data.prophecy
	if P.offers.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var ids: Array = Content.PROPHECY_IDS.duplicate()
		var act: Dictionary = P.active
		if not act.is_empty(): ids.erase(act.id)
		for k in 3:
			var id: String = ids.pop_at(rng.randi_range(0, ids.size() - 1))
			var rw: Array = Content.PROPHECY_REWARD_IDS.duplicate()
			var pick: Array = []
			for r in 3: pick.append(rw.pop_at(rng.randi_range(0, rw.size() - 1)))
			P.offers.append([id, pick])
		mark_dirty()
	return P.offers

func has_nemesis() -> bool:
	return not data.nemesis.is_empty()
