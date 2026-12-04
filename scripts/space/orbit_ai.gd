class_name OrbitAI
extends Node
## Keeps the parent ship orbiting an anchor. Used by the moving practice drone.

@export var anchor: SpaceObject
@export var orbit_range := 1500.0


func _physics_process(_delta: float) -> void:
	var ship := get_parent() as Ship
	if ship and is_instance_valid(anchor) and ship.order != Ship.Order.ORBIT:
		ship.cmd_orbit(anchor, orbit_range)
