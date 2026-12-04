class_name StarMap
extends PanelContainer
## F10 star map: systems, gate links, danger levels, where you are.

var view: SystemView
var _canvas: Control


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(520, 360)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -260
	offset_top = -180
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.05, 0.08, 1.0)
	bg.border_color = Color(0.3, 0.45, 0.6)
	bg.set_border_width_all(1)
	bg.set_content_margin_all(10)
	add_theme_stylebox_override("panel", bg)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_map)
	add_child(_canvas)


func _process(_delta: float) -> void:
	if visible:
		_canvas.queue_redraw()


const DANGER_COL := {0: Color(0.5, 0.8, 1.0), 1: Color(0.4, 1.0, 0.5), 2: Color(0.9, 0.9, 0.35), 3: Color(1.0, 0.6, 0.3), 4: Color(1.0, 0.3, 0.3)}


func _draw_map() -> void:
	var size := _canvas.size
	var font := ThemeDB.fallback_font
	_canvas.draw_string(font, Vector2(4, 16), "Star map (F10)   name · danger", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.6, 0.8, 1.0))
	var at := func(id): return GalaxyData.SYSTEMS[id].map * (size - Vector2(80, 60)) + Vector2(40, 40)
	for id in GalaxyData.SYSTEMS:
		for dest in GalaxyData.SYSTEMS[id].gates:
			if id < dest:
				_canvas.draw_line(at.call(id), at.call(dest), Color(0.5, 0.6, 0.75, 0.6), 2.0, true)
	for id in GalaxyData.SYSTEMS:
		var d: Dictionary = GalaxyData.SYSTEMS[id]
		var p: Vector2 = at.call(id)
		var here: bool = id == view.current_system
		_canvas.draw_circle(p, 9.0 if here else 6.0, DANGER_COL[d.danger])
		if here:
			_canvas.draw_arc(p, 15.0, 0, TAU, 32, Color.WHITE, 2.0, true)
		_canvas.draw_string(font, p + Vector2(-70, 26), "%s  ·  %d" % [d.name, d.danger], HORIZONTAL_ALIGNMENT_CENTER, 140, 13, Color(0.9, 0.9, 0.95))
		var tags := ("station" if d.has("station") else "") + ("  ◄ you" if here else "")
		if tags != "":
			_canvas.draw_string(font, p + Vector2(-70, 42), tags.strip_edges(), HORIZONTAL_ALIGNMENT_CENTER, 140, 12, Color(0.7, 0.8, 0.9))
