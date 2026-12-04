class_name DroneData
extends Resource
## A drone type: a tiny ship with one gun. Carried in a ship's drone bay.

## Base market price in credits (0 = worthless / not sellable).
@export var value: float = 0.0
@export var display_name: String = "Drone"
@export var short_label: String = "Drone"
@export var hull: ShipHull
@export var weapon: WeaponData
@export var volume: float = 5.0
@export_enum("light", "medium", "heavy") var size: String = "light"
## Orbit distance around whatever it attacks.
@export var attack_orbit: float = 500.0


func describe() -> String:
	var s := "%s\nSpeed %d m/s   HP %d" % [display_name, int(hull.max_speed), int(hull.shield_hp + hull.armor_hp + hull.structure_hp)]
	return s + "\n" + weapon.describe()
