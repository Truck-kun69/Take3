class_name Hud
extends Control
## In-run HUD, ARPG layout (Diablo IV / PoE2):
##  bottom-left  liquid life globe (value in the num face), bottom-right ultimate globe
##  bottom-centre action bar: Roll / Flask 1 / Flask 2 / Ultimate slots with cooldown sweeps and key hints,
##                and a thin experience bar along the bottom edge
##  top-centre   carved timer plate (or rift progress), level / kills / gold line, ornate boss bar (or a Lockdown's wave line)
##  top-left     buff tiles with remaining seconds; right side: active events and the combo counter
##  centre       event banners in Cinzel with an ornamental rule; toasts on the left
## On touch devices the action bar and ultimate globe give way to the touch buttons.

signal pause_pressed

var w: World
var project: Callable            # world (sim plane) -> screen; set by main for the active renderer
var life: Globe
var ultg: Globe
var bar: ActionBar
var xp_bar: ProgressBar
var clock: Label
var info: Label
var boss_box: VBoxContainer
var boss_bar: ProgressBar
var boss_name: Label
var lock_lbl: Label                # a Lockdown's wave line ("Lockdown 2/3 · 41 s"), in the boss bar's place under the plate
var buffs: BuffTray
var events_lbl: Label
var combo_lbl: Label
var banner_box: VBoxContainer
var banner_t: Label
var banner_rule: Control
var _compact := false
var banner_s: Label
var banner_time := 0.0
var toasts: VBoxContainer
var upgrade_lbl: Label
var fps_lbl: Label
var _frame_ms := 16.0
var flash_rect: ColorRect
var vignette: ColorRect
var pause_btn: Button
const PAUSE_SIDE := 64
var top_plate: PanelContainer
var fury_bar: FuryBar               # under the ultimate globe (on touch, under the ULT button)
const FURY_H := 26.0
## Below this life fraction the vignette reddens, the life globe pulses and Berserk's edge gives way (FX3D.berserk_edge_alpha).
const LOW_LIFE := 0.35
const LOW_PULSE_HZ := 2.0            # the life globe's low-life pulse
const LOW_PULSE_SCALE := 0.07        # its scale swing at the lowest life
var _cache := {}

## How low life is: 0 at or above LOW_LIFE, rising to 1 at no life. Drives the vignette and the life globe's pulse.
## The full-screen flash (a hit, a level, an ult): the hero's own colour, at most 0.35 opaque (0.105 with Reduce flashing).
## It was white up to 0.6 and washed the late screen (0.13 goal 6).
static func flash_color(hero: int, fl: float, reduce: bool) -> Color:
	var c := Content.col(String(Content.HEROES[clampi(hero, 0, Content.HEROES.size() - 1)].col))
	return Color(c.r, c.g, c.b, clampf(fl * 1.6, 0.0, 0.35) * (0.3 if reduce else 1.0))

static func low_life_amount(life_frac: float) -> float:
	return clampf((LOW_LIFE - life_frac) / LOW_LIFE, 0.0, 1.0)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect = _rect(Color(1, 1, 1, 0))
	vignette = _rect(Color(0, 0, 0, 0))
	var vm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float k = 0.0; void fragment(){ float d = distance(UV, vec2(0.5)); COLOR = vec4(0.55, 0.0, 0.03, smoothstep(0.35, 0.75, d) * k); }"
	vm.shader = sh
	vignette.material = vm
	# top centre: timer plate, info line, boss bar
	top_plate = PanelContainer.new()
	top_plate.add_theme_stylebox_override("panel", UIKit.nine("btn_normal", 16, Vector4(26, 4, 26, 6)))
	top_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := UIKit.vbox(0)
	clock = UIKit.label("2:30", 30, UIKit.GOLD, false, "display_heavy")
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(clock)
	info = UIKit.label("", 15, UIKit.DIM, false, "display")
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(info)
	top_plate.add_child(tv)
	add_child(top_plate)
	boss_box = UIKit.vbox(2)
	boss_box.visible = false
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_name = UIKit.label("", 20, Color("f0d8c8"), false, "display")
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_name)
	boss_bar = UIKit.bar(Color("a01820"), 26)
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_child(boss_bar)
	lock_lbl = UIKit.label("", 24, Content.WARN.lerp(Color("f6e7c8"), 0.35), false, "display")
	lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_lbl.add_theme_constant_override("outline_size", 6)
	lock_lbl.visible = false
	boss_box.add_child(lock_lbl)
	add_child(boss_box)
	buffs = BuffTray.new()
	add_child(buffs)
	events_lbl = UIKit.label("", 16, Color("d9c7ff"), true, "display")
	events_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	events_lbl.add_theme_constant_override("outline_size", 5)
	add_child(events_lbl)
	combo_lbl = UIKit.label("", 20, UIKit.GOLD, false, "display")      # "Streak +N% XP" (it was "x364" at 34)
	combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(combo_lbl)
	# bottom: globes, action bar, experience
	life = Globe.new(); life.deep = Color(0.3, 0.01, 0.03); life.bright = Color(0.95, 0.14, 0.12)
	add_child(life)
	ultg = Globe.new(); ultg.deep = Color(0.16, 0.06, 0.32); ultg.bright = Color(0.9, 0.62, 1.0)
	add_child(ultg)
	fury_bar = FuryBar.new()
	add_child(fury_bar)
	bar = ActionBar.new()
	add_child(bar)
	xp_bar = UIKit.bar(Color("c99a3a"), 14)
	xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(xp_bar)
	# banner, toasts, notices
	banner_box = UIKit.vbox(2)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_t = UIKit.label("", 46, Color.WHITE, false, "display_heavy")
	banner_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART     # upright a long act title (DROWNED CATHEDRAL) is wider than the canvas
	banner_box.add_child(banner_t)
	banner_rule = UIKit.divider()
	banner_rule.custom_minimum_size = Vector2(520, 22)
	banner_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	banner_box.add_child(banner_rule)
	banner_s = UIKit.label("", 21, UIKit.TEXT, false, "italic")
	banner_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_s.add_theme_constant_override("outline_size", 6)
	banner_box.add_child(banner_s)
	add_child(banner_box)
	toasts = UIKit.vbox(4)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toasts)
	upgrade_lbl = UIKit.label("", 18, Color("9bff8a"), false, "display")
	upgrade_lbl.add_theme_constant_override("outline_size", 5)
	add_child(upgrade_lbl)
	fps_lbl = UIKit.label("", 14, UIKit.DIM, false, "num")
	add_child(fps_lbl)
	# 64 x 64 (it was 56 x 46: 30 dp tall on an S22, the only way into Gear, Settings and leaving a run on touch)
	pause_btn = UIKit.button("II", func(): pause_pressed.emit(), PAUSE_SIDE)
	pause_btn.custom_minimum_size = Vector2(PAUSE_SIDE, PAUSE_SIDE)
	pause_btn.add_theme_font_size_override("font_size", 26)
	add_child(pause_btn)

func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r

func bind(world: World) -> void:
	w = world
	_cache.clear()
	_last_vs = Vector2(-1, -1); _last_hp = -1; _last_ult = -1; _last_clock = -1; _last_info = -1; _last_combo = -1; _last_up = "?"; _ev_t = 0.0
	boss_box.visible = false
	lock_lbl.visible = false
	banner_time = 0.0
	upgrade_lbl.text = ""
	UIKit.clear(toasts)
	buffs.w = world
	bar.w = world
	fury_bar.w = world
	w.banner.connect(show_banner)
	w.toast.connect(show_toast)
	w.item_found.connect(func(it: Dictionary, up: bool):
		if up: upgrade_lbl.text = "Upgrade found: " + Items.name_of(it) + "   (Pause, then Gear)"
		elif int(it.rarity) >= Content.Rarity.RARE: show_toast(Items.name_of(it), Content.col(Content.RARITY_COL[it.rarity])))

## Sets a label's text only when it differs; returns true when it did (the caller may need to re-centre).
func _put(k: String, node: Label, txt: String) -> bool:
	if _cache.get(k) != txt:
		_cache[k] = txt
		node.text = txt
		return true
	return false

var _last_vs := Vector2(-1, -1)
var _last_touch := false
var _last_lh := false
var _last_hp := -1
var _last_ult := -1
var _last_clock := -1
var _last_info := -1
var _last_combo := -1
var _last_up := "?"
var _ev_t := 0.0
var _redraw_t := 0.0
var _safe := Vector4.ZERO              # safe-area insets in canvas units (left, top, right, bottom)
var _banner_scaled := false
## The lantern's flame, built once: a half ellipse plus a tip whose height follows the light.
var _flame_o := PackedVector2Array()
var _flame_i := PackedVector2Array()

var banner_dur := 2.8
## A banner: `dur` seconds (World.banner's hold when it gives one: a boss's roar ends its banner at Bosses.ROAR_T). One that comes
## while a subtitle is up, or (landscape) while a row or a Lockdown breach stands where it would hang (R12), is compacted.
func show_banner(t: String, s: String, c: Color, dur: float = 2.8) -> void:
	banner_t.text = t.to_upper()
	banner_s.text = s
	banner_t.add_theme_color_override("font_color", c.lerp(Color("f6e7c8"), 0.35))
	banner_dur = maxf(0.8, dur)
	banner_time = banner_dur
	_banner_col = c
	_compacted = false
	_apply_compact(false)
	if _sub_live or (_landscape() and row_in_band(banner_box.position.y, banner_foot())): _compact_banner()

const ACT_BANNER_S := 3.5
## A campaign run opens on its act (Story): the title and, under it, the act's place in the story ("Act I · Where the
## first shard fell"), for ACT_BANNER_S, longer if that line needs it to be read at 15 characters a second
## (VoiceBank.read_seconds). The first line of its lore went with it: 108-122 characters in 3.5 s is 31-35 a second;
## the Codex keeps the lore. `title_only` while the coach's first prompt is due (main.start): the review found the
## act's lore (23 words), the narrator's line (23) and Brask's "Drag... to move" (11) on screen at once two seconds
## in, the instruction smallest and last.
func act_banner(world: World, title_only: bool = false) -> void:
	if world.mode != "campaign": return
	var a := Story.act(world.stage)
	var sub := "" if title_only else String(a.subtitle)
	show_banner(String(a.title), sub, Content.col(Content.STAGES[world.stage].acc), maxf(ACT_BANNER_S, VoiceBank.read_seconds(sub)))

## The top HUD row's foot (the timer plate and, under it, the boss bar), from the safe area's top: the band the coach's
## panel and the run's subtitles use sits under it. The plate ends 8 + ~72 down and the boss bar ~56 under that.
const TOP_ROW_H := 136.0
static func top_row_bottom(m: Vector4) -> float:
	return m.y + TOP_ROW_H

const MAX_PLATES := 4
const TOAST_HOLD := 2.2
## A toast is a dark plate with a coloured edge. The same text as the newest live plate does not stack another: that plate
## reads "<text>  xN" and its time starts over. At most MAX_PLATES at once, the oldest dropped.
func show_toast(t: String, c: Color) -> void:
	var live: Array[Node] = []
	for ch in toasts.get_children():
		if not ch.is_queued_for_deletion(): live.append(ch)
	if not live.is_empty():
		var last: Node = live[live.size() - 1]
		if String(last.get_meta("base", "")) == t:
			var n := int(last.get_meta("n", 1)) + 1
			last.set_meta("n", n)
			((last as PanelContainer).get_child(0) as Label).text = "%s  x%d" % [t, n]
			(last as PanelContainer).modulate.a = 1.0
			_toast_life(last as PanelContainer, 0.0)
			return
	while live.size() >= MAX_PLATES:
		live.pop_front().queue_free()
	# a dark plate with a coloured edge, faded in (bare outlined text was hard to read over effects)
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.set_meta("base", t)
	pc.set_meta("n", 1)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.025, 0.03, 0.72)
	sb.border_width_left = 3
	sb.border_color = c
	sb.content_margin_left = 12; sb.content_margin_right = 14; sb.content_margin_top = 3; sb.content_margin_bottom = 4
	sb.corner_radius_top_right = 6; sb.corner_radius_bottom_right = 6
	pc.add_theme_stylebox_override("panel", sb)
	var l := UIKit.label(t, 18, c.lerp(Color("f6e7c8"), 0.25), false, "body")
	pc.add_child(l)
	toasts.add_child(pc)
	pc.modulate.a = 0.0
	_toast_life(pc, 0.14)

## The plate's life: fade in over `fade_in` (none on a merge), hold, fade out, free. Replaces any earlier tween on it.
func _toast_life(pc: PanelContainer, fade_in: float) -> void:
	if pc.has_meta("tw"):
		var old: Tween = pc.get_meta("tw")
		if old.is_valid(): old.kill()
	var tw := create_tween()
	pc.set_meta("tw", tw)
	if fade_in > 0.0: tw.tween_property(pc, "modulate:a", 1.0, fade_in)
	tw.tween_interval(TOAST_HOLD)
	tw.tween_property(pc, "modulate:a", 0.0, 0.45)
	tw.tween_callback(pc.queue_free)

func _touch() -> bool:
	return UIKit.is_touch()

func _process(dt: float) -> void:
	if w == null: return
	var vs := get_viewport_rect().size
	var touch := _touch()
	# Layout is recomputed only when the screen size or the touch mode changes (it used to move and resize
	# every control every frame, and reset the top plate's size, which re-ran its container layout).
	# Content-driven positions (the plate's centring, the boss bar under it, the combo under the event
	# list) follow their text through `_put`, which reports a change.
	# the left-handed layout puts the touch buttons bottom left, so the life globe takes the bottom right (it sat on
	# ROLL: the button's centre 129 px from the globe's on an S22, their radii 78 + 95)
	var lh := touch and bool(Save.opt("left_handed"))
	var relayout := vs != _last_vs or touch != _last_touch or lh != _last_lh
	if relayout:
		_last_vs = vs
		_last_touch = touch
		_last_lh = lh
		var gs := clampf(minf(vs.x, vs.y) / 720.0, 0.75, 1.25) * (0.85 if touch else 1.0)
		var m := UIKit.safe_margins(vs)          # x left, y top, z right, w bottom: camera cutouts, rounded corners
		_safe = m
		var gsize := 150.0 * gs
		life.size = Vector2(gsize, gsize)
		life.position = Vector2((vs.x - gsize - 14 - m.z) if lh else (14 + m.x), vs.y - gsize - 12 - m.w)
		ultg.visible = not touch
		ultg.size = Vector2(gsize, gsize)
		ultg.position = Vector2(vs.x - gsize - 14 - m.z, vs.y - gsize - 18 - FURY_H - m.w)      # the Fury meter under it
		if touch:                                    # under the touch ULT button, clear of ROLL
			for b in TouchControls.layout_for(vs, m, lh):
				if b.id != "ult": continue
				var fw := maxf(110.0, float(b.r) * 2.6)
				fury_bar.size = Vector2(fw, FURY_H)
				fury_bar.position = Vector2(b.pos.x - fw * 0.5, b.pos.y + float(b.r) + 6.0)
		else:
			fury_bar.size = Vector2(gsize * 0.9, FURY_H)
			fury_bar.position = Vector2(ultg.position.x + gsize * 0.05, ultg.position.y + gsize + 4.0)
		bar.visible = not touch
		var bw := minf(vs.x - 2 * gsize - 60, 4 * 76.0 * gs + 3 * 10)
		bar.slot = 76.0 * gs
		bar.size = Vector2(bw, 76.0 * gs + 20)
		bar.position = Vector2((vs.x - bw) * 0.5, vs.y - bar.size.y - 22 - m.w)
		var xl := (vs.x * 0.45) if lh else (life.position.x + gsize + 10)
		var xr := (life.position.x - 10) if lh else ((ultg.position.x - 10) if not touch else (vs.x * 0.55))
		xp_bar.position = Vector2(xl, vs.y - 26 - m.w)
		xp_bar.size = Vector2(maxf(60.0, xr - xl), 16)
		pause_btn.position = Vector2(vs.x - PAUSE_SIDE - 12 - m.z, 10 + m.y)
		buffs.size = Vector2(vs.x * 0.35, 60)
		events_lbl.size = Vector2(minf(360, vs.x * 0.4), 0)          # placed with the plate (_fit_top)
		combo_lbl.size = Vector2(200, 0)
		banner_box.pivot_offset = Vector2(vs.x * 0.5, 40.0)
		banner_box.size = Vector2(vs.x, 0)
		toasts.position = Vector2(18 + m.x, vs.y * 0.4)
		fps_lbl.position = Vector2(vs.x - 330 - m.z, vs.y - 70 - m.w)
	# globes and bottom bar: values
	life.fill = w.hp / w.max_hp
	var hp_i := ceili(w.hp)
	if hp_i != _last_hp:
		_last_hp = hp_i
		life.value_text = "%d" % hp_i
	life.hurt = 1.0 if w.hit_t > 0.0 else 0.0
	# the globe pulses below the low-life threshold, Berserk or not
	life.pivot_offset = life.size * 0.5
	life.scale = Vector2.ONE * (1.0 + LOW_PULSE_SCALE * low_life_amount(life.fill) * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU * LOW_PULSE_HZ)))
	if not touch:
		ultg.fill = w.ult / 100.0
		var ult_i := int(w.ult)
		if ult_i != _last_ult:
			_last_ult = ult_i
			ultg.value_text = "READY" if w.ult >= 100.0 else "%d%%" % ult_i
	xp_bar.value = w.xp / w.need
	# top centre: the strings are rebuilt only when a number in them changes
	var plate_dirty := relayout
	var clock_key := int(ceilf(w.t)) * 4 + (1 if w.boss_spawned else 0) + (2 if w.bosses.herald_uid >= 0 else 0) + int(w.progress) * 100000
	if clock_key != _last_clock:
		_last_clock = clock_key
		match w.mode:
			"rift": plate_dirty = _put("clock", clock, "%s   %d%%" % [_fmt(Content.GR_TIME - w.t), int(w.progress)]) or plate_dirty
			"pinnacle": plate_dirty = _put("clock", clock, _fmt(maxf(0.0, w.bosses.herald_at - w.t)) if w.bosses.herald_uid < 0 else "THE HERALD") or plate_dirty
			_: plate_dirty = _put("clock", clock, "BOSS" if w.boss_spawned else _fmt(Content.STAGE_TIME - w.t)) or plate_dirty
	var info_key := w.lvl * 1000003 + w.kills * 1009 + int(w.gold)
	if info_key != _last_info:
		_last_info = info_key
		plate_dirty = _put("info", info, "Level %d   ·   %d slain   ·   %d gold" % [w.lvl, w.kills, int(w.gold)]) or plate_dirty
	if plate_dirty:
		top_plate.size = Vector2(0, 0)
		top_plate.position = Vector2((vs.x - top_plate.get_combined_minimum_size().x) * 0.5, 8 + _safe.y)
		_fit_top(vs)
	var bf := w.bosses.boss_hp_frac()
	var boss_on := bf >= 0.0
	var lock_on := w.lockdown.active
	if boss_on != boss_name.visible or lock_on != lock_lbl.visible:
		boss_name.visible = boss_on
		boss_bar.visible = boss_on
		lock_lbl.visible = lock_on
		boss_box.visible = boss_on or lock_on
		plate_dirty = true
	if lock_on:
		_put("lock", lock_lbl, "Lockdown %d/3 · %d s" % [w.lockdown.wave, ceili(maxf(0.0, w.lockdown.left))])
	if boss_on:
		boss_bar.value = bf
		var nm := "Rift Guardian" if w.mode == "rift" else ("The Shard Herald" + ("   ·   Enraged" if w.bosses.H.get("enraged", false) else "   ·   Phase %d" % w.bosses.herald_phase()) if w.mode == "pinnacle" else String(Story.act(w.stage).boss_name))
		_put("bn", boss_name, nm.to_upper())
	# running events: rebuilt four times a second (they show whole seconds and counts)
	_ev_t -= dt
	var ev_dirty := relayout or plate_dirty               # _fit_top may have moved the event list
	if _ev_t <= 0.0 or relayout:
		_ev_t = 0.25
		var et := ""
		for ev in w.director.active:
			var line: String = Content.EVENTS[ev.id].name
			match ev.id:
				"breach": line += "  %ds  (%d)" % [ceili(ev.life), ev.kills]
				"cursed": line += ("  %d/%d  %ds" % [ev.kills, ev.quota, ceili(ev.life)]) if ev.state == 1 else "  (touch the chest)"
				"delirium": line += "  reward %d" % ev.reward
				"eclipse", "meteor", "merchant", "forge": line += "  %ds" % ceili(ev.life)
			et += line + "\n"
		ev_dirty = _put("ev", events_lbl, et.strip_edges()) or ev_dirty
	# the streak as what it gives: +0.2% experience a kill, at most +50% (World._step_pickups); the bare count ("x4511" at 34,
	# in gold) was the run's kill count again and read like the hoard's multiplier
	var combo_i := mini(50, int(w.combo * 0.2)) if w.combo >= 10 else 0
	var combo_moved := false
	if combo_i != _last_combo:
		combo_moved = (_last_combo <= 0) != (combo_i <= 0)     # the streak line appeared or went
		_last_combo = combo_i
		_put("combo", combo_lbl, ("Streak  +%d%% XP" % combo_i) if combo_i > 0 else "")
	if ev_dirty:
		combo_lbl.position = Vector2(vs.x - 216 - _safe.z, events_lbl.position.y + events_lbl.get_combined_minimum_size().y + 6)
	if (boss_on or lock_on) and (plate_dirty or ev_dirty or combo_moved):
		_place_boss(vs)
	if relayout or plate_dirty or ev_dirty or combo_moved: _place_banner(vs)
	# banner and toasts
	var a := 0.0
	if banner_time > 0.0:
		banner_time -= dt
		a = clampf(banner_time / 0.5, 0, 1) * clampf((banner_dur - banner_time) / 0.2, 0, 1)
	if banner_box.modulate.a != a: banner_box.modulate.a = a
	if a > 0.0 or _banner_scaled:
		var punch := clampf(1.0 - (banner_dur - banner_time) / 0.22, 0.0, 1.0) if banner_time > 0.0 else 0.0
		banner_box.scale = Vector2.ONE * (1.0 + 0.12 * punch * punch)        # lands with a small punch
		_banner_scaled = punch > 0.0
	var up_txt := upgrade_lbl.text
	if up_txt != _last_up or relayout:
		_last_up = up_txt
		upgrade_lbl.position = Vector2((vs.x - upgrade_lbl.get_combined_minimum_size().x) * 0.5, bar.position.y - 30 if not touch else vs.y - 230 - _safe.w)
	fps_lbl.visible = bool(Save.opt("show_fps"))
	if fps_lbl.visible:
		_frame_ms = lerpf(_frame_ms, dt * 1000.0, 0.1)
		fps_lbl.text = "%d fps  %.1f ms  %d foes  sim %.1f  view %.1f\n%d draws  %dk tris  %s  3D %d%%" % [Engine.get_frames_per_second(), _frame_ms, w.sw.n, w.step_us / 1000.0, Diag.view_us / 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
			"GPU crowd" if w.crowd != null and w.crowd.ready else "CPU crowd", int(get_viewport().scaling_3d_scale * 100.0)]
	flash_rect.color = flash_color(w.hero, w.flash, bool(Save.opt("reduce_flash")))
	var low := low_life_amount(w.hp / w.max_hp) * (0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.008))
	(vignette.material as ShaderMaterial).set_shader_parameter("k", low)
	# the custom-drawn layer (off-screen markers, lantern, hoard and prophecy lines) redraws at 20 Hz:
	# none of it needs the full frame rate, and every redraw rebuilds its polygons and text
	_redraw_t -= dt
	if _redraw_t <= 0.0 or relayout:
		_redraw_t = 0.05
		queue_redraw()

static func _fmt(s: float) -> String:
	s = maxf(0.0, ceilf(s))
	return "%d:%02d" % [int(s) / 60, int(s) % 60]

## Edge-of-screen chevrons pointing at off-screen objectives (events, shrines, rare loot, bosses).
func _draw() -> void:
	if w == null or not project.is_valid(): return
	var vs := get_viewport_rect().size
	var targets: Array = []
	for ev in w.director.active:
		targets.append([ev.pos, Content.col(Content.EVENTS[ev.id].col)])
	for o in w.director.objects:
		targets.append([o.pos, Content.col(Content.BUFFS[o.id].col)])
	for p in w.picks:
		if p.k == "item" and int(p.data.rarity) >= Content.Rarity.RARE:
			targets.append([p.pos, Content.col(Content.RARITY_COL[p.data.rarity])])
		elif p.k == "lore":
			targets.append([p.pos, Color("e8dcc0")])
		elif p.k == "fragment":                         # in its kind's colour (0.13), as its shard, ring and icon
			targets.append([p.pos, Content.fragment_col(String(p.data))])
	for u in w.boss_uids:
		var i := w.sw.index_of(u)
		if i >= 0: targets.append([w.sw.pos[i], Content.DANGER])
	for e in w.rift_echoes:
		if not e.taken: targets.append([e.pos, Color("c48aff")])
	var c := vs * 0.5
	var rect := Rect2(Vector2(50, 120), vs - Vector2(100, 300))
	for t in targets:
		var sp: Vector2 = project.call(t[0] as Vector2)
		if rect.has_point(sp): continue
		var d := sp - c
		if d.length() < 1.0: continue
		var k := minf(absf((rect.size.x * 0.5) / d.x) if d.x != 0.0 else INF, absf((rect.size.y * 0.5) / d.y) if d.y != 0.0 else INF)
		var at := c + d * k
		var dir := d.normalized()
		var n := dir.orthogonal()
		var col: Color = t[1]
		var pts := PackedVector2Array([at + dir * 16.0, at + n * 11.0 - dir * 6.0, at - dir * 1.0, at - n * 11.0 - dir * 6.0])
		draw_colored_polygon(pts, Color(0.05, 0.04, 0.04, 0.85))
		var inner := PackedVector2Array([at + dir * 11.0, at + n * 7.0 - dir * 3.0, at + dir * 1.0, at - n * 7.0 - dir * 3.0])
		draw_colored_polygon(inner, col)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("c99a50"), 1.5)
	_hunter_arrow(vs)
	_lantern()

## The Hunter arrow: while a pack has just come and is off screen (World.hunter_alert), a pulsing double chevron on the screen
## edge toward it, ARROW_DP wide, in the Hunter's colour. It sits in a rect inset from the edges (ARROW_TOP below the top
## row, where the banners and the tear band are, and clear of the bottom thumb band), so it never lies on the top band.
const ARROW_DP := 48.0
const ARROW_TOP := 210.0
const ARROW_BOTTOM := 190.0
const ARROW_SIDE := 56.0
const ARROW_HZ := 2.0
func _hunter_arrow(vs: Vector2) -> void:
	var tgt := w.hunter_alert()
	if tgt == Vector2.INF: return
	var sp: Vector2 = project.call(tgt)
	var size := ARROW_DP * UIKit.UNITS_PER_DP
	var rect := Rect2(Vector2(ARROW_SIDE + size * 0.5, ARROW_TOP + size * 0.5), vs - Vector2(2.0 * ARROW_SIDE + size, ARROW_TOP + ARROW_BOTTOM + size))
	var c := vs * 0.5
	var d := sp - c
	if d.length() < 1.0: d = Vector2.RIGHT
	var k := minf(absf((rect.size.x * 0.5) / d.x) if d.x != 0.0 else INF, absf((rect.size.y * 0.5) / d.y) if d.y != 0.0 else INF)
	var at := c + d * minf(k, 1.0e6)
	at = at.clamp(rect.position, rect.end)
	var a := 0.9 if bool(Save.opt("reduce_flash")) else 0.75 + 0.25 * cos(TAU * ARROW_HZ * Time.get_ticks_msec() / 1000.0)
	draw_set_transform(at, d.angle() + PI * 0.5)
	var col := Color(World.ROLE_COL.hunter, a)
	draw_circle(Vector2.ZERO, size * 0.5, Color(Overlay3D.UNDER, 0.7 * a))
	Overlay3D.draw_glyph(self, "hunter", Vector2.ZERO, size * 0.36, col)
	draw_set_transform(Vector2.ZERO, 0.0)

## Small HUD text (hoard, prophecy, Engulfed): UIKit.MIN_TEXT (it was 16, 10.3 sp on an S22) with a dark outline so
## it reads over effects.
func _small(f: Font, p: Vector2, txt: String, c: Color) -> void:
	draw_string_outline(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.MIN_TEXT, 4, Color(0.02, 0.015, 0.02, 0.85 * c.a))
	draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.MIN_TEXT, c)

## The lantern (World.light): a flame and a bar left of the timer plate. Gold while lit, guttering
## toward violet as it fades; below the Engulfed line it pulses and the flame shrinks to an ember.
func _lantern() -> void:
	if w.mode == "pinnacle": return
	var wid := LANTERN_W
	var at := lantern_at()
	var l: float = w.light
	var eng := l < World.LIGHT_ENGULF
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
	var col := Color("6a4fb0").lerp(Color("ffc45a"), clampf(l / 0.7, 0.0, 1.0))
	if eng: col = col.lerp(Color("b48aff"), pulse * 0.6)
	var bar := Rect2(at + Vector2(0, -6), Vector2(wid, 12))
	draw_rect(bar.grow(2.0), Color(0.03, 0.02, 0.03, 0.85))
	draw_rect(Rect2(bar.position, Vector2(wid * w.light_cap, 12)), Color(0.12, 0.1, 0.12, 0.9))
	draw_rect(Rect2(bar.position, Vector2(wid * l, 12)), col)
	var ex := bar.position.x + wid * World.LIGHT_ENGULF
	draw_line(Vector2(ex, bar.position.y - 2), Vector2(ex, bar.end.y + 2), Color(0.8, 0.7, 1.0, 0.7), 1.5)
	draw_rect(bar.grow(2.0), Color("c99a50"), false, 1.2)
	# the flame: a teardrop that shrinks and dims with the light
	var fc := Vector2(at.x - 17.0, at.y + 4.0)
	var fh := lerpf(7.0, 21.0, clampf(l / 0.6, 0.0, 1.0)) * (1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.021))
	if _flame_o.is_empty():
		for i in 13:
			var fa := PI * i / 12.0
			_flame_o.append(Vector2(cos(fa) * 7.5, sin(fa) * 5.5))
			_flame_i.append(_flame_o[i] * 0.72)
		_flame_o.append(Vector2.ZERO)
		_flame_i.append(Vector2.ZERO)
	_flame_o[13] = Vector2(0, -fh)
	_flame_i[13] = Vector2(0, -fh * 0.72)
	draw_set_transform(fc)
	draw_colored_polygon(_flame_o, Color(0.02, 0.01, 0.02, 0.8))
	draw_colored_polygon(_flame_i, col.lightened(0.25))
	draw_set_transform(Vector2.ZERO)
	if w.hoard > 0.0 or w.hoard_mult > 1.0:                  # bank-or-push: what a death would cost
		var f3 := UIKit.font("label")
		var hc := Color("7fd8ff").lerp(Color("ffb347"), clampf((w.hoard_mult - 1.0) / 2.0, 0.0, 1.0))
		_small(f3, Vector2(bar.position.x, bar.end.y + 16.0), "HOARD %d  x%.1f" % [int(w.hoard), w.hoard_mult], hc)
	if not w.prophecy.is_empty():                              # the active prophecy's progress
		var f4 := UIKit.font("label")
		var pr: Vector2 = w.prophecy_progress()
		var pc := Color("ffd27a") if not w.prophecy_done else Color("8aff9a")
		var ptx := ("%s  %d/%d" % [Content.PROPHECIES[w.prophecy.id].name.to_upper(), int(pr.x), int(pr.y)]) if not w.prophecy_done else "PROPHECY FULFILLED"
		_small(f4, Vector2(bar.position.x, bar.end.y + 36.0), ptx, pc)      # 20 under the hoard's line at the 18 floor
	# the meter's name: "LIGHT" while lit (the bar was unnamed until it fell under the line), "ENGULFED" under it
	var f2 := UIKit.font("label")
	var et := lantern_word()
	var ew := f2.get_string_size(et, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.MIN_TEXT).x     # measured at the size _small draws
	_small(f2, Vector2(fc.x - 14.0 - ew, bar.end.y - 1.0), et, Color(0.8, 0.68, 1.0, 0.6 + 0.4 * pulse) if eng else Color(col, 0.9))

## The lantern's word: "ENGULFED" under the line, else "LIGHT" (the name Brask's notes give it).
func lantern_word() -> String:
	return "ENGULFED" if w != null and w.light < World.LIGHT_ENGULF else "LIGHT"


const LANTERN_W := 150.0
var _word_w := -1.0
## The width the lantern keeps left of its flame for its word ("ENGULFED", the longest, at the small-text size).
func lantern_word_w() -> float:
	if _word_w < 0.0: _word_w = UIKit.font("label").get_string_size("ENGULFED", HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.MIN_TEXT).x
	return _word_w

## Where the lantern's bar starts (its left end, mid-height): left of the timer plate, or under it on a narrow (upright)
## screen, there shifted right so its word clears the plate's left edge (the buff tray uses the room left of the plate).
func lantern_at() -> Vector2:
	var tp := top_plate.position
	var ps := top_plate.get_combined_minimum_size()
	var at := Vector2(tp.x - LANTERN_W - 28.0, tp.y + ps.y * 0.5 + 6.0)
	if at.x < 230.0:
		at = Vector2(maxf(tp.x + ps.x * 0.5 - LANTERN_W * 0.5 + 10.0, tp.x + lantern_word_w() + 31.0), tp.y + ps.y + 18.0)   # 18 under: at 8 a full flame (21 tall) reached 9 units into the plate
	return at

## All the lantern draws (its word, flame and bar, the hoard and prophecy lines under it); empty when it is not drawn.
func lantern_rect() -> Rect2:
	if w == null or w.mode == "pinnacle": return Rect2()
	var at := lantern_at()
	var x0 := at.x - 31.0 - lantern_word_w()
	return Rect2(x0, at.y - 21.0, at.x + LANTERN_W + 2.0 - x0, 69.0)

## The top band kept apart (the review's S22 probe at x1.125: upright, a third buff tile drew over the timer, and in a
## boss fight the lantern and its lines over the boss's name and bar; sideways the prophecy line over the boss name):
## the buff tray wraps before the plate and the lantern; upright the event list starts under the lantern.
func _fit_top(vs: Vector2) -> void:
	var lr := lantern_rect()
	var x0 := 14.0 + _safe.x
	var stop := top_plate.position.x
	if lr.size.x > 0.0: stop = minf(stop, lr.position.x)
	buffs.position = Vector2(x0, 12.0 + _safe.y)
	buffs.max_w = maxf(BuffTray.TILE, stop - 8.0 - x0)
	var ex := vs.x - events_lbl.size.x - 16.0 - _safe.z
	var ey := PAUSE_SIDE + 22.0 + _safe.y                              # under the pause button
	if lr.size.x > 0.0 and lr.end.x + 8.0 > ex: ey = maxf(ey, lr.end.y + 6.0)
	events_lbl.position = Vector2(ex, ey)

## The banner hangs a fifth of the way down, and never over the boss's name and bar when they hang lower (a short screen,
## or the bar pushed down under the lantern or the event list). Landscape: the top of the band under the top HUD row,
## which the subtitle and the coach's panel then stack under (stack_top): a banner never moves down onto the hero.
func _place_banner(vs: Vector2) -> void:
	var y := vs.y * 0.2
	if vs.x >= vs.y: y = top_row_bottom(_safe) + Subtitles.BAND_GAP
	if boss_box.visible: y = maxf(y, boss_box.position.y + boss_box.get_combined_minimum_size().y + 8.0)
	banner_box.position = Vector2(0, y)

## Landscape: where the next thing in the band (subtitle, coach panel) starts: under a live banner (with the room its
## landing punch takes), else at the band's top.
func stack_top() -> float:
	if banner_time > 0.0: return banner_foot() + Subtitles.BAND_GAP
	return top_row_bottom(_safe) + Subtitles.BAND_GAP

## The banner's foot as it hangs now (full or compact), with the room its landing punch takes.
func banner_foot() -> float:
	return banner_box.position.y + banner_box.get_combined_minimum_size().y + BANNER_PUNCH

## R12 (0.13 final review): the foot of the top band as it stands now, from the canvas top: the top HUD row's foot, or, held
## sideways, the lowest of it and what is up in the band under it: a live banner, the subtitle (subs) and the coach's panel
## (coach; shown, or holding its place while it waits for a row to lift). main gives it to the view as the open view's top,
## so the sim stands rows and Lockdown breaches under the text, never behind it (a top pack with no slot left lands off
## screen). It reads the safe area cached at the last layout (_safe). A banner in its last BANNER_CLEAR s (under a fifth
## opaque, fading) holds nothing: the HUD's clock and the sim's run a frame apart, and a boss's roar ends its banner on the
## tick its rows come (Bosses.ROAR_T). Upright the banner hangs lower and the subtitle and the coach sit at the bottom.
const BANNER_CLEAR := 0.1
var subs: Subtitles                  # main sets them: the band's other text (band_foot)
var coach: Coach
func band_foot() -> float:
	var y := top_row_bottom(_safe)
	if not _landscape(): return y
	if banner_time > BANNER_CLEAR: y = maxf(y, banner_foot())
	if subs != null: y = maxf(y, subs.band_foot())
	if coach != null: y = maxf(y, coach.band_foot())
	return y

func _landscape() -> bool:
	var vs := get_viewport_rect().size
	return vs.x >= vs.y

## Does a row (or a Lockdown breach) stand on screen between y0 and y1 (canvas units, the full width; ROW_PAD more each
## side for the bodies on its line)? A tear stands from its birth to its lift; its segment is projected (project) whole.
const ROW_PAD := 12.0
func row_in_band(y0: float, y1: float) -> bool:
	if w == null or not project.is_valid(): return false
	var r := Rect2(0.0, y0 - ROW_PAD, get_viewport_rect().size.x, maxf(0.0, y1 - y0) + 2.0 * ROW_PAD)
	for tr: World.Tear in w.tears:
		if w.t >= tr.lift: continue
		var base := Vector2.ZERO if tr.fixed else w.pp
		if seg_hits_rect(project.call(base + tr.a), project.call(base + tr.b), r): return true
	return false

## Does the segment a-b touch rect r?
static func seg_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b): return true
	var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		if Geometry2D.segment_intersects_segment(a, b, c[k], c[(k + 1) % 4]) != null: return true
	return false

const BANNER_PUNCH := 6.0            # the banner grows 12% about 40 units down its box as it lands
const BANNER_COMPACT_FONT := 36

## A banner that comes while a subtitle is up (or that a subtitle comes under) is compacted for the rest of its life: just its
## title, smaller (no rule, no sub-line), so the title, a two-line subtitle and the gaps fit the band at phone size (1560x720
## UI: 147 units). Its sub-line often holds the instruction, so it is posted once as a toast instead. The next banner starts
## fresh. Subtitles tells us each frame whether one is up (showing or fading).
var _sub_live := false
var _compacted := false              # this banner has been compacted (it stays so)
var _banner_col := Color.WHITE
func set_subtitle_live(on: bool) -> void:
	_sub_live = on
	if on and banner_time > 0.0 and not _compacted: _compact_banner()

func _compact_banner() -> void:
	_compacted = true
	_apply_compact(true)
	var sub := banner_s.text
	if sub != "": show_toast(sub, _banner_col)

func _apply_compact(on: bool) -> void:
	if on == _compact: return
	_compact = on
	banner_rule.visible = not on
	banner_s.visible = not on
	banner_t.add_theme_font_size_override("font_size", BANNER_COMPACT_FONT if on else 46)

## The boss's name and bar (or a Lockdown's wave line): centred under the plate, and under the lantern, the event list or
## the streak where one of them shares its columns (by more than a sliver: sideways the event list's box reaches 3 units
## into them).
func _place_boss(vs: Vector2) -> void:
	var bwid := minf(vs.x * 0.5, 640.0)
	var bx := (vs.x - bwid) * 0.5
	var y := top_plate.position.y + top_plate.get_combined_minimum_size().y + 6.0
	# the event list wraps (its minimum width is 0) and the streak is right-aligned: their boxes are their set widths
	var ev := Rect2(events_lbl.position, Vector2(events_lbl.size.x, events_lbl.get_combined_minimum_size().y)) if events_lbl.text != "" else Rect2()
	var cb := Rect2(combo_lbl.position, Vector2(combo_lbl.size.x, combo_lbl.get_combined_minimum_size().y)) if combo_lbl.text != "" else Rect2()
	for r: Rect2 in [lantern_rect(), ev, cb]:
		if r.size.x <= 0.0 or r.size.y <= 0.0 or r.position.y > y + 60.0: continue
		if minf(r.end.x, bx + bwid) - maxf(r.position.x, bx) > 24.0: y = maxf(y, r.end.y + 4.0)
	boss_box.size = Vector2(bwid, 0)
	boss_box.position = Vector2(bx, y)


## Liquid globe with the bronze frame and a value in the num face.
class Globe extends Control:
	var fill := 1.0
	var hurt := 0.0
	var value_text := ""
	var deep := Color.RED
	var bright := Color.RED
	var _liq: ColorRect
	var _frame: TextureRect
	var _val: Label
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_liq = ColorRect.new()
		_liq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/globe.gdshader")
		_liq.material = m
		add_child(_liq)
		_frame = TextureRect.new()
		_frame.texture = UIKit.tex("orb_frame")
		_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_frame)
		_val = UIKit.label("", 22, Color("fff3e6"), false, "num_heavy")
		_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_val.add_theme_constant_override("outline_size", 6)
		add_child(_val)
	func _process(_dt: float) -> void:
		var inset := size * 0.06
		_liq.position = inset
		_liq.size = size - inset * 2.0
		_frame.size = size
		_val.size = size
		_val.add_theme_font_size_override("font_size", maxi(UIKit.MIN_TEXT, int(size.x * 0.21)))     # 23 on a touch S22 (was 0.15: 18, the HUD's smallest number)
		_val.text = value_text
		var m := _liq.material as ShaderMaterial
		m.set_shader_parameter("fill", fill)
		m.set_shader_parameter("hurt", hurt)
		m.set_shader_parameter("deep", deep)
		m.set_shader_parameter("bright", bright)
		m.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)


## The Fury meter (spec D): the chain's fill in Berserk's red, labelled FURY; full, READY (the next execution starts
## Berserk); in Berserk, BERSERK over its seconds draining. Shown only while Fury builds or Berserk runs, and never once
## the run is over. `state` is what it shows ("", "fury", "ready", "berserk").
class FuryBar extends Control:
	var w: World
	var state := ""
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
	func _process(_dt: float) -> void:
		state = ""
		if w != null and not w.over:
			if w.berserk(): state = "berserk"
			elif w.fury_ready(): state = "ready"
			elif w.fury > 0.0: state = "fury"
		var on := state != ""
		if on != visible: visible = on
		if on: queue_redraw()
	## READY's brightness pulse: 0 in every other state, and 0 to PULSE_MAX at PULSE_HZ when ready (steady with reduce flashing).
	const PULSE_HZ := 1.5
	const PULSE_MAX := 0.35
	static func pulse(st: String, t: float, reduce: bool) -> float:
		if st != "ready" or reduce: return 0.0
		return PULSE_MAX * (0.5 - 0.5 * cos(TAU * PULSE_HZ * t))
	## The words on the meter now.
	func label() -> String:
		if w == null: return "FURY"
		return "BERSERK" if w.berserk() else ("READY" if w.fury_ready() else "FURY")
	func _draw() -> void:
		if w == null: return
		var col := Content.col(Content.BUFFS.berserk.col)
		var bz := w.berserk()
		var frac := w.fury / 100.0
		if bz: frac = w.buffs.remaining("berserk") / float(Content.BUFFS.berserk.dur)
		var fill := col.lightened(0.2) if bz else col.lerp(Color.WHITE, pulse(state, Time.get_ticks_msec() / 1000.0, bool(Save.opt("reduce_flash"))))
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.03, 0.02, 0.02, 0.82))
		draw_rect(Rect2(Vector2(3, 3), Vector2((size.x - 6) * clampf(frac, 0.0, 1.0), size.y - 6)), fill)
		draw_rect(r, Color("c99a50"), false, 1.5)
		var f := UIKit.font("display")
		var fs := UIKit.MIN_TEXT
		var txt := label()
		var at := Vector2((size.x - f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) * 0.5, (size.y + f.get_ascent(fs) - f.get_descent(fs)) * 0.5)
		draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
		draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f6e7c8"))


## Bottom action bar: four bronze slots with an icon glyph, cooldown sweep, charge fill and key hint.
class ActionBar extends Control:
	var w: World
	var slot := 76.0
	const SLOTS := [["roll", "Space"], ["f0", "1"], ["f1", "2"], ["ult", "R"]]
	var tex: Texture2D
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex = UIKit.tex("slot")          # load outside _draw: a texture first loaded mid-draw renders blank
	func _process(_dt: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if w == null: return
		var fnt := UIKit.font("num")
		var lfont := UIKit.font("display")
		var gap := 10.0
		for k in SLOTS.size():
			var r := Rect2(Vector2(k * (slot + gap), 0), Vector2(slot, slot))
			draw_texture_rect(tex, r, false)
			var c := r.get_center()
			var rad := slot * 0.3
			var frac := 1.0
			var col := Color.WHITE
			var label := ""
			match SLOTS[k][0]:
				"roll":
					frac = clampf(1.0 - w.roll_cd / 1.4, 0, 1); col = Color("cfe9ff"); label = "Roll"
					_glyph_roll(c, rad, col)
				"f0", "f1":
					var fl: Dictionary = w.flasks[0 if SLOTS[k][0] == "f0" else 1]
					frac = fl.c / fl.max
					col = Color("e0333a") if fl.id == "life" else Color("8adfff")
					label = "Life" if fl.id == "life" else String(fl.id).capitalize()
					_glyph_flask(c, rad, col, frac)
				"ult":
					frac = w.ult / 100.0; col = Color("d8a8ff"); label = "Ultimate"
					_glyph_star(c, rad, col)
			if frac < 1.0:                                      # cooldown / charge sweep
				var pts := PackedVector2Array([c])
				var a0 := -PI / 2 + TAU * frac
				for s in 25:
					var a := a0 + (TAU * (1.0 - frac)) * s / 24.0
					pts.append(c + Vector2(cos(a), sin(a)) * slot * 0.42)
				draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
			elif SLOTS[k][0] == "ult":
				draw_arc(c, slot * 0.42, 0, TAU, 40, Color(0.85, 0.6, 1.0, 0.5 + 0.4 * sin(Time.get_ticks_msec() * 0.006)), 3.0)
			draw_string_outline(fnt, r.position + Vector2(6, 20), SLOTS[k][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 4, Color(0, 0, 0, 0.9))
			draw_string(fnt, r.position + Vector2(6, 20), SLOTS[k][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("e8d6b0"))
			var lw := lfont.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string_outline(lfont, Vector2(c.x - lw * 0.5, r.end.y + 17), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.9))
			draw_string(lfont, Vector2(c.x - lw * 0.5, r.end.y + 17), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UIKit.DIM)
	func _glyph_roll(c: Vector2, r: float, col: Color) -> void:
		draw_arc(c, r, -2.4, 1.2, 24, col, 3.0)
		var tip := c + Vector2(cos(1.2), sin(1.2)) * r
		draw_colored_polygon(PackedVector2Array([tip + Vector2(6, -2), tip + Vector2(-4, 6), tip + Vector2(-2, -6)]), col)
	func _glyph_flask(c: Vector2, r: float, col: Color, frac: float) -> void:
		var body := Rect2(c + Vector2(-r * 0.6, -r * 0.3), Vector2(r * 1.2, r * 1.15))
		draw_rect(body, Color(0.08, 0.06, 0.07), true)
		draw_rect(Rect2(body.position + Vector2(0, body.size.y * (1.0 - frac)), Vector2(body.size.x, body.size.y * frac)), col, true)
		draw_rect(body, Color("c99a50"), false, 2.0)
		draw_rect(Rect2(c + Vector2(-r * 0.25, -r * 0.75), Vector2(r * 0.5, r * 0.45)), Color("8a6a3a"), true)
	func _glyph_star(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + i * TAU / 10.0
			pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.42))
		draw_colored_polygon(pts, col)


## Buff tiles: a small bronze slot each, element-coloured gem, stacks, and seconds remaining.
class BuffTray extends Control:
	var w: World
	var tex: Texture2D
	const TILE := 46.0
	const GAP := 8.0
	const ROW := 70.0                     # a tile and its seconds under it
	const SECS_FS := UIKit.MIN_TEXT       # seconds and stacks (they were 16: 10.2 sp on an S22)
	var max_w := 1.0e6                    # Hud._fit_top: the room left of the timer plate and the lantern
	func per_row() -> int:
		return maxi(1, int((max_w + GAP) / (TILE + GAP)))
	## What the tray draws, from its position (canvas units).
	func tray_size() -> Vector2:
		var n: int = w.buffs.list.size() if w != null else 0
		if n == 0: return Vector2.ZERO
		var per := per_row()
		return Vector2(mini(n, per) * (TILE + GAP) - GAP, (ceili(float(n) / per) - 1) * ROW + TILE + 20.0)
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex = UIKit.tex("slot")
	func _process(_dt: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if w == null: return
		var fnt := UIKit.font("num")
		var s := TILE
		var lfnt := UIKit.font("label")
		var per := per_row()
		var i := 0
		for b in w.buffs.list:
			var def: Dictionary = Content.BUFFS[b.id]
			var r := Rect2(Vector2((i % per) * (s + GAP), floorf(float(i) / per) * ROW), Vector2(s, s))
			i += 1
			draw_texture_rect(tex, r, false)
			var col := Content.col(def.col)
			var c := r.get_center()
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(10, 0), c + Vector2(0, 12), c + Vector2(-10, 0)]), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(10, 0), c + Vector2(0, -2)]), col.lightened(0.45))
			# the name's first two letters: colour alone left Rift Surge / Soul Harvest and Speed Pylon / Thunderdome identical
			var tag := String(def.name).left(2)
			var tgw := lfnt.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.MIN_TEXT).x
			draw_string_outline(lfnt, c + Vector2(-tgw * 0.5, 6), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.MIN_TEXT, 5, Color(0, 0, 0, 0.9))
			draw_string(lfnt, c + Vector2(-tgw * 0.5, 6), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UIKit.MIN_TEXT, UIKit.TEXT)
			var frac := clampf(b.t / maxf(0.01, b.dur), 0, 1)
			draw_rect(Rect2(r.position + Vector2(5, s - 7), Vector2((s - 10) * frac, 3)), col, true)
			var txt := "%d" % ceili(b.t)
			draw_string_outline(fnt, r.position + Vector2(4, s + 17), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, SECS_FS, 4, Color(0, 0, 0, 0.9))
			draw_string(fnt, r.position + Vector2(4, s + 17), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, SECS_FS, Color("e8d6b0"))
			if b.stacks > 1:
				draw_string_outline(fnt, r.position + Vector2(s - 20, 17), str(b.stacks), HORIZONTAL_ALIGNMENT_LEFT, -1, SECS_FS, 4, Color(0, 0, 0, 0.9))
				draw_string(fnt, r.position + Vector2(s - 20, 17), str(b.stacks), HORIZONTAL_ALIGNMENT_LEFT, -1, SECS_FS, Color.WHITE)
