class_name Balance
## Access to data/balance.tres: Balance.d().insurance_rate, Balance.by_danger(table, 3).

const PATH := "res://data/balance.tres"
static var _data: BalanceData


static func d() -> BalanceData:
	if _data == null:
		_data = load(PATH)
	return _data


## Value for `danger` from a danger-keyed table, falling back to the nearest lower level
## that has an entry (e.g. danger 1 uses danger 0's values while no system has danger 1).
static func by_danger(table: Dictionary, danger: int):
	for lvl in range(danger, -1, -1):
		if table.has(lvl):
			return table[lvl]
	return table.values()[0] if not table.is_empty() else null
