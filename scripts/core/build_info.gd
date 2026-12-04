class_name BuildInfo
## Which build this is (shown on the HUD and the station screen, and in the zip name), so a
## screenshot always says which build it came from. Bumped for every zip.
const STEP := 13
const BUILD := 1
const DATE := "2026-12-03"


static func label() -> String:
	return "Build %d.%d  (%s)" % [STEP, BUILD, DATE]
