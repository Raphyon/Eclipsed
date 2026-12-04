extends Node
## Ambient traffic (build 14.1): haulers run their routes through gates, Concord patrols cycle
## gates, the cap holds, nothing hostile in Haven, the Traffic tab lists them and patrols never
## pay bounties. Run with fixed fps:
##   godot --headless --fixed-fps 60 --path . res://tests/ambient_scenario.tscn [-- minutes=N]
const SAVE := "user://ambient_scenario_save.json"
const DT := 1.0 / 60.0
var v: SystemView
var fails := 0
var minutes := 10.0
func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("minutes="): minutes = float(a.substr(8))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	v = load("res://scenes/main.tscn").instantiate(); v.save_path = SAVE; add_child(v)
	run.call_deferred()
func check(name: String, ok: bool, d := ""):
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, d])
	if not ok: fails += 1
func frames(n: int): for i in n: await get_tree().physics_frame
func amb() -> Array: return v.world.get_children().filter(func(c): return c is Ship and c.alive and c.ambient != "")
func events(kind: String) -> Array:
	var out := []
	for l in FileAccess.get_file_as_string(v.telemetry.path).split("\n"):
		if l.contains("\"%s\"" % kind): out.append(JSON.parse_string(l))
	return out


## Watch the current system for `secs`: max ships, patrol stops visited, hostiles seen.
func watch(secs: float) -> Dictionary:
	var r := {"max": 0, "haul": 0, "patrol": 0, "hostile_near_station": false, "patrol_moves": 0}
	var last_pos := {}
	var t := 0.0
	while t < secs:
		var a := amb()
		r.max = maxi(r.max, a.size())
		for s in a:
			r[s.ambient] = maxi(r[s.ambient], a.filter(func(x): return x.ambient == s.ambient).size())
			if s.ambient == "patrol" and s.in_warp and not last_pos.get(s.display_name, false):
				r.patrol_moves += 1
			last_pos[s.display_name] = s.in_warp
		if v.station:
			for c in v.world.get_children():
				if c is Ship and c.alive and c.hostile and c.position.distance_to(v.station.position) < Balance.d().pursuit_station_clearance:
					r.hostile_near_station = true
					if not r.has("h"): r["h"] = "%s at %.0f m" % [c.display_name, c.position.distance_to(v.station.position)]; print("  hostile: ", r.h)
		await frames(60)
		t += 1.0
	return r


func run():
	await frames(5)
	v.missions.skip_tutorial(); await frames(2)
	v.undock(); await frames(3)
	v.player.position = v.station.position + Vector2(0, 3000)  # Out of the way, sitting still.
	check("Haven has traffic on undock", not amb().is_empty(), "%d ships" % amb().size())
	check("Haven has a Concord patrol", amb().any(func(s): return s.ambient == "patrol"))
	check("ambient ships are neither friendly nor hostile", amb().all(func(s): return not s.friendly and not s.hostile))
	var hud: Hud = v.hud
	check("Traffic tab lists them, Combat doesn't", amb().all(func(s): return hud._overview_shows(s, 3) and not hud._overview_shows(s, 1)))
	var w := await watch(minutes * 60.0)
	var left := events("ambient_leave")
	var arrived := events("ambient_arrive")
	print("  Haven %.0f min: max %d ships (%d haul, %d patrol), %d arrivals, %d departures, patrol warps %d" % [minutes, w.max, w.haul, w.patrol, arrived.size(), left.size(), w.patrol_moves])
	check("cap of %d holds" % Balance.d().ambient_cap, w.max <= Balance.d().ambient_cap)
	check("haulers arrive (gate or undock)", arrived.any(func(e): return e.actor == "civilian_hauler"))
	check("haulers take the gate", left.any(func(e): return e.actor == "civilian_hauler" and String(e.via).begins_with("Stargate")))
	check("haulers dock", left.any(func(e): return e.actor == "civilian_hauler" and not String(e.via).begins_with("Stargate")))
	check("the patrol moves between stops", w.patrol_moves >= 2, "%d" % w.patrol_moves)
	check("danger 0: nothing hostile near the undock", not w.hostile_near_station)
	# A patrol kill never pays the player (its own flag, not friendly).
	var e: Ship = load("res://scripts/space/ship.gd").new()
	var p: Ship = amb().filter(func(s): return s.ambient == "patrol")[0]
	var wallet: float = v.profile.wallet
	e.last_attacker = p
	v._on_enemy_destroyed(e, load("res://data/enemies/raider.tres"), 2)
	e.free()
	check("a raider killed by a patrol pays nothing", v.profile.wallet == wallet)
	# Ember: traffic through the gates.
	v.player.position = v.gate_to("ember").position + Vector2(1000, 0); await frames(2)
	v.jump(v.gate_to("ember")); await frames(5)
	v.player.position += Vector2(0, -20000)
	var n0 := events("ambient_leave").size()
	var we := await watch(minutes * 60.0)
	var le := events("ambient_leave").slice(n0)
	print("  Ember %.0f min: max %d ships (%d haul, %d patrol), %d departures, patrol warps %d" % [minutes, we.max, we.haul, we.patrol, le.size(), we.patrol_moves])
	check("Ember has a patrol cycling gates", we.patrol >= 2 and we.patrol_moves >= 2)
	check("Ember haulers take gates", le.any(func(x): return x.actor == "civilian_hauler"))
	check("cap holds in Ember", we.max <= Balance.d().ambient_cap)
	# Deadreach: no civilian traffic, no patrols.
	v.player.position = v.gate_to("deadreach").position + Vector2(1000, 0); await frames(2)
	v.jump(v.gate_to("deadreach")); await frames(5)
	check("Deadreach: no ambient traffic", amb().is_empty(), "%d" % amb().size())
	print("\n%s" % ("ALL PASSED" if fails == 0 else "%d FAILURE(S)" % fails))
	get_tree().quit(1 if fails > 0 else 0)
