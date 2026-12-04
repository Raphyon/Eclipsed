class_name CommsPanel
extends PanelContainer
## Briefings, mid-mission lines and enemy chatter: portrait + speaker + text. Lines queue;
## each stays for a while (longer text, longer) or until you click "Next".
## The Ship Computer's how-to prompts live in the same box: when no line is playing, the
## current prompt shows until the pilot does it (✓) or clicks "Got it".
## Portrait art lives in assets/portraits (characters) and assets/logos (faction channels);
## a speaker without art falls back to faction colours + initials.

const ART := "res://assets/"
const SPEAKERS := {
	"Lt. Tomas Reyne": {"initials": "TR", "faction": Factions.CONCORD, "art": "portraits/tomas_reyne"},
	"Admiral Ines Varga": {"initials": "IV", "faction": Factions.CONCORD, "art": "portraits/ines_varga"},
	"High Arbiter Marius Vell": {"initials": "MV", "faction": Factions.CONCORD, "art": "portraits/marius_vell"},
	"Fennick Lowe": {"initials": "FL", "faction": Factions.TITHE, "art": "portraits/fennick_lowe"},
	"Daska \"Rook\" Vey": {"initials": "DV", "faction": Factions.TITHE, "art": "portraits/daska_vey"},
	"Mother Saul": {"initials": "MS", "faction": Factions.TITHE, "art": "portraits/mother_saul"},
	"Ship Computer": {"initials": "◈", "faction": ""},
	"Red Tithe comms": {"initials": "RT", "faction": Factions.TITHE, "art": "logos/red_tithe"},
}

var _queue: Array[DialogueLine] = []
var _current: DialogueLine = null
var _left := 0.0
var _portrait: Panel
var _initials: Label
var _art: TextureRect
var _speaker: Label
var _text: Label
var _noise: Control
var _next: Button
var _got_it: Button
var _off: Button
var _prompt := ""
var _prompt_done := false
var hiss: Callable  ## Set by the HUD: plays radio static for a moment.
signal prompt_dismissed  ## "Got it"
signal prompts_off  ## "Turn tips off"


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(460, 0)
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = 12
	offset_top = -40
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.09, 0.96)
	bg.border_color = Color("#C9A24A")
	bg.set_border_width_all(1)
	bg.set_content_margin_all(10)
	add_theme_stylebox_override("panel", bg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_portrait = Panel.new()
	_portrait.custom_minimum_size = Vector2(88, 110)
	row.add_child(_portrait)
	_art = TextureRect.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.offset_left = 2; _art.offset_top = 2; _art.offset_right = -2; _art.offset_bottom = -2
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.add_child(_art)
	_initials = Label.new()
	_initials.set_anchors_preset(Control.PRESET_FULL_RECT)
	_initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_initials.add_theme_font_size_override("font_size", 24)
	_portrait.add_child(_initials)
	_noise = Control.new()
	_noise.set_anchors_preset(Control.PRESET_FULL_RECT)
	_noise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noise.draw.connect(_draw_noise)
	_portrait.add_child(_noise)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 15)
	col.add_child(_speaker)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 360
	_text.add_theme_font_size_override("font_size", 14)
	col.add_child(_text)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(buttons)
	_off = _btn("Turn tips off", func(): prompts_off.emit())
	_off.modulate = Color(1, 1, 1, 0.6)
	buttons.add_child(_off)
	_got_it = _btn("Got it", func(): prompt_dismissed.emit())
	buttons.add_child(_got_it)
	_next = _btn("Next ▸", _advance)
	buttons.add_child(_next)


func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


## Show a Ship Computer prompt (stays until done or dismissed; lines play over it first).
func set_prompt(text: String) -> void:
	_prompt = text
	_prompt_done = false
	if _current == null:
		_show_prompt()


func mark_prompt_done() -> void:
	_prompt_done = true
	if _current == null:
		_show_prompt()


func clear_prompt() -> void:
	_prompt = ""
	if _current == null:
		visible = false


func prompt_text() -> String:
	return _prompt


func _show_prompt() -> void:
	_show("Ship Computer", ("✓  " if _prompt_done else "") + _prompt)
	_text.modulate = Color(0.6, 1.0, 0.7) if _prompt_done else Color.WHITE
	_next.visible = false
	_got_it.visible = true
	_off.visible = true


func say(line: DialogueLine) -> void:
	_queue.append(line)
	if _current == null:
		_advance()


func busy() -> bool:
	return _current != null


func _advance() -> void:
	if _queue.is_empty():
		_current = null
		if _prompt != "":
			_show_prompt()
		else:
			visible = false
		return
	_current = _queue.pop_front()
	_left = clampf(4.0 + _current.text.length() * 0.06, 6.0, 22.0)
	_show(_current.speaker, _current.text)
	_text.modulate = Color.WHITE
	_next.visible = true
	_got_it.visible = false
	_off.visible = false
	if _current.static_noise and hiss.is_valid():
		hiss.call(1.5)


func _show(speaker: String, text: String) -> void:
	var who: Dictionary = SPEAKERS.get(speaker, {"initials": "?", "faction": Factions.CONCORD})
	# No faction (ship computer): neutral steel and cyan.
	var cols: Array = Factions.TABLE[who.faction].colors if Factions.TABLE.has(who.faction) else [Color("#1A222B"), Color("#1A222B"), Color("#7FD4F0")]
	var sb := StyleBoxFlat.new()
	sb.bg_color = cols[0] if who.faction != Factions.TITHE else cols[1]
	sb.border_color = cols[2]
	sb.set_border_width_all(2)
	_portrait.add_theme_stylebox_override("panel", sb)
	# The box border takes the speaker's accent (cyan computer, gold Concord, bone Tithe).
	var box: StyleBoxFlat = get_theme_stylebox("panel").duplicate()
	box.border_color = cols[2]
	add_theme_stylebox_override("panel", box)
	var path: String = ART + str(who.get("art", "")) + ".webp"
	_art.texture = load(path) if who.has("art") and ResourceLoader.exists(path) else null
	_initials.text = "" if _art.texture else who.initials
	_initials.add_theme_color_override("font_color", cols[2])
	_speaker.text = speaker
	_speaker.add_theme_color_override("font_color", cols[2] if who.faction == "" else (Color("#C9A24A") if who.faction == Factions.CONCORD else Color("#D9CFB8")))
	_text.text = text
	visible = true


func _process(delta: float) -> void:
	if _current == null:
		return
	_left -= delta
	if _current.static_noise:
		_noise.queue_redraw()
	if _left <= 0.0:
		_advance()


func _draw_noise() -> void:
	if _current == null or not _current.static_noise:
		return
	var s := _noise.size
	for i in 40:
		var y := randf() * s.y
		_noise.draw_line(Vector2(0, y), Vector2(s.x, y), Color(1, 1, 1, randf() * 0.35), 1.0)
