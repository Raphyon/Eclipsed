class_name SiteSpec
extends Resource
## Where a mission happens. Arc sites are instanced: spawned on accept, removed on completion.

@export var display_name: String = "Site"
@export var system: String = "haven"
## "fixed" (position), "near_gate" (gate_to + offset), "from_station" (station + offset).
@export_enum("fixed", "near_gate", "from_station") var placement: String = "fixed"
@export var position: Vector2 = Vector2.ZERO
@export var gate_to: String = ""
@export var groups: Array[GroupSpec] = []
## Extra scenery: "convoy" (2 Concord haulers), "precursor_wreck".
@export var props: PackedStringArray = PackedStringArray()
## Comms static and screen noise while you're within 30 km.
@export var static_effect: bool = false
