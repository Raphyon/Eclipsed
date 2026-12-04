class_name Wreck
extends SpaceObject
## What's left of a destroyed ship. Holds some of its items {path: count} until looted,
## destroyed (NPCs may do either) or it expires.


var contents: Dictionary = {}
var owner_is_player := false
## An NPC that has claimed this wreck (so only one goes for it).
var claimed_by: Node = null
var _age := 0.0


func _init() -> void:
	kind = Kind.WRECK
	radius = 22.0
	color = Color(0.6, 0.55, 0.5)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= Balance.d().wreck_lifetime:
		queue_free()


## Each entry [path, count] survives whole with `chance` (EVE-style drops).
static func roll_contents(entries: Array, chance: float, rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	for e in entries:
		if rng.randf() < chance:
			out[e[0]] = int(out.get(e[0], 0)) + int(e[1])
	return out


func item_count() -> int:
	var n := 0
	for p in contents: n += contents[p]
	return n
