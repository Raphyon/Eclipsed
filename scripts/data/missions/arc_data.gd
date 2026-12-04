class_name ArcData
extends Resource
## A linear mission arc (the intro arc "Static"). Missions run in order, one at a time.

@export var id: String = ""
@export var title: String = ""
@export var giver: String = "Lt. Tomas Reyne"
@export var missions: Array[MissionData] = []
