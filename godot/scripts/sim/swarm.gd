class_name Swarm
extends RefCounted
## All live foes in parallel packed arrays (structure-of-arrays). Dense: indices 0..n-1 are alive,
## removal swaps the last foe into the hole, so loops never test an "alive" flag and stay cache
## friendly. Anything that must survive a swap (pierce lists, boss references) holds `uid`, not index.
##
## Writes go through methods on this object: in GDScript, `other.packed[i] = v` copies the whole
## array (copy-on-write through a temporary), while `packed[i] = v` on self writes in place.

const CAP := 720

const F_ELITE := 1
const F_BOSS := 2
const F_BREACH := 4
const F_EXILE := 8
const F_GOBLIN := 16
const F_EVENT := 32       # counts toward an event quota (cursed chest, ritual, strongbox, delirium)
const F_ALLY := 64        # ethereal echo fighting for the player
const F_RIFTG := 128      # rift guardian
const F_HERALD := 256
# threat roles (World, "threats in the last third"): one role per foe, never on a boss
const F_WARDEN := 512     # an elite brute that wards the foes around it (ward_t)
const F_MORTAR := 1024    # a spitter that lobs telegraphed three-shell volleys instead of single shots
const F_HUNTER := 2048    # a runner of a Hunter pack: it runs to its waypoint (dir) first (ai_s 0), then homes (ai_s 1)
const F_FIREBRAND := 4096 # a charger whose charge leaves a burning line
const F_STAGGER := 8192   # an elite or champion under World.STAGGER_FRAC of its life: the hero walking into it executes it
const F_STRAY := 16384    # outside the view (plus a margin) at the last straggler sweep
const F_SHROUD := 32768   # 0.13: standing in a row's rift tear at the screen's edge until the row lifts (World.lift_foe)
## No target for anything the hero does (aim, areas, projectiles, chains, contagion, executions, novas, ults, statuses,
## pushes) and no contact: an ally, or a foe still shrouded. Ally behaviour (its steering, its drawing) tests F_ALLY alone.
const NO_TARGET := F_ALLY | F_SHROUD

## The flag byte the foe shaders read (INSTANCE_CUSTOM.w, 0..255): the low seven flags as they are, bit 7 (128) set for a
## shrouded foe. F_RIFTG, which is bit 7 in the sim, never reaches it: the shader does not draw the guardian by flag.
static func shader_flags(f: int) -> int:
	return (f & 0x7f) | (128 if (f & F_SHROUD) != 0 else 0)

var n := 0
var pos := PackedVector2Array()
var prev := PackedVector2Array()      # position at the start of the latest tick (World._snapshot), for drawing between ticks
var kb := PackedVector2Array()        # knockback velocity, decays
var sep := PackedVector2Array()       # separation push (CPU or GPU result)
var dir := PackedVector2Array()       # charge direction / AI scratch
var hp := PackedFloat32Array()
var mhp := PackedFloat32Array()
var shield := PackedFloat32Array()
var spd := PackedFloat32Array()
var rad := PackedFloat32Array()
var dmg := PackedFloat32Array()
var xp := PackedFloat32Array()
var flash := PackedFloat32Array()
var ai_t := PackedFloat32Array()
var ai_s := PackedInt32Array()
var kind := PackedInt32Array()
var flags := PackedInt32Array()
var affix := PackedInt32Array()
var uid := PackedInt32Array()
var tag := PackedInt32Array()         # owning event id (quota bookkeeping)
var hit_t := PackedFloat32Array()     # last blade hit time
var born := PackedFloat32Array()      # animation feed: sim time it spawned
var atk_t := PackedFloat32Array()     # ... it last attacked (contact or shot)
var hit_at := PackedFloat32Array()
var arc_t := PackedFloat32Array()     # arcane elites: seconds to their next orb    # ... it last flinched (at most every 0.7 s)
var clock := 0.0                      # World.t, set each step
# statuses: one stack count and one timer per DoT element, timers for the rest
var burn := PackedFloat32Array()
var burn_t := PackedFloat32Array()   # seconds of burning left: the fire status and the Emberwitch's Burn both run on it
# the Emberwitch's contagion (Contagion): Burn stacks 0..MAX_BURN_STACKS that ramp, spread and conflagrate
var burn_stacks := PackedInt32Array()
var burn_dps := PackedFloat32Array()      # one stack's damage per second (from the spell that lit it)
var burn_spread_cd := PackedFloat32Array() # seconds until this foe can pass its fire on again
var burn_gen := PackedInt32Array()        # spreads between it and the fire that lit it (0 direct .. MAX_GEN)
var pois := PackedFloat32Array()
var pois_t := PackedFloat32Array()
var bleed := PackedFloat32Array()
var bleed_t := PackedFloat32Array()
var chill_t := PackedFloat32Array()
var shock_t := PackedFloat32Array()
var freeze_t := PackedFloat32Array()
var cond_t := PackedFloat32Array()    # superconduct (+30% damage taken)
var react_cd := PackedFloat32Array()
var ee_t := PackedFloat32Array()      # elemental equilibrium window
var ee_el := PackedInt32Array()
var dot_acc := PackedFloat32Array()
var ward_t := PackedFloat32Array()    # seconds left of a Warden's ward: damage taken x WARD_TAKEN while > 0
var off := PackedVector2Array()       # a shrouded foe's landing offset from the hero (step_move keeps it there)
var rush_t := PackedFloat32Array()    # seconds left of the charge a lift starts (step_move: straight at the hero)
var rush_k := 1.5                     # that charge's speed, x the foe's own (World.charge_k(), handed over each step)
## A warded foe takes this share of every hit and damage-over-time tick. Bosses and Wardens are never warded.
const WARD_TAKEN := 0.3
## The boss flags (R39): never warded, staggered or executed, never moved by the straggler sweep, never given a role.
const BOSSES := F_BOSS | F_HERALD | F_RIFTG | F_EXILE | F_GOBLIN
const WARD_IMMUNE := BOSSES | F_ALLY | F_WARDEN

var _uid_next := 1
var uid_index: Dictionary = {}        # uid -> index (kept current across swaps)

func _init() -> void:
	for a in ["pos", "prev", "kb", "sep", "dir", "off"]:
		var v: PackedVector2Array = get(a)
		v.resize(CAP)
		set(a, v)
	for a in ["hp", "mhp", "shield", "spd", "rad", "dmg", "xp", "flash", "ai_t", "hit_t", "burn", "burn_t", "pois", "pois_t", "bleed", "bleed_t",
			"chill_t", "shock_t", "freeze_t", "cond_t", "react_cd", "ee_t", "dot_acc", "born", "atk_t", "hit_at", "arc_t", "burn_dps", "burn_spread_cd", "ward_t",
			"rush_t"]:
		var f: PackedFloat32Array = get(a)
		f.resize(CAP)
		set(a, f)
	for a in ["ai_s", "kind", "flags", "affix", "uid", "tag", "ee_el", "burn_stacks", "burn_gen"]:
		var p: PackedInt32Array = get(a)
		p.resize(CAP)
		set(a, p)

func clear() -> void:
	n = 0
	uid_index.clear()

func full() -> bool:
	return n >= CAP

func add(k: int, p: Vector2, h: float, s: float, r: float, d: float, x: float, fl: int, af: int) -> int:
	if n >= CAP:
		return -1
	var i := n
	n += 1
	pos[i] = p; prev[i] = p; kb[i] = Vector2.ZERO; sep[i] = Vector2.ZERO; dir[i] = Vector2.ZERO
	hp[i] = h; mhp[i] = h; shield[i] = h * 0.6 if (af & Content.Aff.SHIELDED) else 0.0
	spd[i] = s; rad[i] = r; dmg[i] = d; xp[i] = x; flash[i] = 0.0
	ai_t[i] = randf_range(1.0, 2.5); ai_s[i] = 0; kind[i] = k; flags[i] = fl; affix[i] = af; tag[i] = 0; hit_t[i] = -9.0
	burn[i] = 0.0; burn_t[i] = 0.0; pois[i] = 0.0; pois_t[i] = 0.0; bleed[i] = 0.0; bleed_t[i] = 0.0
	burn_stacks[i] = 0; burn_dps[i] = 0.0; burn_spread_cd[i] = 0.0; burn_gen[i] = 0
	chill_t[i] = 0.0; shock_t[i] = 0.0; freeze_t[i] = 0.0; cond_t[i] = 0.0; react_cd[i] = 0.0; ee_t[i] = 0.0; ee_el[i] = -1; dot_acc[i] = 0.0
	born[i] = clock; atk_t[i] = -9.0; hit_at[i] = -9.0; ward_t[i] = 0.0; off[i] = Vector2.ZERO; rush_t[i] = 0.0
	arc_t[i] = 0.5 + fmod(float(_uid_next) * 0.37, 3.5)          # staggered, so arcane packs do not volley in unison
	uid[i] = _uid_next
	uid_index[_uid_next] = i
	_uid_next += 1
	return i

func remove(i: int) -> void:
	var l := n - 1
	uid_index.erase(uid[i])
	if i != l:
		pos[i] = pos[l]; prev[i] = prev[l]; kb[i] = kb[l]; sep[i] = sep[l]; dir[i] = dir[l]
		hp[i] = hp[l]; mhp[i] = mhp[l]; shield[i] = shield[l]; spd[i] = spd[l]; rad[i] = rad[l]; dmg[i] = dmg[l]; xp[i] = xp[l]
		flash[i] = flash[l]; ai_t[i] = ai_t[l]; ai_s[i] = ai_s[l]; kind[i] = kind[l]; flags[i] = flags[l]; affix[i] = affix[l]
		uid[i] = uid[l]; tag[i] = tag[l]; hit_t[i] = hit_t[l]
		burn[i] = burn[l]; burn_t[i] = burn_t[l]; pois[i] = pois[l]; pois_t[i] = pois_t[l]; bleed[i] = bleed[l]; bleed_t[i] = bleed_t[l]
		burn_stacks[i] = burn_stacks[l]; burn_dps[i] = burn_dps[l]; burn_spread_cd[i] = burn_spread_cd[l]; burn_gen[i] = burn_gen[l]
		chill_t[i] = chill_t[l]; shock_t[i] = shock_t[l]; freeze_t[i] = freeze_t[l]; cond_t[i] = cond_t[l]; react_cd[i] = react_cd[l]
		ee_t[i] = ee_t[l]; ee_el[i] = ee_el[l]; dot_acc[i] = dot_acc[l]
		born[i] = born[l]; atk_t[i] = atk_t[l]; hit_at[i] = hit_at[l]; arc_t[i] = arc_t[l]; ward_t[i] = ward_t[l]
		off[i] = off[l]; rush_t[i] = rush_t[l]
		uid_index[uid[i]] = i
	n = l

func index_of(u: int) -> int:
	return uid_index.get(u, -1)

# ---------------------------------------------------------------- per-foe writes (called from World)
func set_pos(i: int, p: Vector2) -> void: pos[i] = p
func push(i: int, v: Vector2) -> void: kb[i] += v
func set_flash(i: int, v: float) -> void: flash[i] = v
func set_ai(i: int, s: int, t: float) -> void:
	ai_s[i] = s
	ai_t[i] = t
func set_dir(i: int, d: Vector2) -> void: dir[i] = d
## Arcane elites: true when this one's orb timer has come round (a countdown, staggered per foe).
func arcane_due(i: int, dt: float) -> bool:
	arc_t[i] -= dt
	if arc_t[i] > 0.0: return false
	arc_t[i] += 3.5
	return true
func set_tag(i: int, t: int) -> void: tag[i] = t
func set_hit_t(i: int, t: float) -> void: hit_t[i] = t
func set_freeze(i: int, t: float) -> void: freeze_t[i] = maxf(freeze_t[i], t)
func set_cond(i: int, t: float) -> void: cond_t[i] = maxf(cond_t[i], t)
func set_react_cd(i: int, t: float) -> void: react_cd[i] = t
func set_ee(i: int, el: int, t: float) -> void:
	ee_el[i] = el
	ee_t[i] = t
func heal(i: int, amt: float) -> void: hp[i] = minf(mhp[i], hp[i] + amt)
func scale_hp(i: int, m: float) -> void:
	hp[i] *= m
	mhp[i] *= m
func set_speed(i: int, s: float) -> void: spd[i] = s
func set_flags(i: int, f: int) -> void: flags[i] = f
func set_ward(i: int, t: float) -> void: ward_t[i] = maxf(ward_t[i], t)
func set_hp(i: int, v: float) -> void: hp[i] = v
## The shroud (0.13): foe i stands at offset `o` from the hero (step_move), no target and inactive, until its row lifts.
func shroud(i: int, o: Vector2) -> void:
	flags[i] |= F_SHROUD
	off[i] = o
## The lift: the shroud clears and foe i charges the hero for `rush` seconds (0: it takes its kind's AI at once).
func lift(i: int, rush: float) -> void:
	flags[i] &= ~F_SHROUD
	rush_t[i] = rush
## The share of damage foe i takes now: WARD_TAKEN while warded, else 1 (never reduced on a boss or a Warden).
func ward_mul(i: int) -> float:
	return WARD_TAKEN if ward_t[i] > 0.0 and (flags[i] & WARD_IMMUNE) == 0 else 1.0

## Raw damage after the shield; returns the amount the shield absorbed.
func take(i: int, amt: float) -> float:
	var ab := 0.0
	if shield[i] > 0.0:
		ab = minf(shield[i], amt)
		shield[i] -= ab
		amt -= ab
	hp[i] -= amt
	flash[i] = 0.1
	if clock - hit_at[i] > 0.7: hit_at[i] = clock
	return ab

## Damage over time from the Emberwitch's Burn: like take(), shield first, but no hit flash and no flinch.
## Ticking four times a second on every burning foe, those would pulse a whole blaze white (the ember crust
## shows the burning instead).
func take_dot(i: int, amt: float) -> void:
	if shield[i] > 0.0:
		var ab := minf(shield[i], amt)
		shield[i] -= ab
		amt -= ab
	hp[i] -= amt

## Elemental statuses. Returns true when the status was newly applied (used for reactions).
func apply_status(i: int, el: int, stacks: float, dur: float) -> void:
	match el:
		Content.El.FIRE:
			burn[i] = minf(30.0, burn[i] + stacks); burn_t[i] = maxf(burn_t[i], dur)
		Content.El.CHAOS:
			pois[i] = minf(30.0, pois[i] + stacks); pois_t[i] = maxf(pois_t[i], dur * 1.8)
		Content.El.PHYS:
			bleed[i] = minf(30.0, bleed[i] + stacks); bleed_t[i] = maxf(bleed_t[i], dur * 1.25)
		Content.El.COLD:
			chill_t[i] = maxf(chill_t[i], dur * 0.7)
		Content.El.LIGHT:
			shock_t[i] = maxf(shock_t[i], dur)

## Contagion Burn: `stacks` (0..5), one stack's damage per second, the generation, and BURN_TIME more seconds
## of burning (never fewer than it had).
func set_burn(i: int, stacks: int, dps: float, gen: int, dur: float) -> void:
	burn_stacks[i] = stacks
	burn_dps[i] = dps
	burn_gen[i] = gen
	burn_t[i] = maxf(burn_t[i], dur)
func set_spread_cd(i: int, t: float) -> void: burn_spread_cd[i] = t

## Contagion, stage 3: the foes ready to pass their fire on this tick (2+ stacks, cooldown up, generation
## under max_gen, alive and hostile), written into `out`; each one's cooldown restarts at `cd`. Here, not in
## Contagion: the loop reads and writes this object's own arrays in place.
func spread_sources(out: PackedInt32Array, max_gen: int, cd: float) -> int:
	var c := 0
	for i in n:
		if burn_stacks[i] < 2 or burn_spread_cd[i] > 0.0 or burn_gen[i] >= max_gen or hp[i] <= 0.0 or (flags[i] & NO_TARGET) != 0: continue
		burn_spread_cd[i] = cd
		out[c] = i
		c += 1
	return c

## Contagion, stage 2: every burning foe takes stacks x dps x (1 + ramp x (stacks - 1)) x tick x scale.
## Returns how many burn; hurt[] collects [index, damage] pairs (for the numbers on screen).
func burn_ramp(ramp: float, tick: float, scale: float, hurt: PackedFloat32Array) -> int:
	var c := 0
	hurt.clear()
	for i in n:
		var s := burn_stacks[i]
		if s <= 0 or hp[i] <= 0.0: continue
		c += 1
		var d := burn_dps[i] * s * (1.0 + ramp * (s - 1)) * tick * scale * ward_mul(i)
		take_dot(i, d)
		hurt.append(i)
		hurt.append(d)
	return c

func has_status(i: int, el: int) -> bool:
	match el:
		Content.El.FIRE: return burn[i] > 0.0 or burn_stacks[i] > 0
		Content.El.CHAOS: return pois[i] > 0.0
		Content.El.PHYS: return bleed[i] > 0.0
		Content.El.COLD: return chill_t[i] > 0.0
		Content.El.LIGHT: return shock_t[i] > 0.0
	return false

func consume_status(i: int, el: int, frac: float = 1.0) -> void:
	match el:
		Content.El.FIRE:
			burn[i] *= (1.0 - frac)
			burn_stacks[i] = int(floor(burn_stacks[i] * (1.0 - frac)))
		Content.El.CHAOS: pois[i] *= (1.0 - frac)
		Content.El.PHYS: bleed[i] *= (1.0 - frac)
		Content.El.COLD: chill_t[i] *= (1.0 - frac)
		Content.El.LIGHT: shock_t[i] *= (1.0 - frac)

## Damage-over-time per second currently ticking on foe i (before player scaling).
func dot_dps(i: int) -> float:
	return burn[i] * 2.4 + pois[i] * 1.4 + bleed[i] * 1.1

## Advance timers and DoTs. Returns nothing; dot damage is accumulated in dot_acc and paid out by
## World every 0.5s so damage numbers stay readable.
func tick_timers(dt: float) -> void:
	for i in n:
		if flash[i] > 0.0: flash[i] -= dt
		if react_cd[i] > 0.0: react_cd[i] -= dt
		if chill_t[i] > 0.0: chill_t[i] -= dt
		if shock_t[i] > 0.0: shock_t[i] -= dt
		if freeze_t[i] > 0.0: freeze_t[i] -= dt
		if cond_t[i] > 0.0: cond_t[i] -= dt
		if ee_t[i] > 0.0: ee_t[i] -= dt
		if ward_t[i] > 0.0: ward_t[i] -= dt
		if burn[i] > 0.0 or burn_stacks[i] > 0:
			burn_t[i] -= dt
			if burn_t[i] <= 0.0:
				burn[i] = 0.0
				burn_stacks[i] = 0; burn_dps[i] = 0.0; burn_gen[i] = 0
		if burn_spread_cd[i] > 0.0: burn_spread_cd[i] -= dt
		if pois[i] > 0.0:
			pois_t[i] -= dt
			if pois_t[i] <= 0.0: pois[i] = 0.0
		if bleed[i] > 0.0:
			bleed_t[i] -= dt
			if bleed_t[i] <= 0.0: bleed[i] = 0.0

## Movement toward `target`, plus separation and decaying knockback. AI states for spitters and
## chargers live in ai_s/ai_t. Returns nothing; shots requested by spitters are written into
## `shots_out` as [pos, dir, dmg] triples (flat Array) for World to spawn.
## 0.13: a shrouded foe stands at target + off (no move, separation, AI or shot). A lifted one with rush_t left runs
## straight at target at spd x rush_k, without separation, until rush_t runs out or it touches the hero (rad +
## World.HERO_R), then takes its kind's AI; a Mortar's volley clock runs through it (its first volley counts from the lift).
func step_move(dt: float, target: Vector2, shots_out: Array, slow_mul: float, terr: Terrain = null) -> void:
	var decay := maxf(0.0, 1.0 - 8.0 * dt)
	for i in n:
		var fl := flags[i]
		if (fl & F_SHROUD) != 0:
			pos[i] = target + off[i]
			continue
		var p := pos[i]
		var to := target - p
		var d := to.length()
		var m := to / d if d > 0.001 else Vector2.ZERO
		var s := spd[i] * slow_mul
		var v := m * s
		var k := kind[i]
		var rushing := false
		if rush_t[i] > 0.0:
			if d <= rad[i] + World.HERO_R:
				rush_t[i] = 0.0
			else:
				rushing = true
				rush_t[i] = maxf(0.0, rush_t[i] - dt)
		if freeze_t[i] > 0.0:
			v = Vector2.ZERO
		else:
			if chill_t[i] > 0.0:
				s *= 0.65
				v *= 0.65
			if rushing:
				v = m * s * rush_k
				if (fl & F_MORTAR) != 0: ai_t[i] -= dt
			elif (flags[i] & F_GOBLIN) != 0:
				# flee: away from the player with a sideways weave
				var side := Vector2(-m.y, m.x) * sin(ai_t[i] * 2.3 + float(uid[i]))
				v = (-m + side * 0.8).normalized() * s
				ai_t[i] += dt
			elif (flags[i] & F_ALLY) != 0:
				v = dir[i] * s        # allies steer via World
			elif (flags[i] & F_HUNTER) != 0 and ai_s[i] == 0:
				# a Hunter runs to its waypoint (dir) across the hero's path, then homes like any runner (ai_s 1)
				var tw := dir[i] - p
				ai_t[i] -= dt
				if tw.length_squared() < 900.0 or ai_t[i] <= 0.0: ai_s[i] = 1
				else: v = tw.normalized() * s
			elif k == Content.E.SPITTER:
				var pref := 1.0 if d > 250.0 else (-1.0 if d < 180.0 else 0.0)
				var sgn := 1.0 if (uid[i] & 1) == 0 else -1.0
				v = m * s * pref + Vector2(-m.y, m.x) * s * 0.6 * sgn
				ai_t[i] -= dt
				if ai_t[i] <= 0.0 and d < 430.0 and (flags[i] & F_MORTAR) == 0:     # a Mortar's volleys are World's (ai_t its timer)
					ai_t[i] = randf_range(2.2, 2.8)
					shots_out.append(p)
					shots_out.append(m)
					shots_out.append(dmg[i])
					atk_t[i] = clock
			elif k == Content.E.CHARGER:
				ai_t[i] -= dt
				if ai_s[i] == 0:
					if d < 320.0 and ai_t[i] <= 0.0:
						ai_s[i] = 1; ai_t[i] = 0.7; dir[i] = m
				elif ai_s[i] == 1:
					v = Vector2.ZERO
					if ai_t[i] <= 0.0:
						ai_s[i] = 2; ai_t[i] = 0.5
				else:
					v = dir[i] * 380.0 * slow_mul
					if ai_t[i] <= 0.0:
						ai_s[i] = 0; ai_t[i] = randf_range(2.0, 3.5)
			if not rushing and (flags[i] & (F_BOSS | F_HERALD)) == 0:
				v += sep[i]
		var np := p + (v + kb[i]) * dt
		if terr != null and (flags[i] & (F_BOSS | F_HERALD | F_RIFTG)) == 0:
			# terrain: shallows slow, cliffs and deep water stop, solid props push out (the foe slides round
			# them); a blocked foe sidesteps along the edge
			var q := terr.foe_move(p, np, rad[i])
			if q == p and np != p:
				var side := Vector2(-v.y, v.x) * (1.0 if (uid[i] & 1) == 0 else -1.0)
				q = terr.move(p, p + side * dt, rad[i])
				kb[i] = Vector2.ZERO
			np = q
		pos[i] = np
		kb[i] *= decay

## CPU separation (fallback for devices without compute): each foe is pushed out of overlapping
## neighbours.
## Staggered: only foes with i % 2 == parity are solved each frame; the others keep last frame's
## push. Separation is a soft force, so 30 Hz is visually identical and halves the cost.
## Foes outside `vis_r` of `center` are not solved at all (cycle 3): nobody sees them overlap.
## 0.10.4: its own finer grid (SEP_CELL, rebuilt here each call) instead of the world's 64-unit one. A foe's
## neighbours are found in about half the area, so far fewer candidates are tested in a packed crowd; the
## grid walk is inlined and each candidate gets one distance test. `grid` is no longer read (kept for callers).
const SEP_CELL := 32.0
const SEP_INV := 1.0 / SEP_CELL
const SEP_TABLE := 4096
const SEP_SMALL_R := 18.0                 # the largest swarm foe (Shardhulk); bigger bodies (bosses) push in their own pass
# R60: the small foes are copied into bucket order once a call (each bucket's foes side by side, in the order its list
# held them), so a candidate costs three reads; a bucket that two cells of one foe's window share is walked once (a
# stamp per bucket, where 0.10.4 stamped every candidate). The candidates, and the order their pushes add up in, are
# the bucket walk's, so the result is bit-identical; big bodies stay out of the copy (they only ever push in their pass).
## 0.13: a shrouded foe stands apart (its row was placed without overlaps): it is neither solved nor anyone's neighbour.
func cpu_separation(_grid: SpatialGrid = null, parity: int = -1, center: Vector2 = Vector2.ZERO, vis_r: float = INF) -> void:
	var P := pos
	var R := rad
	var F := flags
	var head := PackedInt32Array()
	head.resize(SEP_TABLE)
	head.fill(-1)
	var nxt := PackedInt32Array()
	nxt.resize(n)
	var used := PackedInt32Array()                # the buckets holding a small foe, in first-use order
	var big := PackedInt32Array()
	for i in n:
		if (F[i] & F_SHROUD) != 0: continue
		if R[i] > SEP_SMALL_R:
			big.append(i)
			continue
		var p0 := P[i]
		var b := ((floori(p0.x * SEP_INV) * 73856093) ^ (floori(p0.y * SEP_INV) * 19349663)) & (SEP_TABLE - 1)
		if head[b] < 0: used.append(b)
		nxt[i] = head[b]
		head[b] = i
	var SP := PackedVector2Array()
	var SR := PackedFloat32Array()
	var SI := PackedInt32Array()
	SP.resize(n)
	SR.resize(n)
	SI.resize(n)
	var B0 := PackedInt32Array()
	var B1 := PackedInt32Array()
	B0.resize(SEP_TABLE)
	B1.resize(SEP_TABLE)
	var k := 0
	for b in used:
		B0[b] = k
		var j := head[b]
		while j >= 0:
			SP[k] = P[j]
			SR[k] = R[j]
			SI[k] = j
			k += 1
			j = nxt[j]
		B1[b] = k
	var BQ := PackedInt32Array()
	BQ.resize(SEP_TABLE)
	var q := 0
	var start := 0 if parity < 0 else parity
	var stride := 1 if parity < 0 else 2
	var vr2 := vis_r * vis_r
	var out := sep
	for i in range(start, n, stride):
		var p := P[i]
		if p.distance_squared_to(center) > vr2 or (F[i] & F_SHROUD) != 0:
			out[i] = Vector2.ZERO
			continue
		var r := R[i]
		var reach := r + SEP_SMALL_R              # every small neighbour that can overlap is within this
		var x0 := floori((p.x - reach) * SEP_INV)
		var x1 := floori((p.x + reach) * SEP_INV)
		var y0 := floori((p.y - reach) * SEP_INV)
		var y1 := floori((p.y + reach) * SEP_INV)
		q += 1
		var push_v := Vector2.ZERO
		for cx in range(x0, x1 + 1):
			for cy in range(y0, y1 + 1):
				var b := ((cx * 73856093) ^ (cy * 19349663)) & (SEP_TABLE - 1)
				if head[b] < 0 or BQ[b] == q: continue
				BQ[b] = q
				for kk in range(B0[b], B1[b]):
					var pj := SP[kk]
					var dd := p.distance_squared_to(pj)      # the built-in first: most candidates stop here
					var rr := r + SR[kk]
					if dd < rr * rr and dd > 0.0001:          # (j == i has dd == 0)
						var dl := sqrt(dd)
						push_v += (p - pj) / dl * (rr - dl)
		out[i] = push_v * 6.0
	# a big body pushes the solved foes it overlaps: their cell range above only reached small neighbours
	for bb in big:
		var pb := P[bb]
		var rb := R[bb]
		var reach := rb + SEP_SMALL_R
		var x0 := floori((pb.x - reach) * SEP_INV)
		var x1 := floori((pb.x + reach) * SEP_INV)
		var y0 := floori((pb.y - reach) * SEP_INV)
		var y1 := floori((pb.y + reach) * SEP_INV)
		q += 1
		for cx in range(x0, x1 + 1):
			for cy in range(y0, y1 + 1):
				var b := ((cx * 73856093) ^ (cy * 19349663)) & (SEP_TABLE - 1)
				if head[b] < 0 or BQ[b] == q: continue
				BQ[b] = q
				for kk in range(B0[b], B1[b]):
					var j := SI[kk]
					var pj := SP[kk]
					if j % stride == start and pj.distance_squared_to(center) <= vr2:
						var dd := pj.distance_squared_to(pb)
						var rr := SR[kk] + rb
						if dd < rr * rr and dd > 0.0001:
							var dl := sqrt(dd)
							out[j] += (pj - pb) / dl * (rr - dl) * 6.0
	sep = out

## GPU separation result, mapped by uid (the swarm may have been reordered since dispatch).
func apply_sep(out: PackedFloat32Array, uids: PackedInt32Array, count: int) -> void:
	for i in n:
		sep[i] = Vector2.ZERO
	for k in count:
		var i: int = uid_index.get(uids[k], -1)
		if i >= 0:
			sep[i] = Vector2(out[k * 2], out[k * 2 + 1])
