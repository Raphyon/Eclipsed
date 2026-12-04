class_name Pursuit
extends Node
## Faction pursuit, minimal v1 slice (step 12; design: balance-and-pursuit.md §6-7).
## Falling standing with the Red Tithe makes it hunt you: pursuit = standing band × system danger.
##   QUIET    no band reached, or a safe system (danger below pursuit_min_danger), or docked.
##   ACTIVE   "Red Tithe activity in <system>": heat builds (entering, time in space, lingering at
##            gates, killing theirs). At the threshold they send hunters.
##   INCOMING "Hunters warping to your location (N s)": a countdown longer than any hull's align
##            time, so an attentive pilot always gets away (no tackle in v1).
## Hunters land on you if you're still near the spot, else they camp the spot a while and leave.
## Each system keeps its own heat; it cools while you're elsewhere or docked (jobs that hand in at
## Haven still build it up). Not saved. Standing decays back toward 0 while you lay low.
## Numbers: data/balance.tres (pursuit_*, standing_decay*).

signal changed

enum State { QUIET, ACTIVE, INCOMING }

var view: SystemView
var state: State = State.QUIET
var heat := 0.0  # Heat in the current system.
var _sys := ""
var _stored := {}  # system -> {heat, at}: heat you left behind, and when.
var _clock := 0.0
var countdown := 0.0
## Where the hunters were sent (locked when the countdown starts).
var target_pos := Vector2.ZERO
## Seconds since the player last killed one of the hunting faction (for standing decay).
var since_kill := 1e9
var rng := RandomNumberGenerator.new()
var _camps: Array = []  # [{beacon, ships, left, id, on_you}]
var _encounters := 0  # Telemetry ids.


func _ready() -> void:
	rng.randomize()


func faction() -> String:
	return Balance.d().pursuit_faction


## The worst band your standing has reached, or {} for none.
static func band_for(standing: float) -> Dictionary:
	var out := {}
	for b in Balance.d().pursuit_bands:
		if standing <= float(b.at):
			out = b
	return out


func band() -> Dictionary:
	return band_for(view.profile.standing(faction()))


func danger() -> int:
	return int(view.system_data().danger)


## Could hunters come for you here, now?
func hunted_here() -> bool:
	return not band().is_empty() and danger() >= Balance.d().pursuit_min_danger


func on_system_entered() -> void:
	if state == State.INCOMING:
		_tel("pursuit_end", {"id": _encounters, "result": "jumped_before_landing", "on_you": false})
	_clear_camps()
	_leave()
	_sys = view.current_system
	_restore()
	_set_state(State.QUIET)
	if view.player_ok() and not view.docked:
		_arm(true)


func on_undocked() -> void:
	_restore()
	_arm(false)


func on_docked() -> void:
	if state == State.INCOMING:
		_tel("pursuit_end", {"id": _encounters, "result": "docked_before_landing", "on_you": false})
	_leave()
	_set_state(State.QUIET)


func on_player_died() -> void:
	if state == State.INCOMING:
		_tel("pursuit_end", {"id": _encounters, "result": "player_died_before_landing", "on_you": false})
	for c in _camps:
		if c.on_you: _tel("pursuit_end", {"id": c.id, "result": "player_died", "on_you": true})
		c.on_you = false  # Counted; the camp may still expire later.
	_set_state(State.QUIET)


## Park this system's heat (it cools from now on).
func _leave() -> void:
	if _sys != "":
		_stored[_sys] = {"heat": heat, "at": _clock}
	heat = 0.0


## Take back this system's heat, cooled for the time away.
func _restore() -> void:
	var st: Dictionary = _stored.get(_sys, {})
	heat = maxf(0.0, float(st.heat) - Balance.d().pursuit_heat_cool * (_clock - float(st.at)) / 60.0) if not st.is_empty() else 0.0
	_stored.erase(_sys)


## A kill of the hunting faction (by the player's side) in this system.
func on_faction_kill() -> void:
	since_kill = 0.0
	if state == State.ACTIVE:
		heat += float(Balance.by_danger(Balance.d().pursuit_heat_per_kill, danger()))


func _arm(entering: bool) -> void:
	if not hunted_here():
		_set_state(State.QUIET)
		return
	if state == State.QUIET:
		if entering:
			heat += float(Balance.by_danger(Balance.d().pursuit_heat_entry, danger()))
		_set_state(State.ACTIVE)
		_first_warning()


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if view == null:
		return
	_clock += delta
	_tick_camps(delta)
	var flying := view.player_ok() and not view.docked
	if flying:
		_decay(delta)
		since_kill += delta
	match state:
		State.QUIET:
			if flying and hunted_here():
				_arm(false)  # Standing fell to a band mid-flight.
		State.ACTIVE:
			if not flying or not hunted_here():
				_set_state(State.QUIET)
				return
			var rate := float(Balance.by_danger(Balance.d().pursuit_heat_per_min, danger())) / 60.0
			if near_gate():
				rate *= Balance.d().pursuit_gate_linger_mult
			heat += rate * delta
			if heat >= Balance.d().pursuit_heat_threshold:
				_send_hunters()
		State.INCOMING:
			countdown -= delta
			if countdown <= 0.0:
				_land()


func near_gate() -> bool:
	if not view.player_ok():
		return false
	for c in view.world.get_children():
		if c is Stargate and view.player.position.distance_to(c.position) <= Balance.d().pursuit_gate_linger_range:
			return true
	return false


func _send_hunters() -> void:
	heat = 0.0
	target_pos = view.player.position
	countdown = Balance.d().pursuit_warning
	_set_state(State.INCOMING)
	_encounters += 1
	_tel("pursuit_incoming", {"id": _encounters, "danger": danger(), "standing": view.profile.standing(faction()), "near_gate": near_gate()})
	view.notice.emit("Red Tithe hunters warping to your location: %d s" % ceili(countdown))


## Hunters arrive: on you if you're still near the spot, else at the spot (they camp it).
func _land() -> void:
	var b := band()
	if b.is_empty():
		b = Balance.d().pursuit_bands[0]
	var p := view.player if view.player_ok() and not view.docked and not view.player.in_warp else null
	var on_you: bool = p != null and p.position.distance_to(target_pos) <= Balance.d().pursuit_follow_range
	var at := p.position if on_you else target_pos
	at = _clear_of_stations(at)
	var r: Array = Balance.d().pursuit_land_range
	var centre := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(float(r[0]), float(r[1]))
	var beacon := SpaceObject.new()
	beacon.display_name = "Red Tithe hunters"
	beacon.kind = SpaceObject.Kind.BEACON
	beacon.position = centre
	beacon.radius = 60.0
	beacon.color = Color(0.85, 0.3, 0.25)
	view.world.add_child(beacon)
	var data: EnemyData = load("res://data/enemies/tithe_scout.tres")
	var n := rng.randi_range(int(b.count[0]), int(b.count[1]))
	var ships := []
	for i in n:
		var e := view.spawn_hunter(data, centre + Vector2.from_angle(TAU * i / n) * 300.0, beacon, float(b.strength))
		ships.append(e)
		if on_you:
			ai_of(e).engage(p)
	_camps.append({"beacon": beacon, "ships": ships, "left": Balance.d().pursuit_camp_time, "id": _encounters, "on_you": on_you})
	_tel("pursuit_landed", {"id": _encounters, "on_you": on_you, "escaped": not on_you, "hunters": n,
		"in_warp": view.player_ok() and view.player.in_warp, "docked": view.docked})
	if on_you:
		view.notice.emit("Red Tithe %s on grid!" % String(b.name).to_lower())
	else:
		view.notice.emit("You slipped them. Red Tithe %s are camping where you were." % String(b.name).to_lower())
	heat = 0.0
	_set_state(State.ACTIVE if view.player_ok() and not view.docked and hunted_here() else State.QUIET)


func _clear_of_stations(at: Vector2) -> Vector2:
	var st := view.station
	var clear := Balance.d().pursuit_station_clearance
	if st != null and at.distance_to(st.position) < clear:
		var dir := (at - st.position).normalized() if at.distance_to(st.position) > 1.0 else Vector2.RIGHT
		return st.position + dir * clear
	return at


## Hunters leave once they've camped long enough and aren't fighting you.
func _tick_camps(delta: float) -> void:
	for c in _camps.duplicate():
		c.ships = c.ships.filter(func(s): return is_instance_valid(s) and s.alive)
		if c.ships.is_empty():
			_tel("pursuit_end", {"id": c.id, "result": "killed_all", "on_you": c.on_you})
			_drop_camp(c)
			continue
		var fighting: bool = c.ships.any(func(s): return ai_of(s) != null and ai_of(s).state == EnemyAI.State.ENGAGE)
		if not fighting:
			c.left -= delta
		if c.left <= 0.0:
			_tel("pursuit_end", {"id": c.id, "result": "camp_expired", "on_you": c.on_you, "left_alive": c.ships.size()})
			for s in c.ships:
				if view.selected == s: view.select(null)
				s.queue_free()
			_drop_camp(c)


func _drop_camp(c: Dictionary) -> void:
	_camps.erase(c)
	if is_instance_valid(c.beacon):
		if view.selected == c.beacon: view.select(null)
		c.beacon.queue_free()


func _clear_camps(result := "left_system") -> void:
	for c in _camps.duplicate():
		_tel("pursuit_end", {"id": c.id, "result": result, "on_you": c.on_you})
		_drop_camp(c)


func _tel(kind: String, data: Dictionary) -> void:
	if view and view.telemetry:
		view.telemetry.event(kind, data)


static func ai_of(s: Ship) -> EnemyAI:
	for c in s.get_children():
		if c is EnemyAI:
			return c
	return null


func camps() -> int:
	return _camps.size()


## Standing drifts back toward 0 while you're undocked and not killing theirs.
func _decay(delta: float) -> void:
	if since_kill < Balance.d().standing_decay_delay:
		return
	for f in Balance.d().standing_decay:
		var s: float = view.profile.standing(f)
		if s < 0.0:
			view.profile.standings[f] = minf(0.0, s + float(Balance.d().standing_decay[f]) * delta / 3600.0)


## One-time comms when you first reach a band.
func _first_warning() -> void:
	var story: Dictionary = view.profile.story
	if story.get("pursuit_warned", false):
		return
	story["pursuit_warned"] = true
	var l := DialogueLine.new()
	l.speaker = "Lt. Tomas Reyne"
	l.text = "Heads up, pilot. The Tithe has put your name on a list. Outside Haven they'll send scouts after you. When you see the alert, warp out. Lay low a while and they'll lose interest."
	if view.hud and view.hud.comms:
		view.hud.comms.say(l)


func _set_state(s: State) -> void:
	if s != state:
		state = s
		changed.emit()


## HUD line, or "" when quiet.
func status_text() -> String:
	match state:
		State.ACTIVE:
			return "RED TITHE ACTIVITY IN %s" % String(view.system_data().name).to_upper()
		State.INCOMING:
			return "HUNTERS WARPING TO YOUR LOCATION: %d s" % ceili(countdown)
	return ""
