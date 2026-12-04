extends SceneTree
## Combat measurement (decision log F): a lazy bot and an optimal bot clear one generated
## raider site per danger level in each representative fit. Not pass/fail: prints a table
## and writes docs/sheets/measured-combat.tsv to paste into the Balance Sheet's Combat tab.
##   godot --headless --path . -s res://tests/sim_combat.gd
## Site waves, bounties and loot come from data/balance.tres, so the numbers follow it.
##
## Lazy bot: shoots the nearest hostile, approaches it, all reps on and left on, no prop.
## Optimal bot: finishes the weakest hostile first, picks its range (autocannons head-on, lasers
## orbit at 80% of optimal) with prop when far,
## pulses reps by threshold, pre-locks the next target, drones on its target.

const DT := 1.0 / 30.0
const SEEDS := 6
var MAX_T := 600.0  # Jobs raise it (long fights).
## Per-site overhead for ISK/hour: warp in, loot, warp to the next site (seconds).
const OVERHEAD := 120.0
const OUT := "res://docs/sheets/measured-combat.tsv"
const M := "res://data/modules/"
const DRONE := "res://data/drones/light_combat_drone.tres"

## name -> [hull, modules]. Fits are what a player can field at that hull's tier.
const FITS := {
	"Corvette civilian": ["corvette", ["civilian_autocannon", "civilian_autocannon", "civilian_afterburner", "civilian_shield_booster", "civilian_armor_repairer"]],
	"Corvette +M1 cannon": ["corvette", ["light_autocannon", "civilian_autocannon", "civilian_afterburner", "civilian_shield_booster", "civilian_armor_repairer", "small_armor_plate"]],
	"Patrol Frigate": ["patrol_frigate", ["light_autocannon", "light_autocannon", "light_autocannon", "light_afterburner", "light_drone_bay", "small_shield_booster", "small_armor_repairer", "small_armor_plate"]],
	"Striker": ["striker", ["light_pulse_laser", "light_pulse_laser", "light_pulse_laser", "light_pulse_laser", "light_afterburner", "small_shield_booster", "small_armor_repairer", "small_armor_plate", "small_armor_plate"]],
	"Warden": ["warden", ["light_pulse_laser", "light_pulse_laser", "light_pulse_laser", "light_pulse_laser", "light_afterburner", "light_drone_bay", "small_shield_booster", "small_armor_repairer", "small_armor_plate", "gyrostabilizer"]],
}
const DANGERS := [0, 2, 3, 4]
## Optimal bot: weapons with optimal below this (m) fight head-on; longer ones orbit.
const CLOSE_RANGE := 1500.0
## Optional filters after "--": fit=<substring> danger=<n> seeds=<n> (quick tuning runs; no TSV written).
var only_fit := ""
## Ablation: off=weakest,orbit,reps,prop,prelock turns optimal-bot habits off (diagnosis).
var opt_off: PackedStringArray = []
## Tuning overrides: plan=R+H;R+H;... (site waves: raiders+heavies per wave), str=<x> (strength),
## link=<share>,<range> and leech=<x> (crew traits).
var plan_override := ""
var str_override := 0.0
## Crew traits for the current run (balance crew_traits by danger): link, link_range, leech, strength.
var traits := {}
var arg_traits := {}
var _link_group: Array = []
var only_danger := -1
var seeds := SEEDS

var ships: Array = []
var hostiles: Array = []
var player: Ship
var rng := RandomNumberGenerator.new()
var dealt := 0.0
var taken := 0.0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fit="): only_fit = a.substr(4)
		if a.begins_with("off="): opt_off = a.substr(4).split(",")
		if a.begins_with("plan="): plan_override = a.substr(5)
		if a.begins_with("link="):
			var lp := a.substr(5).split(",")
			arg_traits["link"] = float(lp[0]); arg_traits["link_range"] = float(lp[1])
		if a.begins_with("leech="): arg_traits["leech"] = float(a.substr(6))
		if a.begins_with("str="): str_override = float(a.substr(4))
		if a.begins_with("danger="): only_danger = int(a.substr(7))
		if a.begins_with("seeds="): seeds = int(a.substr(6))
	if "jobs" in OS.get_cmdline_user_args():
		sim_jobs()
		quit()
		return
	var raider: EnemyData = load(RAIDER)
	var cols := ["fit", "hull_value", "bot", "danger", "waves", "win_rate", "clear_s", "low_hp_pct",
		"paper_dps", "applied_dps", "incoming_dps", "ehp", "raider_ehp", "raider_ttk_s",
		"isk_per_clear", "isk_per_hour"]
	var lines := ["\t".join(cols)]
	print(" | ".join(cols))
	for fit_name in FITS:
		if only_fit != "" and not fit_name.contains(only_fit): continue
		var spec: Array = FITS[fit_name]
		var hull: ShipHull = load("res://data/hulls/%s.tres" % spec[0])
		var mods: Array = spec[1].map(func(n): return load(M + n + ".tres"))
		var err := Fitting.validate(hull, mods)
		if err != "":
			print("BAD FIT %s: %s" % [fit_name, err])
			continue
		for danger in DANGERS:
			if only_danger >= 0 and danger != only_danger: continue
			var isk := site_isk(danger)
			var strength := float(Balance.by_danger(Balance.d().enemy_strength, danger))
			for bot in ["lazy", "optimal"]:
				var rows := []
				for seed in seeds:
					rows.append(run_plan(hull, mods, site_plan(danger), bot == "optimal", seed * 7919 + danger, site_traits(danger)))
				var wins := rows.filter(func(r): return r.won)
				var won_n := wins.size()
				var clear := avg(wins, "t") if won_n > 0 else -1.0
				var row := [fit_name, hull.value, bot, danger, site_label(danger),
					"%.2f" % (float(won_n) / seeds), "%.0f" % clear, "%.0f" % (avg(rows, "min_hp") * 100.0),
					"%.1f" % paper_dps(hull, mods), "%.1f" % avg(rows, "dps"), "%.1f" % avg(rows, "in_dps"),
					"%.0f" % ehp(hull, mods), "%.0f" % (ehp(raider.hull, raider.fit) * strength),
					"%.1f" % (ehp(raider.hull, raider.fit) * strength / maxf(avg(rows, "dps"), 0.1)),
					"%.0f" % isk,
					"%.0f" % (isk * 3600.0 / (clear + OVERHEAD) * float(won_n) / seeds if won_n > 0 else 0.0)]
				var strs := row.map(func(x): return str(x))
				lines.append("\t".join(strs))
				print(" | ".join(strs))
	if only_fit == "" and only_danger < 0 and seeds == SEEDS:
		var f := FileAccess.open(OUT, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
		print("wrote ", OUT)
	quit()


const RAIDER := "res://data/enemies/raider.tres"
const HEAVY := "res://data/enemies/tithe_heavy.tres"


## A generated site as the game builds it: raiders + heavies per wave, scaled by danger.
## Deadreach-style crew traits for generated sites at `danger` (+ command-line overrides).
func site_traits(danger: int) -> Dictionary:
	var t: Dictionary = Balance.d().crew_traits.get(danger, {}).duplicate()
	t.merge(arg_traits, true)
	return t


func site_plan(danger: int) -> Array:
	var b := Balance.d()
	var waves: Array = Balance.by_danger(b.site_waves, danger)
	var hv: Array = Balance.by_danger(b.site_heavies, danger)
	var st := float(site_traits(danger).get("strength", Balance.by_danger(b.enemy_strength, danger)))
	var plan := []
	if str_override > 0.0: st = str_override
	if plan_override != "":
		for w in plan_override.split(";"):
			var rh := w.split("+")
			var g := []
			for n in int(rh[0]): g.append([load(RAIDER), st])
			for n in int(rh[1]): g.append([load(HEAVY), st])
			plan.append(g)
		return plan
	for i in waves.size():
		var g := []
		for n in int(waves[i]): g.append([load(RAIDER), st])
		for n in (int(hv[i]) if i < hv.size() else 0): g.append([load(HEAVY), st])
		plan.append(g)
	return plan


func site_label(danger: int) -> String:
	return " ".join(site_plan(danger).map(func(g): return "%d%s" % [g.filter(func(x): return x[0].resource_path == RAIDER).size(),
		("+%dH" % g.filter(func(x): return x[0].resource_path == HEAVY).size()) if g.any(func(x): return x[0].resource_path == HEAVY) else ""]))


## Bounties (+ site bonus) plus average loot for one full clear of site_plan(danger).
func site_isk(danger: int) -> float:
	var total := 0.0
	for g in site_plan(danger):
		for x in g:
			total += kill_isk(x[0], danger, float(Balance.by_danger(Balance.d().site_bounty_scale, danger)), float(Balance.by_danger(Balance.d().site_loot_scale, danger)))
	return total


## Average credits for one kill: bounty × scale plus loot at chance × loot_scale.
func kill_isk(data: EnemyData, danger: int, bounty_scale: float, loot_scale: float) -> float:
	var key := "%s|%d|%f|%f" % [data.resource_path, danger, bounty_scale, loot_scale]
	if _isk_cache.has(key): return _isk_cache[key]
	var r := RandomNumberGenerator.new()
	r.seed = 1
	var loot := 0.0
	for i in 1000:
		var drops := SystemView.roll_loot(data, danger, r, loot_scale)
		for path in drops:
			loot += float(load(path).get("value")) * Balance.d().sell_rate * drops[path]
	var v := roundf(SystemView.bounty_for(data, danger) * bounty_scale) + loot / 1000.0
	_isk_cache[key] = v
	return v

var _isk_cache := {}


func avg(rows: Array, key: String) -> float:
	if rows.is_empty(): return 0.0
	return rows.map(func(r): return float(r[key])).reduce(func(a, b): return a + b) / rows.size()


func paper_dps(hull: ShipHull, mods: Array) -> float:
	var d := 0.0
	var mul := 1.0
	for m in mods:
		if m is WeaponData: d += m.damage / m.cycle_time
		elif m.get("damage_multiplier") != null and float(m.get("damage_multiplier")) > 0.0: mul *= float(m.get("damage_multiplier"))
	d *= mul
	if hull.max_active_drones > 0 and mods.any(func(m): return m.resource_path.ends_with("light_drone_bay.tres")):
		var dd: DroneData = load(DRONE)
		d += hull.max_active_drones * dd.weapon.damage / dd.weapon.cycle_time
	return d


## Raw HP over (1 - resist) per layer, with fitted passive modules.
func ehp(hull: ShipHull, mods: Array) -> float:
	var s := Ship.new()
	s.hull = hull
	var f: Array[ModuleData] = []
	for m in mods: f.append(m)
	s.fit = f
	var e := s.max_shield() / (1.0 - hull.resist("shield", "kinetic")) + s.max_armor() / (1.0 - hull.resist("armor", "kinetic")) + s.max_structure() / (1.0 - hull.structure_resist)
	s.free()
	return e


func run_site(hull: ShipHull, mods: Array, data: EnemyData, waves: Array, optimal: bool, seed: int) -> Dictionary:
	var plan := []
	for w in waves:
		var g := []
		for i in w: g.append([data, 1.0])
		plan.append(g)
	return run_plan(hull, mods, plan, optimal, seed)


## plan: waves, each a list of [EnemyData, strength] (strength scales HP and damage like GroupSpec).
func run_plan(hull: ShipHull, mods: Array, plan: Array, optimal: bool, seed: int, crew := {}) -> Dictionary:
	traits = crew
	var waves := plan
	for s in ships:
		if is_instance_valid(s): s.free()
	ships.clear(); hostiles.clear()
	_link_group = []
	dealt = 0.0; taken = 0.0
	rng.seed = seed
	player = make(hull, mods, Vector2(-3000, 0))
	player.friendly = true
	player.infinite_ammo = true
	player.weapon_fired.connect(_on_dealt)
	player.attacked.connect(func(_by): pass)
	var drones: Array = []
	if mods.any(func(m): return m.resource_path.ends_with("light_drone_bay.tres")):
		var dd: DroneData = load(DRONE)
		for i in hull.max_active_drones:
			var d := make(dd.hull, [dd.weapon], player.position + Vector2(0, 80 * i))
			var ai := CompanionAI.new()
			ai.kind = CompanionAI.Kind.DRONE
			ai.owner_ship = player
			d.add_child(ai)
			d.friendly = true
			d.damage_scale = 1.0 + hull.bonus("drone_damage")
			d.weapon_fired.connect(_on_dealt)
			drones.append(d)
	var max_hp := player.max_shield() + player.max_armor() + player.max_structure()
	var wave := 0
	spawn_wave(waves[0])
	var t := 0.0
	var gap := 0.0
	var min_hp := 1.0
	var fight_t := 0.0
	while t < MAX_T and player.alive:
		var alive_h := hostiles.filter(func(h): return is_instance_valid(h) and h.alive)
		if alive_h.is_empty():
			if wave + 1 >= waves.size(): break
			gap += DT  # CombatSite.wave_delay between waves.
			if gap >= 4.0:
				gap = 0.0
				wave += 1
				spawn_wave(waves[wave])
		else:
			fight_t += DT
			if optimal: pilot_optimal(alive_h, drones)
			else: pilot_lazy(alive_h, drones)
		var hp0 := player.shield + player.armor + player.structure
		for s in ships.duplicate():
			if not is_instance_valid(s) or not s.alive: continue
			for c in s.get_children():
				if c.has_method("think"): c.think(DT)
			s.step(DT)
		if player.alive:
			taken += maxf(0.0, hp0 - (player.shield + player.armor + player.structure))
			min_hp = minf(min_hp, (player.shield + player.armor + player.structure) / max_hp)
		t += DT
	var won := player.alive and hostiles.all(func(h): return not is_instance_valid(h) or not h.alive) and wave + 1 >= waves.size()
	return {"won": won, "t": t, "min_hp": min_hp if player.alive else 0.0,
		"dps": dealt / maxf(fight_t, 1.0), "in_dps": taken / maxf(fight_t, 1.0)}


func _on_dealt(_shooter: Ship, target: Ship, hit: bool, damage: float) -> void:
	if hit and is_instance_valid(target) and target.hostile:
		dealt += damage


func spawn_wave(group: Array) -> void:
	var count := group.size()
	for i in count:
		var data: EnemyData = group[i][0]
		var strength: float = group[i][1]
		var hull: ShipHull = data.hull
		if strength != 1.0:
			hull = hull.duplicate()
			hull.shield_hp *= strength
			hull.armor_hp *= strength
			hull.structure_hp *= strength
		var a := TAU * (float(i) / count) + rng.randf_range(-0.3, 0.3)
		var e := make(hull, data.fit, Vector2.from_angle(a) * 2000.0 * rng.randf_range(0.6, 1.0))
		e.damage_scale = strength
		e.cap_leech = float(traits.get("leech", 0.0))
		if float(traits.get("link", 0.0)) > 0.0:
			e.link_group = _link_group; e.link_share = float(traits.link); e.link_range = float(traits.link_range)
			_link_group.append(e)
		e.hostile = true
		e.faction = data.faction
		var ai := EnemyAI.new()
		ai.data = data
		ai.get_player = func(): return player
		ai.rng.seed = rng.randi()
		e.add_child(ai)
		e.attacked.connect(ai._on_attacked)
		ai.engage(player)
		hostiles.append(e)


func weapon_range() -> float:
	var r := 99999.0
	for m in player.modules:
		if m.is_weapon(): r = minf(r, m.data.optimal)
	return r


func shoot(tgt: Ship, drones: Array) -> void:
	if not player.is_locked(tgt) and not player.is_locking(tgt):
		for l in Array(player.locked):
			if player.locked.size() >= player.hull.max_locked_targets: player.unlock(l)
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


func pilot_lazy(alive_h: Array, drones: Array) -> void:
	alive_h.sort_custom(func(a, b): return player.surface_distance_to(a) < player.surface_distance_to(b))
	var tgt: Ship = alive_h[0]
	if player.order != Ship.Order.APPROACH or player.order_target != tgt:
		player.cmd_approach(tgt)
	shoot(tgt, drones)
	for m in player.modules:
		if (m.data is ShieldBoosterData or m.data is ArmorRepairerData) and not m.active: m.activate()


func pilot_optimal(alive_h: Array, drones: Array) -> void:
	var tgt: Ship = alive_h[0]
	if "weakest" in opt_off:
		alive_h.sort_custom(func(a, b): return player.surface_distance_to(a) < player.surface_distance_to(b))
		tgt = alive_h[0]
	else:
		for h in alive_h:  # Finish the weakest first: fewer guns shooting back sooner.
			if h.shield + h.armor + h.structure < tgt.shield + tgt.armor + tgt.structure: tgt = h
	var orbit := clampf(weapon_range() * 0.8, 500.0, 5000.0)
	# Range choice (v2): short-range guns (autocannons) close in head-on (low transversal); long-range
	# guns (lasers) orbit at 80% of optimal. off=orbit makes the opposite (wrong) choice.
	var close := weapon_range() < CLOSE_RANGE
	if "orbit" in opt_off: close = not close
	if close:
		if player.order != Ship.Order.APPROACH or player.order_target != tgt: player.cmd_approach(tgt)
	elif player.order != Ship.Order.ORBIT or player.order_target != tgt:
		player.cmd_orbit(tgt, orbit)
	shoot(tgt, drones)
	if not "prelock" in opt_off:
		for h in alive_h:  # Pre-lock the next one.
			if h != tgt and player.locked.size() + player.locking.size() < player.hull.max_locked_targets and not player.is_locked(h) and not player.is_locking(h):
				player.lock(h)
				break
	for m in player.modules:
		if "reps" in opt_off:
			if (m.data is ShieldBoosterData or m.data is ArmorRepairerData) and not m.active: m.activate()
		else:
			if m.data is ShieldBoosterData and not m.active and player.shield < player.max_shield() * 0.7: m.activate()
			if m.data is ArmorRepairerData and not m.active and player.armor < player.max_armor() * 0.85: m.activate()
		if m.data is PropulsionData and not "prop" in opt_off:
			var far := player.surface_distance_to(tgt) > orbit + 1500.0
			if far and not m.active: m.activate()
			elif not far and m.active and not m.stopping: m.toggle()


func make(hull: ShipHull, fit: Array, pos: Vector2) -> Ship:
	var s := Ship.new()
	s.hull = hull
	var f: Array[ModuleData] = []
	for m in fit: f.append(m)
	s.fit = f
	s.position = pos
	s.rng.seed = rng.randi()
	ships.append(s)
	return s


# --- Reyne's jobs (step 11) -----------------------------------------------------------------
## godot --headless --path . -s res://tests/sim_combat.gd -- jobs [seeds=N] [danger=D]
## Each danger is tested with the hull meant for it (JOB_FITS) for 2, 3 and 4 escort waves.
## Reports win rate, time, net credits/hour vs that hull's generated sites in the same system,
## and fits "per wave + captain bonus" pay to JOB_PREMIUM over sites. Writes measured-jobs.tsv.
const JOB_PREMIUM := 1.25
const JOBS_OUT := "res://docs/sheets/measured-jobs.tsv"
## Hand-in overhead (s): warp to the site, back, dock; plus 90 s per gate each way from Haven.
const JOB_OVERHEAD := 150.0
const JUMPS := {"haven": 0, "ember": 1, "thornwall": 2, "deadreach": 2}
const JOB_FITS := {0: "Corvette +M1 cannon", 2: "Patrol Frigate", 3: "Striker", 4: "Warden"}
## Loss on a death: half the hull (insurance pays the rest) and half the fitted modules.
func death_loss(hull: ShipHull, mods: Array) -> float:
	return 0.5 * hull.value + 0.5 * mods.reduce(func(a, m): return a + float(m.value), 0.0)


func sim_jobs() -> void:
	MAX_T = 1500.0
	var b := Balance.d()
	var raider: EnemyData = load(RAIDER)
	var heavy: EnemyData = load(HEAVY)
	var cols := ["danger", "fit", "bot", "waves", "win_rate", "clear_s", "low_hp_pct", "site_net_h", "kill_isk", "reward", "job_net_h", "vs_sites", "reward_for_premium"]
	var lines := ["\t".join(cols)]
	print(" | ".join(cols))
	for danger in JOB_FITS:
		if only_danger >= 0 and danger != only_danger: continue
		var fit_name: String = JOB_FITS[danger]
		var spec: Array = FITS[fit_name]
		var hull: ShipHull = load("res://data/hulls/%s.tres" % spec[0])
		var mods: Array = spec[1].map(func(n): return load(M + n + ".tres"))
		var loss := death_loss(hull, mods)
		var sys: String = GalaxyData.SYSTEMS.keys().filter(func(k): return int(GalaxyData.SYSTEMS[k].danger) == danger)[0]
		var crew := float(Balance.by_danger(b.enemy_strength, danger))
		var s_isk := site_isk(danger)
		var wants := {}
		for bot in ["lazy", "optimal"]:
			var opt: bool = bot == "optimal"
			var srows := []
			for seed in seeds: srows.append(run_plan(hull, mods, site_plan(danger), opt, seed * 7919 + danger, site_traits(danger)))
			var swr := float(srows.filter(func(r): return r.won).size()) / seeds
			var st: float = avg(srows, "t") + OVERHEAD
			var site_h: float = (s_isk * swr - (1.0 - swr) * loss) * 3600.0 / st
			for n in [2, 3, 4]:
				var rows := []
				var kisk := 0.0
				for seed in seeds:
					rng.seed = seed * 104729 + danger * 31 + n
					var size: Array = Balance.by_danger(b.job_wave_size, danger)
					var plan := []
					var raiders := 0
					for w in n:
						var c := rng.randi_range(int(size[0]), int(size[1]))
						raiders += c
						var g := []
						for i in c: g.append([raider, crew])
						plan.append(g)
					var last := [[heavy, float(Balance.by_danger(b.job_boss_strength, danger))]]
					var esc := int(Balance.by_danger(b.job_boss_escorts, danger))
					raiders += esc
					for i in esc: last.append([raider, crew])
					plan.append(last)
					kisk += raiders * job_kill_isk(raider, danger) + job_kill_isk(heavy, danger)
					rows.append(run_plan(hull, mods, plan, opt, seed * 7919 + danger + n))
				kisk /= seeds
				var wr := float(rows.filter(func(r): return r.won).size()) / seeds
				var t: float = avg(rows, "t") + JOB_OVERHEAD + 180.0 * JUMPS[sys]
				var reward := JobGen.pay(danger, n)
				var job_h: float = ((reward + kisk) * wr - (1.0 - wr) * loss) * 3600.0 / t
				var want: float = (JOB_PREMIUM * site_h * t / 3600.0 + (1.0 - wr) * loss) / maxf(wr, 0.01) - kisk
				if bot == "lazy": wants[n] = want
				var row := [danger, fit_name, bot, n, "%.2f" % wr, "%.0f" % avg(rows, "t"), "%.0f" % (avg(rows, "min_hp") * 100.0),
					"%.0f" % site_h, "%.0f" % kisk, "%.0f" % reward, "%.0f" % job_h, "%.2f" % (job_h / maxf(site_h, 1.0)), "%.0f" % want]
				var strs := row.map(func(x): return str(x))
				lines.append("\t".join(strs))
				print(" | ".join(strs))
		# Least-squares fit of the lazy bot's wanted reward to per_wave * n + bonus.
		var xs := [2.0, 3.0, 4.0]
		var ys := xs.map(func(x): return float(wants[int(x)]))
		var mx := 3.0
		var my: float = ys.reduce(func(a, v): return a + v, 0.0) / 3.0
		var slope: float = ((xs[0] - mx) * (ys[0] - my) + (xs[2] - mx) * (ys[2] - my)) / 2.0
		print("FIT danger %d: per_wave %.0f  captain_bonus %.0f" % [danger, slope, my - slope * mx])
	if only_danger < 0 and seeds == SEEDS:
		var f := FileAccess.open(JOBS_OUT, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
		print("wrote ", JOBS_OUT)


func mission_kill_isk(data: EnemyData, danger: int) -> float:
	return kill_isk(data, danger, Balance.d().mission_bounty_scale, Balance.d().mission_loot_scale)


## Job kills pay like generated-site kills.
func job_kill_isk(data: EnemyData, danger: int) -> float:
	return kill_isk(data, danger, float(Balance.by_danger(Balance.d().site_bounty_scale, danger)), float(Balance.by_danger(Balance.d().site_loot_scale, danger)))
