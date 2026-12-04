class_name DialogueLine
extends Resource
## A comms line. trigger: "briefing", "accept", "arrival", "objective_done:<n>",
## "tag_killed:<tag>", "item_recovered", "convoy_lost", "completion".

@export var trigger: String = "briefing"
@export var speaker: String = "Lt. Tomas Reyne"
@export_multiline var text: String = ""
## Play radio static under this line.
@export var static_noise: bool = false
