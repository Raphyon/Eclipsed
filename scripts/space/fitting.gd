class_name Fitting
## Fitting rules: slot counts, power grid and CPU. Pure functions over (hull, fit).


static func power_used(fit: Array) -> float:
	var t := 0.0
	for m in fit: t += m.power
	return t


static func cpu_used(fit: Array) -> float:
	var t := 0.0
	for m in fit: t += m.cpu
	return t


static func slots_used(fit: Array, slot: ModuleData.Slot) -> int:
	return fit.filter(func(m): return m.slot == slot).size()


static func slot_count(hull: ShipHull, slot: ModuleData.Slot) -> int:
	return [hull.high_slots, hull.mid_slots, hull.low_slots][slot]


## Index in a layout where `slot`'s rack starts ([high..., mid..., low...]).
static func slot_start(hull: ShipHull, slot: ModuleData.Slot) -> int:
	var start := 0
	for s in slot:
		start += slot_count(hull, s)
	return start


static func total_slots(hull: ShipHull) -> int:
	return hull.high_slots + hull.mid_slots + hull.low_slots


## Lay out a plain module list into slots, each rack filled from its first slot.
## Modules with no free slot of their type are dropped (with a warning).
static func layout_from_list(hull: ShipHull, list: Array) -> Array:
	var layout: Array = []
	layout.resize(total_slots(hull))
	for m in list:
		var i := first_free(hull, layout, m.slot)
		if i < 0:
			push_warning("%s: no free %s slot on %s" % [m.display_name, m.slot_name().to_lower(), hull.display_name])
			continue
		layout[i] = m
	return layout


## Layout index of the first empty slot of `slot` type, or -1.
static func first_free(hull: ShipHull, layout: Array, slot: ModuleData.Slot) -> int:
	var start := slot_start(hull, slot)
	for i in slot_count(hull, slot):
		if start + i < layout.size() and layout[start + i] == null:
			return start + i
	return -1


## "" if `module` can be added to `fit` on `hull`, otherwise why not.
static func can_add(hull: ShipHull, fit: Array, module: ModuleData) -> String:
	if slots_used(fit, module.slot) >= slot_count(hull, module.slot):
		return "No free %s slot" % module.slot_name().to_lower()
	if power_used(fit) + module.power > hull.powergrid + 0.001:
		return "Not enough power grid (needs %s MW, %s free)" % [module._n(module.power), module._n(hull.powergrid - power_used(fit))]
	if cpu_used(fit) + module.cpu > hull.cpu + 0.001:
		return "Not enough CPU (needs %s tf, %s free)" % [module._n(module.cpu), module._n(hull.cpu - cpu_used(fit))]
	return ""


## "" if the whole fit is legal on `hull`.
static func validate(hull: ShipHull, fit: Array) -> String:
	var built: Array = []
	for m in fit:
		var err := can_add(hull, built, m)
		if err != "":
			return "%s: %s" % [m.display_name, err]
		built.append(m)
	return ""
