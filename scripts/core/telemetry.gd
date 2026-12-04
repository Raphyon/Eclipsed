class_name Telemetry
extends Node
## Playtest telemetry: local files only, nothing is sent anywhere. Players zip it up and send it
## themselves (feedback window: "Pack report"). One JSON object per line in
##   user://telemetry/session_<date>_<time>.jsonl
## Every event carries t (s this session), play_s (total play time), system, wallet, ship, build.
## Events: session_start, snapshot (every SNAPSHOT s), undock, dock, jump, death, ship_bought,
## ship_sold, mission_start, mission_complete, job_declined, job_abandoned, pursuit_incoming,
## pursuit_landed, pursuit_end, feedback, session_end.

const DIR := "user://telemetry"
const SNAPSHOT := 60.0

var view: SystemView
var path := ""
var t := 0.0
var _file: FileAccess
var _snap := 0.0
## mission id -> {t, deaths} while active (time per mission, deaths during it).
var _missions := {}
var enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if not enabled:
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	path = "%s/session_%s.jsonl" % [DIR, stamp]
	_file = FileAccess.open(path, FileAccess.WRITE)
	event("session_start", {"os": OS.get_name(), "locale": OS.get_locale_language()})


func _process(delta: float) -> void:
	if view == null or view.profile == null:
		return
	t += delta
	view.profile.story["play_s"] = play_s() + delta  # Saved with the pilot (dock saves).
	_snap += delta
	if _snap >= SNAPSHOT:
		_snap = 0.0
		event("snapshot", {"docked": view.docked, "standings": view.profile.standings.duplicate(),
			"pursuit": view.pursuit.state if view.pursuit else 0, "heat": snappedf(view.pursuit.heat, 0.1) if view.pursuit else 0.0})


func play_s() -> float:
	return float(view.profile.story.get("play_s", 0.0)) if view and view.profile else 0.0


## Append one event (flushed at once so a crash loses nothing).
func event(kind: String, data := {}) -> void:
	if _file == null:
		return
	var e := {"e": kind, "t": snappedf(t, 0.1), "play_s": snappedf(play_s(), 1.0), "build": BuildInfo.label()}
	if view and view.profile:
		e["wallet"] = view.profile.wallet
		e["system"] = view.current_system
		e["ship"] = view.player.hull.display_name if view.has_ship() and view.player else ""
	e.merge(data, true)
	_file.store_line(JSON.stringify(e))
	_file.flush()


func mission_started(id: String, title: String) -> void:
	_missions[id] = {"t": t, "deaths": 0}
	event("mission_start", {"id": id, "title": title})


func mission_completed(id: String, title: String, credits: float) -> void:
	var m: Dictionary = _missions.get(id, {})
	_missions.erase(id)
	event("mission_complete", {"id": id, "title": title, "credits": credits,
		"minutes": snappedf((t - float(m.t)) / 60.0, 0.1) if not m.is_empty() else -1.0,
		"deaths": int(m.get("deaths", 0)), "timed_this_session": not m.is_empty()})


func died(data: Dictionary) -> void:
	for id in _missions:
		_missions[id].deaths += 1
	event("death", data)


func close() -> void:
	if _file:
		event("session_end", {"minutes": snappedf(t / 60.0, 0.1)})
		_file.close()
		_file = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		close()


## Zip telemetry, feedback, Godot's logs and the save into user://playtest_report_<date>.zip. Returns its OS path.
static func pack_report(save_path: String) -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	var out := "user://playtest_report_%s.zip" % stamp
	var zip := ZIPPacker.new()
	if zip.open(out) != OK:
		return ""
	for dir in [DIR, FeedbackWindow.DIR, "user://logs"]:  # logs: Godot's own error log (crashes).
		_zip_dir(zip, dir, dir.trim_prefix("user://"))
	if FileAccess.file_exists(save_path):
		zip.start_file("save.json")
		zip.write_file(FileAccess.get_file_as_bytes(save_path))
		zip.close_file()
	zip.close()
	return ProjectSettings.globalize_path(out)


static func _zip_dir(zip: ZIPPacker, dir: String, rel: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		zip.start_file("%s/%s" % [rel, f])
		zip.write_file(FileAccess.get_file_as_bytes("%s/%s" % [dir, f]))
		zip.close_file()
	for sub in d.get_directories():
		_zip_dir(zip, "%s/%s" % [dir, sub], "%s/%s" % [rel, sub])
