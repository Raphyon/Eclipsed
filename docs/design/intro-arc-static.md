# Space Game — Intro Arc "Static" (v1, build step 10)

Status: **built** (step 10), amended 2026-12-03 (tutorial + Reyne's call, harder missions). Mission data: `data/missions/intro_static/*.tres` (edit in the Godot inspector). Build source for step 10 in `design/v1-design-spec.md`. Context: `design/story-overview.md`. Character: Lt. Tomas Reyne, `design/factions-and-characters.md`.

Numbers (credits, standing, enemy counts) are starting values to tune in playtesting. Rewards are sized to the v1 economy (hulls 200k / 450k / 1.2M; bounties A 500 · B 1,500 · C 7,500 (cut 2026-12-03)): mission 1 + 2 rewards plus bounties should roughly reach the 200k frigate, and the whole arc (≈655k incl. bounties) roughly reaches frigate + Hull 2. Hull 3 is earned after the arc. See `design/balance-and-pursuit.md` §3.

Systems: **Haven** (home, danger 0), **Haven Station** (Reyne), **Ember** (danger 2), **Thornwall** (danger 3), **Deadreach** (danger 4, not used by the arc).

## Purpose
Teach the v1 combat loop through five short missions, introduce Concord and the Red Tithe, and end on the precursor wreck that hooks Act 1. Total play time: about 30–45 minutes.

## What it teaches
| # | Mission | Teaches |
|---|---|---|
| 0 | Flight Training (tutorial, ship computer) | Warp, approach, orbit, lock, weapons, loot, bounty, dock |
| 1 | Patrol Duty | First Concord job: a real fight on your own |
| 2 | Raiders at the Gate | Keep at range, capacitor management, looting wrecks, bounties, market/refit |
| 3 | Hired Guns | Drones, hiring wingmen, focus fire |
| 4 | The Salvage Crew | A harder fight, a quest item, the precursor wreck |
| 5 | Debrief | Story payoff, Act 1 hook (dialogue only) |

## Enemies used (the three v1 enemy types)
| Type | Used as | Notes |
|---|---|---|
| A — light drone | Rogue Concord patrol drones (mission 1) | Weak, slow, short range |
| B — Tithe raider | Frigate raiders (missions 2–4) | Fast, light damage |
| C — Tithe heavy | Salvage overseer (mission 4), recovery guards | Tanky, slow, hits hard |

If the build's existing enemy types differ, map them to these roles rather than adding new types.

---

## Arc rules (apply to every mission)
1. **Concord comes to you.** The tutorial (mission 0) starts by itself on a new game's first undock (skippable). After it, the player flies free. Once they've killed **10 Red Tithe ships** (player side, anywhere), Reyne calls over comms; docking at Haven Station then starts Mission 1 with his briefing. There is no "accept" for Mission 1. Missions 2–4 are offered at Reyne on the station screen. Generated sites, bounties and the market work at any point.
2. **Resumable.** The player can leave mid-arc, do anything else, and come back. Only one arc mission is active at a time.
3. **Sequential.** Each mission requires the previous one complete. Mission 1 requires the tutorial (or skipping it) plus 10 Tithe kills.
4. **Saves.** Arc progress (current mission, current objective, story flags) is stored in the normal dock-only save. If you die before docking, you load back to the last dock with that progress.
5. **Death retry.** If the player dies on an arc mission, the mission resets to its last completed objective and can be resumed from Reyne or the site marker. No mission can become impossible.
6. **Hostiles.** Arc sites are instanced for the mission: they spawn on accept and despawn on completion. They don't affect generated sites.
7. **Rewards.** Credits, standing and items are paid on completion at Reyne (dock required). Bounties from kills are paid as normal on top.
8. **Standing.** Every mission gives Concord + and Red Tithe −. The standing scale is −10 to +10.

## Quest items
- Quest items can't be sold, have no market value and aren't insured.
- **Quest items are never destroyed.** If the player dies carrying one, it drops in a secure container at the death location.
- The mission switches to the objective **"Recover <item>"** with a marker on the container.
- A small Red Tithe salvage group spawns at the container: 2× type B, plus 1× type C if this is a second or later attempt.
- **Loop protection:** after 2 failed recovery attempts, Reyne assigns one free Concord wingman (attacks your target, like hired wingmen) for each further attempt until the item is recovered.
- This rule applies to every future quest item, not only this arc.

---

## Mission 0 — Flight Training (tutorial)
- **Giver:** the Ship Computer (no face, neutral colours on comms).
- **Start:** automatically on a new game's first undock. A "Skip tutorial" button (two clicks to confirm) sits under the mission tracker; skipping counts as complete, pays nothing and sets flag `tutorial_skipped`.
- **Site:** "Training Beacon" in Haven, one warp from the station.
- **Enemies:** 2× type B at 50% strength ("Red Tithe scouts"), always leave a wreck.
- **Objectives:** warp to the beacon · destroy the 2 scouts · loot a wreck · dock at Haven Station.
- **Tutorial prompts:** warp; approach, orbit, lock, weapons; loot, bounty; dock.
- **Rewards:** none (bounties as normal).
- **Lines (Ship Computer):** briefing "Systems online. Welcome aboard, pilot. Flight training is loaded…" · arrival "Two Red Tithe scouts on scan…" · after the kills "Concord has paid the bounty. Wrecks can hold cargo: loot one." · after the loot "Bring it home: dock at Haven Station. Docking repairs the ship and saves." · completion "Training complete. Haven's combat sites pay Concord bounties on every Red Tithe kill. Fly, fight, get paid. Somebody out there keeps score."

---

## Mission 1 — Patrol Duty
- **Giver:** Lt. Reyne, Haven Station
- **Prerequisite:** tutorial done (or skipped) + 10 Red Tithe kills after it
- **Start:** Reyne calls over comms (anywhere): *"Pilot. Lieutenant Tomas Reyne, Concord Authority. Your kill reports keep crossing my desk. I could use someone like you. Come see me at Haven Station."* The tracker says to dock at Haven; docking starts the mission and plays the briefing.
- **Site:** "Patrol Beacon" in Haven, one warp from the station
- **Enemies:** 6× type A (rogue patrol drones) at 150% strength. They don't attack until the player is within 15 km.
- **Objectives:**
  1. Undock and warp to the Patrol Beacon.
  2. Destroy 6 rogue drones.
  3. Return to Haven Station and dock.
- **Tutorial prompts:** the tutorial's prompts, for players who skipped it.
- **Rewards:** 65,000 credits *(25k → 65k in build 11.2: generated Haven sites pay less now, so M1 carries the early money)* · Concord +0.5 · Red Tithe −0.1 · **1× Light Autocannon + 400 Projectile Ammo S** (the first real gun; teaches fitting and ammo. A new game has an empty hangar, so gear is earned.)

**Briefing (Reyne):**
> "So you're the contract pilot who's been thinning out the Tithe around Haven. Good. I've got six patrol drones that stopped answering their handshake codes and started shooting at traffic. Nobody's hurt yet. I'd like to keep it that way. Go to the beacon, put them down, come back. If you can do that without losing the ship, I've got real work for you."

**On arrival (comms):**
> "Those are ours, by the way. Or were. Don't feel bad about it."

**Completion:**
> "Clean. Bounty's already in your account. Some advice for free: the ship you're flying is a lifeboat with guns. Spend that money before it spends you."

---

## Mission 2 — Raiders at the Gate
- **Giver:** Lt. Reyne
- **Prerequisite:** Mission 1
- **Site:** "Convoy Ambush" at the gate between Haven and Ember
- **Enemies:** 5× type B (Tithe raiders), arriving in waves of 3 then 2 (full strength). A Concord civilian hauler convoy (2 ships, non-combat) is present. Raiders may target it; shooting it with your own weapons is a civilian incident (−1.0 Concord, once per incident).
- **Objectives:**
  1. Warp to the convoy at the gate.
  2. Destroy the first raider wave.
  3. Destroy the second raider wave. *(No kiting: removed 2026-12-03, it was tedious. Keep-at-range and capacitor prompts still show.)*
  4. Loot at least one raider wreck.
  5. Dock at Haven Station.
- **Fail condition:** none. If the convoy dies, Reyne comments but the mission continues (a reduced reward is optional for later).
- **Tutorial prompts:** keep at range, capacitor bar, looting wrecks, bounty payout, market/fitting screen after docking.
- **Rewards:** 75,000 credits · Concord +0.5 · Red Tithe −0.25 · **1× Light Drone Bay module (mid slot, bay 2, 2 out; normal sellable/losable item) + 2 light drones** (needed for mission 3)

**Briefing (Reyne):**
> "Red Tithe. You'll hear that name a lot out here. They're hitting a supply convoy at the gate: five raiders in two waves, light ships, fast. Don't sit still. Watch your capacitor: run dry and you're a target with no teeth."

**First Tithe chatter (enemy comms):**
> "Tithe's due, little Concord boat. Pay up or pay out."

**Completion:**
> "Convoy's intact, and you've seen your first Tithe up close. They'll remember you now — that's not nothing. I've loaned you a drone bay and a couple of drones from stores. Fit them. And go look at the market — that corvette won't survive what comes next."

---

## Mission 3 — Hired Guns
- **Giver:** Lt. Reyne
- **Prerequisite:** Mission 2
- **Site:** "Tithe Staging Point" in Ember
- **Enemies:** 4× type B + 1× type C: the heavy and 2 raiders hold the point, 2 more arrive when the heavy dies (all full strength).
- **Balance rule:** the mission must be **beatable in the free corvette** with drones plus the free wingman. It should be clearly easier in a bought hull. Reyne recommends an upgrade but never requires one.
- **Objectives:**
  1. Fit the drone bay and drones *(skipped automatically if already fitted)*.
  2. Hire a wingman. **The first hire is free** via a Concord voucher.
  3. Warp to the staging point.
  4. Destroy the Tithe heavy. *(It teaches focus fire: wingmen and drones attack your target.)*
  5. Destroy the remaining raiders.
  6. Dock at Haven Station.
- **Tutorial prompts:** launch/recall drones, drones and wingmen attack your locked target, hiring screen.
- **Rewards:** 50,000 credits *(300k → 100k → 50k, 2026-12-03)* · Concord +0.75 · Red Tithe −0.25

**Briefing (Reyne):**
> "The raiders you hit came from somewhere. We've found their staging point: four raiders and something heavier. That's too much for one pilot. Concord will cover your first hire — use the voucher, pick someone who looks like they've survived before. Kill the big one first. Your drones and your wingman go where you point them, so point them well."

**When the heavy dies (Reyne):**
> "That's the anchor down. The rest will scatter — don't let them."

**Completion:**
> "That staging point was supplying more than raids. They were hauling salvage — big pieces, old pieces. I don't like it. Get some rest. I'll call you."

---

## Mission 4 — The Salvage Crew
- **Giver:** Lt. Reyne
- **Prerequisite:** Mission 3
- **Site:** "Unknown Wreck" — the **hand-placed precursor wreck** at the edge of Thornwall. The only fixed site in the arc.
- **Site visuals:** a huge, ancient, non-human wreck (Choir style: smooth white/pale-gold, no seams; see the Choir palette in the factions doc). Faint cyan light pulses. A Tithe salvage operation is attached to it.
- **Audio/comms:** a constant low static on the comms channel while on site.
- **Enemies:** 2× type B (patrolling) + 1× type C (the salvage overseer, near the wreck). After the overseer dies, 3× type B reinforcements warp in (all full strength).
- **Objectives:**
  1. Warp to the unknown wreck.
  2. Destroy the salvage crew (patrol + overseer).
  3. Survive the reinforcements.
  4. Recover the **Precursor Data Core** from the wreck (approach to within 2.5 km and loot). *Quest item.*
  5. Return to Haven Station and dock with the data core. *(Quest-item death rules apply.)*
- **Rewards:** 100,000 credits *(500k → 200k → 100k, 2026-12-03)* · Concord +1.0 · Red Tithe −0.5 · story flag `intro_core_recovered`

**Briefing (Reyne):**
> "Remember the salvage? We traced it. There's a wreck out past the Thornwall beacon that isn't on any chart I've ever seen, and the Tithe have a crew stripping it. Whatever it is, I want it in Concord hands before it ends up in a Tithe market. Clear them out and bring me anything that looks important."

**On arrival (Reyne, through static):**
> "…your feed's breaking up. Is that coming from the wreck? …Never mind. Work fast."

**When the overseer dies (Tithe comms):**
> "Overseer's down — the Mother wants that core, get it out, GET IT—"

**On recovering the core (Reyne):**
> "The static just stopped. Everywhere. Every channel. …Bring that thing home, pilot. Now."

**Completion:** the mission completes on docking and Mission 5 starts immediately.

---

## Mission 5 — Debrief (dialogue only)
- **Giver:** Lt. Reyne
- **Prerequisite:** Mission 4 (`intro_core_recovered`)
- **Trigger:** automatic on docking after Mission 4
- **Objectives:** none. A short dialogue sequence in the comms panel.
- **Rewards:** 25,000 credits *(100k → 50k → 25k, 2026-12-03)* · Concord +0.25 · story flag `intro_complete` (hook for Act 1, v3)

**Dialogue:**
> **Reyne:** "I handed the core up the chain. Forty minutes later it was classified, and I was told I'd never seen it. I've been doing this nine years. That's never happened."
>
> **Reyne:** "There's something else. Right before it went quiet, long-range listening posts picked up a signal from deep space. Same pattern as the static. Like something heard that wreck… and answered."
>
> **Reyne:** "Officially, this is over. Unofficially — keep your ship fitted. I think we're going to need pilots who've seen that thing up close."

**After the arc:** Reyne offers repeatable bounty jobs at Haven Station (build step 11, `design/reyne-jobs.md`). The arc doesn't repeat.

---

## Build checklist for Claude Code
- Data-driven mission format (files/Resources, not hardcoded), extendable to later acts: id, giver, prerequisites, objectives (warp to site, kill group, kill target, survive wave, loot item, dock, fit module, hire wingman), site, dialogue lines with triggers, rewards (credits, standing per faction, items, story flags).
- Comms panel: portrait + speaker name + text, used for briefings, mid-mission lines and enemy chatter. Placeholder portrait for Reyne until art arrives.
- Tutorial prompts: shown once per player, can be turned off in settings.
- Quest-item system: unsellable, never destroyed, drops in a container on death, recovery objective, Tithe guards, loop protection.
- Instanced arc sites that spawn on accept and despawn on completion.
- Story flags saved in the dock-only save.
- One hand-placed precursor wreck site, with a static audio/visual effect while on site.
- Free first wingman hire (voucher), loaner drone bay + drones reward.

## Build decisions (agreed with Claude Code, 2026-12-02)
- Factions: Haven Authority → Concord Authority, Ashen Raiders → Red Tithe, Haulers Guild removed.
- Enemy roles: A = Rogue Patrol Drone (new data, light drone hull, 15 km aggro); B = existing Raider (Red Tithe colours; mission 2 wave 2 uses a keep-at-range override); C = Tithe Heavy (new data, Warden hull).
- Mission data: Godot `.tres` Resources (ArcData + one MissionData per mission) driven by a separate MissionRunner node.
- Arc sites spawn on accept; generated sites keep their 10 km trigger. Arc sites don't count toward the per-system generated-site limit and don't regenerate. Generated sites stay 15 km from the precursor wreck.
- Arc enemies always drop a lootable wreck.
- Quest items take 0 m³. Quest containers are immune to enemy looting, never expire and are saved.
- Mission standing rewards apply exactly as written (clamped to ±10); kills stay proportional with per-event weights. Mission 1 rogue drones give no standing change.
- The loop-protection Concord wingman uses a temporary extra slot and leaves after the recovery or on dock.
- Tutorial prompts: On/Off toggle on the station screen.
- **Prompts are the Ship Computer (2026-12-03):** prompts play in the comms box as the Ship Computer (◈, cyan, its voice): story lines first, then the current prompt stays until done. The box border takes the speaker's accent colour. A prompt ticks off by itself ("✓", then the next one) when the pilot does the thing: warp, approach, orbit, keep at range, lock, fire, dock, loot, open market/fitting, fit drones, hire, launch drones. Capacitor, bounty and focus-fire prompts wait for "Got it". Once per pilot; "Turn tips off" and the station toggle stay.
- Static effect: visual overlay plus procedurally generated radio hiss (no audio files yet).
- Reyne: a "Lt. Reyne" section on the station screen to offer, accept, track and hand in missions.

## Built tuning (2026-12-02/03, re-added per decision log A)
- **No starter kit:** a new game has the civilian corvette, 10,000 credits and an empty hangar. M1 gives a Light Autocannon + 400 rounds; M2 the drone bay + 2 drones.
- **Balanced against the money (2026-12-03, user: "a player buys the best he can afford"):** `tests/probe_arc.gd` follows the wallet through the arc (start 10k + tutorial + 10 Haven kills + each mission's reward, bounties and average loot sell value), buys the strongest affordable fit before each mission and fights the mission data as written. Target: the best affordable fit wins ~4–5/5 ending at 30–40% HP.

  | Point | Wallet before | Best affordable fit | Result |
  |---|---|---|---|
  | M1 | ~42k | Corvette + Light Autocannon | 8/8, lowest HP ~31%; civilian fit 7/8, ~18% (nobody has told you to buy yet) |
  | M2 | ~98k | Corvette, light modules | 6/8, ~36% |
  | M3 | ~158k | same + drone bay, 2 drones, wingman | 6/8, ~31% (the civilian fit loses) |
  | M4 | ~242k | Patrol Frigate (autocannons) + drones + wingman | 8/8, ~25% |

  Re-measured for v2 step 1 (build 13.1: damage types, hull bonuses, range). The probe pilot fights head-on with autocannons and orbits with lasers.
  | End | ~197k + frigate | | |

  Enemy groups: M1 6 drones at 125% (150% before build 13.1); M2 3 then 2 raiders; M3 heavy + 2, then 2 more, all at 115% (build 13.1); M4 2 patrol + overseer, then 3 reinforcements (all full strength unless noted).
- **M2:** wave 1 spawns on arrival and goes for the convoy; wave 2 spawns when wave 1 is dead. No kiting.
- **M3 heavy-then-scatter:** the heavy and 2 raiders hold the staging point (one raider goes for your wingman). 2 more raiders arrive when the heavy dies, and all raiders spread out to 2.5 km (inside small-gun falloff; was 5 km, which was tedious).
- **Corvette capacitor:** 250 GJ, 45 s recharge (was 200 / 60): cap-stable with the shield booster alone; booster + repairer drains slowly.
- **Mission tracker** names the system when the mission site is elsewhere ("… (in Ember: take the gate)").
- **Tithe Heavy:** about 1,600 effective HP, one laser, a shield booster.
- **Older probe (before the difficulty raise):** M3 in the civilian corvette + drone bay 3/5 wins (lowest HP ~37%); with the M1 autocannon 5/5 (lowest ~66%); budget Patrol Frigate after M2 5/5 (lowest ~75%, ~35% faster). Re-run: `tests/probe_arc.gd`.
- **Money check:** after M2, 10k + 200k rewards + ~20.5k bounties ≈ 230,500 (frigate 200k + armor plate leaves ~23.5k).

## OPEN
- None blocking. Tune rewards and enemy counts in playtesting.
