# Supplies

Three goods, each with one job. Rules: `sim/supplies.gd` (`SupplyRules`). Screen: `ui/supplies.gd` (key C, or a click on the goods in the top line).

| Good | Job | Made on board, each minute | One island with a supply depot, each minute |
|---|---|---|---|
| Steel | builds everything: units, buildings, the ship | 12 | 16.8 |
| Manpower | recruits who wait: for tanks, boats and planes, for the bunks, and for a new crew member (1) | 2 | 6 |
| Fuel | new units and missiles. The large engine, the generator and the smelter burn it all the time | 6 | 16.8 |

- **Two groups of people.** Manpower = recruits who wait. Crew = the people who run the ship (`docs/SHIP.md`). Both screens say it in one sentence.
- The top line always shows the net rate of each good, also +0/min, and in red when it is negative.
- A unit costs people (`men` in `Rules.UNITS`). They are lost when it is destroyed. A side has at most 40 units.
- **Supply boats.** Each island with a supply depot (building type `pump`) has one boat (unit type `barge`, `Island.boat`). It loads at the dock, sails to its carrier wherever that is, unloads, and goes back. So a far island brings less (`SupplyRules.brings`).
- The dock keeps at most 60 goods while the boat is away.
- **Houses.** One house makes 1 Manpower each minute on any island (`SiteRules.HOUSE_MEN`). The people wait at the dock (`Island.folk`, at most 20), and the same supply boat brings them. An island with a house and no pump also gets a boat.
- The boat takes no orders and does not count as a unit. The enemy can sink it: the load is lost (event `boat_lost`), and the island has a new boat after 45 s.
- **Protect a boat:** select a gunboat and right click the boat (order `escort`). The gunboat also waits at the dock for the next boat.
- **Port:** boats unload at the port of their side when it is nearer than the ship (`SupplyRules.unloads_at`). The port itself needs no boat. See "Jobs" in `docs/ISLANDS.md`.
- **Trade** (`Sim.trade`, `SupplyRules.trade`): a side with a working Port gives 20 of one good for 10 of another, once in 30 s, not with enemies at the Port. The list offers it from 40 goods. The computer does it when it has more than 70 of one good and less than 12 of another.
- **Raids:** the enemy gunboat goes for the island that brings the most (`SupplyRules.brings`) and has no gunboat near its boat (120 m, or on its way with the order `escort`).
  It stays with this line for 2 raids, then it chooses again. After each raid it goes back to its ship. One gunboat of each computer side is only for this. The player gets a warning with the place. If every boat has a gunboat, there is no raid.
- **On the screens:** a thin line on the map from each island to the place where its boat unloads, red for 120 s after a boat was sunk (`Island.lost_t`).
  The list shows one line for each island with its job. A second line comes only when something is wrong. A click opens the card of the island.
- `SupplyRules.brings(sim, island, job, port)`: what an island gives each minute, also "as if it had this job" and "as if the port were there".
- `SupplyRules.flow(sim, good)`: the steady income, with its sources. The top line and the list both use it, so they always agree.
- A war saved before 0.5 is changed when it loads (`Save._from_parts`): Parts and Steel are added together, Food islands make Manpower, and each side gets 20 Manpower.
