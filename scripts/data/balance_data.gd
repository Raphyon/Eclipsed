class_name BalanceData
extends Resource
## Every tunable number in one place (v1 spec: "No magic numbers in code"). The values live
## in data/balance.tres; the defaults here are deliberately neutral.
## Edit data/balance.tres in the Godot inspector. Content (hulls, modules, enemies, mission
## rewards) lives in its own data files under data/; this file holds the rules' numbers.
## Danger-keyed tables: look up with Balance.by_danger(), which falls back to the nearest
## lower danger level that has an entry.

@export_group("New game")
@export var new_game_wallet: float = 0.0

@export_group("Loss and insurance")
## Share of hull base value paid on loss (hull only).
@export var insurance_rate: float = 0.0
## Chance each fitted module / drone / cargo stack survives in your own wreck.
@export var wreck_drop_chance: float = 0.0
## Seconds after a loss before you wake up docked.
@export var wake_up_time: float = 0.0
## Wrecks vanish after this many seconds.
@export var wreck_lifetime: float = 0.0

@export_group("Market")
@export var sell_rate: float = 0.0
@export var drift_interval: float = 0.0
@export var drift_step: float = 0.0
@export var drift_max: float = 0.0
@export var ammo_lot: int = 0

@export_group("Bounties and loot (by danger)")
## Bounty multiplier per danger level (EnemyData.bounty x this).
@export var bounty_multiplier: Dictionary = {}
## Loot table: chance multiplier and stack-size multiplier per danger level.
@export var loot_chance_multiplier: Dictionary = {}
@export var loot_stack_multiplier: Dictionary = {}
## Arc enemies that must leave a wreck drop this if their roll was empty.
@export var always_drop_fallback: Dictionary = {}

@export_group("Standing")
## Events, each with its own weight per faction (share of the distance to the cap).
## kill_tithe is keyed by danger level.
@export var standing_kill_tithe: Dictionary = {}
## Shooting a Concord civilian: one fixed Concord change per incident (not per hit). Hits and a kill
## on the same civilian within civilian_incident_window s of the last hit are one incident.
## Only the player's own weapons count (drones and wingmen never do).
@export var civilian_incident_standing: float = 0.0
@export var civilian_incident_window: float = 60.0
## Incidents never take Concord below this (roadmap v3 "Concord response": floored). Nothing locks
## out Reyne, the arc, jobs or the market at any standing (12.4); only wingmen need min_hire_standing.
@export var civilian_incident_floor: float = 0.0
## Concord: market price change per standing point, wingman fee and its discount per point.
@export var price_per_standing_point: float = 0.0
@export var wingman_fee: float = 0.0
@export var wingman_fee_per_point: float = 0.0
## Wingmen refuse to sign on below this Concord standing (0: refused while negative at all).
@export var min_hire_standing: float = 0.0
@export var max_wingmen: int = 0

@export_group("Generated sites (by danger)")
## Raiders per wave.
@export var site_waves: Dictionary = {}
@export var site_names: Dictionary = {}
## Tithe Heavies per wave by danger (added to the raiders of the same wave; shorter lists = 0).
@export var site_heavies: Dictionary = {}
## Generated sites kept up at once, per system id.
@export var sites_per_system: Dictionary = {}
## Seconds between a cleared wave and the next; wave spawn radius around the site (m).
@export var site_wave_delay: float = 0.0
@export var site_spawn_radius: float = 0.0
## Hostiles spawn when the player comes this close (center distance).
@export var site_trigger_range: float = 0.0
## Generated combat sites (the post-arc economy knobs), by danger: share of the bounty paid,
## and scale on the loot drop chances. Missions and the arc use mission_* instead.
@export var site_bounty_scale: Dictionary = {}
@export var site_loot_scale: Dictionary = {}
## Mission enemies: share of the normal bounty and of the loot drop chances (the mission
## reward is their real payout), e.g. 0.5.
@export var mission_bounty_scale: float = 0.0
@export var mission_loot_scale: float = 0.0
## Distance kept from stations, gates and fixed story sites.
@export var site_clearance: float = 0.0
## A cleared site disappears after this long and a new one appears elsewhere.
@export var site_respawn: float = 0.0
@export var npc_respawn: float = 0.0
## Idle raiders go for player wrecks this close to home, and need this long on them.
@export var wreck_search: float = 0.0
@export var salvage_time: float = 0.0
## Chance an enemy switches to a drone / wingman that shoots it.
@export var enemy_switch_chance: float = 0.0

@export_group("Damage types (v2)")
## Per-type change to each layer's resist: {layer: {type: offset}}. Shields weak to EM, armor weak
## to kinetic. Types not listed use the layer's base resist.
@export var resist_type_offset: Dictionary = {}

@export_group("Travel and space")
@export var warp_speed: float = 0.0
@export var warp_accel: float = 0.0
@export var min_warp: float = 0.0
## "On grid": must stay above every lock range and weapon reach (tests check this).
@export var grid_range: float = 0.0
@export var dock_range: float = 0.0
@export var jump_range: float = 0.0
@export var loot_range: float = 0.0
## Drones this close when you warp or jump are scooped automatically.
@export var drone_auto_scoop: float = 0.0

## Enemy HP and damage multiplier by danger (generated sites and Reyne's jobs; not the arc).
@export var enemy_strength: Dictionary = {}
## Generated-site crews by danger (Deadreach): {link: share of each hit spread over crewmates within
## link_range m, leech: share of the target's current capacitor drained per hit, strength: replaces
## enemy_strength}. Counters focus fire and capacitor banking (balance-and-pursuit.md §8).
@export var crew_traits: Dictionary = {}

@export_group("Story")
@export var mission_arrive_range: float = 0.0
@export var static_range: float = 0.0
## Mission site groups spawn this far from the site centre: [min, max] m.
@export var mission_spawn_ring: Array = []
## "Scatter" groups keep this range after their trigger tag dies (m).
@export var mission_scatter_range: float = 0.0

@export_group("Reyne's jobs (step 11)")
## Escort waves before the captain: [min, max].
@export var job_waves: Array = []
## Raiders per escort wave by danger: [min, max].
@export var job_wave_size: Dictionary = {}
## The named captain (a Tithe Heavy) is scaled by this per danger (HP and damage).
@export var job_boss_strength: Dictionary = {}
## Raiders flying with the captain, by danger.
@export var job_boss_escorts: Dictionary = {}
## Credits paid on hand-in, by danger: per escort wave, plus a bonus for the captain (on top of
## mission-scaled bounties and loot).
@export var job_pay_per_wave: Dictionary = {}
@export var job_captain_bonus: Dictionary = {}
## Job sites are placed between site_clearance × ring[0] and the system radius × ring[1].
@export var job_site_ring: Array = []
## Standing on hand-in (exact change, per faction).
@export var job_standing: Dictionary = {}
## Declining an offer or abandoning a job: Concord standing change and seconds until Reyne offers again.
@export var job_decline_standing: float = 0.0
@export var job_decline_cooldown: float = 0.0

@export_group("Pursuit (step 12)")
## The faction that hunts you (v1: Red Tithe only).
@export var pursuit_faction: String = ""
## Standing bands, worst last: {at, name, count: [min, max], strength}. v1 ships band -2 (scouts).
## Hunter strength follows the band, never the player's ship.
@export var pursuit_bands: Array = []
## No pursuit below this system danger (Haven, danger 0, is always safe).
@export var pursuit_min_danger: int = 2
## Heat builds per visit to a system; at the threshold, hunters are sent.
@export var pursuit_heat_threshold: float = 100.0
## Heat on entering a system, per minute in space, and per kill of the hunting faction, by danger.
@export var pursuit_heat_entry: Dictionary = {}
@export var pursuit_heat_per_min: Dictionary = {}
@export var pursuit_heat_per_kill: Dictionary = {}
## Heat a system loses per minute while you're elsewhere (or docked).
@export var pursuit_heat_cool: float = 0.0
## Lingering near a stargate (within this range, m) multiplies the per-minute heat.
@export var pursuit_gate_linger_range: float = 0.0
@export var pursuit_gate_linger_mult: float = 1.0
## Seconds between "Hunters warping to your location" and their landing (must beat every hull's align time).
@export var pursuit_warning: float = 30.0
## Hunters land this far from you: [min, max] m.
@export var pursuit_land_range: Array = []
## If you are still within this range (m) of where they were sent, they land on you; else they land
## where you were and camp it.
@export var pursuit_follow_range: float = 0.0
## Hunters that missed you camp the spot this long (s), then leave.
@export var pursuit_camp_time: float = 0.0
## Never land this close (m) to a station (undocks are safe).
@export var pursuit_station_clearance: float = 0.0
## Standing drifts back toward 0 by this much per hour undocked, per faction (only below 0)...
@export var standing_decay: Dictionary = {}
## ...once you haven't killed one of theirs for this long (s).
@export var standing_decay_delay: float = 0.0

## --- Ambient slice (14.x) ---
## Ambient ships in the current system at most; more arrivals wait at the gate.
@export var ambient_cap: int = 8
## Seconds between hauler arrivals per unit of route weight through a system (Haven ~2 → every 60 s).
@export var ambient_hauler_interval: float = 120.0
## Haulers stop this long [min, max] s in a turnaround system before heading back.
@export var ambient_hauler_stop: Array = [20.0, 45.0]
## Concord patrols sit at each gate / station this long [min, max] s.
@export var ambient_patrol_dwell: Array = [30.0, 60.0]
## A destroyed patrol is replaced after this long (s).
@export var ambient_respawn: float = 180.0
