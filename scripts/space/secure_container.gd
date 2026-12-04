class_name SecureContainer
extends Wreck
## Holds a quest item dropped on death (arc doc: quest items are never destroyed).
## Never expires; NPCs can't loot or destroy it. Saved in the story state.


func _init() -> void:
	kind = Kind.WRECK
	radius = 18.0
	color = Color("#C9A24A")
	display_name = "Secure Container"


func _physics_process(_delta: float) -> void:
	pass  # No expiry.
