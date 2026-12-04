# Space Game — Story Overview ("The Lantern")

Status: draft 2026-12-02. This is the master story doc. Details: `design/story-finale.md` (Act 4), `design/factions-and-characters.md` (factions and characters). Build order follows `design/roadmap.md`. Only the intro arc is in v1.

## Premise
Two hundred years ago the jump-gate network collapsed ("the Severance"). Known space shrank to a handful of connected systems. Concord held the core together, the Red Tithe preyed on the gaps, the Vashti Combine rebuilt the shipyards, and the Free Reach colonies survived alone on the edge.

The story begins when a dead precursor relay, **the Lantern**, turns itself back on and starts reopening gates into unclaimed space full of ore, wrecks and precursor tech. Every faction races for it. Nobody knows that the Lantern is part of a sleeping network, **the Choir**, and that the factions' own citadels were built on its relay nodes.

## Sandbox rules for the story
1. **The story is never required.** No ship, module, system or market is locked behind the story, except the story's own unique rewards and the finale. Anything a story step asks you to build or buy (e.g. the Act 3 hazard-rated hull) must also be available outside the story.
2. **Acts are triggered, not assigned.** Each act unlocks when the previous one is finished plus an in-game condition that can be met through several activities (e.g. standing, or a discovery found by mining *or* combat). The intro arc is the one exception: it is a linear tutorial.
3. **Every act changes the world.** New systems open, faction control shifts, new enemies and markets appear. If the story had no visible effect on the galaxy, it wouldn't be worth doing.
4. **Convergent branching.** The main beats are the same for everyone. The faction you side with changes who helps you, how a beat plays out and what it costs you. It doesn't create separate storylines, except in Act 4.
5. **Pillar-agnostic where possible.** Each act's key step can be done through at least two pillars once those pillars exist.
6. **No soft-locks from ship loss.** Story items and states are tied to the **pilot**, never to a ship. Losing any ship, at any point, must never block the story.

## Version mapping
| Version | Story content | Pillars available | Factions |
|---|---|---|---|
| v1 | Intro arc "Static" (5 missions) | Combat | Concord, Red Tithe |
| v2 | Lanternite foreshadowing in mining (no act) | Combat, mining, ship building | + Free Reach |
| v3 | Act 1 "Signal" | + crime/security status | Concord, Red Tithe, Free Reach |
| Later | Acts 2–3 | + trade, industry | + Vashti |
| Later (after Vashti exists) | Act 4, Choir epilogue | all | all 4 (Free Reach ↔ Vashti path needs Vashti) |

---

## Intro arc (v1): "Static"
Combat only and standing only. It teaches the core loop. Mission agent: **Lt. Tomas Reyne** (Concord). The player starts in the free corvette.

**Standing rule:** intro-arc kills of Red Tithe ships give Concord standing but cost only a little Tithe standing (low-level crews nobody in the cartel cares about; the whole arc costs about −1 Tithe). The Tithe path in Act 1 stays open regardless, because Fennick Lowe's Act 1 contact resets negative Tithe standing to neutral.

1. **Patrol duty.** Clear a few drones at a harmless site. Teaches approach, orbit, lock and activating modules.
2. **Raiders at the gate.** A Red Tithe raid on a convoy. Teaches keep at range, capacitor and looting wrecks. First bounty payout, then dock: refit and buy a better hull.
3. **Hired guns.** A tougher Tithe group. Teaches drones and hiring wingmen.
4. **The salvage crew.** Tithe ships are stripping a strange, ancient wreck that's broadcasting static on every channel. Defeat them and recover a data core.
5. **Debrief.** Reyne passes the core up the chain, and it's classified within the hour. Something in deep space just answered the signal. (This is the hook for Act 1.)

v1 needs from this: Concord, the Red Tithe as enemies, Reyne's portrait, and one "precursor wreck" site.

## v2 foreshadowing (no act)
The Free Reach arrives with mining. Old Jory hands out mining and survey jobs. Rare scan anomalies in belts show an unknown ore that reads as static, the same signature as the intro wreck. Jory has superstitious flavour lines about it. There's no mission chain; it just plants the seed. Finding one of these anomalies is also one of the Act 1 triggers (below).

---

## Act 1 (v3): "Signal"
**Trigger:** intro arc done **and** any one of:
- reach a minimum standing with any faction, or
- find a static-ore anomaly while mining, or
- scan a static-broadcasting precursor wreck at a combat site.

(For existing saves when v3 ships, any player who already meets a condition gets the trigger on their next dock.)

**Tithe contact:** when Act 1 starts, Fennick Lowe contacts the player with an offer regardless of past Tithe kills ("those crews owed us money anyway"). Accepting resets Tithe standing to neutral if it is negative and opens the Tithe path.

**Beat:** the Lantern fully wakes and opens a gate into a new region, **the Reach Beyond**. Concord declares it controlled space. The Tithe immediately starts raiding through it. The Free Reach sends prospectors in.
**Player paths:**
- *Concord:* escort survey fleets into the new region and hold the gate (Admiral Varga's first appearance).
- *Red Tithe:* break the Concord gate blockade and establish the first outlaw haven beyond it (Fennick Lowe). This is where the crime system is introduced.
- *Free Reach / neutral:* mine and salvage the new space for Old Jory, playing both sides.
**World change:** a new region opens. Policed space versus lawless space is drawn on the map.
**Ends with:** Old Jory identifies the static ore from v2 as **lanternite**. It's "singing" the same signal as the intro wreck and the Lantern.

## Act 2 (later): "Scramble"
**Trigger:** Act 1 done plus a minimum standing with any faction.
**Beat:** Vashti enters the race, wanting the precursor tech. The Free Reach pushes to claim the new space as an independent homeland. All four factions now compete for the Lantern region. The player is courted by all of them. **This is the act where you commit to a side.**
**Key step (pillar-agnostic):** secure a lanternite deposit and the precursor wreck field around it, either by mining/hauling it out or by fighting off the other claimants.
**World change:** the factions carve up the new region; control of systems depends on player actions.
**Ends with:** analysis of the wreck field shows the Lantern is a single relay in a larger network, and that one intact precursor device can unlock its shields.

## Act 3 (later): "The Key"
**Trigger:** Act 2 done.
**Beat:** an expedition deep into Lantern space to recover the **precursor key** from a dormant Choir structure. Every faction sends ships, and the race turns into open fighting.
**The twist:** when the player picks up the key, it **bonds to the pilot** (a neural imprint, not an item in the hold). Nobody else can use it, and it can't be lost with a ship. So every faction now needs the player and not just the key. This explains why only the player can destroy citadel cores in Act 4, and it means mercenaries get the key the same way loyal players do.
**Key step (pillar-agnostic):** reach the structure by fighting through it, or by building/buying a hazard-rated ship that can survive it. That hull is a normal buildable/purchasable ship, not a story-locked reward (rule 1).
**World change:** the factions go to open war over who controls the key-bearer. Their rivalries harden into the fixed pairs: Concord ↔ Red Tithe, Free Reach ↔ Vashti.
**Ends with:** your faction (or your highest bidder, if you're a mercenary) plans the assault on its rival's home.

## Act 4 (later, after Vashti exists): "Citadel"
See `design/story-finale.md`. Your faction attacks its rival's home system. You use the key to break the citadel defences and kill the core. One hard choice at the end decides standing, world state, ending and a unique reward.

## Epilogue / post-game: "The Choir"
Each citadel was built on a relay node. Killing the core pings the Lantern, and the Choir wakes. Choir drones (avatar: **the Cantor**) begin appearing across known space. Beaten factions rebuild and become reluctant allies against the Choir. This is ongoing post-game content, not a closed ending.

---

## Pillar threads (where each activity plugs in)
| Pillar | Thread | First appears |
|---|---|---|
| Combat | Bounties, raids, gate blockades, citadel assault | v1 intro |
| Mining | Static ore → lanternite; deposits are Act 2's prize | v2 (foreshadow), Act 1 (named) |
| Ship building | Hazard-rated hulls able to reach Choir structures (Act 3 alternative route) | v2 recipes, used in Act 3 |
| Crime | Outlaw path, havens beyond the gate | v3 / Act 1 |
| Trade / smuggling | Optional side thread: Concord lanternite embargo, smuggling runs | Later |
| Industry | Reverse-engineering precursor blueprints; Vashti's thread | Later |

## Reputation and crime
- **Faction standing:** one value per faction, linked between factions (helping a faction costs standing with its rival). Each standing change has its own weight; low-level kills (e.g. intro arc) can carry a small rival penalty.
- **Security status (v3+):** personal; changes only from crimes in policed space. A low status makes you an outlaw with access to havens and black markets. The way back is bribes and Concord amnesty contracts.
- Key story choices are made with three or more options where possible (law / profit / outlaw).

## OPEN
- **Crimes in v3 without trade:** attacking neutrals/police, mining restricted belts, looting protected wrecks?
- **Act 3 hazard:** what makes the Choir structure dangerous, and how a built ship gets around it.
- **Act triggers:** whether they include a real-time or in-game-time component, or are purely progress-based.
