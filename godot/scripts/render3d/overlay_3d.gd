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
	_icons(w, on)
	if not _stag.is_empty() and not w.over: _staggered(w)
	_fragments(w, on)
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
## telegraphs' warning colour. Steady (no pulse), so it reads the same with reduced flashing. WARD_W wide (4 dp, over a
## dark under-stroke 3 wider): the 2.5 and 1.5 unit lines were 1.6 and 1.0 dp.
const WARD_SEG := 48
const WARD_REACH := World.WARD_R + 900.0       # a Warden drawn farther than this from the hero gets no ring
const WARD_LINK_R := World.WARD_R + 40.0       # a warded foe drawn within this of a Warden is linked to it
const WARD_W := 4.0 * UIKit.UNITS_PER_DP
const UNDER := Color(0.02, 0.02, 0.04)
var _ring := PackedVector2Array()
func _wards(w: World) -> void:
	var sw := w.sw
	var col := Color(Content.WARN, 0.85)
	var link := Color(Content.WARN, 0.6)
	var under := Color(UNDER, 0.6)
	_ring.resize(WARD_SEG + 1)
	var ws := wardens_drawn(w)
	var ln := ward_links(w, ws)
	var k := 0
	for wi in ws:
		var c := view.lerp_pos(sw.prev[wi], sw.pos[wi])
		Diag.first("ward ring")
		for s in WARD_SEG + 1:
			var a := TAU * s / WARD_SEG
			_ring[s] = view.to_screen(c + Vector2(cos(a), sin(a)) * World.WARD_R, 3.0)
		draw_polyline(_ring, under, WARD_W + 3.0, true)
		draw_polyline(_ring, col, WARD_W, true)
		var cs := view.to_screen(c, sw.rad[wi] * 1.6)
		while k < ln.size() and ln[k] == wi:
			var j := ln[k + 1]
			var qs := view.to_screen(view.lerp_pos(sw.prev[j], sw.pos[j]), sw.rad[j] * 1.2)
			draw_line(cs, qs, under, WARD_W + 3.0, true)
			draw_line(cs, qs, link, WARD_W, true)
			draw_circle(qs, WARD_W + 1.5, under)
			draw_circle(qs, WARD_W * 0.5 + 1.5, link)
			k += 2

## ---- the threat roles' icons: a glyph over each role foe, in its colour (World.ROLE_COL), drawn in code
const ICON_DP := 26.0
static func icon_px() -> float:
	return ICON_DP * UIKit.UNITS_PER_DP

## A shrouded foe (standing in a row's tear, inactive) wears its icon at half strength.
static func icon_alpha(flags: int) -> float:
	return 0.5 if (flags & Swarm.F_SHROUD) != 0 else 1.0

## The role whose icon foe i wears: "warden", "mortar", "firebrand", "hunter" (the first living member of each pack only), else "".
static func icon_role(w: World, i: int) -> String:
	if i < 0 or i >= w.sw.n: return ""
	var f := w.sw.flags[i]
	if (f & Swarm.F_WARDEN) != 0: return "warden"
	if (f & Swarm.F_MORTAR) != 0: return "mortar"
	if (f & Swarm.F_FIREBRAND) != 0: return "firebrand"
	if (f & Swarm.F_HUNTER) != 0 and w.hunter_leads().has(i): return "hunter"
	return ""

## The glyph for a role, in unit coordinates (y down), as [outline points, closed polygon?, fill?] strokes. The shape names the
## role, so the colour-blind option changes nothing: a shield, a target ring with a falling shell (a ring of points and a
## shell), a flame, a double chevron. A fragment's kind has one too (0.13, the owner's call), drawn over its shard: a cracked
## diamond (Rupture), a coin (Greed), an eye (Dread).
static func glyph_strokes(role: String) -> Array:
	match role:
		"rupture":
			return [[PackedVector2Array([Vector2(0, -0.95), Vector2(0.72, 0), Vector2(0, 0.95), Vector2(-0.72, 0)]), true, false],
				[PackedVector2Array([Vector2(0, -0.95), Vector2(-0.3, -0.4), Vector2(0.3, 0.05), Vector2(-0.25, 0.45), Vector2(0, 0.95)]), false, false]]
		"greed":
			return [[_glyph_circle(Vector2.ZERO, 0.85), true, true], [_glyph_circle(Vector2.ZERO, 0.48), true, false]]
		"dread":
			var eye := PackedVector2Array()
			for s in 7: eye.append(Vector2(-0.95 + 1.9 * s / 6.0, -0.55 * sin(PI * s / 6.0)))
			for s in range(5, 0, -1): eye.append(Vector2(-0.95 + 1.9 * s / 6.0, 0.55 * sin(PI * s / 6.0)))
			return [[eye, true, false], [_glyph_circle(Vector2.ZERO, 0.26), true, true]]
		"warden":
			return [[PackedVector2Array([Vector2(-0.65, -0.6), Vector2(0, -0.82), Vector2(0.65, -0.6), Vector2(0.6, 0.1), Vector2(0, 0.85), Vector2(-0.6, 0.1)]), true, true]]
		"mortar":
			var ring := PackedVector2Array()
			for s in 17: ring.append(Vector2(cos(TAU * s / 16.0), sin(TAU * s / 16.0)) * 0.5 + Vector2(0, 0.35))
			return [[ring, false, false], [PackedVector2Array([Vector2(0, -0.95), Vector2(0, -0.2)]), false, false],
				[PackedVector2Array([Vector2(-0.22, -0.4), Vector2(0, -0.1), Vector2(0.22, -0.4)]), false, false]]
		"firebrand":
			return [[PackedVector2Array([Vector2(0, -0.95), Vector2(0.5, 0.1), Vector2(0.45, 0.6), Vector2(0, 0.9), Vector2(-0.45, 0.6), Vector2(-0.5, 0.1)]), true, true]]
	return [[PackedVector2Array([Vector2(-0.7, -0.05), Vector2(0, -0.6), Vector2(0.7, -0.05)]), false, false],
		[PackedVector2Array([Vector2(-0.7, 0.55), Vector2(0, 0), Vector2(0.7, 0.55)]), false, false]]

## A circle of radius r round c as 16 points (closed by draw_glyph).
static func _glyph_circle(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for s in 16: out.append(c + Vector2(cos(TAU * s / 16.0), sin(TAU * s / 16.0)) * r)
	return out

## Draws a role's glyph, radius r, centred on c, over ci's current transform: a dark under-stroke, then the colour.
static func draw_glyph(ci: CanvasItem, role: String, c: Vector2, r: float, col: Color) -> void:
	var lw := maxf(2.0, r * 0.22)
	for st in glyph_strokes(role):
		var pts := PackedVector2Array()
		for p in st[0]: pts.append(c + p * r)
		if st[1]: pts.append(pts[0])
		ci.draw_polyline(pts, Color(UNDER, 0.9 * col.a), lw + 3.0, true)
		if st[2]: ci.draw_colored_polygon(pts.slice(0, pts.size() - 1), Color(col, col.a * 0.55))
		ci.draw_polyline(pts, col, lw, true)

func _icons(w: World, on: Rect2) -> void:
	var sw := w.sw
	var half := icon_px() * 0.5
	var leads := w.hunter_leads()
	var todo := PackedInt32Array()
	for u in w.role_uids:
		var i := sw.index_of(u)
		if i >= 0 and i < sw.n and sw.uid[i] == u and sw.hp[i] > 0.0: todo.append(i)
	todo.append_array(leads)
	for i in todo:
		var role := icon_role(w, i)
		if role == "": continue
		var sp := view.to_screen(view.lerp_pos(sw.prev[i], sw.pos[i]), sw.rad[i] * 2.6 + 8.0) + Vector2(0, -half - (24.0 if (sw.flags[i] & Swarm.F_ELITE) != 0 else 4.0))     # an elite's affix tags sit there
		if not on.has_point(sp): continue
		var a := icon_alpha(sw.flags[i])
		draw_circle(sp, half, Color(UNDER, 0.7 * a))
		draw_glyph(self, role, sp, half * 0.72, Color(World.ROLE_COL[role], a))

## A fragment's kind over its shard (0.13, the owner's call): its glyph in the kind's colour on a dark disc, as the threats'
## icons are drawn, above its loot plate (drawn after, over the disc's foot).
const FRAG_GLYPH_R := 11.0
func _fragments(w: World, on: Rect2) -> void:
	for p in w.picks:
		if p.k != "fragment": continue
		var sp := view.to_screen(p.pos, 26.0) + Vector2(0, -38)
		if not on.has_point(sp): continue
		var kind := String(p.data)
		draw_circle(sp, FRAG_GLYPH_R + 4.0, Color(UNDER, 0.7))
		draw_glyph(self, kind, sp, FRAG_GLYPH_R, Content.fragment_col(kind))

## The Wardens whose wards are drawn this frame, as swarm indices in World.role_uids order: alive, a Warden, drawn within
## WARD_REACH of the hero.
func wardens_drawn(w: World) -> PackedInt32Array:
	var out := PackedInt32Array()
	var sw := w.sw
	for u in w.role_uids:
		var wi := sw.index_of(u)
		if wi < 0 or wi >= sw.n or sw.uid[wi] != u or (sw.flags[wi] & Swarm.F_WARDEN) == 0: continue
		if view.lerp_pos(sw.prev[wi], sw.pos[wi]).distance_squared_to(w.pp) > WARD_REACH * WARD_REACH: continue
		out.append(wi)
	return out

## The ward links as pairs (Warden, foe) of swarm indices, Warden by Warden in the order given and each Warden's foes in
## swarm order: every foe under a ward (Swarm.ward_t), not immune to wards, drawn within WARD_LINK_R of the Warden. The
## warded foes are found in one pass over the swarm for all the Wardens, reading its arrays through locals (Task 9, R58:
## with three Wardens among Act V's 489 foes, 0.09 ms a frame against 0.31 ms for a pass for each Warden).
func ward_links(w: World, wardens: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	if wardens.is_empty(): return out
	var sw := w.sw
	var WT := sw.ward_t
	var FL := sw.flags
	var PREV := sw.prev
	var POS := sw.pos
	var js := PackedInt32Array()
	var qs := PackedVector2Array()
	for j in sw.n:
		if WT[j] > 0.0 and (FL[j] & Swarm.WARD_IMMUNE) == 0:
			js.append(j)
			qs.append(view.lerp_pos(PREV[j], POS[j]))
	var r2 := WARD_LINK_R * WARD_LINK_R
	for wi in wardens:
		var c := view.lerp_pos(PREV[wi], POS[wi])
		for k in js.size():
			if js[k] != wi and qs[k].distance_squared_to(c) <= r2:
				out.append(wi)
				out.append(js[k])
	return out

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
			"fragment": _loot.append([p, "Fragment of " + String(p.data).capitalize(), Content.fragment_col(String(p.data)), 17, -10.0])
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
