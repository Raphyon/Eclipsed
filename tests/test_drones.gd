extends SceneTree
## Headless drone / wingman tests. Run:
##   godot --headless --path . -s res://tests/test_drones.gd

const DT := 1.0 / 60.0
var failures := 0
var ships: Array = []
var _made: Array[Node] = []
var drone_data: DroneData


func _init() -> void:
	drone_data = load("res://data/drones/light_combat_drone.tres")
	test_drone_attacks_and_returns()
	test_wingman_follows_and_attacks_your_target()
	test_raider_switches_to_attacking_drone()
	test_wingman_keeps_up()
	for n in _made:
		if is_instance_valid(n): n.free()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: failures += 1


func make(hull: ShipHull, fit: Array, pos: Vector2) -> Ship:
	var s := Ship.new()
	s.hull = hull
	var f: Array[ModuleData] = []
	f.assign(fit)
	s.fit = f
	s.position = pos
	s.rng.seed = ships.size() + 1
	ships.append(s)
	_made.append(s)
	return s


func companion(s: Ship, kind: CompanionAI.Kind, owner: Ship) -> CompanionAI:
	var ai := CompanionAI.new()
	ai.kind = kind
	ai.owner_ship = owner
	s.add_child(ai)
	s.friendly = true
	return ai


func run(seconds: float) -> void:
	for i in int(seconds / DT):
		for s in ships.duplicate():
			if not is_instance_valid(s) or not s.alive: continue
			for c in s.get_children():
				if c.has_method("think"): c.think(DT)
			s.step(DT)


func test_drone_attacks_and_returns() -> void:
	ships.clear()
	var player := make(load("res://data/hulls/corvette.tres"), [], Vector2.ZERO)
	player.friendly = true
	var target := make(load("res://data/hulls/practice_drone.tres"), [], Vector2(3000, 0))
	var d := make(drone_data.hull, [drone_data.weapon], Vector2(50, 0))
	var ai := companion(d, CompanionAI.Kind.DRONE, player)
	run(3.0)
	check("idle drone orbits its owner", d.order == Ship.Order.ORBIT and d.order_target == player and d.surface_distance_to(player) < 900)
	ai.attack(target)
	var hp := target.shield + target.armor + target.structure
	run(15.0)
	check("drone locks and damages the target", d.is_locked(target) and target.shield + target.armor + target.structure < hp,
		"%.0f -> %.0f" % [hp, target.shield + target.armor + target.structure])
	check("drone orbits close to its target", d.surface_distance_to(target) < 900)
	var scooped := []
	ai.returned.connect(func(x): scooped.append(x))
	ai.return_to_bay()
	run(15.0)
	check("return: stops firing, flies home, asks to be scooped", scooped.size() > 0 and not d.modules[0].active and d.locked.is_empty())


func test_wingman_follows_and_attacks_your_target() -> void:
	ships.clear()
	var player := make(load("res://data/hulls/corvette.tres"), [], Vector2.ZERO)
	player.friendly = true
	var gun: EnemyData = load("res://data/wingmen/hired_gun.tres")
	var w := make(gun.hull, gun.fit, Vector2(300, 300))
	companion(w, CompanionAI.Kind.WINGMAN, player)
	var target := make(load("res://data/hulls/practice_drone.tres"), [], Vector2(4000, 0))
	run(5.0)
	check("wingman flies in formation with nothing targeted", w.order == Ship.Order.FORMATION and w.order_target == player)
	player.lock(target)
	run(10.0)
	check("wingman attacks your active target", w.is_locked(target) and w.modules[0].active and w.modules[0].target == target)
	check("in a fight it flies its own ship: orbits the target at its own range", w.order == Ship.Order.ORBIT and w.order_target == target)
	player.unlock(target)
	run(1.0)
	check("unlock -> wingman stops and rejoins formation", not w.modules[0].active and w.order_target == player)


func test_raider_switches_to_attacking_drone() -> void:
	ships.clear()
	var player := make(load("res://data/hulls/corvette.tres"), [], Vector2(8000, 0))
	player.friendly = true
	var raider_data: EnemyData = load("res://data/enemies/raider.tres")
	var r := make(raider_data.hull, raider_data.fit, Vector2.ZERO)
	r.hostile = true
	var eai := EnemyAI.new()
	eai.data = raider_data
	eai.get_player = func(): return player
	eai.switch_chance = 1.0
	r.add_child(eai)
	r.attacked.connect(eai._on_attacked)
	run(12.0)
	check("raider engages the player", eai.state == EnemyAI.State.ENGAGE and eai.target == player)
	var d := make(drone_data.hull, [drone_data.weapon], r.position + Vector2(400, 0))
	var ai := companion(d, CompanionAI.Kind.DRONE, player)
	ai.attack(r)
	run(12.0)  # Small drones take a while to lock (low signature).
	check("raider turns on the drone shooting it", eai.target == d and r.is_locked(d), "target %s" % (eai.target.display_name if eai.target else "none"))
	d.destroy()
	_made.erase(d)
	run(2.0)
	check("drone dead -> raider goes back to the player", eai.target == player)


func test_wingman_keeps_up() -> void:
	ships.clear()
	var player := make(load("res://data/hulls/corvette.tres"), [load("res://data/modules/civilian_afterburner.tres")], Vector2.ZERO)
	player.friendly = true
	var gun: EnemyData = load("res://data/wingmen/hired_gun.tres")
	var w := make(gun.hull, gun.fit, Vector2(-350, -350))
	var ai := companion(w, CompanionAI.Kind.WINGMAN, player)
	ai.formation_offset = Vector2(-350, -350)  # arrowhead, left wing
	run(2.0)
	player.cmd_move_to(Vector2(18000, 6000))
	player.modules[0].activate()  # player burns with the afterburner
	var worst := 0.0
	var local := Vector2.ZERO
	for i in 40:
		run(1.0)
		worst = maxf(worst, w.position.distance_to(w.formation_point()))
		if i == 25: local = (w.position - player.position).rotated(-player.rotation)  # mid-burn
	check("wingman stays near its wing spot while you burn", worst < 800.0, "worst %.0f m off spot" % worst)
	check("mid-burn it holds the arrowhead spot (behind-left, 45 deg)", local.distance_to(Vector2(-350, -350)) < 150, "local %s" % local)
	run(30.0)
	check("you stop -> it stops beside you", w.velocity.length() < 5 and w.position.distance_to(w.formation_point()) < 50, "%.0f m off spot" % w.position.distance_to(w.formation_point()))
	check("afterburner off once in position", not w.modules.any(func(m): return m.data is PropulsionData and m.active and not m.stopping))
