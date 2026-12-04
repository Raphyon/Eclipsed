class_name PatrolAI
extends Node
## Minimal NPC brain for step 1: fly a loop of waypoints. Replaced by combat AI in step 3.

@export var waypoints: PackedVector2Array
var _index := 0


func _physics_process(_delta: float) -> void:
	var ship := get_parent() as Ship
	if ship == null or waypoints.is_empty():
		return
	if ship.order == Ship.Order.STOP:
		ship.cmd_move_to(waypoints[_index])
		_index = (_index + 1) % waypoints.size()
