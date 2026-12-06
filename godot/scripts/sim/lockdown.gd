class_name Lockdown
extends RefCounted
## A Lockdown (spec C): twice an act between the second Rift Champion and the boss (World.lockdown_times(): Act I once,
## at 6:30), campaign (the Daily Rift too) and atlas only, the rift seals a ring around the hero, drawn as shard crystals
## (WorldView3D) over a harmless ring telegraph tagged TAG. Inside it come three waves: a pack, a pack with a Warden
## (World.make_warden, R7), a pack with a mini-champion (an elite brute, life x MINI_HP). The next wave comes when the last
## one's foes (tagged FOE_TAG in Swarm.tag) are dead. Crossing the ring puts the hero back inside on walkable ground and
## stings. Clearing the third wave breaks the seal: a chest (one item, RARE, or in Acts III-V LEGENDARY one time in four),
## every flask full and a short calm (CALM s more with the normal spawner off, R14). After TIME s of sim time the seal
## fades anyway and the chest is lost: never a death trap. While one runs, and through its calm, World.spawner_paused()
## holds the normal spawner, Hunter packs and new seals (R32); the act boss comes on time regardless and ends both (R35).
## When one is due see _schedule (R33, R36, R38).
## World owns one, steps it each tick after the hero moves, and stops it in end_run.

const TIME := 75.0                  # seconds until the seal fades (sim time only: it is stepped by World._step)
const CALM := 6.0                   # the spawner stays off this long after a cleared Lockdown (R14); none after a timeout
const R_MIN := 260.0
const R_K := 0.8                    # r = R_K x the visible polygon's short half extent, at least R_MIN
const HOLD_IN := 10.0               # a hero past r - HOLD_IN is put back there, toward the centre
const SPAWN_IN := 30.0              # waves arrive on a circle at r - SPAWN_IN
const STING := 0.04                 # of max life, unscaled, at most once a STING_GAP s, never during a dodge roll
const STING_GAP := 0.5
const STING_SRC := "the Lockdown's seal"
## Each wave's pack; wave 2 adds a Warden, wave 3 a mini-champion. Task 8: three times Task 5's 18/22/26 (the bot cleared each
## in about 5 s, so the sealed arena was the emptiest stretch of the act's last third), and the mini-champion at x2 instead of x6
## (with x6 it had up to 65k life in Act V, about two thirds of the Tyrant: wave 3 was one foe chewed for 15-60 s, and 13 of 24
## Act V Lockdowns timed out with nothing else on screen).
const WAVES := [54, 66, 78]
const MINI_HP := 2.0
const LEGENDARY_CHANCE := 0.25      # Acts III-V: the chest's item is LEGENDARY this often, else RARE
const POSTPONE := 10.0              # due while a champion lives, a seal closes, or the Whisperer or a Rift Gate is open
const LATEST := Content.STAGE_TIME - TIME     # R35: the last start time, so a timeout ends before the boss comes
const LATE := 0.25                  # a start this far past LATEST waited behind another Lockdown: dropped
const OPEN_MIN := 60.0              # R38: a Rift Gate or the Whisperer brought inside stands at least this far from the hero
const TAG := "lockdown"             # the ring telegraph's tag
const FOE_TAG := -1                 # Swarm.tag of a wave's foes (Director's event uids count up from 1001)
const RING_ARM := 0.6
const RING_BAND := 14.0

var active := false
var center := Vector2.ZERO
var r := 0.0
var wave := 0                       # 1-3 while active
var left := 0.0                     # seconds until it breaks
var calm := 0.0                     # seconds of the post-clear calm left
var cleared := 0                    # this run: Lockdowns broken ...
var started := 0                    # ... started, timed out, dropped (R36), deaths inside one, ring stings landed
var timed_out := 0
var dropped := 0
var moved := 0                      # R38: Rift Gates and Whisperers brought inside a ring started at LATEST
var died := 0
var stings := 0
var _uids: Array[int] = []          # the current wave's foes still alive
var _sting_t := 0.0
var _next := 0                      # index into World.lockdown_times() of the next one
var _due := -1.0                    # when it is due (a postponement moves it); < 0: not read yet

## The ring's radius for a visible polygon (relative to the hero): R_K x its bounding box's short half extent, at least R_MIN.
static func ring_r(poly: PackedVector2Array) -> float:
	if poly.is_empty(): return R_MIN
	var lo := poly[0]
	var hi := poly[0]
	for q in poly:
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	return maxf(R_MIN, R_K * minf(hi.x - lo.x, hi.y - lo.y) * 0.5)

## Is p inside the ring (shrunk by pad)?
func inside(p: Vector2, pad: float = 0.0) -> bool:
	return p.distance_to(center) <= r - pad

## World.spawner_paused() reads this: a Lockdown running, or its calm.
func paused() -> bool:
	return active or calm > 0.0

## Seals a ring on the hero now and sends the first wave. False in a rift or the pinnacle, once the boss is up, after the
## run ended, or while one is already running.
func start(w: World) -> bool:
	if active or w.over or w.boss_spawned or (w.mode != "campaign" and w.mode != "atlas"):
		return false
	active = true
	center = w.pp if w.terrain == null or w.terrain.passable(w.pp) else w.terrain.nearest_passable(w.pp)
	r = ring_r(w.view_poly)
	wave = 0
	left = TIME
	calm = 0.0
	_sting_t = 0.0
	_uids.clear()
	started += 1
	var z := w.add_tele(1, center, r, RING_ARM, TIME + 1.0, 0.0, false, false, -1, Color(Content.WARN, 0.55), TAG)
	z.r2 = r - RING_BAND
	w.banner.emit("Lockdown", "The rift seals you in. Break three waves.", Content.WARN)
	Sfx.play("tele_boss")
	_next_wave(w)
	return true

## Each tick, after the hero moves: the schedule while idle; while active the timer, the ring's hold on the hero and the waves.
func step(w: World, dt: float) -> void:
	if w.boss_spawned:                                   # R35: the boss ends a running Lockdown (no chest) and its calm;
		calm = 0.0                                       # R36: and drops any still to come
		if active:                                       # a timeout, but quietly: the boss's nameplate keeps the banner
			timed_out += 1
			stop(w, false)
		if _next >= 0:
			dropped += maxi(0, w.lockdown_times().size() - _next)
			_next = -1
		return
	if not active:
		calm = maxf(0.0, calm - dt)
		_schedule(w)
		return
	left -= dt
	_sting_t = maxf(0.0, _sting_t - dt)
	_hold(w)
	_prune(w)
	if _uids.is_empty() and wave >= WAVES.size():
		stop(w, true)
	elif left <= 0.0:
		_time_out(w)
	elif _uids.is_empty():
		_next_wave(w)

## Ends it: the wave's foes lose their tag (a timeout leaves them as ordinary foes), the ring telegraph goes. won: the seal
## broke: the chest at the centre, every flask full, the banner and the calm.
func stop(w: World, won: bool) -> void:
	if not active:
		return
	active = false
	for u in _uids:
		var i := w.sw.index_of(u)
		if i >= 0 and i < w.sw.n and w.sw.tag[i] == FOE_TAG: w.sw.set_tag(i, 0)
	_uids.clear()
	var k := w.teles.size() - 1
	while k >= 0:
		if w.teles[k].tag == TAG: w.teles.remove_at(k)
		k -= 1
	if not won:
		return
	cleared += 1
	calm = CALM
	w.drop_item(center, chest_rarity(w))
	for fl in w.flasks: fl.c = fl.max
	w.banner.emit("Lockdown broken", "A chest, and your flasks are full.", Color("ffd84a"))
	Sfx.play("pylon")

## World.end_run inside a Lockdown (death, win or leaving the run): stopped, nothing left behind. died: a death inside it.
func abort(w: World, died_in: bool) -> void:
	if not active:
		return
	if died_in: died += 1
	stop(w, false)
	calm = 0.0

## The chest's rarity: RARE in Acts I-II; in Acts III-V LEGENDARY one time in four, else RARE.
func chest_rarity(w: World) -> int:
	if w.stage >= 2 and w.rng.randf() < LEGENDARY_CHANCE: return Content.Rarity.LEGENDARY
	return Content.Rarity.RARE

func _time_out(w: World) -> void:
	timed_out += 1
	stop(w, false)
	w.banner.emit("The seal fades", "The chest is lost.", Color("a7a0b8"))

## When the next one is due (R33, R36, R38): put off POSTPONE s while something holds the stage, but never past LATEST.
## At LATEST it starts whatever holds the stage: a live Rift Champion stays (it is no wave foe), a closing seal is
## cancelled, the Whisperer or a Rift Gate still open outside the ring is brought inside (_bring_in). Only two things drop
## one: it fell due while another ran or calmed, and that took it past LATEST; or the boss is up (step drops the rest).
func _schedule(w: World) -> void:
	var times := w.lockdown_times()
	if _next < 0 or _next >= times.size() or calm > 0.0:
		return
	if _due < 0.0: _due = minf(times[_next], LATEST)
	if w.t < _due:
		return
	var why := _held_by(w)
	if w.t > LATEST + LATE:
		dropped += 1
	elif why != "" and _due < LATEST:
		_due = minf(w.t + POSTPONE, LATEST)
		return
	else:
		_cancel_seals(w)
		if start(w): _bring_in(w)
	_next += 1
	_due = -1.0

## What puts it off (R33): "open" (the Whisperer waiting or a Rift Gate open), else "seal" (a closing seal on the ground),
## else "champion" (a Rift Champion alive), else "".
func _held_by(w: World) -> String:
	if not w.whisper_offer.is_empty(): return "open"
	for o in w.director.objects:
		if o.kind == "whisper" or o.kind == "gate": return "open"
	for z in w.teles:
		if z.tag == World.SEAL_TAG: return "seal"
	for u in w.champ_uids:
		var i := w.sw.index_of(u)
		if i >= 0 and i < w.sw.n and w.sw.hp[i] > 0.0: return "champion"
	return ""

## R36: a seal still closing at LATEST goes, telegraph and all (its bites and slam live in the telegraph).
func _cancel_seals(w: World) -> void:
	var k := w.teles.size() - 1
	while k >= 0:
		if w.teles[k].tag == World.SEAL_TAG: w.teles.remove_at(k)
		k -= 1

## R38: a Rift Gate or the Whisperer outside the ring when one starts at LATEST is moved inside, keeping the life it has
## left: from r - SPAWN_IN on its own bearing, the waves' inward walk to walkable ground (clear of solid props for the
## hero); a walk that ends nearer the hero than OPEN_MIN tries the bearings 30 deg either side, then 60, up to the far side
## (the farthest from the hero if none is). One already inside stays where it is. The view reads each object's position
## every frame (FX3D._event_props re-keys it by position, the decal circles, labels and off-screen arrows follow it).
func _bring_in(w: World) -> void:
	for o in w.director.objects:
		if (o.kind != "gate" and o.kind != "whisper") or inside(o.pos):
			continue
		var a0: float = (o.pos - center).angle()
		var best := center
		for k in 12:
			var a := a0 + PI / 6.0 * floori((k + 1) / 2.0) * (1.0 if k % 2 == 1 else -1.0)
			var p := _inner(w, Vector2.from_angle(a), r - SPAWN_IN, World.HERO_R)
			if p.distance_to(w.pp) > best.distance_to(w.pp): best = p
			if p.distance_to(w.pp) >= OPEN_MIN: break
		o.pos = best
		moved += 1

## The next wave on a circle at r - SPAWN_IN (walkable ground, inside the ring), through the normal supply so the act's
## mix and its roles apply; limited by the swarm's capacity only, never by World.foe_cap() (an empty wave would clear at once).
## A full swarm: the wave waits (step tries again each tick).
func _next_wave(w: World) -> void:
	if w.sw.full():
		return
	wave += 1
	var n: int = WAVES[wave - 1]
	var total := n + (1 if wave >= 2 else 0)
	var a0 := w.rng.randf() * TAU
	for k in total:
		if w.sw.full(): break
		var p := _inner(w, Vector2.from_angle(a0 + TAU * k / total), r - SPAWN_IN, 0.0)
		var i := -1
		if k < n:
			i = w._supply_foe(w._pick_type(), p)
		elif wave == 2:                                  # the Warden: one of the wave's brutes, made one (R7)
			i = w._supply_foe(Content.E.BRUTE, p)
			if i >= 0 and (w.sw.flags[i] & Swarm.F_WARDEN) == 0: w.make_warden(i)
		else:                                            # the mini-champion: spawn_foe's elite path, life x MINI_HP
			i = w.spawn_foe(Content.E.BRUTE, p, 1, 0, MINI_HP)
		if i < 0: continue
		w.sw.set_tag(i, FOE_TAG)
		_uids.append(w.sw.uid[i])
		w._burst(w.sw.pos[i], Content.WARN, 4, 90.0)

## Forgets the wave's foes that died (or lost the tag).
func _prune(w: World) -> void:
	var k := _uids.size() - 1
	while k >= 0:
		var i := w.sw.index_of(_uids[k])
		if i < 0 or i >= w.sw.n or w.sw.hp[i] <= 0.0 or w.sw.tag[i] != FOE_TAG: _uids.remove_at(k)
		k -= 1

## A hero (or a jump's landing) past r - HOLD_IN is put back at r - HOLD_IN toward the centre, on walkable ground, keeping
## no speed outward; that stings (at the hero's own position) unless the hero is rolling.
func _hold(w: World) -> void:
	var lim := r - HOLD_IN
	var pushed := false
	if w.jump_t > 0.0 and w.jump_to.distance_to(center) > lim:
		w.jump_to = _inner(w, w.jump_to - center, lim, World.HERO_R)
		pushed = true
	var v := w.pp - center
	if v.length() > lim:
		w.pp = _inner(w, v, lim, World.HERO_R)
		var out := v.normalized()
		if w.vel.dot(out) > 0.0: w.vel -= out * w.vel.dot(out)
		pushed = true
	if pushed and _sting_t <= 0.0 and w.roll_t <= 0.0 and w.hurt_player(w.max_hp * STING, STING_SRC, false, false):
		_sting_t = STING_GAP
		stings += 1

## The first walkable point (passable, and clear of solid props for a body of radius body_r) from centre + dir x rr back
## toward the centre, half a cell at a time; the centre itself (or the walkable point nearest it) if none.
func _inner(w: World, dir: Vector2, rr: float, body_r: float) -> Vector2:
	var d := dir.normalized()
	if d == Vector2.ZERO: d = Vector2.RIGHT
	var T := w.terrain
	if T == null: return center + d * rr
	var x := rr
	while x > 0.0:
		var p := center + d * x
		if T.passable(p) and (body_r <= 0.0 or T.props_clear(p, body_r)): return p
		x -= Terrain.CELL * 0.5
	return center if T.passable(center) else T.nearest_passable(center)
