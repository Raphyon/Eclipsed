# Space Game — Roadmap (v2+)

Status: rough outline, 2026-12-02. Details get decided **after** playing the previous version. Only the v1 spec (`design/v1-design-spec.md`) is a build target. Story: `design/story-overview.md`. Factions: `design/factions-and-characters.md`.

Purpose of this doc for v1: tell Claude Code what is coming so data structures leave room for it (items/market data that mining/trade can plug into; ship definitions that can be "buy", "build" or both; factions and standings that crime can attach to, and that can hold 4+ factions with rival links; damage stored per type even if v1 uses one layer; story state stored on the **pilot**, never on a ship).

## Faction rollout
| Version | Factions |
|---|---|
| v1 | Concord Authority, Red Tithe |
| v2 | + Free Reach Compact (arrives with mining) |
| Later | + Vashti Combine (arrives with industry / Act 2) |

## v1 — Combat
See `design/v1-design-spec.md`. Story: intro arc "Static".

## v2 — Mining + ship building + damage types + Free Reach
- Mining: asteroid belts, ore types, mining modules, cargo/hauling to station.
- Ore use: sell it, or use it to build ships.
- Ships: some are purchase-only, some are build-only.
- Ship building (minimal): fixed recipe per build-only ship (ore types + amounts + maybe credits), built at a station. No blueprints, research or production queues in v2.
- Ore can also be **bought** on the market at a markup over its sell price, so build-only hulls are reachable without mining (mining is the cheap route, not the only one).
- Insurance value of a built ship = its recipe's ore value at base price. Mining your own ore and losing the ship pays out; this matches the "free ship can be destroyed for insurance" rule, and the guard still applies (building takes real time and effort, so it is not a free repeatable source).
- Fitting: add damage types and per-type resists (rigs and stacking still later).
- New enemy types in mining belts, so damage types pay off immediately.
- Free Reach Compact joins: mining colonies, mining/survey jobs from agent "Old Jory" Teague. Standing with them.
- Story: lanternite foreshadowing only (no act). Rare ore scan anomaly and Jory flavour text; finding one also counts toward the Act 1 trigger.

## Ambient slice: after v2 step 1, before mining (builds 14.x)
Accepted 2026-12-04 (decision log "Ambient slice accepted"). Full rules: `design/ambient-layer-proposal.md`. Tunables in `data/balance.tres`.

**Build order:** 14.1 traffic you can see (**built**) · 14.2 world underneath (world tick, records, `world` save section + migration, catch-up on dock) · 14.3 raiders (targeting, patrols vs raiders, bounty rules, commit + alert + cooldown) · 14.4 traces (wrecks, distress, chatter, scouts at gates, Haven station traffic) · 14.5 pressure (then the world-session perception / causality / income runs).

**Goal:** NPCs with their own jobs move through the systems, fight, die and leave traces whether the player is there or not. Danger levels stay fixed; danger 0 stays safe at any pressure; no new activity.

**In this slice**
- **Part A, ambient actors:** civilian haulers (danger 0–3), Concord patrols (0–2), Tithe raider groups (2–4); pursuit scouts unchanged. The current system is real ships (cap 8); other systems are records on a world tick, with encounters resolved by weighted rolls. Destroyed actors respawn at home.
- **Part C-lite, system pressure:** Tithe ↔ Concord per system (Haven fixed +1, Ember 0, Thornwall −0.4, Deadreach −0.8), bounded effect on spawn mix and rolls, drifting back to the default. Never changes danger, sites, pursuit or pay.
- **Part D, visible traces:** gate traffic, ambient fights, distress calls (real ships far away in your system), persistent wrecks saved with the world, chatter, scouts visible at gates before the alert, station traffic at Haven.
- **Player rules:** last-hit bounties from the player, drones and wingmen only; patrols have their own flag and never pay you. Raider groups target haulers first and switch to the player only if shot or if the player is the nearest valid target within `ambient_aggro_range`; the alert + countdown fires when a group commits to the player, from far enough away that it beats the slowest hull, with `ambient_alert_cooldown` (5 min per system) against spam. Patrol last-hit farm fallback: a raider a patrol has hit pays the player nothing (flag, not a tally). Ambient haulers and patrols are civilians under the 12.4 incident rule. "Traffic" overview tab.
- **World save:** a `world` section in the save file, written at dock; 12.4 and 13.1 saves migrate. Docking advances the world by capped catch-up ticks.

**Required tests:** a 30-minute world-session bot scenario plus ambient telemetry events (the only perception check without outside players); the civilian scenario with haulers and patrols in the fight, confirming wingmen and drones never start fights; a patrol last-hit farm session (optimal bot shadowing patrols in Ember) compared with Ember sites' net/h; ambient alert timing; hours-to-Warden within ±15% of 14.1.1's 2.80 h lazy (optimal 1.30 h) (`ambient_bounty_scale` first if not).

**After it passes:** a new playtest build (12.4 isn't patched). Then v2 step 2 (mining).

**Later parts:** Part B (causal ore prices) after Hearthstone gives a second station and per-station markets; Part E (world-driven jobs and events) after supply/demand and crime.

## v3 — Crime + Act 1
- Crime/security status: policed space, outlaw path, pirate havens, a way back (bribes, amnesty contracts).
- Lantern Act 1 ("Signal"): the Lantern wakes and opens new space. Concord and Red Tithe paths; ends with Old Jory (Free Reach) finding that lanternite carries the signal. Written in `design/story-overview.md`, using only pillars that exist by v3.
- Act 1 trigger is in-game (standing, a static-ore anomaly, or a precursor wreck scan), not the patch itself. Existing saves that already qualify get it on next dock.
- Fennick Lowe's Act 1 contact resets negative Tithe standing to neutral, so the Tithe path is always open.
- OPEN: what crimes exist without trade/smuggling? Attacking neutrals/police, mining restricted belts, others?

### Concord response (law enforcement in policed space)
Decided 2026-12-03 from a v1 playtest (shooting the M2 civilian hauler crashed Concord standing per hit). Built with the crime system, not in v1. Answers the OPEN above: attacking civilians in policed space is a crime.
- **Scope:** policed space. Starts as danger 0 (Haven); later policed space = danger ≤ X (see `design/balance-and-pursuit.md` §5).
- **Trigger:** only the player's own weapons damaging a civilian. Drones, wingmen and splash damage never trigger it.
- **Warning first:** first hit → Concord warning on comms. A second hit within ~30 s, or destroying a civilian → response fleet.
- **Response fleet:** warps in 5–10 s after the trigger. Immune to damage, infinite tracking and range against the offender only. Each volley deals ~40% of the target's **max EHP**, ignoring resists and reps, so any ship dies in 2–3 volleys regardless of fit or tank (percentage, not a fixed number, so it holds for future hulls). Not escapable: warping out doesn't save you. 2–3 volleys, not one, so the death is readable.
- **Standing:** a fixed penalty per incident (start −1.0, in `data/balance.tres`), not per hit. Floored so Reyne and story missions can never be locked out.
- **After the kill:** the fleet leaves and Concord stops being hostile. No undock death loop. Lasting cost = ship loss + standing (+ security status once it exists).
- **Dialogue:** Concord warning, fleet incoming, kill confirmation; optional Reyne comment on next dock.
- **Check:** mission fights near civilians (e.g. M2's convoy) must not trigger it through accidental fire in normal play. Verify with the bots.

## Later (unordered)
Trade and smuggling (incl. the lanternite embargo side thread), full industry (blueprints, research, module manufacturing), Vashti Combine, supply-demand economy simulation, rigs and stacking penalties, Lantern Acts 2–3, a buildable/purchasable hazard-rated hull for Act 3 (not story-locked).

## Last (after Vashti exists)
Lantern Act 4 (finale: `design/story-finale.md`) and the Choir epilogue.
