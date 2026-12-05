class_name BuildInfo
## Which build this is (shown on the HUD and the station screen, and in the zip name), so a
## screenshot always says which build it came from. Bumped for every zip and for every balance-number change.
const STEP := 14
const BUILD := 1
## Third number: balance-number changes between builds (any balance change bumps it).
const PATCH := 1
const DATE := "2026-12-05"


static func label() -> String:
	var v := "%d.%d" % [STEP, BUILD] + (".%d" % PATCH if PATCH > 0 else "")
	return "Build %s  (%s)" % [v, DATE]
