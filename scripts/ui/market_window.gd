class_name MarketWindow
extends PanelContainer
## Station market: buy (left) and sell (right). Prices drift; the % shows the change vs base.
## Ammo trades in lots of 100. Rebuilt deferred (never free a button inside its signal).

var view: SystemView
var _buy: VBoxContainer
var _sell: VBoxContainer
var _wallet: Label
var _queued := false
var _shown_factors := {}
var _note: Label


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(860, 560)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	offset_left = -430
	offset_top = -280
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.09, 1.0)
	bg.border_color = Color(0.85, 0.7, 0.35)
	bg.set_border_width_all(1)
	bg.set_content_margin_all(12)
	add_theme_stylebox_override("panel", bg)
	var v := VBoxContainer.new()
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var title := Label.new()
	title.text = "Market: %s" % GalaxyData.HOME_STATION
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_wallet = Label.new()
	_wallet.modulate = Color(1.0, 0.85, 0.45)
	top.add_child(_wallet)
	var close := Button.new()
	close.text = "Close"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): visible = false)
	top.add_child(close)
	var note := Label.new()
	_note = note
	note.text = "Prices drift up to ±10%%. Selling pays %d%% of the current price. Ammo trades in lots of %d." % [int(Balance.d().sell_rate * 100), Balance.d().ammo_lot]
	note.modulate = Color(0.75, 0.8, 0.9)
	note.add_theme_font_size_override("font_size", 13)
	v.add_child(note)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	v.add_child(cols)
	_buy = _column(cols, "Buy")
	_sell = _column(cols, "Sell")
	view.hangar.changed.connect(refresh)


func _column(parent: Control, t: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var l := Label.new()
	l.text = t
	l.modulate = Color(0.6, 0.8, 1.0)
	box.add_child(l)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	return inner


func toggle() -> void:
	visible = not visible and view.docked
	if visible:
		refresh()


func refresh() -> void:
	if not _queued:
		_queued = true
		_rebuild.call_deferred()


func _process(_delta: float) -> void:
	if visible and not view.docked:
		visible = false
	if visible:
		_wallet.text = "Wallet: %s   " % Fmt.credits(view.profile.wallet)
		if view.profile.market.factors != _shown_factors:
			refresh()  # Prices drifted.


func _rebuild() -> void:
	_queued = false
	var m := view.profile.market
	_shown_factors = m.factors.duplicate()
	var hs := view.profile.standing(Factions.CONCORD)
	var mod := Factions.price_modifier(hs)
	_note.text = "Prices drift up to ±10%%. Selling pays %d%% of the current price. Ammo trades in lots of %d.\nConcord Authority standing %.2f: prices %s." % [
		int(Balance.d().sell_rate * 100), Balance.d().ammo_lot, hs, ("%.1f%% better" % (mod * 100)) if mod > 0 else (("%.1f%% worse" % (-mod * 100)) if mod < 0 else "standard")]
	for c in _buy.get_children() + _sell.get_children():
		c.queue_free()
	var heading := func(box: VBoxContainer, t: String):
		var l := Label.new()
		l.text = t
		l.modulate = Color(0.85, 0.7, 0.35)
		box.add_child(l)
	var last_kind := ""
	for path in Market.CATALOG:
		var kind := _kind(path)
		if kind != last_kind:
			heading.call(_buy, kind)
			last_kind = kind
		var r = load(path)
		var lot := Market.lot(path)
		var price := view.profile.buy_price(path) * lot
		var b := _button("%s%s   %s   %s" % [r.display_name, "  ×%d" % lot if lot > 1 else "", Fmt.credits(price), _change(m.factor(path))],
			(r.describe() if r.has_method("describe") else r.display_name) + "\n\nClick to buy", func(): view.market_buy(path))
		b.disabled = price > view.profile.wallet
		_buy.add_child(b)

	heading.call(_sell, "Ships (not the one you're in)")
	for i in view.profile.ships.size():
		var rec: Dictionary = view.profile.ships[i]
		var ok := i != view.profile.active and Market.sellable(rec.hull)
		var why := "" if ok else ("  (in use)" if i == view.profile.active else "  (free ship)")
		var b := _button("%s   %s%s" % [rec.name, Fmt.credits(view.profile.sell_price(rec.hull)) if Market.sellable(rec.hull) else "-", why],
			"Its fitted modules, drones and cargo go to your hangar.", func(): view.market_sell_ship(i))
		b.disabled = not ok
		_sell.add_child(b)
	heading.call(_sell, "Hangar")
	var any := false
	for path in view.hangar.to_dict():
		var n := view.hangar.count(load(path))
		if n <= 0:
			continue
		any = true
		var r = load(path)
		var can := Market.sellable(path)
		var lot := mini(Market.lot(path), n)
		var b := _button("%s  ×%d   %s%s" % [r.display_name, n, Fmt.credits(view.profile.sell_price(path) * lot) if can else "-",
			("  for %d" % lot if lot > 1 else "") if can else "  (civilian)"], "Click to sell %d" % lot, func(): view.market_sell(path))
		b.disabled = not can
		_sell.add_child(b)
	if not any:
		var l := Label.new()
		l.text = "Your hangar is empty."
		_sell.add_child(l)


func _kind(path: String) -> String:
	var r = load(path)
	if r is ShipHull: return "Ships"
	if r is DroneData: return "Drones"
	if r is ChargeData: return "Ammo"
	return "Modules"


func _change(f: float) -> String:
	var pct := int(round((f - 1.0) * 100.0))
	return "±0%" if pct == 0 else ("+%d%%" % pct if pct > 0 else "%d%%" % pct)


func _button(t: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.pressed.connect(func(): cb.call(); refresh())
	return b
