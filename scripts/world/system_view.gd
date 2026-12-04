class_name SystemView
extends Node2D
## Build step 1 sandbox: one empty system with the player's ship and a few things to fly
## around. Owns selection and turns input into orders.

const RANGE_PRESETS := [500.0, 1000.0, 2500.0, 5000.0, 10000.0]
const WARP_PRESETS := [0.0, 10000.0, 20000.0, 30000.0, 50000.0]
## Arrowhead formation while travelling: you're the tip, wingmen sit behind-left and
## behind-right at 45 degrees. Leader's frame: x ahead, y right. In a fight they leave
## formation and fly their own ship (orbit the target at their own optimal).
const WING_SLOTS := [Vector2(-350, -350), Vector2(-350, 350)]

## Shown in the HUD for a moment (failed module activations, locks, etc).
signal notice(text: String)

var player: Ship
var selected: SpaceObject
var orbit_range := 1000.0
var keep_range := 2500.0
var warp_range := 0.0

var world: Node2D
var camera: CameraRig
var hud: Hud
var effects: Effects
var missions: MissionRunner
var pursuit: Pursuit
var telemetry: Telemetry
## The current system's station (null in systems without one).
var station: SpaceObject
var current_system := ""
## Wrecks left in other systems this session: {system id: [{pos, name, contents, owner}]}.
var _stored_wrecks := {}
var _site_rng := RandomNumberGenerator.new()
## Saved state (wallet, hangar, ships, wingmen). Saved only while docked.
var profile := PlayerProfile.new()
var save_path := "user://save.json"
var hangar: Hangar:
	get: return profile.hangar
## In the station. The player ship (if any) is out of space while docked.
var docked := false
## Dock / loot that waits until we're in range: {kind: "dock"|"loot", target}.
var pending_action := {}
## The player's drones currently in space, and hired wingmen.
var drones_out: Array = []
## Wrecks looted this session (the ship computer's "loot" prompt watches it).
var loot_count := 0
var wingmen: Array = []

## Left-drag on empty space (screen space). With Ctrl/Shift/Q/W/E held at the start it
## draws a box; with no key held it pans the camera. Either only kicks in once the mouse
## moves DRAG_THRESHOLD pixels, so plain clicks stay clicks.
const DRAG_THRESHOLD := 8.0
enum Drag { NONE, BOX, PAN }
var drag_active := false  # True while a box is being drawn (the overlay shows it).
var drag_from := Vector2.ZERO
var drag_to := Vector2.ZERO
var _drag_mode: Drag = Drag.NONE
var _drag_moved := false

## EVE-style "waiting" weapon: pressing a weapon with no locked target arms it; the next
## lockable ship you click gets locked and the weapon fires once the lock completes.
## Right-click or Esc cancels. Index into player.modules, or -1.
var armed_module := -1
## Locks started by an armed weapon: [{module, target}]. Fires when the lock lands.
var queued_shots: Array = []


func _ready() -> void:
	Controls.register()
	var new_game := not profile.load_from(save_path)
	if new_game:
		profile.new_game()

	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	var stars := Starfield.new()
	bg.add_child(stars)

	world = Node2D.new()
	world.name = "World"
	add_child(world)
	effects = Effects.new()
	_site_rng.randomize()
	missions = MissionRunner.new()
	missions.view = self
	add_child(missions)
	telemetry = Telemetry.new()
	telemetry.view = self
	add_child(telemetry)
	pursuit = Pursuit.new()
	pursuit.view = self
	add_child(pursuit)
	_build_system(GalaxyData.START)

	var overlay := OrderOverlay.new()
	overlay.view = self
	add_child(overlay)
	add_child(effects)

	camera = CameraRig.new()
	add_child(camera)
	camera.make_current()
	stars.camera = camera

	hud = Hud.new()
	hud.view = self
	add_child(hud)
	select(null)

	# EVE: you start (and after a loss, wake up) docked.
	docked = true
	_board(profile.active)
	for i in profile.wingmen:
		_spawn_wingman()
	camera.look_at_object(station)
	missions.on_docked()  # Arc rule 3: mission 1 unlocks on the first dock.
	if new_game:
		save_game()


# --- Systems, gates and generated sites -------------------------------------------

func system_data() -> Dictionary:
	return GalaxyData.SYSTEMS[current_system]


## Clear space (keeping the player, wingmen and drones if they're in it) and build `id`.
func _build_system(id: String) -> void:
	var keep: Array = [player] + wingmen + drones_out
	if current_system != "":
		_stored_wrecks[current_system] = world.get_children().filter(func(w): return w is Wreck and not w.contents.is_empty()).map(
			func(w): return {"pos": w.position, "name": w.display_name, "contents": w.contents.duplicate(), "owner": w.owner_is_player})
	for c in world.get_children():
		if not keep.has(c):
			world.remove_child(c)
			c.queue_free()
	current_system = id
	station = null
	var d: Dictionary = GalaxyData.SYSTEMS[id]
	if d.has("station"):
		station = _add_static(d.station.name, SpaceObject.Kind.STATION, d.station.pos, 260.0, Color(0.6, 0.75, 0.9))
	for dest in d.gates:
		var g := Stargate.new()
		g.destination = dest
		g.display_name = "Stargate (%s)" % GalaxyData.SYSTEMS[dest].name
		g.position = d.gates[dest]
		world.add_child(g)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for belt in d.get("belts", []):
		for i in belt.count:
			var p: Vector2 = belt.pos + Vector2(rng.randf_range(-2500, 2500), rng.randf_range(-1800, 1800))
			_add_static("%s %d" % [belt.name, i + 1], SpaceObject.Kind.ASTEROID, p, rng.randf_range(50, 160), Color(0.6, 0.55, 0.5))
	for w in _stored_wrecks.get(id, []):
		var wreck := Wreck.new()
		wreck.position = w.pos
		wreck.display_name = w.name
		wreck.contents = w.contents
		wreck.owner_is_player = w.owner
		world.add_child(wreck)
	_stored_wrecks.erase(id)
	if d.get("extras", []).has("hauler"):
		_respawning(func():
			var ai := PatrolAI.new()
			ai.waypoints = PackedVector2Array([Vector2(2500, 1500), Vector2(8000, -3200), Vector2(-4000, 2500), Vector2(-1500, -2500)])
			var h := _spawn_ship("res://data/hulls/hauler.tres", "Civilian Hauler", Vector2(2500, 1500), [], ai)
			h.faction = Factions.CONCORD  # A Concord civilian.
			h.attacked.connect(_on_civilian_attacked.bind(h))
			h.destroyed.connect(_on_civilian_destroyed)
			return h)
	for i in int(Balance.d().sites_per_system.get(current_system, 2)):
		_spawn_generated_site()
	if missions:
		missions.on_system_built()
	if pursuit:
		pursuit.on_system_entered()


## A random combat site for this system's danger level, away from stations and gates.
func _spawn_generated_site() -> CombatSite:
	var d := system_data()
	var avoid: Array = d.gates.values() + ([d.station.pos] if d.has("station") else [])
	avoid += world.get_children().filter(func(c): return c is CombatSite or c is MissionSite).map(func(c): return c.position)
	avoid += GalaxyData.FIXED_SITES.get(current_system, [])
	var pos := Vector2.ZERO
	for attempt in 50:
		pos = Vector2.from_angle(_site_rng.randf() * TAU) * _site_rng.randf_range(Balance.d().site_clearance, d.radius * 0.9)
		if avoid.all(func(a): return pos.distance_to(a) >= Balance.d().site_clearance):
			break
	var danger: int = d.danger
	var site := CombatSite.new()
	site.display_name = "%s (L%d)" % [Balance.by_danger(Balance.d().site_names, danger), danger]
	site.danger = danger
	site.position = pos
	site.enemy = load("res://data/enemies/raider.tres")
	site.waves = PackedInt32Array(Balance.by_danger(Balance.d().site_waves, danger))
	site.heavy = load("res://data/enemies/tithe_heavy.tres")
	site.heavies = PackedInt32Array(Balance.by_danger(Balance.d().site_heavies, danger))
	site.wave_delay = Balance.d().site_wave_delay
	site.spawn_radius = Balance.d().site_spawn_radius
	site.trigger_range = Balance.d().site_trigger_range
	site.reset_time = 1e9  # We replace cleared sites with new ones elsewhere instead.
	site.spawner = _spawn_enemy
	site.get_player = func(): return player if player_ok() else null
	var sys := current_system
	site.wave_started.connect(func(st: CombatSite, w: int, c: int):
		if w > 1: notice.emit("%s: wave %d of %d (%d× %s)" % [st.display_name, w, st.waves.size(), c, st.enemy.display_name]))
	site.cleared.connect(func(st: CombatSite):
		notice.emit("%s cleared! A new site will appear somewhere in %s." % [st.display_name, d.name])
		get_tree().create_timer(Balance.d().site_respawn).timeout.connect(func():
			if current_system == sys and is_instance_valid(st):
				if selected == st: select(null)
				st.queue_free()
				_spawn_generated_site()))
	world.add_child(site)
	site.start()
	return site


func gate_to(dest: String) -> Stargate:
	for c in world.get_children():
		if c is Stargate and c.destination == dest:
			return c
	return null


## Jump now if in range of `g`, else approach and jump on arrival.
func request_jump(g: Stargate) -> void:
	if not player_ok() or not is_instance_valid(g):
		return
	if player.surface_distance_to(g) <= Balance.d().jump_range:
		jump(g)
	elif player.cmd_warp(g, 0.0) == "":
		# Out of range: warp to the gate and jump on landing (like docking).
		pending_action = {"kind": "jump", "target": g}
		notice.emit("Warping to %s to jump" % g.display_name)
	else:
		pending_action = {"kind": "jump", "target": g}
		player.cmd_approach(g)
		notice.emit("Approaching %s to jump" % g.display_name)


func jump(g: Stargate) -> void:
	if not player_ok() or player.in_warp:
		return
	pending_action = {}
	cancel_armed()
	queued_shots.clear()
	_scoop_nearby_drones()
	for t in Array(player.locked) + player.locking.map(func(l): return l.target):
		player.unlock(t)
	var from := current_system
	var travellers: Array = [player] + wingmen.filter(func(w): return is_instance_valid(w) and w.alive) + drones_out.filter(func(d): return is_instance_valid(d) and d.alive)
	for t in travellers:
		world.remove_child(t)
	_build_system(g.destination)
	var arrive := gate_to(from)
	var at: Vector2 = arrive.position if arrive else Vector2.ZERO
	var out := (-at).normalized() if at.length() > 1.0 else Vector2.RIGHT
	player.position = at + out * (arrive.radius + player.radius + 600.0 if arrive else 0.0)
	player.velocity = Vector2.ZERO
	player.rotation = out.angle()
	player.cmd_stop()
	for t in travellers:
		if t != player:
			var ai := _companion_ai(t)
			t.position = player.position + (ai.formation_offset.rotated(out.angle()) if ai else Vector2(150, 0))
			t.velocity = Vector2.ZERO
			t.cmd_stop()
	for t in travellers:
		world.add_child(t)
	select(null)
	camera.look_at_object(player)
	var d := system_data()
	notice.emit("Jumped to %s (danger %d)" % [d.name, d.danger])
	telemetry.event("jump", {"from": from})


## Warp to `o`, landing `range_m` short (or the default warp range).
func request_warp(o: SpaceObject, range_m := -1.0) -> void:
	if not player_ok() or o == null or not is_instance_valid(o) or o == player:
		return
	var err := player.cmd_warp(o, range_m if range_m >= 0.0 else warp_range)
	if err != "":
		notice.emit(err)
		return
	pending_action = {}
	notice.emit("Aligning to %s" % o.display_name)


func _scoop_nearby_drones() -> void:
	var lost := 0
	for d in drones_out.duplicate():
		if not (is_instance_valid(d) and d.alive):
			continue
		if d.surface_distance_to(player) <= Balance.d().drone_auto_scoop:
			_scoop_drone(d)
		else:
			lost += 1
			drones_out.erase(d)
			d.alive = false
			d.queue_free()
	if lost > 0:
		notice.emit("%d drone(s) left behind and lost" % lost)


func _spawn_enemy(data: EnemyData, pos: Vector2, home: SpaceObject) -> Ship:
	var ai := EnemyAI.new()
	ai.data = data
	ai.home = home
	ai.get_player = func(): return player if player_ok() else null
	ai.get_wrecks = func(): return world.get_children().filter(func(w): return w is Wreck and w.owner_is_player and not w.contents.is_empty())
	ai.wreck_taken.connect(func(_ai, w: Wreck, destroyed: bool):
		if destroyed: effects.explode(w.position, w.radius)
		notice.emit("A %s %s your wreck" % [data.display_name, "destroyed" if destroyed else "looted"]))
	ai.idle_orbit = randf_range(800.0, 2200.0)
	var e := _make_ship(data.hull, data.display_name, pos, data.fit, ai)
	e.hostile = true
	e.faction = data.faction
	var danger: int = home.danger if home is CombatSite else int(system_data().danger)
	if home is CombatSite:
		var tr: Dictionary = Balance.d().crew_traits.get(danger, {})
		scale_enemy(e, float(tr.get("strength", Balance.by_danger(Balance.d().enemy_strength, danger))))  # Danger has teeth.
		apply_crew_traits(e, tr, home)
	e.destroyed.connect(_on_enemy_destroyed.bind(data, danger, home is CombatSite))
	return e


## A pursuit hunter (step 12): scaled by its standing band's strength, pays like a site kill.
func spawn_hunter(data: EnemyData, pos: Vector2, home: SpaceObject, strength: float) -> Ship:
	var ai := EnemyAI.new()
	ai.data = data
	ai.home = home
	ai.get_player = func(): return player if player_ok() else null
	ai.idle_orbit = randf_range(800.0, 2200.0)
	var e := _make_ship(data.hull, data.display_name, pos, data.fit, ai)
	e.hostile = true
	e.faction = data.faction
	e.set_meta("hunter", true)
	scale_enemy(e, strength)
	e.destroyed.connect(_on_enemy_destroyed.bind(data, int(system_data().danger), true))
	return e


## Deadreach crews: linked hulls (damage shared across the site's crew) and capacitor-leeching guns.
static func apply_crew_traits(e: Ship, tr: Dictionary, site: Node) -> void:
	if tr.is_empty():
		return
	e.cap_leech = float(tr.get("leech", 0.0))
	if float(tr.get("link", 0.0)) > 0.0:
		if not site.has_meta("crew_link"):
			site.set_meta("crew_link", [])
		var g: Array = site.get_meta("crew_link")
		var live := g.filter(func(m): return is_instance_valid(m) and m.alive)
		g.clear()
		g.append_array(live)
		g.append(e)
		e.link_group = g
		e.link_share = float(tr.link)
		e.link_range = float(tr.get("link_range", 6000.0))


## Scale an enemy's HP and damage (danger strength, mission "intro crews", job captains).
static func scale_enemy(e: Ship, strength: float) -> void:
	if strength == 1.0:
		return
	var h: ShipHull = e.hull.duplicate()
	h.shield_hp *= strength
	h.armor_hp *= strength
	h.structure_hp *= strength
	e.hull = h
	e.set_layout(e.layout)
	e.damage_scale = strength


## Bounty and loot wreck for kills made by the player's side (player, drones, wingmen).
func _on_enemy_destroyed(e: Ship, data: EnemyData, danger: int, in_site := false) -> void:
	var by = e.last_attacker
	if by == null or not is_instance_valid(by) or not by.friendly:
		return
	# Mission enemies pay their own (smaller) share: the mission reward is their payout.
	var in_mission: bool = e.get_meta("mission", "") != ""
	# Reyne's jobs pay kills like generated sites (the job reward is the premium on top).
	if in_mission and String(e.get_meta("mission", "")).begins_with("job_"):
		in_mission = false
		in_site = true
	var bounty := bounty_for(data, danger)
	if in_site:
		bounty = roundf(bounty * float(Balance.by_danger(Balance.d().site_bounty_scale, danger)))  # Generated sites: the economy knob.
	elif in_mission:
		bounty = roundf(bounty * Balance.d().mission_bounty_scale)
	if bounty > 0:
		profile.wallet += bounty
	var st := ""
	if data.faction == Factions.TITHE:
		var ch := profile.standing_event("kill_tithe", danger)
		missions.on_tithe_kill()  # Counts toward Reyne's call (mission 1).
		pursuit.on_faction_kill()
		st = ", %s %+.2f" % [Factions.name_of(Factions.CONCORD), ch.get(Factions.CONCORD, 0.0)]
	notice.emit("%s destroyed: bounty %s%s" % [data.display_name, Fmt.credits(bounty), st])
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var drops := roll_loot(data, danger, rng, Balance.d().mission_loot_scale if in_mission else (float(Balance.by_danger(Balance.d().site_loot_scale, danger)) if in_site else 1.0))
	if drops.is_empty() and e.get_meta("always_drop", false):
		drops = Balance.d().always_drop_fallback.duplicate()  # Loot objectives must stay possible.
	if not drops.is_empty():
		var w := Wreck.new()
		w.display_name = "Wreck: %s" % data.display_name
		w.position = e.position
		w.contents = drops
		w.set_meta("mission", e.get_meta("mission", ""))
		world.add_child.call_deferred(w)


## Shooting a Concord civilian costs Concord standing once per incident (no crime system in v1;
## the v3 Concord response fleet is not built). Only the player's own weapons count.
func _on_civilian_attacked(by: Ship, victim: Ship) -> void:
	if by == null or by != player:
		return  # Drones and wingmen never trigger it.
	_civilian_incident(victim, "hit")


func _on_civilian_destroyed(victim: Ship) -> void:
	if victim.last_attacker == null or victim.last_attacker != player:
		return
	_civilian_incident(victim, "destroyed")


func _civilian_incident(victim: Ship, what: String) -> void:
	var b := Balance.d()
	var now := Time.get_ticks_msec() / 1000.0
	var open: bool = now < float(victim.get_meta("incident_until", -1.0))
	victim.set_meta("incident_until", now + b.civilian_incident_window)
	if open:
		return  # Same incident: no further penalty.
	var before := profile.standing(Factions.CONCORD)
	var after := maxf(before + b.civilian_incident_standing, minf(before, b.civilian_incident_floor))
	profile.standings[Factions.CONCORD] = after
	notice.emit("Attacking a Concord civilian: Concord Authority %+.2f" % (after - before))
	telemetry.event("civilian_incident", {"victim": victim.display_name, "what": what, "concord_change": after - before})


static func bounty_for(data: EnemyData, danger: int) -> float:
	return roundf(data.bounty * float(Balance.by_danger(Balance.d().bounty_multiplier, danger)))


## Loot table roll: chance and stack multipliers per danger come from data/balance.tres.
static func roll_loot(data: EnemyData, danger: int, rng: RandomNumberGenerator, chance_scale := 1.0) -> Dictionary:
	var out := {}
	var boost: float = Balance.by_danger(Balance.d().loot_chance_multiplier, danger) * chance_scale
	var stacks: float = Balance.by_danger(Balance.d().loot_stack_multiplier, danger)
	for entry in data.loot:
		if rng.randf() < minf(1.0, float(entry.chance) * boost):
			var n := rng.randi_range(int(entry.min), int(entry.max))
			if int(entry.max) > 1:
				n = int(n * stacks)
			out[entry.item] = int(out.get(entry.item, 0)) + n
	return out


# --- Player ship lifecycle: board, dock, undock, loss --------------------------------

## Make ship record `i` the active ship (docked). -1 = no ship.
func _board(i: int) -> void:
	if has_ship():
		profile.ships[profile.active] = PlayerProfile.record_from_ship(player)
		player.free()  # Not in the scene while docked.
	player = null
	profile.active = i
	if i < 0 or i >= profile.ships.size():
		profile.active = -1
		return
	var s := PlayerProfile.ship_from_record(profile.ships[i])
	s.display_name = "You (%s)" % s.hull.display_name
	s.position = station.position
	s.docked = true
	s.friendly = true
	s.infinite_ammo = false  # Magazines load from cargo when undocking.
	for m in s.modules:
		if m.uses_ammo(): m.ammo = 0
	s.add_to_group("player")
	_wire_ship(s)
	s.module_failed.connect(func(m, reason): notice.emit("%s: %s" % [m.data.display_name, reason]))
	s.destroyed.connect(_on_player_destroyed)
	s.warp_started.connect(func(_x): _scoop_nearby_drones())
	player = s
	for w in wingmen:
		if is_instance_valid(w): _companion_ai(w).owner_ship = player


## Switch to another owned ship (station screen).
func board(i: int) -> void:
	if docked and i != profile.active:
		_board(i)
		save_game()
		hangar.changed.emit()  # Station and fitting screens list the ships.


func get_free_corvette() -> String:
	if not docked:
		return "Dock first"
	if profile.has_free_corvette():
		notice.emit("You already have a free corvette")
		return "Already have one"
	profile.ships.append(PlayerProfile.free_corvette_record())
	if profile.active < 0:
		_board(profile.ships.size() - 1)
	save_game()
	hangar.changed.emit()
	return ""


## Dock now if in range, else fly to the station and dock on arrival (EVE).
func request_dock() -> void:
	if not player_ok():
		return
	if station == null:
		notice.emit("No station in %s" % system_data().name)
		return
	if player.surface_distance_to(station) <= Balance.d().dock_range:
		dock()
	elif player.cmd_warp(station, 0.0) == "":
		# Out of range: warp to the station and dock on landing.
		pending_action = {"kind": "dock", "target": station}
		notice.emit("Warping to %s to dock" % station.display_name)
	else:
		pending_action = {"kind": "dock", "target": station}
		player.cmd_approach(station)
		notice.emit("Approaching %s to dock" % station.display_name)


func dock() -> void:
	if not player_ok() or station == null or player.in_warp:
		return
	pending_action = {}
	cancel_armed()
	queued_shots.clear()
	for d in drones_out.duplicate():  # Drones come in with you.
		if is_instance_valid(d) and d.alive:
			_scoop_drone(d)
	for t in Array(player.locked) + player.locking.map(func(l): return l.target):
		player.unlock(t)
	for m in player.modules:
		m.deactivate()
	player.cmd_stop()
	player.velocity = Vector2.ZERO
	# Loot in cargo goes to the hangar (ammo stays aboard), and the station repairs
	# everything for free (for now). Loaded magazines go back into cargo.
	for m in player.modules:
		if m.uses_ammo() and m.ammo > 0:
			player.cargo[m.data.charge.resource_path] = player.cargo_count(m.data.charge.resource_path) + m.ammo
			m.ammo = 0
	var unloaded := 0
	for path in player.cargo.keys():
		if not (load(path) is ChargeData) and not (load(path) is QuestItemData):
			hangar.add(load(path), player.cargo[path])
			unloaded += player.cargo[path]
			player.cargo.erase(path)
	player.shield = player.max_shield()
	player.armor = player.max_armor()
	player.structure = player.max_structure()
	player.capacitor = player.max_capacitor()
	for e in player.drone_bay:
		e.shield = e.data.hull.shield_hp
		e.armor = e.data.hull.armor_hp
		e.structure = e.data.hull.structure_hp
	world.remove_child(player)
	player.docked = true
	docked = true
	if selected == player:
		select(null)
	camera.look_at_object(station)
	pursuit.on_docked()
	missions.on_docked()
	telemetry.event("dock", {"unloaded": unloaded})
	save_game()
	notice.emit("Docked at %s. Repaired%s. Game saved." % [station.display_name, ", %d items unloaded to hangar" % unloaded if unloaded > 0 else ""])


func undock() -> void:
	if not docked:
		return
	if not has_ship():
		notice.emit("No ship: board one or get a free corvette")
		return
	save_game()
	var dir := Vector2.from_angle(randf() * TAU)
	player.position = station.position + dir * (station.radius + player.radius + 250.0)
	player.rotation = dir.angle()
	player.velocity = dir * 50.0
	player.docked = false
	docked = false
	player.load_magazines()
	world.add_child(player)
	camera.look_at_object(player)
	pursuit.on_undocked()
	missions.on_undocked()
	telemetry.event("undock")


func _on_player_destroyed(s: Ship) -> void:
	cancel_armed()
	queued_shots.clear()
	pending_action = {}
	for d in drones_out:  # Abandoned drones are lost with the ship.
		if is_instance_valid(d) and d.alive: d.destroy()
	drones_out.clear()
	var killer = s.last_attacker
	telemetry.died({"hull": s.hull.display_name, "hull_value": s.hull.value,
		"modules_value": s.modules.reduce(func(a, m): return a + m.data.value, 0.0),
		"killer": killer.display_name if killer != null and is_instance_valid(killer) else "",
		"danger": int(system_data().danger), "in_mission": missions.is_active(),
		"mission": missions.mission().title if missions.is_active() and missions.mission() else "",
		"pursuit": Pursuit.State.keys()[pursuit.state], "hunters_near": pursuit.camps() > 0,
		"x": s.position.x, "y": s.position.y})
	pursuit.on_player_died()
	missions.on_player_died(s)  # Quest items leave the cargo for a secure container first.
	# Wreck: some of the fit, drones and cargo survive (EVE-style drops).
	var items: Array = s.layout.filter(func(m): return m != null).map(func(m): return [m.resource_path, 1])
	items += s.drone_bay.map(func(e): return [e.data.resource_path, 1])
	for path in s.cargo:
		items.append([path, s.cargo[path]])
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var w := Wreck.new()
	w.display_name = "Wreck: %s" % s.hull.display_name
	w.position = s.position
	w.owner_is_player = true
	w.contents = Wreck.roll_contents(items, Balance.d().wreck_drop_chance, rng)
	world.add_child.call_deferred(w)
	# Insurance: hull only, half its value. Free hulls are worth nothing.
	var payout := PlayerProfile.insurance_payout(s.hull)
	profile.wallet += payout
	profile.ships.remove_at(profile.active)
	profile.active = -1
	var ins := "Insurance paid %s." % Fmt.credits(payout) if payout > 0 else "Free ship: no insurance."
	notice.emit("Ship lost. %s Your wreck holds %d items." % [ins, w.item_count()])
	get_tree().create_timer(Balance.d().wake_up_time).timeout.connect(func():
		player = null
		if current_system != GalaxyData.START:
			for x in wingmen:  # Wingmen head home with you.
				if is_instance_valid(x) and x.alive: world.remove_child(x)
			_build_system(GalaxyData.START)
			for x in wingmen:
				if is_instance_valid(x) and x.alive:
					x.position = station.position + Vector2(station.radius + 400, 0) + _companion_ai(x).formation_offset
					world.add_child(x)
		docked = true
		camera.look_at_object(station)
		missions.on_docked()
		save_game()
		notice.emit("You wake up at %s. Board a ship or get a free corvette." % station.display_name))


## Saves are only made while docked (spec).
func save_game() -> void:
	if not docked:
		return
	if has_ship():
		profile.ships[profile.active] = PlayerProfile.record_from_ship(player)
	profile.wingmen = wingmen.filter(func(x): return is_instance_valid(x) and x.alive).size()
	profile.save(save_path)


# --- Market (station) --------------------------------------------------------------

func market_buy(path: String) -> String:
	if not docked:
		return "Dock to trade"
	var err := profile.buy(path)
	if err != "":
		notice.emit(err)
		return err
	notice.emit("Bought %s%s" % ["%d× " % Market.lot(path) if Market.lot(path) > 1 else "", load(path).display_name])
	telemetry.event("buy", {"item": load(path).display_name, "ship": load(path) is ShipHull})
	save_game()
	hangar.changed.emit()  # Ship purchases don't touch the item hangar: redraw the ship lists too.
	return ""


func market_sell(path: String) -> String:
	if not docked:
		return "Dock to trade"
	var err := profile.sell(path)
	if err != "":
		notice.emit(err)
		return err
	save_game()
	return ""


func market_sell_ship(i: int) -> String:
	if not docked:
		return "Dock to trade"
	# Write the active ship back first so indices and records are current.
	if has_ship():
		profile.ships[profile.active] = PlayerProfile.record_from_ship(player)
	var sold: String = profile.ships[i].name if i < profile.ships.size() else ""
	var err := profile.sell_ship(i)
	if err != "":
		notice.emit(err)
		return err
	telemetry.event("sell_ship", {"sold": sold})
	hangar.changed.emit()
	save_game()
	hangar.changed.emit()
	return ""


func new_game() -> void:
	if not docked:
		return
	missions._clear_site()
	if has_ship():
		player.free()
	player = null
	for x in wingmen:
		if is_instance_valid(x) and x.alive: x.destroy()
	wingmen.clear()
	profile = PlayerProfile.new()
	profile.new_game()
	_board(profile.active)
	missions.on_docked()
	save_game()
	notice.emit("New game started.")


# --- Wrecks -------------------------------------------------------------------------

## Loot now if in range, else approach and loot on arrival.
func request_loot(w: Wreck) -> void:
	if not player_ok() or not is_instance_valid(w):
		return
	if player.surface_distance_to(w) <= Balance.d().loot_range:
		loot_wreck(w)
	else:
		pending_action = {"kind": "loot", "target": w}
		player.cmd_approach(w)


func loot_wreck(w: Wreck) -> void:
	pending_action = {}
	var taken := []
	for path in w.contents.keys():
		var got := player.cargo_add(path, w.contents[path])
		if got > 0:
			taken.append("%s%s" % ["%d× " % got if got > 1 else "", load(path).display_name])
			w.contents[path] -= got
			if w.contents[path] <= 0:
				w.contents.erase(path)
	if not taken.is_empty():
		loot_count += 1
	if taken.is_empty():
		notice.emit("Cargo hold full" if not w.contents.is_empty() else "The wreck is empty")
	else:
		notice.emit("Looted %s (cargo %.0f / %.0f m3)%s" % [", ".join(taken), player.cargo_volume(), player.hull.cargo_capacity,
			"; hold full, items left in the wreck" if not w.contents.is_empty() else ""])
	missions.on_looted(w)
	if w.contents.is_empty() and not (w is PrecursorWreck):
		if selected == w: select(null)
		w.queue_free()


## Move up to `n` charges between hangar and cargo while docked (fitting window).
func load_cargo(path: String, n: int) -> int:
	if not can_refit_here():
		return 0
	var got := player.cargo_add(path, mini(n, hangar.count(load(path))))
	if got > 0:
		hangar.add(load(path), -got)
		player.fit_changed.emit(player)
		save_game()
	elif player.cargo_room() < Ship.item_volume(path):
		notice.emit("Cargo hold full")
	return got


func unload_cargo(path: String) -> void:
	if not can_refit_here():
		return
	if load(path) is QuestItemData:
		notice.emit("Story items stay aboard until you hand them in")
		return
	var n := player.cargo_take(path, player.cargo_count(path))
	hangar.add(load(path), n)
	player.fit_changed.emit(player)
	save_game()


func _process_pending_action() -> void:
	if pending_action.is_empty() or not player_ok():
		return
	var t = pending_action.target
	if not is_instance_valid(t):
		pending_action = {}
		return
	var r: float = {"dock": Balance.d().dock_range, "loot": Balance.d().loot_range, "jump": Balance.d().jump_range}[pending_action.kind]
	if player.surface_distance_to(t) <= r:
		match pending_action.kind:
			"dock": dock()
			"loot": loot_wreck(t)
			"jump": jump(t)
	elif player.order == Ship.Order.WARP and player.order_target == t:
		pass  # Warping there (dock on landing).
	elif player.order == Ship.Order.STOP and pending_action.kind in ["dock", "jump"] and not player.in_warp and player.velocity.length() < 1.0 and player.surface_distance_to(t) < Balance.d().min_warp:
		player.cmd_approach(t)  # Landed just short: close the gap.
	elif player.order != Ship.Order.APPROACH or player.order_target != t:
		pending_action = {}  # The pilot gave another order: cancel.


func _spawn_ship(hull_path: String, n: String, pos: Vector2, fit_paths: Array = [], ai: Node = null) -> Ship:
	var f: Array[ModuleData] = []
	for p in fit_paths:
		f.append(load(p))
	return _make_ship(load(hull_path), n, pos, f, ai)


func _make_ship(hull: ShipHull, n: String, pos: Vector2, f: Array[ModuleData], ai: Node = null) -> Ship:
	var s := Ship.new()
	s.hull = hull
	s.fit = f
	s.display_name = n
	s.position = pos
	s.rng.randomize()
	if ai:
		s.add_child(ai)
	_wire_ship(s)
	world.add_child(s)
	return s


## Effects, lock warnings and selection cleanup for any ship (player ships too).
func _wire_ship(s: Ship) -> void:
	s.weapon_fired.connect(effects.on_weapon_fired)
	s.lock_started.connect(func(by: Ship, t: Ship):
		if t == player and by.hostile:
			notice.emit("%s is locking you" % by.display_name))
	s.destroyed.connect(func(x: Ship):
		effects.explode(x.position, x.radius)
		if selected == x:
			select(null))


## Spawns via `make` now and again Balance.d().npc_respawn after each death.
func _respawning(make: Callable) -> void:
	var s: Ship = make.call()
	var sys := current_system
	s.destroyed.connect(func(_x):
		get_tree().create_timer(Balance.d().npc_respawn).timeout.connect(func():
			if current_system == sys: _respawning(make)))


func _add_static(n: String, k: SpaceObject.Kind, p: Vector2, r: float, c: Color) -> SpaceObject:
	var o := SpaceObject.new()
	o.display_name = n
	o.kind = k
	o.position = p
	o.radius = r
	o.color = c
	world.add_child(o)
	return o


## What the player can see: everything on grid plus celestials (picking, Overview,
## brackets, box select all use this).
func objects() -> Array[SpaceObject]:
	var out: Array[SpaceObject] = []
	for c in world.get_children():
		if c is SpaceObject and not (c is Ship and not (c as Ship).alive) and on_grid(c):
			out.append(c)
	return out


func on_grid(o: SpaceObject) -> bool:
	if o.kind in [SpaceObject.Kind.STATION, SpaceObject.Kind.GATE, SpaceObject.Kind.SITE, SpaceObject.Kind.BEACON]:
		return true
	if o == player:
		return true
	var ref: SpaceObject = player if player_ok() else station
	if ref == null:
		return true
	return ref.position.distance_to(o.position) <= Balance.d().grid_range


## Hide what's off grid, and drop the selection if it leaves the grid.
func _update_grid() -> void:
	for c in world.get_children():
		if c is SpaceObject:
			c.visible = on_grid(c)
	if is_instance_valid(selected) and not on_grid(selected):
		select(null)


func select(obj) -> void:  # Untyped: must accept freed objects.
	selected = obj if is_instance_valid(obj) and not (obj is Ship and not obj.alive) else null
	if hud:
		hud.on_selection_changed()


# --- Orders (target defaults to the selection) -------------------------------

func order_approach(t: SpaceObject = null) -> void:
	t = _order_target(t)
	if t: player.cmd_approach(t)


## range_m < 0 means "use the default" (hotkeys, buttons). A range picked from the menu is
## for this order only; defaults change only via right-click on the Selected Item buttons.
func order_orbit(range_m := -1.0, t: SpaceObject = null) -> void:
	t = _order_target(t)
	if t: player.cmd_orbit(t, range_m if range_m >= 0.0 else orbit_range)


func order_keep_at_range(range_m := -1.0, t: SpaceObject = null) -> void:
	t = _order_target(t)
	if t: player.cmd_keep_at_range(t, range_m if range_m >= 0.0 else keep_range)


func _order_target(t: SpaceObject) -> SpaceObject:
	if t == null:
		t = selected
	if player_ok() and is_instance_valid(t) and t != player:
		return t
	return null


## EVE left-click on an object (in space or in the Overview):
## Ctrl = lock, Ctrl+Shift = unlock, hold Q/W/E = approach/orbit/keep at range.
## Always selects it too.
func click_object(o: SpaceObject) -> void:
	select(o)
	if not player_ok():
		return
	if armed_module >= 0:
		_fire_armed_at(o)
		return
	if Input.is_key_pressed(KEY_CTRL):
		var t := o as Ship
		if Input.is_key_pressed(KEY_SHIFT):
			if t: player.unlock(t)
		else:
			lock_target(o)
	elif Controls.held("order_warp"):
		request_warp(o)
	elif Controls.held("order_dock_jump"):
		if o == station: request_dock()
		elif o is Stargate: request_jump(o)
	elif Controls.held("order_approach"):
		order_approach(o)
	elif Controls.held("order_orbit"):
		order_orbit(-1.0, o)
	elif Controls.held("order_keep_range"):
		order_keep_at_range(-1.0, o)


func lock_target(o: SpaceObject) -> void:
	var t := o as Ship
	if not player_ok() or o == null or o == player:
		return
	if t == null:
		notice.emit("Only ships can be locked")
		return
	var err := player.lock(t)
	if err != "":
		notice.emit(err)


## Lock the selection, or unlock it if already locked/locking (button and menu).
func toggle_lock(obj: SpaceObject = null) -> void:
	if not player_ok():
		return
	var o := obj if obj else selected
	var t := o as Ship
	if t and (player.is_locked(t) or player.is_locking(t)):
		player.unlock(t)
	else:
		lock_target(o)


# --- Fitting ---------------------------------------------------------------------

func can_refit_here() -> bool:
	return docked and has_ship()


## Fit `m` from the hangar into the first empty slot of its type (EVE).
## Returns "" or why not (also shown as a notice).
func fit_module(m: ModuleData) -> String:
	var err := ""
	if not can_refit_here():
		err = "Dock at %s to refit" % GalaxyData.HOME_STATION
	elif hangar.count(m) <= 0:
		err = "None in hangar"
	else:
		err = Fitting.can_add(player.hull, player.fit, m)
	if err != "":
		notice.emit(err)
		return err
	hangar.take(m)
	var l := player.layout.duplicate()
	l[Fitting.first_free(player.hull, l, m.slot)] = m
	_apply_layout(l)
	return ""


## Unfit the module in layout slot `index` back to the hangar; the slot stays empty.
func unfit_module(index: int) -> String:
	if not can_refit_here():
		var err := "Dock at %s to refit" % GalaxyData.HOME_STATION
		notice.emit(err)
		return err
	var l := player.layout.duplicate()
	var m: ModuleData = l[index]
	if m == null:
		return "Empty slot"
	l[index] = null
	_apply_layout(l)
	hangar.add(m)
	return ""


func _apply_layout(l: Array) -> void:
	cancel_armed()
	queued_shots.clear()
	player.set_layout(l)
	save_game()


# --- Drones (EVE: Shift+F launch, F engage, Shift+R return) ---------------------

func _fresh_drone(d: DroneData) -> Dictionary:
	return {"data": d, "shield": d.hull.shield_hp, "armor": d.hull.armor_hp, "structure": d.hull.structure_hp}


func launch_drones() -> void:
	if not player_ok():
		return
	drones_out = drones_out.filter(func(d): return is_instance_valid(d) and d.alive)
	var room: int = player.max_active_drones() - drones_out.size()
	if player.drone_bay.is_empty():
		notice.emit("Drone bay is empty")
		return
	if room <= 0:
		notice.emit("Max %d drones in space" % player.max_active_drones())
		return
	for i in mini(room, player.drone_bay.size()):
		var e: Dictionary = player.drone_bay.pop_front()
		var d: DroneData = e.data
		var ai := CompanionAI.new()
		ai.kind = CompanionAI.Kind.DRONE
		ai.owner_ship = player
		ai.attack_orbit = d.attack_orbit
		var f: Array[ModuleData] = [d.weapon]
		var ship := _make_ship(d.hull, d.display_name, player.position + Vector2.from_angle(randf() * TAU) * 60.0, f, ai)
		ship.friendly = true
		ship.damage_scale = 1.0 + player.hull.bonus("drone_damage")  # Hull role bonus (Patrol Frigate).
		ship.set_meta("drone_data", d)
		ship.shield = e.shield
		ship.armor = e.armor
		ship.structure = e.structure
		ai.returned.connect(_scoop_drone)
		drones_out.append(ship)


func drones_engage() -> void:
	drones_out = drones_out.filter(func(d): return is_instance_valid(d) and d.alive)
	if drones_out.is_empty():
		notice.emit("No drones in space")
		return
	var t := player.active_target
	if not player.target_ok(t) or not player.is_locked(t):
		notice.emit("Drones need a locked target")
		return
	for d in drones_out:
		_companion_ai(d).attack(t)


func drones_return() -> void:
	for d in drones_out:
		if is_instance_valid(d) and d.alive:
			_companion_ai(d).return_to_bay()


func _scoop_drone(d: Ship) -> void:
	if not player_ok() or not d.alive or player.drone_bay.size() >= player.drone_capacity():
		return
	player.drone_bay.append({"data": d.get_meta("drone_data"), "shield": d.shield, "armor": d.armor, "structure": d.structure})
	drones_out.erase(d)
	if selected == d:
		select(null)
	d.alive = false  # Leaves space quietly (no explosion).
	d.queue_free()


## Move a drone from the hangar into the ship's bay (fitting window).
func load_drone(d: DroneData) -> String:
	var err := ""
	if not can_refit_here():
		err = "Dock to load drones"
	elif player.drone_bay.size() >= player.drone_capacity():
		err = "Drone bay full (%d)" % player.drone_capacity()
	elif not player.hull.takes_drone(d):
		err = "The %s takes %s drones only" % [player.hull.display_name, player.hull.max_drone_size]
	elif not hangar.take(d):
		err = "None in hangar"
	if err != "":
		notice.emit(err)
		return err
	player.drone_bay.append(_fresh_drone(d))
	player.fit_changed.emit(player)
	save_game()
	return ""


## Move bay entry `index` back to the hangar (damage is repaired for now; repairs
## proper come with docking in step 6).
func unload_drone(index: int) -> String:
	if not can_refit_here():
		var err := "Dock to unload drones"
		notice.emit(err)
		return err
	var e: Dictionary = player.drone_bay.pop_at(index)
	hangar.add(e.data)
	player.fit_changed.emit(player)
	save_game()
	return ""


# --- Wingmen: attack whatever you target ------------------------------------------

func hire_wingman() -> String:
	wingmen = wingmen.filter(func(w): return is_instance_valid(w) and w.alive)
	var err := ""
	if not docked:
		err = "Wingmen are hired at %s" % GalaxyData.HOME_STATION
	elif wingmen.size() >= Balance.d().max_wingmen:
		err = "Max %d wingmen" % Balance.d().max_wingmen
	elif missions.story().vouchers.has("free_wingman"):
		pass  # Concord voucher: first hire free, no standing check (intro arc).
	elif profile.standing(Factions.CONCORD) < Balance.d().min_hire_standing:
		err = "Wingmen won't sign on while your Concord Authority standing is below %.1f" % Balance.d().min_hire_standing
	elif profile.wallet < wingman_fee():
		err = "Hiring costs %s" % Fmt.credits(wingman_fee())
	if err != "":
		notice.emit(err)
		return err
	if not missions.use_voucher("free_wingman"):
		profile.wallet -= wingman_fee()
	var w := _spawn_wingman()
	save_game()
	notice.emit("%s hired. They attack whatever you target." % w.display_name)
	return ""


## A wingman waiting outside the station (they don't dock).
func wingman_fee() -> float:
	return Factions.wingman_fee(profile.standing(Factions.CONCORD))


func _spawn_wingman() -> Ship:
	var data: EnemyData = load("res://data/wingmen/hired_gun.tres")
	var ai := CompanionAI.new()
	ai.kind = CompanionAI.Kind.WINGMAN
	ai.owner_ship = player
	ai.attack_orbit = data.orbit_range
	var used := wingmen.filter(func(x): return is_instance_valid(x) and x.alive).map(func(x): return _companion_ai(x).formation_offset)
	for slot in WING_SLOTS:
		if not used.has(slot):
			ai.formation_offset = slot
			break
	var w := _make_ship(data.hull, "%s %d" % [data.display_name, wingmen.size() + 1],
		station.position + Vector2(station.radius + 400, 0) + ai.formation_offset, data.fit, ai)
	w.friendly = true
	wingmen.append(w)
	return w


func _companion_ai(s: Ship) -> CompanionAI:
	for c in s.get_children():
		if c is CompanionAI:
			return c
	return null


## The player is in space with a live ship (false while docked or after a loss).
func player_ok() -> bool:
	return has_ship() and not docked


## There is an active, live player ship (docked or not).
func has_ship() -> bool:
	return is_instance_valid(player) and player.alive


func toggle_module(index: int) -> void:
	if player_ok() and index < player.modules.size():
		var m := player.modules[index]
		if armed_module == index or is_queued(index):
			cancel_armed()  # Pressing a waiting weapon again cancels it.
			_unqueue(index)
			return
		if m.is_weapon() and not m.active and not player.is_locked(player.active_target):
			_arm(index)
			return
		var err := m.toggle()
		if err != "":
			notice.emit("%s: %s" % [player.modules[index].data.display_name, err])


func _arm(index: int) -> void:
	armed_module = index
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	notice.emit("%s waiting: click a ship to lock and fire (right-click cancels)" % player.modules[index].data.display_name)


func cancel_armed() -> void:
	if armed_module >= 0:
		armed_module = -1
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


## True if module `index` is armed or waiting for a lock to land.
func is_waiting(index: int) -> bool:
	return armed_module == index or is_queued(index)


func is_queued(index: int) -> bool:
	return queued_shots.any(func(q): return q.module == index)


func _unqueue(index: int) -> void:
	queued_shots = queued_shots.filter(func(q): return q.module != index)


## The armed weapon picks `o` as its target. Non-lockable things are ignored (keep waiting).
func _fire_armed_at(o: SpaceObject) -> void:
	var t := o as Ship
	if t == null or t == player or not t.alive:
		return
	var index := armed_module
	if not player.is_locked(t) and not player.is_locking(t):
		var err := player.lock(t)
		if err != "":
			notice.emit(err)  # Out of range / too many targets: still waiting.
			return
	cancel_armed()
	_unqueue(index)
	queued_shots.append({"module": index, "target": t})
	_process_queued_shots()


## Fire queued weapons whose lock has landed; drop ones whose target is gone.
func _process_queued_shots() -> void:
	if queued_shots.is_empty():
		return
	if not player_ok():
		queued_shots.clear()
		return
	var keep: Array = []
	for q in queued_shots:
		var t = q.target
		if not player.target_ok(t) or not (player.is_locked(t) or player.is_locking(t)):
			continue  # Target died or lock was dropped/broken.
		if player.is_locked(t):
			player.set_active_target(t)
			var m := player.modules[q.module]
			if not m.active:
				var err := m.activate()
				if err != "":
					notice.emit("%s: %s" % [m.data.display_name, err])
			continue
		keep.append(q)
	queued_shots = keep


func _physics_process(delta: float) -> void:
	profile.market.tick(delta)
	_update_grid()
	_process_queued_shots()
	_process_pending_action()


## Index into player.modules of the module in slot position `n` of a rack, or -1.
## Fixed positions (EVE): an empty slot's key does nothing.
func module_in_slot(slot: ModuleData.Slot, n: int) -> int:
	if not player_ok():
		return -1
	var seen := 0
	for i in player.modules.size():
		var m := player.modules[i]
		if m.data.slot == slot and m.rack_pos == n and not m.data.is_passive():
			return i
	return -1


func _has_target() -> bool:
	return player_ok() and is_instance_valid(selected) and selected != player


# --- Input ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("open_fitting", false, true):
			hud.fitting.toggle()
			return
		if event.is_action_pressed("toggle_help", false, true):
			hud.toggle_help()
			return
		if event.is_action_pressed("star_map", false, true):
			hud.toggle_map()
			return
		if event.is_action_pressed("feedback", false, true):
			hud.feedback.open()
			return
	if not player_ok():
		_drag_mode = Drag.NONE
		drag_active = false
		return
	if event is InputEventMouseMotion and _drag_mode != Drag.NONE:
		drag_to = event.position
		if not _drag_moved and drag_to.distance_to(drag_from) >= DRAG_THRESHOLD:
			_drag_moved = true
			if _drag_mode == Drag.PAN:
				camera.pan(drag_from - drag_to)  # Catch up on the movement below the threshold.
		elif _drag_moved and _drag_mode == Drag.PAN:
			camera.pan(-event.relative)
		drag_active = _drag_moved and _drag_mode == Drag.BOX
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _drag_mode == Drag.BOX and _drag_moved:
			_finish_box(event.position)
			get_viewport().set_input_as_handled()
		_drag_mode = Drag.NONE
		_drag_moved = false
		drag_active = false
		return
	if event is InputEventMouseButton and event.pressed:
		# Use the click's own position (not the last known mouse position).
		var wp: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * event.position
		var hit := pick(wp)
		if event.button_index == MOUSE_BUTTON_LEFT:
			if hit:
				click_object(hit)
			elif event.double_click:
				player.cmd_move_to(wp)
			else:
				_drag_mode = Drag.BOX if _box_keys_held() else Drag.PAN
				_drag_moved = false
				drag_from = event.position
				drag_to = event.position
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if armed_module >= 0:
				cancel_armed()  # Right-click only cancels the waiting weapon.
			else:
				if hit:
					select(hit)
				hud.open_context_menu(hit, wp, event.position)
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	# exact_match so F1 and Alt+F1 / Ctrl+F1 stay separate.
	if event.is_action_pressed("order_stop", false, true):
		player.cmd_stop()
	elif event.is_action_pressed("camera_follow", false, true):
		camera.look_at_object(player)
	elif event.is_action_pressed("deselect", false, true):
		if hud.fitting.visible:
			hud.fitting.visible = false
		elif armed_module >= 0:
			cancel_armed()
		else:
			select(null)
	elif event.is_action_pressed("drones_launch", false, true):
		launch_drones()
	elif event.is_action_pressed("drones_engage", false, true):
		drones_engage()
	elif event.is_action_pressed("drones_return", false, true):
		drones_return()
	elif event.is_action_pressed("cycle_target", false, true):
		_cycle_selection()
	else:
		for slot in [ModuleData.Slot.HIGH, ModuleData.Slot.MID, ModuleData.Slot.LOW]:
			for n in Controls.MAX_SLOT_KEYS:
				if event.is_action_pressed(Controls.slot_action(slot, n), false, true):
					var i := module_in_slot(slot, n)
					if i >= 0:
						toggle_module(i)
					get_viewport().set_input_as_handled()
					return


## World-space rectangle of the current (or finished) drag box.
func drag_world_rect(to: Vector2 = drag_to) -> Rect2:
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var a := inv * drag_from
	var b := inv * to
	return Rect2(a, Vector2.ZERO).expand(b)


## Objects (not the player) that the box touches, nearest to the box centre first.
func objects_in_rect(r: Rect2) -> Array[SpaceObject]:
	var out: Array[SpaceObject] = []
	for o in objects():
		if o == player:
			continue
		var closest := o.position.clamp(r.position, r.end)
		if closest.distance_to(o.position) <= o.radius:
			out.append(o)
	var c := r.get_center()
	out.sort_custom(func(a, b): return a.position.distance_to(c) < b.position.distance_to(c))
	return out


## Keys that turn a left-drag into a box instead of a camera pan.
func _box_keys_held() -> bool:
	return Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_SHIFT) \
		or Controls.held("order_approach") or Controls.held("order_orbit") or Controls.held("order_keep_range")


## Same keys as clicking an object, applied to a box (checked on release):
## Ctrl = lock all ships, Ctrl+Shift = unlock all, Q/W/E = order on the object nearest
## the centre. Shift alone just selects the object nearest the centre.
func _finish_box(release_pos: Vector2) -> void:
	var r := drag_world_rect(release_pos)
	var inside := objects_in_rect(r)
	if inside.is_empty():
		return
	var ships: Array = inside.filter(func(o): return o is Ship)
	if Input.is_key_pressed(KEY_CTRL):
		if Input.is_key_pressed(KEY_SHIFT):
			for t in ships:
				player.unlock(t)
		else:
			lock_many(ships)
		return
	click_object(inside[0])  # Applies a held Q/W/E order and selects it.


## Lock ships nearest-first until the lock limit; says how many didn't fit.
func lock_many(ships: Array) -> void:
	var list := ships.filter(func(t): return not player.is_locked(t) and not player.is_locking(t))
	list.sort_custom(func(a, b): return player.surface_distance_to(a) < player.surface_distance_to(b))
	var refused := 0
	var reason := ""
	for t in list:
		var err := player.lock(t)
		if err != "":
			refused += 1
			reason = err
	if refused > 0:
		notice.emit("%d not locked: %s" % [refused, reason])


## Nearest object under the cursor, with a few pixels of slack so small things are clickable.
func pick(world_pos: Vector2) -> SpaceObject:
	var slack := 12.0 / camera.zoom.x
	var best: SpaceObject = null
	var best_score := INF
	for o in objects():
		var score := o.position.distance_to(world_pos) / (o.radius + slack)
		if score <= 1.0 and score < best_score:
			best = o
			best_score = score
	return best


func _cycle_selection() -> void:
	var list := objects().filter(func(o): return o != player)
	if list.is_empty():
		return
	list.sort_custom(func(a, b): return player.surface_distance_to(a) < player.surface_distance_to(b))
	var i := list.find(selected)
	select(list[(i + 1) % list.size()])
