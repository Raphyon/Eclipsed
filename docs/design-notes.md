# Design notes

Decisions made during development that refine docs/design/v1-design-spec.md (and the other
docs in docs/design/). Check these before building
the feature they mention.

## Ranged orders: defaults vs one-off ranges (EVE behaviour)
Applies to Orbit, Keep at Range, and **Warp To (build step 7)**.
- The default range is used when no range is picked: hotkeys (W/E + click), the Selected
  Item buttons, and clicking the menu line itself ("Orbit (1,000 m)").
- Hovering the menu line opens a list of ranges. Picking one applies to **that order only**
  and does not change the default.
- Defaults change only by right-clicking the button in the Selected Item panel.
- Warp To should follow the same pattern: "Warp To (0 m)" line = default warp distance,
  hover = one-off distance list, right-click the Selected Item warp button = set default.

## Target cards
- Left-click a card = clicking the ship (select, Q/W/E/Ctrl + click orders) and makes it the
  active target. Right-click = the ship's orders menu. No right-click-to-unlock.

## Weapons with nothing locked
- Pressing a weapon with no locked target arms it (crosshair cursor). The next lockable ship
  clicked is locked and the weapon fires when the lock lands. Non-lockable clicks are
  ignored. Right-click / Esc cancels.

## Gates
- Gates cannot be locked (decided: no need).

## Fitting
- EVE-style fixed slots (for muscle memory): slots keep their positions and hotkeys; an
  emptied slot stays empty and refits fill the first empty slot of that type.
- Refitting, loading ammo/drones only while docked.

## Drones and wingmen
- EVE keys: Shift+F launch, F engage, Shift+R return. Camera follow moved from F to C.
- Drones only attack when told (F). Wingmen attack the player's active target automatically.
- Enemies may switch to a drone/wingman shooting them (15% per shot) so they aren't immune.
- Wingmen fly arrowhead formation while travelling (player at the tip); in a fight they fly
  their own ship (orbit the target at their optimal), then rejoin formation.

## Ship loss and insurance (resolves the spec's OPEN item)
- Insurance covers the hull only: 50% of hull value. Fitted modules are not covered.
- You can loot your own wreck (about half the fit, drones and cargo survive) unless enemies
  or NPCs loot or destroy it first. Wrecks expire after 15 minutes.
- New game: the free corvette only (story overview). The starter Patrol Frigate was removed.

## Ammo
- Civilian guns need no ammo. Small guns and up need charges carried in cargo.
- Cargo is measured in m3 (modules/drones 5, charges 0.01). Docking unloads loot, keeps ammo.

## Free corvette
- Full civilian fit: 2x Civilian Autocannon, Civilian Shield Booster, Civilian Afterburner,
  Civilian Armor Repairer. No drone bay. Worth nothing; can't be insured or sold.

## Travel (step 7)
- One station (Haven) in v1, so one shared hangar; no per-station inventories yet.
- Warp lands exactly at the chosen distance (no coasting). Drones within 5 km auto-scoop on
  warp/jump (QoL, unlike EVE); others are lost. Wingmen fleet-warp and jump with you.
- Hold S + click = warp to, hold D + click = dock / jump (EVE).
- Dying in any system wakes you at Haven; wingmen come home too.

## Overview and grid
- Overview tabs: General (default; no asteroids or friendlies), Combat (hostiles, wrecks),
  Travel (gates, station, sites), All.
- Grid = 30 km: ships, drones, wrecks and asteroids beyond it are hidden and not listed.
  Stations, gates and sites are always visible. The grid must stay larger than every lock
  range and weapon reach (optimal + 3x falloff); a test enforces this.
- Sites spawn hostiles only when the player comes within 10 km (then they engage at once).

## Economy (step 8)
- Base prices with drift: ±3% steps every 2 min, clamped ±10%. Sell = 75% of current price.
- Civilian items and the free corvette are worth 0 and can't be sold or insured.
- Bounties paid only for kills by the player's side; scaled by danger (1 / 1.6 / 2.4 / 3.5).
- Raider loot table: mostly ammo, occasional modules; danger boosts chances (+35% per level)
  and stack sizes (+50% per level).
- Guard: no free insurable ship sources at all now (the starter frigate is gone).

## Standing (step 9, revised after the design docs)
- Two factions: Concord Authority and Red Tithe (Haulers Guild removed; the hauler is a Concord
  civilian). Faction table with rivals and colours, built for 4+ factions.
- Weighted events (Factions.EVENTS): Tithe kill at danger 1-4 gives Concord 1/2/3/4% of the
  distance to +10 and costs the Tithe 0.1/0.2/0.4/0.8%. Civilian hit Concord -3%, kill -25%.
- Mission rewards use exact amounts (the arc's numbers). Fennick resets negative Tithe standing
  in Act 1, so Tithe losses can't lock anything.
- Concord effects: prices ±0.5%/point; wingman fee 25k, -3%/point, needs >= 0; <= -5 refuses
  market and hiring (never docking).

## Decided with the design docs (before step 10)
- Economy NOT rescaled. Arc rewards: M1 50k, M2 150k, M3 300k, M4 500k, M5 100k.
- Generated missions (spec's World row) are step 11, after the arc.
- Quest items follow the arc doc (secure container, recovery, loop protection).
- Damage stored by type; hull acquisition field; faction rival table (roadmap).

## Intro arc (step 10)
- Built values are recorded in docs/design/intro-arc-static.md (the source of truth).
- Mission format: ArcData -> MissionData -> SiteSpec (GroupSpecs with tag, spawn trigger,
  strength, target, scatter_on, always_drop) + ObjectiveData + DialogueLine + RewardData.
- Arc sites spawn on accept (generated sites keep the 10 km trigger). A missing arc site is
  rebuilt automatically (after a death), skipping groups whose objectives are done.
- Practice drones were removed from Haven (the arc's patrol drones take over that role).
- Generated missions are step 11.
- No starter kit (decided): a new game has the civilian corvette, 10k and an empty hangar.
  M1 rewards a Light Autocannon + 400 rounds; M2 the drone bay + 2 drones. The rest is earned.

## Step 10a (2026-12-03)
- Global tunables in `data/balance.tres` via `Balance.d()`; per-danger tables use `Balance.by_danger()` (falls back to the nearest lower level). Script defaults in `BalanceData` are neutral zeros on purpose: the .tres is the only source.
- Haven danger 0. Old danger-1 values moved to key 0; no other system shifted.
- Arc rewards cut (M3 100k, M4 200k, M5 50k). Measurement sim: `tests/sim_combat.gd`.
