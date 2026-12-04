# Space Game — v2 Design Spec (draft)

Status: **draft 2026-12-03**, revised the same night after the review against build 12.4 (decision log, "v2 spec review"). Structure decided; numbers are set **after the v1 playtest telemetry is in** (builds 12.3/12.4, same telemetry format; map system ID → danger when analysing). Not a build target until v1 is closed. v1 rules (`design/v1-design-spec.md`) still apply unless changed here. All tunables go in `data/balance.tres`.

## Theme
Mining is the **AFK grind**: safe and poor in Haven, attentive and lucrative in dangerous space. Combat stays the core pillar; mining is the alternative income with its own risk curve.

## Preconditions from v1 (check before building)
- **Pursuit keep-or-cut test** passed in playtest. Mining outside Haven relies on pursuit/raids as its pressure. If pursuit is cut, rethink danger 1+ mining.
- **Measured combat income per hour per danger** from telemetry. Mining pay is set relative to it.

## Mining
- **AFK rule:** only danger 0 (Haven) belts are AFK-safe: no pursuit, no raids, no natives. Low yield, low-value ore.
- **Danger 1+ belts:** richer ore, but mining raises Tithe heat, Tithe raid parties hunt miners, and belt natives spawn. The skill is reading spawns/alerts and reacting in time to escape with the hold. Pressure scales with danger.
- Mining lasers cycle automatically; the hold filling stops mining. No mining minigame.
- Net income per hour still rises with danger (v1 rule), and AFK Haven mining must pay clearly less than attentive combat.

## Ore
- **3 types:** common (Haven), mid (Cinder Belt/Ember/Thornwall), rich (Deadreach).
- **On death:** v1 own-wreck rule applies. Each cargo stack has a **50% chance to drop** into the wreck whole; it is not "50% of each stack". **Intended:** a hold with one ore type is an all-or-nothing coin flip. Raiders may loot the wreck first.

## Weapons, damage types and hull bonuses
**Principle:** weapons carry base stats; **hull bonuses create roles**. Any hull can fit any weapon, but a bonused hull does it far better. **Some hulls are bad in some systems or conditions, and that's intended** (user, 2026-12-03).

**Weapon families (base stats):**
| Family | Damage type | Base character |
|---|---|---|
| Autocannons | Kinetic | Short range, good tracking, **no capacitor use** (uses ammo) |
| Lasers | EM | Longer optimal, poorer tracking up close, **uses capacitor and charges** (Laser Charge S, 30-round magazine, as in v1) |

- **Two damage types: kinetic and EM.** Shields are weak to EM, armor is weak to kinetic. The build's thermal and explosive stay unused; lasers switch thermal → EM.
- Every hull/module has a resist per layer per type (v1 has one resist per layer): new code in step 1. Retrofit v1 weapons, enemies and resist modules.
- **Hull bonuses are new code** in step 1 (v1 has no bonus field).
- Cap-free autocannons vs cap-hungry lasers is a real fitting axis: autocannon boats keep their capacitor for tank and propulsion and shrug off cap drain; laser boats trade that for range, and need both capacitor and charges.
- Enemies: rogue mining drones deal EM; Tithe raiders mostly kinetic; Tithe Heavy keeps its laser.
- **Deadreach leeching crews stay as they are.** Laser boats suffer there; Deadreach is autocannon/Warden country. Accepted.

## Hull capabilities (v2 target profile)
Relative 1–5 ratings; real numbers set in build step 1. Warp-out times for v1 hulls are measured (build 12.1); the rest are targets.

| | Corvette | Patrol Frigate | Striker | Warden | Sniper | Mining hull |
|---|---|---|---|---|---|---|
| Bonus | none | autocannons + drones | laser tracking + laser damage | tank/resists | laser optimal range; ship speed and/or reduced prop capacitor use | mining yield + drone bay |
| Damage | 1 | 3 | **5** | 4 | 4 (at range) | 1 |
| Range band | close | close–mid | close | mid | **long** | — |
| Tracking | 2 | 3 | **5** | 3 | 1 | — |
| Tank | 1 | 3 | 2 (weak) | **5** | 1 | 2 |
| Speed | 4 (320) | **5** (frigate class: fastest, 300 → ~400) | 4 (380) | 2 (240) | 4 (~320–350) | 1 |
| Capacitor pressure | low | low | **high** | med | med (prop discounted) | med |
| Warp-out | 3.0 s | 3.6 s | 2.8 s | 5.5 s | ~3 s | slowest |
| Drones | – | bay 5, **drone damage bonus** | – | **10-drone bay, light drones only (no bonus)** | – | big bay (combat or mining) |
| Hold | small | med | small | med | small | huge |
| Price | free | 200k | 450k | 1.2M | **~700–800k, build-only** | **300k, build-only** |
| Strong in | Haven | Ember–Thornwall; burning in and holding targets | Thornwall, close fights | anywhere; Deadreach | open space, kiting slower enemies | belts |
| Weak against | everything past Ember | Deadreach; can't kill a Warden | leech crews, getting caught | slow to escape; frigates delay it | frigates; getting caught | anything that shoots back |

**Warden rule (user, 2026-12-03):** the apex hull, good at most things; it must survive or players lose a 1.2M ship constantly. **Ship weight matters in fights: a frigate cannot take on a Warden.** It can harass it and (once tackle exists) hold it, but not kill it alone. The other player hulls stay worth flying because each does one job better than the Warden *as a player choice*: the Striker hits harder up close, the sniper fights at range and moves fast, the miner mines, the Frigate is cheap to lose and the fastest. This is about why a player picks a hull, not about 1v1 duels.

**Warden drones (user, 2026-12-03):** a full flight of **light drones only**, no drone bonus. Their job is getting out: clearing the fast frigates it can't track, so it can leave (and, once tackle exists, killing the tackler). The Warden keeps its 10-drone bay; the Patrol Frigate (bay 5) stays the real drone boat through a real drone damage bonus (decided 2026-12-03 late night).

**Mining hull price (user, 2026-12-03):** 300k (recipe value), between the Frigate and the Striker. Reachable after a short post-arc grind. **Pay-back test:** Haven AFK mining in the mining hull pays back its 300k in ~2–3 h. Much longer and nobody builds it; much shorter and mining out-earns combat.

**Speed ladder (user, 2026-12-03):** frigates are the fastest class: they burn in and (once tackle exists) tackle fast. The sniper is faster than everything except frigates. So **frigates are the sniper's counter**.
- Numbers (decided after the 12.4 review): only the Patrol Frigate moves, 300 → ~400 (above the Striker's 380, so the Striker isn't nerfed). Tithe fast frigate ~400. Sniper ~320–350 (above raiders/scouts 280, below frigates). Everything else unchanged: Striker 380, Hired Gun 360, Corvette 320, Warden 240, Tithe Heavy 190; rogue mining drones slower than the sniper.

**Sniper rule:** it lives by keeping range, so it must out-pace what it fights. Bonus: ship speed and/or reduced capacitor use on propulsion modules (pick in step 7 after measuring). Target: sniper sustained speed > raiders, heavies and rogue mining drones; < frigate-class ships. Rogue mining drones are slow swarms, so the sniper can kite them in belts.

**Sniper may be the meta; it must not be risk-free (agreed 2026-12-03).** The counter is the **Tithe fast frigate** (see Enemies):
- Appears **mixed in**: 1–2 per raid party and per danger 2+ site, among slower raiders. Never a whole wave.
- Burns straight for the player and out-paces the sniper, so it can't be outrun forever.
- Counterplay: spot it on the overview and kill it first while it's still at range (light tank makes that possible), or warp out before it closes. If it gets close, the sniper's poor tracking and weak tank lose.
- **Measured target (step 7):** sniper on danger 3+ sites, lazy bot (no target priority) loses **30–50%**; optimal bot (kills the frigate first) loses **under 10%**. If both are near 0%, make the frigate faster or more frequent.

## Range must matter (needed by the sniper and the Striker)
- Range already matters for lasers: build 12.2 measured the optimal Striker winning Deadreach through orbit at laser range (100% → 50% without it). For the Frigate, orbit and prop made no difference.
- v2 extends weapon optimal/falloff and tracking so distance and transversal change applied damage for every weapon, and adds enemy behaviours that close or hold range. Re-measure: orbit/range choices must change win rates for every hull.
- Making the Striker a close brawler removes its current Deadreach edge (range control). It's a real step down there, accepted.

## Ship building (minimal)
- Fixed recipe per build-only hull (ore + credits), built at a station. No blueprints, research or queues.
- Ore can be bought at a markup, so build-only hulls don't force mining.
- Insurance on a built hull pays **50% of its recipe's ore value** at base price (roadmap rule, v1 insurance rate). The recipe's credit part is never insured.

## World
- **Belts in existing systems**, ore value scaling with danger.
- **New: the Cinder Belt** (Free Reach home), **danger 1** (the unused slot), linked to the current map, with Hearthstone station. Mid-tier ore.
- **Danger 1 means:** relatively safe, but you can still get ganked easily if you stop paying attention. Not AFK-safe. Raids and pursuit happen at low frequency, always with the alert + countdown, and are beatable by reacting. Undock at Hearthstone stays safe (v1 undock rule).
- **v1 rule change:** pursuit and raids are allowed at danger 1+ (v1 spawns them at 2+ only, because danger 1 had no system): `pursuit_min_danger` 2 → 1. Danger 0 stays fully safe.
- **Danger 1 needs its own entry in every danger-keyed table** in `balance.tres` (bounty, loot, site waves, enemy strength, heat, job pay, …). Tables fall back to the nearest lower level, so without entries danger 1 silently gets Haven's values.
- **Alert + countdown at every danger level** for raid parties and pursuit landings. The countdown must beat the slowest hull's warp-out (the mining hull).

## Enemies
- **Tithe raid parties:** new behaviour for the Red Tithe: hunt miners in danger 1+ belts; tied to pursuit heat.
- **Tithe fast frigate (new type):** frigate-class speed (~400), close-range autocannons, light tank, no tackle in v2. 1–2 mixed into raid parties and danger 2+ sites. The sniper's counter; also harasses miners and Wardens.
- **Belt natives: rogue mining drones.** Old automated miners gone feral; slow swarms, EM damage. Non-faction (no standing). Light precursor flavour only (don't spoil the Choir).

## Free Reach Compact
- Joins in v2. Home: Cinder Belt / Hearthstone. Agent: "Old Jory" Teague.
- **No linked standings** (v1 has none; decided 2026-12-03 late night). Standings move by action with per-faction weights: each of Jory's jobs carries an explicit Tithe penalty. Rival pair for the finale stays Free Reach ↔ Vashti once Vashti exists (story data, not a mechanic).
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
- **Warden drones vs fast frigates.** A full flight of lights may delete a light-tank frigate in seconds, which turns "harass and hold" into a non-event. Measure in step 7: a fast frigate should last long enough on a Warden to matter (delay it), but die before it can do real damage.
- **Tackle doesn't exist yet** (deferred past v1). The Warden's "won't escape" fear and frigates "holding" it only become real when tackle arrives; revisit the Warden's warp-out then.
- **Patrol Frigate speed 5 is a change from v1.** Re-measure the Frigate in step 1; faster may make it stronger at Ember/Thornwall than its targets.
- **Tithe standing drains from three sides** (Reyne's jobs, Jory's jobs, kills). Re-check kills/actions-to-−2 and −5 with v2 standing weights.
- **Cinder Belt is where Free Reach work happens, and Free Reach work costs Tithe standing.** Low Tithe standing raises pursuit intensity (band × danger), so Jory's home can quietly become dangerous for loyal Reach players. Check that danger 1 × low bands still reads as "relatively safe".
- **Escort jobs are the classic pain point.** The barge must be tanky, follow a fixed path, and fail only if it actually dies.
- **Range rework touches all v1 combat balance.** Do it together with damage types and hull bonuses (step 1) so v1 balance is re-measured once, not twice.
- **Scope:** mining, building, 2 hulls, a new system, 3 enemy behaviours/types, damage types, range, hull bonuses, scanning and a faction. Build in order and perfect each before the next.

## Order of build (draft)
1. Damage types + weapon base stats + hull bonuses + speed ladder + Warden light-drone bay + range/tracking rework, retrofitted into v1 weapons/enemies/resists/hulls; re-measure v1 balance (bots; Striker by user playtest). — **built 2026-12-03, build 13.1** (numbers and measurements: decision log "v2 step 1 built"; Striker playtest still to do).
*(Between 1 and 2: the ambient slice, builds 14.x — `design/roadmap.md`, `design/ambient-layer-proposal.md`.)*
2. Mining modules + belts in existing systems + 3 ore types; Haven AFK mining.
3. Ore market (sell + buy at markup).
4. Danger 1+ belts: Tithe raid behaviour + heat while mining.
5. Belt natives (rogue mining drones).
6. Ship building + dedicated mining hull (300k recipe, drone bay, mining drones). Pass: Haven AFK pay-back ~2–3 h.
7. Sniper hull (build-only) + Tithe fast frigate enemy. Sniper bonus (speed and/or prop cap) chosen by measurement. Pass: lazy-bot sniper loses 30–50% of danger 3+ sites, optimal under 10%; fast frigate delays a Warden without dying instantly. The fast frigate joins danger 2+ sites, so **re-measure every hull** at Ember/Thornwall/Deadreach against the v1 targets.
8. Cinder Belt system (danger 1) + Hearthstone + Free Reach standing.
9. Scanner module.
10. Old Jory jobs (quota, escort, survey) + lanternite anomaly.

## OPEN
- None blocking. Numbers wait for v1 playtest telemetry.
