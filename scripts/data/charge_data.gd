class_name ChargeData
extends Resource
## Ammo / charges. Carried in the cargo hold, loaded into weapons that use them.

## Base market price in credits (0 = worthless / not sellable).
@export var value: float = 0.0
@export var display_name: String = "Charge"
## m3 per charge (EVE-style small number; cargo is measured in m3).
@export var volume: float = 0.01


func describe() -> String:
	return "%s\nAmmo, %s m3 each" % [display_name, str(volume)]
