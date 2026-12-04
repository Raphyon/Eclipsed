class_name Hangar
extends RefCounted
## The player's stored modules and drones (resource path -> count). Saved with the game in step 6;
## bought on the market or looted.

signal changed

var _counts: Dictionary = {}


func add(m: Resource, n := 1) -> void:
	_counts[m.resource_path] = count(m) + n
	changed.emit()


func take(m: Resource) -> bool:
	if count(m) <= 0:
		return false
	_counts[m.resource_path] = count(m) - 1
	changed.emit()
	return true


func count(m: Resource) -> int:
	return _counts.get(m.resource_path, 0)


## Modules with at least one in stock, sorted by slot then name.
func items() -> Array[ModuleData]:
	var out: Array[ModuleData] = []
	for path in _counts:
		if _counts[path] > 0 and load(path) is ModuleData:
			out.append(load(path))
	out.sort_custom(func(a, b): return a.slot < b.slot if a.slot != b.slot else a.display_name < b.display_name)
	return out


## Charges (ammo) in stock.
func charges() -> Array[ChargeData]:
	var out: Array[ChargeData] = []
	for path in _counts:
		if _counts[path] > 0 and load(path) is ChargeData:
			out.append(load(path))
	return out


## Drones in stock.
func drones() -> Array[DroneData]:
	var out: Array[DroneData] = []
	for path in _counts:
		if _counts[path] > 0 and load(path) is DroneData:
			out.append(load(path))
	return out


func to_dict() -> Dictionary:
	return _counts.duplicate()


func from_dict(d: Dictionary) -> void:
	_counts.clear()
	for path in d:
		if ResourceLoader.exists(path):
			_counts[path] = int(d[path])
	changed.emit()
