class_name Effects
extends Node2D
## Short-lived combat visuals in world space: tracers, explosions, damage numbers.
## Sizes are divided by zoom so they read the same at any scale.

const TRACER_TIME := 0.18
const EXPLOSION_TIME := 0.9
const NUMBER_TIME := 1.1

var _tracers: Array = []    # {from, to, hit, t}
var _explosions: Array = [] # {pos, radius, t}
var _numbers: Array = []    # {pos, text, color, t}
var _rng := RandomNumberGenerator.new()


func on_weapon_fired(shooter: Ship, target: Ship, hit: bool, damage: float) -> void:
	var to := target.position
	if not hit:  # Shots that miss streak past the target.
		var dir := (target.position - shooter.position).normalized()
		to += dir.orthogonal() * target.radius * _rng.randf_range(1.5, 3.0) * (1 if _rng.randf() < 0.5 else -1)
		to += dir * target.radius * 4.0
	_tracers.append({"from": shooter.position, "to": to, "hit": hit, "t": 0.0, "player": shooter.is_in_group("player")})
	_numbers.append({"pos": target.position + Vector2(_rng.randf_range(-10, 10), -target.radius),
		"text": str(int(round(damage))) if hit else "miss",
		"color": (Color(1, 0.35, 0.3) if target.is_in_group("player") else Color(1, 0.9, 0.5)) if hit else Color(0.7, 0.7, 0.75), "t": 0.0})


func explode(pos: Vector2, radius: float) -> void:
	_explosions.append({"pos": pos, "radius": radius, "t": 0.0})


func _process(delta: float) -> void:
	for list in [_tracers, _explosions, _numbers]:
		for e in list:
			e.t += delta
	_tracers = _tracers.filter(func(e): return e.t < TRACER_TIME)
	_explosions = _explosions.filter(func(e): return e.t < EXPLOSION_TIME)
	_numbers = _numbers.filter(func(e): return e.t < NUMBER_TIME)
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var px := 1.0 / cam.zoom.x
	for e in _tracers:
		var a: float = 1.0 - e.t / TRACER_TIME
		var c := Color(1.0, 0.85, 0.4, a) if e.player else Color(1.0, 0.4, 0.35, a)
		draw_line(e.from, e.to, c, 2.0 * px, true)
	for e in _explosions:
		var k: float = e.t / EXPLOSION_TIME
		var r: float = maxf(e.radius, 12 * px) * (1.0 + 3.0 * k)
		draw_circle(e.pos, r, Color(1.0, 0.6, 0.2, 0.5 * (1.0 - k)))
		draw_arc(e.pos, r * 1.2, 0, TAU, 48, Color(1, 0.9, 0.6, 1.0 - k), 2.0 * px, true)
	var font := ThemeDB.fallback_font
	for e in _numbers:
		var k: float = e.t / NUMBER_TIME
		var col: Color = e.color
		col.a = 1.0 - k * k
		draw_set_transform(e.pos + Vector2(0, -40.0 * k * px - 8 * px), 0, Vector2(px, px))
		draw_string(font, Vector2(-20, 0), e.text, HORIZONTAL_ALIGNMENT_CENTER, 40, 14, col)
	draw_set_transform(Vector2.ZERO)
