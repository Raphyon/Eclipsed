extends SceneTree
## Balance probe for the intro arc (not pass/fail). Follows the money through the arc and
## fights each mission in the best fit the player could afford at that point (players buy
## the best they can; early on there's no savings goal).
##   godot --headless --path . -s res://tests/probe_arc.gd [-- runs=5 m=3]
##
## Wallet: new-game wallet + tutorial + 10 free Haven kills (Reyne's call) + each mission's
## reward, bounties and average loot sell value. Enemies come straight from the mission data
## (data/missions/intro_static), so tuning the .tres files is what this measures.
## Pilot: focus the heavy, else the nearest; autocannons head-on, lasers orbit inside optimal; prop when far; pulse reps;
## drones and wingman on the same target. Ammo is infinite (it's cheap).

const DT := 1.0 / 30.0
const M := "res://data/modules/"
const AC := M + "light_autocannon.tres"
const DRONE := "res://data/drones/light_combat_drone.tres"
const RAIDER := "res://data/enemies/raider.tres"
const ARC := "res://data/missions/intro_static/arc.tres"
## Kills between the tutorial and Reyne's call (MissionData.unlock_kills on M1).
const DANGER := {"haven": 0, "ember": 2, "thornwall": 3, "deadreach": 4}

## Fits in rising strength: [name, hull, modules]. "drone_bay" is swapped in on hulls without
## a built-in bay once the player owns one; drones fly if the hull (or that module) has a bay.
const FITS := [
	["Corvette civilian", "corvette", ["civilian_autocannon", "civilian_autocannon", "civilian_afterburner", "civilian_shield_booster", "civilian_armor_repairer"]],
	["Corvette +AC", "corvette", ["light_autocannon", "civilian_autocannon", "civilian_afterburner", "civilian_shield_booster", "civilian_armor_repairer"]],
	["Corvette light", "corvette", ["light_autocannon", "light_autocannon", "light_afterburner", "small_shield_booster", "small_armor_repairer"]],
	["Frigate AC", "patrol_frigate", ["light_autocannon", "light_autocannon", "light_autocannon", "light_afterburner", "small_shield_booster", "small_shield_extender", "small_armor_repairer", "small_armor_plate"]],
	["Frigate laser", "patrol_frigate", ["light_pulse_laser", "light_pulse_laser", "light_pulse_laser", "light_afterburner", "small_shield_booster", "small_shield_extender", "gyrostabilizer", "gyrostabilizer"]],
]

var ships: Array = []
var hostiles: Array = []
var player: Ship
var rng := RandomNumberGenerator.new()
var arg := {}
var runs := 5
var wallet := 0.0
var owned := {}  # path -> count (hulls, modules, drones)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2: arg[kv[0]] = kv[1]
	runs = int(arg.get("runs", "5"))
	var arc: ArcData = load(ARC)
	wallet = Balance.d().new_game_wallet
	# Tutorial (mission 0) + the free kills before Reyne calls.
	var m0: MissionData = arc.missions[0]
	wallet += mission_income(m0)
	var raider: EnemyData = load(RAIDER)
	var call_kills: int = arc.missions[1].unlock_kills
	wallet += call_kills * kill_value(raider, 0)
	print("PROBE  after tutorial + %d Haven kills: wallet %s" % [call_kills, Fmt.credits(wallet)])
	for i in range(1, arc.missions.size()):
		var m: MissionData = arc.missions[i]
		if m.site == null or m.site.groups.is_empty():
			wallet += m.rewards.credits
			continue
		var fit := shop(i >= 3)  # Hired Guns onward: drones + a wingman.
		var free := fit_paths(FITS[0], i >= 3)
		if not arg.has("m") or int(arg.m) == i:
			for f0 in FITS:  # fit=<name>: also fight in that fit (owned gear, free).
				if arg.get("fit", "") == f0[0]: report(i, m, fit_paths(f0, i >= 3), i >= 3)
			report(i, m, fit, i >= 3)
			if fit[0] != free[0]: report(i, m, free, i >= 3)
		wallet += mission_income(m)
		for path in m.rewards.items: owned[path] = int(owned.get(path, 0)) + int(m.rewards.items[path])
		print("PROBE  after M%d: wallet %s" % [i, Fmt.credits(wallet)])
	quit()


func report(i: int, m: MissionData, fit: Array, helpers: bool) -> void:
	var rows := []
	for seed in runs:
		rows.append(run_mission(m, fit, helpers, seed))
	var wins := rows.filter(func(r): return r.won).size()
	var avg_t: float = rows.map(func(r): return r.t).reduce(func(a, b): return a + b) / rows.size()
	var avg_min: float = rows.map(func(r): return r.min_hp).reduce(func(a, b): return a + b) / rows.size()
	print("PROBE  M%d %-22s %-18s won %d/%d   avg %3.0f s   lowest HP avg %3.0f%%" % [i, m.title, fit[0], wins, runs, avg_t, avg_min * 100])


# --- Money ------------------------------------------------------------------------------

## Bounty plus average loot sell value for one kill (2,000 rolls). Mission kills pay the
## mission share; generated-site kills get the site bonus.
func kill_value(data: EnemyData, danger: int, mission := false) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = 1
	var loot := 0.0
	for i in 2000:
		var drops := SystemView.roll_loot(data, danger, r, Balance.d().mission_loot_scale if mission else float(Balance.by_danger(Balance.d().site_loot_scale, danger)))
		for path in drops:
			loot += float(load(path).get("value")) * Balance.d().sell_rate * drops[path]
	var b := SystemView.bounty_for(data, danger)
	b = roundf(b * Balance.d().mission_bounty_scale) if mission else roundf(b * float(Balance.by_danger(Balance.d().site_bounty_scale, danger)))
	return b + loot / 2000.0


func mission_income(m: MissionData) -> float:
	var total := m.rewards.credits
	var danger: int = DANGER.get(m.site.system, 0) if m.site else 0
	if m.site:
		for g in m.site.groups:
			total += g.count * kill_value(g.enemy, danger, true)
	return total


## Buy the strongest fit the wallet (plus what's owned) allows; keeps the purchases.
func shop(drones_ok: bool) -> Array:
	var best: Array = FITS[0]
	var best_buy := {}
	for f0 in FITS:
		var f := fit_paths(f0, drones_ok)
		var mods: Array = f[2]
		var hull := "res://data/hulls/%s.tres" % f[1]
		var h: ShipHull = load(hull)
		var err := Fitting.validate(h, mods.map(func(p): return load(p)))
		if err != "":
			print("PROBE  (skip %s: %s)" % [f[0], err])
			continue
		var need := {}
		var cost := 0.0
		for p in mods + ([hull] if h.value > 0 else []):
			need[p] = int(need.get(p, 0)) + 1
		for p in need:
			var buy: int = maxi(0, need[p] - int(owned.get(p, 0)))
			cost += buy * float(load(p).get("value"))
		if cost <= wallet:
			best = [f[0], f[1], mods]
			best_buy = need
	for p in best_buy:
		var buy: int = maxi(0, best_buy[p] - int(owned.get(p, 0)))
		wallet -= buy * float(load(p).get("value"))
		owned[p] = maxi(int(owned.get(p, 0)), best_buy[p])
	return fit_paths(best, drones_ok)


## Module paths for a FITS entry; hulls without a bay swap the afterburner for an owned drone bay.
func fit_paths(f: Array, drones_ok: bool) -> Array:
	var mods: Array = (f[2] as Array).map(func(n): return n if n.begins_with("res://") else M + n + ".tres")
	var h: ShipHull = load("res://data/hulls/%s.tres" % f[1])
	if drones_ok and h.drone_bay == 0 and owned.has(M + "light_drone_bay.tres") and not mods.has(M + "light_drone_bay.tres"):
		var ab: Array = mods.filter(func(p): return p.contains("afterburner"))
		if not ab.is_empty(): mods[mods.find(ab[0])] = M + "light_drone_bay.tres"
	return [f[0], f[1], mods]


# --- Fight ------------------------------------------------------------------------------

func run_mission(m: MissionData, fit: Array, helpers: bool, seed: int) -> Dictionary:
	for s in ships:
		if is_instance_valid(s): s.free()
	ships.clear(); hostiles.clear()
	rng.seed = seed * 7919 + m.id.hash()
	var hull: ShipHull = load("res://data/hulls/%s.tres" % fit[1])
	player = make(hull, fit[2], Vector2(-6000, 0))
	player.friendly = true
	player.infinite_ammo = true
	var drones: Array = []
	var wing: Ship = null
	if helpers:
		var bay: int = hull.max_active_drones if hull.drone_bay > 0 else (2 if fit[2].has(M + "light_drone_bay.tres") else 0)
		var dd: DroneData = load(DRONE)
		for i in mini(bay, int(owned.get(DRONE, 0))):
			var d := make(dd.hull, [dd.weapon], player.position + Vector2(0, 80 * i))
			companion(d, CompanionAI.Kind.DRONE)
			drones.append(d)
		var gun: EnemyData = load("res://data/wingmen/hired_gun.tres")
		wing = make(gun.hull, gun.fit, player.position + Vector2(-350, -350))
		companion(wing, CompanionAI.Kind.WINGMAN)
	var spawned := {}
	for g in m.site.groups:
		if g.spawn == "on_accept" or g.spawn.begins_with("objective:"):
			spawn_group(g, wing); spawned[g] = true
	var t := 0.0
	var min_hp := 1.0
	var max_hp := player.max_shield() + player.max_armor() + player.max_structure()
	while t < 600.0 and player.alive:
		var alive_h := hostiles.filter(func(h): return is_instance_valid(h) and h.alive)
		var more := false
		for g in m.site.groups:
			if spawned.has(g) or not g.spawn.begins_with("tag_killed:"): continue
			var tag: String = g.spawn.split(":")[1]
			if not alive_h.any(func(h): return h.get_meta("tag") == tag):
				spawn_group(g, wing); spawned[g] = true; more = true
				for h in alive_h:  # Scatter on that tag.
					if h.get_meta("scatter_on") == tag: h.get_child(0).data.orbit_range = 2500.0
		if more: continue
		if alive_h.is_empty(): break
		pilot(alive_h, drones)
		for s in ships.duplicate():
			if not is_instance_valid(s) or not s.alive: continue
			for c in s.get_children():
				if c.has_method("think"): c.think(DT)
			s.step(DT)
		t += DT
		if player.alive:
			min_hp = minf(min_hp, (player.shield + player.armor + player.structure) / max_hp)
	var won := player.alive and spawned.size() == m.site.groups.size() and hostiles.all(func(h): return not is_instance_valid(h) or not h.alive)
	return {"won": won, "t": t, "min_hp": min_hp if player.alive else 0.0}


func spawn_group(g: GroupSpec, wing: Ship) -> void:
	var data: EnemyData = g.enemy
	for i in g.count:
		var e := make(data.hull, data.fit, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(800, 2000))
		if g.strength != 1.0:
			var h: ShipHull = e.hull.duplicate()
			h.shield_hp *= g.strength; h.armor_hp *= g.strength; h.structure_hp *= g.strength
			e.hull = h
			e.set_layout(e.layout)
			e.damage_scale = g.strength
		e.hostile = true
		e.faction = data.faction
		e.set_meta("tag", g.tag)
		e.set_meta("scatter_on", g.scatter_on)
		var ai := EnemyAI.new()
		var d2: EnemyData = data.duplicate()
		if g.orbit_range > 0.0: d2.orbit_range = g.orbit_range
		ai.data = d2
		ai.get_player = func(): return player
		ai.rng.seed = rng.randi()
		e.add_child(ai)
		e.attacked.connect(ai._on_attacked)
		ai.engage(wing if g.target == "wingman" and wing else player)
		hostiles.append(e)


func weapon_range() -> float:
	var r := 99999.0
	for m in player.modules:
		if m.is_weapon(): r = minf(r, m.data.optimal + m.data.falloff * 0.3)
	return r


func pilot(alive_h: Array, drones: Array) -> void:
	if not player.alive: return
	alive_h.sort_custom(func(a, b): return player.surface_distance_to(a) < player.surface_distance_to(b))
	var tgt: Ship = alive_h[0]
	for h in alive_h:
		if h.hull.display_name == "Tithe Heavy": tgt = h  # Focus fire the heavy first.
	var orbit := clampf(weapon_range() * 0.8, 600.0, 2500.0)
	if weapon_range() < 1500.0:  # v2 range choice: autocannons fight head-on, lasers orbit.
		if player.order != Ship.Order.APPROACH or player.order_target != tgt: player.cmd_approach(tgt)
	elif player.order != Ship.Order.ORBIT or player.order_target != tgt:
		player.cmd_orbit(tgt, orbit)
	if not player.is_locked(tgt) and not player.is_locking(tgt):
		for l in Array(player.locked): if l != tgt and player.locked.size() >= player.hull.max_locked_targets: player.unlock(l)
		player.lock(tgt)
	if player.is_locked(tgt):
		player.set_active_target(tgt)
		for m in player.modules:
			if m.is_weapon() and (not m.active or m.target != tgt):
				m.deactivate(); m.activate()
		for d in drones:
			if is_instance_valid(d) and d.alive:
				var ai: CompanionAI = d.get_child(0)
				if ai.target != tgt: ai.attack(tgt)
	for m in player.modules:
		if m.data is ShieldBoosterData and not m.active and player.shield < player.max_shield() * 0.6: m.activate()
		if m.data is ArmorRepairerData and not m.active and player.armor < player.max_armor() * 0.8: m.activate()
		if m.data is PropulsionData:
			var far := player.surface_distance_to(tgt) > orbit + 1500.0
			if far and not m.active: m.activate()
			elif not far and m.active and not m.stopping: m.toggle()


func make(hull: ShipHull, fit: Array, pos: Vector2) -> Ship:
	var s := Ship.new()
	s.hull = hull
	var f: Array[ModuleData] = []
	for p in fit: f.append(load(p) if p is String else p)
	s.fit = f
	s.position = pos
	s.rng.seed = rng.randi()
	ships.append(s)
	return s


func companion(s: Ship, kind: CompanionAI.Kind) -> void:
	var ai := CompanionAI.new()
	ai.kind = kind
	ai.owner_ship = player
	s.add_child(ai)
	s.friendly = true
