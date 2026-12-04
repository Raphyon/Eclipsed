# Space Game — v1 Design Spec

Status: locked 2026-12-02; amended 2026-12-03 (system danger levels, optional pursuit, balance data file, start state; standings wording corrected to match the build). Decision history: `design/decision-log.md`. This is the build target. Anything not in here is **out of v1**.

## Principle
Narrow scope. Perfect one feature at a time. Combat is the only pillar in v1.
All tunable numbers (bounties and multipliers, standing weights, site waves, insurance and sell rates, price drift, wingman fees, warp and grid values, rewards) live in **`data/balance.tres`**. No magic numbers in code.

## Core loop
Undock → warp to a generated combat site → fight (orders + fitting + drones) → loot and bounty → dock, save, refit or buy a better hull → push into harder sites.

## Fixed decisions
| Area | v1 decision |
|---|---|
| Players | Single-player |
| Engine | Godot, desktop (full rewrite; old project is reference only) |
| View | 2D top-down, sprites (current art spec applies) |
| Control | EVE-style orders: approach, orbit, keep at range, lock target, activate modules |
| Your force | Your own ship + drones. Hired wingmen attack whatever you target (no separate orders) |
| Death | Ship and cargo lost |
| Start | A new game starts with **10,000 credits and an empty hangar** (no starter frigate). The free corvette is the player's ship (see Recovery) |
| Recovery | A free corvette fitted with civilian modules is always available; insurance pays 50% of the hull value on other hulls |
| Saves | Only when docked |
| Progression | Ships and modules (money is the progression) |
| Economy | Base prices with small drift. No supply/demand simulation in v1 |
| World | 3–5 hand-made systems linked by gates; combat sites, spawns and missions generated. Each system has a fixed **danger level** (see below) |
| Factions | Standing only, no crime/security status. Two factions: **Concord Authority** (law, mission giver) and **Red Tithe** (pirates, main enemy). See `design/factions-and-characters.md` |
| Story | Intro arc "Static" (5 missions) that teaches combat. Agent: Lt. Tomas Reyne (Concord). See `design/intro-arc-static.md`. Full Lantern campaign later |

## v1 content budget
- 3–5 systems
- 3 hulls (+ free corvette)
- ~12 modules
- 3 enemy types
- Drones: 1–2 types
- 2 factions (Concord, Red Tithe); 1 character portrait (Lt. Reyne); 1 precursor wreck site for the intro arc

## Fitting (core first)
In v1: high/mid/low slots, power grid + CPU, capacitor, a single resist layer, ammo/charges.
Later: damage types and per-type resists, rigs, stacking penalties.

## Ship loss and insurance
- Free corvette: hull and civilian modules are worthless (value 0, cannot be sold or insured).
- Insurance: pays **50% of the hull's base value**. Fitted modules, ammo, drones and cargo are **not** insured. Modules are the real risk of losing a ship, which keeps fitting choices meaningful.
- Own wreck: the player can loot their own wreck. Each fitted module, drone and cargo stack has a **50% chance** to survive in the wreck; the rest is destroyed. Enemies may loot it first if the player is slow.
- Result: payout + recovered value is always below 100% of the loss on a bought ship (max ~50% hull + ~50% of fittings on average).
- Intended feature: a ship obtained for free (e.g. reward, loot) can be destroyed for its insurance payout.
- Guard: no repeatable source of free insurable ships. Every free ship source must be one-time or rare, or this becomes unlimited money.

## Faction standing (v1 rules)
- One standing value per faction. **Standings are not linked** (corrected 2026-12-03 to match the build): there is no rule that a gain with one faction automatically costs another. Instead every action carries its own weight per faction — e.g. a Tithe kill gives Concord + and Tithe −.
- Every standing change has its own weight (kill by danger level, mission reward; a civilian incident is a fixed −1.0 Concord, see decision log 2026-12-03). Low-level Tithe kills give Concord standing but cost only a little Tithe standing. The Tithe path in Act 1 (v3) stays open regardless (Fennick Lowe resets negative Tithe standing). See `design/story-overview.md`.
- Data model must support 4+ factions (see `design/roadmap.md`). Rival pairs (Concord ↔ Red Tithe, Free Reach ↔ Vashti) are story data for the finale, not a standing mechanic.

## System danger level (v1)
- Every system has a fixed integer danger level. It sets site difficulty and rewards, standing weights for kills, and (if pursuit is built) where hunters may spawn.
- **Haven = 0, Ember = 2, Thornwall = 3, Deadreach = 4.** Danger 0 uses the build's former danger-1 values; nothing else shifts.
- Haven is the safe zone: no pursuit, no hunters, no hostile spawns at or near the station/undock. Instanced mission sites and player-chosen generated sites are allowed; generated sites keep a minimum distance from the station.
- Danger 0 must always exist next to the player's home station, so a fresh corvette always has a way out.
- Net income per hour must rise with danger.
- Details and starting values: `design/balance-and-pursuit.md`.

## Faction pursuit (in v1 as a minimal slice, decided 2026-12-03)
- Low standing makes a faction hunt the player. Intensity = standing band × system danger.
- v1 (built in step 12, build 12.1): Red Tithe only, band −2 scouts only, danger 2+ systems, an in-system alert and countdown before hunters land, no tackle, slow standing decay, and no spawns in danger 0 or on undock. Band −5 squads, band −8 named hunters, tackle and paid standing reduction come later.
- Rules: `design/balance-and-pursuit.md`.

## Out of v1 (do not build)
Mining, industry, trade/hauling, smuggling, supply/demand simulation, crime/security status, the full Lantern campaign, Free Reach and Vashti factions, advanced fitting depth, multiplayer.

## Order of build (one feature perfected at a time)
1. Ship movement + orders in one empty system
2. Targeting, weapons, capacitor, single resist layer
3. Enemy AI (1 type) → combat site
4. Fitting screen + slots/power/CPU
5. Drones, then wingmen
6. Docking, save, ship loss + free corvette + insurance + own-wreck loot
7. Gates + 3–5 systems (with danger levels), generated sites
8. Market (static prices + drift), loot, bounties
9. Faction standing
10. Intro story arc (`design/intro-arc-static.md`)
10a. Consolidate all tunable numbers into `data/balance.tres`; then apply the bounty and arc-reward changes there; then measure the build with lazy/optimal bot sims (`design/balance-and-pursuit.md`) — built 2026-12-03, see decision log status
11. Generated repeatable missions (Reyne's bounty jobs after the arc) — built 2026-12-03, `design/reyne-jobs.md`
12. Faction pursuit, minimal slice: band −2 scouts (`design/balance-and-pursuit.md` §9) — built 2026-12-03, build 12.1
