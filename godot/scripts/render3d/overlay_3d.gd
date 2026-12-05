class_name Overlay3D
extends Control
## Screen-space text over the 3D world, projected from world positions:
##  - damage numbers (pop, rise, fade; crits larger and gold; reaction names in their colour)
##  - PoE-style loot labels: dark plate, rarity-coloured border and name, for magic and better
##  - boss / exile nameplates with health, elite affix tags, event timers and object names
##  - a constant soft vignette that frames the action (PoE2's look), at most VIGNETTE_MAX alpha

var view: WorldView3D
var font: Font                     # damage numbers (Alegreya Sans black)
var f_name: Font                   # reactions, boss / exile names (Cinzel)
var f_tag: Font                    # events, affixes (Marcellus SC)
var f_loot: Font                   # loot plates (EB Garamond)
var _vig: ColorRect
const VIGNETTE_MAX := 0.35
## An elite's affix names over its life bar: 16 units (10.3 sp on an S22; they were 12, 7.7 sp). Not the UI's 18-unit
## floor: measured over 60 frames of a fight with 8 drops and 6 affixed elites, tags overlapped loot plates 387 times at
## 12, 520 at 16 and 622 at 18 (133 and 235 new). A variable so a probe can draw the same frame at another size.
var affix_size := 16

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = UIKit.font("num_heavy")
	f_name = UIKit.font("display")
	f_tag = UIKit.font("label")
	f_loot = UIKit.font("body")
	_vig = ColorRect.new()
	_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	# gloom (the lantern running low) pulls the dark ring in toward the hero. Never darker than VIGNETTE_MAX
	# anywhere (it reached 0.8 in gloom and buried the edges of the screen)
	sh.code = "shader_type canvas_item; uniform float gloom = 0.0; void fragment(){ vec2 d = (UV - 0.5) * vec2(1.2, 1.0); float r = length(d); float a = smoothstep(0.45, 0.85, r) * 0.3; a = max(a, smoothstep(0.46 - 0.18 * gloom, 0.85 - 0.2 * gloom, r) * %.2f * gloom); COLOR = vec4(0.0, 0.0, 0.03, min(a, %.2f)); }" % [VIGNETTE_MAX, VIGNETTE_MAX]
	sm.shader = sh
	_vig.material = sm
	add_child(_vig)

## Loot and elite plates: which ones exist and their text (item names, affix lists, measured widths) are
## rebuilt at 20 Hz. Their screen positions are still projected every frame: projecting at 20 Hz made the
## labels trail their objects by up to 50 ms whenever the camera moved, and a projection is one call.
const PLATE_HZ := 20.0
var _plate_t := 0.0
var _loot: Array = []      # [pick, text, colour, size, y offset]
var _elites: Array = []    # [uid, text]  (exiles: text is empty, they draw the name and a wide bar)
var _stag: Array = []      # uids of the staggered foes near the hero (World.STAGGER_FRAC): each gets the execution mark

func _process(dt: float) -> void:
	visible = view != null and view.w != null and view.visible
	if visible:
		_plate_t -= dt
		if _plate_t <= 0.0:
			_plate_t = 1.0 / PLATE_HZ
			_rebuild_plates()
		queue_redraw()
		var g := 0.0 if view.w.director.eclipse() else view.w.gloom()     # eclipse already has its own look
		(_vig.material as ShaderMaterial).set_shader_parameter("gloom", g)

func _text(p: Vector2, txt: String, col: Color, size: int, outline: int = 5, f: Font = null) -> void:
	if f == null: f = f_tag
	var wdt := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := p - Vector2(wdt * 0.5, 0)
	draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0.02, 0.02, 0.04, col.a * 0.9))
	draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

## PoE-style loot plate: near-black body, rarity border with a darker inner line, name in Garamond.
func _plate(p: Vector2, txt: String, col: Color, size: int) -> void:
	var sz := f_loot.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var asc := f_loot.get_ascent(size)
	var r := Rect2(p - Vector2(sz.x * 0.5 + 9, asc + 3), Vector2(sz.x + 18, asc + f_loot.get_descent(size) + 6))
	draw_rect(r, Color(0.015, 0.012, 0.018, 0.86))
	draw_rect(r.grow(-2), Color(col.r, col.g, col.b, 0.22), false, 1.0)
	draw_rect(r, col, false, 1.5)
	draw_string(f_loot, Vector2(r.position.x + 9, r.position.y + 3 + asc), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw() -> void:
	if view == null or view.w == null:
		return
	var w := view.w
	var vs := get_viewport_rect().size
	var on := Rect2(Vector2(-60, -60), vs + Vector2(120, 120))
	if not w.role_uids.is_empty(): _wards(w)
	if not _stag.is_empty() and not w.over: _staggered(w)
	# loot labels (PoE style). Only magic+ items and rare drops get plates, to keep the screen clean.
	for e in _loot:
		var pk: Dictionary = e[0]
		var sp := view.to_screen(pk.pos, 26.0)
		if not on.has_point(sp): continue
		_plate(sp + Vector2(0, e[4]), e[1], e[2], e[3])
	# event and object names
	for ev in w.director.active:
		var sp2 := view.to_screen(ev.pos, 60.0)
		if not on.has_point(sp2): continue
		var label: String = Content.EVENTS[ev.id].name
		match ev.id:
			"breach": label += "  %ds" % ceili(ev.life)
			"cursed": label += ("  %d/%d  %ds" % [ev.kills, ev.quota, ceili(ev.life)]) if ev.state == 1 else ""
			"delirium": label += "  %d" % ev.reward
			"eclipse", "meteor", "exile": continue
		_text(sp2, label, Content.col(Content.EVENTS[ev.id].col), 15)
	for o in w.director.objects:
		var sp3 := view.to_screen(o.pos, 96.0)
		if on.has_point(sp3): _text(sp3, Content.BUFFS[o.id].name, Content.col(Content.BUFFS[o.id].col), 14)
	# elite affixes and exile plates (the list comes from _rebuild_plates; positions and life are live)
	for e in _elites:
		var i := w.sw.index_of(int(e[0]))
		if i < 0: continue
		var sp4 := view.to_screen(view.lerp_pos(w.sw.prev[i], w.sw.pos[i]), w.sw.rad[i] * 2.6 + 8.0)     # where the foe is drawn
		if not on.has_point(sp4): continue
		if e[1] == "":
			_text(sp4 + Vector2(0, -12), w.bosses.exile_name, Color("ff8a2b"), 16, 5, f_name)
			_bar(sp4, 70.0, w.sw.hp[i] / w.sw.mhp[i], Color("ff8a2b"))
		else:
			_text(sp4, e[1], Color("8ab4ff"), affix_size, 4)
			_bar(sp4 + Vector2(0, 6), 40.0, w.sw.hp[i] / w.sw.mhp[i], Color("ffd84a"))
	# damage numbers
	if not w.texts.is_empty(): Diag.first("damage numbers")
	for e in w.texts:
		var life := 1.0 if e.tier == 3 else 0.65
		var k: float = e.t / life
		var sp5 := view.to_screen(e.pos, 30.0) + Vector2(0, -46.0 * k - (16.0 if e.tier == 3 else 0.0))
		if not on.has_point(sp5): continue            # off screen: skip the formatting and the outlined draw
		var col: Color = e.col
		var size := 17
		var txt := ""
		match int(e.tier):
			0: txt = str(int(round(e.v)))
			1: txt = str(int(round(e.v))); size = 26; col = Color("ffd24a")
			2: txt = str(int(round(e.v))); size = 19
			3: txt = e.label.to_upper(); size = 19
			4: txt = str(int(round(e.v))); size = 14
		if txt == "0" or txt == "": continue
		col.a = 1.0 - maxf(0.0, k - 0.55) * 2.2
		var pop := 1.0 + (0.45 * (1.0 - minf(1.0, k * 7.0)) if e.tier == 1 else 0.15 * (1.0 - minf(1.0, k * 8.0)))
		_text(sp5, txt, col, int(size * pop), 6 if e.tier == 1 else 5, f_name if e.tier == 3 else font)

## The Wardens' wards: a ring at the ward's reach around each Warden and a link to each foe it shields, in the
## telegraphs' warning colour. Steady (no pulse), so it reads the same with reduced flashing.
const WARD_SEG := 48
var _ring := PackedVector2Array()
func _wards(w: World) -> void:
	var sw := w.sw
	var reach := World.WARD_R + 900.0
	var col := Color(Content.WARN, 0.85)
	var link := Color(Content.WARN, 0.6)
	_ring.resize(WARD_SEG + 1)
	for u in w.role_uids:
		var wi := sw.index_of(u)
		if wi < 0 or wi >= sw.n or sw.uid[wi] != u or (sw.flags[wi] & Swarm.F_WARDEN) == 0: continue
		var c := view.lerp_pos(sw.prev[wi], sw.pos[wi])
		if c.distance_squared_to(w.pp) > reach * reach: continue
		Diag.first("ward ring")
		for k in WARD_SEG + 1:
			var a := TAU * k / WARD_SEG
			_ring[k] = view.to_screen(c + Vector2(cos(a), sin(a)) * World.WARD_R, 3.0)
		draw_polyline(_ring, col, 2.5, true)
		var cs := view.to_screen(c, sw.rad[wi] * 1.6)
		var r2 := (World.WARD_R + 40.0) * (World.WARD_R + 40.0)
		for j in sw.n:
			if sw.ward_t[j] <= 0.0 or j == wi or (sw.flags[j] & Swarm.WARD_IMMUNE) != 0: continue
			var q := view.lerp_pos(sw.prev[j], sw.pos[j])
			if q.distance_squared_to(c) > r2: continue
			var qs := view.to_screen(q, sw.rad[j] * 1.2)
			draw_line(cs, qs, link, 1.5, true)
			draw_circle(qs, 3.0, link)

## A staggered elite or champion's mark, saying "walk into it": a ring at its feet, four arrowheads closing on it and a
## chevron over its plate, in Content.STAGGER on a dark stroke (a ring alone read as the elite aura's own dashed ring).
## It pulses at STAG_HZ, the arrowheads breathing in and out, or holds steady with Options > Reduce flashing.
const STAG_HZ := 4.0
static func stagger_alpha(t: float, calm: bool) -> float:
	return 0.9 if calm else 0.75 + 0.25 * cos(TAU * STAG_HZ * t)

func _staggered(w: World) -> void:
	var sw := w.sw
	var calm := bool(Save.opt("reduce_flash"))
	var a := stagger_alpha(view.time, calm)
	var col := Color(Content.STAGGER, a)
	var dark := Color(0.02, 0.02, 0.04, 0.7 * a)
	_ring.resize(WARD_SEG + 1)
	for u in _stag:
		var i := sw.index_of(int(u))
		if i < 0 or (sw.flags[i] & Swarm.F_STAGGER) == 0 or sw.hp[i] <= 0.0: continue
		var c := view.lerp_pos(sw.prev[i], sw.pos[i])
		var r := sw.rad[i] * 1.45
		for k in WARD_SEG + 1:
			var ang := TAU * k / WARD_SEG
			_ring[k] = view.to_screen(c + Vector2(cos(ang), sin(ang)) * r, 3.0)
		draw_polyline(_ring, dark, 7.0, true)
		draw_polyline(_ring, col, 3.5, true)
		var cs := view.to_screen(c, sw.rad[i])
		var rr := absf(_ring[0].x - cs.x) + 16.0 + (0.0 if calm else 10.0 * (1.0 - a))      # outside the aura ring
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var dn: Vector2 = d.normalized()
			var tip := cs + dn * rr
			var head := PackedVector2Array([tip + (dn * 14.0).rotated(0.6), tip, tip + (dn * 14.0).rotated(-0.6)])
			draw_polyline(head, dark, 8.0, true)
			draw_polyline(head, col, 4.0, true)
		var tip := view.to_screen(c, sw.rad[i] * 2.6 + 8.0) + Vector2(0, -30)      # over the affix tags and life bar
		var chev := PackedVector2Array([tip + Vector2(-12, -10), tip, tip + Vector2(12, -10)])
		draw_polyline(chev, dark, 8.0, true)
		draw_polyline(chev, col, 4.0, true)

func _rebuild_plates() -> void:
	var w := view.w
	_loot.clear()
	for p in w.picks:
		match p.k:
			"item":
				var it: Dictionary = p.data
				if int(it.rarity) >= Content.Rarity.MAGIC:
					_loot.append([p, Items.name_of(it), Content.col(Content.RARITY_COL[it.rarity]), 16 if it.rarity < 2 else 18, -12.0])
			"currency": _loot.append([p, Content.CURRENCY[p.data].name, Content.col(Content.CURRENCY[p.data].col), 15, -10.0])
			"lore": _loot.append([p, "Lore Page", Color("e8dcc0"), 15, -10.0])
			"fragment": _loot.append([p, "Fragment of " + String(p.data).capitalize(), Color("c48aff"), 17, -10.0])
	_elites.clear()
	_stag.clear()
	var sw := w.sw
	for i in sw.n:
		var f := sw.flags[i]
		if (f & (Swarm.F_ELITE | Swarm.F_EXILE)) == 0: continue
		if sw.pos[i].distance_squared_to(w.pp) > 460.0 * 460.0: continue
		if (f & Swarm.F_STAGGER) != 0 and sw.hp[i] > 0.0 and not w.over: _stag.append(sw.uid[i])
		if (f & Swarm.F_EXILE) != 0:
			_elites.append([sw.uid[i], ""])
		elif sw.affix[i] != 0:
			var names := ""
			for bit in Content.AFFIX_NAMES:
				if (sw.affix[i] & bit) != 0: names += Content.AFFIX_NAMES[bit] + " "
			_elites.append([sw.uid[i], names.strip_edges()])

func _bar(p: Vector2, wdt: float, frac: float, col: Color) -> void:
	var r := Rect2(p - Vector2(wdt * 0.5, 0), Vector2(wdt, 5))
	draw_rect(r, Color(0, 0, 0, 0.7))
	draw_rect(Rect2(r.position, Vector2(wdt * clampf(frac, 0, 1), 5)), col)
