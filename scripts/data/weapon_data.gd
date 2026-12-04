class_name WeaponData
extends ModuleData
## A turret. Hit chance follows EVE: 0.5 ^ (range_term² + tracking_term²).

@export var damage: float = 20.0
## Damage type (roadmap: stored per type now; v1 resists are one value for all types).
## v2 uses kinetic (autocannons) and em (lasers, drones); thermal and explosive are unused.
@export_enum("kinetic", "thermal", "em", "explosive") var damage_type: String = "kinetic"
## Weapon family for hull bonuses (ShipHull.bonuses "<family>_damage" etc.).
@export_enum("autocannon", "laser", "blaster") var family: String = "autocannon"
## Full hit chance (if tracking allows) out to this surface distance.
@export var optimal: float = 1000.0
## At optimal + falloff the range term alone gives a 50% hit chance.
@export var falloff: float = 2000.0
## Radians per second the turret can follow.
@export var tracking: float = 0.4
## Targets with a signature below this are harder to track.
@export var signature_resolution: float = 40.0
## Shots per magazine. 0 = no ammo needed (civilian guns).
@export var magazine: int = 0
## The charge it loads from the cargo hold (null = no ammo needed).
@export var charge: ChargeData
@export var reload_time: float = 5.0


func describe() -> String:
	var s := super.describe()
	s += "\nDamage %.0f %s per shot (%.1f DPS)" % [damage, damage_type, damage / cycle_time]
	s += "\nOptimal %s + falloff %s" % [Fmt.distance(optimal), Fmt.distance(falloff)]
	s += "\nTracking %.2f rad/s" % tracking
	if magazine > 0 and charge:
		s += "\nUses %s: %d per load, reload %.0f s" % [charge.display_name, magazine, reload_time]
	else:
		s += "\nNo ammo needed"
	return s
