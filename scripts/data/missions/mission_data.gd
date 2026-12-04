class_name MissionData
extends Resource
## A story mission (data only; MissionRunner plays it).

@export var id: String = ""
@export var title: String = ""
@export var giver: String = "Lt. Tomas Reyne"
@export var site: SiteSpec
@export var objectives: Array[ObjectiveData] = []
@export var dialogue: Array[DialogueLine] = []
@export var rewards: RewardData
## Dialogue-only mission (starts and completes on docking, e.g. the debrief).
@export var auto_complete: bool = false
## How it starts once the previous mission is done:
##   "accept": offered at the giver's station screen (Briefing / Accept).
##   "undock": starts on the next undock (the tutorial, on a new game's first undock).
##   "call": the giver calls you over comms after `unlock_kills` Red Tithe kills; docking at
##           the home station then starts it ("Concord comes to you").
@export_enum("accept", "undock", "call") var start: String = "accept"
## For start "call": Red Tithe kills (player side, anywhere) needed after the previous mission.
@export var unlock_kills: int = 0
## Can be skipped (the tutorial). Skipping counts as complete; no rewards are paid.
@export var skippable: bool = false
## Vouchers granted when the mission is accepted (e.g. the free first hire in Hired Guns).
@export var accept_vouchers: PackedStringArray = PackedStringArray()


func lines(trigger: String) -> Array[DialogueLine]:
	var out: Array[DialogueLine] = []
	for l in dialogue:
		if l.trigger == trigger:
			out.append(l)
	return out
