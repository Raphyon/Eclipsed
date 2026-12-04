class_name SpaceObject
extends Node2D
## Anything in space that can be selected or used as the anchor of an order.
## Placeholder art is drawn as vector shapes; set `sprite` to use a real texture
## (textures should face +X).

enum Kind { SHIP, STATION, ASTEROID, BEACON, SITE, WRECK, GATE }

@export var display_name: String = "Object"
@export var kind: Kind = Kind.ASTEROID
@export var radius: float = 50.0
@export var color: Color = Color(0.6, 0.6, 0.65)
@export var sprite: Texture2D

## World velocity in m/s. Static objects keep this at zero.
var velocity: Vector2 = Vector2.ZERO

var _shape: PackedVector2Array


func kind_label() -> String:
	match kind:
		Kind.SHIP:
			if get("hostile"): return "Hostile"
			if get("ambient") == "haul": return "Hauler"
			if get("ambient") == "patrol": return "Patrol"
			if get("friendly"): return "Drone" if has_meta("drone_data") else ("You" if is_in_group("player") else "Wingman")
			return "Ship"
		Kind.STATION: return "Station"
		Kind.ASTEROID: return "Asteroid"
		Kind.BEACON: return "Beacon"
		Kind.SITE: return "Combat Site"
		Kind.WRECK: return "Wreck"
		Kind.GATE: return "Stargate"
	return "Object"


## Surface-to-surface distance, the distance used everywhere in UI and orders.
func surface_distance_to(other: SpaceObject) -> float:
	return maxf(0.0, position.distance_to(other.position) - radius - other.radius)


func _ready() -> void:
	_shape = _build_shape()
	queue_redraw()


func _build_shape() -> PackedVector2Array:
	var pts := PackedVector2Array()
	match kind:
		Kind.ASTEROID:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(display_name)
			var n := 11
			for i in n:
				var a := TAU * i / n
				pts.append(Vector2.from_angle(a) * radius * rng.randf_range(0.75, 1.05))
		Kind.STATION:
			for i in 8:
				pts.append(Vector2.from_angle(TAU * i / 8 + PI / 8) * radius)
		Kind.WRECK:
			pts = PackedVector2Array([Vector2(radius, -radius * 0.3), Vector2(radius * 0.2, radius * 0.8),
				Vector2(-radius, radius * 0.4), Vector2(-radius * 0.5, -radius * 0.9)])
		Kind.BEACON, Kind.SITE, Kind.GATE:
			pts = PackedVector2Array([Vector2(radius, 0), Vector2(0, radius), Vector2(-radius, 0), Vector2(0, -radius)])
		Kind.SHIP:
			pts = PackedVector2Array([
				Vector2(radius, 0), Vector2(-radius * 0.8, radius * 0.7),
				Vector2(-radius * 0.45, 0), Vector2(-radius * 0.8, -radius * 0.7)])
	return pts


func _draw() -> void:
	if sprite:
		var s := Vector2.ONE * radius * 2.0
		draw_texture_rect(sprite, Rect2(-s / 2.0, s), false)
		return
	if _shape.size() < 3:
		return
	draw_colored_polygon(_shape, color.darkened(0.55))
	var outline := _shape.duplicate()
	outline.append(_shape[0])
	draw_polyline(outline, color, 2.0, true)
	if kind == Kind.STATION:
		draw_arc(Vector2.ZERO, radius * 0.45, 0, TAU, 32, color, 2.0, true)
	elif kind == Kind.GATE:
		draw_arc(Vector2.ZERO, radius * 1.4, 0, TAU, 48, color, 3.0, true)
	elif kind == Kind.SITE:
		draw_arc(Vector2.ZERO, radius * 1.6, 0, TAU, 48, color * Color(1, 1, 1, 0.5), 2.0, true)
