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

## v2.5 — Ambient layer (draft, 2026-12-04)
Draft from the ambient-layer proposal, reviewed against build 13.1 (decision log 2026-12-04). Not a build target until accepted. Tunables in `data/balance.tres`.

**Goal:** the world has its own actors with their own reasons; what they do leaves visible traces and changes the player's decisions. Danger levels stay fixed; this layer adds a bounded modifier on top and no new activity.

**Rules**
- Simulate only what the player can see or what changes a decision. Systems other than the current one are numbers, never ships.
- Every price movement and spawn change has a cause the player could find.
- Danger 0 stays fully safe at any pressure: no raids, no hostile spawns at undock.
- Player weapons on an ambient civilian are a civilian incident (rule built in 12.4); NPC fire never is.

**Order (split by what each part needs)**
1. **After v2 step 4 (raids exist):**
   - **World save:** a `world` section in the save file, written at dock (pressure, persistent wrecks, off-system heat). Old saves migrate; they are not discarded.
   - **Part C, system pressure:** one Tithe ↔ Concord value per system (−1…+1, per-system default), moved by NPC outcomes and player actions, drifting back to the default, clamped. Changes ambient spawn mix, raid frequency and hauler survival within bounds; never the danger level. Pressure feeds site composition through `balance.tres` and is an input to the bot sims.
   - **Part D, visible traces:** comms chatter by system state; distress calls (an ambient ship under attack near the player becomes a short optional site); persistent wrecks from off-system fights (saved, lootable, never own-wreck rules); band −2 scouts visible at a gate before the alert (the countdown stays).
   - **Time while docked:** docking advances the world by a fixed, capped catch-up (deterministic; same pattern as pursuit heat catching up when you return).
2. **After v2 step 8 (Hearthstone gives a second station):**
   - **Part A, ambient traffic:** Concord patrols (new allied behaviour), civilian haulers (Haven's waypoint hauler plus NPC warp and gate jumps), Tithe raider groups hunting haulers and miners in danger 1+ (existing enemy AI pointed at NPC targets), Free Reach barges. Real ships in the current system, capped per system; elsewhere a record (route position, cargo, health) advanced per tick, encounters resolved by a roll weighted by pressure.
   - **Part B, causal ore prices:** a market per station (today there's one global market); ore price = base × f(stock vs target), clamped, through the market's per-item price lookup. Miners add stock, haulers move it, raider kills remove it. Other items keep v1 drift. Stations are never self-sufficient, so the player has a role.
3. **Later (after supply/demand and crime, v3+): Part E.** Reyne jobs named after real events; multi-phase dynamic events triggered by simulation state, length set by participation, results written back into pressure and stock. Each event needs something normal jobs don't have.

**Pass criteria (numbers after telemetry)**
- Perception (human): in 30 min at danger 1–2, the player sees N ambient events they didn't cause.
- Causality (bots): clearing raiders in a system lowers its ore price and raider share; ignoring it does the reverse.
- Safety: danger 0 never shows hostile spawns at undock at any pressure; raid alerts still beat the slowest hull's warp-out.
- Income: net income per hour still rises with danger at every pressure value.
- Performance: the per-system actor cap keeps frame time in budget in the largest fight.

**Risks:** invisible simulation (cut what can't be seen or acted on); ambient ships cluttering combat (overview filters, the civilian bot check); pressure snowballing (drift-back and clamps, measured); balance drift from spawn-mix changes (small effects first, re-measure); scope (A–D are one slice, E waits).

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
