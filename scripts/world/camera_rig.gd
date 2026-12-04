class_name CameraRig
extends Camera2D
## Follows a target (the player by default). Wheel zooms, middle-drag (or plain left-drag,
## via SystemView) pans and breaks follow,
## the camera_follow action snaps back.

const MIN_ZOOM := 0.006
const MAX_ZOOM := 2.0

var follow: Node2D
## EVE "Track": keep both `follow` and this object on screen.
var track: Node2D
var _dragging := false


func _ready() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	zoom = Vector2.ONE * 0.5


func _physics_process(_delta: float) -> void:
	if track != null and not _alive(track):
		track = null
	if follow != null and not _alive(follow):
		follow = null
	if follow and track:
		position = (follow.position + track.position) / 2.0
	elif follow:
		position = follow.position


## EVE "Look at": centre the camera on an object and follow it.
func look_at_object(o: Node2D) -> void:
	follow = o
	track = null


## EVE "Track": keep `anchor` (your ship) and `o` both in view. Zooms out once if needed.
func track_object(anchor: Node2D, o: Node2D) -> void:
	follow = anchor
	track = o
	var need := (o.position - anchor.position).abs() + Vector2(600, 600)
	var view := get_viewport_rect().size * 0.8
	var fit := minf(view.x / need.x, view.y / need.y)
	if fit < zoom.x:
		zoom = Vector2.ONE * clampf(fit, MIN_ZOOM, MAX_ZOOM)


func _alive(n) -> bool:  # Untyped: must accept freed objects.
	return is_instance_valid(n) and not (n is Ship and not n.alive)


func _unhandled_input(event: InputEvent) -> void:
	# The wheel over any HUD panel (e.g. scrolling the Overview past its end) must never
	# reach the camera. Godot passes it on when the panel itself can't scroll further.
	if event is InputEventMouseButton and event.pressed and _over_hud():
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: _zoom_by(1.15)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: _zoom_by(1.0 / 1.15)
			MOUSE_BUTTON_MIDDLE:
				_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		pan(-event.relative)


## Move the view by a screen-space offset. Stops following the ship (F resumes).
func pan(screen_delta: Vector2) -> void:
	follow = null
	track = null
	position += screen_delta / zoom.x


func _over_hud() -> bool:
	return get_viewport().gui_get_hovered_control() != null


func _zoom_by(factor: float) -> void:
	var before := get_global_mouse_position()
	zoom = Vector2.ONE * clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	if follow == null:  # Free camera zooms toward the cursor.
		position += before - get_global_mouse_position()
	get_viewport().set_input_as_handled()
