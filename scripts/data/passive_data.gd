class_name PassiveData
extends ModuleData
## Passive module: always on while fitted, no capacitor, no hotkey.

@export var shield_bonus: float = 0.0
@export var armor_bonus: float = 0.0
## Drone bay module (spec arc reward): drones carried / out at once.
@export var drone_bay_bonus: int = 0
@export var drone_active_bonus: int = 0
## Multiplies turret damage (e.g. 1.12 = +12%). Several stack multiplicatively in v1
## (stacking penalties are "later" in the spec).
@export var damage_multiplier: float = 1.0


func is_passive() -> bool:
	return true


func describe() -> String:
	var s := super.describe()
	if shield_bonus != 0.0: s += "\nShield +%d HP" % int(shield_bonus)
	if armor_bonus != 0.0: s += "\nArmor +%d HP" % int(armor_bonus)
	if drone_bay_bonus > 0: s += "\nDrone bay +%d (up to %d out)" % [drone_bay_bonus, drone_active_bonus]
	if damage_multiplier != 1.0: s += "\nWeapon damage +%d%%" % int(round((damage_multiplier - 1.0) * 100.0))
	return s
