class_name QuestItemData
extends Resource
## Story item: no market value, can't be sold or insured, never destroyed (arc doc).
## On death it drops in a secure container you have to recover.

@export var display_name: String = "Quest Item"
@export var value: float = 0.0
@export var volume: float = 0.0
@export_multiline var description: String = ""


func describe() -> String:
	return "%s\nStory item. Can't be sold; never destroyed." % display_name
