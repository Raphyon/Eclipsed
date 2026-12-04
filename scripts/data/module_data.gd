class_name ModuleData
extends Resource
## Base for every fittable module. Subclasses add their effect.

enum Slot { HIGH, MID, LOW }

## Base market price in credits (0 = worthless / not sellable).
@export var value: float = 0.0
@export var display_name: String = "Module"
## Shown on the module button. Falls back to display_name.
@export var short_label: String = ""
@export var slot: Slot = Slot.HIGH
## Civilian modules come on the free corvette: weaker, worth nothing, can't be sold.
@export var civilian: bool = false
## Cargo space it takes when carried (m3).
@export var volume: float = 5.0
## Fitting cost.
@export var power: float = 0.0
@export var cpu: float = 0.0
## Capacitor (GJ) consumed at the start of each cycle.
@export var cap_use: float = 0.0
@export var cycle_time: float = 2.0


func short_name() -> String:
	return short_label if short_label != "" else display_name


## Passive modules just sit in a slot and change stats; they have no cycle or hotkey.
func is_passive() -> bool:
	return false


func slot_name() -> String:
	return ["High", "Mid", "Low"][slot]


func describe() -> String:
	var lines := PackedStringArray([display_name, "%s slot   %s MW   %s tf" % [slot_name(), _n(power), _n(cpu)]])
	if not is_passive():
		lines.append("Cycle %.1f s" % cycle_time)
	if cap_use > 0.0:
		lines.append("Capacitor %.0f GJ / cycle" % cap_use)
	return "\n".join(lines)


func _n(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else "%.1f" % x
