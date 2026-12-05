# Space Game

Single-player 2D top-down space combat in Godot 4.5. The design target is
[docs/design/v1-design-spec.md](docs/design/v1-design-spec.md); anything not in it is out of v1.
Story, factions and the roadmap are in [docs/design/](docs/design/). Decisions made along the
way are in [docs/design-notes.md](docs/design-notes.md).

## Status
- [x] 1. Ship movement + orders in one empty system
- [x] 2. Targeting, weapons, capacitor, single resist layer
- [x] 3. Enemy AI (1 type) → combat site
- [x] 4. Fitting screen + slots/power/CPU
- [x] 5. Drones, then wingmen
- [x] 6. Docking, save, ship loss + free corvette + insurance
- [x] 7. Gates + 3–5 systems, generated sites
- [x] 8. Market (static prices + drift), loot, bounties
- [x] 9. Faction standing
- [x] **10. Intro story arc "Static"** ← current
- [ ] 11. Generated missions (Reyne's repeatable patrol / bounty jobs)

## Run
Open the folder in Godot 4.5 and press F5, or:

    godot --path .

## Controls (EVE Online defaults)
| Input | Action |
|---|---|
| Left-click | Select object (in space or the Overview) |
| Double-click empty space | Move there |
| Double-click an Overview row | Approach it |
| Hold **Q / W / E** + click | Approach / Orbit / Keep at range the clicked object |
| **Ctrl**+click / **Ctrl+Shift**+click | Lock / unlock target |
| **Ctrl+Space** | Stop ship |
| Hold **S** + click | Warp to (default distance) |
| Hold **D** + click | Dock (station) / Jump (gate) |
| **F10** | Star map |
| **F1–F8** / **Alt+F1–F8** / **Ctrl+F1–F8** | Toggle high / mid / low slot modules |
| Weapon key with nothing locked | Weapon waits (crosshair cursor, blue button): click a ship to lock it; the weapon fires when the lock lands. Right-click or Esc cancels |
| **H** | Show / hide the controls panel |
| **Alt+F** | Fitting window |
| **Shift+F** / **F** / **Shift+R** | Launch drones / drones engage active target / return to bay |
| **C** | Camera follows your ship again |
| Selected Item first button | Lock/Unlock (ships), Dock (station), Jump (gates), Loot (wrecks) |
| Right-click | Menu, EVE order: Approach, Orbit ▸, Keep at Range ▸, Jump (gates, step 7), Look at, Track, Lock Target |
| Click a target card (top) | Same as clicking the ship (select; Q/W/E/Ctrl+click work) and makes it the active target. Right-click: its orders menu |

**Left-drag on empty space** pans the camera (and stops following your ship; **F** snaps
back). Hold a key when you *start* the drag to draw a box instead; the key held when you
release decides what happens to what's inside:

| Held | Effect |
|---|---|
| Ctrl | Lock every ship in the box (nearest first, up to your lock limit) |
| Ctrl+Shift | Unlock every ship in the box |
| Q / W / E | Approach / orbit / keep at range the object nearest the box centre |
| Shift | Select the object nearest the box centre |

Extras that EVE doesn't have (no conflicts with EVE keys): H controls panel, Tab next object, Esc deselect,
mouse wheel zoom, middle-drag pan (same as plain left-drag), C to follow your ship again.

Default orbit / keep-at-range distances are used by W/E + click, the Selected Item buttons,
and clicking "Orbit" / "Keep at Range" itself in the right-click menu. Hovering those menu
lines lets you pick a range for that one order without changing the default. Change the
defaults by right-clicking the Orbit / Keep buttons in the Selected Item panel, like EVE.
The slider next to your speed caps your speed like EVE's set-speed.

## Movement model
Move-to, approach and keep at range use full thrust until the ship's coasting distance
(speed × align time ÷ 1.39) reaches the remaining gap, then coast in, so short moves are
quick and don't overshoot. Each tick a ship works out a desired velocity from its order, and its real velocity
eases toward it exponentially. The time constant comes from the hull's **align time**
(time to reach 75% of top speed), so heavy hulls feel sluggish. Orbits lead the turn
with a centripetal term, which keeps the set range and makes sluggish/fast hulls slow
down on tight orbits. All ranges are surface-to-surface, in meters (1 unit = 1 m).

## Combat model (step 2)
- **Locking**: lock time = 40000 / (scan resolution × asinh(target signature)²). Hulls have a
  lock range and max locked targets. The first lock becomes the *active target*.
- **Weapons** bind to the active target when switched on and keep cycling until switched off,
  the target is lost, or capacitor runs out. Hit chance = 0.5^(range² + tracking²), where
  range = max(0, distance − optimal) / falloff and tracking =
  (angular velocity × signature resolution) / (turret tracking × target signature).
  Angular velocity counts *both* ships' motion, so orbiting fast hurts your own aim too.
- **Capacitor** (and passive shield regen) follow EVE's curve: fastest at 25% full.
  Modules pay their capacitor at the start of each cycle.
- **Defense**: shield → armor → hull, each with a resist % (per damage type since build 13.1, see below).
  If you die you get a new corvette after 3 s (placeholder for step 6).
- Module stats live in `data/modules/*.tres`, hull stats in `data/hulls/*.tres`. Hover a
  module button for its stats.

## Enemies and the combat site (step 3)
- **Raider Hideout** sits ~18 km from the station (orange in the Overview). It spawns waves
  of **Raiders** (2, then 2), shows "Site cleared" when done, and resets after 60 s.
  Warping and generated sites are step 7; bounties and loot step 8.
- Raiders fly the same rules as you (`data/enemies/raider.tres`: hull + fit + behaviour).
  They idle around the site, engage inside 12 km or when any of them is shot (the whole
  site joins in, and later waves arrive already fighting), orbit you at 1,500 m, fire,
  and run their shield booster when shields drop below 50%.
- Leash: if you (or they) get more than 30 km from the site, or you die, they unlock,
  go home and reset.
- Hostiles are red in the Overview and on screen. A dashed red line shows every ship that
  has you locked, and you get a warning when someone starts locking you.
- `tests/test_ai.gd` ends with a balance probe that prints how a simple pilot fares against
  1, 2 and 3 raiders. Use it when tuning numbers.

## Fitting (step 4)
- **Alt+F** (or the button top-left) opens the fitting window. Click a hangar module to fit
  it, click a fitted module to put it back in the hangar. Power grid and CPU bars show what's
  left; modules that won't fit are greyed out with the reason in their tooltip.
- Corvette: 2 high / 2 mid / 2 low slots, 40 MW power grid, 120 tf CPU.
- Passive modules (Armor Plate, Gyrostabilizer, Shield Extender) take a slot but have no
  hotkey or rack button. Several of the same stack fully in v1 (stacking penalties: later).
- The hangar starts with spares (step 8 adds buying). Dying loses the fitted modules; the
  hangar is kept.
- Fixed slots, like EVE: each slot keeps its position and hotkey. Removing the F1 module
  leaves F1 empty (the key does nothing) and the next module fitted goes into the first
  empty slot.

## Drones and wingmen (step 5)
- **Light Combat Drone**: fast, fragile, one blaster. The corvette carries 4 and can have 2 out.
  Shift+F launch, F engage your active target, Shift+R return (they keep their damage).
  Load/unload drones in the fitting window. Drones in space are lost if you die; the
  replacement corvette's bay is empty.
- **Wingmen**: hire up to 2 "Hired Guns" in the fitting window at the station (free until the
  market, step 8). They follow you and attack whatever is your active target; no orders.
  They survive your death and follow the new ship. When travelling they fly arrowhead
  formation (you at the tip, them behind-left/right) and use an afterburner to keep up; in a
  fight they leave formation and orbit the target at their own optimal range.
- Friendly ships are green. Raiders can switch to a drone or wingman that's shooting them
  (15% chance per shot), so they can be killed.

## Docking, saves, loss and insurance (step 6)
- You start docked. Station screen: Undock, Fitting, ship hangar (click to board), free
  corvette, hire wingmen, New game. Refitting / loading ammo and drones only while docked.
- Right-click the station → **Dock** (flies there first if you're over 2.5 km out). Docking
  repairs everything (free for now), moves loot from cargo to the hangar (ammo stays aboard)
  and **saves**. The game saves only while docked and loads the save on start.
- **Ammo**: civilian guns need none; Light Autocannon and Light Pulse Laser load charges
  from the cargo hold (load them in the fitting window). Out of ammo = the gun stops.
  Cargo is in m3: modules/drones 5 m3, charges 0.01 m3.
- **Loss**: ship, fit, drones and cargo are gone. A wreck keeps ~half the items; fly back and
  right-click → **Loot all**, unless raiders got to it first (idle raiders loot or destroy
  player wrecks near their site). Wrecks vanish after 15 minutes.
- **Insurance** pays half the **hull** value (modules aren't covered). The Patrol Frigate
  (worth 200,000 cr) pays 100,000; the free corvette is worth nothing.
- **Free corvette** (always available if you don't own one): full civilian fit (2× Civilian
  Autocannon, Civilian Shield Booster, Civilian Afterburner, Civilian Armor Repairer), no
  drone bay.
- A new game starts in the **free corvette** only (story overview), with 10,000 cr and an empty
  hangar. Everything else is earned (intro arc rewards, bounties, loot, the market).

## Systems, warp and generated sites (step 7)
- Four hand-made systems (`data/systems/galaxy_data.gd`): **Haven** (danger 1, home, the only
  station), **Ember** (2), **Thornwall** (3), **Deadreach** (4). Gates: Haven–Ember, and a
  loop Ember–Thornwall–Deadreach. Systems are ~120 km across. F10 shows the map.
- **Warp** (EVE): the ship aligns (75% speed, facing the target), then warps at up to
  15 km/s and lands at the chosen distance. Minimum warp 10 km. Ships in warp can't be locked;
  weapons switch off. Wingmen warp with you; drones within 5 km are scooped automatically,
  others are lost.
- **Warp To** follows the Orbit pattern: click the menu line / Warp button / S+click for the
  default, hover the menu line for a one-off distance, right-click the Warp button to set it.
- **Gates**: Jump (Selected Item / menu / D+click) within 2.5 km, or it flies there first.
  You arrive at the matching gate with your wingmen.
- **Generated sites**: each system keeps 2 Raider sites at random spots (15+ km from gates and
  stations). A site is empty until you come within 10 km, then wave 1 spawns. Danger sets the waves: L1 2+2, L2 2+3, L3 3+3+2, L4 3+4+3. A cleared site
  disappears after 60 s and a new one appears elsewhere.
- Dying anywhere wakes you up docked at Haven. Wrecks stay in their system for the session.
- **Overview tabs**: General (default), Combat, Travel, All. **Grid**: ships, drones, wrecks and
  asteroids are only visible within 30 km; stations, gates and sites always are.

## Market, bounties and loot (step 8)
- **Market** (station screen → Market): buy and sell ships, modules, drones and ammo (lots of
  100). Prices drift ±3% every 2 minutes, never more than ±10% from base (shown next to each
  price). Selling pays 75%. Civilian modules and the free corvette can't be sold. Sell any ship
  except the one you're in; its fit, drones and cargo go to the hangar.
- **Hulls**: Patrol Frigate 400k (3/3/2), **Striker** 925k (fast attack, 3/2/2, no drones),
  **Warden** 2.45M (destroyer, 4/3/3, 10 drones / 3 out). Bought hulls arrive empty.
- New modules: Light Afterburner (+75%), Small Armor Repairer.
- **Bounties**: 4,000 cr per Raider at danger 1 (×1.6 / ×2.4 / ×3.5 at danger 2/3/4), paid
  only for kills by you, your drones or wingmen.
- **Loot**: Raider wrecks may hold ammo and modules (loot table in `data/enemies/raider.tres`);
  higher danger = better odds and bigger stacks. Loot them like your own wreck.

## Faction standing (step 9, revised to the design docs)
- Two factions (v1 spec): **Concord Authority** (runs Haven Station, the law) and **Red Tithe**
  (the pirates). The table in `scripts/core/factions.gd` holds rivals and colours and is built
  for 4+ factions. Standing -10..+10, shown on the station screen. No crime / security status.
- Every standing change has its own weight (`Factions.EVENTS`). Killing Tithe ships raises
  Concord standing and costs the Tithe **almost nothing** at low danger (100 danger-1 kills:
  Concord ~+6.3, Tithe ~-0.95), so the Act 1 Tithe path stays open.
- Haven's hauler and M2's convoy are Concord civilians: shooting one with your own weapons is one
  **incident, -1.0 Concord** (hits and a kill within 60 s = one incident; drones and wingmen never
  count), floored at -5.
- Concord standing: market prices up to 5% better at +10 (worse when negative); **wingmen cost
  25,000 cr** (3% cheaper per point) and refuse to sign on while it's negative. Nothing else is ever refused: market, Reyne, the arc
  and jobs work at any standing (jobs pay Concord back, +0.1 each).
- Old saves migrate (Haven Authority -> Concord, Ashen Raiders -> Red Tithe).

## Intro arc "Static" (step 10)
Design: [docs/design/intro-arc-static.md](docs/design/intro-arc-static.md) (built values in it).
- **Lt. Tomas Reyne** offers the arc on the station screen (Briefing / Accept). It's optional and
  resumable; one mission at a time. The gold line top-left is your current objective.
- Five missions: Patrol Duty (Haven), Raiders at the Gate (Haven, Ember gate), Hired Guns (Ember),
  The Salvage Crew (the precursor wreck in Thornwall), Debrief. Rewards are paid when you dock.
- **Comms panel** (left): briefings, mid-mission lines and Tithe chatter, with a placeholder
  portrait. **Tutorial tips** show once each; turn them off on a tip or on the station screen.
- **Death:** the mission resets to its last completed objective and the site is rebuilt.
- **Quest items** (the Precursor Data Core): can't be sold, take no cargo space, and are never
  destroyed. Die with one and it drops in a **secure container** guarded by Tithe ships
  ("Recover ..." objective). After two failed recoveries, Reyne sends a free Concord escort.
- Mission data: `data/missions/intro_static/*.tres` (edit in the Godot inspector). Runtime:
  `scripts/world/mission_runner.gd`, `scripts/space/mission_site.gd`.
- New enemy types: Rogue Patrol Drone and Tithe Heavy. New module: Light Drone Bay (mid slot).

## Data for later versions (roadmap)
- **v2 step 1 (build 13.1): damage types, hull bonuses, range.**
  - Autocannons deal **kinetic**, lasers and drone blasters **EM**. Shields are weak to EM, armor to
    kinetic (`resist_type_offset` in balance.tres; `ShipHull.resist(layer, type)`). Hover the HUD
    shield/armor labels for kinetic/EM resists.
  - **Hull role bonuses** (`ShipHull.bonuses`, listed in the market tooltip): Patrol Frigate
    +10% autocannon / +50% drone damage and the fastest player hull (400 m/s); Striker +10% laser
    damage / +60% laser tracking, weak tank; Warden +10 points resists, light drones only.
  - **Range matters:** autocannons are short-range (optimal 900 m, falloff 2 km), lasers reach
    (3 km + 1.2 km) but track poorly up close. Fight head-on with autocannons; keep range with
    lasers. Raiders close in, Tithe Heavies hold at laser range.
- **Ambient slice, build 14.1: traffic you can see.** Civilian haulers fly their routes (Haven
  Station → gate → Ember → back; rarely on to Thornwall), undocking, warping, jumping gates and
  docking. A Concord patrol (2–3 Patrol Frigates) cycles the gates (and station) of Haven and of
  Ember. Real ships in the current system only, capped at `ambient_cap` (8); arrivals over the cap
  wait. New **Traffic** overview tab (light blue); traffic never shows on Combat. Haulers and patrols
  are civilians under the 12.4 incident rule. Patrols carry their own `ambient` flag, not `friendly`,
  so their kills never pay you. No combat between them yet, and no world tick: other systems keep
  nothing until 14.2. Actor data: `data/ambient/`; manager: `scripts/world/ambient.gd`.
- Hulls have an **acquisition** field (buy / build / both); the market only sells buyable hulls.
- Story state will live on the pilot (the save profile), never on a ship.

## Playtest build (12.3)
- **F9** (or "Feedback" on the station screen): screenshot + note + game state into `user://feedback/<date_time>/`. Pauses the game while open.
- **Telemetry:** `user://telemetry/session_<date_time>.jsonl`, one JSON event per line (deaths, missions, credits every minute, pursuit encounters and escapes...). Local only.
- **Pack report for sending** (in the feedback window): zips telemetry + feedback + save into `user://playtest_report_<date>.zip`.
- `user://` is `%APPDATA%\Godot\app_userdata\Space Game` on Windows, `~/.local/share/godot/app_userdata/Space Game` on Linux.
- Exports: `export_presets.cfg` (Windows, Linux; tests and docs excluded). `godot --headless --export-release "Windows Desktop" out/SpaceGame.exe`.

## Tests
    godot --headless --path . -s res://tests/test_movement.gd
    godot --headless --path . -s res://tests/test_combat.gd
    godot --headless --path . -s res://tests/test_ai.gd
    godot --headless --path . -s res://tests/test_fitting.gd
    godot --headless --path . -s res://tests/test_drones.gd
    godot --headless --path . -s res://tests/test_station.gd
    godot --headless --path . -s res://tests/test_travel.gd
    godot --headless --path . -s res://tests/test_market.gd
    godot --headless --path . -s res://tests/test_standing.gd
    godot --headless --path . res://tests/arc_scenario.tscn     # the whole intro arc, end to end
    godot --headless --path . res://tests/pursuit_scenario.tscn # Red Tithe pursuit (step 12)
    godot --headless --path . res://tests/playtest_scenario.tscn # telemetry, F9 feedback, report zip
    godot --headless --fixed-fps 60 --path . res://tests/civilian_scenario.tscn -- runs=6  # Concord civilian incidents; M2 + Ember site bots with traffic in the fight
    godot --headless --fixed-fps 60 --path . res://tests/ambient_scenario.tscn -- minutes=8  # ambient traffic: routes, gates, patrols, cap, Traffic tab
    godot --headless --path . -s res://tests/probe_arc.gd       # arc balance probe (prints, no pass/fail)

## Layout
    data/hulls/       ShipHull resources (.tres)
    data/modules/     Module resources (weapons, propulsion, booster, passives)
    data/enemies/     EnemyData resources (NPC hull + fit + behaviour)
    data/drones/      DroneData resources
    data/charges/     Ammo (ChargeData)
    data/systems/     Galaxy: systems, gates, belts, site tables
    data/missions/    Story arcs and missions (MissionData resources)
    data/items/       Quest items
    data/wingmen/     Hireable wingmen (EnemyData format)
    scenes/main.tscn  Entry scene (SystemView)
    scripts/core/     Input bindings, formatting, PlayerProfile (save/load, trading,
                      standings), Market, Factions
    scripts/data/     Resource classes
    scripts/space/    SpaceObject, Ship (orders, movement, targeting, damage), ShipModule,
                      Combat (formulas), Fitting (rules), Hangar, EnemyAI, CompanionAI
                      (drones + wingmen), CombatSite, Wreck, Stargate,
                      PatrolAI, OrbitAI
    scripts/world/    SystemView, camera, starfield, order overlay, combat effects
    scripts/ui/       HUD (overview, selected item, ship status, context menu), fitting window, station window, market, star map
    tests/            Headless tests

Art is placeholder vector shapes. Setting `sprite` on any SpaceObject draws a texture
instead (textures should face +X).
