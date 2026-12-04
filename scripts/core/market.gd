class_name Market
extends RefCounted
## Station market (spec: base prices with small drift, no supply/demand).
## Every Balance.d().drift_interval seconds each price takes a random step of up to Balance.d().drift_step,
## clamped to +-Balance.d().drift_max of its base. Selling pays Balance.d().sell_rate of the current price.

## Everything the market trades (explicit so exported builds don't depend on dir listing).
const CATALOG := [
	"res://data/hulls/patrol_frigate.tres", "res://data/hulls/striker.tres", "res://data/hulls/warden.tres",
	"res://data/modules/light_autocannon.tres", "res://data/modules/light_pulse_laser.tres",
	"res://data/modules/light_afterburner.tres", "res://data/modules/small_shield_booster.tres",
	"res://data/modules/small_shield_extender.tres", "res://data/modules/small_armor_plate.tres",
	"res://data/modules/small_armor_repairer.tres", "res://data/modules/gyrostabilizer.tres",
	"res://data/modules/light_drone_bay.tres",
	"res://data/drones/light_combat_drone.tres",
	"res://data/charges/projectile_ammo_s.tres", "res://data/charges/laser_charge_s.tres",
]

## {path: factor}, 1.0 = base price.
var factors := {}
var _clock := 0.0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


static func base_value(path: String) -> float:
	var r = load(path)
	return float(r.get("value")) if r and r.get("value") != null else 0.0


func factor(path: String) -> float:
	return float(factors.get(path, 1.0))


func buy_price(path: String) -> float:
	return roundf(base_value(path) * factor(path))


func sell_price(path: String) -> float:
	return roundf(base_value(path) * factor(path) * Balance.d().sell_rate)


static func sellable(path: String) -> bool:
	var r = load(path)
	return r != null and base_value(path) > 0.0 and not (r.get("civilian") == true)


## Hulls with acquisition "build" (roadmap v2) never appear on the market.
static func buyable(path: String) -> bool:
	var r = load(path)
	return r != null and base_value(path) > 0.0 and not (r is ShipHull and r.acquisition == "build")


static func lot(path: String) -> int:
	return Balance.d().ammo_lot if load(path) is ChargeData else 1


func tick(delta: float) -> void:
	_clock += delta
	while _clock >= Balance.d().drift_interval:
		_clock -= Balance.d().drift_interval
		drift()


func drift() -> void:
	for path in CATALOG:
		factors[path] = clampf(factor(path) + rng.randf_range(-Balance.d().drift_step, Balance.d().drift_step), 1.0 - Balance.d().drift_max, 1.0 + Balance.d().drift_max)
