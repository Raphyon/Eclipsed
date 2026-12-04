class_name Fmt
## Number formatting shared by HUD and order descriptions.


static func distance(meters: float) -> String:
	if meters < 10000.0:
		return "%s m" % _thousands(int(round(meters)))
	return "%.1f km" % (meters / 1000.0)


static func speed(mps: float) -> String:
	return "%d m/s" % int(round(mps))


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func credits(c: float) -> String:
	return "%s cr" % _thousands(int(round(c)))
