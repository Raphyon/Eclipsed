class_name CompanionAI
extends Node
## Brain for the player's drones and wingmen (child of the Ship).
##   Drone:   IDLE orbit the owner; ATTACK only when told (F); RETURN to the bay (Shift+R).
##   Wingman: flies arrowhead formation off the owner's wing; when the owner has an active
##            target it leaves formation and fights at its own orbit range.

signal returned(drone: Ship)  ## A drone reached its owner and should go back in the bay.

enum Kind { DRONE, WINGMAN }
enum State { IDLE, ATTACK, RETURN }

const SCOOP_RANGE := 250.0
## A wingman this far from its formation spot burns its afterburner.
const CATCH_UP := 500.0
const DRONE_IDLE_ORBIT := 600.0

var kind: Kind = Kind.DRONE
var owner_ship: Ship
var state: State = State.IDLE
var target: Ship = null
var attack_orbit := 500.0
## Wingman's spot in the owner's frame (x ahead, y right). Set by whoever hires it.
var formation_offset := Vector2(-350, -350)


func ship() -> Ship:
	return get_parent() as Ship


func _physics_process(delta: float) -> void:
	think(delta)


## Drone command: attack `t` (must be alive).
func attack(t: Ship) -> void:
	if t and is_instance_valid(t) and t.alive and t != owner_ship:
		target = t
		state = State.ATTACK


func return_to_bay() -> void:
	_stop_fighting(ship())
	state = State.RETURN


func think(_delta: float) -> void:
	var s := ship()
	if s == null or not s.alive:
		return
	var owner_ok := owner_ship != null and is_instance_valid(owner_ship) and owner_ship.alive and not owner_ship.docked
	if owner_ok and owner_ship.in_warp and kind == Kind.DRONE:
		return  # Left behind (SystemView scoops nearby drones when warp starts).
	if kind == Kind.WINGMAN:
		# "Attack whatever you target": follow the owner's active target, else follow.
		var t: Ship = owner_ship.active_target if owner_ok else null
		if t != null and s.target_ok(t) and owner_ship.is_locked(t):
			target = t
			state = State.ATTACK
		elif state == State.ATTACK:
			_stop_fighting(s)
			state = State.IDLE
	if kind == Kind.WINGMAN and owner_ok and owner_ship.in_warp and not s.in_warp:
		# Fleet warp: follow the leader to its landing spot, in formation.
		_stop_fighting(s)
		state = State.IDLE
		var d := owner_ship.order_point - owner_ship.position
		s.force_warp(owner_ship.order_point + formation_offset.rotated(d.angle()))
		return
	if s.in_warp:
		return
	if kind == Kind.WINGMAN:
		_manage_afterburner(s, owner_ok)
	match state:
		State.IDLE:
			if owner_ok:
				if kind == Kind.WINGMAN:
					if s.order != Ship.Order.FORMATION or s.order_target != owner_ship or s.order_point != formation_offset:
						s.cmd_formation(owner_ship, formation_offset)
				elif s.order != Ship.Order.ORBIT or s.order_target != owner_ship:
					s.cmd_orbit(owner_ship, DRONE_IDLE_ORBIT)
			elif s.order != Ship.Order.STOP:
				s.cmd_stop()
		State.ATTACK:
			if not s.target_ok(target):
				_stop_fighting(s)
				state = State.IDLE
				return
			if s.order != Ship.Order.ORBIT or s.order_target != target:
				s.cmd_orbit(target, attack_orbit)
			if not s.is_locked(target) and not s.is_locking(target):
				s.lock(target)
			if s.is_locked(target):
				s.set_active_target(target)
				for m in s.modules:
					if m.is_weapon() and (not m.active or m.target != target):
						m.deactivate()
						m.activate()
		State.RETURN:
			if not owner_ok:
				state = State.IDLE
				return
			if s.order != Ship.Order.APPROACH or s.order_target != owner_ship:
				s.cmd_approach(owner_ship)
			if s.surface_distance_to(owner_ship) <= SCOOP_RANGE:
				returned.emit(s)


## Wingmen burn when they're far from where they need to be.
func _manage_afterburner(s: Ship, owner_ok: bool) -> void:
	var far := false
	if state == State.ATTACK and s.target_ok(target):
		far = s.surface_distance_to(target) > attack_orbit * 2.0
	elif owner_ok and s.order == Ship.Order.FORMATION:
		# Burn when off the spot, or when the leader is going faster than we can unboosted.
		far = s.position.distance_to(s.formation_point()) > CATCH_UP \
			or owner_ship.velocity.length() > s.hull.max_speed * 0.9
	for m in s.modules:
		if m.data is PropulsionData:
			if far and not m.active and s.capacitor >= m.data.cap_use:
				m.activate()
			elif not far and m.active and not m.stopping:
				m.toggle()


func _stop_fighting(s: Ship) -> void:
	target = null
	for m in s.modules:
		if not (m.data is PropulsionData):
			m.deactivate()
	for t in Array(s.locked) + s.locking.map(func(l): return l.target):
		s.unlock(t)
