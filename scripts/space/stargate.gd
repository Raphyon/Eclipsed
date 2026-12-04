class_name Stargate
extends SpaceObject
## Jump to another system (select it, Jump / hold D + click).


var destination := ""


func _init() -> void:
	kind = Kind.GATE
	radius = 120.0
	color = Color(0.45, 1.0, 0.8)
