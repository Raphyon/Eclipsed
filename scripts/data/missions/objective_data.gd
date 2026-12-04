class_name ObjectiveData
extends Resource
## One step of a mission.

enum Type { WARP_TO_SITE, KILL_GROUP, KILL_TARGET, SURVIVE_WAVE, LOOT_WRECK, LOOT_ITEM, DOCK, FIT_DRONES, HIRE_WINGMAN }

@export var type: Type = Type.WARP_TO_SITE
@export var text: String = ""
## Group tag for kill / survive objectives.
@export var tag: String = ""
## Quest item for LOOT_ITEM.
@export var item: Resource
## Tutorial prompts to show when this objective becomes current.
@export var tutorials: PackedStringArray = PackedStringArray()
