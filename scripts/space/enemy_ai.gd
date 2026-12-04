class_name EnemyAI
extends Node
## Brain for an NPC ship (child of the Ship). One behaviour for v1, EVE-rat style:
##   IDLE    circle the home site; engage the player inside aggro range or when shot.
##   ENGAGE  lock the player, orbit at preferred range, fire, boost shields when low.
##   RETURN  past the leash, or the player is gone: unlock, fly home, then IDLE.
## The site can force the whole group to engage at once (see CombatSite.alert).

signal engaged(ai: EnemyAI)
## We finished with one of the player's wrecks: looted it or blew it up.
signal wreck_taken(ai: EnemyAI, wreck: Wreck, destroyed: bool)

enum State { IDLE, ENGAGE, RETURN, SALVAGE }


const HOME_RADIUS := 3000.0  ## RETURN ends inside this distance of home.

var data: EnemyData
var home: SpaceObject
## Returns the player ship (or null). Set by whoever spawns us; tests pass a lambda.
var get_player: Callable
## Chance to switch to a drone / wingman that shoots us (otherwise they'd be untouchable).
var switch_chance: float = Balance.d().enemy_switch_chance
var rng := RandomNumberGenerator.new()
## Returns the player's wrecks that still hold loot. Set by the spawner (optional).
var get_wrecks: Callable
## Optional: who to go for first when aggro triggers (mission groups that hit your wingman).
var preferred_target: Callable
var _wreck: Wreck = null
var _salvage_left := 0.0
var state: State = State.IDLE
var target: Ship = null
var idle_orbit := 1500.0


func ship() -> Ship:
	return get_parent() as Ship


func _ready() -> void:
	ship().attacked.connect(_on_attacked)


func _physics_process(delta: float) -> void:
	think(delta)


func think(_delta: float) -> void:
	if state == State.SALVAGE and _player() and ship() and ship().surface_distance_to(_player()) <= data.aggro_range:
		_drop_wreck()
		engage(_player())  # Player came back: fight first.
	var s := ship()
	if s == null or not s.alive:
		return
	match state:
		State.IDLE: _idle(s)
		State.ENGAGE: _engage(s)
		State.RETURN: _return(s)
		State.SALVAGE: _salvage(s, _delta)


## Start fighting `t` (the player or one of their drones / wingmen) unless heading home.
func engage(t: Ship) -> void:
	if state == State.SALVAGE:
		_drop_wreck()
		state = State.IDLE
	if state == State.RETURN or t == null or not is_instance_valid(t) or not t.alive:
		return
	var was := state
	target = t
	state = State.ENGAGE
	if was != State.ENGAGE:
		engaged.emit(self)


func _player() -> Ship:
	var p = get_player.call() if get_player.is_valid() else null
	return p if p != null and is_instance_valid(p) and p.alive and not p.docked else null


func _on_attacked(by: Ship) -> void:
	if by == null or not is_instance_valid(by) or not by.alive or not by.friendly:
		return
	if state == State.IDLE:
		engage(by)
	elif state == State.ENGAGE and by != target and rng.randf() < switch_chance:
		target = by  # Turn on the drone / wingman that's shooting us.


func _idle(s: Ship) -> void:
	if is_instance_valid(home) and (s.order != Ship.Order.ORBIT or s.order_target != home):
		s.cmd_orbit(home, idle_orbit)
	s.throttle = 0.35  # Lazy patrol speed.
	var p := _player()
	if p and s.surface_distance_to(p) <= data.aggro_range:
		var pref = preferred_target.call() if preferred_target.is_valid() else null
		engage(pref if pref != null and is_instance_valid(pref) and pref.alive else p)
		return
	# Nothing to fight: go after a player wreck near home (loot it or blow it up).
	if get_wrecks.is_valid() and is_instance_valid(home):
		for w in get_wrecks.call():
			if is_instance_valid(w) and w.claimed_by == null and w.position.distance_to(home.position) <= Balance.d().wreck_search:
				_wreck = w
				w.claimed_by = self
				_salvage_left = Balance.d().salvage_time
				state = State.SALVAGE
				s.throttle = 1.0
				s.cmd_approach(w)
				return


func _engage(s: Ship) -> void:
	s.throttle = 1.0
	if is_instance_valid(target) and target.in_warp:
		_go_home(s)  # Target warped out: give up (it aggroes again if it comes back).
		return
	if not s.target_ok(target):
		# Target died: carry on against the player if still around, else go home.
		var p := _player()
		if p and not p.in_warp and not _beyond_leash(p) and s.surface_distance_to(p) <= data.leash_range:
			target = p
		else:
			_go_home(s)
			return
	if _beyond_leash(s) or _beyond_leash(target):
		_go_home(s)
		return
	if not s.is_locked(target) and not s.is_locking(target):
		# Drop other locks (e.g. after switching targets) to stay within the lock limit.
		for t in Array(s.locked):
			if t != target: s.unlock(t)
	if s.order != Ship.Order.ORBIT or s.order_target != target:
		s.cmd_orbit(target, data.orbit_range)
	if not s.is_locked(target) and not s.is_locking(target):
		s.lock(target)  # Fails silently while out of lock range; we keep closing in.
	if s.is_locked(target):
		s.set_active_target(target)
		for m in s.modules:
			if m.is_weapon() and m.active and m.target != target:
				m.deactivate()  # Re-aim after switching targets.
			if m.is_weapon() and not m.active:
				m.activate()
	_manage_booster(s)


func _salvage(s: Ship, delta: float) -> void:
	if not is_instance_valid(_wreck) or _wreck.contents.is_empty():
		_drop_wreck()
		state = State.IDLE
		return
	if s.surface_distance_to(_wreck) > 500.0:
		if s.order != Ship.Order.APPROACH or s.order_target != _wreck:
			s.cmd_approach(_wreck)
		return
	_salvage_left -= delta
	if _salvage_left <= 0.0:
		var destroyed := rng.randf() < 0.5
		var w := _wreck
		_drop_wreck()
		w.contents.clear()
		wreck_taken.emit(self, w, destroyed)
		w.queue_free()
		state = State.IDLE


func _drop_wreck() -> void:
	if is_instance_valid(_wreck) and _wreck.claimed_by == self:
		_wreck.claimed_by = null
	_wreck = null


## Leash: neither we nor our target may be further than leash_range from home.
func _beyond_leash(o: SpaceObject) -> bool:
	return is_instance_valid(home) and o.position.distance_to(home.position) > data.leash_range


func _manage_booster(s: Ship) -> void:
	for m in s.modules:
		if m.data is ShieldBoosterData:
			var frac := s.shield / s.max_shield()
			if not m.active and frac < data.boost_below and s.capacitor >= m.data.cap_use:
				m.activate()
			elif m.active and not m.stopping and frac > 0.9:
				m.toggle()  # Finish this cycle, then stop.


func _go_home(s: Ship) -> void:
	state = State.RETURN
	target = null
	for t in Array(s.locked) + s.locking.map(func(l): return l.target):
		s.unlock(t)
	for m in s.modules:
		if m.active and not m.stopping:
			m.toggle()
	if is_instance_valid(home):
		s.cmd_approach(home)


func _return(s: Ship) -> void:
	if not is_instance_valid(home) or s.position.distance_to(home.position) < HOME_RADIUS:
		state = State.IDLE
	elif s.order != Ship.Order.APPROACH:
		s.cmd_approach(home)
