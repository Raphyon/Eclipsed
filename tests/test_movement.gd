extends SceneTree
## Headless movement tests. Run:
##   godot --headless --path . -s res://tests/test_movement.gd

const DT := 1.0 / 60.0
var failures := 0


func _init() -> void:
	test_accelerates_to_75pct_in_align_time()
	test_move_to_arrives_and_stops()
	test_short_moves_are_snappy()
	test_approach_stationary()
	test_approach_moving_target()
	test_keep_at_range_backs_off()
	test_keep_at_range_moving_target()
	test_orbit_holds_range()
	test_orbit_far_target_closes_in()
	test_throttle_caps_speed()
	test_target_freed_stops_ship()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


func make_ship(hull_path := "res://data/hulls/corvette.tres") -> Ship:
	var s := Ship.new()
	s.hull = load(hull_path)
	return s


func make_rock(pos: Vector2, r := 100.0) -> SpaceObject:
	var o := SpaceObject.new()
	o.radius = r
	o.position = pos
	return o


func run(ship: Ship, seconds: float, others: Array = []) -> void:
	for i in int(seconds / DT):
		for o in others:
			if o is Ship: o.step(DT)
			else: o.position += o.velocity * DT
		ship.step(DT)


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1


func test_accelerates_to_75pct_in_align_time() -> void:
	var s := make_ship()
	s.cmd_move_to(Vector2(1e6, 0))
	run(s, s.hull.align_time)
	var frac := s.velocity.length() / s.hull.max_speed
	check("align time -> 75% speed", absf(frac - 0.75) < 0.02, "frac=%.3f" % frac)


func test_move_to_arrives_and_stops() -> void:
	var s := make_ship()
	s.cmd_move_to(Vector2(3000, -1500))
	var overshoot := 0.0
	for i in int(60.0 / DT):
		s.step(DT)
		overshoot = maxf(overshoot, s.position.x - 3000.0)
	check("move_to arrives", s.order == Ship.Order.STOP and s.position.distance_to(Vector2(3000, -1500)) < 6.0,
		"pos=%s order=%d" % [s.position, s.order])
	check("move_to no overshoot", overshoot < 5.0, "overshoot=%.1f" % overshoot)


## Short moves must use real speed (no early braking): accelerate, then coast in.
func test_short_moves_are_snappy() -> void:
	var s := make_ship("res://data/hulls/patrol_frigate.tres")
	s.cmd_move_to(Vector2(1000, 0))
	var t := 0.0
	var peak := 0.0
	while s.order == Ship.Order.MOVE_TO and t < 60.0:
		s.step(DT); t += DT
		peak = maxf(peak, s.velocity.length())
	check("1 km move: fast and decisive", peak > 200.0 and t < 16.0, "%.1f s, peak %.0f m/s" % [t, peak])


func test_approach_stationary() -> void:
	var s := make_ship()
	var rock := make_rock(Vector2(5000, 0))
	s.cmd_approach(rock)
	run(s, 60.0)
	var d := s.surface_distance_to(rock)
	check("approach stationary", absf(d - Ship.APPROACH_GAP) < 10.0, "surface=%.1f" % d)


func test_approach_moving_target() -> void:
	var s := make_ship()
	var hauler := make_ship("res://data/hulls/hauler.tres")
	hauler.position = Vector2(4000, 0)
	hauler.cmd_move_to(Vector2(4000, 1e6))
	s.cmd_approach(hauler)
	run(s, 90.0, [hauler])
	var d := s.surface_distance_to(hauler)
	check("approach moving target", d < 150.0, "surface=%.1f" % d)


func test_keep_at_range_backs_off() -> void:
	var s := make_ship()
	var rock := make_rock(Vector2(300, 0))
	s.cmd_keep_at_range(rock, 2500.0)
	run(s, 60.0)
	var d := s.surface_distance_to(rock)
	check("keep at range backs off", absf(d - 2500.0) < 25.0, "surface=%.1f" % d)


func test_keep_at_range_moving_target() -> void:
	var s := make_ship()
	var hauler := make_ship("res://data/hulls/hauler.tres")
	hauler.position = Vector2(500, 0)
	hauler.cmd_move_to(Vector2(1e6, 3e5))
	s.cmd_keep_at_range(hauler, 1000.0)
	run(s, 60.0, [hauler])
	var d := s.surface_distance_to(hauler)
	check("keep at range moving target", absf(d - 1000.0) < 25.0, "surface=%.1f" % d)


func test_orbit_holds_range() -> void:
	for r in [500.0, 2500.0]:
		var s := make_ship()
		var rock := make_rock(Vector2.ZERO)
		s.position = Vector2(r + 118.0, 0)
		s.cmd_orbit(rock, r)
		run(s, 30.0)
		var lo := INF
		var hi := 0.0
		var spd := 0.0
		for i in int(20.0 / DT):
			s.step(DT)
			var d := s.surface_distance_to(rock)
			lo = minf(lo, d); hi = maxf(hi, d)
			spd = s.velocity.length()
		check("orbit %d m holds" % r, lo > r * 0.9 and hi < r * 1.1,
			"range %.0f..%.0f, speed %.0f" % [lo, hi, spd])


func test_orbit_far_target_closes_in() -> void:
	var s := make_ship()
	var rock := make_rock(Vector2(20000, 0))
	s.cmd_orbit(rock, 1000.0)
	run(s, 120.0)
	var d := s.surface_distance_to(rock)
	check("orbit from far closes in", absf(d - 1000.0) < 250.0, "surface=%.1f" % d)


func test_throttle_caps_speed() -> void:
	var s := make_ship()
	s.throttle = 0.5
	s.cmd_move_to(Vector2(1e6, 0))
	run(s, 30.0)
	check("throttle caps speed", absf(s.velocity.length() - s.hull.max_speed * 0.5) < 1.0,
		"speed=%.1f" % s.velocity.length())


func test_target_freed_stops_ship() -> void:
	var s := make_ship()
	var rock := make_rock(Vector2(5000, 0))
	s.cmd_orbit(rock, 500.0)
	run(s, 2.0)
	rock.free()
	s.step(DT)
	check("freed target -> stop", s.order == Ship.Order.STOP and s.order_target == null)
