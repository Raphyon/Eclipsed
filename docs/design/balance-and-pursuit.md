# Space Game — Balance, Danger Levels & Faction Pursuit

Status: draft 2026-12-03, decisions added 2026-12-03 (see `design/decision-log.md`). Conclusions from a design discussion. All numbers are **starting targets** to verify by sim, then playtest. Related: `design/v1-design-spec.md`, `design/intro-arc-static.md`, `design/roadmap.md`.

**Balance sheet:** https://claude.ai/artifact/WCTv3avQrwu5ZQmULh2MLZ (sheets: Economy, Arc, Combat, Pursuit). Placeholder values are labelled; the sheet is the source of truth for target numbers.

## 1. How we balance
Math sets the skeleton; sims check it; playtesting tunes the last ~20% (feel, confusion, exploits).

**Three numbers to model:**
- **Combat:** time-to-kill (TTK) = enemy EHP ÷ player DPS, both directions. Set targets per danger tier (e.g. corvette kills a type B in ~8 s, survives ~60 s vs 2 of them).
- **Economy:** credits per hour per activity vs. price of the next hull → **hours to next ship** (the pacing number).
- **Risk:** expected loss per hour = death chance × (unrecovered fittings + 50% hull). Net income = gross − expected loss.

**Rules:**
- Story rewards are one-time lumps; generated content is a rate. Compare both as **credits per hour**.
- All tunable numbers live in one data file: **`data/balance.tres`** (decided 2026-12-03). No magic numbers in code. It must exist before any rebalancing.
- **Targets are set as hours to the next hull**, not as credits per hour. Credits per hour is tuned to hit the hours target.
- **Net per hour must rise with danger.** If expected losses outgrow rewards at a higher danger level, nobody goes there.
- **Real build values beat sheet placeholders.** Measured stats and build values replace the sheet's guesses, never the other way round.

## 2. Testing without playtesters
- **Headless Godot sims:** run every fight 100–1000× per hull/fit/tier; log win rate, TTK, damage taken.
- **Lazy bot vs. optimal bot:** lazy (sits and shoots) and optimal (perfect kiting). If lazy wins easily → too easy. If only optimal wins → too hard.
- **Economy bot:** loops undock → site → loot → dock; reports credits/hour and hours to next hull.
- **Exploit search:** brute-force fit combinations; flag DPS/tank outliers.
- **Telemetry in own play:** log deaths, time per mission, credits over time, module usage.
- **Fresh eyes:** 2–3 weeks away before replaying; record and review sessions; play with handicaps (worst fit, no drones, no tooltips).
- **Real humans (before locking numbers):** itch.io private build, r/playmygame, Godot / space-game Discords, later Steam Playtest. 3–5 strangers, recorded, no help. In-game feedback key (screenshot + game state + note).
- Sims only verify the targets you give them. Wrong targets get confirmed, not caught.

## 3. Arc payout (decided 2026-12-03)
**Problem:** the original arc paid 50k + 150k + 300k + 500k + 100k = 1.1M plus bounties ≈ 1.19M in ~40 min. That is the 1.2M top hull: the arc handed out the whole v1 progression, and income dropped ~10× afterwards.

**Superseded in the build (decision log 2026-12-03):** bounties are A 1,000 · B 3,000 · C 15,000 base (sites +10%, missions ×0.5) and the arc pays M1 25k · M2 75k · M3 50k · M4 100k · M5 25k after playtests. The numbers below are the original plan.

**Decision:**
- New arc rewards: M1 50k · M2 150k · **M3 100k · M4 200k · M5 50k** = 550k. Rewards rise or hold from mission to mission; the hardest fight (M4) pays the most.
- With build bounties (A 1,500 · B 4,000 · C 20,000) the arc pays ≈ **655k** (550k + ~105k bounties).
- That's almost exactly frigate (200k) + Hull 2 (450k) = 650k. Any module purchase or loss means a short grind for Hull 2, which teaches the post-arc loop. Hull 3 (Warden, 1.2M) is earned after the arc.
- No extra hulls above 1.2M: the v1 budget stays at 3 hulls.
- Generated-site and Reyne-job income gets tuned to the hours-to-Warden target (OPEN, below), not to a credits-per-hour figure.

**Known issue (sheet, placeholder values):** Thornwall nets ~204k/h vs Ember ~251k/h, so higher danger pays less once losses are counted. Fix in the build once real values are measured (rule: net per hour rises with danger).

## 4. Difficulty intent
"Challenging over time" must be defined in numbers, or hard and broken look the same.
- **Target win rate per danger tier** (starting values): danger 0 ~95%, danger 1 ~90%, danger 3 ~70%, danger 5 ~40%.
- **Recovery time after death** (play-hours to get back to pre-loss state) is the main pressure knob. Currently set by 50% insurance + 50% wreck survival.
- **Curve:** stepped with plateaus (player gets to feel strong), not a straight climb.
- **Fairness:** every death should be readable (overcommitted, ignored capacitor, ignored alert).
- **Driver of "over time":** faction pursuit (section 6). The world pushes back; the player doesn't only choose harder sites.

## 5. System danger level
Danger level is a fixed per-system attribute.

**System values (decided 2026-12-03):** Haven **0** · Ember **2** · Thornwall **3** · Deadreach **4**.
- Only Haven moves (it was 1 in the build). Danger 0 takes the build's former danger-1 values (bounty multipliers, standing weights, site waves). Nothing else shifts.

| Danger | System | Concord presence | Tithe hunters | Site rewards |
|---|---|---|---|---|
| 0 | Haven | Police respond | Never | Low |
| 1–2 | Ember (2) | Slow response | Scouts at band −2, squads at −5 | Medium |
| 3+ | Thornwall (3), Deadreach (4) | None | All bands; tackle allowed | High |

**What "safe" means in Haven (danger 0):**
- No pursuit, no hunters, no hostile spawns at or near the station/undock.
- **Allowed:** instanced mission sites (arc M1, M2) and generated sites the player chooses to warp to.
- Generated sites keep a minimum distance from the station, so no site can sit on the undock.

- Haven (danger 0) is the guaranteed safe zone → prevents the undock death loop.
- Later (v3) policed space for crime/security status = danger ≤ X. No new concept needed.
- **Risk:** with 3–5 systems, each tier has ~1 system. If danger 3 is too hot at bad standing, high rewards become unreachable. Sim Thornwall income/hour at −5 and −8 before committing.

## 6. Faction pursuit (standing = heat)
Decision: falling standing with a faction makes it hunt you. **Pursuit intensity = standing band × system danger.**

**Bands (Red Tithe first, data model for any faction):**
| Standing | Pursuit |
|---|---|
| > −2 | None |
| −2 | Occasional scouts |
| −5 | Hunter squads |
| −8 | Named hunter + heavy groups |

**Rules:**
1. **Triggered, not random:** spawns on entering their systems, lingering at gates, or after kill streaks. The player can see why it happens.
2. **Warning before the hit** (see section 7).
3. **Safe zones:** no spawns in danger-0 systems or on any station undock.
4. **Decay + paid reduction:** standing drifts back slowly while avoiding them; can be lowered with payment/favours. Gives a choice: lay low or push on.
5. **Hunter strength scales with standing band, not with the player's ship.** Otherwise upgrades feel pointless.
6. **Cap:** pursuit tops out at the −8 band. No endless escalation.

**Known problems to design around:**
- **Story forces heat:** every arc mission gives Red Tithe −. Tune the arc with pursuit active.
- **Snowball:** killing hunters lowers standing further → bigger hunters. Solved by the cap + decay. Consider reduced standing loss for killing hunters.
- **Death loop:** dock-only saves + undock camping = softlock. Solved by the safe-zone rule.
- **No way back in v1:** Fennick Lowe's reset is v3. Decay/payment is the v1 release valve.

**Sim targets:** hunter encounters per hour per band, survival rate in the expected hull per band, time to decay one band. Starting values in the sheet's Pursuit tab.

## 7. Alert and escape
Applies to combat sites in v1 and to mining/hauling later (v2).

**Core equation:** warning time (alert → hunters land) vs. escape time (align + warp-up).
- Warning > escape → an attentive player always gets away.
- Warning < escape → never gets away.
- Target: attentive players escape, distracted players don't.

**Layers:**
1. **Scanner / sensor module** extends detection range = more warning time. Costs a slot.
2. **Alert tiers:** "Tithe activity in system" → "Hunters warping to your location (X s)".
3. **Tackle (warp blocking):** only on higher-band hunter types. Without it there's no threat; with too much, it's the death loop.
4. **Counterplay to tackle:** warp-block-resist module (costs a slot), or kill the tackler first.
5. **Slow ships escape worse:** heavy/mining/hauling hulls align slowly and need the scanner more. Built-in risk for profitable activities.
6. **Escaping still costs:** site abandoned, loot lost, hunters camp that site for a while. Escape saves the ship, not the income.

**Sim targets (starting values):** escape success ~95% with scanner + immediate reaction, ~60% with late reaction. Income lost per escape.

## 8. Built tuning (build 11.2, 2026-12-03 late evening)
All numbers in `data/balance.tres`; measured with `tests/sim_combat.gd` (12 seeds, lazy and optimal bots; tables in `docs/sheets/measured-combat.tsv` and `measured-jobs.tsv`).

**Difficulty: danger has teeth.** Generated sites and Reyne's jobs scale enemy HP and damage by danger (`enemy_strength` 1.0 / 1.06 / 1.09 / 1.09) and add Tithe Heavies to site waves (Thornwall 3 · 3 · 2+1H, Deadreach 3 · 3+1H · 2+1H). The arc's missions are not scaled.

Lazy-bot site win rate, measured (target):
| Hull | Haven | Ember | Thornwall | Deadreach |
|---|---|---|---|---|
| Corvette + M1 | 100 (100) | 67 (70) | 0 (≤30) | 0 (0) |
| Patrol Frigate | 100 (100) | 100 (95) | 83 (75) | 33 (30) |
| Striker | 100 (100) | 100 (100) | 100 (85) | 58 (55) |
| Warden | 100 (100) | 100 (100) | 100 (100) | 83 (85) |

**Striker (450k):** 4 high · 2 mid · 3 low, PG 72, capacitor 370 / 50 s, shield 480 · armor 560 · structure 520, no drones. Reference fit (build 12.1, user: gyro → plate): 4 lasers, afterburner, shield booster, armor repairer, 2 plates. Applied DPS vs the Patrol Frigate +15–23% (lazy) / +17–24% (optimal); EHP 2,263 vs 1,755 (+29%). Lazy win rate: Thornwall 100, Deadreach 17 (target 85 / 55).

**Economy.** Generated-site kills pay `site_bounty_scale` (0.44 / 0.29 / 0.40 / 1.28) of the bounty and roll loot at `site_loot_scale` (0.40 / 0.26 / 0.36 / 1.16) of the drop chances, by danger. Deadreach pays steeply because deaths there are expected. M1 pays 65k (was 25k) to keep the arc's money where the playtest put it (the 10 Haven kills before Reyne's call pay less now).
- **Hours from end of arc to a fitted Warden: 2.9 h lazy-bot time** (target ~3 h ≈ 6 h human). Fastest path: Patrol Frigate on Ember jobs (259k/h) → Striker on Thornwall jobs (920k/h) → Warden. Frigate straight to Warden: 4.4 h.
- **Net per hour rises with danger** for the post-arc hulls: Striker 214k → 244k → 747k → 818k; Warden 214k → 246k → 732k → 1,826k; Patrol Frigate 185k → 207k → 248k, then 134k at Deadreach (67% deaths: it's not a Frigate system). Net = credits × win rate − deaths × (50% hull + 50% modules).
- The corvette is exempt from the rise rule: Ember is its stretch (67% win), Haven is where it earns (123k/h).

**Standing.** Concord's per-kill weights now equal the Tithe's (+0.001 / 0.002 / 0.004 / 0.008 by danger), on the same diminishing formula: change = weight × distance to the cap.

**Deadreach crews (build 12.2).** The optimal bot beat Deadreach on two habits (ablation, Frigate: 92% → 25% without focus fire on the weakest target, → 33% without pulsing reps; orbit and prop didn't matter). Generated Deadreach sites now field crews that counter both (`crew_traits` in balance.tres; generated sites only, not Reyne's jobs or pursuit):
- **Linked hulls:** every hit is shared evenly across live crewmates within 6 km, so kill order stops mattering and nobody dies early.
- **Leeching guns:** each hit drains 20% of your *current* capacitor. A banked capacitor bleeds away; an empty one loses little.
- **Strength 0.6** (was 1.09) so the lazy bot stays near its targets.

Deadreach site win rate, 24 seeds, lazy / optimal (target lazy): Frigate 29 / 17 (30) · Striker 54 / 100 (55) · Warden 100 / 100 (85).

**Hours, end of arc → fitted Warden (build 12.2; optimal 0.9 h accepted by the user, item closed):** lazy bot **3.0 h** (Frigate on Thornwall sites 250k/h → Striker on Thornwall jobs 874k/h). Optimal bot **0.9 h** (Frigate on Thornwall sites 643k/h → Striker on Deadreach sites ~4.0M/h); Frigate straight to the Warden 1.8 h. Before: 0.4 h.
- **Why not 1.5 h:** the remaining route is the Striker at Deadreach. With its lazy target at 55%, the optimal bot (+10–20 points allowed) wins ≥ 65–75%, which still nets ≥ ~1.5–2M/h there, so ≥ 1.5 h can't be reached through enemy behaviour alone. The optimal Striker's edge there is range control (orbiting at laser range: 100% → 50% without it). Tried and rejected: reinforcement streams, pack rage, webbing hits, better enemy tracking, heavier waves (all hit the lazy bot as hard or harder).

## 9. Pursuit as built (step 12, build 12.1)
Minimal slice (decision log 2026-12-03 evening). Code: `scripts/world/pursuit.gd`; numbers: `data/balance.tres` (`pursuit_*`, `standing_decay*`); test: `tests/pursuit_scenario.tscn`.
- **Who and where:** Red Tithe; band −2 (standing ≤ −2) sends **Tithe Scouts** (2–3 raiders, strength 1.0 from the band, not your ship) in danger 2+ systems. Haven and the undock are never hit (hunters never land within 15 km of a station).
- **Trigger (heat, threshold 100):** entering a system +8 / 10 / 12 (danger 2 / 3 / 4); time in space +0.6 / 0.8 / 1.0 per minute (×3 within 8 km of a stargate); each Tithe kill +0.6 / 0.8 / 1.0. Each system keeps its own heat; it cools 0.5 per minute while you're elsewhere or docked. Not saved.
- **Alert:** "RED TITHE ACTIVITY IN <SYSTEM>" while heat builds; at the threshold "HUNTERS WARPING TO YOUR LOCATION: 30 s" (blinking). Reyne warns you on comms the first time.
- **Escape:** the 30 s warning beats every hull's warp-in from standstill (corvette 3.0 s, Frigate 3.6, Striker 2.8, Warden 5.5; margin ≥ 24.5 s vs the 15 s target). No tackle.
- **Landing:** if you're still within 20 km of where they were sent, they land 3–5 km from you and attack. Otherwise they land at the old spot and camp it for 5 min (marked "Red Tithe hunters" on the overview), then leave. Scouts pay site-rate bounties.
- **Decay:** Tithe standing climbs back toward 0 by 0.15 per hour undocked, starting 10 min after your last Tithe kill. Concord doesn't decay.
- **Expected encounters per hour at band −2 (model from measured kill rates):** Ember sites ~0.9 · Ember jobs ~1.0 · Thornwall jobs ~1.0 · Thornwall sites ~1.3 · Deadreach jobs ~1.2 · Deadreach sites ~1.6. Passing through Ember on the way to Thornwall adds ~0.5. Sheet target: 1 per hour at danger 1–2.
- **When it starts:** the arc ends at Tithe −1.48; −2 comes after ~0.4 h of Thornwall jobs or ~0.5 h of Ember jobs.

## Open
- Paid standing reduction (after v1's slice). Decay rate 0.15/h is a first guess: playtest.
- Reduced standing loss for killing hunters: yes/no.
- Haven pre-arc income is low again (a site raider pays 1,320 + loot; corvette ~120k/h). The arc's M1 carries the early money.
- Striker after the plate swap: DPS lead now below +25%, EHP +29% (target +20%), Deadreach lazy win 17% (target 55).
