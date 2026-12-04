class_name StationWindow
extends PanelContainer
## Station screen while docked: undock, ship hangar (board), free corvette, wingmen,
## fitting, new game. Rebuilt deferred (never free a button inside its own signal).

var view: SystemView
var _box: VBoxContainer
var _queued := false
var _confirm_new := false
var _confirm_decline := ""  # System whose Decline/Abandon is armed.


func _ready() -> void:
	custom_minimum_size = Vector2(520, 0)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.5
	anchor_bottom = 0.5
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.07, 0.1, 0.97)
	bg.border_color = Color(0.3, 0.45, 0.6)
	bg.set_border_width_all(1)
	bg.set_content_margin_all(14)
	add_theme_stylebox_override("panel", bg)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	view.hangar.changed.connect(refresh)
	view.missions.changed.connect(refresh)
	visible = false  # _process shows it (and builds it) when docked.


func refresh() -> void:
	if not _queued:
		_queued = true
		_rebuild.call_deferred()


func _process(_delta: float) -> void:
	var want := view.docked
	if visible != want:
		visible = want
		_confirm_new = false
		refresh()


func _rebuild() -> void:
	_queued = false
	for c in _box.get_children():
		c.queue_free()
	var p := view.profile
	_label(GalaxyData.HOME_STATION, 20)
	_label(BuildInfo.label(), 11, Color(1, 1, 1, 0.4))
	_label("Wallet: %s" % Fmt.credits(p.wallet), 14, Color(1.0, 0.85, 0.45))
	# Undock: big and first, so it can't be missed.
	var undock := _button("UNDOCK", func(): view.undock())
	undock.disabled = not view.has_ship()
	undock.custom_minimum_size = Vector2(260, 52)
	undock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	undock.add_theme_font_size_override("font_size", 22)
	undock.tooltip_text = "Leave the station" if view.has_ship() else "No ship: board one or get a free corvette"
	_box.add_child(undock)

	_heading("Your ship")
	if view.has_ship():
		var h := view.player.hull
		_label("%s   (%d modules, cargo %.0f / %.0f m3)" % [h.display_name, view.player.fit.size(), view.player.cargo_volume(), h.cargo_capacity])
		var ins := "Insured: a loss pays %s (half the hull value; modules aren't covered)." % Fmt.credits(PlayerProfile.insurance_payout(h)) \
			if h.value > 0 else "Free ship: worth nothing, not insurable."
		_label(ins, 13, Color(0.75, 0.8, 0.9))
	else:
		_label("None. Board a ship below or get a free corvette.", 14, Color(1.0, 0.7, 0.4))

	var row := HBoxContainer.new()
	_box.add_child(row)
	row.add_child(_button("Fitting (Alt+F)", func(): view.hud.fitting.toggle()))
	var mk := _button("Market", func(): view.hud.market.toggle())
	row.add_child(mk)
	var fb := _button("Feedback (F9)", func(): view.hud.feedback.open())
	fb.tooltip_text = "Playtest: write a note; a screenshot and the game state are saved with it.\nPack the report from there when you're done."
	row.add_child(fb)

	_reyne()

	_heading("Ship hangar  (click to board)")
	for i in p.ships.size():
		var r: Dictionary = p.ships[i]
		var b := _button(("► " if i == p.active else "") + r.name, func(): view.board(i); refresh())
		b.disabled = i == p.active
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_box.add_child(b)
	var free := _button("Get a free corvette (civilian fit)", func(): view.get_free_corvette(); refresh())
	free.disabled = p.has_free_corvette()
	free.tooltip_text = "Always available if you don't already have one."
	_box.add_child(free)

	_heading("Wingmen")
	var wn := view.wingmen.filter(func(x): return is_instance_valid(x) and x.alive).size()
	var hs := p.standing(Factions.CONCORD)
	var hire := _button("Hire wingman  (%d / %d)   %s" % [wn, Balance.d().max_wingmen, Fmt.credits(view.wingman_fee())], func(): view.hire_wingman(); refresh())
	hire.disabled = wn >= Balance.d().max_wingmen or hs < Balance.d().min_hire_standing or p.wallet < view.wingman_fee()
	hire.tooltip_text = "A Hired Gun: flies arrowhead with you and attacks whatever you target.\nWon't sign on while your Concord Authority standing is below %.1f (negative); better standing = lower fee." % Balance.d().min_hire_standing
	_box.add_child(hire)

	_heading("Standings")
	for f in Factions.ORDER:
		var v := p.standing(f)
		var col := Color(0.5, 1.0, 0.6) if v > 0.05 else (Color(1.0, 0.45, 0.4) if v < -0.05 else Color(0.85, 0.85, 0.9))
		_label("%s   %+.2f" % [Factions.name_of(f), v], 14, col)
	_pursuit_line(p)
	var mod := Factions.price_modifier(hs)
	_label("Concord Authority: market %s, wingman fee %s%s" % [
		("%.1f%% better" % (mod * 100)) if mod > 0 else (("%.1f%% worse" % (-mod * 100)) if mod < 0 else "standard"),
		Fmt.credits(view.wingman_fee()), "   WINGMEN REFUSE (negative standing)" if hs < Balance.d().min_hire_standing else ""], 12, Color(0.75, 0.8, 0.9))

	_box.add_child(HSeparator.new())
	var ng := _button("Click again to wipe your save" if _confirm_new else "New game (deletes save)", func():
		if _confirm_new:
			_confirm_new = false
			view.new_game()
		else:
			_confirm_new = true
		refresh())
	ng.modulate = Color(1, 0.6, 0.55) if _confirm_new else Color(1, 1, 1, 0.6)
	_box.add_child(ng)


## Lt. Tomas Reyne (Concord), the intro arc's giver.
func _reyne() -> void:
	var r := view.missions
	var arc_st: Dictionary = r.story().arc
	var met: bool = arc_st.index > 1 or arc_st.state in ["called", "active", "offered", "done"]
	if r.is_tutorial() or not met:
		_heading("Ship Computer")
		if r.is_tutorial():
			_label("Active: %s" % r.mission().title, 14, Color("#C9A24A"))
			_label("▸ " + r.objective_text(), 13, Color(0.85, 0.85, 0.9))
		else:
			_label("Free flight. Haven's combat sites pay bounties on Red Tithe kills.", 13, Color(0.75, 0.8, 0.9))
		_tips_box(r)
		return
	_heading("Lt. Tomas Reyne  ·  Concord Authority")
	if r.job_mode():
		_jobs(r)
		_tips_box(r)
		return
	var offer := r.offer()
	if offer:
		_label("Mission %d: %s" % [r.st().index, offer.title], 14, Color("#C9A24A"))
		var row := HBoxContainer.new()
		_box.add_child(row)
		row.add_child(_button("Briefing", func():
			for l in r.briefing_lines(): view.hud.comms.say(l)))
		row.add_child(_button("Accept", func(): r.accept(); refresh()))
	elif r.is_active() or not r.story().recovery.is_empty():
		_label("Active: %s" % r.mission().title, 14, Color("#C9A24A"))
		_label("▸ " + r.objective_text(), 13, Color(0.85, 0.85, 0.9))
	elif r.st().state == "done":
		_label("\"Nothing more right now. Keep your ship fitted.\"", 13, Color(0.75, 0.8, 0.9))
	_tips_box(r)


## After the arc: one bounty offer per system you've visited, one active job at a time
## (step 11). Declining or abandoning costs Concord standing and that system goes quiet a while.
func _jobs(r: MissionRunner) -> void:
	var b := Balance.d()
	var penalty := "%s %+.2f, none there for %d min" % [Factions.name_of(Factions.CONCORD), b.job_decline_standing, int(b.job_decline_cooldown / 60.0)]
	var active := r.active_job()
	if not active.is_empty():
		_label("Active: %s" % r.mission().title, 14, Color("#C9A24A"))
		_label("▸ " + r.objective_text(), 13, Color(0.85, 0.85, 0.9))
		_box.add_child(_decline_button(r, active.system, "Abandon job", penalty))
	for j in r.job_offers():
		var row := HBoxContainer.new()
		_box.add_child(row)
		var info := Label.new()
		info.text = "%s (danger %d)  ·  %s  ·  %d waves + captain  ·  %s" % [
			GalaxyData.SYSTEMS[j.system].name, int(j.danger), j.boss, Array(j.waves).size(), Fmt.credits(float(j.reward))]
		info.add_theme_font_size_override("font_size", 13)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var m := JobGen.make(j)
		row.add_child(_button("Briefing", func():
			for l in m.lines("briefing"): view.hud.comms.say(l)))
		var acc := _button("Accept", func(): _confirm_decline = ""; r.accept_job(j.system); refresh())
		acc.disabled = not active.is_empty()
		acc.tooltip_text = "Finish or abandon your active job first" if acc.disabled else ""
		row.add_child(acc)
		row.add_child(_decline_button(r, j.system, "Decline", penalty))
	for sys in r.story().job_cooldowns:
		_label("%s: \"Nothing there right now. Come back in %d min.\"" % [GalaxyData.SYSTEMS[sys].name, ceili(r.job_cooldown(sys) / 60.0)], 12, Color(0.75, 0.8, 0.9))
	if active.is_empty() and r.job_offers().is_empty() and r.story().job_cooldowns.is_empty():
		_label("\"Nothing more right now. Keep your ship fitted.\"", 13, Color(0.75, 0.8, 0.9))
	if r.jobs_done() > 0:
		_label("Jobs done: %d" % r.jobs_done(), 12, Color(0.7, 0.75, 0.85))


## Pursuit (step 12): who hunts you, where, and how to make it stop.
func _pursuit_line(p: PlayerProfile) -> void:
	var b := Balance.d()
	var f: String = b.pursuit_faction
	var s := p.standing(f)
	var band := Pursuit.band_for(s)
	var first: float = float(b.pursuit_bands[0].at)
	var decay := "recovers %.2f per hour in space once you stop killing them" % float(b.standing_decay.get(f, 0.0))
	if not band.is_empty():
		_label("%s hunts you: %s in danger %d+ systems. Standing %s." % [Factions.name_of(f), String(band.name).to_lower(), b.pursuit_min_danger, decay], 12, Color(1.0, 0.55, 0.4))
	elif s <= first + 0.5:
		_label("%s: at %.0f they start hunting you outside Haven." % [Factions.name_of(f), first], 12, Color(1.0, 0.75, 0.5))


## Two clicks: the first shows what it costs.
func _decline_button(r: MissionRunner, sys: String, t: String, penalty: String) -> Button:
	var armed := _confirm_decline == sys
	var b := _button("Confirm (%s)" % penalty if armed else t, func():
		if armed:
			_confirm_decline = ""
			r.decline_job(sys)
		else:
			_confirm_decline = sys
		refresh.call_deferred())
	b.modulate = Color(1, 0.6, 0.55) if armed else Color(1, 1, 1, 0.75)
	return b


func _tips_box(r: MissionRunner) -> void:
	var tips := CheckBox.new()
	tips.text = "Tutorial tips"
	tips.button_pressed = r.story().tutorials_on
	tips.focus_mode = Control.FOCUS_NONE
	tips.toggled.connect(func(on): r.set_tutorials(on))
	_box.add_child(tips)


func _label(t: String, size := 14, col := Color.WHITE) -> void:
	var l := Label.new()
	l.text = t
	l.modulate = col
	l.add_theme_font_size_override("font_size", size)
	_box.add_child(l)


func _heading(t: String) -> void:
	_label(t, 14, Color(0.6, 0.8, 1.0))


func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b
