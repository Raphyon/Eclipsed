class_name Hud
extends CanvasLayer
## Overview, Selected Item, locked-target cards, ship status (HP, capacitor, modules,
## speed) and right-click menus. Built in code.
##
## Rule for every list here: update existing controls in place and only add/remove
## controls when the count changes. Rebuilding a control inside its own input signal
## breaks it (that was the Overview crash in step 1).

const SHIELD_COL := Color(0.35, 0.65, 1.0)
const ARMOR_COL := Color(0.95, 0.6, 0.25)
const HULL_COL := Color(0.78, 0.78, 0.8)
const CAP_COL := Color(1.0, 0.85, 0.3)
const ACTIVE_COL := Color(0.45, 1.0, 0.55)
const STOPPING_COL := Color(1.0, 0.85, 0.35)
const WAITING_COL := Color(0.45, 0.8, 1.0)

var view: SystemView

var _overview: Tree
var _overview_tabs: TabBar
## Ambient traffic (haulers, patrols) on the Overview.
const AMBIENT_COLOR := Color(0.55, 0.8, 1.0)
const OVERVIEW_TABS := ["General", "Combat", "Travel", "Traffic", "All"]
var _sel_name: Label
var _sel_info: Label
var _sel_buttons: Array[Button] = []
var _lock_button: Button
var _orbit_button: Button
var _keep_button: Button
var _range_menu_popup: PopupMenu
var _drone_title: Label
var _drone_list: Label
var _range_menu_for := 0
var _warp_button: Button
var _system_label: Label
var _map: StarMap

var _order_label: Label
var _status_cols: HBoxContainer
var _hp_rows: Array = []  # [{bar, value}] shield, armor, structure, capacitor
var _module_row: HBoxContainer
var _module_widgets: Array = []  # [{button, bar}]
var _speed_label: Label
var _speed_bar: ProgressBar
var _throttle: HSlider

var _targets_row: HBoxContainer
var _cards: Array = []  # [{panel, name, info, bars, target}]
var _card_style: StyleBoxFlat
var _card_style_active: StyleBoxFlat

var _notice: Label
## Pursuit alert (step 12): "Red Tithe activity" / "Hunters warping to your location".
var _pursuit: Label
var _help: PanelContainer
var fitting: FittingWindow
var feedback: FeedbackWindow
var station_window: StationWindow
var market: MarketWindow
var comms: CommsPanel
var static_overlay: StaticOverlay
var _tracker: Label
var _skip: Button
var _skip_armed := false
var _tip_queue: Array = []  ## [key, text]
var _tip_key := ""
var _tip_done_in := -1.0  ## Counting down the "✓" before the next prompt.
var _credits: Label
var _help_hint: Label
var _notice_time := 0.0
var _bound_player: Ship = null

var _menu: PopupMenu
var _menu_world_pos := Vector2.ZERO
var _refresh_timer := 0.0
var _rebuilding := false

enum MenuId { APPROACH, LOCK = 1, JUMP = 2, LOOK_AT = 3, TRACK = 4, ORBIT_DEFAULT = 5, KEEP_DEFAULT = 6, DOCK = 7, LOOT = 8, WARP_DEFAULT = 9, WARP_BASE = 400, ORBIT_BASE = 100, KEEP_BASE = 200, MOVE_HERE = 300, STOP = 301 }


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_card_style = _box(Color(0.08, 0.09, 0.12, 0.85), Color(0.35, 0.2, 0.2))
	_card_style_active = _box(Color(0.12, 0.08, 0.08, 0.9), Color(1.0, 0.3, 0.25))
	_build_overview(root)
	_build_selected(root)
	_build_targets(root)
	_build_status(root)
	_build_help(root)
	_menu = PopupMenu.new()
	_menu.id_pressed.connect(_on_menu)
	_menu.window_input.connect(_on_menu_window_input)
	add_child(_menu)
	view.notice.connect(show_notice)


func _process(delta: float) -> void:
	_tick_tip(delta)
	_notice_time -= delta
	_notice.modulate.a = clampf(_notice_time, 0.0, 1.0)
	_credits.text = Fmt.credits(view.profile.wallet)
	_update_tracker()
	_update_pursuit()
	var sd := view.system_data()
	_system_label.text = "%s  ·  danger %d" % [sd.name, sd.danger]
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.25
		_refresh_overview()
	var alive := view.player_ok()
	_status_cols.visible = alive
	_targets_row.visible = alive
	if not alive:
		_order_label.text = ("Docked at %s" % GalaxyData.HOME_STATION) if view.docked else "Ship destroyed"
		return
	if view.player != _bound_player:
		_bind_player(view.player)
	_update_status()
	_update_modules()
	_update_selected()
	_update_targets()
	_update_drones()


func _update_pursuit() -> void:
	var pu := view.pursuit
	var t := pu.status_text() if pu else ""
	_pursuit.text = t
	_pursuit.visible = t != ""
	if pu and pu.state == Pursuit.State.INCOMING:
		_pursuit.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
		_pursuit.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 180.0))
	else:
		_pursuit.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3))
		_pursuit.modulate.a = 1.0


func show_notice(text: String) -> void:
	_notice.text = text
	_notice_time = 2.5


# --- Layout helpers ------------------------------------------------------------

## A panel pinned to a screen anchor that grows away from the edge as its content grows.
## `anchor` is in 0..1 screen space; `gap` is the distance from that anchor in pixels.
func _panel(root: Control, anchor: Vector2, gap: Vector2, min_size: Vector2) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	p.anchor_left = anchor.x
	p.anchor_right = anchor.x
	p.anchor_top = anchor.y
	p.anchor_bottom = anchor.y
	p.offset_left = gap.x
	p.offset_right = gap.x
	p.offset_top = gap.y
	p.offset_bottom = gap.y
	p.grow_horizontal = _grow(anchor.x)
	p.grow_vertical = _grow(anchor.y)
	root.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	return v


func _grow(a: float) -> Control.GrowDirection:
	if a >= 1.0: return Control.GROW_DIRECTION_BEGIN
	if a <= 0.0: return Control.GROW_DIRECTION_END
	return Control.GROW_DIRECTION_BOTH


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	sb.set_corner_radius_all(3)
	return sb


func _bar(col: Color, height := 10.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	var bg := StyleBoxFlat.new()
	bg.bg_color = col.darkened(0.8)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", bg)
	return b


func _title(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.modulate = Color(0.6, 0.8, 1.0)
	return l


# --- Panels --------------------------------------------------------------------

func _build_overview(root: Control) -> void:
	var v := _panel(root, Vector2(1, 0), Vector2(-12, 12), Vector2(400, 300))
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(_title("Overview   "))
	# EVE-style overview tabs: each one is a filter on what's listed.
	_overview_tabs = TabBar.new()
	for tab in OVERVIEW_TABS:
		_overview_tabs.add_tab(tab)
	_overview_tabs.focus_mode = Control.FOCUS_NONE
	_overview_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overview_tabs.tab_changed.connect(func(_i): _refresh_overview.call_deferred())
	head.add_child(_overview_tabs)
	_overview = Tree.new()
	_overview.columns = 3
	_overview.hide_root = true
	_overview.column_titles_visible = true
	_overview.set_column_title(0, "Distance")
	_overview.set_column_title(1, "Name")
	_overview.set_column_title(2, "Type")
	_overview.set_column_expand(0, false)
	_overview.set_column_custom_minimum_width(0, 90)
	_overview.set_column_expand(2, false)
	_overview.set_column_custom_minimum_width(2, 104)
	_overview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_overview.allow_rmb_select = true
	_overview.focus_mode = Control.FOCUS_NONE
	_overview.item_mouse_selected.connect(_on_overview_clicked)
	_overview.item_activated.connect(_on_overview_double_clicked)
	v.add_child(_overview)


## Compact, EVE-style: name, one info line, and a single row of action buttons.
## Right-click Orbit / Keep to set their default range (like EVE).
func _build_selected(root: Control) -> void:
	var v := _panel(root, Vector2(1, 0), Vector2(-12, 324), Vector2(400, 0))
	v.add_theme_constant_override("separation", 2)
	v.add_child(_title("Selected Item"))
	_sel_name = Label.new()
	_sel_name.add_theme_font_size_override("font_size", 17)
	_sel_name.clip_text = true
	v.add_child(_sel_name)
	_sel_info = Label.new()
	_sel_info.modulate = Color(0.8, 0.85, 0.9)
	_sel_info.add_theme_font_size_override("font_size", 13)
	v.add_child(_sel_info)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	v.add_child(row)
	# First button depends on the selection: Lock/Unlock for ships, Dock for the station,
	# Jump for gates, Loot for wrecks.
	_lock_button = _order_button("Lock", _primary_action, "")
	row.add_child(_lock_button)
	row.add_child(_order_button("Approach", func(): view.order_approach(), "Approach (Q+click)"))
	_warp_button = _order_button("", func(): view.request_warp(view.selected), "Warp to (S+click)\nRight-click: set default distance")
	_warp_button.gui_input.connect(_on_range_button_input.bind(2))
	row.add_child(_warp_button)
	_orbit_button = _order_button("", func(): view.order_orbit(), "Orbit (W+click)\nRight-click: set default range")
	_orbit_button.gui_input.connect(_on_range_button_input.bind(0))
	row.add_child(_orbit_button)
	_keep_button = _order_button("", func(): view.order_keep_at_range(), "Keep at range (E+click)\nRight-click: set default range")
	_keep_button.gui_input.connect(_on_range_button_input.bind(1))
	row.add_child(_keep_button)

	_build_drones(root)

	_range_menu_popup = PopupMenu.new()
	_range_menu_popup.id_pressed.connect(_on_default_range_picked)
	add_child(_range_menu_popup)


func _primary_action() -> void:
	var s = view.selected
	if not is_instance_valid(s):
		return
	if s == view.station:
		view.request_dock()
	elif s is Stargate:
		view.request_jump(s)
	elif s is Wreck:
		view.request_loot(s)
	elif s is Ship:
		view.toggle_lock()


func _build_drones(root: Control) -> void:
	var v := _panel(root, Vector2(1, 0), Vector2(-12, 438), Vector2(400, 0))
	v.add_theme_constant_override("separation", 2)
	_drone_title = _title("Drones")
	v.add_child(_drone_title)
	_drone_list = Label.new()
	_drone_list.add_theme_font_size_override("font_size", 13)
	_drone_list.modulate = Color(0.8, 0.9, 0.85)
	v.add_child(_drone_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	v.add_child(row)
	row.add_child(_order_button("Launch", func(): view.launch_drones(), "Launch drones (Shift+F)"))
	row.add_child(_order_button("Engage", func(): view.drones_engage(), "Drones attack your active target (F)"))
	row.add_child(_order_button("Return", func(): view.drones_return(), "Return drones to bay (Shift+R)"))


func _update_drones() -> void:
	var p := view.player
	var out := view.drones_out.filter(func(d): return is_instance_valid(d) and d.alive)
	_drone_title.text = "Drones   bay %d/%d   in space %d/%d      Cargo %.0f/%.0f m3" % [p.drone_bay.size(), p.drone_capacity(), out.size(), p.max_active_drones(), p.cargo_volume(), p.hull.cargo_capacity]
	var lines := PackedStringArray()
	for d in out:
		var ai := view._companion_ai(d)
		var doing := "idle"
		if ai.state == CompanionAI.State.ATTACK and is_instance_valid(ai.target): doing = "attacking " + ai.target.display_name
		elif ai.state == CompanionAI.State.RETURN: doing = "returning"
		lines.append("%s  %d%%  %s" % [d.get_meta("drone_data").short_label, int(100 * (d.shield + d.armor + d.structure) / (d.max_shield() + d.max_armor() + d.max_structure())), doing])
	var w := view.wingmen.filter(func(x): return is_instance_valid(x) and x.alive)
	if not w.is_empty():
		lines.append("Wingmen: %d (attack your active target)" % w.size())
	_drone_list.text = "\n".join(lines) if not lines.is_empty() else "None in space"


## Right-click Orbit / Keep / Warp: pick that button's default (0 orbit, 1 keep, 2 warp).
func _on_range_button_input(event: InputEvent, which: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_range_menu_for = which
		var presets: Array = SystemView.WARP_PRESETS if which == 2 else SystemView.RANGE_PRESETS
		var current: float = [view.orbit_range, view.keep_range, view.warp_range][which]
		_range_menu_popup.clear()
		_range_menu_popup.add_separator(["Default orbit range", "Default keep-at-range", "Default warp distance"][which])
		for i in presets.size():
			_range_menu_popup.add_radio_check_item(Fmt.distance(presets[i]), i)
			_range_menu_popup.set_item_checked(-1, is_equal_approx(presets[i], current))
		_range_menu_popup.position = Vector2i(get_viewport().get_mouse_position())
		_range_menu_popup.reset_size()
		_range_menu_popup.popup()
		[_orbit_button, _keep_button, _warp_button][which].accept_event()


func _on_default_range_picked(id: int) -> void:
	match _range_menu_for:
		0: view.orbit_range = SystemView.RANGE_PRESETS[id]
		1: view.keep_range = SystemView.RANGE_PRESETS[id]
		2: view.warp_range = SystemView.WARP_PRESETS[id]


func _build_targets(root: Control) -> void:
	_targets_row = HBoxContainer.new()
	_targets_row.anchor_left = 0.5
	_targets_row.anchor_right = 0.5
	_targets_row.offset_top = 12
	_targets_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_targets_row.add_theme_constant_override("separation", 8)
	_targets_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_targets_row)

	_notice = Label.new()
	_notice.anchor_left = 0.5
	_notice.anchor_right = 0.5
	_notice.anchor_top = 0.5
	_notice.anchor_bottom = 0.5
	_notice.offset_top = 140
	_notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	_notice.add_theme_font_size_override("font_size", 18)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_notice)

	_pursuit = Label.new()
	_pursuit.anchor_left = 0.5
	_pursuit.anchor_right = 0.5
	_pursuit.offset_top = 96
	_pursuit.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pursuit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pursuit.add_theme_font_size_override("font_size", 18)
	_pursuit.add_theme_color_override("font_outline_color", Color.BLACK)
	_pursuit.add_theme_constant_override("outline_size", 4)
	_pursuit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_pursuit)


## Compact two-column layout so the bottom of the screen stays visible:
## left = shield/armor/hull/capacitor, right = module rack and speed.
func _build_status(root: Control) -> void:
	var v := _panel(root, Vector2(0.5, 1), Vector2(0, -12), Vector2(780, 0))
	_order_label = Label.new()
	_order_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_order_label)
	var cols := HBoxContainer.new()
	_status_cols = cols
	cols.add_theme_constant_override("separation", 14)
	v.add_child(cols)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 290
	left.add_theme_constant_override("separation", 0)
	cols.add_child(left)
	for spec in [["Shield", SHIELD_COL], ["Armor", ARMOR_COL], ["Hull", HULL_COL], ["Cap", CAP_COL]]:
		var row := HBoxContainer.new()
		left.add_child(row)
		var l := Label.new()
		l.text = spec[0]
		l.custom_minimum_size.x = 56
		l.add_theme_font_size_override("font_size", 13)
		row.add_child(l)
		var bar := _bar(spec[1], 10)
		row.add_child(bar)
		var val := Label.new()
		val.custom_minimum_size.x = 92
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_size_override("font_size", 13)
		row.add_child(val)
		_hp_rows.append({"bar": bar, "value": val, "label": l})

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 2)
	cols.add_child(right)
	_module_row = HBoxContainer.new()
	_module_row.add_theme_constant_override("separation", 4)
	right.add_child(_module_row)

	var row := HBoxContainer.new()
	right.add_child(row)
	_speed_label = Label.new()
	_speed_label.custom_minimum_size.x = 140
	_speed_label.add_theme_font_size_override("font_size", 13)
	row.add_child(_speed_label)
	_speed_bar = _bar(Color(0.55, 0.8, 1.0), 8)
	_speed_bar.custom_minimum_size.x = 80
	row.add_child(_speed_bar)
	_throttle = HSlider.new()
	_throttle.min_value = 0.05
	_throttle.max_value = 1.0
	_throttle.step = 0.05
	_throttle.value = 1.0
	_throttle.custom_minimum_size.x = 90
	_throttle.tooltip_text = "Speed limit"
	_throttle.focus_mode = Control.FOCUS_NONE
	_throttle.value_changed.connect(func(x): if view.player_ok(): view.player.throttle = x)
	row.add_child(_throttle)
	var stop := Button.new()
	stop.text = "Stop"
	stop.tooltip_text = "Stop ship (Ctrl+Space)"
	stop.focus_mode = Control.FOCUS_NONE
	stop.pressed.connect(func(): if view.player_ok(): view.player.cmd_stop())
	row.add_child(stop)


func _build_help(root: Control) -> void:
	var tl := HBoxContainer.new()
	tl.position = Vector2(12, 8)
	tl.add_theme_constant_override("separation", 12)
	root.add_child(tl)
	var fb := Button.new()
	fb.text = "Fitting (Alt+F)"
	fb.focus_mode = Control.FOCUS_NONE
	fb.pressed.connect(func(): fitting.toggle())
	tl.add_child(fb)
	_credits = Label.new()
	_credits.modulate = Color(1.0, 0.85, 0.45)
	tl.add_child(_credits)
	_system_label = Label.new()
	_system_label.modulate = Color(0.7, 0.85, 1.0)
	tl.add_child(_system_label)
	_help_hint = Label.new()
	_help_hint.text = "F10: map   H: controls   F9: feedback   ·   %s" % BuildInfo.label()
	_help_hint.modulate = Color(1, 1, 1, 0.45)
	tl.add_child(_help_hint)

	station_window = StationWindow.new()
	station_window.view = view
	root.add_child(station_window)
	fitting = FittingWindow.new()
	fitting.view = view
	root.add_child(fitting)
	feedback = FeedbackWindow.new()
	feedback.view = view
	add_child(feedback)  # On the HUD layer, above every window; runs while paused.
	market = MarketWindow.new()
	market.view = view
	root.add_child(market)
	static_overlay = StaticOverlay.new()
	root.add_child(static_overlay)
	root.move_child(static_overlay, 0)
	comms = CommsPanel.new()
	comms.hiss = func(t): static_overlay.burst(t)
	root.add_child(comms)
	_build_tracker(root)
	_map = StarMap.new()  # Last, so it draws over the station screen too.
	_map.view = view
	root.add_child(_map)

	_help = PanelContainer.new()
	_help.anchor_top = 0.5
	_help.anchor_bottom = 0.5
	_help.offset_left = 12
	_help.grow_vertical = Control.GROW_DIRECTION_BOTH
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.visible = false
	root.add_child(_help)
	var l := Label.new()
	l.text = "CONTROLS (EVE defaults)   H to close\n\n" \
		+ "Click: select        Right-click: menu\n" \
		+ "Double-click: space = move there, Overview row = approach\n" \
		+ "Hold Q / W / E + click: approach / orbit / keep at range\n" \
		+ "Ctrl+Space: stop\n" \
		+ "Ctrl+click: lock        Ctrl+Shift+click: unlock\n" \
		+ "Target cards: click like the ship, right-click menu\n" \
		+ "F1-F8 high slots   Alt+F1-F8 mid   Ctrl+F1-F8 low\n" \
		+ "Weapon with nothing locked: click a ship to lock + fire\n" \
		+ "    (right-click or Esc cancels)\n" \
		+ "Drag empty space: pan camera\n" \
		+ "Hold Ctrl / Q / W / E + drag: box (Ctrl = lock all)\n\n" \
		+ "Drones: Shift+F launch   F engage active target   Shift+R return\n" \
		+ "Hold S + click: warp to   Hold D + click: dock / jump   F10: star map   F9: playtest feedback\n" \
		+ "Right-click station: Dock (saves). Right-click your wreck: Loot all\n" \
		+ "Alt+F: fitting window (docked: refit, load ammo and drones)\n" \
		+ "Story: Lt. Reyne on the station screen; the gold line top-left is your objective\n\n" \
		+ "Extras: Tab next object   Esc deselect   Wheel zoom   C follow ship"
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.add_child(l)


# --- Story: mission tracker and tutorial prompts --------------------------------

func _build_tracker(root: Control) -> void:
	_tracker = Label.new()
	_tracker.position = Vector2(12, 44)
	_tracker.add_theme_font_size_override("font_size", 14)
	_tracker.add_theme_color_override("font_color", Color("#C9A24A"))
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tracker)
	# Tutorial skip: two clicks (arm, then confirm).
	_skip = Button.new()
	_skip.position = Vector2(12, 92)
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_size_override("font_size", 12)
	_skip.visible = false
	_skip.pressed.connect(func():
		if _skip_armed:
			_skip_armed = false
			view.missions.skip_tutorial()
		else:
			_skip_armed = true
		_update_tracker())
	root.add_child(_skip)

	# Ship Computer prompts play in the comms box (CommsPanel.set_prompt).
	comms.prompt_dismissed.connect(_next_tip)
	comms.prompts_off.connect(func():
		view.missions.set_tutorials(false)
		_tip_queue.clear()
		_next_tip())

	view.missions.comms.connect(func(l): comms.say(l))
	view.missions.tutorial.connect(func(k, text):
		_tip_queue.append([k, text])
		if _tip_key == "": _next_tip())
	view.missions.static_changed.connect(func(on): static_overlay.on = on)


func _next_tip() -> void:
	_tip_done_in = -1.0
	if _tip_queue.is_empty():
		_tip_key = ""
		comms.clear_prompt()
		return
	var t: Array = _tip_queue.pop_front()
	_tip_key = t[0]
	_tip_loot0 = view.loot_count
	comms.set_prompt(t[1])


## Did the pilot just do what the current prompt asks? (Prompts without a check wait for "Got it".)
func _prompt_done(key: String) -> bool:
	var p := view.player
	var ok := view.player_ok()
	match key:
		"undock": return not view.docked and view.has_ship()
		"warp": return ok and p.in_warp
		"approach": return ok and p.order == Ship.Order.APPROACH
		"orbit": return ok and p.order == Ship.Order.ORBIT
		"keep_at_range": return ok and p.order == Ship.Order.KEEP_AT_RANGE
		"lock": return ok and not p.locked.is_empty()
		"weapon": return ok and p.modules.any(func(m): return m.is_weapon() and m.active)
		"dock": return view.docked
		"loot": return view.loot_count > _tip_loot0
		"market": return market.visible or fitting.visible
		"fit_drones": return view.has_ship() and p.drone_capacity() > 0 and not p.drone_bay.is_empty()
		"hire": return view.wingmen.any(func(w): return is_instance_valid(w) and w.alive)
		"drones": return not view.drones_out.is_empty()
	return false


var _tip_loot0 := 0


## Called every frame: tick the "✓" and close the prompt when its action is done.
func _tick_tip(delta: float) -> void:
	if _tip_key == "":
		return
	if _tip_done_in >= 0.0:
		_tip_done_in -= delta
		if _tip_done_in < 0.0: _next_tip()
		return
	if _prompt_done(_tip_key):
		comms.mark_prompt_done()
		_tip_done_in = 1.2


func _update_tracker() -> void:
	var r := view.missions
	var m := r.mission()
	if m and (r.is_active() or not r.story().recovery.is_empty()):
		_tracker.text = "%s\n▸ %s" % [m.title, r.objective_text()]
	elif r.offer() or (r.job_mode() and not r.job_offers().is_empty()):
		_tracker.text = ("Lt. Reyne has bounty jobs for you" if r.job_mode() else "Lt. Reyne has work for you") + " (dock: station screen)" if not view.docked else ""
	elif r.st().state == "called":
		_tracker.text = "%s wants to see you: dock at %s" % [m.giver, GalaxyData.HOME_STATION]
	else:
		_tracker.text = ""
	_skip.visible = r.is_tutorial()
	if not _skip.visible: _skip_armed = false
	_skip.text = "Confirm: skip tutorial" if _skip_armed else "Skip tutorial"
	_skip.modulate = Color(1, 0.6, 0.55) if _skip_armed else Color(1, 1, 1, 0.7)


func toggle_map() -> void:
	_map.visible = not _map.visible


func toggle_help() -> void:
	_help.visible = not _help.visible
	_help_hint.visible = not _help.visible


func _order_button(t: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 13)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE  # Space must never press a HUD button.
	b.pressed.connect(cb)
	_sel_buttons.append(b)
	return b


# --- Player binding (a new ship after respawn) ---------------------------------

func _bind_player(p: Ship) -> void:
	if _bound_player != p:
		p.fit_changed.connect(func(x: Ship): if x == view.player: _bind_player(x))
	_bound_player = p
	for w in _module_widgets:
		w.box.queue_free()
	_module_widgets.clear()
	for i in p.modules.size():
		var m := p.modules[i]
		if m.data.is_passive():
			continue  # Passives have no rack button or hotkey (EVE).
		var n := m.rack_pos
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := Button.new()
		b.custom_minimum_size = Vector2(108, 44)
		b.add_theme_font_size_override("font_size", 12)
		b.clip_text = true
		b.tooltip_text = m.data.describe()
		b.pressed.connect(view.toggle_module.bind(i))
		b.focus_mode = Control.FOCUS_NONE  # Keep Space/Enter from re-triggering it.
		box.add_child(b)
		var bar := _bar(ACTIVE_COL, 4)
		box.add_child(bar)
		_module_row.add_child(box)
		_module_widgets.append({"box": box, "button": b, "bar": bar, "key": Controls.slot_label(m.data.slot, n), "index": i})
	_throttle.value = p.throttle


# --- Refresh -------------------------------------------------------------------

func on_selection_changed() -> void:
	_update_selected()
	# Can be called from inside the Overview's own click signal, where the Tree refuses
	# to be modified, so refresh it once the click has finished.
	_refresh_overview.call_deferred()


func _update_status() -> void:
	var p := view.player
	var h := p.hull
	_order_label.text = p.describe_order()
	var vals := [[p.shield, p.max_shield(), "shield"], [p.armor, p.max_armor(), "armor"],
		[p.structure, p.max_structure(), "structure"], [p.capacitor, p.max_capacitor(), ""]]
	for i in 4:
		var cur: float = vals[i][0]
		var mx: float = vals[i][1]
		_hp_rows[i].bar.value = cur / maxf(mx, 1.0)
		var unit := " GJ" if i == 3 else ""
		_hp_rows[i].value.text = "%d / %d%s" % [int(cur), int(mx), unit]
		if vals[i][2] != "":
			_hp_rows[i].label.tooltip_text = "Resist: kinetic %d%%, EM %d%%" % [int(round(h.resist(vals[i][2], "kinetic") * 100)), int(round(h.resist(vals[i][2], "em") * 100))]
			_hp_rows[i].label.mouse_filter = Control.MOUSE_FILTER_PASS
	_speed_label.text = "%s / %s" % [Fmt.speed(p.velocity.length()), Fmt.speed(p.max_speed())]
	_speed_label.tooltip_text = "Current / max speed (slider: speed limit)"
	_speed_bar.value = p.velocity.length() / p.top_speed()


func _update_modules() -> void:
	var p := view.player
	for w in _module_widgets:
		var i: int = w.index
		var m: ShipModule = p.modules[i]
		var b: Button = w.button
		var line2 := ""
		if m.is_reloading():
			line2 = "Reloading %.1fs" % m.reload_left
		elif m.uses_ammo():
			var wd := m.data as WeaponData
			line2 = "%d (%d)" % [m.ammo, p.ammo_available(wd.charge)]
		elif m.data.cap_use > 0:
			line2 = "%d GJ" % int(m.data.cap_use)
		b.text = "%s\n%s" % [m.data.short_name(), w.key + ("   " + line2 if line2 != "" else "")]
		if view.is_waiting(i):
			b.modulate = WAITING_COL
			line2 = "waiting..."
			b.text = "%s\n%s" % [m.data.short_name(), w.key + "   " + line2]
		else:
			b.modulate = STOPPING_COL if m.active and m.stopping else (ACTIVE_COL if m.active else Color.WHITE)
		w.bar.value = m.progress()


func _update_selected() -> void:
	_warp_button.text = "Warp %s" % Fmt.distance(view.warp_range)
	_orbit_button.text = "Orbit %s" % Fmt.distance(view.orbit_range)
	_keep_button.text = "Keep %s" % Fmt.distance(view.keep_range)
	var s := view.selected if is_instance_valid(view.selected) else null
	var p := view.player if view.player_ok() else null
	var can_order := s != null and p != null and s != p
	for b in _sel_buttons:
		b.disabled = not can_order
	var ship := s as Ship
	_lock_button.disabled = not can_order
	if s == view.station:
		_lock_button.text = "Dock"
		_lock_button.tooltip_text = "Dock (flies there first if over %s away)" % Fmt.distance(Balance.d().dock_range)
	elif s is Stargate:
		_lock_button.text = "Jump"
		_lock_button.tooltip_text = "Jump to %s (D+click; flies there first if over %s away)" % [GalaxyData.SYSTEMS[s.destination].name, Fmt.distance(Balance.d().jump_range)]
	elif s is Wreck:
		_lock_button.text = "Loot"
		_lock_button.tooltip_text = "Loot all (flies there first if over %s away)" % Fmt.distance(Balance.d().loot_range)
	else:
		_lock_button.disabled = not can_order or ship == null
		_lock_button.text = "Unlock" if p and ship and (p.is_locked(ship) or p.is_locking(ship)) else "Lock"
		_lock_button.tooltip_text = "Lock / unlock target (Ctrl+click / Ctrl+Shift+click)"
	if s == null:
		_sel_name.text = "Nothing selected"
		_sel_info.text = "Click an object or use the Overview."
		return
	_sel_name.text = s.display_name
	var info := "%s   Speed %s" % [s.kind_label(), Fmt.speed(s.velocity.length())]
	if p and s != p:
		info += "   Distance %s" % Fmt.distance(p.surface_distance_to(s))
	if ship:
		info += "\nShield %d%%  Armor %d%%  Hull %d%%" % [
			int(100 * ship.shield / ship.max_shield()), int(100 * ship.armor / ship.max_armor()),
			int(100 * ship.structure / ship.max_structure())]
	_sel_info.text = info


## Locked targets first (oldest first), then ones still locking.
func _update_targets() -> void:
	var p := view.player
	var targets: Array = p.locked.filter(func(t): return p.target_ok(t))
	for l in p.locking:
		if p.target_ok(l.target):
			targets.append(l.target)
	while _cards.size() < targets.size():
		_cards.append(_make_card(_cards.size()))
	while _cards.size() > targets.size():
		_cards.pop_back().panel.queue_free()
	for i in targets.size():
		var t: Ship = targets[i]
		var c: Dictionary = _cards[i]
		c.target = t
		c.name.text = t.display_name
		if p.is_locked(t):
			c.info.text = Fmt.distance(p.surface_distance_to(t))
		else:
			c.info.text = "Locking %d%%" % int(100 * p.lock_progress(t))
		c.bars[0].value = t.shield / t.max_shield()
		c.bars[1].value = t.armor / t.max_armor()
		c.bars[2].value = t.structure / t.max_structure()
		var style := _card_style_active if t == p.active_target else _card_style
		if c.panel.get_theme_stylebox("panel") != style:
			c.panel.add_theme_stylebox_override("panel", style)
		c.panel.modulate.a = 1.0 if p.is_locked(t) else 0.6


func _make_card(index: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(210, 0)
	panel.add_theme_stylebox_override("panel", _card_style)
	panel.tooltip_text = "Click: select / make active (Q/W/E/Ctrl+click work here too)   Right-click: menu"
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(v)
	var n := Label.new()
	n.clip_text = true
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var info := Label.new()
	info.modulate = Color(0.8, 0.8, 0.85)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(info)
	var bars := []
	for col in [SHIELD_COL, ARMOR_COL, HULL_COL]:
		var b := _bar(col, 6)
		v.add_child(b)
		bars.append(b)
	_targets_row.add_child(panel)
	var card := {"panel": panel, "name": n, "info": info, "bars": bars, "target": null}
	panel.gui_input.connect(_on_card_input.bind(card))
	return card


func _on_card_input(event: InputEvent, card: Dictionary) -> void:
	if not (event is InputEventMouseButton and event.pressed) or not view.player_ok():
		return
	var t = card.target
	if not view.player.target_ok(t):
		return
	# A card is the ship itself, EVE-style: left-click = clicking the ship (select, plus
	# held Q/W/E/Ctrl orders) and makes it the active target; right-click = its menu.
	if event.button_index == MOUSE_BUTTON_LEFT:
		view.player.set_active_target(t)
		view.click_object(t)
		card.panel.accept_event()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if view.armed_module >= 0:
			view.cancel_armed()
			card.panel.accept_event()
			return
		view.select(t)
		open_context_menu(t, t.position, card.panel.get_global_mouse_position())
		card.panel.accept_event()


## Updates rows in place (rows are only recreated when the set of objects changes),
## so clicks and double-clicks on a row are never lost to a refresh.
func _refresh_overview() -> void:
	# In space distances are from your ship; docked, from the station.
	var ref: SpaceObject = view.player if view.player_ok() else (view.station if view.docked else null)
	if ref == null:
		return
	_rebuilding = true
	var p: Ship = view.player if view.player_ok() else null
	var tab := _overview_tabs.current_tab
	var list := view.objects().filter(func(o): return o != ref and o != view.player and _overview_shows(o, tab))
	list.sort_custom(func(a, b): return ref.surface_distance_to(a) < ref.surface_distance_to(b))
	var root := _overview.get_root()
	if root == null:
		root = _overview.create_item()
	var rows := root.get_children()
	while rows.size() < list.size():
		rows.append(_overview.create_item(root))
	while rows.size() > list.size():
		rows.pop_back().free()
	for i in list.size():
		var o: SpaceObject = list[i]
		var it: TreeItem = rows[i]
		it.set_text(0, Fmt.distance(ref.surface_distance_to(o)))
		it.set_text(2, o.kind_label())
		it.set_metadata(0, o)
		var ship := o as Ship
		var locked := ship != null and p != null and p.is_locked(ship)
		var hostile := ship != null and ship.hostile
		it.set_text(1, ("► " if locked else "") + o.display_name)
		var col := Color(1.0, 0.45, 0.38) if hostile else (Color(0.5, 1.0, 0.6) if ship and ship.friendly else (AMBIENT_COLOR if ship and ship.ambient != "" else Color(0.9, 0.9, 0.9)))
		if o is CombatSite:
			col = Color(1.0, 0.7, 0.4)
		for c in 3:
			it.set_custom_color(c, col)
		if o == view.selected:
			if not it.is_selected(0):
				it.select(0)
		elif it.is_selected(0):
			it.deselect(0)
	_rebuilding = false


## Fires on every click on a row (unlike item_selected), so EVE hold-key clicks
## (Q/W/E/Ctrl + click) work on rows that are already selected.
func _on_overview_clicked(_pos: Vector2, button: int) -> void:
	if _rebuilding or not view.player_ok():  # Rows go stale while you're dead.
		return
	var it := _overview.get_selected()
	if it == null or not is_instance_valid(it.get_metadata(0)):
		return
	var o: SpaceObject = it.get_metadata(0)
	if button == MOUSE_BUTTON_LEFT:
		view.click_object(o)
	elif button == MOUSE_BUTTON_RIGHT:
		if view.armed_module >= 0:
			view.cancel_armed()
			return
		view.select(o)
		open_context_menu(o, o.position, get_viewport().get_mouse_position())


## Which objects each Overview tab lists.
func _overview_shows(o: SpaceObject, tab: int) -> bool:
	var ship := o as Ship
	var hostile := ship != null and ship.hostile
	var friendly := ship != null and ship.friendly
	var travel := o.kind in [SpaceObject.Kind.GATE, SpaceObject.Kind.STATION, SpaceObject.Kind.SITE]
	match tab:
		0: return o.kind != SpaceObject.Kind.ASTEROID and not friendly  # General
		1: return hostile  # Combat (wrecks show on General and All)
		2: return travel  # Travel
		3: return ship != null and ship.ambient != ""  # Traffic: haulers and patrols (never on Combat)
	return true  # All


## EVE: double-click an Overview row to approach it. Skipped while a hold-key order
## (Q/W/E/Ctrl+click) is in progress, so that order isn't overridden.
func _on_overview_double_clicked() -> void:
	if not view.player_ok() or Input.is_key_pressed(KEY_CTRL) or Controls.held("order_approach") \
			or Controls.held("order_orbit") or Controls.held("order_keep_range"):
		return
	var it := _overview.get_selected()
	if it and is_instance_valid(it.get_metadata(0)):
		view.order_approach(it.get_metadata(0))


# --- Context menu --------------------------------------------------------------

## Same order as EVE's menu, top to bottom:
## Approach, Orbit >, Keep at Range > (ships), Jump (gates), Look at, Track, Lock Target.
func open_context_menu(target: SpaceObject, world_pos: Vector2, screen_pos: Vector2) -> void:
	if not view.player_ok():
		return
	_menu.clear(true)
	_menu_world_pos = world_pos
	if target == view.station:
		_menu.add_item("Dock", MenuId.DOCK)
	if target is Wreck:
		_menu.add_item("Loot all (%d items)" % target.item_count(), MenuId.LOOT)
	if target and target != view.player:
		_menu.add_item("Approach", MenuId.APPROACH)
		var wp := PopupMenu.new()
		for i in SystemView.WARP_PRESETS.size():
			wp.add_item("Within %s" % Fmt.distance(SystemView.WARP_PRESETS[i]), MenuId.WARP_BASE + i)
		wp.id_pressed.connect(_on_menu)
		_menu.add_submenu_node_item("Warp To (%s)" % Fmt.distance(view.warp_range), wp, MenuId.WARP_DEFAULT)
		if view.player_ok() and view.player.position.distance_to(target.position) < Balance.d().min_warp:
			_menu.set_item_disabled(-1, true)
		# Clicking the line itself = default range; hovering opens a one-off range list.
		_menu.add_submenu_node_item("Orbit (%s)" % Fmt.distance(view.orbit_range),
			_range_menu(MenuId.ORBIT_BASE), MenuId.ORBIT_DEFAULT)
		if target is Ship:
			_menu.add_submenu_node_item("Keep at Range (%s)" % Fmt.distance(view.keep_range),
				_range_menu(MenuId.KEEP_BASE), MenuId.KEEP_DEFAULT)
		if target is Stargate:
			_menu.add_item("Jump", MenuId.JUMP)
		_menu.add_item("Look at", MenuId.LOOK_AT)
		_menu.add_item("Track", MenuId.TRACK)
		if target is Ship:
			var p := view.player
			var locked := p.is_locked(target) or p.is_locking(target)
			_menu.add_item("Unlock Target" if locked else "Lock Target", MenuId.LOCK)
	elif target == view.player:
		_menu.add_item("Look at", MenuId.LOOK_AT)
		_menu.add_item("Stop ship", MenuId.STOP)
	else:
		_menu.add_item("Move here", MenuId.MOVE_HERE)
		_menu.add_item("Stop ship", MenuId.STOP)
	_menu.position = Vector2i(screen_pos)
	_menu.reset_size()
	_menu.popup()


## One-off range list for a single order (does not change the default).
func _range_menu(base: int) -> PopupMenu:
	var m := PopupMenu.new()
	for i in SystemView.RANGE_PRESETS.size():
		m.add_item(Fmt.distance(SystemView.RANGE_PRESETS[i]), base + i)
	m.id_pressed.connect(_on_menu)
	return m


## Godot's submenu lines only open their submenu, they don't report clicks. EVE lets
## you click "Orbit (1,000 m)" itself to use the default, so catch that click here.
func _on_menu_window_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed):
		return
	var i := _menu.get_focused_item()
	if i < 0:
		return
	var id := _menu.get_item_id(i)
	if id == MenuId.ORBIT_DEFAULT or id == MenuId.KEEP_DEFAULT or id == MenuId.WARP_DEFAULT:
		_menu.hide()
		_on_menu(id)


func _on_menu(id: int) -> void:
	if not view.player_ok():
		return
	if id == MenuId.APPROACH:
		view.order_approach()
	elif id == MenuId.LOCK:
		view.toggle_lock()
	elif id == MenuId.ORBIT_DEFAULT:
		view.order_orbit()
	elif id == MenuId.KEEP_DEFAULT:
		view.order_keep_at_range()
	elif id == MenuId.WARP_DEFAULT:
		view.request_warp(view.selected)
	elif id >= MenuId.WARP_BASE and id < MenuId.WARP_BASE + 100:
		view.request_warp(view.selected, SystemView.WARP_PRESETS[id - MenuId.WARP_BASE])
	elif id == MenuId.JUMP:
		if view.selected is Stargate: view.request_jump(view.selected)
	elif id == MenuId.DOCK:
		view.request_dock()
	elif id == MenuId.LOOT:
		if view.selected is Wreck: view.request_loot(view.selected)
	elif id == MenuId.LOOK_AT:
		if is_instance_valid(view.selected):
			view.camera.look_at_object(view.selected)
	elif id == MenuId.TRACK:
		if is_instance_valid(view.selected) and view.selected != view.player:
			view.camera.track_object(view.player, view.selected)
	elif id >= MenuId.KEEP_BASE and id < MenuId.KEEP_BASE + 100:
		view.order_keep_at_range(SystemView.RANGE_PRESETS[id - MenuId.KEEP_BASE])
	elif id >= MenuId.ORBIT_BASE and id < MenuId.ORBIT_BASE + 100:
		view.order_orbit(SystemView.RANGE_PRESETS[id - MenuId.ORBIT_BASE])
	elif id == MenuId.MOVE_HERE:
		view.player.cmd_move_to(_menu_world_pos)
	elif id == MenuId.STOP:
		view.player.cmd_stop()
