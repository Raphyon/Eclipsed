extends Node
## Playtest build tests: telemetry events (deaths, missions, credits, pursuit encounters and
## escapes), the F9 feedback note (screenshot + state + note) and the packed report.
##   godot --headless --path . res://tests/playtest_scenario.tscn
const SAVE := "user://playtest_scenario_save.json"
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
func events(kind := "") -> Array:
	var out := []
	for l in FileAccess.get_file_as_string(v.telemetry.path).split("\n"):
		if l.strip_edges() == "": continue
		var e = JSON.parse_string(l)
		if kind == "" or e.e == kind: out.append(e)
	return out
func jump_to(dest: String):
	var g := v.gate_to(dest)
	v.player.position = g.position + Vector2(400, 0); v.player.cmd_stop(); await frames(3)
	v.jump(g); await frames(3)


func run():
	await frames(5)
	check("telemetry file per session", FileAccess.file_exists(v.telemetry.path), v.telemetry.path)
	var s0 := events("session_start")
	check("session_start with build and wallet", s0.size() == 1 and s0[0].build == BuildInfo.label() and s0[0].has("wallet"))
	v.undock(); await frames(3)
	check("undock logged", events("undock").size() == 1)
	v.telemetry._process(Telemetry.SNAPSHOT + 0.1)
	var sn := events("snapshot")
	check("credits snapshot every minute", sn.size() == 1 and sn[0].has("wallet") and sn[0].has("standings"))
	check("play time counts up (saved with the pilot)", float(v.profile.story.get("play_s", 0.0)) >= Telemetry.SNAPSHOT)

	# Missions: time per mission and deaths during it.
	v.telemetry.mission_started("m_test", "Test mission")
	v.telemetry._process(90.0)
	v.player.last_attacker = null
	v.player.destroy(); await frames(3)
	var d := events("death")
	check("death logged with hull, system, danger, mission", d.size() == 1 and d[0].hull != "" and d[0].system == "haven" and d[0].in_mission is bool, str(d[0]) if d.size() > 0 else "")
	v.telemetry.mission_completed("m_test", "Test mission", 25000.0)
	var mc := events("mission_complete")
	check("mission_complete: minutes and deaths", mc.size() >= 1 and absf(float(mc[-1].minutes) - 1.5) < 0.05 and int(mc[-1].deaths) == 1, str(mc[-1]) if mc.size() > 0 else "")
	await get_tree().create_timer(Balance.d().wake_up_time + 0.5).timeout
	v.get_free_corvette(); await frames(2)
	v.undock(); await frames(3)

	# Pursuit: one escape, one fight.
	v.profile.standings[Factions.TITHE] = -2.5
	await jump_to("ember")
	var p := v.pursuit
	p.heat = Balance.d().pursuit_heat_threshold
	p.tick(1.0)
	check("pursuit_incoming logged", events("pursuit_incoming").size() == 1)
	v.player.position = p.target_pos + Vector2(Balance.d().pursuit_follow_range + 20000.0, 0)
	p.tick(Balance.d().pursuit_warning + 1.0); await frames(2)
	var la := events("pursuit_landed")
	check("escape logged (landed at the old spot)", la.size() == 1 and la[0].escaped == true and la[0].on_you == false)
	p.tick(Balance.d().pursuit_camp_time + 5.0, ); await frames(2)
	p.tick(1.0)
	check("camp expiry logged", events("pursuit_end").any(func(e): return e.result == "camp_expired"))
	p.heat = Balance.d().pursuit_heat_threshold
	p.tick(1.0)
	p.tick(Balance.d().pursuit_warning + 1.0); await frames(2)
	la = events("pursuit_landed")
	check("caught logged (landed on you)", la.size() == 2 and la[1].on_you == true)
	for e in v.world.get_children().filter(func(c): return c is Ship and c.alive and c.get_meta("hunter", false)):
		e.last_attacker = v.player; e.destroy()
	await frames(3); p.tick(1.0)
	check("fight won logged", events("pursuit_end").any(func(e): return e.result == "killed_all" and e.on_you == true))
	await jump_to("haven")
	check("jump logged", events("jump").size() >= 2)

	# Feedback note (F9): screenshot (when rendering), note, state; game paused while open.
	v.hud.feedback.open()
	check("feedback window pauses the game", get_tree().paused and v.hud.feedback.visible)
	v.hud.feedback._note.text = "Got confused at the gate."
	var dir: String = v.hud.feedback.save()
	check("note saved", FileAccess.get_file_as_string(dir + "/note.txt") == "Got confused at the gate.")
	var st = JSON.parse_string(FileAccess.get_file_as_string(dir + "/state.json"))
	check("state.json: build, system, ship, pursuit, profile", st != null and st.build == BuildInfo.label() and st.system == "haven" and st.has("ship") and st.has("pursuit") and st.profile.has("wallet"))
	check("feedback event logged", events("feedback").size() == 1)
	v.hud.feedback.close()
	check("closing unpauses", not get_tree().paused and not v.hud.feedback.visible)
	var zip_path := Telemetry.pack_report(v.save_path)
	var zr := ZIPReader.new()
	var ok := zr.open(zip_path) == OK
	var files := zr.get_files() if ok else PackedStringArray()
	check("report zip has telemetry, feedback and save", ok and files.has("save.json") and Array(files).any(func(f): return f.begins_with("telemetry/")) and Array(files).any(func(f): return f.ends_with("note.txt")), "%d files" % files.size())
	zr.close()
	print("\n%s" % ("ALL PASSED" if fails == 0 else "%d FAILURE(S)" % fails))
	get_tree().quit(1 if fails > 0 else 0)
