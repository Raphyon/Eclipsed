class_name MissionRunner
extends Node
## Plays the intro arc (and later arcs) from data. Story state lives on the pilot
## (profile.story, saved only when docked), never on a ship.
##
## Mission 0 is the tutorial (ship computer, starts on the first undock, skippable). Mission 1
## starts when Reyne calls you after enough Red Tithe kills; later missions are accepted at
## the station. Arc rules (docs/design/intro-arc-static.md): resumable, sequential; dock-only
## saves; death resets the mission to its last completed objective; instanced sites;
## rewards on completion at the giver (dock); quest items are never destroyed.

signal changed  ## Anything the station screen / tracker shows changed.
signal comms(line: DialogueLine)
signal tutorial(key: String, text: String)
signal static_changed(on: bool)

const ARC_PATH := "res://data/missions/intro_static/arc.tres"
const RECOVERY_GUARD := "res://data/enemies/raider.tres"
const RECOVERY_HEAVY := "res://data/enemies/tithe_heavy.tres"

## Ship computer prompts (shown once per pilot, in its voice). Most close by themselves when
## the pilot does the thing (HUD: prompt_done); the rest wait for "Got it".
const TUTORIALS := {
	"undock": "Undock from the station screen. Progress is saved only while docked.",
	"warp": "Warp: select the beacon (Overview, Travel tab) and click Warp, or hold S and click it.",
	"approach": "Approach the target: hold Q and click it, or use Approach in the Selected Item panel.",
	"orbit": "Orbit the target: hold W and click it. A fast orbit makes you harder to hit.",
	"lock": "Lock the target: Ctrl+click it. Locked targets appear along the top of your display.",
	"weapon": "Open fire: F1 to F3 fire your high slots at the active target. With nothing locked, press a weapon, then click a ship.",
	"dock": "Dock: select the station and click Dock, or hold D and click it. From far out, I'll warp us in first.",
	"keep_at_range": "Keep at range: hold E and click the target. Don't sit still against fast ships.",
	"capacitor": "Watch the capacitor, the yellow bar. Boosters, repairers and lasers drain it. Run it dry and we have no teeth.",
	"loot": "Loot: select a wreck and click Loot, or right-click it. Everything goes into our cargo hold.",
	"bounty": "Concord pays bounties the moment a pirate dies. Our balance is top left.",
	"market": "Docked: open the Market to buy a better hull or modules, and Fitting (Alt+F) to refit.",
	"fit_drones": "Fitting (Alt+F, docked): put the Light Drone Bay in a mid slot, then click the drones in the hangar to load them.",
	"hire": "Hire a wingman on the station screen. They fly with us and attack our active target.",
	"drones": "Drones: Shift+F launches them, F sends them at our active target, Shift+R brings them home.",
	"focus": "Focus fire: lock the heavy and make it the active target. The wingman and drones (F) follow your lead.",
}

var view: SystemView
var arc: ArcData
var site: MissionSite = null
var _escort: Ship = null
var _static_on := false
var _arrival_said := false
var _job_m: MissionData = null  # The current job's mission, built from its spec.
var _job_id := ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	arc = load(ARC_PATH)


# --- State (profile.story) ------------------------------------------------------------

func story() -> Dictionary:
	var s: Dictionary = view.profile.story
	if not s.has("arc"):
		s["arc"] = {"id": arc.id, "index": 0, "state": "locked", "objective": 0, "kills": 0, "looted_wreck": false, "item_taken": false, "convoy_lost": false}
	for k in ["flags", "vouchers", "tutorials_seen", "containers"]:
		if not s.has(k): s[k] = []
	if not s.has("tutorials_on"): s["tutorials_on"] = true
	if not s.has("recovery"): s["recovery"] = {}
	if not s.has("jobs"): s["jobs"] = {}  # system id -> job spec (offered / active)
	if not s.has("job_cooldowns"): s["job_cooldowns"] = {}  # system id -> seconds
	if not s.has("visited"): s["visited"] = [GalaxyData.START]
	return s


## After the arc, Reyne hands out repeatable bounty jobs (step 11, JobGen): one offer per
## system you've visited, one active job at a time. st() and mission() then mean the active
## job, so it plays through the same code as arc missions.
func job_mode() -> bool:
	return story().arc.state == "done"


const _NO_JOB := {"state": "none"}


func st() -> Dictionary:
	if not job_mode():
		return story().arc
	var a := active_job()
	return a if not a.is_empty() else _NO_JOB.duplicate()


func mission() -> MissionData:
	if job_mode():
		var j := active_job()
		if j.is_empty():
			return null
		if _job_id != j.id:
			_job_m = JobGen.make(j)
			_job_id = j.id
		return _job_m
	var i: int = st().index
	return arc.missions[i] if i < arc.missions.size() else null


func active_job() -> Dictionary:
	for sys in story().jobs:
		if story().jobs[sys].state == "active":
			return story().jobs[sys]
	return {}


## Offers waiting at Reyne, in system order (Haven first).
func job_offers() -> Array:
	var out := []
	for sys in GalaxyData.SYSTEMS:
		var j: Dictionary = story().jobs.get(sys, {})
		if j.get("state", "") == "offered":
			out.append(j)
	return out


## Seconds until Reyne offers a job in `sys` again (after a decline or abandon there).
func job_cooldown(sys: String) -> float:
	return float(story().job_cooldowns.get(sys, 0.0))


func jobs_done() -> int:
	return int(story().get("jobs_done", 0))


## One offer per visited system that has none and isn't cooling down. The hull you fly doesn't
## matter; the system's danger does.
func ensure_offer() -> void:
	if not job_mode():
		return
	var added := false
	for sys in story().visited:
		if story().jobs.has(sys) or job_cooldown(sys) > 0.0 or not GalaxyData.SYSTEMS.has(sys):
			continue
		_rng.randomize()
		story().jobs[sys] = JobGen.roll(_rng, sys)
		added = true
	if added:
		changed.emit()


func accept_job(sys: String) -> void:
	var j: Dictionary = story().jobs.get(sys, {})
	if j.get("state", "") != "offered" or not active_job().is_empty():
		return
	j.state = "offered"
	_start_job(j)


## Decline an offer, or abandon the active job: Concord standing hit, and no offers in that
## system for a while.
func decline_job(sys: String) -> void:
	var j: Dictionary = story().jobs.get(sys, {})
	if not job_mode() or j.is_empty():
		return
	var was_active: bool = j.state == "active"
	view.telemetry.event("job_abandoned" if was_active else "job_declined", {"job_system": sys, "reward": j.get("reward", 0.0)})
	if was_active:
		_clear_site()
	story().jobs.erase(sys)
	story().job_cooldowns[sys] = Balance.d().job_decline_cooldown
	var d := view.profile.add_standing(Factions.CONCORD, Balance.d().job_decline_standing)
	view.notice.emit("Job in %s %s. %s %+.2f. No jobs there for %d min." % [
		GalaxyData.SYSTEMS[sys].name, "abandoned" if was_active else "declined", Factions.name_of(Factions.CONCORD), d,
		int(Balance.d().job_decline_cooldown / 60.0)])
	if view.docked: view.save_game()
	changed.emit()


func _start_job(j: Dictionary) -> void:
	j.state = "active"
	_start()


func _mark_visited(sys: String) -> void:
	if not story().visited.has(sys):
		story().visited.append(sys)
		if view.docked: ensure_offer()


func is_active() -> bool:
	return st().state == "active"


func objective() -> ObjectiveData:
	var m := mission()
	if m == null or not is_active() or st().objective >= m.objectives.size():
		return null
	return m.objectives[st().objective]


func objective_text() -> String:
	var rec: Dictionary = story().recovery
	if not rec.is_empty():
		return "Recover the %s (secure container in %s)" % [load(rec.item).display_name, GalaxyData.SYSTEMS[rec.system].name]
	var o := objective()
	if o == null:
		return ""
	# Say where the site is when it's in another system (sites only exist in their own).
	var m := mission()
	if m.site and m.site.system != view.current_system and o.type != ObjectiveData.Type.DOCK:
		return "%s (in %s: take the gate)" % [o.text, GalaxyData.SYSTEMS[m.site.system].name]
	return o.text


func has_flag(f: String) -> bool:
	return story().flags.has(f)


# --- Giver (station screen) ------------------------------------------------------------

## Put the current mission in its starting state (see MissionData.start).
func _unlock() -> void:
	var m := mission()
	if m == null:
		st().state = "done"
		return
	match m.start:
		"undock": st().state = "on_undock"
		"call":
			st().state = "waiting"
			st().kills = 0
			if m.unlock_kills <= 0: _call()
		_: st().state = "offered"
	changed.emit()


## The giver calls you (start "call"): docking at the home station then starts the mission.
func _call() -> void:
	st().state = "called"
	for l in mission().lines("call"): comms.emit(l)
	view.notice.emit("%s wants to see you at %s" % [mission().giver, GalaxyData.HOME_STATION])
	changed.emit()


## A Red Tithe ship killed by the player's side (anywhere): counts toward a "call".
func on_tithe_kill() -> void:
	if st().state != "waiting":
		return
	st().kills = int(st().get("kills", 0)) + 1
	if st().kills >= mission().unlock_kills:
		_call()


func is_tutorial() -> bool:
	return mission() != null and mission().skippable and is_active()


## Skip the tutorial: counts as complete (no rewards), the next mission unlocks.
func skip_tutorial() -> void:
	if not is_tutorial():
		return
	_clear_site()
	if not story().flags.has("tutorial_skipped"): story().flags.append("tutorial_skipped")
	view.notice.emit("Tutorial skipped. Tips stay on (turn them off on the station screen).")
	st().index += 1
	st().objective = 0
	_unlock()


func on_docked() -> void:
	if st().state == "locked":
		_unlock()
	if st().state == "called":
		_start()
	if is_active():
		_check()
	if _escort and is_instance_valid(_escort):
		_dismiss_escort()
	ensure_offer()


func offer() -> MissionData:
	return mission() if st().state == "offered" else null


func briefing_lines() -> Array[DialogueLine]:
	var m := mission()
	return m.lines("briefing") if m else ([] as Array[DialogueLine])


func accept() -> void:
	if not job_mode() and offer() != null:
		_start()


func _start() -> void:
	var m := mission()
	if m == null:
		return
	st().state = "active"
	st().objective = 0
	st().looted_wreck = false
	st().item_taken = false
	st().convoy_lost = false
	_arrival_said = false
	view.telemetry.mission_started(m.id, m.title)
	for v in m.accept_vouchers:
		if not story().vouchers.has(v): story().vouchers.append(v)
	for l in m.lines("briefing"): comms.emit(l)
	for l in m.lines("accept"): comms.emit(l)
	_on_objective_started()
	_ensure_site()
	if view.docked: view.save_game()
	changed.emit()


## Voucher use (e.g. free first wingman). Returns true if one was used.
func use_voucher(v: String) -> bool:
	if story().vouchers.has(v):
		story().vouchers.erase(v)
		return true
	return false


# --- Running ----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if view == null:
		return
	var cds: Dictionary = story().job_cooldowns
	for sys in cds.keys():
		cds[sys] = maxf(0.0, float(cds[sys]) - delta)
		if cds[sys] == 0.0:
			cds.erase(sys)
			view.notice.emit("Lt. Reyne has a new job in %s for you at %s." % [GalaxyData.SYSTEMS[sys].name, GalaxyData.HOME_STATION])
			if view.docked: ensure_offer()
	_update_static()
	if is_active() and (site == null or not is_instance_valid(site)):
		_ensure_site()  # Rebuilt after a death (arc rule 5) or a mission start.
	if is_active() or not story().recovery.is_empty():
		_check()


func _check() -> void:
	var rec: Dictionary = story().recovery
	if not rec.is_empty():
		if view.has_ship() and view.player.cargo_count(rec.item) > 0:
			story().recovery = {}
			view.notice.emit("%s recovered. Bring it home." % load(rec.item).display_name)
			_dismiss_escort()
			changed.emit()
		return
	var o := objective()
	if o == null:
		return
	if _objective_met(o):
		_complete_objective()


func _objective_met(o: ObjectiveData) -> bool:
	var p := view.player
	match o.type:
		ObjectiveData.Type.WARP_TO_SITE:
			return view.player_ok() and site != null and is_instance_valid(site) and p.surface_distance_to(site) <= Balance.d().mission_arrive_range and not p.in_warp
		ObjectiveData.Type.KILL_GROUP, ObjectiveData.Type.KILL_TARGET, ObjectiveData.Type.SURVIVE_WAVE:
			if site == null or not is_instance_valid(site):
				return false
			return Array(o.tag.split(",")).all(func(t): return site.is_tag_done(t.strip_edges()))
		ObjectiveData.Type.LOOT_WRECK:
			return st().looted_wreck
		ObjectiveData.Type.LOOT_ITEM:
			return view.has_ship() and view.player.cargo_count(o.item.resource_path) > 0
		ObjectiveData.Type.DOCK:
			return view.docked
		ObjectiveData.Type.FIT_DRONES:
			return view.has_ship() and p.drone_capacity() > 0 and (not p.drone_bay.is_empty() or not view.drones_out.is_empty())
		ObjectiveData.Type.HIRE_WINGMAN:
			return view.wingmen.any(func(w): return is_instance_valid(w) and w.alive)
	return false


func _complete_objective() -> void:
	var m := mission()
	var n: int = st().objective
	for l in m.lines("objective_done:%d" % n): comms.emit(l)
	if m.objectives[n].type == ObjectiveData.Type.WARP_TO_SITE and not _arrival_said:
		_arrival_said = true
		for l in m.lines("arrival"): comms.emit(l)
	if m.objectives[n].type == ObjectiveData.Type.LOOT_ITEM:
		st().item_taken = true
		for l in m.lines("item_recovered"): comms.emit(l)
	st().objective = n + 1
	if st().objective >= m.objectives.size():
		_complete_mission()
		return
	_on_objective_started()
	if site and is_instance_valid(site):
		site.refresh(st().objective)
	changed.emit()


func _on_objective_started() -> void:
	var o := objective()
	if o:
		for k in o.tutorials: _tutorial(k)


func _complete_mission() -> void:
	var m := mission()
	_clear_site()
	_pay(m)
	view.telemetry.mission_completed(m.id, m.title, m.rewards.credits if m.rewards else 0.0)
	for l in m.lines("completion"): comms.emit(l)
	if job_mode():
		story()["jobs_done"] = jobs_done() + 1
		for sys in story().jobs.keys():
			if story().jobs[sys].state == "active": story().jobs.erase(sys)
		ensure_offer()
		view.save_game()
		changed.emit()
		return
	st().index += 1
	st().objective = 0
	var next := mission()
	if next == null:
		st().state = "done"
	elif next.auto_complete:
		# Debrief: dialogue only, starts and completes on this dock.
		st().state = "active"
		_complete_mission()
		return
	else:
		_unlock()
	view.save_game()
	changed.emit()


func _pay(m: MissionData) -> void:
	var r := m.rewards
	var p := view.profile
	p.wallet += r.credits
	var bits := []
	if r.credits > 0.0: bits.append(Fmt.credits(r.credits))
	for f in r.standing:
		var d := p.add_standing(f, float(r.standing[f]))
		bits.append("%s %+.2f" % [Factions.name_of(f), d])
	for path in r.items:
		view.hangar.add(load(path), int(r.items[path]))
		bits.append("%d× %s" % [int(r.items[path]), load(path).display_name])
	for f in r.flags:
		if not story().flags.has(f): story().flags.append(f)
	# Quest items are handed over at the giver.
	if view.has_ship():
		for path in view.player.cargo.keys():
			if load(path) is QuestItemData: view.player.cargo.erase(path)
	view.notice.emit("%s complete%s" % [m.title, (": " + ", ".join(bits)) if not bits.is_empty() else ""])


# --- Sites ------------------------------------------------------------------------------

## Build the active mission's site if we're in its system (arc rule 6), plus recovery guards.
func on_system_built() -> void:
	site = null
	_mark_visited(view.current_system)
	_ensure_site()
	_spawn_containers()


func _ensure_site() -> void:
	if not is_active() or (site != null and is_instance_valid(site)):
		return
	var m := mission()
	if m == null or m.site == null or m.site.system != view.current_system or m.objectives.is_empty():
		return
	var s := MissionSite.new()
	s.view = view
	s.mission_id = m.id
	s.display_name = m.site.display_name
	s.position = _site_position(m.site)
	s.static_effect = m.site.static_effect
	s.groups = m.site.groups
	s.done_tags = _done_tags(m)
	view.world.add_child(s)
	s.setup_props(m.site.props, st().item_taken)
	s.tag_done.connect(func(t: String):
		for l in m.lines("tag_killed:%s" % t): comms.emit(l))
	s.convoy_lost.connect(func():
		st().convoy_lost = true
		for l in m.lines("convoy_lost"): comms.emit(l))
	s.refresh(st().objective)
	site = s


## Tags whose objectives are all completed (so a rebuilt site doesn't respawn them).
func _done_tags(m: MissionData) -> Array:
	var cur: int = st().objective
	var tags := {}
	for i in m.objectives.size():
		for t in m.objectives[i].tag.split(",", false):
			t = t.strip_edges()
			if not tags.has(t): tags[t] = true
			if i >= cur: tags[t] = false
	return tags.keys().filter(func(t): return tags[t])


func _site_position(spec: SiteSpec) -> Vector2:
	match spec.placement:
		"from_station":
			return (view.station.position if view.station else Vector2.ZERO) + spec.position
		"near_gate":
			var g := view.gate_to(spec.gate_to)
			return (g.position if g else Vector2.ZERO) + spec.position
	return spec.position


func _clear_site() -> void:
	if site and is_instance_valid(site):
		site.clear()
	site = null


## Arc rule 5: death resets the mission to its last completed objective. The site is
## rebuilt (fresh enemies) for whatever is still to do. Quest items drop in a container.
func on_player_died(ship: Ship) -> void:
	var dropped := []
	for path in ship.cargo.keys():
		if load(path) is QuestItemData:
			dropped.append(path)
			ship.cargo.erase(path)  # Never goes into the normal wreck roll.
	for path in dropped:
		var rec: Dictionary = story().recovery
		var attempts: int = rec.get("attempts", 0) + 1 if rec.get("item", "") == path else 1
		story().containers.append({"item": path, "system": view.current_system, "x": ship.position.x, "y": ship.position.y, "attempts": attempts})
		story().recovery = {"item": path, "system": view.current_system, "attempts": attempts}
	if not story().recovery.is_empty() and dropped.is_empty():
		story().recovery.attempts = int(story().recovery.get("attempts", 0)) + 1  # Died while recovering.
	_clear_site()
	_dismiss_escort()
	changed.emit()


func _spawn_containers() -> void:
	for c in story().containers:
		if c.system != view.current_system:
			continue
		var box := SecureContainer.new()
		box.position = Vector2(c.x, c.y)
		box.contents = {c.item: 1}
		box.set_meta("story_container", c)
		box.tree_exiting.connect(func():
			if box.contents.is_empty(): story().containers.erase(c))
		view.world.add_child(box)
		var rec: Dictionary = story().recovery
		var attempts := maxi(int(c.attempts), int(rec.get("attempts", 0)) if rec.get("item", "") == c.item else 0)
		_spawn_recovery_guards(box.position, attempts)


## Arc doc: 2× Tithe raider at the container, plus 1× heavy from the second attempt on.
func _spawn_recovery_guards(at: Vector2, attempts: int) -> void:
	var g := MissionSite.new()
	g.view = view
	g.display_name = "Tithe Salvage Group"
	g.position = at + Vector2(0, 400)
	var raiders := GroupSpec.new()
	raiders.enemy = load(RECOVERY_GUARD)
	raiders.count = 2
	raiders.tag = "guards"
	raiders.aggro_range = 15000.0
	g.groups = [raiders]
	if attempts >= 2:
		var heavy := GroupSpec.new()
		heavy.enemy = load(RECOVERY_HEAVY)
		heavy.tag = "guards"
		heavy.aggro_range = 15000.0
		g.groups.append(heavy)
	view.world.add_child(g)
	g.refresh(0)


## Loop protection: after 2 failed recoveries, a free Concord wingman for each further try.
func on_undocked() -> void:
	if st().state == "locked":
		_unlock()
	if st().state == "on_undock":
		_start()
	var rec: Dictionary = story().recovery
	if not rec.is_empty() and int(rec.get("attempts", 0)) > 2 and not (_escort and is_instance_valid(_escort) and _escort.alive):
		_escort = view._spawn_wingman()
		_escort.display_name = "Concord Escort"
		view.notice.emit("Lt. Reyne assigned you a Concord escort for this recovery.")


func _dismiss_escort() -> void:
	if _escort and is_instance_valid(_escort):
		view.wingmen.erase(_escort)
		_escort.alive = false
		_escort.queue_free()
	_escort = null


func on_looted(w: Wreck) -> void:
	if w.get_meta("mission", "") != "" and mission() and w.get_meta("mission") == mission().id:
		st().looted_wreck = true
	_check()


# --- Tutorials and static --------------------------------------------------------------

func _tutorial(key: String) -> void:
	var s := story()
	if not s.tutorials_on or s.tutorials_seen.has(key) or not TUTORIALS.has(key):
		return
	s.tutorials_seen.append(key)
	tutorial.emit(key, TUTORIALS[key])


func set_tutorials(on: bool) -> void:
	story().tutorials_on = on
	changed.emit()


## Comms static near a static site, until the core is recovered ("The static just stopped").
func _update_static() -> void:
	var on: bool = view.player_ok() and site != null and is_instance_valid(site) and site.static_effect \
		and not st().item_taken and view.player.position.distance_to(site.position) <= Balance.d().static_range
	if on != _static_on:
		_static_on = on
		static_changed.emit(on)
