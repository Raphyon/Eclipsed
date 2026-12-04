class_name ArmorRepairerData
extends ModuleData
## Repairs armor HP each cycle (applied at cycle start, like the shield booster).

@export var amount: float = 30.0


func describe() -> String:
	return super.describe() + "\nRepairs %.0f armor / cycle" % amount
