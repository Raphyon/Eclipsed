# Space Game — Decision Log

Dated decisions that change other docs. Newest first. When a decision here conflicts with an older doc, this log wins until the doc is updated.

## 2026-12-05 — Build 14.1.1: economy retune (user)
Version **14.1.1** = 14.1 plus the two economy commits below. 14.2 stays the world layer; no renumbering. **Rule from now on:** any change to balance numbers bumps the version (third number for changes between builds).
- **Raider Hideout bounties:** danger-0 raiders pay **7,500 cr** each (`site_bounty_scale[0]` 0.44 → 2.5); a Hideout clear pays ~35k, so one site buys at least one new gun at the start (Light Autocannon 12k).
- **Site pay ladder:** `site_bounty_scale` {0: 2.5, 2: 1.8, 3: 1.0, 4: 1.28}. Per raider kill: Haven 7,500, Ember 8,640, Thornwall 7,200 (+ Tithe Heavy 36,000); Deadreach unchanged. Reyne job kills follow the same scale. Income rises with danger again.
- **Ship prices (×~2.05), modules unchanged:** Patrol Frigate 400k (was 200k), Striker 925k (450k), Warden 2.45M (1.2M). Insurance and resale follow hull value.
- **Re-measured hours to a fitted Warden (from the arc's end):** lazy **2.80 h**, optimal **1.30 h**. **This replaces 13.1's 2.8 h as the ambient slice's ±15% baseline** (lazy 2.80 h; optimal 1.30 h for reference).

## 2026-12-05 — Site pay ladder and hull prices (user)
- **Call:** raise Ember and Thornwall site pay above Haven's new rate, and raise ship prices to match; module prices unchanged. Closes the open consequences of "Raider Hideout bounties raised".
- **Site pay:** `site_bounty_scale` {0: 2.5, 2: **1.8** (was 0.29), 3: **1.0** (was 0.4), 4: 1.28 (unchanged)}. Raider bounty per kill: Haven 7,500, Ember 8,640, Thornwall 7,200 (+ Tithe Heavy 36,000). Reyne job kills follow the same scale.
- **Hull prices (×~2.05):** Patrol Frigate 200k → **400k**, Striker 450k → **925k**, Warden 1.2M → **2.45M**. Insurance and resale follow hull value (Frigate loss now pays 200k).
- **Measured, lazy cr/h (sites), Haven → Ember → Thornwall:** Patrol Frigate 597k → 751k → 287k net (67% win, losses); Striker 699k → 902k → loses; Warden 689k → 891k → 1,245k. Jobs: Frigate Ember 857k, Striker Thornwall 1,038k. Income rises with danger again for every hull that can win the level.
- **Hours to a fitted Warden (from the arc's end):** lazy **2.80 h** (13.1: 2.82 h; inside ±15%), now Frigate direct rather than via Striker. Optimal **1.30 h** (13.1: 0.69 h): Deadreach pay was left alone, so the optimal bot's best income didn't grow with prices. Open: accept, or raise Deadreach pay to bring optimal back toward ~0.7–0.9 h.

## 2026-12-04 — Raider Hideout bounties raised (user)
- **Call:** Raider Hideout (danger 0) raiders pay **7,500 cr each**, so one site buys at least one new gun at the start (Light Autocannon 12k). `site_bounty_scale[0]` 0.44 → **2.5** (raider 3,000 × 1.0 × 2.5). Danger-0 Reyne job kills use the same scale.
- **Measured (sim, 12 seeds):** a Hideout clear pays about 35k (was ~10.5k). Lazy cr/h at danger 0: Corvette + M1 cannon 122k → 409k; Patrol Frigate 178k → 597k (Ember sites 200k). Danger-0 jobs 157k → 549k.
- **Consequences (resolved 2026-12-05, see "Site pay ladder and hull prices"):** income no longer rises with danger: Haven now out-earns Ember (and Thornwall for the Frigate). Lazy hours to a fitted Warden drop 2.82 h → **1.93 h** (−32%, outside the ±15% guard); optimal unchanged at 0.69 h. Needs a follow-up call (raise danger 2–3 pay, raise prices, or accept).

## 2026-12-04 — Build 14.1: traffic you can see
- **Built:** civilian haulers on routes with gate jumps (danger 0–3, Thornwall rare), Concord patrols cycling gates (Haven, Ember), "Traffic" overview tab, current system = real ships capped at 8. No combat between ambient ships, no world tick yet. Details: `design/ambient-layer-proposal.md`, "Built so far".
- **Replaces the Haven waypoint hauler** (system extras "hauler" removed): Haven's civilian haulers are now ambient traffic with the same name and civilian wiring.
- **Patrol flag:** `Ship.ambient` ("haul" / "patrol"). Patrols are never `friendly`, so the existing bounty check (`last_attacker.friendly`) never pays for their kills.
- **Choices made in the build (tunable, flag if wrong):** hauler rate set by route weight through each system (`ambient_hauler_interval` 120 s per unit; Haven ≈ 60 s, Ember ≈ 105 s); patrols stay in their home system (one each in Haven and Ember) rather than travelling; Traffic ships still show on the General tab (only Combat excludes them).
- **Tests:** new `ambient_scenario`; `civilian_scenario` extended with a hauler and the patrol in M2 and in Ember sites (16 bot runs, 0 incidents, wingmen and drones never hit ambient ships). All unit and scene tests pass.

## 2026-12-04 — Ambient slice follow-ups (user)
1. **Project sync:** Claude Code can't write to the claude.ai project from its session; the user copies the files over.
2. **Patrol last-hit farm:** last-hit bounties let the player shadow patrols and take kills for little risk. **Required test added:** an optimal-bot world session that follows patrols in Ember and only takes last hits, compared with Ember sites' net/h. **Fallback** (written into the doc now): if the farm beats sites, a raider a patrol has hit at all pays the player nothing (a flag on the raider, not a damage tally).
3. **Ambient raider targeting (replaces call 5's range trigger):** raider groups target haulers first. They switch to the player only if (a) the player shoots one of them, or (b) the player is the nearest valid target and within `ambient_aggro_range`. The alert + countdown fires when a group commits to the player, not when it comes in range, and a group only commits from far enough away that the countdown beats the slowest hull's warp-out. `ambient_alert_cooldown` per system (start 5 min) as a backstop against alert spam. New required test: ambient alert timing.
- **Claude Code notes, confirmed by the user 2026-12-04:** (a) "player shoots first" can't honour the warp-out guarantee (the group is already in range); the alert still fires. During the cooldown, other groups don't commit to the player through (b), so the cooldown can never let a group attack without an alert.

## 2026-12-04 — Ambient slice accepted (user calls on the revised proposal)
The revised "Living Space" proposal (placed as "v1 step 13") was reviewed against build 13.1 by Claude Code. Review findings: step 13 is already taken (build 13.1 = v2 step 1); the build's on-grid model is per system, not per grid; there is no world tick (pursuit computes cooling on return); enemy AI only seeks the player on its own; Concord patrols marked "friendly" would pay the player for every raider they kill; world state isn't saved. Full rules after the calls: `design/ambient-layer-proposal.md`. Roadmap section replaces the v2.5 draft.
**User calls:**
1. **Numbering:** built on 13.1 as **14.x**, between v2 step 1 and step 2. Roadmap: "Ambient slice: after v2 step 1, before mining". No "v1.5" label, no v1 spec amendment. Hours-to-Warden compares against 13.1's **2.8 h** lazy.
2. **Model per system:** the current system is real ships (cap 8); other systems are records. The per-grid cap of 6 is dropped.
3. **Bounties:** no damage tally. Last-hit rule, counting only the player, their drones and their wingmen. Patrols get their own flag (not "friendly" like the convoy) and never pay you; raiders killed by a patrol pay nothing.
4. **Haven pressure** fixed at +1.
5. **Ambient raider alert:** a range trigger alongside pursuit's; the countdown must beat the slowest hull.
6. **Save:** a `world` section in the save, written at dock, with a migration so 12.4 saves load.
7. **Tests required:** the world-session bot scenario and the ambient telemetry events (the only perception check without outside players); the civilian check covers patrols and confirms wingmen and drones don't start fights.
8. **Playtest:** a new playtest build after 14.x; 12.4 isn't patched.
9. **Docs:** `design/ambient-layer-proposal.md` updated with these calls the same session; v2 spec build order notes the slice between steps 1 and 2.

## 2026-12-04 — Ambient layer proposal reviewed (Claude Code)
User proposal: an ambient layer (traffic, causal ore prices, system pressure, visible traces, later world-driven events) so the universe doesn't exist only for the player. Reviewed against build 13.1; drafted into `design/roadmap.md` as **v2.5 — Ambient layer** (draft, not a build target). *(Superseded the same day: see "Ambient slice accepted" above.)*
- **World state:** the save is one file with everything on the pilot (market prices and story flags too). Wrecks in other systems and per-system pursuit heat exist only in memory and are lost on quit. New code: a `world` section in the same save, written at dock. Old saves must migrate (the 12.4 playtesters), not be discarded.
- **On-grid vs off-grid:** already the build's model. Only the current system exists as ships, rebuilt on every jump; pursuit already keeps per-system numbers and catches them up on return. "On-grid" means the current system, so the actor cap is per system.
- **AI:** haulers extend Haven's waypoint hauler (new: NPC warp and gate jumps). Raiders hunting haulers reuse the enemy AI's NPC targeting (M2's raiders already go for the convoy). Patrols are a new allied behaviour.
- **Prices:** drift is one multiplier per item behind a single price lookup in `scripts/core/market.gd`; an ore price-model hook is small. The blocker is that there is **one global market**: stock per station needs a market per station.
- **Placement:** split. Parts C (pressure) and D (traces) after v2 step 4; parts A (traffic) and B (causal ore prices) after v2 step 8, when Hearthstone gives haulers and stock a second station. Part E waits for supply/demand and crime.
- **Already in the build:** player-only civilian incidents (12.4), the wreck owner flag, drift-back + clamp pattern (pursuit heat).
- **Needed for measurement:** the combat sim spawns by danger only; pressure has to feed site composition through `balance.tres` and become a sim input before the income and causality tests can run.
- **Time while docked:** option 2 (fixed, capped catch-up on dock) recommended; matches how pursuit heat catches up.
- **Status:** draft for the user to accept; nothing in the v1/v2 specs changes.

## 2026-12-03 (late night) — v2 step 1 built (build 13.1, Claude Code)
**User:** "start v2 step 1". v2 builds continue the step numbering: v2 step 1 = build 13.x. The 12.4 playtest exports are unchanged.
- **Damage types:** kinetic (autocannons) and EM (lasers, drone blasters: player drones and rogue patrol drones). Resist = layer base + `resist_type_offset` in `balance.tres`: shields kinetic +0.10 / EM −0.10, armor kinetic −0.10 / EM +0.10. Thermal and explosive are unused and use the base. HUD and market tooltips show kinetic/EM resists.
- **Weapon families and hull bonuses** (new: `WeaponData.family`, `ShipHull.bonuses`, shown in the market tooltip):
  - Patrol Frigate: +10% autocannon damage, +50% drone damage. Speed 300 → **400** (fastest player hull).
  - Striker: +10% laser damage, +60% laser tracking. Tank cut to "weak" (spec tank 2, below the Frigate): shield 480 → 330, armor 560 → 360, structure 520 → 390.
  - Warden: +10 points shield and armor resists (all types). Bay stays 10, **light drones only** (`max_drone_size`; loading anything bigger is refused).
  - Corvette: none.
- **Range and tracking:** Light Autocannon optimal 1000 → 900, falloff 3000 → 2000 (Civilian 900/2500 → 800/1700). Light Pulse Laser optimal 2500 → 3000, falloff 1000 → 1200, tracking 0.30 → 0.25. Raiders and scouts close to 1.2 km (was 1.5); the Tithe Heavy holds at 2.8 km (was 2.0) inside laser range.
- **Bots learn range:** the optimal bot (sim) and the arc probe fight head-on with autocannons (orbiting close kills autocannon tracking) and orbit at 80% of optimal with lasers. Choosing wrong (ablation): Corvette +M1 at Ember 100 → 58%, Frigate at Deadreach 50 → 17%, Striker at Deadreach 100 → 75%. The Warden still wins everywhere either way (−8% DPS).
- **Retune to the v1 targets:** Thornwall `enemy_strength` 1.09 → **1.22** (kinetic raiders now hit shields 10 points weaker, so the Frigate won every Thornwall site). Arc: M1 drones 150% → **125%**, M3 groups 100% → **115%**.
- **Measured (lazy-bot site win %, 12 seeds; target in brackets):**

| Hull | Haven | Ember | Thornwall | Deadreach |
|---|---|---|---|---|
| Corvette + M1 | 100 (100) | 83 (70) | 0 (≤30) | 0 (0) |
| Patrol Frigate | 100 (100) | 100 (95) | 75 (75) | 33 (30) |
| Striker | 100 (100) | 100 (100) | 75 (85) | 58 (55) |
| Warden | 100 (100) | 100 (100) | 100 (100) | 100 (85) |

  Optimal bot: Frigate Deadreach 50% (was 17), Striker and Warden 100% everywhere.
- **Hours from end of arc to a fitted Warden:** lazy **2.8 h** (v1 3.0, target ~3 h); optimal **0.7 h** (v1 0.9, closed at 0.9). The optimal Frigate now wins half its Deadreach sites, so it reaches the Striker sooner.
- **Arc probe** (best affordable fit, 8 runs): M1 8/8, lowest HP 31% · M2 6/8, 36% · M3 6/8, 31% · M4 8/8, 25%.
- **Open (user):** Striker Thornwall 75 vs 85 (the spec sets Striker targets by your playtest); optimal hours 0.7 vs the accepted 0.9.

## 2026-12-03 (late night) — v2 spec review against build 12.4
Claude Code checked `design/v2-design-spec.md` against the 12.4 code. Spec revised the same session; v1 spec standings wording corrected.
- **Laser ammo (user):** lasers keep Laser Charge S (30-round magazine). Lasers use capacitor **and** charges; autocannons use ammo and no capacitor. Spec was wrong, code unchanged.
- **Damage types (user):** v2 uses **kinetic + EM**. Build has kinetic/thermal/em/explosive; thermal and explosive stay unused, lasers switch thermal → EM. **Shields weak to EM, armor weak to kinetic.** Resistance becomes per layer per type (today per layer only): new code in v2 step 1.
- **Speed ladder (user):** only the Patrol Frigate moves, 300 → ~400 (above the Striker's 380, so the Striker isn't nerfed further). Fast Tithe frigate ~400; sniper ~320–350 (above raiders/scouts 280, below frigates). Others unchanged.
- **Drones (user):** Warden keeps its 10-drone bay (light only, no bonus). Patrol Frigate (bay 5) gets a real drone damage bonus.
- **Linked standings (user):** they don't exist in the build; the v1 spec was wrong. No linking in v1 or v2. Standings move by action with per-faction weights; Jory's jobs carry an explicit Tithe penalty per job. The "linked standings" note in the 12.3 playtest entry below was a misread (Tithe had decayed to 0 on its own). v1 spec corrected.
- **Accepted from the review, no decision needed:**
  - Hull bonuses are new code in v2 step 1 (no bonus field exists).
  - Danger 1 (Cinder Belt) needs explicit entries in every danger-keyed table, and `pursuit_min_danger` 2 → 1; otherwise danger 1 falls back to Haven's values.
  - Fast frigate in danger 2+ sites changes Thornwall/Deadreach tuning for every hull: v2 step 7 re-measures all hulls.
  - Raid parties and pursuit landings come with alert + countdown at every danger level; the countdown must beat the slowest hull (the mining hull).
  - Built-hull insurance pays 50% of the recipe's ore value; the recipe's credit part is never insured.
  - Warp-out times (3.0 / 3.6 / 2.8 / 5.5 s) and the whole-stack ore drop match the build.
  - Playtest build is 12.4 (same telemetry format as 12.3).
- **Telemetry by danger:** no code change. Each system has a fixed danger level, so map system ID → danger when analysing.

## 2026-12-03 (night) — Concord civilian fix (build 12.4)
- **Per incident, not per hit:** shooting a Concord civilian with the player's **own weapons** is one incident: **−1.0 Concord** (`civilian_incident_standing`). Hits and a kill on the same civilian within 60 s of the last hit are the same incident (`civilian_incident_window`). Drones, wingmen and splash never count. Incidents never take Concord below **−5.0** (`civilian_incident_floor`). Red Tithe isn't touched. The old per-hit weights (`standing_civilian_hit/kill`) are removed.
- **Civilians:** Haven's roaming Civilian Hauler, and now M2's two Concord Supply Haulers too (before, the convoy cost nothing to shoot, against `intro-arc-static.md`).
- **Refusal (user, mid-fix):** the market is **never refused** (the only station is Haven). **Wingmen refuse to sign on while Concord is negative at all** (`min_hire_standing` 0; the M3 free-wingman voucher still bypasses it, so the arc's wingman isn't locked out). The −5 "service refusal" is removed (`refuse_service_below` gone). Reyne, arc missions, jobs, docking and the free corvette work at any standing; jobs pay Concord back (+0.1 each), which is the way out of negative standing. Old saves at −9.99 just work.
- **Red Tithe "+0.00" in the screenshot:** not linked to the hauler. Civilian hits only ever changed Concord. Tithe standing decays toward 0 after 10 min without Tithe kills (0.15/h), so the small negative from M1's kills had drifted to ±0.00.
- **Bot check (`tests/civilian_scenario.tscn`):** M2 fought 24 times (lazy and optimal pilots, alone and with wingman + 2 drones, 6 seeds each), with Haven's hauler held in the middle of the fight and the convoy present: **0 incidents**. Weapons only hit the locked target, so accidental fire can't happen. Control: deliberately shooting a convoy hauler = exactly 1 incident, −1.0.

## 2026-12-03 (night, playtest) — Concord response to crimes (deferred to v3)
- **Found in playtest (user):** shooting the M2 civilian hauler drops Concord standing very fast (looks like a per-hit penalty).
- **Decision (user):** policed space gets a Concord response: warning on comms, then an unbeatable, unescapable fleet after 5–10 s with infinite tracking that kills any ship in 2–3 volleys regardless of fit or tank. **Not in v1**; built with the law/crime system (v3). Full rules: `design/roadmap.md` → v3 → "Concord response".
- **v1 bug confirmed (user screenshot, build 12.3):** shooting the hauler took Concord to **−9.99** with **SERVICE REFUSED**, and Red Tithe went to +0.00 through the linked standings. Concord doesn't decay, so this can soft-lock Reyne, the arc and jobs (breaks arc rule 5). *(Correction 2026-12-03 late night: standings aren't linked; Tithe had decayed to 0 on its own. See the v2 spec review entry.)*
- **v1 fix (pulled forward from the v3 rules, nothing else):** replace the per-hit Concord loss with a fixed penalty per incident (start −1.0, `balance.tres`), and make sure service refusal never blocks Reyne, arc missions or jobs. The response fleet and dialogue stay in v3.

## 2026-12-03 (night) — Playtest build (build 12.3)
- **User:** 12.2 accepted. Optimal-bot hours to a fitted Warden: **0.9 h accepted, item closed.** No change to the Striker's Deadreach target or to Deadreach pay.
- **User:** prepare a playtest build for 3–5 outside players, with an in-game feedback key (screenshot + game state + note) and telemetry (deaths, time per mission, credits over time, pursuit encounters and escapes).
- **Built (Claude Code):**
  - **F9 feedback** (also a button on the station screen): grabs a screenshot, pauses the game, asks for a note, saves `user://feedback/<date_time>/` with `screenshot.png`, `note.txt` and `state.json` (build, system, position, ship and HP, pursuit state, active mission and objective, the whole pilot save).
  - **Telemetry:** local JSON-lines file per session in `user://telemetry/`; nothing is sent over the network. Events: session start/end, credits snapshot every 60 s (wallet, standings, pursuit state, heat), undock, dock, jump, death (hull, value, killer, danger, mission, pursuit state), buy/sell, mission start/complete (minutes, deaths during it), job declined/abandoned, pursuit incoming / landed (on you or escaped) / end (killed all, camp expired, player died, left system, docked or jumped before landing). Total play time is saved with the pilot.
  - **Pack report:** one button zips telemetry, feedback and the save into `user://playtest_report_<date>.zip` and opens the folder; players send that file.
  - **Builds:** Windows and Linux exports with `HOW-TO-PLAY.txt` (controls, loop, what to report, how to send the report, privacy note).

## 2026-12-03 (night, last) — Deadreach crews vs the optimal bot (build 12.2, Claude Code)
- **User:** 12.1 accepted, including the three pursuit calls. Close the optimal bot's Deadreach gap through enemy behaviour or composition, not payouts. Targets: Frigate optimal at Deadreach ≤ ~50%, optimal hours to the Warden ≥ ~1.5 h, lazy numbers roughly unchanged.
- **Found:** the optimal bot's edge is focus fire on the weakest target and pulsing its reps (capacitor banking), not kiting.
- **Built:** generated Deadreach sites field *linked, leeching crews*: damage shared across crewmates within 6 km, each hit drains 20% of current capacitor, strength 0.6 (`crew_traits`).
- **Result (24 seeds):** Deadreach lazy / optimal: Frigate 29 / 17, Striker 54 / 100, Warden 100 / 100. Hours to a fitted Warden: lazy 3.0 h (was 2.9), optimal 0.9 h (was 0.4).
- **Closed (user, build 12.3):** ≥ 1.5 h optimal isn't reachable this way while the Striker's lazy Deadreach target is 55%. Accepted at 0.9 h; no target or pay change. Warden lazy at Deadreach is now 100% (target 85).

## 2026-12-03 (night, later) — Step 12 pursuit built (build 12.1, Claude Code)
- **User decisions on 11.2:** Striker reference fit swaps the gyro for a second plate (Striker PG 66 → 72 so it fits); M1 stays at 65k; report the optimal-bot hours to the Warden, no changes.
- **Striker after the swap:** applied DPS +15–24% over the Frigate, EHP +29%; lazy win Thornwall 100, Deadreach 17 (targets 85 / 55). Not tuned further.
- **Optimal bot, end of arc → fitted Warden: ~0.4 h** (Frigate on Deadreach sites), 1.8 h without deaths (Frigate on Thornwall sites). Far under target; revisit after step 12 (user).
- **Pursuit (minimal slice, as decided in the evening entry):** Red Tithe band −2 scouts in danger 2+ systems. Heat trigger per system (entering, time in space, lingering at gates, Tithe kills), "Red Tithe activity" alert, 30 s "hunters warping to your location" countdown, no tackle, hunters camp the spot 5 min if you got away, standing decay 0.15/h after 10 min without a Tithe kill. Haven and undocks safe. ~1 encounter per hour at band −2. Details: `design/balance-and-pursuit.md` §9.
- **Calls made in the build (to confirm):** heat cools per system instead of resetting on leaving (otherwise job runners, who hand in at Haven, are never hunted); scouts pay site-rate bounties and count as Tithe kills (standing loss and heat); heat isn't saved.

## 2026-12-03 (night) — Pass results (build 11.2, Claude Code)
All seven items of the late-evening pass are in. Full numbers: `design/balance-and-pursuit.md` §8 and `docs/sheets/measured-*.tsv`.
- **Sync:** reyne-jobs.md and the playtest values are in this log (build entries below).
- **balance.tres:** job waves, wave sizes, captain strength and escorts, pay per wave and captain bonus, sites per system, site waves and Heavies, site pay and loot scales, enemy strength, spawn rings. `"sites"` was removed from galaxy_data.
- **Danger has teeth:** `enemy_strength` 1.0 / 1.06 / 1.09 / 1.09, plus Tithe Heavies in Thornwall and Deadreach site waves. Lazy-bot site win rates are within ~5 points of the targets, except the Striker at Thornwall (100 vs 85).
- **Striker:** 4/2/3 slots, no drones. Applied DPS +35–38% vs the Patrol Frigate (target +25%), EHP +19% (target +20%).
- **Economy:** generated sites pay 0.44 / 0.29 / 0.40 / 1.28 × bounty and roll loot at 0.40 / 0.26 / 0.36 / 1.16, by danger. End of arc → fitted Warden: 2.9 h lazy-bot time. Net/h rises with danger for the Striker and Warden; the Frigate drops at Deadreach (a 30% system for it).
- **M1 pays 65k (was 25k).** The cut to Haven site pay left the pilot too poor for M4; this restores the arc's money. Supersedes the 25k entry.
- **Jobs:** one offer per visited system; pay = per-wave × waves + captain bonus; changing hull doesn't re-roll; declining cools down that system only.
- **Concord standing:** per-kill weights equal the Tithe's, on the same diminishing formula. Arc end: Concord 3.35, Tithe −1.48.
- **Open:** Striker DPS overshoot (option: gyro → plate); Haven pre-arc income is low (raider 1,320 + loot).

## 2026-12-03 (late evening) — Review of step 11 report (build 11.1) and next pass

**Findings from the report**
- Step 11 (Reyne bounty jobs) is built; all tests pass. Bot sims ran (lazy/optimal, 6 seeds). Measured tables: repo `docs/sheets/measured-combat.tsv`, `measured-jobs.tsv`.
- Step 10a is only partial, and job rewards are tuned to sites +25%, which are already 8–10× over target. Step 11 rewards will be retuned.
- End of arc → fitted Warden takes ~0.6 h (lazy bot). Target is ~3 h bot time.
- **Danger has no teeth:** the 200k Patrol Frigate wins 100% at every danger level, including Deadreach, with 0 deaths.
- **Striker (450k) is weaker than the Patrol Frigate (200k).**
- Jobs: free re-roll by switching hull (bypasses the decline cooldown); 2-wave jobs pay far more per hour than 4-wave; offers keyed to the hull flown, so buying the Striker drops you to Haven jobs.
- Standing: −2 Tithe reachable in 0.2–2.3 h → pursuit gate passes. Concord rises ~+5/h (too fast).
- Process: changes went to repo `docs/design/` but not to this project. Rule reaffirmed: project docs are updated in the same session as the build change.

**Decisions**
1. **Arc rewards and bounties follow the build's playtest values** (supersede C and D of the earlier entry): arc M1–M5 = 25k / 75k / 50k / 100k / 25k (275k). Base bounties A 1,000 · B 3,000 · C 15,000, multiplied by danger: Haven 1.0 · Ember 1.6 · Thornwall 2.4 · Deadreach 3.5. Sites +10%, missions ×0.5. These may change in the economy pass below.
2. **Hours-to-Warden target:** ~6 h human play ≈ **~3 h lazy-bot time**, from end of arc to a fitted Warden. Measured with the lazy bot.
3. **Difficulty targets** (lazy-bot site win rate, %; optimal bot may be 10–20 points higher):

| Hull | Haven (0) | Ember (2) | Thornwall (3) | Deadreach (4) |
|---|---|---|---|---|
| Corvette + M1 | 100 | 70 | ≤30 | 0 |
| Patrol Frigate | 100 | 95 | 75 | 30 |
| Striker | 100 | 100 | 85 | 55 |
| Warden | 100 | 100 | 100 | 85 |

   Danger must raise enemy strength (more raiders, stronger captains, or enemy HP/DPS), not only payouts.
4. **Striker** ≈ +25% applied DPS and +20% EHP over the Patrol Frigate; checked against the table above. No drones is its trade-off, or it gets a small drone bay.
5. **Jobs:** one offer per unlocked system (not keyed to the hull flown); pay = per-wave amount × waves + captain bonus; changing hull no longer re-rolls offers (new offers only via decline + cooldown).
6. **Concord standing** uses the same diminishing formula as Tithe.

**Clarified (user, answering Claude Code)**
- Concord already used the same diminishing formula; its per-kill weights were 5–10× Tithe's. Fix: Concord kill weights = Tithe's magnitudes (+0.001 / 0.002 / 0.004 / 0.008 by danger).
- "Unlocked system" for jobs = a system you have visited (Haven from the start).
- Danger raises enemy strength by a per-danger HP/damage multiplier plus Tithe Heavies in Thornwall and Deadreach site waves.
- Striker gets no drones (pure gunboat).

**Next pass order**
1. Sync `reyne-jobs.md` and the playtest decisions into this project.
2. Move job wave scaling and sites-per-system into `data/balance.tres`.
3. Difficulty pass to the table above; re-measure.
4. Striker fix.
5. Economy pass to the ~3 h bot-time target; net/hour still rises with danger.
6. Job fixes (item 5).
7. Concord formula.
Then a report in the step 11 format. Step 12 (pursuit) after that.

## Build entries (Claude Code, 2026-12-03, newest first)
These were written in the repo during builds 10–11.1 and are merged here.

### 2026-12-03 — Step 11: Reyne's bounty jobs (user)
- Job type: bounty only. 2–4 escort waves of raiders, then a named Tithe captain (Tithe Heavy, scaled by danger) with guards. Hand in at Haven Station.
- One job at a time, sized to the hull you fly (Corvette Haven, Patrol Frigate Ember, Warden Deadreach; Striker Haven until it's fixed).
- Declining or abandoning: Concord −0.1 and no offers for 20 min. Dying doesn't fail the job: you retry in a new ship (arc rule 5).
- Pay: about +25% per hour over that system's generated sites (measured 1.2–1.4× at 3 waves). Rewards 40k / 110k / 300k / 620k at danger 0 / 2 / 3 / 4 for 3 waves.
- Details: `design/reyne-jobs.md`. Build 11.1.

### 2026-12-03 — Site vs mission payouts (user, playtest)
- Playtest: early income was all mission rewards; bounties and loot felt like nothing. Mission enemies don't need to pay like site rats.
- Base bounties doubled: A 1,000 · B 3,000 · C 15,000. Generated combat sites pay +10% on top (`site_bounty_bonus`). Mission enemies pay `mission_bounty_scale` 0.5 of the bounty and roll loot at `mission_loot_scale` 0.5 of the drop chances (balance.tres), so mission kills pay what they did and the mission reward stays the real payout. A Haven raider in a site now pays 3,300 (was 1,650).
- M4 back to 3 patrol + overseer, then 2 reinforcements (playtest: easy once you have the frigate). Probe, laser frigate: 4/5, lowest HP ~14%.
- Probe end of arc: ~171k + frigate (playtest: 162k + frigate).
- Builds are numbered (BuildInfo, shown on the HUD help line and the station screen, and in the zip name), starting at 10.1.
- Bug fixed: a bought ship now shows in the ship list at once; the fitting screen lists your ships (board from there while docked).

### 2026-12-03 — Arc pay and difficulty from the money (user: go)
- Principle: a player buys the best fit they can afford (no savings goal this early), so each mission is tuned against the best fit the arc's money buys at that point (`tests/probe_arc.gd`).
- Arc rewards: M1 25k, M2 75k, M3 50k, M4 100k, M5 25k (275k; was 550k).
- **Bounties replace decision D:** A 500 · B 1,500 · C 7,500 (were 1,500 / 4,000 / 20,000). Danger multipliers unchanged.
- End of arc (probe): owns the Patrol Frigate, fitted, with ~197k left (was ~680k + frigate in playtest).
- Measured site income after the cut (optimal bot, `tests/sim_combat.gd`): Patrol Frigate 0.36M/h Haven, 0.62M Ember, 1.03M Thornwall, 1.56M Deadreach. Still ~5x over the 5–8 h hours-to-Warden proposal. Loot is ~2/3 of site income (module drops ~35% per raider). **Open:** cut loot (module drop chances) next, then re-measure.
- Tutorial tips merged into the Ship Computer: its prompt panel, its voice, and prompts close themselves when you do the action (user, 2026-12-03).
- Generated combat sites pay +10% bounty (`site_bounty_bonus` in balance.tres; missions don't get it) (user, 2026-12-03). Station screen numbers missions from 1 again (tutorial is mission 0).

### 2026-12-03 — Tutorial and Reyne's call (user, playtest)
- The tutorial is not optional and isn't offered at the station: it starts by itself on a new game's first undock, guided by the **Ship Computer**. It can be skipped (two-click confirm); skipping counts as complete.
- Mission 1 is not accepted at the station. After the tutorial, the player flies free; after **10 Red Tithe kills** Reyne calls over comms and docking at Haven starts Mission 1 ("Concord wants you"). Missions 2–4 are still accepted at Reyne.
- Playtest fixes: corvette cap 250 GJ / 45 s (stable with one shield booster); missions harder (see intro-arc "Built tuning"); no kiting raiders in M2, M3 scatter 2.5 km; warping breaks all locks on and from you and NPCs give up on a target that warps; docking or jumping out of range warps you there and docks or jumps on landing; big centred UNDOCK button; wrecks not on the Combat overview tab; tracker names the mission's system.
- Saves from before this build are ignored (save version 2): a fresh start is clean.

## 2026-12-03 (evening) — Pursuit is in v1, as a minimal slice
- **Decision:** faction pursuit ships in v1 as step 12, built after step 11 (generated missions) and after the 10a measurements.
- **Scope:** Red Tithe only · band −2 scouts only · danger 2+ systems · "Tithe activity in system" alert + countdown · no tackle (escape always possible) · slow standing decay · Haven and all undocks stay safe.
- **Deferred:** band −5 squads, band −8 named hunters, tackle, paid standing reduction.
- **Why:** without pursuit, v1 has no pressure after the arc and isn't a survival game; v1 is where we find out if the alert/escape loop is fun, and v2 mining depends on it.
- **Gate:** first check kills-to-−2 and kills-to-−5 from the current standing weights. The arc costs only ~−1 Tithe and low-level kills are weighted light, so −2 may be unreachable in normal play. If it is, adjust weights (in `data/balance.tres`) before writing pursuit code.
- **Step 11 link:** Reyne's generated jobs are the main post-arc source of Tithe standing loss, so their standing weights decide when pursuit kicks in. Set them with the −2 check in mind.
- **Keep-or-cut test:** after playtesting, if the post-arc grind feels more annoying rather than tenser, cut pursuit. Nothing else depends on it.

## 2026-12-03 — Balance pass (from Claude Code's review of the balance docs)

**A. Doc merge**
- The design docs in this project are the base. The build has decisions the docs never got; Claude Code re-adds them into the docs (intro-arc build-decisions section, v1 spec):
  - M1 reward includes a **Light Autocannon + 400 rounds**.
  - New game starts with **10,000 credits and an empty hangar** (now in the v1 spec Start row).
  - Built tuning: crew strength, M3 heavy-then-scatter, probe results.
- After any build change that changes a design decision, the doc is updated in the same session. The project docs are the source of truth, not the build.
- CONFIRMED (Claude Code, 2026-12-03): the free corvette is the ship a new game starts in, and it can always be taken again at the station when you don't own one.

**B. Danger levels**
- Haven 0 · Ember 2 · Thornwall 3 · Deadreach 4. Only Haven moves (was 1).
- Danger 0 takes the build's former danger-1 values. Nothing else shifts.
- Haven "safe" = no pursuit, no hunters, no hostile spawns at/near station or undock. Instanced mission sites and player-chosen generated sites are allowed. Generated sites keep a minimum distance from the station.

**C. Arc payout** *(superseded by the late-evening entry: build playtest values)*
- M3 300k → 100k · M4 500k → 200k · M5 100k → 50k. M1 50k and M2 150k unchanged.
- Arc ≈ 655k incl. bounties ≈ frigate + Hull 2. Hull 3 (Warden) earned after the arc.
- Rewards rise or hold mission to mission; the hardest fight pays most.
- No hulls above 1.2M (3-hull budget stays).
- Rule: net income per hour must rise with danger.

**D. Bounties** *(superseded by the late-evening entry: build playtest values)*
- Use the build's values: type A 1,500 · type B 4,000 · type C 20,000. The sheet's earlier 1,000 / 12,000 were placeholders and are replaced.
- Rule: real build values replace sheet placeholders, never the reverse.

**E. Balance data file**
- All tunable numbers move into `data/balance.tres` before any rebalancing. C and D are then edits to that file.

**F. Measurement**
- Claude Code extends the probe into lazy-bot vs. optimal-bot sims and outputs measured stats in a form that pastes into the balance sheet (Combat tab).
- The sheet's combat targets (8 s TTK, 60 s survival) were examples. Real targets are set after measurement.

**Order:** A merge → B danger levels → E balance file → D bounties → C arc rewards → F measure → step 11 (generated missions). Pursuit is step 12 (see the evening entry above).

**Open** *(all resolved in the late-evening entry: hours target, combat targets; Thornwall < Ember fixed in build 11.1)*

**Status (Claude Code, 2026-12-03): step 10a built, shipped as part of step 10**
- A: done (docs merged, built tuning re-added to `intro-arc-static.md`).
- B: done. Haven is danger 0 and takes the old danger-1 values; Ember 2, Thornwall 3, Deadreach 4. Haven safety holds: hostiles only spawn in sites (min 15 km from the station, triggered within 10 km) and instanced mission sites.
- E: done. `data/balance.tres` (script `scripts/data/balance_data.gd`, read via `Balance.d()`) holds every global tunable: start wallet, insurance, sell rate, price drift, ammo lot, bounty/loot multipliers per danger, standing weights per danger, wingman fees and limits, site waves/names/trigger/clearance/respawn, warp and grid ranges, wreck/loot timers, AI salvage values. Per-danger tables fall back to the nearest lower level. **Per-entity numbers stay on their own resource:** base bounty on the enemy (`data/enemies/*.tres`), arc rewards on the mission (`data/missions/intro_static/*.tres`), hull/module stats on hulls/modules. balance.tres holds the multipliers that scale them.
- D: confirmed in data: A 1,500 · B 4,000 · C 20,000 (later replaced by playtest values, see the build entries above).
- C: done: M3 100k, M4 200k, M5 50k (mission files); later replaced by playtest values (build entries above).
- F: `tests/sim_combat.gd` runs lazy and optimal bots through one generated raider site per danger level in five fits (civilian corvette, corvette + M1 cannon, Patrol Frigate, Striker, Warden; 6 seeds each) and writes `docs/sheets/measured-combat.tsv` (paste into the Combat tab). ISK/hour = (bounties + avg loot sell value) per clear over (clear time + 120 s overhead).

**Measured (first run) — for setting real targets:**
- Civilian corvette: clears Haven (~3.5 min, 67–83% win), loses every danger-2+ site.
- Patrol Frigate (200k): wins every danger level; ~0.5M ISK/h at Haven, ~1.0M at Ember, ~1.6M at Thornwall, ~2.4M at Deadreach.
- Striker (450k): weaker than the Patrol Frigate (no drones): optimal bot only wins up to Ember; loses Thornwall and Deadreach.
- Warden (1.2M): wins everything, ~0.6M (Haven) to ~3.1M ISK/h (Deadreach).
- Income rises with danger at every tier (measured Thornwall > Ember, so the sheet's "Thornwall nets less" is not true of the build's site income).
- Hours to Warden from the end of the arc (~655k) in a Patrol Frigate at Thornwall: well under 1 h. The 5–8 h proposal needs income cut roughly 5–10x (bounty multipliers, waves or base bounties) or prices raised.
