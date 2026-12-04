extends SceneTree
## Headless enemy AI + combat site tests. Run:
##   godot --headless --path . -s res://tests/test_ai.gd

const DT := 1.0 / 60.0
const RAIDER := "res://data/enemies/raider.tres"
const PLAYER_FIT := ["res://data/modules/light_autocannon.tres", "res://data/modules/light_pulse_laser.tres",
	"res://data/modules/civilian_afterburner.tres", "res://data/modules/small_shield_booster.tres"]
var failures := 0
var player: Ship
var site: CombatSite
var ships: Array = []
var _made: Array[Node] = []
var stats := {}


func _init() -> void:
	test_site_spawns_when_player_comes_close()
	test_idle_until_in_range()
	test_aggro_range_engages_and_shoots()
	test_orbits_at_preferred_range()
	test_shooting_one_pulls_whole_site()
	test_leash_returns_home()
	test_player_death_returns_home()
	test_waves_and_clear()
	test_balance_probe()
	for n in _made:
		if is_instance_valid(n): n.free()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1


## Fresh world: a player far away and a site at the origin with one wave of `n`.
func setup(n := 2, waves := PackedInt32Array([2])) -> void:
	ships.clear()
	player = Ship.new()
	player.hull = load("res://data/hulls/corvette.tres")
	var f: Array[ModuleData] = []
	for p in PLAYER_FIT: f.append(load(p))
	player.fit = f
	player.position = Vector2(40000, 0)
	player.rng.seed = 7
	player.friendly = true
	ships.append(player)
	_made.append(player)
	site = CombatSite.new()
	site.enemy = load(RAIDER)
	site.waves = waves if waves.size() > 0 else PackedInt32Array([n])
	site.wave_delay = 2.0
	site.reset_time = 5.0
	site.spawner = func(data: EnemyData, pos: Vector2, home: CombatSite) -> Ship:
		var e := Ship.new()
		e.hull = data.hull
		e.fit = data.fit
		e.hostile = true
		e.position = pos
		e.rng.seed = ships.size()
		var ai := EnemyAI.new()
		ai.data = data
		ai.home = home
		ai.get_player = func(): return player
		e.add_child(ai)
		e.attacked.connect(ai._on_attacked)  # _ready doesn't run outside the tree.
		ships.append(e)
		_made.append(e)
		return e
	site.get_player = func(): return player
	site.trigger_range = 1e9  # Most tests want the raiders there from the start.
	_made.append(site)
	site.start()
	site.tick(0.0)


func enemies() -> Array:
	return ships.filter(func(s): return s != player and is_instance_valid(s) and s.alive)


func ai(e: Ship) -> EnemyAI:
	return e.get_child(0) as EnemyAI


func run(seconds: float) -> void:
	for i in int(seconds / DT):
		for s in ships.duplicate():
			if not is_instance_valid(s) or not s.alive:
				continue
			for c in s.get_children():
				if c is EnemyAI: c.think(DT)
			s.step(DT)
		site.tick(DT)


func test_site_spawns_when_player_comes_close() -> void:
	setup()
	site.trigger_range = 10000.0
	for e in enemies(): e.free()
	ships = ships.filter(func(x): return is_instance_valid(x))
	site.start()  # re-arm, empty
	player.position = Vector2(25000, 0)
	run(5.0)
	check("site stays empty while you're 25 km away", enemies().is_empty() and not site.is_triggered())
	player.position = Vector2(9500, 0)
	run(0.1)
	check("comes within 10 km: wave 1 spawns", enemies().size() == 2 and site.is_triggered())
	run(10.0)
	check("and they engage straight away", enemies().all(func(e): return ai(e).state == EnemyAI.State.ENGAGE))


func test_idle_until_in_range() -> void:
	setup()
	run(20.0)
	var es := enemies()
	var ok := es.size() == 2 and es.all(func(e): return ai(e).state == EnemyAI.State.IDLE and e.position.length() < 4000 and e.locked.is_empty())
	check("raiders idle near site while player is far", ok)


func test_aggro_range_engages_and_shoots() -> void:
	setup()
	player.position = Vector2(9000, 0)  # inside 12 km aggro
	var hp := player.shield + player.armor + player.structure
	run(30.0)
	var es := enemies()
	check("raiders engage inside aggro range", es.all(func(e): return ai(e).state == EnemyAI.State.ENGAGE))
	check("raiders lock the player", es.all(func(e): return e.is_locked(player)))
	var after := player.shield + player.armor + player.structure
	check("raiders damage the player", after < hp, "%.0f -> %.0f HP" % [hp, after])


func test_orbits_at_preferred_range() -> void:
	setup(1, PackedInt32Array([1]))
	player.position = Vector2(5000, 0)
	run(40.0)
	var e: Ship = enemies()[0]
	var d := e.surface_distance_to(player)
	var want: float = ai(e).data.orbit_range
	check("raider orbits at its preferred range", e.order == Ship.Order.ORBIT and absf(d - want) < want * 0.25, "%.0f m (wants %.0f)" % [d, want])


func test_shooting_one_pulls_whole_site() -> void:
	setup(3, PackedInt32Array([3]))
	run(5.0)
	var es := enemies()
	# Player sits outside aggro range and shoots one raider.
	player.position = es[0].position + Vector2(14000, 0)
	es[0].attacked.emit(player)
	run(0.1)
	check("one raider attacked -> whole site engages", enemies().all(func(e): return ai(e).state == EnemyAI.State.ENGAGE))


func test_leash_returns_home() -> void:
	setup()
	player.position = Vector2(8000, 0)
	run(10.0)
	player.position = Vector2(60000, 0)  # run away (teleport for the test)
	run(5.0)
	var states := enemies().map(func(e): return ai(e).state)
	check("raiders give up past the leash", states.all(func(s): return s != EnemyAI.State.ENGAGE), str(states))
	check("they unlock when giving up", enemies().all(func(e): return e.locked.is_empty() and e.locking.is_empty()))
	run(120.0)
	check("then go home and idle", enemies().all(func(e): return ai(e).state == EnemyAI.State.IDLE and e.position.length() < 4000))


func test_player_death_returns_home() -> void:
	setup()
	player.position = Vector2(6000, 0)
	run(15.0)
	player.destroy()
	_made.erase(player)
	run(1.0)
	check("player dead -> raiders stop fighting", enemies().all(func(e): return ai(e).state != EnemyAI.State.ENGAGE and not e.modules[0].active))


func test_waves_and_clear() -> void:
	setup(0, PackedInt32Array([2, 3]))
	var events := []
	site.wave_started.connect(func(_s, w, c): events.append("wave %d (%d)" % [w, c]))
	site.cleared.connect(func(_s): events.append("cleared"))
	site.reset.connect(func(_s): events.append("reset"))
	player.position = Vector2(8000, 0)
	run(3.0)
	for e in enemies(): e.destroy()
	run(1.0)
	check("next wave waits for its delay", enemies().is_empty())
	run(1.5)
	var w2 := enemies()
	check("wave 2 spawns 3", w2.size() == 3, str(events))
	run(0.1)
	check("wave 2 joins the fight at once", w2.all(func(e): return ai(e).state == EnemyAI.State.ENGAGE))
	for e in w2: e.destroy()
	run(0.5)
	check("site cleared after last wave", site.is_cleared and events.has("cleared"))
	run(6.0)
	check("site resets after reset_time", events.has("reset") and enemies().size() == 2, str(events))


## Not a pass/fail balance test: prints how a straightforward fight goes so the numbers
## can be tuned. Player orbits the nearest raider at 1,000 m with everything running.
func test_balance_probe() -> void:
	for n in [1, 2, 3]:
		setup(n, PackedInt32Array([n]))
		player.position = Vector2(4000, 0)
		var t := 0.0
		var kills := 0
		stats = {"ph": 0, "ps": 0, "rh": 0, "rs": 0, "boosts": 0}
		player.weapon_fired.connect(func(_a, _b, hit, _d): stats.ps += 1; stats.ph += int(hit))
		for e in enemies():
			e.weapon_fired.connect(func(_a, _b, hit, _d): stats.rs += 1; stats.rh += int(hit))
		while t < 300.0 and player.alive and not enemies().is_empty():
			var es := enemies()
			es.sort_custom(func(a, b): return player.surface_distance_to(a) < player.surface_distance_to(b))
			var tgt: Ship = es[0]
			if player.order_target != tgt:
				player.cmd_orbit(tgt, 1000.0)
			if not player.is_locked(tgt) and not player.is_locking(tgt):
				player.lock(tgt)
			if player.is_locked(tgt):
				player.set_active_target(tgt)
				for i in 2:
					if not player.modules[i].active: player.modules[i].activate()
			var boost := player.modules[3]
			if not boost.active and player.shield < player.max_shield() * 0.6: boost.activate()
			var before := es.size()
			run(0.5)
			kills += before - enemies().size()
			t += 0.5
		var hp := player.shield + player.armor + player.structure if player.alive else 0.0
		print("PROBE    player shots hit %d/%d   raider shots hit %d/%d   raider boosts %d" % [stats.ph, stats.ps, stats.rh, stats.rs, stats.boosts])
		print("PROBE  vs %d raider(s): %s after %.0f s, %d killed, player HP left %.0f / 850" % [
			n, "WON" if player.alive and enemies().is_empty() else ("DIED" if not player.alive else "timeout"), t, kills, hp])
		if not player.alive: _made.erase(player)
