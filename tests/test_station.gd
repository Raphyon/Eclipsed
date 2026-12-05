extends SceneTree
## Headless step-6 tests: profile/save, insurance, civilian fit, ammo, cargo, wrecks.
##   godot --headless --path . -s res://tests/test_station.gd

const DT := 1.0 / 60.0
const SAVE := "user://test_save.json"
var failures := 0
var _made: Array[Node] = []


func _init() -> void:
	var frigate: ShipHull = load("res://data/hulls/patrol_frigate.tres")
	var corvette: ShipHull = load("res://data/hulls/corvette.tres")

	# Profile + save round trip.
	var p := PlayerProfile.new()
	p.new_game()
	check("new game: only the free corvette, and you're in it (story overview)", p.ships.size() == 1 and p.active == 0 and p.has_free_corvette())
	check("new game: 10k and an empty hangar (gear is earned)", p.wallet == 10000.0 and p.hangar.to_dict().is_empty())
	# The rest of these tests use a bought, fitted Patrol Frigate as ship 0.
	var fr := PlayerProfile._record("Patrol Frigate", "res://data/hulls/patrol_frigate.tres",
		["res://data/modules/light_autocannon.tres", "res://data/modules/light_pulse_laser.tres",
		"res://data/modules/civilian_afterburner.tres", "res://data/modules/small_shield_booster.tres"], 2)
	fr.cargo = {PlayerProfile.AMMO_AC: 400, PlayerProfile.AMMO_LASER: 400}
	p.ships.insert(0, fr)
	var s := PlayerProfile.ship_from_record(p.ships[0])
	_made.append(s)
	s.cargo_take(PlayerProfile.AMMO_AC, 100)
	s.drone_bay[0].armor = 3.0
	p.ships[0] = PlayerProfile.record_from_ship(s)
	p.wallet = 12345.0
	p.hangar.add(load("res://data/modules/gyrostabilizer.tres"), 5)
	check("save writes a file", p.save(SAVE))
	var q := PlayerProfile.new()
	check("load reads it back", q.load_from(SAVE))
	var s2 := PlayerProfile.ship_from_record(q.ships[0])
	_made.append(s2)
	check("wallet, hangar, ships survive", q.wallet == 12345.0 and q.hangar.count(load("res://data/modules/gyrostabilizer.tres")) == 5 and q.ships.size() == 2)
	var legacy := PlayerProfile.new()
	legacy.from_dict({"standings": {"haven_authority": 2.5, "ashen_raiders": -1.0, "haulers_guild": -3.0}})
	check("old saves: faction ids migrate, Haulers Guild dropped", legacy.standing(Factions.CONCORD) == 2.5 and legacy.standing(Factions.TITHE) == -1.0 and legacy.standings.size() == 2)
	check("fit layout survives (fixed slots)", s2.layout.map(func(m): return m.resource_path if m else "") == s.layout.map(func(m): return m.resource_path if m else ""))
	check("cargo + drone damage survive", s2.cargo_count(PlayerProfile.AMMO_AC) == 300 and is_equal_approx(s2.drone_bay[0].armor, 3.0))
	check("no save -> load_from false", not PlayerProfile.new().load_from("user://does_not_exist.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

	# Insurance: hull only, half value; free hull pays nothing.
	check("frigate loss pays 200,000", PlayerProfile.insurance_payout(frigate) == 200000.0)
	check("corvette loss pays 0", PlayerProfile.insurance_payout(corvette) == 0.0)

	# Free corvette.
	var c := PlayerProfile.ship_from_record(PlayerProfile.free_corvette_record())
	_made.append(c)
	var names := c.fit.map(func(m): return m.display_name)
	check("free corvette: full civilian fit", names == ["Civilian Autocannon", "Civilian Autocannon", "Civilian Afterburner", "Civilian Shield Booster", "Civilian Armor Repairer"], str(names))
	check("free corvette fit is legal", Fitting.validate(corvette, c.fit) == "")
	check("corvette has no drone bay", corvette.drone_bay == 0 and corvette.max_active_drones == 0)
	check("civilian guns need no ammo", not c.modules[0].uses_ammo())
	check("civilian armor repairer repairs", _repairs(c))

	# Ammo from cargo (player ships).
	var f := PlayerProfile.ship_from_record(p.ships[0])
	_made.append(f)
	f.infinite_ammo = false
	for m in f.modules: if m.uses_ammo(): m.ammo = 0
	check("light weapons use ammo", f.modules[0].uses_ammo() and f.modules[1].uses_ammo())
	var before := f.cargo_count(PlayerProfile.AMMO_AC)
	f.load_magazines()
	check("undock loads magazines from cargo", f.modules[0].ammo == 40 and f.cargo_count(PlayerProfile.AMMO_AC) == before - 40)
	f.cargo.erase(PlayerProfile.AMMO_AC)
	var t := Ship.new(); t.hull = load("res://data/hulls/practice_drone.tres"); t.position = Vector2(500, 0); _made.append(t)
	t.structure = 1e9
	f.lock(t)
	for i in 600: f.step(DT)
	var reasons := []
	f.module_failed.connect(func(_m, r): reasons.append(r))
	f.modules[0].activate()
	for i in int(120 / DT): f.step(DT)
	check("magazine runs dry, no ammo in cargo -> weapon stops", not f.modules[0].active and reasons.any(func(r): return r.begins_with("Out of ammo")), str(reasons))

	# Cargo volume.
	var v := Ship.new(); v.hull = corvette; _made.append(v)
	check("modules take 5 m3: corvette fits 8", v.cargo_add("res://data/modules/gyrostabilizer.tres", 20) == 8)
	check("charges take 0.01 m3", v.cargo_take("res://data/modules/gyrostabilizer.tres", 1) == 1 and v.cargo_add(PlayerProfile.AMMO_AC, 1000) == 500)

	# Wreck drops.
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	var entries := []
	for i in 400: entries.append(["res://data/modules/gyrostabilizer.tres", 1])
	var w := Wreck.roll_contents(entries, 0.5, rng)
	check("about half the items drop", absi(w.values()[0] - 200) < 40, str(w))

	_test_raider_salvages_wreck()

	for n in _made:
		if is_instance_valid(n): n.free()
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


func _repairs(s: Ship) -> bool:
	s.armor = 10.0
	for m in s.modules:
		if m.data is ArmorRepairerData:
			m.activate()
			return s.armor > 10.0
	return false


func _test_raider_salvages_wreck() -> void:
	var data: EnemyData = load("res://data/enemies/raider.tres")
	var home := CombatSite.new(); _made.append(home)
	var r := Ship.new(); r.hull = data.hull; r.fit = data.fit; r.hostile = true; _made.append(r)
	var ai := EnemyAI.new(); ai.data = data; ai.home = home; ai.get_player = func(): return null
	r.add_child(ai)
	var w := Wreck.new(); w.position = Vector2(3000, 0); w.owner_is_player = true; w.contents = {"res://data/modules/gyrostabilizer.tres": 1}
	_made.append(w)
	ai.get_wrecks = func(): return [w] if is_instance_valid(w) and not w.contents.is_empty() else []
	var taken := []
	ai.wreck_taken.connect(func(_a, _w, destroyed): taken.append(destroyed))
	for i in int(60 / DT):
		ai.think(DT); r.step(DT)
	check("idle raider flies to your wreck and loots / destroys it", taken.size() == 1 and w.contents.is_empty(), str(taken))
	_made.erase(w)


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: failures += 1
