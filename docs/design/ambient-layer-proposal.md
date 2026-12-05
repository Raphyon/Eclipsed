# Space Game — Ambient Layer ("Living Space")

Status: **accepted 2026-12-04** with the user's calls on Claude Code's review (decision log 2026-12-04, "Ambient slice accepted"). Replaces the 2026-12-03 version (v2.5) and the first 2026-12-04 revision ("v1 step 13"). **Build slot: the ambient slice, after v2 step 1 (build 13.1) and before mining (v2 step 2), built as 14.x.** No v1 spec amendment. All tunables go in `data/balance.tres`.

**Build status:** 14.1 (traffic you can see) built 2026-12-04; see "Built so far" at the end.

## Problem
The universe exists only for the player. Sites spawn when you arrive, enemies wait to be shot, pursuit only hunts you, and price drift is random noise. Nothing happens without the player, and nothing has a cause. More balance tuning doesn't fix that.

## Goal
NPCs with their own jobs move through the systems, meet each other, fight, die and leave traces, whether the player is there or not. The player runs into situations nobody scripted and chooses whether to get involved. Inspiration: X4 (factions acting on their own), EVE (gate traffic, wrecks telling you where trouble is).

## Placement
**Ambient slice: after v2 step 1, before mining.** Built on top of build 13.1 as builds 14.x. Parts A, C-lite and D need nothing from mining. Ore prices (Part B) and world-driven events (Part E) stay later because they need the ore market and the supply/demand simulation.

## Guiding rules
1. **If the player can't see it or act on it, don't simulate it in detail.** Other systems are records and dice rolls, never real ships.
2. **Danger levels stay fixed.** All balance hangs on them. Pressure (Part C) is a small, bounded modifier on top.
3. **Danger 0 stays safe:** no hostile spawns at or near the undock, no raids, at any pressure value.
4. **No new activity.** This feeds what exists: combat, pursuit, Reyne jobs, standings, wrecks/loot.
5. **Every visible event has a cause** the player could find (a raider group, a patrol route, a lost hauler).

## Part A — Ambient actors
**Actor types (reuse existing ships and AI where possible):**
| Actor | Faction | Job | Where |
|---|---|---|---|
| Civilian hauler | Concord (civilian) | Haven Station → gate → next system → back | Danger 0–3 (rare in 3) |
| Concord patrol (2–3 ships) | Concord | Cycle gates, engage Tithe | Danger 0–2 |
| Tithe raider group (2–4 ships) | Red Tithe | Roam, hunt haulers, camp gates briefly | Danger 2–4 |
| Tithe scout pair (existing band −2 scouts) | Red Tithe | Pursuit only (step 12), unchanged | Danger 2+ |

Later actors (not this slice): Free Reach miner barges (v2, Cinder Belt), Vashti traders.

**Model: per system (call 2).**
- **Current system:** every ambient actor in it is a real ship using the game's AI, capped at **8** ambient ships (tunable). Over the cap, extra actors wait as records at the system's edge or gate.
- **Other systems:** a record (ID, faction, job, route, position on route, health, cargo flag) advanced on a world tick.
- **Jumping:** when you enter a system, its records spawn as ships at their positions; when you leave, its ships turn back into records with their current health. An actor taking a gate despawns there and its record moves to the next system.
- A fight far away in your own system is real ships, not a record.

**Encounters between records:** two hostile records sharing a route segment or gate resolve with a weighted roll (group strength × system pressure). The outcome updates both records (destroyed / damaged / fled) and leaves a **wreck** at that spot (Part D).

**Respawn:** destroyed actors are replaced at their home (Haven for Concord, a Tithe spawn point in danger 3–4) after a tunable delay, so traffic never dies out permanently.

**AI work:** haulers extend Haven's waypoint hauler; raider groups need enemy AI that picks targets by faction (today it only looks for the player on its own); Concord patrols are a new allied behaviour.

## Part C-lite — System pressure
- One value per system, Tithe ↔ Concord, −1…+1, per-system default: **Haven fixed at +1** (never moves, call 4), Ember 0, Thornwall −0.4, Deadreach −0.8.
- **Moved by:** outcomes between records (hauler lost, raiders killed by a patrol), and the player's Tithe kills and lost/escorted haulers.
- **Affects (bounded):** ambient spawn mix (raider groups vs patrols), record encounter roll weights, how often haulers attempt the route.
- **Never** changes danger level, site generation, pursuit rules or pay rates.
- Drifts back toward the default over time (tunable), so nothing collapses permanently.

## Part D — Visible traces
This is the part that makes it feel alive. If budget runs short, D ships before C.
- **Gate traffic:** haulers and patrols jumping in and out of gates the player is near.
- **Ambient fights:** a patrol engaging raiders, or raiders on a hauler, that the player warps into. The player can join, ignore or leave.
- **Distress calls:** an ambient hauler under attack in the player's system sends a comms call and becomes a temporary beacon. The fight is real ships far away: warp in time and you're in it; arrive late and you find the wreck.
- **Persistent wrecks** from ambient fights stay for a tunable time (start: 20 min), are saved with the world, show on the overview and can be looted. They tell the player where trouble was.
- **Comms chatter** keyed to what's actually happening: patrol check-ins, hauler arrival/departure, distress, Tithe taunts when pressure is low. Short lines, rate-limited.
- **Pursuit tell:** band −2 scouts can be seen sitting at a gate before the alert fires (adds to the countdown, doesn't replace it).
- **Station traffic** at Haven's undock: visual only.

## Rules the player will hit
- **Bounties (call 3):** no damage tally. The last-hit rule stays, but only hits from the player, their drones and their wingmen count. Concord patrols get their **own flag** (not "friendly" like the M2 convoy) and never pay you; a raider killed by a patrol pays nothing. Player-side kills count as Tithe kills (standing and heat) on the existing formula.
- **Patrol last-hit farm (follow-up 2026-12-04):** last-hit bounties let a player shadow patrols and take kills for little risk. Measured by a required test (below). **Fallback if the farm beats Ember sites:** a raider that a patrol has hit at all pays the player nothing (a `hit_by_patrol` flag on the raider, set on the patrol's first hit; not a damage tally).
- **Ambient raider targeting and alert (follow-up 2026-12-04, replaces call 5's range trigger):**
  - Raider groups target **haulers first**.
  - A group switches to the player only if (a) the player shoots one of its ships, or (b) the player is the nearest valid target and within `ambient_aggro_range`.
  - The alert + countdown fires when a group **commits** to the player, not when it comes in range. A group only commits through (b) from far enough away that the countdown beats the slowest hull's warp-out: `ambient_aggro_range` ≥ group speed × countdown, and the countdown > the slowest hull's warp-out (checked by test).
  - Through (a) the player chose the fight: the alert still fires, but the warp-out guarantee doesn't apply (the group is already in weapon range). *(Confirmed by the user 2026-12-04.)*
  - **`ambient_alert_cooldown`** per system (start 5 min) is a backstop against alert spam. *(Confirmed by the user 2026-12-04:)* during the cooldown, other groups in that system don't commit to the player through (b), so no group attacks without an alert; (a) still applies.
- **Concord incidents:** ambient haulers and patrols are civilians under the 12.4 rule (own weapons only, −1.0 per incident, floor −5). NPC fire never counts.
- **Wreck looting:** any ambient wreck can be looted without a standing cost. Flag for v3 crime (looting civilian wrecks in policed space may become a crime).
- **Wingmen and drones** only attack what the player locks; they never start fights with ambient ships on their own.
- **Overview:** new "Traffic" tab; ambient neutrals/friendlies stay off the Combat tab so locking stays clean.

## Time while docked
Saves happen only at stations. **Docking advances the world by a fixed number of catch-up ticks (capped)**, run on the same world tick. It's deterministic, the bots can test it, and nothing piles up while the game is closed. The world only ticks in real time while undocked.

## Data and save (call 6)
- A **`world` section in the save file**, written at dock: ambient actor records, system pressure, ambient wrecks. Never on the pilot or a ship.
- **Migration:** 12.4 saves (and 13.1) load; a missing world section starts from the defaults. Saves are not discarded.
- Wrecks carry an owner tag (player / ambient) so own-wreck rules don't apply to ambient wrecks (the flag already exists).
- Actor definitions (faction, ships, job, route, home) as resources in `data/ambient/`.

## Interference with existing balance (must measure)
- **Extra income:** ambient raider bounties and wrecks are new money. Rule: net income per hour still rises with danger, and lazy-bot hours-to-Warden stays within ±15% of **14.1.1's 2.80 h** (optimal 1.30 h; replaced 13.1's 2.8 h, decision log 2026-12-05 "Build 14.1.1"). If not, cut `ambient_bounty_scale` (start 0.5) before touching anything else.
- **Faster Tithe standing loss** → pursuit sooner. Re-check kills-to-−2.
- **Raid alert vs slowest hull:** see the ambient raider targeting and alert rule.
- **Accidental Concord incidents:** re-run `tests/civilian_scenario.tscn` with ambient traffic (haulers and patrols) in the fight during M2 and a generated site. Target: 0 incidents for lazy and optimal bots, and wingmen and drones never start a fight with an ambient ship.

## Tests (required, call 7)
There are no outside players for this slice, so these are the only perception check:
- **World-session bot scenario (new):** 30-minute bot sessions in Ember/Thornwall with the world running.
- **Ambient telemetry events (new):** every ambient event that reaches the player's system, overview or comms is logged.
- **Patrol last-hit farm (new):** an optimal-bot world session that follows patrols in Ember and only takes last hits. Compare its net ISK/h with Ember sites (same bot). If the farm pays more, apply the `hit_by_patrol` fallback and re-measure.
- **Ambient alert timing (new):** every commit through (b) happens from at least speed × countdown away, every alert beats the slowest hull's warp-out, and no group commits without an alert; alerts per system respect `ambient_alert_cooldown`.

## Pass criteria
- **Perception (measurable):** in a 30-minute bot session in Ember/Thornwall, ≥ 6 ambient events the player didn't cause, of ≥ 3 different kinds (traffic, fight, distress, wreck, chatter), counted from telemetry.
- **Perception (human, when available):** after 30 minutes, the player can name 3 things that happened without them.
- **Causality (bots):** a bot that clears raiders in Ember for 20 minutes measurably raises Ember's pressure and hauler traffic; a bot that ignores Ember sees the reverse.
- **Safety:** danger 0 never shows hostile ships at undock at any pressure value.
- **Performance:** frame time stays within budget with the cap of 8 reached during a fight.
- **Balance:** the income, standing and civilian checks above.

## Playtest (call 8)
After 14.x passes, make a **new playtest build** for outside players. 12.4 is not patched.

## Risks
- **Invisible simulation is wasted work.** If a feature can't be seen or acted on, cut it.
- **Clutter:** ambient ships muddy combat. Overview tab and the cap are required, not optional.
- **Snowball** (Tithe wins → more raiders → more Tithe wins). Drift-back and clamps are required; measure.
- **Scope creep:** Part B (ore prices) and Part E (world events) stay out of this slice.

## Later (not this slice)
- **Part B — Causal ore prices (v2, after Hearthstone gives a second station):** station ore stock fed by miners, moved by haulers, removed by Tithe kills; price follows stock, clamped. Needs a market per station (today there is one).
- **Part E — World-driven jobs and events (after supply/demand + crime):** Reyne jobs naming the raider group that actually hit a convoy; multi-phase system events triggered by pressure state, with outcomes written back. Events must change something normal jobs don't (a station offline, a system-wide spawn change).

## Built so far
- **14.1 Traffic you can see (2026-12-04).** Civilian haulers on station-to-station routes (`data/ambient/civilian_hauler.tres`: Haven–Ember–Haven 0.85, Haven–Ember–Thornwall–Ember–Haven 0.15). A system's hauler rate is the summed weight of the route legs through it ÷ `ambient_hauler_interval` (120 s): Haven about every 60 s, Ember about 105 s, Thornwall about 13 min, Deadreach never. In a turnaround system a hauler stops out in space (`ambient_hauler_stop` 20–45 s), then heads back. One Concord patrol (2–3 Patrol Frigates, `data/ambient/concord_patrol.tres`) is based in Haven and one in Ember; each cycles its system's gates (and station), sitting `ambient_patrol_dwell` 30–60 s at each; a destroyed patrol is replaced after `ambient_respawn` (180 s). Only the current system has ships, capped at `ambient_cap` (8); arrivals over the cap wait. Ships carry `Ship.ambient` ("haul"/"patrol"), never `friendly`, so patrol kills pay nothing. Traffic tab on the Overview; never on Combat. Telemetry: `ambient_present`, `ambient_arrive`, `ambient_leave`. **Not yet:** no world tick or records (a system's traffic is generated when you enter it and nothing is kept when you leave; 14.2), no combat between ambient ships (14.3).
- **14.1 tests:** `tests/ambient_scenario.tscn` (8 min each in Haven and Ember: routes through gates and docking, patrols cycling, cap held, nothing hostile within 15 km of the Haven undock, Traffic tab, patrol kill pays nothing). `tests/civilian_scenario.tscn` now parks a hauler and the patrol in the fight in M2 and in generated Ember sites: 16 bot runs (lazy/optimal, with and without wingman + drones), 0 incidents, 0 hits by wingmen or drones on ambient ships.

