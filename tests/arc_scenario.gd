extends Node
## End-to-end intro arc test in the real game (kills are forced; balance is tests/probe_arc.gd):
## M1-M3, death retry, M4 core dropped on death, then the game is rebuilt from the save
## and the core is recovered, M4 + M5 complete.
##   godot --headless --path . res://tests/arc_scenario.tscn
const SAVE := "user://arc_scenario_save.json"
var v: SystemView
var fails := 0
func _ready():
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	v = load("res://scenes/main.tscn").instantiate(); v.save_path = SAVE; add_child(v)
	run.call_deferred()


## "Restart the game": throw the world away and load it again from the save file.
func restart():
	v.queue_free()
	await frames(2)
	v = load("res://scenes/main.tscn").instantiate(); v.save_path = SAVE; add_child(v)
	await frames(5)
func check(name: String, ok: bool, d := ""):
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, d])
	if not ok: fails += 1
func frames(n: int): for i in n: await get_tree().physics_frame
func r() -> MissionRunner: return v.missions
func site_pos() -> Vector2: return r().site.position if r().site and is_instance_valid(r().site) else Vector2.ZERO
func tagged(tag: String) -> Array:
	return v.world.get_children().filter(func(c): return c is Ship and c.alive and c.get_meta("mission", "") != "" and r().site and r().site._members.get(tag, []).has(c))
func kill(tag: String):
	for e in tagged(tag):
		e.last_attacker = v.player; e.destroy()
	await frames(3)
func go_near(pos: Vector2, off := Vector2(3000, 0)):
	v.player.position = pos + off; v.player.velocity = Vector2.ZERO; v.player.cmd_stop()
	await frames(3)
func jump_to(dest: String):
	var g := v.gate_to(dest)
	await go_near(g.position, Vector2(400, 0))
	v.jump(g)
	await frames(3)
func dock_now():
	await go_near(v.station.position, Vector2(500, 0))
	v.request_dock()
	await frames(3)

func run():
	await frames(5)
	# ---------------- Tutorial (mission 0): starts on the first undock, ship computer
	check("new game: nothing offered at the station", r().offer() == null and r().st().state == "on_undock", r().st().state)
	v.undock(); await frames(3)
	check("first undock: tutorial starts, ship computer on comms", r().is_tutorial() and v.hud.comms._speaker.text == "Ship Computer")
	check("tutorial: skip button shown", v.hud._skip.visible)
	check("warp prompt waits in the comms box behind the briefing", v.hud._tip_key == "warp" and v.hud.comms.prompt_text().begins_with("Warp") and v.hud.comms._current != null, v.hud._tip_key)
	v.hud.comms._advance(); await frames(1)  # "Next": briefing done, the prompt shows.
	check("prompt shows in the comms box as the Ship Computer", v.hud.comms.visible and v.hud.comms._speaker.text == "Ship Computer" and v.hud.comms._text.text.begins_with("Warp") and v.hud.comms._got_it.visible)
	v.player.in_warp = true; v.hud._tick_tip(0.016); v.player.in_warp = false
	check("prompt ticks off when you do it", v.hud.comms._text.text.begins_with("✓"), v.hud.comms._text.text)
	await frames(90)
	check("next prompt follows", v.hud._tip_key != "warp" or not v.hud._tip.visible, v.hud._tip_key)
	check("tutorial site with 2 scouts", r().site != null and tagged("scouts").size() == 2)
	await go_near(site_pos())
	await frames(2)
	await kill("scouts")
	var twr: Array = []
	for i in 30:
		twr = v.world.get_children().filter(func(c): return c is Wreck and c.get_meta("mission", "") == "first_flight")
		if not twr.is_empty(): break
		await frames(1)
	check("scouts always leave a wreck", not twr.is_empty())
	if not twr.is_empty():
		v.player.position = twr[0].position + Vector2(200, 0)
		v.request_loot(twr[0]); await frames(3)
	check("looted -> dock objective", r().st().objective == 3, r().objective_text())
	await dock_now()
	check("tutorial done: M1 waits for kills, Reyne silent", r().st().index == 1 and r().st().state == "waiting" and r().offer() == null, r().st().state)
	v.undock(); await frames(3)
	for i in 9: r().on_tithe_kill()
	check("9 Tithe kills: still waiting", r().st().state == "waiting")
	r().on_tithe_kill(); await frames(2)
	var said := v.hud.comms._queue.any(func(l): return l.speaker == "Lt. Tomas Reyne") or v.hud.comms._speaker.text == "Lt. Tomas Reyne"
	check("10th kill: Reyne calls over comms", r().st().state == "called" and said, r().st().state)
	# ---------------- M1: docking at Haven starts it
	await dock_now()
	check("dock after the call: M1 starts, no Accept needed", r().is_active() and r().mission().id == "patrol_duty")
	var w0 := v.profile.wallet
	var ac0 := v.hangar.count(load("res://data/modules/light_autocannon.tres"))
	var ammo0 := v.hangar.count(load("res://data/charges/projectile_ammo_s.tres"))
	var c0 := v.profile.standing(Factions.CONCORD)
	var t0 := v.profile.standing(Factions.TITHE)
	v.undock(); await frames(3)
	check("M1 site in Haven with 6 rogue drones", r().site != null and tagged("drones").size() == 6)
	await go_near(site_pos())
	await frames(2)
	check("arrive -> objective: destroy drones", r().st().objective == 1, r().objective_text())
	await kill("drones")
	check("drones dead -> dock objective; bounty paid", r().st().objective == 2 and v.profile.wallet == w0 + 3000.0, "%s" % v.profile.wallet)
	check("rogue Concord drones: no standing change", v.profile.standing(Factions.CONCORD) == c0)
	await dock_now()
	check("M1 reward: Light Autocannon + 400 rounds", v.hangar.count(load("res://data/modules/light_autocannon.tres")) == ac0 + 1 and v.hangar.count(load("res://data/charges/projectile_ammo_s.tres")) == ammo0 + 400)
	check("M1 complete: +65k, Concord +0.5, Tithe -0.1", v.profile.wallet == w0 + 3000.0 + 65000.0 and is_equal_approx(v.profile.standing(Factions.CONCORD), c0 + 0.5) and is_equal_approx(v.profile.standing(Factions.TITHE), t0 - 0.1), "%s" % v.profile.wallet)
	check("M2 offered next; site removed", r().offer() != null and r().offer().id == "raiders_at_the_gate" and not v.world.get_children().any(func(c): return c is MissionSite))
	# ---------------- M2 (with a death mid-mission)
	r().accept(); v.undock(); await frames(3)
	check("M2 site near the Ember gate with convoy, no raiders yet", r().site != null and tagged("wave1").is_empty() and v.world.get_children().filter(func(c): return c is Ship and c.display_name.begins_with("Concord Supply")).size() == 2)
	await go_near(site_pos())
	await frames(3)
	check("arrive: wave 1 spawns", tagged("wave1").size() == 3)
	await kill("wave1"); await frames(3)
	check("wave 1 dead: wave 2 spawns (no kiting)", tagged("wave2").size() == 2)
	v.player.apply_damage(99999)
	await frames(200)
	check("die mid-M2: wake docked, mission still at wave 2", v.docked and r().is_active() and r().st().objective == 2, r().objective_text())
	v.board(0) if v.has_ship() else v.get_free_corvette()
	await frames(2)
	v.undock(); await frames(3)
	await go_near(site_pos()); await frames(3)
	check("rebuilt site: wave 1 not respawned, wave 2 back", tagged("wave1").is_empty() and tagged("wave2").size() == 2)
	await kill("wave2"); await frames(3)
	var wr := v.world.get_children().filter(func(c): return c is Wreck and c.get_meta("mission", "") == "raiders_at_the_gate")
	check("arc raiders always leave a wreck", wr.size() >= 2)
	v.player.position = wr[0].position + Vector2(200, 0); v.request_loot(wr[0]); await frames(3)
	check("loot -> dock objective", r().st().objective == 4)
	var w1 := v.profile.wallet
	await dock_now()
	check("M2 complete: +75k, drone bay + 2 drones in hangar", v.profile.wallet == w1 + 75000.0 and v.hangar.count(load("res://data/modules/light_drone_bay.tres")) == 1 and v.hangar.count(load("res://data/drones/light_combat_drone.tres")) == 2)
	# ---------------- M3
	r().accept(); await frames(2)
	check("M3: voucher granted, objective fit drones", r().story().vouchers.has("free_wingman") and r().st().objective == 0)
	var ab := v.player.layout.find(load("res://data/modules/civilian_afterburner.tres"))
	v.unfit_module(ab); v.fit_module(load("res://data/modules/light_drone_bay.tres")); v.load_drone(load("res://data/drones/light_combat_drone.tres")); await frames(3)
	check("fit drone bay + load drone -> hire objective", r().st().objective == 1, r().objective_text())
	var w2 := v.profile.wallet
	v.hire_wingman(); await frames(3)
	check("first hire free (voucher), objective warp", v.profile.wallet == w2 and v.wingmen.size() == 1 and r().st().objective == 2)
	v.undock(); await frames(3)
	await jump_to("ember")
	check("M3 site in Ember: heavy + 2 crew", r().site != null and tagged("heavy").size() == 1 and tagged("crew").size() == 2)
	await go_near(site_pos()); await frames(3)
	check("arrive -> kill the heavy first", r().st().objective == 3)
	await kill("heavy"); await frames(3)
	check("heavy dead: 2 more crew arrive, crew spreads to 2.5 km", tagged("crew").size() == 4 and tagged("crew").all(func(e): return e.get_child(0).data.orbit_range == 2500.0))
	check("Reyne: 'That's the anchor down'", v.hud.comms._queue.any(func(l): return l.text.begins_with("That's the anchor")) or v.hud.comms._text.text.begins_with("That's the anchor"))
	await kill("crew"); await frames(3)
	await jump_to("haven")
	var w3 := v.profile.wallet
	await dock_now()
	check("M3 complete: +50k", v.profile.wallet == w3 + 50000.0)
	# ---------------- M4 (drop the core on death; recover after restart)
	r().accept(); v.undock(); await frames(3)
	await jump_to("ember"); await jump_to("thornwall")
	check("M4: precursor wreck site in Thornwall", r().site != null and v.world.get_children().any(func(c): return c is PrecursorWreck))
	await go_near(site_pos()); await frames(3)
	check("static on near the wreck", v.hud.static_overlay.on)
	await kill("patrol"); await kill("overseer"); await frames(3)
	check("overseer down: 2 reinforcements", tagged("reinforcements").size() == 2 and r().st().objective == 2)
	await kill("reinforcements"); await frames(3)
	var pw: Wreck = v.world.get_children().filter(func(c): return c is PrecursorWreck)[0]
	v.player.position = pw.position + Vector2(pw.radius + 500, 0); v.request_loot(pw); await frames(3)
	check("core recovered -> static stops, dock objective", v.player.cargo_count("res://data/items/precursor_data_core.tres") == 1 and not v.hud.static_overlay.on and r().st().objective == 4)
	check("core can't be sold or unloaded", not Market.sellable("res://data/items/precursor_data_core.tres"))
	v.player.apply_damage(99999); await frames(200)
	check("die carrying the core: secure container saved, recovery objective", r().story().containers.size() == 1 and r().objective_text().begins_with("Recover the Precursor Data Core"))
	check("core not in the normal wreck", not v.world.get_children().any(func(c): return c is Wreck and not (c is SecureContainer) and c.contents.has("res://data/items/precursor_data_core.tres")))
	await restart()
	await phase2()

func phase2():
	check("restart: arc state and container loaded from save", r().is_active() and r().mission().id == "the_salvage_crew" and r().story().containers.size() == 1)
	if not v.has_ship(): v.get_free_corvette()
	r().story().recovery.attempts = 3  # pretend two recoveries already failed
	v.undock(); await frames(3)
	check("loop protection: Concord escort after 2 failed attempts", v.wingmen.any(func(w): return is_instance_valid(w) and w.display_name == "Concord Escort"))
	await jump_to("ember"); await jump_to("thornwall")
	var box := v.world.get_children().filter(func(c): return c is SecureContainer)
	var guards := v.world.get_children().filter(func(c): return c is Ship and c.hostile)
	check("container in Thornwall with Tithe guards (2 raiders + heavy on later attempts)", box.size() == 1 and guards.filter(func(g): return g.hull.display_name == "Raider").size() >= 2 and guards.any(func(g): return g.hull.display_name == "Tithe Heavy"))
	v.player.position = box[0].position + Vector2(300, 0); v.request_loot(box[0]); await frames(3)
	check("core recovered from the container; escort leaves", v.player.cargo_count("res://data/items/precursor_data_core.tres") == 1 and r().story().recovery.is_empty() and not v.wingmen.any(func(w): return is_instance_valid(w) and w.display_name == "Concord Escort"))
	await jump_to("ember"); await jump_to("haven")
	var w := v.profile.wallet
	await dock_now()
	check("M4 + M5 complete on dock: +100k +25k, flags set, core handed in", v.profile.wallet == w + 125000.0 and r().has_flag("intro_core_recovered") and r().has_flag("intro_complete") and v.player.cargo_count("res://data/items/precursor_data_core.tres") == 0, "%s" % (v.profile.wallet - w))
	var offered := r().job_offers().map(func(j): return j.system)
	check("arc done; Reyne offers one bounty job per visited system", r().job_mode() and r().story().arc.state == "done" and offered.size() == r().story().visited.size() and offered.has("haven") and offered.has("thornwall") and not offered.has("deadreach"), "%s / visited %s" % [offered, r().story().visited])
	check("Concord standing ~ +2.75 from rewards (+ a little from kills)", v.profile.standing(Factions.CONCORD) > 2.75 and v.profile.standing(Factions.CONCORD) < 3.6, "concord %.2f tithe %.2f" % [v.profile.standing(Factions.CONCORD), v.profile.standing(Factions.TITHE)])
	# ---------------- Buying a ship shows up at once (station + fitting screens)
	v.profile.wallet += 300000.0
	v.market_buy("res://data/hulls/patrol_frigate.tres")
	await frames(3)
	var names := func(box): return box.get_children().filter(func(c): return c is Button and not c.is_queued_for_deletion()).map(func(b): return b.text)
	check("bought ship listed on the station screen without re-docking", names.call(v.hud.station_window._box).any(func(t): return t.ends_with("Patrol Frigate")), str(names.call(v.hud.station_window._box)))
	v.hud.fitting.refresh(); await frames(3)
	check("fitting screen lists your ships", names.call(v.hud.fitting._ships_box).any(func(t): return t.ends_with("Patrol Frigate")), str(names.call(v.hud.fitting._ships_box)))
	# ---------------- Warp rules + warp-to-dock
	v.undock(); await frames(3)
	v.player.position = v.station.position + Vector2(40000, 0); v.player.velocity = Vector2.ZERO
	var e := v._spawn_enemy(load("res://data/enemies/raider.tres"), v.player.position + Vector2(1500, 0), v.station)
	var ai: EnemyAI = e.get_child(0)
	ai.engage(v.player)
	v.player.locked.append(e)
	await frames(2)
	v.request_dock()
	var warped := false
	var dropped := false
	for i in 1200:
		await frames(1)
		if v.player and is_instance_valid(v.player) and v.player.in_warp and not warped:
			warped = true
			dropped = v.player.locked.is_empty() and v.player.locking.is_empty() and not e.is_locked(v.player)
			await frames(2)
			check("rat gives up when its target warps", ai.state == EnemyAI.State.RETURN, str(ai.state))
		if v.docked: break
	check("dock from 40 km: warps there", warped)
	check("warp breaks all locks, ours and theirs", dropped)
	check("docks on landing", v.docked)
	v.undock(); await frames(3)
	var gate: Stargate = v.gate_to("ember")
	var from_sys := v.current_system
	v.player.position = gate.position + Vector2(40000, 0); v.player.velocity = Vector2.ZERO
	v.request_jump(gate)
	var gwarp := false
	for i in 1200:
		await frames(1)
		if v.player and is_instance_valid(v.player) and v.player.in_warp: gwarp = true
		if v.current_system != from_sys: break
	check("jump from 40 km: warps to the gate and jumps on landing", gwarp and v.current_system == "ember", v.current_system)
	await jobs()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("\n%s" % ("ALL PASSED" if fails == 0 else "%d FAILURE(S)" % fails))
	get_tree().quit(1 if fails > 0 else 0)


## Step 11: Reyne's bounty jobs after the arc (one offer per visited system).
func jobs():
	await jump_to("haven")
	await dock_now()
	var ids := r().job_offers().map(func(j): return j.id)
	var fi := v.profile.ships.map(func(x): return x.hull).find("res://data/hulls/patrol_frigate.tres")
	v.board(fi); await frames(2)
	check("job: changing hull doesn't re-roll offers", r().job_offers().map(func(j): return j.id) == ids)
	var c0 := v.profile.standing(Factions.CONCORD)
	r().decline_job("ember"); await frames(2)
	var sys := r().job_offers().map(func(j): return j.system)
	check("job: decline costs Concord, cools down that system only", absf(v.profile.standing(Factions.CONCORD) - (c0 - 0.1)) < 0.001 and not sys.has("ember") and sys.has("haven") and r().job_cooldown("ember") > 1100.0, "%s %.0f" % [sys, r().job_cooldown("ember")])
	r().story().job_cooldowns["ember"] = 0.05; await frames(10)
	check("job: cooldown over, docked: a new Ember offer", r().job_offers().any(func(j): return j.system == "ember"))
	var j: Dictionary = r().story().jobs["haven"]
	var n: int = Array(j.waves).size()
	check("job: 2-4 escort waves, named captain, pay = per wave x waves + captain bonus", n >= 2 and n <= 4 and String(j.boss).contains("\"") and float(j.reward) == JobGen.pay(0, n), "%d waves %s %s" % [n, j.boss, j.reward])
	v.board(v.profile.ships.map(func(x): return x.hull).find("res://data/hulls/corvette.tres")); await frames(2)
	r().accept_job("haven"); await frames(2)
	check("job: accepted, it's the active mission", r().is_active() and r().mission().title == "Bounty: %s" % j.boss)
	r().accept_job("ember"); await frames(2)
	check("job: only one active at a time", r().active_job().system == "haven" and r().story().jobs["ember"].state == "offered")
	v.undock(); await frames(3)
	check("job: site built in Haven, wave 1 waiting", r().site != null and tagged("wave1").size() == int(j.waves[0]))
	await go_near(site_pos())
	await frames(3)
	check("job: arrival ticks the warp objective", r().st().objective == 1, str(r().st().objective))
	for i in n - 1:
		await kill("wave%d" % (i + 1))
	v.player.apply_damage(99999); await frames(200)
	check("job: still active after a death", r().is_active() and r().st().objective == n, str(r().st().objective))
	if not v.docked: await dock_now()
	if not v.has_ship(): v.get_free_corvette()
	v.undock(); await frames(3)
	await go_near(site_pos()); await frames(3)
	check("job: site rebuilt, only the last wave", tagged("wave1").is_empty() and tagged("wave%d" % n).size() == int(j.waves[n - 1]), "%d" % tagged("wave%d" % n).size())
	await kill("wave%d" % n); await frames(3)
	var boss := tagged("boss")
	check("job: the captain appears under their name after the last wave", boss.size() == 1 and boss[0].display_name == j.boss and boss[0].hull.shield_hp < 1000.0, str(boss.map(func(b): return b.display_name)))
	await kill("boss"); await frames(3)
	check("job: captain dead, objective is hand-in", r().objective() != null and r().objective().type == ObjectiveData.Type.DOCK)
	var w := v.profile.wallet
	await dock_now()
	check("job: paid on dock, counted, new Haven offer", v.profile.wallet == w + float(j.reward) and r().jobs_done() == 1 and r().story().jobs.has("haven") and r().story().jobs["haven"].id != j.id and r().active_job().is_empty(), "%s" % (v.profile.wallet - w))
	r().accept_job("haven"); await frames(2)
	r().decline_job("haven"); await frames(2)
	check("job: abandoning removes it and cools that system down", r().active_job().is_empty() and r().job_cooldown("haven") > 0.0 and r().site == null)
	v.undock(); await frames(3)
	await jump_to("ember"); await jump_to("deadreach"); await jump_to("ember"); await jump_to("haven")
	await dock_now()
	check("job: visiting Deadreach adds a Deadreach offer", r().job_offers().any(func(j2): return j2.system == "deadreach" and int(j2.danger) == 4))
	await restart()
	check("job: offers, cooldowns and job count survive a restart", r().job_cooldown("haven") > 0.0 and r().jobs_done() == 1 and r().story().jobs.has("deadreach"))
