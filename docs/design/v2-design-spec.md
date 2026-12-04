# Space Game — v2 Design Spec (draft)

Status: **draft 2026-12-03, revised after Claude Code's review against build 12.4** (see `design/decision-log.md`, 2026-12-03 "v2 spec review"). Structure decided; numbers are set **after the v1 playtest telemetry is in** (build 12.4 is the playtest build; same telemetry format as 12.3). Not a build target until v1 is closed. v1 rules (`design/v1-design-spec.md`) still apply unless changed here. All tunables go in `data/balance.tres`.

## Theme
Mining is the **AFK grind**: safe and poor in Haven, attentive and lucrative in dangerous space. Combat stays the core pillar; mining is the alternative income with its own risk curve.

## Preconditions from v1 (check before building)
- **Pursuit keep-or-cut test** passed in playtest. Mining outside Haven relies on pursuit/raids as its pressure. If pursuit is cut, rethink danger 1+ mining.
- **Measured combat income per hour per danger** from telemetry. Telemetry records the system ID; each system has a fixed danger level, so map system → danger when analysing. No new build needed.

## Mining
- **AFK rule:** only danger 0 (Haven) belts are AFK-safe: no pursuit, no raids, no natives. Low yield, low-value ore.
- **Danger 1+ belts:** richer ore, but mining raises Tithe heat, Tithe raid parties hunt miners, and belt natives spawn. The skill is reading spawns/alerts and reacting in time to escape with the hold. Pressure scales with danger.
- Mining lasers cycle automatically; the hold filling stops mining. No mining minigame.
- Net income per hour still rises with danger (v1 rule), and AFK Haven mining must pay clearly less than attentive combat.

## Ore
- **3 types:** common (Haven), mid (Cinder Belt/Ember/Thornwall), rich (Deadreach).
- **On death:** v1 own-wreck rule applies (matches the build). Each cargo stack has a **50% chance to drop** into the wreck whole; it is not "50% of each stack". **Intended:** a hold with one ore type is an all-or-nothing coin flip. Raiders may loot the wreck first.

## Weapons, damage types and hull bonuses
**Principle:** weapons carry base stats; **hull bonuses create roles**. Any hull can fit any weapon, but a bonused hull does it far better. **Some hulls are bad in some systems or conditions, and that's intended** (user, 2026-12-03).

**Weapon families (base stats; build 12.4 values where they exist):**
| Family | Damage type | Base character |
|---|---|---|
| Autocannons | **Kinetic** | Short range (optimal ~1,000), good tracking, **no capacitor use**, uses ammo |
| Lasers | **EM** | Longer range (optimal ~2,500), poorer tracking up close, **uses capacitor and laser charges** (Laser Charge S, 30-round magazine; kept) |

**Damage types (decided 2026-12-03):**
- v2 uses **two types: kinetic and EM.** The build already has four (kinetic, thermal, em, explosive); thermal and explosive stay unused. Lasers/Laser Charge S switch from thermal to EM.
- **Layer weakness:** shields are energy-based and weak to **EM**; armor is weak to **kinetic**. Lasers strip shields, autocannons chew armor.
- **Resistance becomes per layer per type.** Today resistance is per layer only and ignores type. This is new code in step 1, not a retrofit.
- Consequences: shield tankers suffer against EM sources (rogue mining drones, Tithe Heavy's laser, laser boats); armor tankers suffer against kinetic sources (Tithe raiders, fast frigates). Tank type becomes a real choice per system/activity.
- Cap-free autocannons vs cap-hungry lasers is still a fitting axis: autocannon boats keep their capacitor for tank and propulsion and shrug off cap drain.
- **Deadreach leeching crews stay as they are.** Laser boats suffer there; Deadreach is autocannon/Warden country. Accepted.

**Hull bonuses:** no bonus field exists in build 12.4. Bonuses are **new code in step 1**.

## Hull capabilities (v2 target profile)
Relative 1–5 ratings except speed (build units). Real numbers set in build step 1. Warp-out times are measured (build 12.1, confirmed against 12.4 align times); the rest are targets.

| | Corvette | Patrol Frigate | Striker | Warden | Sniper | Mining hull |
|---|---|---|---|---|---|---|
| Bonus | none | autocannons + **drone damage** | laser tracking + laser damage | tank/resists | laser optimal range; ship speed and/or reduced prop capacitor use | mining yield + drone bay |
| Damage | 1 | 3 | **5** | 4 | 4 (at range) | 1 |
| Range band | close | close–mid | close | mid | **long** | — |
| Tracking | 2 | 3 | **5** | 3 | 1 | — |
| Tank | 1 | 3 | 2 (weak) | **5** | 1 | 2 |
| Speed (now → v2) | 320 → 320 | **300 → ~400** | 380 → 380 | 240 → 240 | new: ~320–350 | new: slowest player hull |
| Capacitor pressure | low | low | **high** | med | med (prop discounted) | med |
| Warp-out | 3.0 s | 3.6 s | 2.8 s | 5.5 s | ~3 s | slowest |
| Drones | – | bay 5, **bonused** | – | bay 10, light only, **no bonus** | – | big bay (combat or mining) |
| Hold | small | med | small | med | small | huge |
| Price | free | 200k | 450k | 1.2M | **~700–800k, build-only** | **300k, build-only** |
| Strong in | Haven | Ember–Thornwall; burning in and holding targets | Thornwall, close fights | anywhere; Deadreach | open space, kiting slower enemies | belts |
| Weak against | everything past Ember | Deadreach; can't kill a Warden | leech crews, getting caught | slow to escape; frigates delay it | frigates; getting caught | anything that shoots back |

**Warden rule (user, 2026-12-03):** the apex hull, good at most things; it must survive or players lose a 1.2M ship constantly. **Ship weight matters in fights: a frigate cannot take on a Warden.** It can harass it and (once tackle exists) hold it, but not kill it alone. The other player hulls stay worth flying because each does one job better than the Warden *as a player choice*: the Striker hits harder up close, the sniper fights at range and moves fast, the miner mines, the Frigate is cheap to lose and the fastest. This is about why a player picks a hull, not about 1v1 duels.

**Drones (user, 2026-12-03):** the Warden keeps its 10-drone bay of light drones, with **no drone bonus**; their job is getting out (clearing fast frigates it can't track; once tackle exists, killing the tackler). The Patrol Frigate (bay 5) gets a real **drone damage bonus**, so it stays the better drone boat per drone. All drones are light in the build.

**Speed ladder (user, 2026-12-03):** frigates are the fastest class: they burn in and (once tackle exists) tackle fast. Only the Patrol Frigate moves (300 → ~400, above the Striker's 380, so the Striker isn't nerfed further). Fast Tithe frigate ~400. Sniper ~320–350: faster than raiders/scouts (280), Tithe Heavy (190) and rogue drones (170); slower than frigates. Hired Gun (360), Corvette (320), Warden (240) unchanged.

**Sniper rule:** it lives by keeping range, so it must out-pace what it fights. Bonus: ship speed and/or reduced capacitor use on propulsion modules (pick in step 7 after measuring). Rogue mining drones are slow swarms, so the sniper can kite them in belts.

**Sniper may be the meta; it must not be risk-free (agreed 2026-12-03).** The counter is the **Tithe fast frigate** (see Enemies):
- Appears **mixed in**: 1–2 per raid party and per danger 2+ site, among slower raiders. Never a whole wave.
- Burns straight for the player and out-paces the sniper, so it can't be outrun forever.
- Counterplay: spot it on the overview and kill it first while it's still at range (light tank makes that possible), or warp out before it closes. If it gets close, the sniper's poor tracking and weak tank lose.
- **Measured target (step 7):** sniper on danger 3+ sites, lazy bot (no target priority) loses **30–50%**; optimal bot (kills the frigate first) loses **under 10%**. If both are near 0%, make the frigate faster or more frequent.

**Mining hull price (user, 2026-12-03):** 300k (recipe value), between the Frigate and the Striker. **Pay-back test:** Haven AFK mining in the mining hull pays back its 300k in ~2–3 h.

## Range must matter (needed by the sniper and the Striker)
- Range already matters for lasers: build 12.2 measured the optimal Striker winning Deadreach through orbit at laser range (100% → 50% without it). For the Frigate, orbit and prop made no difference.
- v2 extends weapon optimal/falloff and tracking so distance and transversal change applied damage for every weapon, and adds enemy behaviours that close or hold range. Re-measure: orbit/range choices must change win rates for every hull.
- The Striker is a close brawler on the long-range weapon family; its tracking/damage bonuses make that work. It is the hull most likely to feel wrong: human playtest (below).

## Ship building (minimal)
- Fixed recipe per build-only hull (ore + credits), built at a station. No blueprints, research or queues.
- Ore can be bought at a markup, so build-only hulls don't force mining.
- **Insurance for built hulls:** pays **50% of the recipe's ore value** at base price, like any other hull's 50%. The credit part of the recipe is never insured.

## World
- **Belts in existing systems**, ore value scaling with danger.
- **New: the Cinder Belt** (Free Reach home), **danger 1** (the unused slot), linked to the current map, with Hearthstone station. Mid-tier ore.
- **Danger 1 means:** relatively safe, but you can still get ganked easily if you stop paying attention. Not AFK-safe. Raids and pursuit happen at low frequency and are beatable by reacting. Undock at Hearthstone stays safe (v1 undock rule).
- **Danger 1 needs its own data.** Danger tables fall back to the nearest lower level, so today a danger 1 system behaves like Haven (no pursuit, no heat, Haven bounties and loot). The Cinder Belt needs explicit danger-1 entries in **every** danger-keyed table in `balance.tres`, and `pursuit_min_danger` drops from 2 to 1. Danger 0 stays fully safe.

## Raid and pursuit warnings
- **Every raid party and every pursuit landing, at every danger level, comes with the alert and countdown.**
- The countdown must beat the **slowest** hull's align/warp-out, which is now the mining hull. `pursuit_warning` already requires beating every hull's align time; the same rule covers raids.

## Enemies
- **Tithe raid parties:** new behaviour for the Red Tithe: hunt miners in danger 1+ belts; tied to pursuit heat.
- **Tithe fast frigate (new type):** speed ~400, close-range autocannons (kinetic), light tank, no tackle in v2. 1–2 mixed into raid parties and danger 2+ sites. The sniper's counter; also harasses miners and Wardens.
- **Belt natives: rogue mining drones.** Old automated miners gone feral; slow swarms (170), EM damage. Non-faction (no standing). Light precursor flavour only (don't spoil the Choir).

## Free Reach Compact
- Joins in v2. Home: Cinder Belt / Hearthstone. Agent: "Old Jory" Teague.
- **Standing: no linked standings** (they don't exist in the build, and v2 doesn't add them). Standings move by action, each with its own weight per faction. **Jory's jobs carry an explicit Tithe standing penalty per job** next to the Free Reach gain; Tithe kills already give Concord + and Tithe −. Rival pair for the finale stays Free Reach ↔ Vashti once Vashti exists.
- **Jory's jobs:** mining quotas (deliver X of an ore type to Hearthstone), escort (protect a Reach mining barge through a raid), survey/scan (scan belts in a system).
- Story: lanternite foreshadowing only — rare static-ore anomaly + Jory flavour; finding it counts toward the Act 1 trigger.

## Scanning (new mechanic, needed by survey jobs and the anomaly)
- v1 has no scanning. v2 needs a minimal version: a scanner module that reveals belt contents/anomalies in the current system. One module and one result panel; no probe minigame.

## Testing
- **Striker: human playtest** (user plays it). A weak-tank brawler lives on range control the lazy bot doesn't do; if no bot can fly it fairly, the user's own playtest sets its targets.
- **Sniper:** lazy vs optimal bot loss-rate target above (step 7).
- **Mining hull:** pay-back test above (step 6).
- Other hulls: lazy/optimal bots as in v1.

## Known risks
- **Warden as apex.** Check after step 1 that players still have a reason to fly the specialists (measured income/hour per hull per activity). If the Warden out-earns every specialist in every activity, the other hulls stop mattering at the top end.
- **Warden drones vs fast frigates.** Ten light drones may delete a light-tank frigate in seconds, which turns "harass and hold" into a non-event. Measure in step 7: a fast frigate should last long enough on a Warden to matter (delay it), but die before it can do real damage.
- **Tackle doesn't exist yet** (deferred past v1). The Warden's "won't escape" fear and frigates "holding" it only become real when tackle arrives; revisit the Warden's warp-out then.
- **Patrol Frigate 300 → ~400 is a big change.** Re-measure the Frigate in step 1; faster may make it stronger at Ember/Thornwall than its targets.
- **Layer weakness changes every v1 fight.** Shield vs armor tank against EM vs kinetic shifts all 12.x tuning; it's part of the step 1 re-measure.
- **Tithe standing drains from several sources** (Concord-side kills, Jory's job penalty, Tithe kills). Re-check kills/actions-to-−2 and −5 with v2 weights.
- **Cinder Belt is where Free Reach work happens, and Free Reach work costs Tithe standing.** Low Tithe standing raises pursuit intensity (band × danger), so Jory's home can quietly become dangerous for loyal Reach players. Check that danger 1 × low bands still reads as "relatively safe".
- **Escort jobs are the classic pain point.** The barge must be tanky, follow a fixed path, and fail only if it actually dies.
- **Range rework touches all v1 combat balance.** Do it together with damage types and hull bonuses (step 1) so v1 balance is re-measured once, not twice.
- **Scope:** mining, building, 2 hulls, a new system, 3 enemy behaviours/types, damage types with layer weakness, range, hull bonuses, scanning and a faction. Build in order and perfect each before the next.

## Order of build (draft)
1. Damage types (kinetic + EM, per-layer-per-type resists, shield weak to EM, armor weak to kinetic) + weapon base stats + **hull bonus system (new code)** + speed ladder (Frigate → ~400) + Frigate drone bonus + range/tracking rework, retrofitted into v1 weapons/enemies/resists/hulls; re-measure v1 balance (bots; Striker by user playtest). — **built 2026-12-03, build 13.1** (numbers and measurements: decision log "v2 step 1 built"; Striker playtest still to do).
*(Between 1 and 2: the ambient slice, builds 14.x — `design/roadmap.md`, `design/ambient-layer-proposal.md`.)*
2. Mining modules + belts in existing systems + 3 ore types; Haven AFK mining.
3. Ore market (sell + buy at markup).
4. Danger 1+ belts: Tithe raid behaviour + heat while mining; warning beats the slowest hull.
5. Belt natives (rogue mining drones).
6. Ship building + dedicated mining hull (300k recipe, drone bay, mining drones); built-hull insurance (50% of ore value). Pass: Haven AFK pay-back ~2–3 h.
7. Sniper hull (build-only) + Tithe fast frigate enemy. Sniper bonus (speed and/or prop cap) chosen by measurement. **Re-measure all hulls** (the fast frigate changes Thornwall/Deadreach tuning for everyone). Pass: lazy-bot sniper loses 30–50% of danger 3+ sites, optimal under 10%; fast frigate delays a Warden without dying instantly.
8. Cinder Belt system (danger 1, own entries in every danger table, `pursuit_min_danger` 1) + Hearthstone + Free Reach standing.
9. Scanner module.
10. Old Jory jobs (quota, escort, survey; each with its Tithe penalty) + lanternite anomaly.

## OPEN
- None blocking. Numbers wait for v1 playtest telemetry.
