class_name PlayerProfile
extends RefCounted
## Everything that is saved: wallet, item hangar, owned ships and wingmen. Saved only when
## docked (spec). Ships are stored as records; the active one is turned into a Ship node.
##
## Ship record: {name, hull, layout: [path or ""], drones: [{data, shield, armor, structure}],
##               cargo: {path: count}}

## Saves from an older version are ignored (a new game starts clean). 2: tutorial + Reyne's call.
const VERSION := 2
## The free corvette always comes with a full civilian fit (no ammo needed).
const FREE_CORVETTE_FIT := [
	"res://data/modules/civilian_autocannon.tres", "res://data/modules/civilian_autocannon.tres",
	"res://data/modules/civilian_afterburner.tres", "res://data/modules/civilian_shield_booster.tres",
	"res://data/modules/civilian_armor_repairer.tres"]
const AMMO_AC := "res://data/charges/projectile_ammo_s.tres"
const AMMO_LASER := "res://data/charges/laser_charge_s.tres"
## Empty on purpose: gear is earned through the intro arc, the market and loot.
const STARTING_HANGAR := {}
const DRONE := "res://data/drones/light_combat_drone.tres"

var wallet := 0.0
var hangar := Hangar.new()
var ships: Array = []
## Index into `ships` of the ship you're in, or -1 (after a loss, until you board one).
var active := -1
var wingmen := 0
var market := Market.new()
## {faction id: -10..+10}
var standings := {}
## Story state on the pilot (roadmap: never on a ship). MissionRunner owns its layout.
var story := {}


func new_game() -> void:
	story = {}
	standings = {}
	wallet = Balance.d().new_game_wallet
	hangar.from_dict(STARTING_HANGAR)
	# Story overview: the player starts in the free corvette (no starter frigate, so the
	# only free insurable ship source is gone too).
	ships = [free_corvette_record()]
	active = 0
	wingmen = 0


static func free_corvette_record() -> Dictionary:
	return _record("Corvette", "res://data/hulls/corvette.tres", FREE_CORVETTE_FIT, 0)


static func _record(n: String, hull: String, fit: Array, drones: int) -> Dictionary:
	var h: ShipHull = load(hull)
	var mods: Array = fit.map(func(p): return load(p))
	var layout: Array = Fitting.layout_from_list(h, mods).map(func(m): return m.resource_path if m else "")
	var bay := []
	var d: DroneData = load(DRONE)
	for i in drones:
		bay.append({"data": DRONE, "shield": d.hull.shield_hp, "armor": d.hull.armor_hp, "structure": d.hull.structure_hp})
	return {"name": n, "hull": hull, "layout": layout, "drones": bay, "cargo": {}}


func has_free_corvette() -> bool:
	return ships.any(func(r): return r.hull == "res://data/hulls/corvette.tres")


static func insurance_payout(hull: ShipHull) -> float:
	return hull.value * Balance.d().insurance_rate


# --- Ship <-> record ----------------------------------------------------------------

static func record_from_ship(s: Ship) -> Dictionary:
	return {
		"name": s.hull.display_name,
		"hull": s.hull.resource_path,
		"layout": s.layout.map(func(m): return m.resource_path if m else ""),
		"drones": s.drone_bay.map(func(e): return {"data": e.data.resource_path, "shield": e.shield, "armor": e.armor, "structure": e.structure}),
		"cargo": s.cargo.duplicate(),  # {path: count}
	}


## Builds a Ship (not in the scene) from a record, fully repaired except drone damage.
static func ship_from_record(r: Dictionary) -> Ship:
	var s := Ship.new()
	s.hull = load(r.hull)
	s.set_layout(Array(r.layout).map(func(p): return load(p) if p != "" else null))
	s.shield = s.max_shield()
	s.armor = s.max_armor()
	s.structure = s.max_structure()
	s.capacitor = s.max_capacitor()
	s.drone_bay = Array(r.drones).map(func(e): return {"data": load(e.data), "shield": e.shield, "armor": e.armor, "structure": e.structure})
	s.cargo = {}
	var c = r.get("cargo", {})
	if typeof(c) == TYPE_DICTIONARY:
		for path in c:
			if ResourceLoader.exists(path): s.cargo[path] = int(c[path])
	return s


# --- Save / load --------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"version": VERSION, "wallet": wallet, "hangar": hangar.to_dict(), "ships": ships,
		"active": active, "wingmen": wingmen, "market": market.factors, "standings": standings, "story": story}


func from_dict(d: Dictionary) -> void:
	wallet = float(d.get("wallet", 0.0))
	hangar.from_dict(d.get("hangar", {}))
	ships = Array(d.get("ships", [])).filter(func(r): return ResourceLoader.exists(r.hull))
	active = int(d.get("active", -1))
	if active >= ships.size():
		active = -1
	wingmen = int(d.get("wingmen", 0))
	story = d.get("story", {}) if typeof(d.get("story", {})) == TYPE_DICTIONARY else {}
	standings = {}
	var st = d.get("standings", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in st:
			var id: String = Factions.LEGACY_IDS.get(k, k)
			if Factions.TABLE.has(id):
				standings[id] = clampf(float(st[k]), -10.0, 10.0)
	market.factors = {}
	var mf = d.get("market", {})
	if typeof(mf) == TYPE_DICTIONARY:
		for k in mf: market.factors[k] = float(mf[k])


func save(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Could not save to %s" % path)
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	return true


## Returns false if there's no (readable) save at `path`.
func load_from(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) < VERSION:
		return false
	from_dict(data)
	return true


# --- Standing -----------------------------------------------------------------------

func standing(faction: String) -> float:
	return float(standings.get(faction, 0.0))


## Diminishing change (a share of the distance to the cap). Returns the change applied.
func change_standing(faction: String, amount: float) -> float:
	var before := standing(faction)
	standings[faction] = Factions.adjust(before, amount)
	return standings[faction] - before


## Exact change (mission rewards), clamped to -10..+10. Returns the change applied.
func add_standing(faction: String, amount: float) -> float:
	var before := standing(faction)
	standings[faction] = clampf(before + amount, -10.0, 10.0)
	return standings[faction] - before


## Apply a weighted standing event (weights in data/balance.tres). Returns {faction: change}.
func standing_event(event: String, level := 0) -> Dictionary:
	var out := {}
	var w := Factions.event_weights(event, level)
	for f in w:
		out[f] = change_standing(f, w[f])
	return out


func buy_price(path: String) -> float:
	return roundf(market.buy_price(path) * (1.0 - Factions.price_modifier(standing(Factions.CONCORD))))


func sell_price(path: String) -> float:
	return roundf(market.sell_price(path) * (1.0 + Factions.price_modifier(standing(Factions.CONCORD))))


# --- Trading (market at the station) -------------------------------------------------

## Buy one lot of `path` (a hull goes to the ship hangar, empty). Returns "" or why not.
func buy(path: String) -> String:
	if not Market.buyable(path):
		return "Not sold on the market"
	var n := Market.lot(path)
	var cost := buy_price(path) * n
	if cost > wallet:
		return "Not enough credits (%s)" % Fmt.credits(cost)
	wallet -= cost
	if load(path) is ShipHull:
		ships.append({"name": load(path).display_name, "hull": path,
			"layout": Fitting.layout_from_list(load(path), []).map(func(_m): return ""), "drones": [], "cargo": {}})
	else:
		hangar.add(load(path), n)
	return ""


## Sell one lot (or what's left) of `path` from the hangar.
func sell(path: String) -> String:
	if not Market.sellable(path):
		return "Can't be sold"
	var n := mini(Market.lot(path), hangar.count(load(path)))
	if n <= 0:
		return "None in hangar"
	hangar.add(load(path), -n)
	wallet += sell_price(path) * n
	return ""


## Sell ship record `i` (not the active one). Its modules, drones and cargo go to the hangar.
func sell_ship(i: int) -> String:
	if i == active:
		return "Can't sell the ship you're in"
	var r: Dictionary = ships[i]
	if not Market.sellable(r.hull):
		return "Free ships can't be sold"
	for m in r.layout:
		if m != "": hangar.add(load(m))
	for e in r.drones:
		hangar.add(load(e.data))
	for path in r.cargo:
		hangar.add(load(path), int(r.cargo[path]))
	wallet += sell_price(r.hull)
	ships.remove_at(i)
	if active > i:
		active -= 1
	return ""
