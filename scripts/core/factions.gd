class_name Factions
## Factions and standing rules (spec: standing only, no crime / security status).
## v1 has two factions; the table is built for 4+ with rival links (roadmap: Free Reach
## and Vashti arrive later, crime attaches here in v3).
## Standing runs -10..+10.

const CONCORD := "concord_authority"
const TITHE := "red_tithe"

## id -> {name, rival, colors}. Add Free Reach / Vashti here when they ship.
const TABLE := {
	CONCORD: {"name": "Concord Authority", "rival": TITHE,
		"colors": [Color("#1B2A4A"), Color("#E8ECF2"), Color("#C9A24A")]},
	TITHE: {"name": "Red Tithe", "rival": CONCORD,
		"colors": [Color("#8E2B1E"), Color("#141414"), Color("#D9CFB8")]},
}
const ORDER := [CONCORD, TITHE]

## Old save ids (before the design docs) -> current ids. Haulers Guild was folded into Concord.
const LEGACY_IDS := {"haven_authority": CONCORD, "ashen_raiders": TITHE}

## Standing event weights per danger level live in data/balance.tres (standing_*).


static func name_of(id: String) -> String:
	return TABLE[id].name if TABLE.has(id) else id


static func rival_of(id: String) -> String:
	return TABLE[id].rival if TABLE.has(id) else ""


## Move standing `s` toward +10 (amount > 0) or -10 (amount < 0) by a share of what's left.
static func adjust(s: float, amount: float) -> float:
	if amount > 0.0:
		return minf(10.0, s + (10.0 - s) * amount)
	return maxf(-10.0, s + (10.0 + s) * amount)


## The weights of `event` at `level` (danger for kills): {faction: share}.
static func event_weights(event: String, level := 0) -> Dictionary:
	match event:
		"kill_tithe": return Balance.by_danger(Balance.d().standing_kill_tithe, level)
	return {}


static func price_modifier(concord: float) -> float:
	return concord * Balance.d().price_per_standing_point


static func wingman_fee(concord: float) -> float:
	return roundf(Balance.d().wingman_fee * (1.0 - Balance.d().wingman_fee_per_point * maxf(concord, 0.0)))
