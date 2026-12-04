class_name ShieldBoosterData
extends ModuleData
## Restores shield HP at the start of each cycle.

@export var amount: float = 40.0


func describe() -> String:
	return super.describe() + "\nRestores %.0f shield / cycle" % amount
