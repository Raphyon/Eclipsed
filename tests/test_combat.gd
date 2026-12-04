extends SceneTree
## Headless combat tests. Run:
##   godot --headless --path . -s res://tests/test_combat.gd

const DT := 1.0 / 60.0
const AUTOCANNON := "res://data/modules/light_autocannon.tres"
const LASER := "res://data/modules/light_pulse_laser.tres"
const AB := "res://data/modules/civilian_afterburner.tres"
const BOOSTER := "res://data/modules/small_shield_booster.tres"
var failures := 0
var _made: Array[Node] = []


func _init() -> void:
	test_lock_time_formula()
	test_lock_completes_and_sets_active()
	test_lock_limits_and_range()
	test_hit_chance_range()
	test_hit_chance_tracking()
	test_damage_layers_and_resists()
	test_destroy()
	test_capacitor_curve()
	test_weapon_needs_lock()
	test_weapon_kills_stationary_target()
	test_ammo_reload()
	test_out_of_cap_stops_module()
	test_stopping_finishes_cycle()
	test_afterburner_speed()
	test_shield_booster()
	test_target_destroyed_stops_weapon()
	test_hull_bonuses()
	test_crew_traits()
	test_freed_targets_cleaned_up()
	for n in _made:
		if is_instance_valid(n): n.free()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


func ship(hull := "res://data/hulls/corvette.tres", mods: Array = []) -> Ship:
	var s := Ship.new()
	s.hull = load(hull)
	var fit: Array[ModuleData] = []
	for m in mods:
		fit.append(load(m))
	s.fit = fit
	s.rng.seed = 1
	_made.append(s)
	return s


func drone(pos := Vector2(1000, 0)) -> Ship:
	var d := ship("res://data/hulls/practice_drone.tres")
	d.position = pos
	return d


func run(ships: Array, seconds: float) -> void:
	for i in int(seconds / DT):
		for s in ships:
			s.step(DT)


func lock_now(s: Ship, t: Ship) -> void:
	s.lock(t)
	run([s], 30.0)


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1


func test_lock_time_formula() -> void:
	# 40000 / (600 * asinh(45)^2) = 40000 / (600 * 4.4999^2) ~= 3.29 s
	var t := Combat.lock_time(600.0, 45.0)
	check("lock time formula", absf(t - 3.29) < 0.02, "%.3f s" % t)
	check("big sig locks faster", Combat.lock_time(600, 220) < Combat.lock_time(600, 45))


func test_lock_completes_and_sets_active() -> void:
	var s := ship()
	var d := drone()
	s.lock(d)
	var expected := Combat.lock_time(s.hull.scan_resolution, d.hull.signature_radius)
	run([s], expected - 0.1)
	check("not locked before lock time", not s.is_locked(d) and s.is_locking(d), "progress %.2f" % s.lock_progress(d))
	run([s], 0.2)
	check("locked after lock time", s.is_locked(d) and s.active_target == d)


func test_lock_limits_and_range() -> void:
	var s := ship()
	for i in s.hull.max_locked_targets:
		s.lock(drone(Vector2(1000 + i * 100, 0)))
	check("max targets enforced", s.lock(drone()) != "")
	var s2 := ship()
	check("out of range refused", s2.lock(drone(Vector2(30000, 0))) != "")
	var near := drone(Vector2(1000, 0))
	lock_now(s2, near)
	near.position = Vector2(25000, 0)
	s2.step(DT)
	check("lock breaks out of range", not s2.is_locked(near) and s2.active_target == null)


func test_hit_chance_range() -> void:
	var w: WeaponData = load(AUTOCANNON)
	var s := ship()
	var d := drone(Vector2(w.optimal * 0.5, 0))
	check("inside optimal, no motion = 100%", is_equal_approx(Combat.hit_chance(w, s, d), 1.0))
	d.position = Vector2(s.radius + d.radius + w.optimal + w.falloff, 0)
	check("optimal + falloff = 50%", absf(Combat.hit_chance(w, s, d) - 0.5) < 0.001,
		"%.3f" % Combat.hit_chance(w, s, d))


func test_hit_chance_tracking() -> void:
	var w: WeaponData = load(AUTOCANNON)
	var s := ship()
	var d := drone(Vector2(500, 0))
	d.velocity = Vector2(0, 250)  # crossing at 250 m/s at 500 m: 0.5 rad/s
	var close := Combat.hit_chance(w, s, d)
	var laser_close := Combat.hit_chance(load(LASER), s, d)
	d.position = Vector2(5000, 0)
	d.velocity = Vector2(0, 250)
	var far_t := Combat.tracking_term(w, Combat.angular_velocity(s, d), d.hull.signature_radius)
	check("fast close orbit cuts autocannon hits", close < 0.6, "%.3f" % close)
	check("poor-tracking laser struggles more", laser_close < 0.3, "%.3f" % laser_close)
	check("same speed far away tracks easily", far_t < 0.1, "tracking term %.3f" % far_t)
	d.velocity = Vector2(250, 0)  # flying straight away: no angular velocity
	check("radial motion has no angular velocity", is_zero_approx(Combat.angular_velocity(s, d)))


func test_damage_layers_and_resists() -> void:
	var s := ship()  # shield 300 @20%, armor 250 @30%, hull 300 @0%
	s.apply_damage(100.0, "thermal")  # thermal: the layers' base resists (v2 types offset kinetic/EM)
	check("shield resist", is_equal_approx(s.shield, 220.0), "shield %.1f" % s.shield)
	s.apply_damage(300.0, "thermal")  # 220 shield eats 275 raw, 25 raw * 0.7 = 17.5 armor
	check("overflow to armor", is_zero_approx(s.shield) and is_equal_approx(s.armor, 232.5),
		"shield %.1f armor %.1f" % [s.shield, s.armor])
	s.apply_damage(400.0, "thermal")  # 232.5 armor eats 332.14 raw, 67.86 to hull
	check("overflow to structure", is_zero_approx(s.armor) and absf(s.structure - 232.14) < 0.1,
		"structure %.2f" % s.structure)


func test_destroy() -> void:
	var s := ship()
	var events := []
	s.destroyed.connect(func(x): events.append(x))
	s.apply_damage(10000.0)
	check("destroyed at 0 structure", not s.alive and events.size() == 1)
	s.apply_damage(10.0)
	check("destroyed only once", events.size() == 1)
	_made.erase(s)  # queue_free'd itself


func test_capacitor_curve() -> void:
	var peak := Combat.recharge_rate(25, 100, 60)
	check("cap peak at 25%", peak > Combat.recharge_rate(10, 100, 60) and peak > Combat.recharge_rate(50, 100, 60))
	var s := ship()
	s.capacitor = 0.0
	run([s], s.hull.capacitor_recharge_time)
	var frac := s.capacitor / s.max_capacitor()
	check("cap ~full after recharge time", frac > 0.97, "%.1f%%" % (frac * 100))


func test_weapon_needs_lock() -> void:
	var s := ship("res://data/hulls/corvette.tres", [AUTOCANNON])
	check("weapon refuses without target", s.modules[0].activate() != "" and not s.modules[0].active)


func test_weapon_kills_stationary_target() -> void:
	var s := ship("res://data/hulls/corvette.tres", [AUTOCANNON, LASER])
	var d := drone(Vector2(600, 0))
	var kills := []
	d.destroyed.connect(func(x): kills.append(x))
	lock_now(s, d)
	var shots := [0, 0]
	s.weapon_fired.connect(func(_a, _t, hit, _dmg): shots[0 if hit else 1] += 1)
	check("activate autocannon", s.modules[0].activate() == "")
	check("activate laser", s.modules[1].activate() == "")
	run([s, d], 60.0)
	check("stationary target killed", kills.size() == 1, "hits %d misses %d" % shots)
	check("weapons stop after kill", not s.modules[0].active and not s.modules[1].active)
	check("lock cleared after kill", s.locked.is_empty() and s.active_target == null)
	_made.erase(d)


func test_ammo_reload() -> void:
	var s := ship("res://data/hulls/corvette.tres", [AUTOCANNON])
	var d := drone(Vector2(600, 0))
	d.hull = d.hull.duplicate()
	d.hull.structure_hp = 1e9
	d.structure = 1e9
	lock_now(s, d)
	var w: WeaponData = s.modules[0].data
	var fired := [0]
	s.weapon_fired.connect(func(_a, _t, _h, _d): fired[0] += 1)
	s.modules[0].activate()
	run([s], w.magazine * w.cycle_time - 0.5)
	check("fires a full magazine", fired[0] == w.magazine and s.modules[0].ammo == 0, "fired %d" % fired[0])
	run([s], 1.0)
	check("reloads when empty", s.modules[0].is_reloading() and s.modules[0].active)
	run([s], w.reload_time + 0.1)
	check("resumes after reload", s.modules[0].ammo == w.magazine - 1 and fired[0] == w.magazine + 1, "fired %d ammo %d" % [fired[0], s.modules[0].ammo])


func test_out_of_cap_stops_module() -> void:
	var s := ship("res://data/hulls/corvette.tres", [BOOSTER])
	var h: ShipHull = s.hull.duplicate()
	h.capacitor_recharge_time = 600.0  # Slow regen, independent of the corvette's tuning.
	s.hull = h
	s.capacitor = s.modules[0].data.cap_use + 1.0  # One cycle, then too little regen for a second.
	s.shield = 0.0
	var reasons := []
	s.module_failed.connect(func(_m, r): reasons.append(r))
	s.modules[0].activate()
	run([s], 3.5)
	check("booster stops when cap runs out", not s.modules[0].active and reasons.has("Out of capacitor"), str(reasons))


func test_stopping_finishes_cycle() -> void:
	var s := ship("res://data/hulls/corvette.tres", [AB])
	s.modules[0].activate()
	run([s], 1.0)
	s.modules[0].toggle()
	check("still active while stopping", s.modules[0].active and s.modules[0].stopping)
	run([s], 4.1)
	check("off at cycle end", not s.modules[0].active)


func test_afterburner_speed() -> void:
	var s := ship("res://data/hulls/corvette.tres", [AB])
	s.cmd_move_to(Vector2(1e6, 0))
	s.modules[0].activate()
	run([s], 20.0)
	var expect: float = s.hull.max_speed * (s.modules[0].data as PropulsionData).speed_multiplier
	check("afterburner raises speed", absf(s.velocity.length() - expect) < 2.0, "%.0f m/s" % s.velocity.length())


func test_shield_booster() -> void:
	var s := ship("res://data/hulls/corvette.tres", [BOOSTER])
	s.shield = 100.0
	s.modules[0].activate()
	var amount: float = (s.modules[0].data as ShieldBoosterData).amount
	check("booster repairs at cycle start", is_equal_approx(s.shield, 100.0 + amount), "shield %.1f" % s.shield)


func test_target_destroyed_stops_weapon() -> void:
	var s := ship("res://data/hulls/corvette.tres", [LASER])
	var d := drone(Vector2(600, 0))
	lock_now(s, d)
	s.modules[0].activate()
	d.destroy()
	s.step(DT)
	check("dead target unlocks and stops weapon", not s.modules[0].active and s.locked.is_empty())
	_made.erase(d)


func test_freed_targets_cleaned_up() -> void:
	var s := ship("res://data/hulls/corvette.tres", [LASER])
	var a := drone(Vector2(600, 0))
	var b := drone(Vector2(700, 0))
	lock_now(s, a)
	s.lock(b)  # b still locking when freed
	s.modules[0].activate()
	_made.erase(a)
	_made.erase(b)
	a.free()
	b.free()
	s.step(DT)
	check("freed targets dropped without errors", s.locked.is_empty() and s.locking.is_empty()
		and s.active_target == null and not s.modules[0].active)


## Deadreach site crews (balance crew_traits): linked hulls share damage; leeching guns drain capacitor.
func test_hull_bonuses() -> void:
	var fr: ShipHull = load("res://data/hulls/patrol_frigate.tres")
	var st: ShipHull = load("res://data/hulls/striker.tres")
	var ac: WeaponData = load("res://data/modules/light_autocannon.tres")
	var la: WeaponData = load("res://data/modules/light_pulse_laser.tres")
	check("Frigate: autocannon + drone bonus, fastest player hull", fr.bonus("autocannon_damage") > 0.0 and fr.bonus("drone_damage") > 0.0 and fr.max_speed > st.max_speed)
	# Tracking bonus: same orbit, the Striker hits more often with lasers than an unbonused hull.
	var tgt := Ship.new(); tgt.hull = load("res://data/hulls/raider.tres"); tgt.position = Vector2(1000, 0); tgt.velocity = Vector2(0, 300); _made.append(tgt)
	var a := Ship.new(); a.hull = st; _made.append(a)
	var plain: ShipHull = st.duplicate(); plain.bonuses = {}
	var b := Ship.new(); b.hull = plain; _made.append(b)
	check("Striker laser tracking bonus raises hit chance", Combat.hit_chance(la, a, tgt) > Combat.hit_chance(la, b, tgt) + 0.05, "%.2f vs %.2f" % [Combat.hit_chance(la, a, tgt), Combat.hit_chance(la, b, tgt)])
	check("no bonus for the other family", is_equal_approx(Combat.hit_chance(ac, a, tgt), Combat.hit_chance(ac, b, tgt)))
	# Range matters: autocannons fall off fast; lasers reach.
	tgt.velocity = Vector2.ZERO; tgt.position = Vector2(4000, 0)
	check("at 4 km: lasers hit, autocannons mostly miss", Combat.hit_chance(la, b, tgt) > 0.6 and Combat.hit_chance(ac, b, tgt) < 0.3, "%.2f / %.2f" % [Combat.hit_chance(la, b, tgt), Combat.hit_chance(ac, b, tgt)])


func test_crew_traits() -> void:
	var hull: ShipHull = load("res://data/hulls/raider.tres")
	var g: Array = []
	var a := Ship.new(); a.hull = hull; _made.append(a)
	var b := Ship.new(); b.hull = hull; b.position = Vector2(2000, 0); _made.append(b)
	var far := Ship.new(); far.hull = hull; far.position = Vector2(20000, 0); _made.append(far)
	for s in [a, b, far]:
		g.append(s); s.link_group = g; s.link_share = 1.0; s.link_range = 6000.0
	var sh := a.shield
	var k := 1.0 - hull.resist("shield", "kinetic")
	a.apply_damage(100.0)
	check("linked crew: a hit is split over crewmates in range", is_equal_approx(sh - a.shield, 50.0 * k) and is_equal_approx(sh - b.shield, 50.0 * k), "%.1f / %.1f" % [sh - a.shield, sh - b.shield])
	check("linked crew: out-of-range crewmates take none", far.shield == sh)
	b.destroy()
	a.apply_damage(40.0)
	check("linked crew: dead crewmates don't share", is_equal_approx(sh - 90.0 * k - a.shield, 0.0))
	var shooter := Ship.new(); shooter.hull = hull; shooter.cap_leech = 0.2; _made.append(shooter)
	var t := Ship.new(); t.hull = load("res://data/hulls/patrol_frigate.tres"); t.position = Vector2(500, 0); _made.append(t)
	var w: WeaponData = load(AUTOCANNON)
	var cap := t.capacitor
	var hits := 0
	for i in 200:
		var before := t.capacitor
		shooter.fire_weapon(w, t)
		if t.capacitor < before: hits += 1
	check("leech: hits drain a share of the current capacitor", hits > 0 and t.capacitor < cap * 0.5, "%d hits, cap %.0f / %.0f" % [hits, t.capacitor, cap])
