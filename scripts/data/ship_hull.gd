class_name ShipHull
extends Resource
## Static stats for a hull.

@export var display_name: String = "Hull"
## How the player gets it (roadmap: some hulls will be build-only). v1: everything is "buy".
@export_enum("buy", "build", "both") var acquisition: String = "buy"
## Credits. Insurance pays half of this on loss (hull only). 0 = free ship, not insurable.
@export var value: float = 0.0
## Cargo hold size in m3 (modules and drones 5 m3, charges 0.01 m3).
@export var cargo_capacity: float = 0.0

@export_group("Movement")
## Top speed in m/s (1 world unit = 1 m).
@export var max_speed: float = 300.0
## EVE-style align time: seconds to reach 75% of max speed from a standstill.
@export var align_time: float = 3.0
## Collision/selection radius in meters. Distances in the game are surface-to-surface.
@export var radius: float = 20.0

@export_group("Targeting")
## How big the ship looks to sensors and turrets. Bigger = locked faster, hit easier.
@export var signature_radius: float = 35.0
## Higher = locks faster.
@export var scan_resolution: float = 600.0
@export var lock_range: float = 20000.0
@export var max_locked_targets: int = 3

@export_group("Fitting")
@export var high_slots: int = 0
@export var mid_slots: int = 0
@export var low_slots: int = 0
## Power grid (MW) and CPU (tf) available to fitted modules.
@export var powergrid: float = 0.0
@export var cpu: float = 0.0

## Drones carried, and how many may be out at once.
@export var drone_bay: int = 0
@export var max_active_drones: int = 0
## Largest drone size the bay takes (v2: the Warden flies light drones only).
@export_enum("light", "medium", "heavy") var max_drone_size: String = "heavy"

@export_group("Role bonuses (v2)")
## Hull bonuses create roles: keys "<family>_damage", "<family>_tracking", "<family>_optimal"
## (family: autocannon, laser, blaster), "drone_damage", "resist" (added to shield and armor
## resists for every type). Values are fractions: 0.25 = +25%.
@export var bonuses: Dictionary = {}

@export_group("Capacitor")
@export var capacitor: float = 200.0
## Seconds to recharge from (nearly) empty to (nearly) full. Peak recharge is at 25%.
@export var capacitor_recharge_time: float = 60.0

@export_group("Defense")
## Damage is untyped in v1: each layer has a single resist (0..0.95).
@export var shield_hp: float = 300.0
@export_range(0.0, 0.95) var shield_resist: float = 0.2
## Passive shield regeneration, same curve as the capacitor.
@export var shield_recharge_time: float = 120.0
@export var armor_hp: float = 250.0
@export_range(0.0, 0.95) var armor_resist: float = 0.3
@export var structure_hp: float = 300.0
@export_range(0.0, 0.95) var structure_resist: float = 0.0

@export_group("Look")
@export var color: Color = Color(0.55, 0.8, 1.0)


func bonus(key: String) -> float:
	return float(bonuses.get(key, 0.0))


## Resist of a layer against a damage type (v2): the layer's base resist, plus the per-type offset
## from balance.tres (shields weak to EM, armor weak to kinetic), plus the hull's "resist" bonus.
func resist(layer: String, type: String) -> float:
	var base := structure_resist
	match layer:
		"shield": base = shield_resist
		"armor": base = armor_resist
		_: return clampf(base, 0.0, 0.95)
	var off: Dictionary = Balance.d().resist_type_offset.get(layer, {})
	return clampf(base + float(off.get(type, 0.0)) + bonus("resist"), 0.0, 0.95)


const DRONE_SIZES := ["light", "medium", "heavy"]
func takes_drone(d: DroneData) -> bool:
	return DRONE_SIZES.find(d.size) <= DRONE_SIZES.find(max_drone_size)


## Market / tooltip text: role bonuses and key stats.
func describe() -> String:
	var s := display_name
	s += "\nSlots %d high / %d mid / %d low, PG %.0f, CPU %.0f" % [high_slots, mid_slots, low_slots, powergrid, cpu]
	s += "\nSpeed %.0f m/s, warp-out %.1f s, cargo %.0f m³" % [max_speed, align_time, cargo_capacity]
	s += "\nShield %.0f, armor %.0f, structure %.0f" % [shield_hp, armor_hp, structure_hp]
	s += "\nResists kinetic / EM: shield %d / %d%%, armor %d / %d%%" % [roundi(resist("shield", "kinetic") * 100), roundi(resist("shield", "em") * 100), roundi(resist("armor", "kinetic") * 100), roundi(resist("armor", "em") * 100)]
	if drone_bay > 0:
		s += "\nDrone bay %d (%d out at once)%s" % [drone_bay, max_active_drones, ", light drones only" if max_drone_size == "light" else ""]
	if not bonuses.is_empty():
		s += "\nRole bonuses:"
		var names := {"autocannon_damage": "autocannon damage", "autocannon_tracking": "autocannon tracking", "autocannon_optimal": "autocannon optimal range",
			"laser_damage": "laser damage", "laser_tracking": "laser tracking", "laser_optimal": "laser optimal range", "drone_damage": "drone damage", "resist": "shield and armor resists"}
		for k in bonuses:
			var v := float(bonuses[k])
			s += "\n  +%s %s" % [("%d points" % roundi(v * 100)) if k == "resist" else ("%d%%" % roundi(v * 100)), names.get(k, k)]
	return s
