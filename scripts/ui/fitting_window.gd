class_name FittingWindow
extends PanelContainer
## Fitting window (Alt+F). Left: the ship's slots, click a fitted module to unfit it.
## Right: the module hangar, click to fit. Bottom: power grid / CPU. Refitting only works
## near the station until docking exists (step 6).
##
## Contents are rebuilt deferred: a button must never be freed inside its own signal.

var view: SystemView

var _status: Label
var _stats: Label
var _slots_box: VBoxContainer
var _ships_box: VBoxContainer
var _hangar_box: VBoxContainer
var _pg_bar: ProgressBar
var _pg_label: Label
var _cpu_bar: ProgressBar
var _cpu_label: Label
var _title: Label
var _queued := false
var _last_can_refit := false
var _bound: Ship = null


func _ready() -> void:
	custom_minimum_size = Vector2(720, 0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.07, 0.1, 0.97)
	bg.border_color = Color(0.3, 0.45, 0.6)
	bg.set_border_width_all(1)
	bg.set_content_margin_all(12)
	add_theme_stylebox_override("panel", bg)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)

	var top := HBoxContainer.new()
	v.add_child(top)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	var close := Button.new()
	close.text = "Close (Alt+F)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): visible = false)
	top.add_child(close)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	v.add_child(_status)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	v.add_child(cols)
	_slots_box = VBoxContainer.new()
	_slots_box.custom_minimum_size.x = 340
	cols.add_child(_slots_box)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(_heading("Ships  (click to board)"))
	_ships_box = VBoxContainer.new()
	right.add_child(_ships_box)
	right.add_child(_heading("Module hangar  (click to fit)"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 260
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_hangar_box = VBoxContainer.new()
	_hangar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_hangar_box)

	for spec in [["Power grid", Color(0.95, 0.45, 0.35)], ["CPU", Color(0.4, 0.8, 1.0)]]:
		var row := HBoxContainer.new()
		v.add_child(row)
		var l := Label.new()
		l.text = spec[0]
		l.custom_minimum_size.x = 90
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size.y = 12
		var fill := StyleBoxFlat.new()
		fill.bg_color = spec[1]
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		var val := Label.new()
		val.custom_minimum_size.x = 130
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(val)
		if spec[0] == "CPU":
			_cpu_bar = bar; _cpu_label = val
		else:
			_pg_bar = bar; _pg_label = val
	_stats = Label.new()
	_stats.modulate = Color(0.8, 0.85, 0.9)
	_stats.add_theme_font_size_override("font_size", 13)
	v.add_child(_stats)

	view.hangar.changed.connect(refresh)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


## Schedules a rebuild after the current input event has finished.
func refresh() -> void:
	if not _queued:
		_queued = true
		_rebuild.call_deferred()


func _process(_delta: float) -> void:
	if not view.has_ship():
		return
	if _bound != view.player:  # New ship after a death: listen to its refits.
		_bound = view.player
		view.player.fit_changed.connect(func(_s): refresh())
		refresh()
	if visible and view.can_refit_here() != _last_can_refit:
		refresh()  # Flew into / out of station range.


func _heading(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.modulate = Color(0.6, 0.8, 1.0)
	return l


## Your ships: board one from here while docked (EVE: ship hangar next to the fitting).
func _rebuild_ships() -> void:
	var p := view.profile
	for i in p.ships.size():
		var r: Dictionary = p.ships[i]
		var here := i == p.active
		var b := _button(("► " if here else "") + str(r.name), "Your current ship" if here else ("Board this ship" if view.docked else "Dock to switch ships"))
		b.disabled = here or not view.docked
		b.pressed.connect(func(): view.board(i))
		_ships_box.add_child(b)
	if p.ships.is_empty():
		var l := Label.new()
		l.text = "None. Get a free corvette on the station screen."
		_ships_box.add_child(l)


func _rebuild() -> void:
	_queued = false
	for c in _slots_box.get_children() + _hangar_box.get_children() + _ships_box.get_children():
		c.queue_free()
	_rebuild_ships()
	if not view.has_ship():
		_title.text = "Fitting"
		_status.text = "No ship."
		return
	var p := view.player
	var h := p.hull
	var can := view.can_refit_here()
	_last_can_refit = can
	_title.text = "Fitting: %s" % h.display_name
	if can:
		_status.text = "Docked at %s: refitting available." % GalaxyData.HOME_STATION
		_status.modulate = Color(0.5, 1.0, 0.6)
	else:
		_status.text = "View only. Dock at %s to refit." % GalaxyData.HOME_STATION
		_status.modulate = Color(1.0, 0.75, 0.4)

	for slot in [ModuleData.Slot.HIGH, ModuleData.Slot.MID, ModuleData.Slot.LOW]:
		var total := Fitting.slot_count(h, slot)
		var start := Fitting.slot_start(h, slot)
		_slots_box.add_child(_heading("%s slots  (%d / %d)" % [["High", "Mid", "Low"][slot], Fitting.slots_used(p.fit, slot), total]))
		for k in total:
			var i := start + k
			var m: ModuleData = p.layout[i] if i < p.layout.size() else null
			var key := Controls.slot_label(slot, k) if slot != ModuleData.Slot.LOW else "L%d" % (k + 1)
			if m == null:
				var e := _button("%s   (empty)" % key, "")
				e.disabled = true
				_slots_box.add_child(e)
				continue
			var b := _button("%s   %s   %s MW / %s tf" % [key, m.display_name, m._n(m.power), m._n(m.cpu)], m.describe() + "\n\nClick to unfit (back to hangar)")
			b.disabled = not can
			b.pressed.connect(view.unfit_module.bind(i))
			_slots_box.add_child(b)

	if p.drone_capacity() > 0:
		_slots_box.add_child(_heading("Drone bay  (%d / %d)" % [p.drone_bay.size(), p.drone_capacity()]))
	for i in p.drone_bay.size():
		var e: Dictionary = p.drone_bay[i]
		var d: DroneData = e.data
		var hp := int(100 * (e.shield + e.armor + e.structure) / (d.hull.shield_hp + d.hull.armor_hp + d.hull.structure_hp))
		var b := _button("%s   %d%%" % [d.display_name, hp], d.describe() + "\n\nClick to unload (back to hangar)")
		b.disabled = not can
		b.pressed.connect(view.unload_drone.bind(i))
		_slots_box.add_child(b)
	_slots_box.add_child(_heading("Cargo hold  (%.1f / %.0f m3)" % [p.cargo_volume(), h.cargo_capacity]))
	if p.cargo.is_empty():
		var l := Label.new()
		l.text = "Empty. Load ammo from the hangar."
		l.modulate = Color(1, 1, 1, 0.6)
		_slots_box.add_child(l)
	for path in p.cargo:
		var it = load(path)
		var b := _button("%s  ×%d" % [it.display_name, p.cargo[path]], "Click to unload all to the hangar")
		b.disabled = not can
		b.pressed.connect(view.unload_cargo.bind(path))
		_slots_box.add_child(b)

	for c in view.hangar.charges():
		var b := _button("%s  ×%d    Ammo" % [c.display_name, view.hangar.count(c)], c.describe() + "\n\nClick to load 200 into cargo")
		b.disabled = not can or p.cargo_room() < c.volume
		b.pressed.connect(view.load_cargo.bind(c.resource_path, 200))
		_hangar_box.add_child(b)
	for d in view.hangar.drones():
		var full := p.drone_bay.size() >= p.drone_capacity()
		var why := "\n\nThis hull has no drone bay" if p.drone_capacity() == 0 else ("\n\nDrone bay full" if full else "\n\nClick to load into drone bay")
		var b := _button("%s  ×%d    Drone" % [d.display_name, view.hangar.count(d)], d.describe() + why)
		b.disabled = not can or full
		b.pressed.connect(view.load_drone.bind(d))
		_hangar_box.add_child(b)
	var items := view.hangar.items()
	if items.is_empty() and view.hangar.drones().is_empty() and view.hangar.charges().is_empty():
		var l := Label.new()
		l.text = "Empty. Buy modules on the Market, or loot them from wrecks."
		_hangar_box.add_child(l)
	for m in items:
		var err := Fitting.can_add(h, p.fit, m)
		var b := _button("%s  ×%d    %s   %s MW / %s tf" % [m.display_name, view.hangar.count(m), m.slot_name(), m._n(m.power), m._n(m.cpu)],
			m.describe() + ("\n\n" + err if err != "" else "\n\nClick to fit"))
		b.disabled = not can or err != ""
		b.pressed.connect(view.fit_module.bind(m))
		_hangar_box.add_child(b)

	var pg := Fitting.power_used(p.fit)
	var cpu := Fitting.cpu_used(p.fit)
	_pg_bar.value = pg / maxf(h.powergrid, 0.001)
	_pg_label.text = "%s / %s MW" % [_n(pg), _n(h.powergrid)]
	_cpu_bar.value = cpu / maxf(h.cpu, 0.001)
	_cpu_label.text = "%s / %s tf" % [_n(cpu), _n(h.cpu)]
	var dps := 0.0
	for m in p.fit:
		if m is WeaponData:
			dps += m.damage / m.cycle_time
	_stats.text = "Shield %d   Armor %d   Hull %d   Capacitor %d GJ   Weapon DPS %.1f (at 100%% hits)" % [
		int(p.max_shield()), int(p.max_armor()), int(p.max_structure()), int(p.max_capacitor()), dps * p.damage_multiplier()]


func _button(t: String, tip: String) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	return b


func _n(x: float) -> String:
	return str(int(x)) if is_equal_approx(x, roundf(x)) else "%.1f" % x
