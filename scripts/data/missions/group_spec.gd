class_name GroupSpec
extends Resource
## One group of enemies in a mission site.

@export var enemy: EnemyData
@export var count: int = 1
## Name objectives and triggers use ("drones", "wave1", "heavy"...).
@export var tag: String = ""
## When it appears: "on_accept", "tag_killed:<tag>" (after that tag is wiped out),
## or "objective:<n>" (when objective n becomes current).
@export var spawn: String = "on_accept"
## Overrides (0 = the enemy's own value).
@export var aggro_range: float = 0.0
@export var orbit_range: float = 0.0
## Scales HP and damage ("intro crews" are low-level Tithe ships).
@export var strength: float = 1.0
## Who it goes for first: "player", "wingman" (falls back to the player), "convoy".
@export var target: String = "player"
## After this tag dies, the group breaks off and keeps range at 5 km ("scatter").
@export var scatter_on: String = ""
## Always leave a lootable wreck (objectives that need loot must never be impossible).
@export var always_drop: bool = false
