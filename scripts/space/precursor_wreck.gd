class_name PrecursorWreck
extends Wreck
## The intro arc's ancient, non-human wreck (Choir style: smooth pearl and pale gold, no
## seams, a slow cyan pulse). Never expires; NPCs don't salvage it.

const PEARL := Color("#F2EFE6")
const GOLD := Color("#E3C77A")
const CYAN := Color("#7FE0F0")

var _t := 0.0


func _init() -> void:
	kind = Kind.WRECK
	radius = 420.0
	color = PEARL
	display_name = "Unknown Wreck"


func _physics_process(delta: float) -> void:
	_t += delta  # No expiry.
	queue_redraw()


func _draw() -> void:
	# A long, smooth hull: overlapping ellipses, no hard edges.
	var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		pts.append(Vector2(cos(a) * radius, sin(a) * radius * 0.38))
	draw_colored_polygon(pts, PEARL.darkened(0.15))
	var inner := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		inner.append(Vector2(cos(a) * radius * 0.7 + radius * 0.1, sin(a) * radius * 0.22))
	draw_colored_polygon(inner, GOLD.darkened(0.1))
	var pulse := 0.35 + 0.35 * sin(_t * 1.3)
	draw_circle(Vector2(radius * 0.25, 0), radius * 0.12, CYAN * Color(1, 1, 1, pulse))
	draw_arc(Vector2.ZERO, radius * 1.05, 0, TAU, 64, CYAN * Color(1, 1, 1, pulse * 0.4), 3.0, true)
