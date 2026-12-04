class_name OrderOverlay
extends Node2D
## World-space overlay: name labels, selection brackets and the player's current order.
## Line widths and text are divided by zoom so they stay crisp at any scale.

var view: SystemView


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or not view.player_ok():
		return
	var px := 1.0 / cam.zoom.x  # one screen pixel in world units
	var font := ThemeDB.fallback_font
	var player := view.player

	# Order visuals.
	var tgt := player.order_target if is_instance_valid(player.order_target) else null
	var order_col := Color(0.4, 0.9, 0.6, 0.6)
	match player.order:
		Ship.Order.MOVE_TO:
			draw_dashed_line(player.position, player.order_point, order_col, px, 12 * px)
			draw_circle(player.order_point, 4 * px, order_col)
		Ship.Order.APPROACH, Ship.Order.KEEP_AT_RANGE:
			if tgt: draw_dashed_line(player.position, tgt.position, order_col, px, 12 * px)
			if tgt and player.order == Ship.Order.KEEP_AT_RANGE:
				draw_arc(tgt.position, player.order_range + tgt.radius + player.radius, 0, TAU, 96, order_col * Color(1, 1, 1, 0.5), px, true)
		Ship.Order.ORBIT:
			if tgt: draw_arc(tgt.position, player.order_range + tgt.radius + player.radius, 0, TAU, 128, order_col, px, true)

	# Box drag.
	if view.drag_active:
		var r := view.drag_world_rect()
		draw_rect(r, Color(0.55, 0.85, 1.0, 0.08), true)
		draw_rect(r, Color(0.55, 0.85, 1.0, 0.7), false, px)
		for o in view.objects_in_rect(r):
			draw_arc(o.position, maxf(o.radius, 10 * px) + 4 * px, 0, TAU, 32, Color(0.55, 0.85, 1.0, 0.8), px, true)

	# Velocity vector of the player.
	if player.velocity.length() > 1.0:
		draw_line(player.position, player.position + player.velocity, Color(0.55, 0.8, 1.0, 0.35), px, true)

	for obj in view.objects():
		var is_sel := obj == view.selected
		var ship := obj as Ship
		var hostile := ship != null and ship.hostile
		# Bracket stays visible when the object is tiny on screen.
		var r := maxf(obj.radius, 10 * px) + 6 * px
		var friend := ship != null and ship.friendly and ship != player
		var col := Color(1, 0.85, 0.3) if is_sel else (Color(1.0, 0.4, 0.35, 0.8) if hostile else (Color(0.45, 1.0, 0.55, 0.75) if friend else (Color(0.55, 0.8, 1.0, 0.6) if ship and ship.ambient != "" else Color(0.7, 0.75, 0.85, 0.5))))
		# Ships that have us locked: thin red line to us (EVE shows who's targeting you).
		if ship and ship != player and ship.is_locked(player):
			draw_dashed_line(ship.position, player.position, Color(1.0, 0.3, 0.25, 0.45), px, 6 * px)
		if is_sel or obj != player:
			_bracket(obj.position, r, col, (2.0 if is_sel else 1.0) * px)
		if ship and ship != player:
			_lock_marker(ship, r, px)
		var label := obj.display_name
		if obj != player:
			label += "  " + Fmt.distance(player.surface_distance_to(obj))
		draw_set_transform(obj.position + Vector2(-r, r + 14 * px), 0, Vector2(px, px))
		draw_string(font, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		draw_set_transform(Vector2.ZERO)


func _lock_marker(t: Ship, r: float, px: float) -> void:
	var player := view.player
	var red := Color(1.0, 0.3, 0.25)
	if player.is_locked(t):
		var rr := r + 8 * px
		_bracket(t.position, rr, red, 2.0 * px)
		if t == player.active_target:  # Active target: crosshair ticks.
			for a in 4:
				var d := Vector2.from_angle(a * PI / 2.0)
				draw_line(t.position + d * (rr + 4 * px), t.position + d * (rr + 14 * px), red, 2.0 * px)
	elif player.is_locking(t):
		var rr := r + 10 * px
		var p := player.lock_progress(t)
		draw_arc(t.position, rr, -PI / 2.0, -PI / 2.0 + TAU * p, 48, red, 2.0 * px, true)
		draw_arc(t.position, rr, 0, TAU, 48, red * Color(1, 1, 1, 0.25), 1.0 * px, true)


func _bracket(c: Vector2, r: float, col: Color, w: float) -> void:
	var l := r * 0.35
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var corner := c + Vector2(sx * r, sy * r)
			draw_line(corner, corner - Vector2(sx * l, 0), col, w)
			draw_line(corner, corner - Vector2(0, sy * l), col, w)
