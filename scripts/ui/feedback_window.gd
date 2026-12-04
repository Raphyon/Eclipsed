class_name FeedbackWindow
extends PanelContainer
## Playtest feedback (F9): grabs a screenshot first, pauses the game, asks for a note, then saves
##   user://feedback/<date_time>/screenshot.png, note.txt, state.json
## state.json: build, system, position, docked, ship, pursuit, mission/objective, the whole pilot save.
## "Pack report" zips feedback + telemetry + save into one file to send (Telemetry.pack_report).

const DIR := "user://feedback"

var view: SystemView
var _shot: Image
var _note: TextEdit
var _info: Label
var _was_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(480, 0)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.07, 0.1, 0.98)
	bg.border_color = Color(0.9, 0.75, 0.35)
	bg.set_border_width_all(1)
	bg.set_content_margin_all(14)
	add_theme_stylebox_override("panel", bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := Label.new()
	title.text = "Playtest feedback  (game paused)"
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = Color(1.0, 0.85, 0.45)
	box.add_child(title)
	var hint := Label.new()
	hint.text = "What happened? What did you expect? A screenshot and the game state are saved with your note."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	box.add_child(hint)
	_note = TextEdit.new()
	_note.custom_minimum_size = Vector2(0, 130)
	_note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.add_child(_note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	row.add_child(_btn("Save note", save))
	row.add_child(_btn("Cancel", close))
	row.add_child(_btn("Pack report for sending", pack))
	_info = Label.new()
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_font_size_override("font_size", 12)
	_info.modulate = Color(0.75, 0.85, 1.0)
	box.add_child(_info)
	visible = false


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


## Screenshot first (before the window covers the view), then show and pause.
func open() -> void:
	if visible:
		return
	_shot = null
	if DisplayServer.get_name() != "headless":  # No frame to grab in headless runs (tests).
		var tex := get_viewport().get_texture()
		if tex:
			_shot = tex.get_image()
	_note.text = ""
	_info.text = ""
	visible = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_note.grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = _was_paused


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


## Writes the note folder. Returns its user:// path.
func save() -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	var dir := "%s/%s" % [DIR, stamp]
	DirAccess.make_dir_recursive_absolute(dir)
	if _shot:
		_shot.save_png(dir + "/screenshot.png")
	var f := FileAccess.open(dir + "/note.txt", FileAccess.WRITE)
	f.store_string(_note.text)
	f.close()
	f = FileAccess.open(dir + "/state.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(state(), "  "))
	f.close()
	if view.telemetry:
		view.telemetry.event("feedback", {"folder": stamp, "note": _note.text.left(200)})
	_info.text = "Saved. Thanks! Keep playing, and use \"Pack report for sending\" when you're done."
	_note.text = ""
	get_tree().create_timer(1.2, true, false, true).timeout.connect(func(): if visible: close())
	return dir


func state() -> Dictionary:
	var s := {"build": BuildInfo.label(), "time": Time.get_datetime_string_from_system(),
		"system": view.current_system, "docked": view.docked, "play_s": view.profile.story.get("play_s", 0.0)}
	if view.player_ok():
		var p := view.player
		s["ship"] = {"hull": p.hull.display_name, "x": p.position.x, "y": p.position.y,
			"shield": p.shield, "armor": p.armor, "structure": p.structure, "capacitor": p.capacitor,
			"modules": p.modules.map(func(m): return m.data.display_name)}
		s["nearby_hostiles"] = view.world.get_children().filter(func(c): return c is Ship and c.alive and c.hostile and c.position.distance_to(p.position) < 30000.0).size()
	if view.pursuit:
		s["pursuit"] = {"state": Pursuit.State.keys()[view.pursuit.state], "heat": view.pursuit.heat, "countdown": view.pursuit.countdown}
	var r := view.missions
	if r and r.mission() and r.is_active():
		s["mission"] = {"title": r.mission().title, "objective": r.objective_text()}
	s["profile"] = view.profile.to_dict()
	return s


func pack() -> void:
	if _note.text.strip_edges() != "":
		save()
	var out := Telemetry.pack_report(view.save_path)
	if out == "":
		_info.text = "Couldn't write the report file."
		return
	_info.text = "Report saved:\n%s\nSend that file to the developer. (The folder opens now.)" % out
	OS.shell_open(out.get_base_dir())
