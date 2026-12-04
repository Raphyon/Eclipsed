class_name Ship
extends SpaceObject
## A ship that flies itself according to EVE-style orders.
##
## Movement model: each tick the ship works out a desired velocity from its order,
## and its actual velocity eases toward it exponentially. The time constant comes
## from the hull's align time (time to reach 75% of max speed), so heavy hulls feel
## sluggish and fast hulls swing wide on tight orbits, as in EVE.
##
## All ranges given to orders are surface-to-surface distances in meters.

signal order_changed(ship: Ship)
signal weapon_fired(shooter: Ship, target: Ship, hit: bool, damage: float)
signal destroyed(ship: Ship)
signal module_failed(module: ShipModule, reason: String)
## Someone fired at us (hit or miss). NPC AI uses this to fight back.
signal attacked(by: Ship)
## We started locking `target`. The HUD uses this to warn the player.
signal lock_started(ship: Ship, target: Ship)
## The fit was replaced (refit). The HUD rebuilds the module rack.
signal fit_changed(ship: Ship)

enum Order { STOP, MOVE_TO, APPROACH, ORBIT, KEEP_AT_RANGE, FORMATION, WARP }

const LN4 := 1.3862944 ## -ln(0.25): converts align time (75% speed) to a time constant.
const APPROACH_GAP := 50.0 ## How close "approach" gets, surface to surface.
const ARRIVE_DISTANCE := 5.0
## Position gain for range keeping. 0.25/tau gives a critically damped approach (no overshoot).
const RANGE_GAIN := 0.25
const ALIGN_DOT := 0.97

## Pull toward a formation spot. Stiffer than RANGE_GAIN; a little overshoot is fine.
const FORMATION_GAIN := 0.6
## Radial gain while orbiting. Higher holds the ring tighter.
const ORBIT_GAIN := 0.6
const TURN_RESPONSE := 3.0

@export var hull: ShipHull:
	set(value):
		hull = value
		if hull:
			radius = hull.radius
			color = hull.color
			var pending: Array = layout.filter(func(d): return d != null)
			layout = []
			shield = hull.shield_hp
			armor = hull.armor_hp
			set_layout(Fitting.layout_from_list(hull, pending))
			structure = max_structure()
			capacitor = max_capacitor()

## Modules in fit order. Setting this replaces the runtime modules.
## EVE-style fixed slots: `layout` has one entry per slot, [high..., mid..., low...], each a
## ModuleData or null (empty). Hotkeys follow slot positions, so an empty F1 stays empty.
var layout: Array = []

## The fitted modules (no empties), in slot order. Assigning a plain list fills each rack
## from its first slot (used for enemies, default fits and tests).
@export var fit: Array[ModuleData] = []:
	get:
		var out: Array[ModuleData] = []
		for d in layout:
			if d:
				out.append(d)
		return out
	set(value):
		if hull == null:
			layout = Array(value)  # Laid out properly once the hull is set.
			return
		set_layout(Fitting.layout_from_list(hull, value))


## Replace the whole slot layout. Modules are switched off; HP is clamped to the new
## maximums (a ship at full HP stays full with new bonuses).
func set_layout(new_layout: Array) -> void:
	var was_full := hull != null and not layout.is_empty() and is_equal_approx(shield, max_shield()) and is_equal_approx(armor, max_armor())
	var fresh := layout.is_empty()
	layout = new_layout.duplicate()
	for m in modules:
		m.deactivate()
	modules.clear()
	for i in layout.size():
		if layout[i]:
			var m := ShipModule.new(layout[i], self)
			m.rack_pos = i - Fitting.slot_start(hull, layout[i].slot)
			modules.append(m)
	if was_full or fresh:
		shield = max_shield()
		armor = max_armor()
	shield = minf(shield, max_shield())
	armor = minf(armor, max_armor())
	fit_changed.emit(self)


## NPC enemies. Shown in red.
@export var hostile: bool = false
## The player's side: the player, their drones and wingmen. Enemies may target these.
@export var friendly: bool = false
## Faction id (Factions); "" = none (e.g. practice drones).
@export var faction: String = ""
## Ambient traffic (build 14.1): "haul" or "patrol", "" otherwise. Its own flag, never `friendly`:
## a kill made by an ambient ship never pays the player.
@export var ambient: String = ""

## Drones carried: [{data: DroneData, shield, armor, structure}] (damage is kept).
var drone_bay: Array = []
## Cargo hold: {resource path: count}. Measured in m3 against hull.cargo_capacity.
var cargo: Dictionary = {}
## NPCs (and test ships) never run out of ammo. Player ships load charges from cargo.
var infinite_ammo := true
## Inside a station: not in space, can't be targeted.
var docked := false
var in_warp := false
## Who shot us last (bounties go to the player's side only if they made the kill).
var last_attacker: Ship = null
## Group strength (mission data): scales this ship's weapon damage. HP is scaled on the hull.
var damage_scale := 1.0
## Each hit drains this share of the target's current capacitor (Deadreach site crews: balance crew_traits).
var cap_leech := 0.0
## Linked crews (Deadreach sites): a shared array of ships. This share of each hit is spread evenly over
## the live members within link_range (this ship included). Balance: crew_traits.
var link_group: Array = []
var link_share := 0.0
var link_range := 0.0
var _warp_speed := 0.0

signal warp_started(ship: Ship)
signal warp_finished(ship: Ship)

var modules: Array[ShipModule] = []
var shield := 0.0
var armor := 0.0
var structure := 0.0
var capacitor := 0.0
var alive := true

## Targets fully locked, oldest first. Untyped on purpose: entries can be freed ships
## until the next tick cleans them, and typed arrays refuse freed objects.
var locked: Array = []
## In-progress locks: [{target, left, total}]
var locking: Array = []
## The locked target that weapons fire at when activated.
var active_target: Ship = null
var rng := RandomNumberGenerator.new()

var order: Order = Order.STOP
var order_target: SpaceObject = null
var order_point: Vector2 = Vector2.ZERO
var order_range: float = 0.0
var orbit_clockwise: bool = true
## Fraction of max speed the pilot allows (EVE "set speed"), 0..1.
var throttle: float = 1.0:
	set(value):
		throttle = clampf(value, 0.0, 1.0)


func _init() -> void:
	kind = Kind.SHIP


func _physics_process(delta: float) -> void:
	step(delta)


# --- Orders -----------------------------------------------------------------

func cmd_stop() -> void:
	_set_order(Order.STOP, null, position, 0.0)


func cmd_move_to(point: Vector2) -> void:
	_set_order(Order.MOVE_TO, null, point, 0.0)


func cmd_approach(target: SpaceObject) -> void:
	if _valid_target(target):
		_set_order(Order.APPROACH, target, Vector2.ZERO, APPROACH_GAP)


func cmd_orbit(target: SpaceObject, range_m: float) -> void:
	if not _valid_target(target):
		return
	# Keep circling the way we are already moving, like EVE does.
	var offset := position - target.position
	var rel_vel := velocity - target.velocity
	if rel_vel.length_squared() > 1.0 and offset.length_squared() > 1.0:
		orbit_clockwise = offset.cross(rel_vel) > 0.0
	_set_order(Order.ORBIT, target, Vector2.ZERO, maxf(range_m, 0.0))


func cmd_keep_at_range(target: SpaceObject, range_m: float) -> void:
	if _valid_target(target):
		_set_order(Order.KEEP_AT_RANGE, target, Vector2.ZERO, maxf(range_m, 0.0))


## Hold a position relative to `leader`: offset is in the leader's frame
## (x = ahead, y = to the right), so the spot turns with the leader. Used by wingmen.
func cmd_formation(leader: SpaceObject, offset: Vector2) -> void:
	if _valid_target(leader):
		_set_order(Order.FORMATION, leader, offset, 0.0)


## Warp to land `distance` short of `target` (along the line from it to us).
## Returns "" or why not.
func cmd_warp(target: SpaceObject, distance: float) -> String:
	if in_warp or not _valid_target(target):
		return "Can't warp now"
	var from_target := position - target.position
	var dir := from_target.normalized() if from_target.length() > 1.0 else Vector2.RIGHT
	var dest := target.position + dir * (target.radius + radius + distance)
	if position.distance_to(dest) < Balance.d().min_warp:
		return "Too close to warp (minimum %s)" % Fmt.distance(Balance.d().min_warp)
	_set_order(Order.WARP, target, dest, distance)
	return ""


## Warp to a point in space (align first, like cmd_warp). Returns "" or why not.
func cmd_warp_to(dest: Vector2) -> String:
	if in_warp:
		return "Can't warp now"
	if position.distance_to(dest) < Balance.d().min_warp:
		return "Too close to warp (minimum %s)" % Fmt.distance(Balance.d().min_warp)
	_set_order(Order.WARP, null, dest, 0.0)
	return ""


## Enter warp at once towards `dest` (wingmen following their leader into warp).
func force_warp(dest: Vector2) -> void:
	_set_order(Order.WARP, null, dest, 0.0)
	_enter_warp()


func _enter_warp() -> void:
	in_warp = true
	_warp_speed = maxf(velocity.length(), 100.0)
	# Warping breaks every lock: ours here, theirs on us via target_ok (in_warp).
	locked.clear()
	locking.clear()
	active_target = null
	_after_lock_change()
	warp_started.emit(self)


func _step_warp(delta: float) -> void:
	var to := order_point - position
	var d := to.length()
	var dir := to / d if d > 0.01 else Vector2.from_angle(rotation)
	_warp_speed = minf(minf(_warp_speed + Balance.d().warp_accel * delta, Balance.d().warp_speed), sqrt(2.0 * Balance.d().warp_accel * d) + 150.0)
	rotation = dir.angle()
	if d <= _warp_speed * delta + 1.0:
		position = order_point
		velocity = Vector2.ZERO  # Land exactly at the chosen distance.
		in_warp = false
		_set_order(Order.STOP, null, position, 0.0)
		warp_finished.emit(self)
		return
	velocity = dir * _warp_speed
	position += velocity * delta


## World position of our formation spot (FORMATION order only).
func formation_point() -> Vector2:
	return order_target.position + order_point.rotated(order_target.rotation)


func describe_order() -> String:
	var tname := order_target.display_name if _anchor_ok(order_target) else ""
	match order:
		Order.STOP:
			return "Stopped" if velocity.length() < 1.0 else "Stopping"
		Order.MOVE_TO:
			return "Moving to point (%s)" % Fmt.distance(position.distance_to(order_point))
		Order.APPROACH:
			return "Approaching %s" % tname
		Order.ORBIT:
			return "Orbiting %s at %s" % [tname, Fmt.distance(order_range)]
		Order.KEEP_AT_RANGE:
			return "Keeping %s at %s" % [tname, Fmt.distance(order_range)]
		Order.FORMATION:
			return "Flying in formation with %s" % tname
		Order.WARP:
			var where := tname if tname != "" else "destination"
			return ("Warping to %s (%s)" % [where, Fmt.distance(position.distance_to(order_point))]) if in_warp else "Aligning to %s" % where
	return ""


func max_speed() -> float:
	return top_speed() * throttle


## Max speed with modules, before the pilot's speed limit.
func top_speed() -> float:
	var mult := 1.0
	for m in modules:
		if m.active and m.data is PropulsionData:
			mult = maxf(mult, (m.data as PropulsionData).speed_multiplier)
	return hull.max_speed * mult


func time_constant() -> float:
	return hull.align_time / LN4


# --- Simulation ---------------------------------------------------------------

## Advance the ship by `delta` seconds. Called from _physics_process; tests call it directly.
func step(delta: float) -> void:
	if not alive:
		return
	if order != Order.STOP and order != Order.MOVE_TO and order != Order.WARP and not _anchor_ok(order_target):
		cmd_stop()  # Target destroyed or despawned.
	if in_warp:
		_step_warp(delta)
		_tick_targeting(delta)
		return
	var tau := time_constant()
	var desired := _desired_velocity(tau)
	velocity = desired + (velocity - desired) * exp(-delta / tau)
	position += velocity * delta

	var face := desired if desired.length_squared() > 1.0 else velocity
	if face.length_squared() > 1.0:
		rotation = lerp_angle(rotation, face.angle(), 1.0 - exp(-delta * TURN_RESPONSE / tau))

	if order == Order.MOVE_TO and position.distance_to(order_point) < ARRIVE_DISTANCE and velocity.length() < 10.0:
		cmd_stop()
	if order == Order.WARP and not in_warp:
		var to := order_point - position
		if velocity.length() >= 0.75 * top_speed() and velocity.normalized().dot(to.normalized()) >= ALIGN_DOT:
			_enter_warp()

	_tick_targeting(delta)
	for m in modules:
		m.tick(delta)
	capacitor = minf(capacitor + Combat.recharge_rate(capacitor, max_capacitor(), hull.capacitor_recharge_time) * delta, max_capacitor())
	shield = minf(shield + Combat.recharge_rate(shield, max_shield(), hull.shield_recharge_time) * delta, max_shield())


# --- Cargo and ammo ------------------------------------------------------------------

static func item_volume(path: String) -> float:
	var r = load(path)
	return float(r.get("volume")) if r and r.get("volume") != null else 5.0


func cargo_volume() -> float:
	var v := 0.0
	for path in cargo:
		v += cargo[path] * item_volume(path)
	return v


func cargo_room() -> float:
	return hull.cargo_capacity - cargo_volume()


## Adds up to `n`; returns how many fit.
func cargo_add(path: String, n: int) -> int:
	var vol := item_volume(path)
	var fits := n if vol <= 0.0 else mini(n, int(floor(cargo_room() / vol + 0.0001)))  # 0 m3 (quest items) always fits
	if fits > 0:
		cargo[path] = cargo_count(path) + fits
	return maxi(fits, 0)


## Removes up to `n`; returns how many were taken.
func cargo_take(path: String, n: int) -> int:
	var got := mini(n, cargo_count(path))
	if got > 0:
		cargo[path] = cargo_count(path) - got
		if cargo[path] <= 0:
			cargo.erase(path)
	return got


func cargo_count(path: String) -> int:
	return int(cargo.get(path, 0))


func ammo_available(c: ChargeData) -> int:
	return 1 << 30 if infinite_ammo else cargo_count(c.resource_path)


func take_ammo(c: ChargeData, n: int) -> int:
	return n if infinite_ammo else cargo_take(c.resource_path, n)


## Fill every ammo weapon's magazine from cargo instantly (undocking).
func load_magazines() -> void:
	for m in modules:
		if m.uses_ammo():
			var w := m.data as WeaponData
			m.ammo += take_ammo(w.charge, w.magazine - m.ammo)


# --- Effective stats (hull + passive modules) ----------------------------------

func _passive_sum(prop: String) -> float:
	var t := 0.0
	for d in fit:
		if d is PassiveData:
			t += d.get(prop)
	return t


func max_shield() -> float:
	return hull.shield_hp + _passive_sum("shield_bonus")


func max_armor() -> float:
	return hull.armor_hp + _passive_sum("armor_bonus")


func max_structure() -> float:
	return hull.structure_hp


func max_capacitor() -> float:
	return hull.capacitor


## Drones carried / out at once: hull plus drone bay modules.
func drone_capacity() -> int:
	return hull.drone_bay + int(_passive_sum("drone_bay_bonus"))


func max_active_drones() -> int:
	return hull.max_active_drones + int(_passive_sum("drone_active_bonus"))


func damage_multiplier() -> float:
	var m := 1.0
	for d in fit:
		if d is PassiveData:
			m *= d.damage_multiplier
	return m


## Modules with a hotkey / rack button (everything except passives), in fit order.
func active_modules() -> Array[ShipModule]:
	var out: Array[ShipModule] = []
	for m in modules:
		if not m.data.is_passive():
			out.append(m)
	return out


# --- Targeting -----------------------------------------------------------------

## Alive, still in the scene, not us.
func target_ok(t) -> bool:  # Untyped: must accept freed objects.
	return t != null and is_instance_valid(t) and t.alive and not t.docked and not t.in_warp and t != self


func is_locked(t: Ship) -> bool:
	return locked.has(t)


func is_locking(t: Ship) -> bool:
	for l in locking:
		if l.target == t:
			return true
	return false


## 0..1 while locking, 1 when locked, 0 otherwise.
func lock_progress(t: Ship) -> float:
	if is_locked(t):
		return 1.0
	for l in locking:
		if l.target == t:
			return 1.0 - l.left / l.total
	return 0.0


## Starts a lock. Returns "" on success or the reason it can't.
func lock(t: Ship) -> String:
	if not target_ok(t):
		return "Can't lock that"
	if is_locked(t) or is_locking(t):
		return ""
	if locked.size() + locking.size() >= hull.max_locked_targets:
		return "Max %d targets" % hull.max_locked_targets
	if surface_distance_to(t) > hull.lock_range:
		return "Out of lock range (%s)" % Fmt.distance(hull.lock_range)
	var time := Combat.lock_time(hull.scan_resolution, t.hull.signature_radius)
	locking.append({"target": t, "left": time, "total": time})
	lock_started.emit(self, t)
	return ""


func unlock(t) -> void:  # Untyped: must accept freed objects.
	locked = locked.filter(func(x): return x != t)
	locking = locking.filter(func(l): return l.target != t)
	_after_lock_change()


func set_active_target(t: Ship) -> void:
	if is_locked(t):
		active_target = t


func _tick_targeting(delta: float) -> void:
	var still_ok := func(t): return target_ok(t) and surface_distance_to(t) <= hull.lock_range
	var before := locked.size() + locking.size()
	locked = locked.filter(still_ok)
	locking = locking.filter(func(l): return still_ok.call(l.target))
	var changed := locked.size() + locking.size() != before
	for l in locking.duplicate():
		l.left -= delta
		if l.left <= 0.0:
			locking.erase(l)
			locked.append(l.target)
			changed = true
	if changed:
		_after_lock_change()


## Keep modules and the active target consistent with the lock list.
func _after_lock_change() -> void:
	for m in modules:
		if m.is_weapon() and m.active and not locked.has(m.target):
			m.deactivate()
	if not locked.has(active_target):
		active_target = locked[0] if not locked.is_empty() else null


# --- Weapons and damage --------------------------------------------------------

func fire_weapon(w: WeaponData, t: Ship) -> void:
	var hit := rng.randf() < Combat.hit_chance(w, self, t)
	var dmg := w.damage * damage_multiplier() * damage_scale * (1.0 + hull.bonus(w.family + "_damage")) * rng.randf_range(0.85, 1.15) if hit else 0.0
	weapon_fired.emit(self, t, hit, dmg)
	t.last_attacker = self
	t.attacked.emit(self)
	if hit:
		if cap_leech > 0.0:
			t.capacitor -= t.capacitor * cap_leech
		t.apply_damage(dmg, w.damage_type)


## Damage goes through shield, then armor, then structure; each layer's resist against `type`
## reduces what it takes (ShipHull.resist). Returns the HP actually removed.
func apply_damage(amount: float, type := "kinetic") -> float:
	if not alive:
		return 0.0
	if link_share > 0.0 and link_group.size() > 1:
		var mates := link_group.filter(func(m): return m != self and is_instance_valid(m) and m.alive and m.position.distance_to(position) <= link_range)
		if not mates.is_empty():
			var spread := amount * link_share / (mates.size() + 1)
			for m in mates:
				m._apply_damage_unlinked(spread, type)
			return _apply_damage_unlinked(amount - spread * mates.size(), type)
	return _apply_damage_unlinked(amount, type)


func _apply_damage_unlinked(amount: float, type := "kinetic") -> float:
	if not alive:
		return 0.0
	var raw := amount
	var removed := 0.0
	var layers := [["shield", hull.resist("shield", type)], ["armor", hull.resist("armor", type)], ["structure", hull.resist("structure", type)]]
	for layer in layers:
		if raw <= 0.0:
			break
		var hp: float = get(layer[0])
		var mult := 1.0 - clampf(layer[1], 0.0, 0.95)
		var eff := raw * mult
		var taken := minf(hp, eff)
		set(layer[0], hp - taken)
		removed += taken
		raw = (eff - taken) / mult
	if structure <= 0.0:
		destroy()
	return removed


func destroy() -> void:
	if not alive:
		return
	alive = false
	structure = 0.0
	for m in modules:
		m.deactivate()
	destroyed.emit(self)
	queue_free()


func _desired_velocity(tau: float) -> Vector2:
	var vmax := max_speed()
	match order:
		Order.MOVE_TO:
			var to := order_point - position
			var d := to.length()
			if d < 0.01:
				return Vector2.ZERO
			var dir := to / d
			return dir * _close_speed(d, velocity.dot(dir), vmax, tau)
		Order.APPROACH, Order.KEEP_AT_RANGE:
			var to := order_target.position - position
			var d := to.length()
			var dir := to / d if d > 0.01 else Vector2.from_angle(rotation)
			var err := d - (order_range + radius + order_target.radius)
			var closing := (velocity - order_target.velocity).dot(dir)
			var speed := _close_speed(err, closing, vmax, tau)
			if order == Order.APPROACH:
				speed = maxf(speed, 0.0)
			return (dir * speed + order_target.velocity).limit_length(vmax)
		Order.ORBIT:
			var offset := position - order_target.position
			var d := offset.length()
			var radial := offset / d if d > 0.01 else Vector2.from_angle(rotation + PI)
			var tangent := -radial.orthogonal() if orbit_clockwise else radial.orthogonal()
			var ring := order_range + radius + order_target.radius
			var radial_speed := clampf(-(d - ring) * ORBIT_GAIN / tau, -vmax, vmax)
			# Velocity lags the command by tau, so we lead it with the centripetal term
			# (tau * v^2 / r inward). Solving |command| <= vmax gives the fastest speed the
			# hull can hold on this ring: tight orbits on sluggish hulls are slower.
			var r := maxf(d, 1.0)
			var k := tau * tau / (r * r)
			var ring_speed := sqrt((sqrt(1.0 + 4.0 * k * vmax * vmax) - 1.0) / (2.0 * k))
			var tangent_speed := minf(ring_speed, sqrt(maxf(vmax * vmax - radial_speed * radial_speed, 0.0)))
			var centripetal := -radial * tau * tangent_speed * tangent_speed / r
			var cmd := radial * radial_speed + tangent * tangent_speed + centripetal
			return (cmd.limit_length(vmax) + order_target.velocity).limit_length(vmax)
		Order.WARP:
			var to := order_point - position
			return to.normalized() * top_speed() if to.length() > 1.0 else Vector2.ZERO  # Align at full speed.
		Order.FORMATION:
			# Match the leader's velocity, plus a critically damped pull toward the spot.
			var err := formation_point() - position
			return (order_target.velocity + err * FORMATION_GAIN / tau).limit_length(vmax)
	return Vector2.ZERO


## Speed toward a gap of `err` meters (negative = back off), given the current closing
## speed. Full speed until the coasting distance (closing speed x tau: how far we'd drift
## with thrust cut) reaches the gap, then coast in. The last BRAKE_BAND meters use a gentle
## linear finish so ships settle without twitching.
const BRAKE_BAND := 50.0


func _close_speed(err: float, closing: float, vmax: float, tau: float) -> float:
	if absf(err) < BRAKE_BAND:
		if (err > 0.0 and err - closing * tau <= 0.0) or (err < 0.0 and err - closing * tau >= 0.0):
			return 0.0  # Already coasting in fast enough: don't push past the spot.
		return clampf(err * RANGE_GAIN / tau, -vmax, vmax)
	if err > 0.0:
		return vmax if err - closing * tau > 0.0 else 0.0
	return -vmax if err - closing * tau < 0.0 else 0.0


func _valid_target(target: SpaceObject) -> bool:
	return _anchor_ok(target) and target != self


func _anchor_ok(o) -> bool:  # Untyped: must accept freed objects.
	return o != null and is_instance_valid(o) and not (o is Ship and (not (o as Ship).alive or (o as Ship).docked))


func _set_order(o: Order, target: SpaceObject, point: Vector2, range_m: float) -> void:
	if in_warp and o != Order.STOP:
		return  # Can't change course mid-warp (EVE).
	order = o
	order_target = target
	order_point = point
	order_range = range_m
	order_changed.emit(self)
