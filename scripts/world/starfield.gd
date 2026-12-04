class_name Starfield
extends Node2D
## Screen-space parallax star layers. Lives in a background CanvasLayer.

const TILE := 1024.0
const LAYERS := [  # parallax factor, star count, brightness, size
	[0.02, 220, 0.35, 1.0],
	[0.06, 120, 0.55, 1.5],
	[0.14, 50, 0.85, 2.0],
]

var camera: Camera2D
var _stars: Array = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for layer in LAYERS:
		var pts := PackedVector2Array()
		for i in layer[1]:
			pts.append(Vector2(rng.randf() * TILE, rng.randf() * TILE))
		_stars.append(pts)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if camera == null:
		return
	var view := get_viewport_rect().size
	for li in LAYERS.size():
		var layer: Array = LAYERS[li]
		var shift: Vector2 = (camera.position * layer[0]).posmod(TILE)
		var c := Color(0.8, 0.85, 1.0, layer[2])
		var sz: float = layer[3]
		var tx := int(ceil(view.x / TILE)) + 1
		var ty := int(ceil(view.y / TILE)) + 1
		for ix in tx:
			for iy in ty:
				var base := Vector2(ix * TILE, iy * TILE) - shift
				for p in _stars[li]:
					var q: Vector2 = base + p
					if q.x < view.x and q.y < view.y and q.x >= 0 and q.y >= 0:
						draw_rect(Rect2(q, Vector2(sz, sz)), c)
