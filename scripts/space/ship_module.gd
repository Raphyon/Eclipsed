class_name ShipModule
extends RefCounted
## A fitted module at runtime. EVE rules: activating starts a cycle at once and pays
## capacitor up front; turning it off lets the current cycle finish. Weapons bind to the
## ship's active target when activated and stop if that target is lost.

var data: ModuleData
var ship: Ship
## Position within its slot rack (0 = first high/mid/low slot). Drives the hotkey.
var rack_pos := 0
var active := false
## Will switch off when the current cycle ends.
var stopping := false
var cycle_left := 0.0
var ammo := 0
var reload_left := 0.0
var target: Ship = null


func _init(d: ModuleData, owner: Ship) -> void:
	data = d
	ship = owner
	if uses_ammo():
		ammo = d.magazine if owner.infinite_ammo else 0  # Player ships load from cargo.


func is_weapon() -> bool:
	return data is WeaponData


func uses_ammo() -> bool:
	return data is WeaponData and data.magazine > 0 and data.charge != null


func is_reloading() -> bool:
	return reload_left > 0.0


## 0..1 progress through the current cycle (or reload).
func progress() -> float:
	if is_reloading():
		return 1.0 - reload_left / maxf((data as WeaponData).reload_time, 0.001)
	if not active:
		return 0.0
	return 1.0 - clampf(cycle_left / data.cycle_time, 0.0, 1.0)


## Returns "" on success or a reason the module could not be switched on.
func toggle() -> String:
	if active:
		stopping = not stopping
		return ""
	return activate()


func activate() -> String:
	if active or data.is_passive():
		return ""
	if is_weapon():
		if not ship.target_ok(ship.active_target) or not ship.is_locked(ship.active_target):
			return "No locked target"
		target = ship.active_target
	if ship.capacitor < data.cap_use:
		return "Not enough capacitor"
	active = true
	stopping = false
	cycle_left = 0.0
	return _start_cycle()


func deactivate() -> void:
	active = false
	stopping = false
	target = null


func tick(delta: float) -> void:
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			reload_left = 0.0
			var w := data as WeaponData
			ammo += ship.take_ammo(w.charge, w.magazine - ammo)
	if not active:
		return
	cycle_left -= delta
	if cycle_left <= 0.0:
		if stopping:
			deactivate()
			return
		var err := _start_cycle()
		if err != "":
			ship.module_failed.emit(self, err)


func _start_cycle() -> String:
	if is_weapon():
		if not ship.target_ok(target) or not ship.is_locked(target):
			deactivate()
			return "Target lost"
		var w := data as WeaponData
		if uses_ammo() and ammo <= 0:
			if not is_reloading():
				if ship.ammo_available(w.charge) <= 0:
					deactivate()
					return "Out of ammo (%s)" % w.charge.display_name
				reload_left = w.reload_time
			cycle_left = reload_left  # Resume firing when the reload finishes.
			return ""
	if ship.capacitor < data.cap_use:
		deactivate()
		return "Out of capacitor"
	ship.capacitor -= data.cap_use
	cycle_left += data.cycle_time
	if cycle_left <= 0.0:
		cycle_left = data.cycle_time

	if is_weapon():
		var w := data as WeaponData
		if uses_ammo():
			ammo -= 1
		ship.fire_weapon(w, target)
	elif data is ShieldBoosterData:
		ship.shield = minf(ship.shield + (data as ShieldBoosterData).amount, ship.max_shield())
	elif data is ArmorRepairerData:
		ship.armor = minf(ship.armor + (data as ArmorRepairerData).amount, ship.max_armor())
	return ""
