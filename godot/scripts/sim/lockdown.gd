class_name Lockdown
extends RefCounted
## A Lockdown (spec C): twice an act between the second Rift Champion and the boss (World.lockdown_times(): Act I once,
## at 6:30), campaign (the Daily Rift too) and atlas only, the rift seals a ring around the hero, drawn as shard crystals
## (WorldView3D) over a harmless ring telegraph tagged TAG. Inside it come three waves: a pack, a pack with a Warden
## (World.make_warden, R7), a pack with a mini-champion (an elite brute, life x MINI_HP, that slams in Acts II-V, and steps out first). 0.13 goal 2: a wave
## streams in from breaches (_next_wave, _stream). The next wave comes when the last one's stream has ended and its foes
## (tagged FOE_TAG in Swarm.tag) are dead. Crossing the ring puts the hero back inside on walkable ground and
## stings. Clearing the third wave breaks the seal: a chest (one item, RARE, or in Acts III-V LEGENDARY one time in four),
## every flask full and a short calm (CALM s more with the normal spawner off, R14). After TIME s of sim time the seal
## fades anyway and the chest is lost: never a death trap. While one runs, and through its calm, World.spawner_paused()
## holds the normal spawner, Hunter packs and new seals (R32), except that in Acts II-V the rate path runs at
## World.LOCK_SUPPLY while a wave runs (World._spawn); the act boss comes on time regardless and ends both (R35).
## When one is due see _schedule (R33, R36, R38).
## World owns one, steps it each tick after the hero moves, and stops it in end_run.

const TIME := 75.0                  # seconds until the seal fades (sim time only: it is stepped by World._step)
const CALM := 6.0                   # the spawner stays off this long after a cleared Lockdown (R14); none after a timeout
const R_MIN := 260.0
const R_K := 0.8                    # r = R_K x the visible polygon's short half extent, at least R_MIN
const HOLD_IN := 10.0               # a hero past r - HOLD_IN is put back there, toward the centre
const SPAWN_IN := 30.0              # the breaches open on a circle at r - SPAWN_IN
const STING := 0.04                 # of max life, unscaled, at most once a STING_GAP s, never during a dodge roll
const STING_GAP := 0.5
const STING_SRC := "the Lockdown's seal"
## Each wave's pack; wave 2 adds a Warden, wave 3 a mini-champion. Task 8: three times Task 5's 18/22/26 (the bot cleared each
## in about 5 s, so the sealed arena was the emptiest stretch of the act's last third), and the mini-champion's life x MINI_HP instead of x6
## (with x6 it had up to 65k life in Act V, about two thirds of the Tyrant: wave 3 was one foe chewed for 15-60 s, and 13 of 24
## Act V Lockdowns timed out with nothing else on screen).
const WAVES := [54, 66, 78]
const MINI_HP := 1.0               # R15 cut it 2.0 -> 1.0 (Task 8's timeouts); Task 8b's R20 re-measures it with the champion first
const LEGENDARY_CHANCE := 0.25      # Acts III-V: the chest's item is LEGENDARY this often, else RARE
const POSTPONE := 10.0              # due while a champion lives, a seal closes, or the Whisperer or a Rift Gate is open
const LATEST := Content.STAGE_TIME - TIME     # R35: the last start time, so a timeout ends before the boss comes
const LATE := 0.25                  # a start this far past LATEST waited behind another Lockdown: dropped
const OPEN_MIN := 60.0              # R38: a Rift Gate or the Whisperer brought inside stands at least this far from the hero
const TAG := "lockdown"             # the ring telegraph's tag
const FOE_TAG := -1                 # Swarm.tag of a wave's foes (Director's event uids count up from 1001)
const RING_ARM := 0.6
const RING_BAND := 14.0
## 0.13 goal 2: a wave opens BREACHES[act] breaches on the ring at r - SPAWN_IN (breach_points), every two at least BREACH_SEP
## degrees apart around the centre, each shown as a rift tear (a fixed World.Tear BREACH_LEN long on the ring's tangent, R9)
## from the wave's start. After WARN_T its foes step out in turn, evenly over STREAM_T, and walk inward; the lanes between the
## breaches stay open. The tears lift at the stream's end and close over World.TEAR_CLOSE.
const BREACHES := [2, 2, 3, 3, 3]   # by act
const BREACH_SEP := 100.0           # degrees
const BREACH_LEN := 80.0            # a breach's tear; its foes step out within half of it of the breach point
const BREACH_IN := 10.0             # R12: a breach stands at least this far inside the open view (most of its tear's strip, 15 a side,
                                    # shows; at 20 a 2340 x 1080 phone's 3D open view left no room on the ring for 3 at BREACH_SEP)
const TURN_STEP := 2.5              # degrees: breach_points turns a set that would hide a breach by multiples of this
const WARN_T := 1.0
const STREAM_T := 10.0
## In Acts II-V wave 3's mini-champion slams every SLAM_GAP s while it lives: a SLAM_R circle shown SLAM_ARM s, hitting as the
## act's brute x SLAM_K. The telegraph carries the brute's base damage x SLAM_K, unscaled: its bite scales it once
## (World.hurt_player), as every telegraph's (R10). Not in Act I, whose Lockdown gains nothing (R11).
const SLAM_R := 110.0
const SLAM_ARM := 1.0
const SLAM_GAP := Vector2(6.0, 8.0)
const SLAM_K := 2.0
const SLAM_TAG := "slam"

var active := false
var center := Vector2.ZERO
var r := 0.0
var wave := 0                       # 1-3 while active
var left := 0.0                     # seconds until it breaks
var calm := 0.0                     # seconds of the post-clear calm left
var cleared := 0                    # this run: Lockdowns broken ...
var started := 0                    # ... started, timed out, dropped (R36), deaths inside one, ring stings landed
var timed_out := 0
var to_w1 := 0                      # of the timeouts: in which wave it came (the boss's end counts too), and in wave 3 how many
var to_w2 := 0                      # found the mini-champion alive (to_mini; Acts I-V alike). Record only: nothing reads these.
var to_w3 := 0
var to_mini := 0
var dropped := 0
var moved := 0                      # R38: Rift Gates and Whisperers brought inside a ring started at LATEST
var died := 0
var stings := 0
var breaches := PackedVector2Array()   # the current wave's breach points (empty between waves and when it ends)
var _uids: Array[int] = []          # the current wave's foes still alive
var _total := 0                     # the current wave's foes, its Warden or mini-champion included; 0: no wave open
var _sent := 0                      # how many of them have stepped out
var _clock := 0.0                   # the stream's clock: seconds since the wave opened, held while a full swarm holds it
var _tears: Array[World.Tear] = []  # the breaches' tears
var _mini_uid := -1                 # wave 3's mini-champion (uid) in every act, for the timeout record only
var _mini := -1                     # wave 3's mini-champion (uid) while it slams
var _slam_t := 0.0                  # seconds to its next slam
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

## A wave's stream runs: from the wave's opening (its warning) until its clock reaches WARN_T + STREAM_T.
func streaming() -> bool:
	return active and _total > 0 and _clock < WARN_T + STREAM_T

## Seals a ring on the hero now and sends the first wave. False in a rift or the pinnacle, once the boss is up, after the
## run ended, or while one is already running.
func start(w: World) -> bool:
	if active or w.over or w.boss_spawned or (w.mode != "campaign" and w.mode != "atlas"):
		return false
	active = true
	if _next == 0 and w.rule(3): w._rule_note(3)      # Torment III: the added Lockdown is the first
	center = w.pp if w.terrain == null or w.terrain.passable(w.pp) else w.terrain.nearest_passable(w.pp)
	r = ring_r(w.view_poly)
	wave = 0
	left = TIME
	calm = 0.0
	_sting_t = 0.0
	_uids.clear()
	_end_stream(w)
	started += 1
	var z := w.add_tele(1, center, r, RING_ARM, TIME + 1.0, 0.0, false, false, -1, Color(Content.WARN, 0.55), TAG)
	z.r2 = r - RING_BAND
	w.banner.emit("Lockdown", "The rift seals you in. Break three waves.", Content.WARN)
	Sfx.play("lockdown")
	_next_wave(w)
	return true

## Each tick, after the hero moves: the schedule while idle; while active the timer, the ring's hold on the hero and the waves.
func step(w: World, dt: float) -> void:
	if w.boss_spawned:                                   # R35: the boss ends a running Lockdown (no chest) and its calm;
		calm = 0.0                                       # R36: and drops any still to come
		if active:                                       # a timeout, but quietly: the boss's nameplate keeps the banner
			timed_out += 1
			_note_timeout(w)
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
	_slam(w, dt)
	_stream(w, dt)
	var done := _uids.is_empty() and not streaming()
	if done and wave >= WAVES.size():
		stop(w, true)
	elif left <= 0.0:
		_time_out(w)
	elif done:
		_next_wave(w)

## Ends it: the wave's foes lose their tag (a timeout leaves them as ordinary foes), the ring telegraph goes, and so does a
## mini-champion's slam still arming (it would bite in the chest's calm). won: the seal broke: the chest at the centre, every
## flask full, the banner and the calm.
func stop(w: World, won: bool) -> void:
	if not active:
		return
	active = false
	for u in _uids:
		var i := w.sw.index_of(u)
		if i >= 0 and i < w.sw.n and w.sw.tag[i] == FOE_TAG: w.sw.set_tag(i, 0)
	_uids.clear()
	_end_stream(w)
	var k := w.teles.size() - 1
	while k >= 0:
		if w.teles[k].tag == TAG or w.teles[k].tag == SLAM_TAG: w.teles.remove_at(k)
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

## Which wave the timeout came in, and whether wave 3's mini-champion was still alive (the record only).
func _note_timeout(w: World) -> void:
	match wave:
		1: to_w1 += 1
		2: to_w2 += 1
		3:
			to_w3 += 1
			var i := w.sw.index_of(_mini_uid) if _mini_uid >= 0 else -1
			if i >= 0 and i < w.sw.n and w.sw.hp[i] > 0.0: to_mini += 1

func _time_out(w: World) -> void:
	timed_out += 1
	_note_timeout(w)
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

## The next wave: its breaches (BREACHES by act), a fixed tear on each (R9: centred on it along the ring's tangent, BREACH_LEN
## long, born now, lifting at the stream's end), and its stream's clock from now. A full swarm: it waits (step tries again).
func _next_wave(w: World) -> void:
	if w.sw.full():
		return
	wave += 1
	_total = WAVES[wave - 1] + (1 if wave >= 2 else 0)
	_sent = 0
	_clock = 0.0
	breaches = breach_points(w, BREACHES[clampi(w.stage, 0, BREACHES.size() - 1)])
	_tears.clear()
	for bp in breaches:
		var u := (bp - center).orthogonal().normalized()
		if u == Vector2.ZERO: u = Vector2.RIGHT
		var tr := World.Tear.new()
		tr.fixed = true
		tr.a = bp - u * BREACH_LEN * 0.5
		tr.b = bp + u * BREACH_LEN * 0.5
		tr.born = w.t
		tr.lift = w.t + WARN_T + STREAM_T
		w.tears.append(tr)
		_tears.append(tr)

## n breach points on the ring at r - SPAWN_IN, made walkable through _inner (along their bearings, so the spacing holds): from
## a random bearing, each gap to the next is BREACH_SEP plus a random share of what the n gaps leave of the circle, so every two
## stand at least BREACH_SEP apart around the centre. R12 (0.13 final review): each also stands BREACH_IN inside the open view
## (World.in_open: the screen under the top band's text, a LOCKDOWN banner's included, and over the thumb band), where it can be
## seen. The set turns as a whole by the smallest multiple of TURN_STEP that puts every breach there, either way (no other draw:
## the harness's draw sequence holds); if no turn does, the spare angle all goes to one gap (the widest gap a band hiding much
## of the ring can need) and it turns again; if that fails too, a breach still hidden walks in along its bearing (_walk_in).
func breach_points(w: World, n: int) -> PackedVector2Array:
	if n <= 0: return PackedVector2Array()
	var sep := deg_to_rad(BREACH_SEP)
	var spare := maxf(0.0, TAU - sep * n)
	var share := PackedFloat32Array()
	var sum := 0.0
	for k in n:
		share.append(w.rng.randf() + 0.001)
		sum += share[k]
	var a := w.rng.randf() * TAU
	var gaps := PackedFloat32Array()
	for k in n: gaps.append(sep + spare * share[k] / sum)
	var ns := w.open_normals()
	var out := _turned(w, a, gaps, ns)
	if out.is_empty():
		var wide := PackedFloat32Array()
		for k in n: wide.append(sep + (spare if k == n - 1 else 0.0))
		out = _turned(w, a, wide, ns)
	if out.is_empty():
		for g in gaps:
			var p := _inner(w, Vector2.from_angle(a), r - SPAWN_IN, 0.0)
			out.append(p if w.in_open(p, BREACH_IN, ns) else _walk_in(w, p, ns))
			a += g
	return out

## The breaches from bearing a with these gaps (radians), the whole set turned by the smallest multiple of TURN_STEP, +-180
## degrees at most, that puts every one BREACH_IN inside the open view, each on its own bearing (a bearing walled off all the
## way in, where _inner gives the centre, does not count); empty when no turn does.
func _turned(w: World, a: float, gaps: PackedFloat32Array, ns: PackedVector2Array) -> PackedVector2Array:
	var step := deg_to_rad(TURN_STEP)
	for j in int(180.0 / TURN_STEP) * 2 + 1:
		var b := a + step * ceili(j / 2.0) * (1.0 if j % 2 == 1 else -1.0)
		var pts := PackedVector2Array()
		for g in gaps:
			var p := _inner(w, Vector2.from_angle(b), r - SPAWN_IN, 0.0)
			if p.distance_to(center) < 1.0 or not w.in_open(p, BREACH_IN, ns): break
			pts.append(p)
			b += g
		if pts.size() == gaps.size(): return pts
	return PackedVector2Array()

## A breach no turn could show: from where it stands, in along its bearing half a cell at a time to the first walkable point
## BREACH_IN inside the open view (its foes then step out there, _step_out); where it stood if there is none.
func _walk_in(w: World, p: Vector2, ns: PackedVector2Array) -> Vector2:
	var v := p - center
	var x := v.length()
	var d := v / maxf(x, 0.001)
	while x > 0.0:
		var q := center + d * x
		if w.in_open(q, BREACH_IN, ns) and (w.terrain == null or w.terrain.passable(q)): return q
		x -= Terrain.CELL * 0.5
	return p

## The stream's clock runs and each foe due steps out (_step_out). A foe due while the swarm is full (Swarm.CAP) holds the clock
## at its time, and the breaches' tears lift that much later (review focus 4): the stream resumes at its spacing when there is
## room, the Warden and the mini-champion still in their places.
func _stream(w: World, dt: float) -> void:
	if not streaming():
		return
	_clock += dt
	while _sent < _total:
		var due := WARN_T + STREAM_T * _sent / _total
		if _clock < due:
			break
		if w.sw.full():
			for tr in _tears: tr.lift += _clock - due
			_clock = due
			break
		_step_out(w, _sent)
		_sent += 1

## The wave's k-th foe steps out of breach k % n: on the circle at r - SPAWN_IN within BREACH_LEN / 2 of arc of the breach's
## bearing, walked in to walkable ground (_inner; the breach point itself if that ends farther off), through the normal supply
## so the act's mix and its roles apply; limited by the swarm's capacity only, never by World.foe_cap() (an empty wave would
## clear at once). Wave 2's Warden is the foe at total / 2; wave 3's mini-champion comes FIRST (k == 0: the owner's call, 2026-12-13, Task 8b; it was last), its first slam SLAM_GAP s on
## (Acts II-V only, R11).
func _step_out(w: World, k: int) -> void:
	var bp := breaches[k % breaches.size()] if not breaches.is_empty() else center
	var rr := r - SPAWN_IN
	var a := (bp - center).angle() + w.rng.randf_range(-0.5, 0.5) * BREACH_LEN / maxf(rr, 1.0)
	var p := _inner(w, Vector2.from_angle(a), rr, 0.0)
	if p.distance_to(bp) > BREACH_LEN * 0.5: p = bp
	var i := -1
	if wave == 2 and k == floori(_total / 2.0):          # the Warden: one of the wave's brutes, made one (R7)
		i = w._supply_foe(Content.E.BRUTE, p)
		if i >= 0 and (w.sw.flags[i] & Swarm.F_WARDEN) == 0: w.make_warden(i)
	elif wave == 3 and k == 0:                           # the mini-champion, first out: spawn_foe's elite path, life x MINI_HP
		i = w.spawn_foe(Content.E.BRUTE, p, 1, 0, MINI_HP)
		if i >= 0: _mini_uid = w.sw.uid[i]
		if i >= 0 and w.stage >= 1:                      # R11: no slam in Act I
			_mini = w.sw.uid[i]
			_slam_t = w.rng.randf_range(SLAM_GAP.x, SLAM_GAP.y)
	else:
		i = w._supply_foe(w._pick_type(), p)
	if i < 0: return
	w.sw.set_tag(i, FOE_TAG)
	_uids.append(w.sw.uid[i])
	w._burst(w.sw.pos[i], Content.WARN, 4, 90.0)

## Wave 3's mini-champion in Acts II-V (_step_out), while it lives and the Lockdown runs: a slam every SLAM_GAP s, a SLAM_R
## circle where it stands.
func _slam(w: World, dt: float) -> void:
	if _mini < 0:
		return
	var i := w.sw.index_of(_mini)
	if i < 0 or i >= w.sw.n or w.sw.hp[i] <= 0.0:
		_mini = -1
		return
	_slam_t -= dt
	if _slam_t > 0.0:
		return
	_slam_t += w.rng.randf_range(SLAM_GAP.x, SLAM_GAP.y)
	w.add_tele(0, w.sw.pos[i], SLAM_R, SLAM_ARM, 0.0, SLAM_K * float(Content.ENEMIES[Content.E.BRUTE].dmg), true, false, -1,
		Color(Content.WARN, 0.55), SLAM_TAG)

## The stream stops (the Lockdown ended, or a new one starts): the breaches close (their tears lift now, if not yet), no foe is
## left to come and the mini-champion's slam ends.
func _end_stream(w: World) -> void:
	for tr in _tears: tr.lift = minf(tr.lift, w.t)
	_tears.clear()
	breaches = PackedVector2Array()
	_total = 0
	_sent = 0
	_clock = 0.0
	_mini = -1
	_mini_uid = -1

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
