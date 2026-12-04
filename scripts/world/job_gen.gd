class_name JobGen
## Reyne's repeatable bounty jobs (build step 11): a few escort waves of Red Tithe raiders,
## then a named Tithe captain. A job is saved as a small spec (profile.story.job) and turned
## into a MissionData on demand, so MissionRunner plays it like an arc mission.
## Numbers live in data/balance.tres (job_*).

const RAIDER := "res://data/enemies/raider.tres"
const HEAVY := "res://data/enemies/tithe_heavy.tres"

const FIRST := ["Varo", "Kessa", "Dov", "Ilka", "Maren", "Tobin", "Sev", "Orla", "Brann", "Jessik", "Corin", "Hale", "Nyra", "Pell", "Rusk", "Talia"]
const LAST := ["Kell", "Marrow", "Vance", "Oduya", "Strell", "Harrow", "Quill", "Danek", "Morrow", "Sable", "Ferro", "Lusk", "Grieve", "Holt"]
const NICK := ["Ash", "Hook", "Saint", "Tallow", "Red Hand", "Cinder", "Gutter", "Lantern", "Rust", "Widow", "Bell", "Chalk"]
const SITE := ["Staging Point", "Hideaway", "Anchorage", "Holdout", "Rally Point", "Salvage Yard"]


## A new offer in system `sys`. The spec holds everything the job needs (saved with the pilot).
static func roll(rng: RandomNumberGenerator, sys: String) -> Dictionary:
	var b := Balance.d()
	var danger := int(GalaxyData.SYSTEMS[sys].danger)
	var pos := _place(rng, sys)
	var n := rng.randi_range(int(b.job_waves[0]), int(b.job_waves[1]))
	var size: Array = Balance.by_danger(b.job_wave_size, danger)
	var waves := []
	for i in n:
		waves.append(rng.randi_range(int(size[0]), int(size[1])))
	var last: String = LAST[rng.randi() % LAST.size()]
	var boss := "%s \"%s\" %s" % [FIRST[rng.randi() % FIRST.size()], NICK[rng.randi() % NICK.size()], last]
	var reward := pay(danger, n)
	return {"state": "offered", "objective": 0, "looted_wreck": false, "item_taken": false, "convoy_lost": false,
		"id": "job_%d" % rng.randi(), "danger": danger, "system": sys, "x": pos.x, "y": pos.y,
		"boss": boss, "site": "%s's %s" % [last, SITE[rng.randi() % SITE.size()]],
		"waves": waves, "escorts": int(Balance.by_danger(b.job_boss_escorts, danger)),
		"strength": float(Balance.by_danger(b.job_boss_strength, danger)),
		"crew": float(Balance.by_danger(b.enemy_strength, danger)), "reward": reward}


## Reward: per escort wave, plus a bonus for the captain (balance.tres job_pay_*).
static func pay(danger: int, waves: int) -> float:
	var b := Balance.d()
	return float(Balance.by_danger(b.job_pay_per_wave, danger)) * waves + float(Balance.by_danger(b.job_captain_bonus, danger))


## Somewhere in the system, clear of the station, gates and fixed story sites.
static func _place(rng: RandomNumberGenerator, sys: String) -> Vector2:
	var d: Dictionary = GalaxyData.SYSTEMS[sys]
	var clear: float = Balance.d().site_clearance
	var avoid: Array = d.gates.values() + ([d.station.pos] if d.has("station") else [])
	avoid += GalaxyData.FIXED_SITES.get(sys, [])
	var pos := Vector2.ZERO
	var ring: Array = Balance.d().job_site_ring
	for attempt in 50:
		pos = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(clear * float(ring[0]), float(d.radius) * float(ring[1]))
		if avoid.all(func(a): return pos.distance_to(a) >= clear):
			break
	return pos


## The playable mission for a spec.
static func make(spec: Dictionary) -> MissionData:
	var m := MissionData.new()
	m.id = spec.id
	var boss: String = spec.boss
	var sysname: String = GalaxyData.SYSTEMS[spec.system].name
	var waves: Array = spec.waves
	var n := waves.size()
	m.title = "Bounty: %s" % boss
	var site := SiteSpec.new()
	site.display_name = spec.site
	site.system = spec.system
	site.placement = "fixed"
	site.position = Vector2(float(spec.x), float(spec.y))
	var groups: Array[GroupSpec] = []
	var objs: Array[ObjectiveData] = []
	objs.append(_obj(ObjectiveData.Type.WARP_TO_SITE, "Warp to %s in %s" % [spec.site, sysname]))
	for i in n:
		var g := GroupSpec.new()
		g.enemy = load(RAIDER)
		g.count = int(waves[i])
		g.tag = "wave%d" % (i + 1)
		g.spawn = "on_accept" if i == 0 else "tag_killed:wave%d" % i
		g.strength = float(spec.get("crew", 1.0))  # Danger has teeth (enemy_strength).
		groups.append(g)
		objs.append(_obj(ObjectiveData.Type.KILL_GROUP, "Destroy the escort wave (%d of %d)" % [i + 1, n], g.tag))
	var cap := GroupSpec.new()
	cap.enemy = _captain(boss)
	cap.tag = "boss"
	cap.spawn = "tag_killed:wave%d" % n
	cap.strength = float(spec.strength)
	cap.always_drop = true
	groups.append(cap)
	if int(spec.escorts) > 0:
		var guard := GroupSpec.new()
		guard.enemy = load(RAIDER)
		guard.count = int(spec.escorts)
		guard.tag = "guard"
		guard.spawn = cap.spawn
		guard.strength = float(spec.get("crew", 1.0))
		groups.append(guard)
	objs.append(_obj(ObjectiveData.Type.KILL_TARGET, "Kill %s" % boss, "boss"))
	objs.append(_obj(ObjectiveData.Type.DOCK, "Return to %s for the bounty" % GalaxyData.HOME_STATION))
	site.groups = groups
	m.site = site
	m.objectives = objs
	var rw := RewardData.new()
	rw.credits = float(spec.reward)
	rw.standing = Balance.d().job_standing.duplicate()
	m.rewards = rw
	m.dialogue = _lines(spec, boss, sysname, n)
	return m


## The captain: a Tithe Heavy under the captain's name.
static func _captain(boss: String) -> EnemyData:
	var e: EnemyData = load(HEAVY).duplicate()
	e.display_name = boss
	return e


static func _obj(t: ObjectiveData.Type, text: String, tag := "") -> ObjectiveData:
	var o := ObjectiveData.new()
	o.type = t
	o.text = text
	o.tag = tag
	return o


## Reyne's briefing and wrap-up, plus the captain on an open Tithe channel. Picked from the
## spec's id so a job always says the same thing.
static func _lines(spec: Dictionary, boss: String, sysname: String, n: int) -> Array[DialogueLine]:
	var r := RandomNumberGenerator.new()
	r.seed = hash(spec.id)
	var briefs := [
		"Concord has a price on %s. Tithe captain, runs a crew out of %s. Expect %d waves of escorts before you get a clear shot at the captain." % [boss, sysname, n],
		"Got a name for you: %s. They've been bleeding haulers dry around %s. Their crew will come at you in %d waves first. Get through them and end it." % [boss, sysname, n],
		"%s is holding a position in %s with a screen of raiders, %d waves of them by our count. The bounty's real money. Go and collect it." % [boss, sysname, n],
	]
	var taunts := [
		"Concord sends one ship? For me? I'm almost insulted.",
		"You've been killing my people. Let's see you try it on me.",
		"Turn around, pilot. Last chance you'll get.",
		"I was told you'd come. I was told you'd be bigger.",
	]
	var kills := [
		"Kill confirmed on %s. Come home and the bounty's yours." % boss,
		"That's %s off the board. Dock up and I'll sign it off." % boss,
	]
	var outro := [
		"Paid in full. Good work. I'll have another name for you soon.",
		"Bounty's transferred. The Tithe will notice that one. Keep your ship fitted.",
		"Clean job. Check back with me; there's always another one.",
	]
	var out: Array[DialogueLine] = []
	out.append(_line("briefing", "Lt. Tomas Reyne", briefs[r.randi() % briefs.size()]))
	var t := _line("tag_killed:wave%d" % n, "Red Tithe comms", "%s: \"%s\"" % [boss, taunts[r.randi() % taunts.size()]])
	t.static_noise = true
	out.append(t)
	out.append(_line("tag_killed:boss", "Lt. Tomas Reyne", kills[r.randi() % kills.size()]))
	out.append(_line("completion", "Lt. Tomas Reyne", outro[r.randi() % outro.size()]))
	return out


static func _line(trigger: String, speaker: String, text: String) -> DialogueLine:
	var l := DialogueLine.new()
	l.trigger = trigger
	l.speaker = speaker
	l.text = text
	return l
