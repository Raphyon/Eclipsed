# Space Game — Ambient Layer (roadmap proposal)

Status: **proposal 2026-12-03, for Claude Code review.** Not a build target. Nothing here changes `design/v1-design-spec.md` or `design/v2-design-spec.md` until it has been reviewed and accepted into `design/roadmap.md`. All tunables go in `data/balance.tres`.

## Problem
The universe feels dead because it exists only for the player. Sites spawn for the player, enemies exist to be shot, pursuit hunts only the player, and price drift is random noise. Nothing happens without the player, and nothing has a cause.

## Goal
The world has its own actors with their own reasons. What they do leaves visible traces and changes the player's decisions. Inspiration: X4 (factions and economy acting on their own) and Star Citizen (multi-phase dynamic events whose length depends on participation).

## Guiding rules
1. **Simulate only what the player can see or what changes a decision.** Off-grid activity is abstract numbers, never real ships.
2. **Danger levels stay fixed.** All v1/v2 balance hangs on them. Variation goes on top as a bounded modifier (pressure, below).
3. **Every price movement and spawn change has a cause** the player could, in principle, find.
4. **No new pillar.** This layer feeds existing features (combat, pursuit, Reyne jobs, ore market); it does not add a new activity.

## Proposed placement
Its own slice, **after v2 step 4** (Tithe raids exist, so there is something for the world to do). Not merged into v2's 10 steps. Working name: **v2.5 Ambient layer**. Later parts (events) wait for the supply/demand simulation and crime (v3+).

## Part A — Ambient traffic (v2.5)
- **Actor types:** Concord patrol, civilian hauler (reuse the M2 hauler), Tithe raider group. Free Reach miner barge once the Cinder Belt exists (v2 step 8).
- **Each actor has a job and a route:** haulers run station → gate → station; patrols cycle gates in danger 0–2; raiders hunt haulers and miners in danger 1+.
- **On-grid:** a real ship using existing AI. **Off-grid:** a record (position on route, cargo, health) advanced on a tick. Off-grid encounters (raider meets hauler) resolve by a simple roll, weighted by system pressure, and leave a wreck.
- **Concord response interaction:** ambient civilians count as civilians for the roadmap's Concord response rule. Player fire on them in policed space triggers it; NPC fire never does.
- **Budget:** cap the number of on-grid actors per system (tunable) to keep combat readable and performance flat.

## Part B — Causal ore prices (v2.5, uses the v2 ore market)
- Replace random drift **for ore** with stock per station: Free Reach / ambient miners add stock, haulers move it, Tithe kills of haulers/miners remove it.
- Price = base × f(stock vs target stock), clamped (tunable min/max multiplier). Drift for everything else stays as in v1 until the supply/demand simulation.
- **Player levers:** killing raiders in a system raises hauler survival → stock recovers → prices normalise. Delivering ore to a short station pays more.
- Leave gaps on purpose: stations should never be fully self-sufficient, or the player has no role.

## Part C — System pressure (v2.5)
- One value per system: Tithe vs Concord pressure, range e.g. −1…+1, starting at a per-system default.
- **Moved by:** NPC outcomes (haulers lost, raiders killed by patrols) and player actions (Tithe kills, Jory jobs, convoy losses).
- **Affects, within bounds:** ambient spawn mix (more raiders vs more patrols), raid frequency, hauler survival roll. It **never** changes the system's danger level, and danger 0 stays fully safe (no raids, no hostile spawns at undock) whatever the pressure.
- Slowly drifts back toward the default, so neglect has a cost but no permanent collapse.

## Part D — Visible traces (cheap, any time after Part A)
- **Comms chatter** by system state (patrol check-ins, hauler distress, Tithe taunts when pressure is high).
- **Distress calls:** an ambient hauler under attack on/near the player's grid becomes a short optional site.
- **Persistent wrecks** from off-grid fights stay for a while (tunable) and can be looted; they show where trouble is.
- **Pursuit tells:** band −2 scouts can be seen sitting at a gate before the alert fires (complements the alert; does not replace the countdown).
- **Station traffic** at undock (visual only in danger 0).

## Part E — World-driven jobs and events (later; after supply/demand + crime)
- **Reyne jobs from real events:** generated bounties name the raider group that actually hit a convoy or a station that is actually short.
- **Dynamic events:** multi-phase, system-wide, **triggered by simulation state** (e.g. Tithe pressure above a threshold in Ember for N ticks → Tithe offensive), not started by hand. Phase length depends on player participation. Outcome writes back into pressure and stock.
- **Lesson from Star Citizen:** events must not be existing job templates with a banner on them. Each event needs at least one thing normal jobs don't have (a system-wide state change, a station going offline, a new spawn type for its duration).

## Time while docked (decision needed)
Saves happen only at stations. Options:
1. World ticks only while undocked (simplest; world can feel frozen between sessions).
2. Docking advances the world by a fixed catch-up amount (abstract ticks), capped.
3. Real-time catch-up on load, capped.
Recommendation for review: **option 2**. It's deterministic, testable with bots, and nothing piles up while the game is closed.

## Data structure implications (check against the build)
- Ambient actors need IDs, a faction, a job, a route and an off-grid state, saved with the world state (not on the pilot).
- Station ore stock and system pressure are world state, saved at dock.
- Wrecks need an owner tag (player own-wreck vs ambient) so the v1 own-wreck rules don't apply to ambient wrecks.
- Price model needs a hook so ore can use stock-based pricing while other items keep drift.

## Measurement / pass criteria (draft; numbers after telemetry)
- **Perception test (human playtest):** in a 30-minute session in danger 1–2, the player sees at least N ambient events they didn't cause (traffic, a fight, a wreck, a distress call).
- **Causality test (bots):** a bot that clears raiders in a system for X minutes measurably lowers that system's ore price and raider spawn share; a bot that ignores it sees the reverse.
- **Safety test:** danger 0 never shows hostile spawns at undock at any pressure value; raid alerts still beat the slowest hull's warp-out.
- **Income test:** v1 rule still holds: net income per hour rises with danger at all pressure values.
- **Performance:** on-grid actor cap keeps frame time within budget in the largest fight.

## Risks
- **Invisible simulation is wasted work.** If a feature can't be perceived or acted on, cut it.
- **Ambient ships muddy combat:** cluttered overview, friendly fire, accidental Concord triggers. Needs clear overview filters and the bot check from the Concord response rule.
- **Pressure can snowball** (Tithe wins → more raiders → Tithe wins more). Drift-back and clamps are required; measure.
- **Balance interference:** pressure changes spawn mix, which shifts v1/v2 income tuning. Keep the effect small at first and re-measure.
- **Scope creep.** Parts A–D are one slice. Part E waits.

## Questions for Claude Code review
1. Does the current world/save model support world-level state separate from the pilot, or does that need new code first?
2. Cost of the on-grid/off-grid actor split in the current Godot setup (scene spawning when the player enters a system).
3. Can the existing enemy AI run hauler/patrol jobs, or are these new behaviours?
4. Where does the market's drift live, and how much work is a per-item price-model hook?
5. Is v2.5 (after v2 step 4) the right slot, or does any part fit better elsewhere?
