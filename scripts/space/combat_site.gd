class_name CombatSite
extends SpaceObject
## A combat site: stays empty until the player comes within trigger_range, then spawns
## waves of one enemy type around itself. Shooting or getting
## close to any enemy pulls the whole site onto the player. Clearing the last wave
## emits `cleared`; the site then resets after `reset_time` (placeholder until sites
## are generated in step 7).

signal wave_started(site: CombatSite, wave: int, count: int)
signal cleared(site: CombatSite)
signal reset(site: CombatSite)

@export var enemy: EnemyData
## Optional heavier enemy, added per wave (heavies[i] in wave i).
@export var heavy: EnemyData
@export var heavies: PackedInt32Array = PackedInt32Array()
## Enemies per wave.
@export var waves: PackedInt32Array = PackedInt32Array([2, 2])
@export var wave_delay := 4.0
@export var reset_time := 60.0
@export var spawn_radius := 2000.0
## Hostiles only spawn once the player comes this close (center distance).
@export var trigger_range := 0.0  # Set from data/balance.tres when the site is made.
## Danger level of the system it's in: scales bounties and loot.
@export var danger := 1

## Builds one enemy ship: (data, position, site) -> Ship. Set by SystemView / tests.
var spawner: Callable
## Returns the player ship or null (for the spawn trigger). Set by SystemView / tests.
var get_player: Callable
var wave := -1
var alive_enemies: Array = []
var is_cleared := false
var _next_wave_in := 0.0
var _reset_in := 0.0
var _rng := RandomNumberGenerator.new()
## The player this site is fighting; new waves join in straight away.
var _fighting: Ship = null


func _init() -> void:
	kind = Kind.SITE
	radius = 60.0
	color = Color(1.0, 0.4, 0.35)


## Arm the site: it stays empty until the player comes within trigger_range.
func start() -> void:
	_fighting = null
	is_cleared = false
	wave = -1
	_next_wave_in = 0.0


func is_triggered() -> bool:
	return wave >= 0


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if is_cleared:
		_reset_in -= delta
		if _reset_in <= 0.0:
			reset.emit(self)
			start()
		return
	if wave < 0:
		var p = get_player.call() if get_player.is_valid() else null
		if p != null and is_instance_valid(p) and p.alive and not p.docked and position.distance_to(p.position) <= trigger_range:
			_spawn_next_wave()
		return
	alive_enemies = alive_enemies.filter(func(e): return is_instance_valid(e) and e.alive)
	if not alive_enemies.is_empty():
		return
	if wave >= waves.size() - 1:
		is_cleared = true
		_reset_in = reset_time
		cleared.emit(self)
		return
	if _next_wave_in <= 0.0:
		_next_wave_in = wave_delay
	_next_wave_in -= delta
	if _next_wave_in <= 0.0:
		_spawn_next_wave()


## Everyone in the site joins the fight against `player`.
func alert(player: Ship) -> void:
	_fighting = player
	for e in alive_enemies:
		if is_instance_valid(e) and e.alive:
			var ai := _ai_of(e)
			if ai: ai.engage(player)


func _spawn_next_wave() -> void:
	wave += 1
	var count := waves[wave]
	var extra := heavies[wave] if heavy and wave < heavies.size() else 0
	for i in count + extra:
		var a := TAU * (float(i) / (count + extra)) + _rng.randf_range(-0.3, 0.3)
		var pos := position + Vector2.from_angle(a) * spawn_radius * _rng.randf_range(0.6, 1.0)
		var e: Ship = spawner.call(enemy if i < count else heavy, pos, self)
		alive_enemies.append(e)
		var ai := _ai_of(e)
		if ai:
			ai.engaged.connect(func(x: EnemyAI): alert(x.target))
	wave_started.emit(self, wave + 1, count)
	if is_instance_valid(_fighting) and _fighting.alive:
		alert(_fighting)
	else:
		_fighting = null


func _ai_of(e: Ship) -> EnemyAI:
	for c in e.get_children():
		if c is EnemyAI:
			return c
	return null
