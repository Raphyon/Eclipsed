class_name AmbientActorData
extends Resource
## An ambient actor type (ambient slice, build 14.1): who flies it, in which ships, and its job.
## Lives in data/ambient/. Rates and timings are in data/balance.tres (ambient_*).

@export var id := ""
## Ship names: haulers keep this name; patrol ships get " A-1", " A-2"... appended.
@export var display_name := ""
@export var faction := ""
## haul: fly a route of systems, Haven Station → gate → next system → back.
## patrol: cycle the gates (and station) of the system it's based in.
@export_enum("haul", "patrol") var job := "haul"
@export var hull: ShipHull
@export var fit: Array[ModuleData] = []
@export var group_min := 1
@export var group_max := 1
## haul: [{"route": ["haven", "ember", "haven"], "weight": 0.85}, ...], station to station.
## A system's hauler traffic rate is the summed weight of the legs that pass through it.
@export var routes: Array = []
## patrol: system id -> number of groups based there.
@export var patrols: Dictionary = {}
