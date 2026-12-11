class_name TearStrips
extends MeshInstance3D
## 0.13 goal 1: the rift tear a row of foes stands in until it charges. One jagged dark-violet strip with a glow per World.Tear,
## laid along its a -> b at stand height and rebuilt each frame (a handful of tears at most). It opens over World.TEAR_OPEN
## (tear_phase.x, growing from its middle); at the lift it flashes and closes over World.TEAR_CLOSE (tear_phase.y). That flash,
## starting on the lift tick itself, is the only warning the row charges (a lifted Firebrand has no wind-up). A tear whose
## members all died before the lift is still drawn: it opens and closes like any other.

const HALF_W := 15.0           # the strip's half width at its fullest, in world units
const GLOW_K := 2.4            # the glow reaches this many half widths out
const SEG := 20.0              # about one jag every SEG units along the strip
const JAG := 6.0               # how far a jag leaves the line, each side
const LIFT_Y := 2.0            # above the ground, clear of its z-fight
const FLASH_CALM := 0.3        # Reduce flashing: the flash is at most this share of full
const FLASH_MAX_A := 0.6       # the flash's own opacity at its peak: a violet-white wash, never a white slab
const FLASH_COL := Color(0.78, 0.62, 1.0)

var strips := 0                # tears drawn by the last update
var _im := ImmediateMesh.new()

func _init() -> void:
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1e6, -200, -1e6), Vector3(2e6, 1200, 2e6))
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	material_override = m

## The lift flash from tear_phase.y (a negative y: not lifted yet, no flash): full at the lift, fading to nothing as the tear
## closes. With Options > Reduce flashing it is at most FLASH_CALM of that, and steady in the same way.
static func flash_alpha(phase_y: float, reduce: bool) -> float:
	if phase_y < 0.0 or phase_y >= 1.0: return 0.0
	var a := 1.0 - phase_y * phase_y
	return a * (FLASH_CALM if reduce else 1.0)

## The flash laid over the strip at `flash` (flash_alpha's value): a violet-white at most FLASH_MAX_A opaque.
static func flash_color(flash: float) -> Color:
	return Color(FLASH_COL, FLASH_MAX_A * flash)

## A strip's half width at a point: its taper (0..1 along it), how far it has opened and how far it has shut. The lift
## itself adds nothing: the flash does not widen it.
static func half_width(taper: float, open: float, shut: float) -> float:
	return HALF_W * taper * open * shut

## Rebuilds the strips for every tear of `w`, positioned like the foes they hold (the hero as the view draws it, plus the offset).
func update(w: World, view: WorldView3D) -> void:
	_im.clear_surfaces()
	strips = 0
	if w == null or w.tears.is_empty(): return
	var reduce := bool(Save.opt("reduce_flash"))
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for tr in w.tears:
		var ph := w.tear_phase(tr)
		_strip(tr, ph, view, w.t >= tr.lift, reduce)
		strips += 1
	_im.surface_end()

## The strip's sampling, shared with the Classic 2D view: along a -> b of a tear born at `born` in phase `ph`, one sample
## [centre, normal, half width] per jag (the jag seeded by the birth, so it does not shimmer); empty for a strip under a unit long.
static func spine(a: Vector2, b: Vector2, born: float, ph: Vector2) -> Array:
	var ab := b - a
	var len := ab.length()
	var out: Array = []
	if len < 1.0: return out
	var u := ab / len
	var nrm := u.orthogonal()
	var open := smoothstep(0.0, 1.0, ph.x)
	var shut := 1.0 - ph.y                                     # the strip narrows to nothing as it closes
	var seg := maxi(4, int(len / SEG))
	var seed := born * 7.31
	for s in seg + 1:
		var f := float(s) / float(seg)
		var along := (f - 0.5) * open                           # opens from the middle outward
		var taper := sin(PI * f)                                # pointed ends
		var jag := (_hash(float(s) + seed) - 0.5) * 2.0 * JAG * open
		out.append([a.lerp(b, 0.5) + u * along * len + nrm * jag, nrm, half_width(taper, open, shut)])
	return out

## Where each of the five colour rows lies across the strip, in half widths: glow edge, glow at the rim, core, rim, glow edge.
const ROWS := [-GLOW_K, -1.0, 0.0, 1.0, GLOW_K]

## The five row colours at lift flash `flash` (flash_alpha) and opening `open` (0..1, smoothed): the dark core with its violet
## glow, the flash's violet-white wash blended in, all faded in as the tear opens. Shared with the Classic 2D view.
static func row_colors(flash: float, open: float) -> PackedColorArray:
	var cols := PackedColorArray([
		Color(0.32, 0.10, 0.62, 0.0),                           # outer glow edge
		Color(0.30, 0.09, 0.58, 0.34),                          # glow at the strip's rim
		Color(0.05, 0.0, 0.10, 0.92),                           # the dark core
		Color(0.30, 0.09, 0.58, 0.34),
		Color(0.32, 0.10, 0.62, 0.0)])
	var fade := clampf(open * 1.4, 0.0, 1.0)
	for r in 5:
		var base := cols[r]
		var col := base
		if flash > 0.0 and base.a > 0.0:
			var ov := flash_color(flash)
			col = Color(base.r, base.g, base.b).lerp(ov, ov.a)
			col.a = minf(1.0, maxf(base.a * (1.0 - 0.5 * ov.a), ov.a))
		col.a *= fade
		cols[r] = col
	return cols

func _strip(tr: World.Tear, ph: Vector2, view: WorldView3D, lifted: bool, reduce: bool) -> void:
	var base := Vector2.ZERO if tr.fixed else view.hero_p
	var sp := spine(base + tr.a, base + tr.b, tr.born, ph)
	if sp.is_empty(): return
	var cols := row_colors(flash_alpha(ph.y if lifted else -1.0, reduce), smoothstep(0.0, 1.0, ph.x))
	var prev: Array = []
	for q in sp:
		var cur: Array = []
		for r in 5:
			var p: Vector2 = q[0] + q[1] * ROWS[r] * q[2]
			cur.append([Vector3(p.x, view.stand_y(p) + LIFT_Y, p.y), cols[r]])
		if not prev.is_empty():
			for r in 4:
				var q00: Array = prev[r]
				var q01: Array = prev[r + 1]
				var q10: Array = cur[r]
				var q11: Array = cur[r + 1]
				_tri(q00, q01, q10)
				_tri(q01, q11, q10)
		prev = cur

func _tri(p: Array, q: Array, r: Array) -> void:
	for v in [p, q, r]:
		_im.surface_set_color(v[1])
		_im.surface_add_vertex(v[0])

static func _hash(x: float) -> float:
	return fposmod(sin(x * 12.9898) * 43758.5453, 1.0)
