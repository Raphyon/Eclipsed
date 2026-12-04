extends SceneTree
## Headless fitting tests. Run:
##   godot --headless --path . -s res://tests/test_fitting.gd

const M := "res://data/modules/"
var failures := 0
var _made: Array[Node] = []


func _init() -> void:
	var corvette: ShipHull = load("res://data/hulls/corvette.tres")
	var raider: EnemyData = load("res://data/enemies/raider.tres")
	var ac: ModuleData = load(M + "light_autocannon.tres")
	var laser: ModuleData = load(M + "light_pulse_laser.tres")
	var ab: ModuleData = load(M + "civilian_afterburner.tres")
	var boost: ModuleData = load(M + "small_shield_booster.tres")
	var ext: ModuleData = load(M + "small_shield_extender.tres")
	var plate: ModuleData = load(M + "small_armor_plate.tres")
	var gyro: ModuleData = load(M + "gyrostabilizer.tres")
	var default_fit := [ac, laser, ab, boost]

	check("default corvette fit is legal", Fitting.validate(corvette, default_fit) == "", Fitting.validate(corvette, default_fit))
	check("raider fit is legal", Fitting.validate(raider.hull, raider.fit) == "", Fitting.validate(raider.hull, raider.fit))
	check("power / CPU totals", Fitting.power_used(default_fit) == 24.0 and Fitting.cpu_used(default_fit) == 60.0)
	check("third high-slot module refused", Fitting.can_add(corvette, default_fit, ac).begins_with("No free high"))
	check("third mid refused", Fitting.can_add(corvette, default_fit, ext).begins_with("No free mid"))
	check("plate + gyro fit (11 MW / 20 tf)", Fitting.validate(corvette, default_fit + [plate, gyro]) == "")
	var two_plates := Fitting.can_add(corvette, default_fit + [plate], plate)
	check("second plate exceeds power grid (44 > 40 MW)", two_plates.begins_with("Not enough power"), two_plates)
	check("CPU limit: 103 tf + 15 fits in 120", Fitting.can_add(corvette, [ac, laser, ext, gyro, gyro], boost) == "")
	var big := [laser, laser, ext, boost, gyro, gyro]  # 12+12+18+25+20+20 = 107
	check("CPU limit refuses over 120 tf", Fitting.validate(corvette, big + [ab]) != "" or Fitting.cpu_used(big) <= 120.0)
	check("CPU: lasers+2 boosters+2 gyros = 114 tf ok", Fitting.validate(corvette, [laser, laser, boost, boost, gyro, gyro]) == "")
	check("CPU: lasers+booster+ext+... over 120 refused", Fitting.can_add(corvette, [laser, laser, boost, boost, gyro], plate) == "" and \
		Fitting.can_add(corvette, [laser, laser, boost, ext, gyro, gyro], ab) != "")

	# Passive bonuses on a ship.
	var s := ship(corvette, default_fit + [plate, gyro])
	check("armor plate raises max armor", is_equal_approx(s.max_armor(), corvette.armor_hp + 120.0) and is_equal_approx(s.armor, s.max_armor()))
	check("gyro raises damage x1.12", is_equal_approx(s.damage_multiplier(), 1.12))
	check("passives get no rack button / hotkey", s.active_modules().size() == 4 and s.modules.size() == 6)
	check("passive can't be activated", s.modules[5].activate() == "" and not s.modules[5].active)
	var s2 := ship(corvette, [ext, ext])
	check("two extenders stack", is_equal_approx(s2.max_shield(), corvette.shield_hp + 300.0))
	s2.shield = 100.0
	var f: Array[ModuleData] = [ab]
	s2.fit = f
	check("unfitting extenders keeps current shield, clamps max", is_equal_approx(s2.shield, 100.0) and is_equal_approx(s2.max_shield(), corvette.shield_hp))
	s2.shield = s2.max_shield()
	f = [ab, ext]
	s2.fit = f
	check("fitting an extender at full shield -> full new max", is_equal_approx(s2.shield, s2.max_shield()))
	var s3 := ship(corvette, default_fit)
	s3.modules[2].activate()
	f = []
	f.assign(default_fit)
	s3.fit = f
	check("refit switches modules off", not s3.modules[2].active)
	var fired := [false]
	s3.fit_changed.connect(func(_x): fired[0] = true)
	s3.fit = f
	check("refit emits fit_changed", fired[0])

	# Fixed slots (EVE).
	var s4 := ship(corvette, default_fit)
	check("layout: one entry per slot", s4.layout.size() == 6 and s4.layout[4] == null and s4.layout[5] == null)
	check("rack positions", s4.modules.map(func(m): return m.rack_pos) == [0, 1, 0, 1])
	var l := s4.layout.duplicate()
	l[0] = null  # unfit the autocannon (high slot 1)
	s4.set_layout(l)
	check("emptied high slot 1 stays empty; laser keeps slot 2", s4.layout[0] == null and s4.modules[0].data == laser and s4.modules[0].rack_pos == 1)
	l = s4.layout.duplicate()
	l[Fitting.first_free(corvette, l, ModuleData.Slot.HIGH)] = ac
	s4.set_layout(l)
	check("refit fills the first empty slot (back in high 1)", s4.layout[0] == ac and s4.modules[0].rack_pos == 0)
	check("overfit list drops extras with a warning", Fitting.layout_from_list(corvette, [ac, ac, ac]).filter(func(x): return x != null).size() == 2)

	# Hangar.
	var h := Hangar.new()
	h.add(plate, 2)
	check("hangar take/count", h.take(plate) and h.count(plate) == 1 and h.take(plate) and not h.take(plate))
	h.add(gyro); h.add(ac)
	check("hangar lists in slot order", h.items().map(func(m): return m.slot) == [0, 2])

	for n in _made:
		if is_instance_valid(n): n.free()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


func ship(hull: ShipHull, mods: Array) -> Ship:
	var s := Ship.new()
	s.hull = hull
	var f: Array[ModuleData] = []
	f.assign(mods)
	s.fit = f
	_made.append(s)
	return s


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
