class_name PropulsionData
extends ModuleData
## Afterburner: multiplies max speed while active.

@export var speed_multiplier: float = 1.6


func describe() -> String:
	return super.describe() + "\nMax speed +%d%%" % int(round((speed_multiplier - 1.0) * 100.0))
