extends SceneTree
## Headless warp tests.  godot --headless --path . -s res://tests/test_travel.gd

const DT := 1.0 / 60.0
var failures := 0
var _made: Array[Node] = []


func _init() -> void:
	var hull: ShipHull = load("res://data/hulls/patrol_frigate.tres")
	var s := Ship.new(); s.hull = hull; _made.append(s)
	var far := SpaceObject.new(); far.radius = 120.0; far.position = Vector2(50000, 0); _made.append(far)
	var near := SpaceObject.new(); near.radius = 120.0; near.position = Vector2(4000, 0); _made.append(near)
	check("can't warp under 10 km", s.cmd_warp(near, 0.0) != "")
	check("warp order accepted", s.cmd_warp(far, 0.0) == "")
	var aligned_at := -1.0
	var t := 0.0
	var started := [false]
	s.warp_started.connect(func(_x): started[0] = true)
	while t < 60.0 and not started[0]:
		s.step(DT); t += DT
	aligned_at = t
	check("aligns first, then enters warp (frigate ~align time)", started[0] and aligned_at > 1.5 and aligned_at < 6.0, "%.1f s" % aligned_at)
	var other := Ship.new(); other.hull = hull; other.position = s.position + Vector2(0, 2000); _made.append(other)
	check("nobody can lock a ship in warp", other.lock(s) != "")
	var landed := [false]
	s.warp_finished.connect(func(_x): landed[0] = true)
	var peak := 0.0
	while t < 60.0 and not landed[0]:
		s.step(DT); t += DT
		peak = maxf(peak, s.velocity.length())
	var d := s.surface_distance_to(far)
	check("lands at 0 m from target", landed[0] and d < 50.0, "%.0f m" % d)
	check("reaches warp speed", peak > 10000.0, "%.0f m/s" % peak)
	check("stopped after landing, not in warp", not s.in_warp and s.order == Ship.Order.STOP)
	s.position = Vector2(-30000, 0)
	s.cmd_warp(far, 20000.0)
	for i in int(30.0 / DT): s.step(DT)
	d = s.surface_distance_to(far)
	check("warp to within 20 km lands at ~20 km", absf(d - 20000.0) < 100.0, "%.0f m" % d)
	s.cmd_warp(near, 0.0)
	for i in int(2.0 / DT): s.step(DT)
	s.cmd_approach(near)
	check("orders change course while aligning", s.order == Ship.Order.APPROACH)
	_test_grid_covers_all_ranges()
	for n in _made:
		if is_instance_valid(n): n.free()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


## Nothing may lock or shoot further than the grid (you'd be hit by something unseen).
## Weapons: optimal + 3x falloff (hit chance ~0.2%).
func _test_grid_covers_all_ranges() -> void:
	var worst := ""
	var worst_r := 0.0
	for dir in ["res://data/hulls/", "res://data/modules/"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".tres"): continue
			var r = load(dir + f)
			var reach := 0.0
			if r is ShipHull: reach = r.lock_range
			elif r is WeaponData: reach = r.optimal + 3.0 * r.falloff
			if reach > worst_r:
				worst_r = reach
				worst = f
	check("every lock / weapon range fits inside the grid (%s)" % Fmt.distance(Balance.d().grid_range),
		worst_r <= Balance.d().grid_range, "longest: %s at %s" % [worst, Fmt.distance(worst_r)])


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: failures += 1
