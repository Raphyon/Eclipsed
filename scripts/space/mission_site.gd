class_name MissionSite
extends SpaceObject
## An instanced story site (arc rule 6): built when its mission is active and you're in its
## system, removed when the mission ends. Spawns GroupSpecs by their triggers, tracks tags,
## makes groups scatter, and holds props (convoy, precursor wreck).

signal tag_done(tag: String)
signal convoy_lost

var view: SystemView
var mission_id := ""
var groups: Array[GroupSpec] = []
var static_effect := false
## Tags already finished before this instance was built (respawns after a death skip them).
var done_tags: Array = []
var current_objective := 0

var _spawned := {}  # group index -> true
var _members := {}  # tag -> [ships]
var _finished := {}  # tag -> true (announced)
var _convoy: Array = []
var _convoy_lost := false


func _init() -> void:
	kind = Kind.SITE
	radius = 60.0
	color = Color("#C9A24A")  # Concord gold: story sites stand out from generated (orange) ones


func setup_props(props: PackedStringArray, data_dir_item_taken: bool) -> void:
	for p in props:
		match p:
			"convoy":
				for i in 2:
					var h := view._spawn_ship("res://data/hulls/hauler.tres", "Concord Supply Hauler %d" % (i + 1), position + Vector2(400 * i - 200, 600), [])
					h.friendly = true  # Raiders may shoot it; it's not yours to command.
					h.faction = Factions.CONCORD  # Concord civilians: shooting them is an incident (12.4).
					h.attacked.connect(view._on_civilian_attacked.bind(h))
					h.destroyed.connect(view._on_civilian_destroyed)
					_convoy.append(h)
			"precursor_wreck":
				var w := PrecursorWreck.new()
				w.position = position + Vector2(1500, 0)
				if not data_dir_item_taken:
					w.contents = {"res://data/items/precursor_data_core.tres": 1}
				view.world.add_child(w)


## Spawn whatever is due now (call after setup and whenever objectives move on).
func refresh(objective: int) -> void:
	current_objective = objective
	for i in groups.size():
		if _spawned.has(i):
			continue
		var g := groups[i]
		if done_tags.has(g.tag):
			_spawned[i] = true  # Finished earlier (before a death); don't respawn.
			continue
		if _due(g):
			_spawn_group(i)


func _due(g: GroupSpec) -> bool:
	if g.spawn == "on_accept":
		return true
	if g.spawn.begins_with("objective:"):
		return current_objective >= int(g.spawn.split(":")[1])
	if g.spawn.begins_with("tag_killed:"):
		var t := g.spawn.split(":")[1]
		return done_tags.has(t) or _finished.has(t)
	return false


func _spawn_group(i: int) -> void:
	_spawned[i] = true
	var g := groups[i]
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for n in g.count:
		var data: EnemyData = g.enemy.duplicate()
		if g.aggro_range > 0.0: data.aggro_range = g.aggro_range
		if g.orbit_range > 0.0: data.orbit_range = g.orbit_range
		var ring: Array = Balance.d().mission_spawn_ring
		var pos := position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(float(ring[0]), float(ring[1]))
		var e := view._spawn_enemy(data, pos, self)
		SystemView.scale_enemy(e, g.strength)
		e.set_meta("mission", mission_id)
		e.set_meta("always_drop", g.always_drop)
		e.set_meta("scatter_on", g.scatter_on)
		var ai := _ai(e)
		if ai:
			match g.target:
				"convoy":
					var alive := _convoy.filter(func(c): return is_instance_valid(c) and c.alive)
					if not alive.is_empty(): ai.engage(alive[n % alive.size()])
				"wingman":
					ai.preferred_target = func():
						var w = view.wingmen.filter(func(x): return is_instance_valid(x) and x.alive)
						return w[0] if not w.is_empty() else null
		if not _members.has(g.tag): _members[g.tag] = []
		_members[g.tag].append(e)
		if ai:
			ai.engaged.connect(func(x: EnemyAI): _alert(x.target))


## Everyone in the site joins a fight one of them started (like generated sites).
func _alert(t: Ship) -> void:
	for tag in _members:
		for e in _members[tag]:
			if is_instance_valid(e) and e.alive:
				var ai := _ai(e)
				if ai and ai.state == EnemyAI.State.IDLE: ai.engage(t)


## All groups with `tag` spawned and nobody left alive.
func is_tag_done(tag: String) -> bool:
	if done_tags.has(tag) or _finished.has(tag):
		return true
	for i in groups.size():
		if groups[i].tag == tag and not _spawned.has(i):
			return false
	if not _members.has(tag):
		return false
	return _members[tag].all(func(e): return not is_instance_valid(e) or not e.alive)


func _physics_process(_delta: float) -> void:
	for tag in _members.keys():
		if not _finished.has(tag) and is_tag_done(tag):
			_finished[tag] = true
			_on_tag_done(tag)
	if not _convoy.is_empty() and not _convoy_lost and _convoy.all(func(c): return not is_instance_valid(c) or not c.alive):
		_convoy_lost = true
		convoy_lost.emit()


func _on_tag_done(tag: String) -> void:
	# "The rest will scatter": groups that scatter on this tag spread out to 2.5 km (still inside small-gun falloff).
	for t in _members:
		for e in _members[t]:
			if is_instance_valid(e) and e.alive and e.get_meta("scatter_on", "") == tag:
				var ai := _ai(e)
				if ai: ai.data.orbit_range = Balance.d().mission_scatter_range
	refresh(current_objective)  # tag_killed triggers
	tag_done.emit(tag)


## Remove the site and everything it spawned (mission finished, or rebuilt after a death).
func clear() -> void:
	for t in _members:
		for e in _members[t]:
			if is_instance_valid(e):
				e.alive = false
				e.queue_free()
	for c in _convoy:
		if is_instance_valid(c):
			c.alive = false
			c.queue_free()
	for w in view.world.get_children():
		if w is PrecursorWreck:
			w.queue_free()
	queue_free()


func _ai(e: Ship) -> EnemyAI:
	for c in e.get_children():
		if c is EnemyAI: return c
	return null


func _draw() -> void:
	super._draw()
	draw_arc(Vector2.ZERO, radius * 1.8, 0, TAU, 48, color * Color(1, 1, 1, 0.6), 2.0, true)
