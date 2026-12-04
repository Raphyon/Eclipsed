extends SceneTree
## Headless standing tests.  godot --headless --path . -s res://tests/test_standing.gd

var failures := 0
const AC := "res://data/modules/light_autocannon.tres"


func _init() -> void:
	check("gain is a share of the distance to +10", is_equal_approx(Factions.adjust(0.0, 0.1), 1.0) and is_equal_approx(Factions.adjust(9.0, 0.1), 9.1))
	check("loss is a share of the distance to -10", is_equal_approx(Factions.adjust(0.0, -0.1), -1.0) and is_equal_approx(Factions.adjust(-9.0, -0.1), -9.1))
	var s := 0.0
	for i in 2000: s = Factions.adjust(s, 0.05)
	check("never passes +10", s <= 10.0 and s > 9.9)

	var p := PlayerProfile.new()
	p.new_game()
	check("new game: neutral everywhere", Factions.ORDER.all(func(f): return p.standing(f) == 0.0))
	check("two factions, rivals of each other", Factions.ORDER.size() == 2 and Factions.rival_of(Factions.CONCORD) == Factions.TITHE and Factions.rival_of(Factions.TITHE) == Factions.CONCORD)
	var ch := p.standing_event("kill_tithe", 0)
	check("low-level Tithe kill: Concord up as much as Tithe down (same weights)", ch[Factions.CONCORD] > 0.0 and is_equal_approx(ch[Factions.CONCORD], -ch[Factions.TITHE]) and ch[Factions.TITHE] > -0.02, str(ch))
	var tithe_loss := 0.0
	var q2 := PlayerProfile.new()
	for i in 100: q2.standing_event("kill_tithe", 0)
	check("100 Haven (danger 0) kills: Tithe and Concord move under 1.0, mirrored", q2.standing(Factions.TITHE) > -1.0 and is_equal_approx(q2.standing(Factions.CONCORD), -q2.standing(Factions.TITHE)), "concord %.2f tithe %.2f" % [q2.standing(Factions.CONCORD), q2.standing(Factions.TITHE)])
	check("mission rewards are exact amounts", is_equal_approx(q2.add_standing(Factions.TITHE, -0.25), -0.25))
	p.standings = {}
	check("standard prices at 0", p.buy_price(AC) == 12000.0 and p.sell_price(AC) == 9000.0)
	p.standings[Factions.CONCORD] = 10.0
	p.wallet = 50000.0
	check("+10: buy 5% cheaper, sell 5% better", p.buy_price(AC) == 11400.0 and p.sell_price(AC) == 9450.0)
	check("+10: wingman fee 70%", Factions.wingman_fee(10.0) == 17500.0)
	var cv: ShipHull = load("res://data/hulls/corvette.tres")
	check("v2: shields weak to EM, armor weak to kinetic", cv.resist("shield", "em") < cv.resist("shield", "kinetic") and cv.resist("armor", "kinetic") < cv.resist("armor", "em"))
	check("v2: unused types (thermal) use the base resist", cv.resist("shield", "thermal") == cv.shield_resist)
	var wd: ShipHull = load("res://data/hulls/warden.tres")
	check("v2: Warden resist bonus +10 points", is_equal_approx(wd.resist("armor", "kinetic") - (wd.armor_resist + float(Balance.d().resist_type_offset.armor.kinetic)), 0.1))
	check("v2: lasers and drones deal EM, autocannons kinetic", load("res://data/modules/light_pulse_laser.tres").damage_type == "em" and load("res://data/modules/drone_blaster.tres").damage_type == "em" and load(AC).damage_type == "kinetic")
	check("v2: Warden takes light drones only", wd.max_drone_size == "light" and wd.takes_drone(load("res://data/drones/light_combat_drone.tres")))
	check("all v1 hulls are buyable", ["patrol_frigate", "striker", "warden"].all(func(h): return Market.buyable("res://data/hulls/%s.tres" % h)))
	var w := p.wallet
	p.buy(AC)
	check("buy() uses the standing price", p.wallet == w - 11400.0)
	p.standings[Factions.CONCORD] = -6.0
	check("-6: market still trades (never refuses, 12.4); wingmen refuse", p.buy(AC) == "" and p.sell(AC) == "")
	check("-6: prices 3% worse", p.buy_price(AC) == 12360.0)
	var q := PlayerProfile.new()
	q.from_dict(p.to_dict())
	check("standings survive save/load", q.standing(Factions.CONCORD) == -6.0)
	print("\n%s" % ("ALL PASSED" if failures == 0 else "%d FAILURE(S)" % failures))
	quit(1 if failures > 0 else 0)


func check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: failures += 1
