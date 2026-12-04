extends SceneTree
## Headless market / bounty / loot tests.  godot --headless --path . -s res://tests/test_market.gd

var failures := 0
const AC := "res://data/modules/light_autocannon.tres"
const AMMO := "res://data/charges/projectile_ammo_s.tres"
const STRIKER := "res://data/hulls/striker.tres"


func _init() -> void:
	var p := PlayerProfile.new()
	p.new_game()
	# Ship 0 = a fitted Patrol Frigate (new games start in the corvette only).
	p.ships.insert(0, PlayerProfile._record("Patrol Frigate", "res://data/hulls/patrol_frigate.tres", [AC], 0))
	p.active = 0
	p.wallet = 50000.0  # Tests trade from a known balance (new games start with 10k).
	var m := p.market
	check("buy price = base at factor 1", m.buy_price(AC) == 12000.0)
	check("sell pays 75%", m.sell_price(AC) == 9000.0)
	var before := p.wallet
	check("buy a module", p.buy(AC) == "" and p.wallet == before - 12000.0 and p.hangar.count(load(AC)) == 1)
	check("ammo buys in lots of 100", p.buy(AMMO) == "" and p.hangar.count(load(AMMO)) == 100 and p.wallet == before - 12000.0 - 800.0)
	before = p.wallet
	check("sell a module", p.sell(AC) == "" and p.wallet == before + 9000.0 and p.hangar.count(load(AC)) == 0)
	check("can't sell civilian modules", p.sell("res://data/modules/civilian_autocannon.tres") != "")
	check("can't afford a Warden on 50k", p.buy("res://data/hulls/warden.tres").begins_with("Not enough"))
	p.wallet = 1e6
	var n := p.ships.size()
	check("buy a hull -> empty ship in hangar", p.buy(STRIKER) == "" and p.ships.size() == n + 1 and p.ships[-1].layout.all(func(x): return x == ""))
	check("can't sell the active ship", p.sell_ship(p.active) != "")
	var corvette_i := -1
	for i in p.ships.size():
		if p.ships[i].hull == "res://data/hulls/corvette.tres": corvette_i = i
	check("can't sell the free corvette", p.sell_ship(corvette_i) != "")
	# Put the frigate's fit back into the hangar when selling it from another ship.
	p.active = p.ships.size() - 1
	var w := p.wallet
	var ac_before := p.hangar.count(load(AC))
	check("sell the frigate: 75% of hull + fit to hangar", p.sell_ship(0) == "" and p.wallet == w + 150000.0 and p.hangar.count(load(AC)) == ac_before + 1)
	check("active index follows the removal", p.ships[p.active].hull == STRIKER)

	# Drift stays inside +-10%.
	for i in 500: m.drift()
	check("drift stays within ±10%", Market.CATALOG.all(func(x): return m.factor(x) >= 0.9 - 0.0001 and m.factor(x) <= 1.1 + 0.0001))
	check("drift moves prices", Market.CATALOG.any(func(x): return absf(m.factor(x) - 1.0) > 0.01))
	var q := PlayerProfile.new()
	q.from_dict(p.to_dict())
	check("prices survive save/load", q.market.factor(AC) == m.factor(AC))

	# Every new hull / module is usable.
	for h in ["res://data/hulls/striker.tres", "res://data/hulls/warden.tres"]:
		var hull: ShipHull = load(h)
		var fit := [load(AC), load("res://data/modules/light_afterburner.tres"), load("res://data/modules/small_armor_repairer.tres")]
		check("%s fits a basic loadout" % hull.display_name, Fitting.validate(hull, fit) == "", Fitting.validate(hull, fit))

	# Bounties and loot.
	var raider: EnemyData = load("res://data/enemies/raider.tres")
	check("bounty Haven = 3,000, Deadreach = 10,500", SystemView.bounty_for(raider, 0) == 3000.0 and SystemView.bounty_for(raider, 4) == 10500.0)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var drops1 := 0; var drops4 := 0; var ammo1 := 0; var ammo4 := 0
	for i in 400:
		var a := SystemView.roll_loot(raider, 1, rng)
		var b := SystemView.roll_loot(raider, 4, rng)
		drops1 += a.size(); drops4 += b.size()
		ammo1 += a.get(AMMO, 0); ammo4 += b.get(AMMO, 0)
	check("higher danger drops more items", drops4 > drops1 * 1.5, "%d vs %d" % [drops1, drops4])
	check("and bigger ammo stacks", ammo4 > ammo1 * 2, "%d vs %d" % [ammo1, ammo4])
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: failures += 1
