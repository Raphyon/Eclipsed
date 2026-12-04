class_name AmbientTraffic
extends Node
## Ambient traffic (ambient slice, build 14.1): civilian haulers on their routes and Concord patrols
## cycling gates. Only the current system has ships (capped at ambient_cap); a hauler that takes a
## gate or docks leaves. No world tick yet (14.2): arrivals come on a timer at the rate of the
## routes through this system, and other systems keep nothing.
##
## A group: {data, ships, plan, issued, t, key}. Plan steps, run by the whole group:
##   {"warp": SpaceObject or Vector2, "range": m}  align and warp there (fly if it's too close)
##   {"wait": s}                                   sit still
##   {"leave": SpaceObject}                         approach, then jump / dock once in range

const HAULER := preload("res://data/ambient/civilian_hauler.tres")
const PATROL := preload("res://data/ambient/concord_patrol.tres")
const SPREAD := 350.0  # Patrol ships land this far apart.

var view: SystemView
var groups: Array = []
var rng := RandomNumberGenerator.new()
var _next_hauler := 0.0
var _waiting: Array = []  # Arrivals held at the gate by the cap: [Callable].
var _patrol_back := {}  # "system:i" -> time (s) a destroyed patrol is replaced.
var _t := 0.0
var _letters := 0


func _ready() -> void:
	rng.randomize()


## Called by SystemView after it builds a system.
func on_system_entered() -> void:
	groups.clear()
	_waiting.clear()
	var sys := view.current_system
	# Patrols based here, unless destroyed and not yet replaced.
	for i in int(PATROL.patrols.get(sys, 0)):
		var key := "%s:%d" % [sys, i]
		if _t >= float(_patrol_back.get(key, 0.0)):
			_spawn_patrol(key, true)
	# Haulers already under way.
	var w := hauler_weight(sys)
	var n := int(w) + (1 if rng.randf() < w - int(w) else 0)
	for i in n:
		_spawn_hauler(true)
	_schedule_hauler()


## Summed weight of the hauler route legs that pass through `sys` (its traffic rate).
static func hauler_weight(sys: String) -> float:
	var w := 0.0
	for r in HAULER.routes:
		for s in r.route:
			if s == sys:
				w += float(r.weight)
	return w


func ships() -> Array:
	var out := []
	for g in groups:
		out += g.ships.filter(func(s): return is_instance_valid(s) and s.alive)
	return out


func _schedule_hauler() -> void:
	var w := hauler_weight(view.current_system)
	_next_hauler = INF if w <= 0.0 else _t + Balance.d().ambient_hauler_interval / w * rng.randf_range(0.6, 1.4)


func _physics_process(delta: float) -> void:
	if view == null or view.world == null:
		return
	_t += delta
	if _t >= _next_hauler:
		_waiting.append(_spawn_hauler.bind(false))
		_schedule_hauler()
	for key in _patrol_back:
		if _t >= _patrol_back[key] and key.begins_with(view.current_system + ":") and not groups.any(func(g): return g.key == key):
			_patrol_back.erase(key)
			_waiting.append(_spawn_patrol.bind(key, false))
			break
	# Held arrivals come in when there's room under the cap.
	while not _waiting.is_empty() and ships().size() < Balance.d().ambient_cap:
		var before := ships().size()
		_waiting.pop_front().call()
		if ships().size() == before:
			break
	for g in groups.duplicate():
		_tick(g, delta)


func _tick(g: Dictionary, delta: float) -> void:
	g.ships = g.ships.filter(func(s): return is_instance_valid(s) and s.alive and s.get_parent() == view.world)
	if g.ships.is_empty():
		groups.erase(g)
		return
	if g.plan.is_empty():
		if g.data.job == "patrol":
			_plan_patrol(g)
		else:
			groups.erase(g)
			return
	var st: Dictionary = g.plan[0]
	if st.has("wait"):
		g.t += delta
		if g.t >= st.wait:
			_next(g)
	elif st.has("warp"):
		if not g.issued:
			for i in g.ships.size():
				_go(g.ships[i], st.warp, st.get("range", 0.0) + i * SPREAD)
			g.issued = true
		elif g.ships.all(func(s): return not s.in_warp and s.order == Ship.Order.STOP):
			_next(g)
	elif st.has("leave"):
		var to: SpaceObject = st.leave
		for s in g.ships.duplicate():
			if s.surface_distance_to(to) <= Balance.d().jump_range:
				_leave(g, s, to)
			elif s.order != Ship.Order.APPROACH and s.order != Ship.Order.WARP:
				if s.cmd_warp(to, 0.0) != "":
					s.cmd_approach(to)


func _next(g: Dictionary) -> void:
	g.plan.pop_front()
	g.issued = false
	g.t = 0.0


## Warp `s` to `where` (object or point), or fly if it's inside warp range.
func _go(s: Ship, where, range_m: float) -> void:
	var err: String = s.cmd_warp(where, range_m) if where is SpaceObject else s.cmd_warp_to(where)
	if err != "":
		var p: Vector2 = where.position if where is SpaceObject else where
		var off: Vector2 = (s.position - p).normalized() * ((where.radius if where is SpaceObject else 0.0) + s.radius + range_m)
		s.cmd_move_to(p + off)


## A ship takes the gate or docks: it leaves the system.
func _leave(g: Dictionary, s: Ship, via: SpaceObject) -> void:
	g.ships.erase(s)
	if view.selected == s:
		view.select(null)
	view.telemetry.event("ambient_leave", {"actor": g.data.id, "ship": s.display_name, "via": via.display_name})
	view.world.remove_child(s)
	s.queue_free()


# --- Haulers ---------------------------------------------------------------------

## One hauler on a leg of a route through this system. `under_way`: already in the system
## (entering it), else it arrives now (from the gate, or undocks).
func _spawn_hauler(under_way: bool) -> void:
	var sys := view.current_system
	var legs := []  # [route, leg index, weight]
	for r in HAULER.routes:
		for i in r.route.size():
			if r.route[i] == sys:
				legs.append([r.route, i, float(r.weight)])
	if legs.is_empty():
		return
	var pick: Array = legs[0]
	var roll: float = rng.randf() * float(legs.reduce(func(a, l): return a + l[2], 0.0))
	for l in legs:
		roll -= l[2]
		if roll <= 0.0:
			pick = l
			break
	var route: Array = pick[0]
	var leg: int = pick[1]
	var entry: SpaceObject = view.station if leg == 0 else view.gate_to(route[leg - 1])
	var exit: SpaceObject = view.station if leg == route.size() - 1 else view.gate_to(route[leg + 1])
	if entry == null or exit == null:
		return
	var plan := []
	if leg > 0 and leg < route.size() - 1 and route[leg - 1] == route[leg + 1]:
		# Turnaround system: a stop out in space, then back the way it came.
		plan.append({"warp": _stop_point(entry.position)})
		plan.append({"wait": rng.randf_range(Balance.d().ambient_hauler_stop[0], Balance.d().ambient_hauler_stop[1])})
	plan.append({"warp": exit, "range": 0.0})
	plan.append({"leave": exit})
	var pos := _arrival_point(entry)
	if under_way:  # Somewhere between where it came in and its next stop.
		var nxt: Dictionary = plan[0]
		var p2: Vector2 = nxt.warp.position if nxt.warp is SpaceObject else nxt.warp
		pos = pos.lerp(p2, rng.randf_range(0.1, 0.8))
	var s := _make(HAULER, HAULER.display_name, pos)
	if s == null:
		return
	_add_group(HAULER, [s], plan, "")
	view.telemetry.event("ambient_arrive" if not under_way else "ambient_present", {"actor": HAULER.id, "ship": s.display_name, "via": entry.display_name, "route": "-".join(route)})


## A point out in space 15–30 km from `from`, inside the system.
func _stop_point(from: Vector2) -> Vector2:
	var r: float = view.system_data().radius * 0.8
	for i in 20:
		var p := from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(15000.0, 30000.0)
		if p.length() < r:
			return p
	return from * 0.5


## Where a ship appears at a gate (jumping in) or a station (undocking).
func _arrival_point(o: SpaceObject) -> Vector2:
	var out := (-o.position).normalized() if o.position.length() > 1.0 else Vector2.RIGHT
	return o.position + out.rotated(rng.randf_range(-1.2, 1.2)) * (o.radius + rng.randf_range(500.0, 1500.0))


# --- Patrols ---------------------------------------------------------------------

func _spawn_patrol(key: String, under_way: bool) -> void:
	var pts := _patrol_points()
	if pts.is_empty():
		return
	# Based patrols start at one of their stops; replacements undock (or come through a gate).
	var at: SpaceObject = pts[rng.randi() % pts.size()] if under_way else (view.station if view.station else pts[0])
	var n := rng.randi_range(PATROL.group_min, PATROL.group_max)
	if not under_way:
		n = mini(n, Balance.d().ambient_cap - ships().size())
	if n <= 0:
		return
	_letters += 1
	var letter := char(65 + (_letters - 1) % 26)
	var base := _arrival_point(at)
	var list := []
	for i in n:
		var s := _make(PATROL, "%s %s-%d" % [PATROL.display_name, letter, i + 1], base + Vector2.from_angle(TAU * i / n) * SPREAD)
		if s:
			list.append(s)
	if list.is_empty():
		return
	var g := _add_group(PATROL, list, [{"wait": rng.randf_range(2.0, Balance.d().ambient_patrol_dwell[1])}], key)
	g["stop"] = pts.find(at)
	for s in list:
		s.destroyed.connect(func(_x): _patrol_lost(key))
	view.telemetry.event("ambient_arrive" if not under_way else "ambient_present", {"actor": PATROL.id, "ships": list.size(), "via": at.display_name})


## The stops a patrol cycles: the system's gates, and its station if it has one.
func _patrol_points() -> Array:
	var pts: Array = view.world.get_children().filter(func(c): return c is Stargate)
	if view.station:
		pts.append(view.station)
	return pts


func _plan_patrol(g: Dictionary) -> void:
	var pts := _patrol_points()
	g.stop = (int(g.get("stop", 0)) + 1) % pts.size()
	g.plan.append({"warp": pts[g.stop], "range": rng.randf_range(2000.0, 6000.0)})
	g.plan.append({"wait": rng.randf_range(Balance.d().ambient_patrol_dwell[0], Balance.d().ambient_patrol_dwell[1])})


func _patrol_lost(key: String) -> void:
	for g in groups:
		if g.key == key and g.ships.any(func(s): return is_instance_valid(s) and s.alive):
			return
	if not _patrol_back.has(key) or _patrol_back[key] < _t:
		_patrol_back[key] = _t + Balance.d().ambient_respawn


# --- Shared ------------------------------------------------------------------------

## Cap check, then a real ship with the civilian wiring (12.4 incident rule: player weapons only).
func _make(d: AmbientActorData, n: String, pos: Vector2) -> Ship:
	if ships().size() >= Balance.d().ambient_cap:
		return null
	var s := view._make_ship(d.hull, n, pos, d.fit.duplicate())
	s.faction = d.faction
	s.ambient = d.job
	s.rotation = rng.randf() * TAU
	s.attacked.connect(view._on_civilian_attacked.bind(s))
	s.destroyed.connect(view._on_civilian_destroyed)
	return s


func _add_group(d: AmbientActorData, list: Array, plan: Array, key: String) -> Dictionary:
	var g := {"data": d, "ships": list, "plan": plan, "issued": false, "t": 0.0, "key": key}
	groups.append(g)
	return g
