class_name GalaxyData
## The hand-made v1 systems (spec: 3-5 systems linked by gates). Positions in meters.
## Combat sites are generated at runtime (count per system: balance.tres sites_per_system; danger drives the rest).
##   danger: 0-4 (Haven 0 = safe), drives sites, bounties, loot, standing weights;
##   per-danger tables live in data/balance.tres (no security status in v1)
##   gates: {destination id: position}
##   map: position on the F10 star map (0..1)

const START := "haven"
const HOME_STATION := "Haven Station"

const SYSTEMS := {
	"haven": {
		"name": "Haven", "danger": 0, "radius": 60000.0, "map": Vector2(0.08, 0.45),
		"station": {"name": "Haven Station", "pos": Vector2(0, 0)},
		"gates": {"ember": Vector2(42000, -18000)},
		"belts": [{"name": "Haven Belt", "pos": Vector2(-6000, 3500), "count": 9}],
		"extras": ["hauler"],
	},
	"ember": {
		"name": "Ember", "danger": 2, "radius": 60000.0, "map": Vector2(0.42, 0.45),
		"gates": {"haven": Vector2(-40000, 12000), "thornwall": Vector2(30000, -36000), "deadreach": Vector2(38000, 30000)},
		"belts": [{"name": "Ember Belt", "pos": Vector2(5000, 20000), "count": 12}],
	},
	"thornwall": {
		"name": "Thornwall", "danger": 3, "radius": 60000.0, "map": Vector2(0.78, 0.25),
		"gates": {"ember": Vector2(-35000, 30000), "deadreach": Vector2(25000, 38000)},
		"belts": [{"name": "Thorn Belt", "pos": Vector2(-10000, -25000), "count": 14}],
	},
	"deadreach": {
		"name": "Deadreach", "danger": 4, "radius": 60000.0, "map": Vector2(0.78, 0.78),
		"gates": {"ember": Vector2(-38000, -26000), "thornwall": Vector2(30000, -36000)},
		"belts": [{"name": "Dead Belt", "pos": Vector2(20000, 15000), "count": 10}],
	},
}

## Hand-placed story sites (generated sites keep clear of them): the precursor wreck.
const FIXED_SITES := {"thornwall": [Vector2(52000, -12000)]}

