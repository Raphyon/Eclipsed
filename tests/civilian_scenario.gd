extends Node
## Concord civilians (build 12.4 fix): one fixed Concord penalty per incident, only the player's own
## weapons count, floored above service refusal; service refusal never blocks Reyne, the arc or
## jobs. Bot check: M2 fought by lazy / optimal pilots (alone, and with wingman + drones) with the
## Haven civilian hauler parked in the crossfire must never cause an incident.
##   godot --headless --path . res://tests/civilian_scenario.tscn [-- runs=N]
const SAVE := "user://civilian_scenario_save.json"
const DT := 1.0 / 60.0
var v: SystemView
var fails := 0
var runs := 4
func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("runs="): runs = int(a.substr(5))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	v = load("res://scenes/main.tscn").instantiate(); v.save_path = SAVE; add_child(v)
	run.call_deferred()
func check(name: String, ok: bool, d := ""):
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, d])
	if not ok: fails += 1
func frames(n: int): for i in n: await get_tree().physics_frame
func r() -> MissionRunner: return v.missions
func C() -> float: return v.profile.standing(Factions.CONCORD)
func hauler() -> Ship:
	for c in v.world.get_children():
		if c is Ship and c.alive and c.display_name == "Civilian Hauler": return c
	return null
func go_near(pos: Vector2, off := Vector2(3000, 0)):
	v.player.position = pos + off; v.player.velocity = Vector2.ZERO; v.player.cmd_stop()
	await frames(3)
func dock_now():
	await go_near(v.station.position, Vector2(500, 0))
	v.dock(); await frames(3)
## Ambient traffic (14.1) in the fight: park every group, then keep one hauler and the patrol
## ships inside the crossfire. Counts hits on them by wingmen / drones (must stay 0).
var helper_hits := 0
func park_traffic():
	for g in v.ambient.groups:
		g.plan = [{"wait": 1e9}]; g.issued = false
		for s in g.ships:
			if is_instance_valid(s) and not s.has_meta("watched"):
				s.set_meta("watched", true)
				s.attacked.connect(func(by): if by and by.friendly and by != v.player: helper_hits += 1)
func crossfire(rng: RandomNumberGenerator):
	var h := hauler()
	for s in v.world.get_children():
		if s is Ship and s.alive and (s == h or s.ambient == "patrol") and s.position.distance_to(v.player.position) > 1500.0:
			s.in_warp = false; s.cmd_stop()
			s.position = v.player.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(300.0, 1200.0)
func incidents() -> int:
	return FileAccess.get_file_as_string(v.telemetry.path).count("\"civilian_incident\"")


func run():
	await frames(5)
	var b := Balance.d()
	r().skip_tutorial(); await frames(2)
	v.undock(); await frames(3)
	var h := hauler()
	check("Haven has a civilian hauler", h != null)
	v.profile.standings[Factions.CONCORD] = 2.0
	v.profile.standings[Factions.TITHE] = -0.4
	for i in 20:
		h.last_attacker = v.player; h.attacked.emit(v.player)
	check("20 hits = one incident: Concord %+.1f exactly" % b.civilian_incident_standing, is_equal_approx(C(), 2.0 + b.civilian_incident_standing), "%.2f" % C())
	check("Red Tithe untouched by it", is_equal_approx(v.profile.standing(Factions.TITHE), -0.4))
	h.set_meta("incident_until", 0.0)
	h.attacked.emit(v.player)
	check("a new incident after the window: another %+.1f" % b.civilian_incident_standing, is_equal_approx(C(), 2.0 + 2.0 * b.civilian_incident_standing), "%.2f" % C())
	var c1 := C()
	h.set_meta("incident_until", 0.0)
	var drone := Ship.new(); drone.hull = load("res://data/hulls/light_drone.tres"); drone.friendly = true
	h.attacked.emit(drone); drone.free()
	check("drones and wingmen never trigger it", C() == c1)
	v.profile.standings[Factions.CONCORD] = -4.5
	h.attacked.emit(v.player)
	check("floored at %.1f" % b.civilian_incident_floor, is_equal_approx(C(), b.civilian_incident_floor), "%.2f" % C())
	h.set_meta("incident_until", 0.0)
	h.attacked.emit(v.player)
	check("at the floor: no further loss", is_equal_approx(C(), b.civilian_incident_floor))
	v.profile.standings[Factions.CONCORD] = -4.5
	h.set_meta("incident_until", 0.0)
	h.last_attacker = v.player
	h.destroy(); await frames(2)
	check("destroying one is one incident too", is_equal_approx(C(), b.civilian_incident_floor), "%.2f" % C())

	# Old saves can hold -9.99 (per-hit bug): refusal must never block Reyne, the arc or jobs.
	await dock_now()
	v.profile.standings[Factions.CONCORD] = -9.99
	check("old save at -9.99: wingmen refuse, market still trades", v.hire_wingman() != "" and v.profile.buy("res://data/charges/projectile_ammo_s.tres") == "")
	r().st().index = 2; r().st().state = "offered"
	r().changed.emit(); await frames(2)
	check("Reyne still offers the arc mission", r().offer() != null)
	r().accept(); await frames(2)
	check("arc mission accepted while refused", r().is_active() and r().mission().id == "raiders_at_the_gate", r().mission().id if r().mission() else "")
	check("free corvette still available while refused", v.get_free_corvette() in ["", "Already have one"])
	r()._complete_mission(); await frames(2)
	r().st().state = "done"; r().st().index = 99
	r().ensure_offer(); await frames(2)
	var offers := r().job_offers()
	check("jobs offered while refused", not offers.is_empty())
	var cj := C()
	r().accept_job(offers[0].system); await frames(2)
	check("job accepted while refused", not r().active_job().is_empty())
	r()._complete_mission(); await frames(2)
	check("job pays Concord standing back (the way out)", C() > cj, "%.2f -> %.2f" % [cj, C()])

	# Bot check: M2 with the hauler in the crossfire.
	var total := 0
	for helpers in [false, true]:
		for optimal in [false, true]:
			for i in runs:
				total += await m2_run(optimal, helpers, i)
	check("M2 bots never trigger an incident (%d runs, hauler + patrol parked in the fight)" % (runs * 4), total == 0, "%d incidents" % total)
	var st := 0
	for helpers in [false, true]:
		for optimal in [false, true]:
			for i in runs:
				st += await site_run(optimal, helpers, i)
	check("Ember site bots never trigger an incident (%d runs, hauler + patrol in the fight)" % (runs * 4), st == 0, "%d incidents" % st)
	check("wingmen and drones never shoot ambient ships", helper_hits == 0, "%d hits" % helper_hits)
	if v.current_system != "haven":
		v.player.position = v.gate_to("haven").position + Vector2(1000, 0); await frames(2)
		v.jump(v.gate_to("haven")); await frames(5)
	# Control: deliberately shooting an M2 convoy hauler with real weapons = exactly one incident.
	if not v.docked: await dock_now()
	v.profile.standings[Factions.CONCORD] = 2.0
	r().story().arc.index = 2; r().story().arc.state = "offered"; r().story().arc.objective = 0
	r().accept(); await frames(2)
	v.undock(); await frames(3)
	await go_near(r().site.position, Vector2(2500, 0))
	var conv: Ship = null
	for c in v.world.get_children():
		if c is Ship and c.alive and c.display_name.begins_with("Concord Supply Hauler"): conv = c
	var i0 := incidents()
	if conv:
		v.player.position = conv.position + Vector2(800, 0)
		v.lock_target(conv)
		for k in 600:
			if v.player.is_locked(conv):
				v.player.set_active_target(conv)
				for m in v.player.modules:
					if m.is_weapon() and not m.active: m.activate()
			await frames(1)
	check("control: shooting a convoy hauler on purpose = one incident, %+.1f" % Balance.d().civilian_incident_standing, conv != null and incidents() - i0 == 1 and is_equal_approx(C(), 2.0 + Balance.d().civilian_incident_standing), "%d, %.2f" % [incidents() - i0, C()])
	print("\n%s" % ("ALL PASSED" if fails == 0 else "%d FAILURE(S)" % fails))
	get_tree().quit(1 if fails > 0 else 0)


## One M2 fight. Returns incidents caused.
func m2_run(optimal: bool, helpers: bool, seed: int) -> int:
	if not v.docked: await dock_now()
	for w in v.wingmen: if is_instance_valid(w): w.queue_free()
	v.wingmen.clear()
	v.profile.standings[Factions.CONCORD] = 2.0
	var rec := PlayerProfile._record("Patrol Frigate" if helpers else "Corvette", "res://data/hulls/%s.tres" % ("patrol_frigate" if helpers else "corvette"),
		["res://data/modules/light_autocannon.tres", "res://data/modules/light_autocannon.tres", "res://data/modules/light_afterburner.tres",
		"res://data/modules/small_shield_booster.tres", "res://data/modules/small_armor_repairer.tres"] + (["res://data/modules/light_drone_bay.tres"] if helpers else []), 2 if helpers else 0)
	rec.cargo = {PlayerProfile.AMMO_AC: 2000}
	v.profile.ships.append(rec)
	v.board(v.profile.ships.size() - 1); await frames(2)
	if helpers:
		v.profile.wallet += 100000.0
		v.hire_wingman(); await frames(2)
	r().story().arc.index = 2; r().story().arc.state = "offered"; r().story().arc.objective = 0
	r().accept(); await frames(2)
	v.undock(); await frames(3)
	var site_pos: Vector2 = r().site.position
	await go_near(site_pos, Vector2(2500, 0))
	if helpers: v.launch_drones()
	var inc0 := incidents()
	var rng := RandomNumberGenerator.new(); rng.seed = seed * 31 + (2 if helpers else 0) + (1 if optimal else 0)
	var t := 0.0
	while t < 300.0 and v.player_ok():
		park_traffic(); crossfire(rng)  # Hauler and patrol drifting through the fight.
		var hostiles := v.world.get_children().filter(func(c): return c is Ship and c.alive and c.hostile and c.position.distance_to(v.player.position) < 20000.0)
		if hostiles.is_empty() and r().st().objective >= 3: break
		if not hostiles.is_empty(): pilot(hostiles, optimal, helpers)
		await frames(1)
		t += DT
	var n := incidents() - inc0
	print("  M2 %s%s seed %d: %.0f s, %s, incidents %d" % ["optimal" if optimal else "lazy", " +wingman+drones" if helpers else "", seed, t, "alive" if v.player_ok() else "dead", n])
	if not v.player_ok():
		await get_tree().create_timer(Balance.d().wake_up_time + 0.3).timeout
	r()._clear_site(); r().story().arc.state = "done"
	return n


## One generated Ember site with Ember traffic (a hauler and the patrol) in the fight.
func site_run(optimal: bool, helpers: bool, seed: int) -> int:
	if v.current_system != "ember":
		if v.docked: v.undock(); await frames(3)
		v.player.position = v.gate_to("ember").position + Vector2(1000, 0); await frames(2)
		v.jump(v.gate_to("ember")); await frames(5)
	v.profile.standings[Factions.CONCORD] = 2.0
	v.player.shield = v.player.max_shield(); v.player.armor = v.player.max_armor(); v.player.structure = v.player.hull.structure_hp
	var site: CombatSite = v._spawn_generated_site()  # A fresh one every run.
	if hauler() == null: v.ambient._spawn_hauler(true)
	await go_near(site.position, Vector2(2500, 0))
	if helpers: v.launch_drones()
	var inc0 := incidents()
	var rng := RandomNumberGenerator.new(); rng.seed = seed * 37 + (2 if helpers else 0) + (1 if optimal else 0)
	var t := 0.0
	while t < 240.0 and v.player_ok():
		park_traffic(); crossfire(rng)
		var hostiles := v.world.get_children().filter(func(c): return c is Ship and c.alive and c.hostile and c.position.distance_to(v.player.position) < 20000.0)
		if hostiles.is_empty() and t > 20.0: break
		if not hostiles.is_empty(): pilot(hostiles, optimal, helpers)
		await frames(1)
		t += DT
	var n := incidents() - inc0
	print("  Ember site %s%s seed %d: %.0f s, %s, incidents %d" % ["optimal" if optimal else "lazy", " +drones" if helpers else "", seed, t, "alive" if v.player_ok() else "dead", n])
	if not v.player_ok():
		await get_tree().create_timer(Balance.d().wake_up_time + 0.3).timeout
	return n


func pilot(hostiles: Array, optimal: bool, helpers: bool) -> void:
	var p := v.player
	var tgt: Ship = hostiles[0]
	for hh in hostiles:
		if optimal:
			if hh.shield + hh.armor + hh.structure < tgt.shield + tgt.armor + tgt.structure: tgt = hh
		elif p.position.distance_to(hh.position) < p.position.distance_to(tgt.position): tgt = hh
	if optimal:
		if p.order != Ship.Order.ORBIT or p.order_target != tgt: p.cmd_orbit(tgt, 800.0)
	elif p.order != Ship.Order.APPROACH or p.order_target != tgt: p.cmd_approach(tgt)
	if not p.is_locked(tgt) and not p.is_locking(tgt):
		v.lock_target(tgt)
	if p.is_locked(tgt):
		p.set_active_target(tgt)
		for m in p.modules:
			if m.is_weapon() and (not m.active or m.target != tgt):
				m.deactivate(); m.activate()
		if helpers: v.drones_engage()
	for m in p.modules:
		if (m.data is ShieldBoosterData or m.data is ArmorRepairerData) and not m.active:
			if not optimal or p.shield < p.max_shield() * 0.7: m.activate()
