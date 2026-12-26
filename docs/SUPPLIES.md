# Supplies

Three goods, each with one job. Rules: `sim/supplies.gd` (`SupplyRules`). Screen: `ui/supplies.gd` (key C, or a click on the goods in the top line).

| Good | Job | Made on board, each minute | One island with a pump, each minute |
|---|---|---|---|
| Steel | builds everything: units, buildings, the ship | 12 | 16.8 |
| Manpower | people for units, for the bunks, and for a new crew member (1) | 2 | 6 |
| Fuel | new units, missiles, engines, generator | 4.8 | 16.8 |

- A unit costs people (`men` in `Rules.UNITS`). They are lost when it is destroyed. A side has at most 40 units.
- **Supply boats.** Each island with a pump has one boat (unit type `barge`, `Island.boat`). It loads at the dock, sails to its carrier wherever that is, unloads, and goes back. So a far island brings less (`SupplyRules.brings`).
- The dock keeps at most 60 goods while the boat is away.
- **Houses.** One house makes 1 Manpower each minute on any island (`SiteRules.HOUSE_MEN`). The people wait at the dock (`Island.folk`, at most 20), and the same supply boat brings them. An island with a house and no pump also gets a boat.
- The boat takes no orders and does not count as a unit. The enemy can sink it: the load is lost (event `boat_lost`), and the island has a new boat after 45 s.
- **Protect a boat:** select a gunboat and right click the boat (order `escort`). The gunboat also waits at the dock for the next boat.
- `SupplyRules.flow(sim, good)`: the steady income, with its sources. The top line and the list both use it, so they always agree.
- A war saved before 0.5 is changed when it loads (`Save._from_parts`): Parts and Steel are added together, Food islands make Manpower, and each side gets 20 Manpower.
