class_name EnemyData
extends Resource
## One NPC type: what it flies and how it fights.

@export var display_name: String = "Enemy"
## Faction id (see Factions). Killing it changes standings.
@export var faction: String = ""
@export var hull: ShipHull
@export var fit: Array[ModuleData] = []

@export_group("Rewards")
## Credits paid when the player's side kills it, before the danger multiplier.
@export var bounty: float = 0.0
## Wreck drops: [{item: path, chance: 0..1, min: int, max: int}]. Danger raises chances and counts.
@export var loot: Array = []

@export_group("Behaviour")
## Engages the player inside this distance (surface to surface).
@export var aggro_range: float = 12000.0
## Preferred orbit distance while fighting. Pick something inside optimal + falloff.
@export var orbit_range: float = 1500.0
## Gives up and returns home past this distance from its site.
@export var leash_range: float = 30000.0
## Runs the shield booster below this fraction of shield, stops above 90%.
@export_range(0.0, 1.0) var boost_below: float = 0.5
