extends Node
## Step 12 pursuit test in the real game: Red Tithe scouts at band -2 in danger 2+ systems,
## heat triggers, alert + countdown, landing on you or camping the spot, safe Haven and undocks,
## standing decay, and every v1 hull escaping inside the warning.
##   godot --headless --path . res://tests/pursuit_scenario.tscn
const SAVE := "user://pursuit_scenario_save.json"
var v: SystemView
var fails := 0
func _ready():
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	v = load("res://scenes/main.tscn").instantiate(); v.save_path = SAVE; add_child(v)
	run.call_deferred()
func check(name: String, ok: bool, d := ""):
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, d])
	if not ok: fails += 1
func frames(n: int): for i in n: await get_tree().physics_frame
func p() -> Pursuit: return v.pursuit
func b() -> BalanceData: return Balance.d()
func hunters() -> Array: return v.world.get_children().filter(func(c): return c is Ship and c.alive and c.get_meta("hunter", false))
func go_near(pos: Vector2, off := Vector2(3000, 0)):
	v.player.position = pos + off; v.player.velocity = Vector2.ZERO; v.player.cmd_stop()
	await frames(3)
func jump_to(dest: String):
	var g := v.gate_to(dest)
	await go_near(g.position, Vector2(400, 0))
	v.jump(g)
	await frames(3)
func tick(seconds: float, step := 1.0):
	var t := 0.0
	while t < seconds:
		p().tick(step); t += step


func run():
	await frames(5)
	var T := Factions.TITHE
	v.undock(); await frames(3)
	check("Haven, neutral standing: quiet", p().state == Pursuit.State.QUIET)
	v.profile.standings[T] = -2.1
	tick(7200.0, 5.0)
	check("Haven is safe at band -2: quiet, no hunters after 2 h", p().state == Pursuit.State.QUIET and hunters().is_empty() and p().camps() == 0)
	var cl := p()._clear_of_stations(v.station.position + Vector2(100, 0))
	check("hunters never land near a station (undock safe)", cl.distance_to(v.station.position) >= b().pursuit_station_clearance - 1.0, "%.0f m" % cl.distance_to(v.station.position))

	v.profile.standings[T] = -2.1
	p().since_kill = 0.0
	await jump_to("ember")
	check("Ember at band -2: Red Tithe activity", p().state == Pursuit.State.ACTIVE and p().status_text().begins_with("RED TITHE ACTIVITY"), p().status_text())
	check("entering adds entry heat", absf(p().heat - float(Balance.by_danger(b().pursuit_heat_entry, 2))) < 0.1, "%.1f" % p().heat)
	check("first time: Reyne warns you (saved flag)", v.profile.story.get("pursuit_warned", false))
	await go_near(Vector2(20000, 20000), Vector2.ZERO)
	check("not near a gate out here", not p().near_gate())
	var h0 := p().heat
	tick(60.0)
	var rate := float(Balance.by_danger(b().pursuit_heat_per_min, 2))
	check("heat per minute in space", absf(p().heat - h0 - rate) < 0.05, "%.2f" % (p().heat - h0))
	await go_near(v.gate_to("haven").position, Vector2(3000, 0))
	h0 = p().heat
	tick(60.0)
	check("lingering at a gate builds heat faster", absf(p().heat - h0 - rate * b().pursuit_gate_linger_mult) < 0.05, "%.2f" % (p().heat - h0))
	await go_near(Vector2(20000, 20000), Vector2.ZERO)
	h0 = p().heat
	p().on_faction_kill()
	check("a Tithe kill adds heat", absf(p().heat - h0 - float(Balance.by_danger(b().pursuit_heat_per_kill, 2))) < 0.01)

	# Hunters sent: alert + countdown, then they land on you.
	p().heat = b().pursuit_heat_threshold - 0.01
	tick(1.0)
	check("at the threshold: hunters warping to you", p().state == Pursuit.State.INCOMING and p().status_text().begins_with("HUNTERS WARPING"), p().status_text())
	check("warning lasts pursuit_warning", absf(p().countdown - b().pursuit_warning) < 1.01, "%.0f s" % p().countdown)
	tick(b().pursuit_warning - 2.0)
	check("nothing lands before the countdown ends", hunters().is_empty())
	tick(3.0); await frames(2)
	var hs := hunters()
	var band: Dictionary = b().pursuit_bands[0]
	check("scouts land (band count)", hs.size() >= int(band.count[0]) and hs.size() <= int(band.count[1]), "%d" % hs.size())
	var near := hs.all(func(e): return e.position.distance_to(v.player.position) <= float(b().pursuit_land_range[1]) + 400.0)
	check("they land on you (you stayed)", near)
	check("and come straight for you", hs.all(func(e): return Pursuit.ai_of(e).state == EnemyAI.State.ENGAGE))
	var raider: EnemyData = load("res://data/enemies/raider.tres")
	check("scout strength from the band, not your ship", absf(hs[0].max_shield() - raider.hull.shield_hp * float(band.strength)) < 1.0 and hs[0].faction == T)
	check("back to activity after they land", p().state == Pursuit.State.ACTIVE)
	var w0 := v.profile.wallet
	for e in hs:
		e.last_attacker = v.player; e.destroy()
	await frames(3)
	check("killing scouts pays bounty", v.profile.wallet > w0, "+%.0f" % (v.profile.wallet - w0))
	tick(1.0)
	check("dead scouts: camp cleared", p().camps() == 0)

	# Escape: you leave before they land -> they camp the spot, then leave.
	p().heat = b().pursuit_heat_threshold
	tick(1.0)
	var spot := p().target_pos
	await go_near(spot + Vector2(b().pursuit_follow_range + 15000.0, 0), Vector2.ZERO)
	tick(b().pursuit_warning + 1.0); await frames(2)
	hs = hunters()
	check("you got away: they land at the old spot", not hs.is_empty() and hs.all(func(e): return e.position.distance_to(spot) <= float(b().pursuit_land_range[1]) + 400.0), "%d" % hs.size())
	check("camp has a beacon on the overview", v.world.get_children().any(func(c): return c is SpaceObject and c.display_name == "Red Tithe hunters"))
	tick(b().pursuit_camp_time + 2.0, 2.0); await frames(3)
	check("campers leave after pursuit_camp_time", hunters().is_empty() and p().camps() == 0)

	# Leaving the system clears heat and camps; docking makes it quiet.
	p().heat = 80.0
	await jump_to("haven")
	check("jumped to Haven: quiet, no Haven heat", p().state == Pursuit.State.QUIET and p().heat == 0.0)
	tick(600.0, 5.0)
	await jump_to("ember")
	var want := 80.0 - b().pursuit_heat_cool * 10.0 + float(Balance.by_danger(b().pursuit_heat_entry, 2))
	check("Ember kept its heat, cooled while away (+ entry)", absf(p().heat - want) < 0.5, "%.1f vs %.1f" % [p().heat, want])
	check("leaving cleared the campers", p().camps() == 0)
	await jump_to("haven")
	await go_near(v.station.position, Vector2(500, 0))
	v.dock(); await frames(3)
	check("docked: quiet", p().state == Pursuit.State.QUIET)

	# Decay: paused right after a kill, then +standing_decay per hour undocked.
	v.undock(); await frames(3)
	v.profile.standings[T] = -2.1
	p().since_kill = 0.0
	tick(b().standing_decay_delay - 10.0, 5.0)
	check("no decay right after a Tithe kill", is_equal_approx(v.profile.standing(T), -2.1))
	p().since_kill = 1e9
	tick(3600.0, 5.0)
	var dec := float(b().standing_decay[T])
	check("decays toward 0 per hour", absf(v.profile.standing(T) - (-2.1 + dec)) < 0.005, "%.3f" % v.profile.standing(T))
	check("band left: no longer hunted", Pursuit.band_for(v.profile.standing(T)).is_empty())
	v.profile.standings[T] = -0.01
	tick(600.0, 5.0)
	check("decay stops at 0", v.profile.standing(T) == 0.0)
	v.profile.standings[Factions.CONCORD] = 3.0
	tick(3600.0, 5.0)
	check("Concord standing doesn't decay", v.profile.standing(Factions.CONCORD) == 3.0)

	_escape_times()
	_deadreach_crews()
	print("\n%s" % ("ALL PASSED" if fails == 0 else "%d FAILURE(S)" % fails))
	get_tree().quit(1 if fails > 0 else 0)


## Every v1 hull, worst case (standing still, facing away), enters warp well inside the warning.
func _escape_times():
	var dest := SpaceObject.new(); dest.radius = 100.0; dest.position = Vector2(-60000, 0)
	for h in ["corvette", "patrol_frigate", "striker", "warden"]:
		var s := Ship.new(); s.hull = load("res://data/hulls/%s.tres" % h)
		s.rotation = 0.0
		var t := 0.0
		s.cmd_warp(dest, 0.0)
		while not s.in_warp and t < 60.0:
			s.step(1.0 / 60.0); t += 1.0 / 60.0
		var margin := b().pursuit_warning - t
		check("%s escapes in time" % h, margin >= 15.0, "warp in %.1f s, margin %.1f s" % [t, margin])
		s.free()
	dest.free()


## Generated Deadreach sites spawn linked, leeching crews at the crew_traits strength (build 12.2).
func _deadreach_crews():
	var tr: Dictionary = b().crew_traits[4]
	var site := CombatSite.new(); site.danger = 4; v.world.add_child(site)
	var raider: EnemyData = load("res://data/enemies/raider.tres")
	var e1 := v._spawn_enemy(raider, Vector2(90000, 0), site)
	var e2 := v._spawn_enemy(raider, Vector2(91000, 0), site)
	check("Deadreach site crews are linked", e1.link_group == e2.link_group and e1.link_group.size() == 2 and e1.link_share == float(tr.link))
	check("Deadreach site crews leech capacitor", e1.cap_leech == float(tr.leech))
	check("Deadreach site crews use the crew_traits strength", is_equal_approx(e1.max_shield(), raider.hull.shield_hp * float(tr.strength)))
	var site2 := CombatSite.new(); site2.danger = 3; v.world.add_child(site2)
	var e3 := v._spawn_enemy(raider, Vector2(95000, 0), site2)
	check("Thornwall crews have no traits", e3.link_group.is_empty() and e3.cap_leech == 0.0)
	for x in [e1, e2, e3, site, site2]: x.queue_free()
