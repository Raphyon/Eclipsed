class_name Combat
## Pure combat formulas (EVE-derived), kept free of state so they are easy to test and tune.

const LOCK_CONSTANT := 40000.0
const MAX_LOCK_TIME := 180.0


## Seconds to lock a target: 40000 / (scan_res * asinh(sig)^2).
static func lock_time(scan_resolution: float, signature: float) -> float:
	var a := log(signature + sqrt(signature * signature + 1.0))  # asinh
	return minf(LOCK_CONSTANT / (maxf(scan_resolution, 1.0) * a * a), MAX_LOCK_TIME)


## How fast the target sweeps across the shooter's view, in rad/s.
static func angular_velocity(shooter: SpaceObject, target: SpaceObject) -> float:
	var rel_pos := target.position - shooter.position
	var d2 := rel_pos.length_squared()
	if d2 < 1.0:
		return 0.0
	return absf(rel_pos.cross(target.velocity - shooter.velocity)) / d2


static func range_term(w: WeaponData, distance: float) -> float:
	return maxf(0.0, distance - w.optimal) / maxf(w.falloff, 1.0)


static func tracking_term(w: WeaponData, angular: float, target_signature: float) -> float:
	return angular * w.signature_resolution / (maxf(w.tracking, 0.0001) * maxf(target_signature, 1.0))


## 0.5 ^ (range_term² + tracking_term²)
static func hit_chance(w: WeaponData, shooter: Ship, target: Ship) -> float:
	var h := shooter.hull
	var opt := w.optimal * (1.0 + h.bonus(w.family + "_optimal"))
	var r := maxf(0.0, shooter.surface_distance_to(target) - opt) / maxf(w.falloff, 1.0)
	var trk := w.tracking * (1.0 + h.bonus(w.family + "_tracking"))
	var t := angular_velocity(shooter, target) * w.signature_resolution / (maxf(trk, 0.0001) * maxf(target.hull.signature_radius, 1.0))
	return pow(0.5, r * r + t * t)


## EVE capacitor/shield curve: fastest at 25% full, slow near empty and near full.
static func recharge_rate(current: float, capacity: float, recharge_time: float) -> float:
	if capacity <= 0.0 or recharge_time <= 0.0:
		return 0.0
	var x := clampf(current / capacity, 0.01, 1.0)
	return 10.0 * capacity / recharge_time * (sqrt(x) - x)
