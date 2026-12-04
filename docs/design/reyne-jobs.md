# Reyne's Bounty Jobs (build step 11)

Status: built 2026-12-03 (build 11.1); offers and pay reworked in build 11.2. Design calls by the user on 2026-12-03; numbers in `data/balance.tres` (`job_*`), tuned with `tests/sim_combat.gd -- jobs` (writes `docs/sheets/measured-jobs.tsv`).

## What it is
After the intro arc (M5 Debrief), Lt. Tomas Reyne at Haven Station hands out repeatable **bounty jobs**. A job is one Red Tithe captain with a screen of escorts:
1. Warp to the captain's site (e.g. "Ferro's Holdout") in the job's system.
2. Destroy **2–4 escort waves** of raiders. Each wave comes in when the last one dies.
3. The **named captain** (a Tithe Heavy under a generated name, e.g. Jessik "Chalk" Ferro) jumps in with their guards and taunts you on the open Tithe channel.
4. Kill the captain, then dock at Haven Station for the bounty.

Job type in v1: **bounty only** (user). Patrol, defend and recover are not built.

## Offers (reworked 2026-12-03, late evening)
- **One offer per system you've visited** (Haven from the start; a system unlocks the first time you jump in, during the arc too). Up to 4 offers.
- **One active job at a time.** Other offers wait; Accept is disabled until the active job is done or abandoned.
- **The hull you fly doesn't matter**, and changing hull no longer re-rolls anything.
- **Declining an offer or abandoning the active job** costs Concord −0.1 (exact), and that **system** has no offer for **20 minutes** of play (`job_decline_standing`, `job_decline_cooldown`). Other systems are unaffected. Two clicks: the first shows the cost.
- **Finishing a job** puts a new offer for that system up at once.
- **Dying** doesn't fail the job. Arc rule 5 applies: waves you've killed stay dead, the site is rebuilt for what's left, and you come back in a new ship.
- Repeats: every job has a new captain name, site name, position (clear of station and gates), wave count and wave sizes. Dialogue comes from small pools (3 briefings, 4 taunts, 2 kill lines, 3 wrap-ups).

## Numbers (balance.tres)
| | Haven 0 | Ember 2 | Thornwall 3 | Deadreach 4 |
|---|---|---|---|---|
| Raiders per escort wave | 2 | 2–3 | 2–3 | 2–3 |
| Raider strength (`enemy_strength`) | 1.0 | 1.06 | 1.09 | 1.09 |
| Captain strength (× Tithe Heavy) | 0.75 | 1.2 | 1.4 | 1.7 |
| Guards with the captain | 0 | 1 | 1 | 1 |
| Pay per escort wave | 800 | 4,000 | 5,000 | 5,000 |
| Captain bonus | 800 | 0 | 104,000 | 190,000 |
| Pay at 3 waves | 3,200 | 12,000 | 119,000 | 205,000 |

- **Pay = per-wave amount × waves + captain bonus** (user). The per-wave share is small because job kills already pay like generated-site kills, and travel and hand-in time is fixed, so the reward a job needs barely changes with wave count.
- **Kills in a job pay generated-site rates** (`site_bounty_scale`, `site_loot_scale` by danger); arc missions keep `mission_*`.
- Standing on hand-in: Concord +0.1, Red Tithe −0.02 (exact), on top of the per-kill standing.
- **Pay target (user):** about +25% credits per hour over that system's generated sites, for the hull meant for it (Haven Corvette + M1, Ember Patrol Frigate, Thornwall Striker, Deadreach Warden). Measured, lazy bot: 1.07–1.36×; 3-wave jobs 1.22–1.28× (`docs/sheets/measured-jobs.tsv`). Lazy-bot job win rate 92–100%.

## Data and code
- `scripts/world/job_gen.gd`: rolls an offer (a small spec saved in `profile.story.job`) and builds a MissionData from it.
- `MissionRunner`: after the arc, `st()` and `mission()` mean the active job, so jobs run through the arc code (sites, objectives, death reset, dialogue, pay). Saved state: `story.jobs` (system → spec), `story.job_cooldowns` (system → seconds), `story.visited`, `story.jobs_done`. API: `job_offers`, `active_job`, `accept_job(sys)`, `decline_job(sys)`, `ensure_offer`, `job_cooldown(sys)`.
- Station screen: the Reyne section lists the active job (with Abandon) and one row per offer (system, danger, captain, waves, reward; Briefing, Accept, Decline), then a line per system cooling down, and jobs done.
