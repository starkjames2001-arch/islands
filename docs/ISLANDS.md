# Islands

Each island has its own coast, landscape, special rule and events. Position, size, goods and dock are in `Rules.ISLANDS`.

| File | What it holds |
|---|---|
| `sim/land.gd` | `Land.SPEC`: coast, mountains (`peaks`), landscape (`biome`). Building places, old houses, tracks. Angles start at the dock |
| `sim/height.gd` | Heights of the ground, from `Land.SPEC`. The world draws the same triangles. `going()`: tanks are slower in water and on steep ground |
| `sim/traits.gd` | `Traits.OF`: one special rule for each island, the same for both sides. The island card shows it |
| `sim/nature.gd` | `Nature`: what happens from time to time. State in `Sim.nature`, so a save keeps it |
| `world/islands.gd`, `flora.gd`, `landmarks*.gd` | Ground colours, plants, special buildings |
| `world/nature_fx.gd` | Pictures of the events |

## Traits
Cinder erupts. Saltmarsh: slow water. Foundry: factory 50% faster. Harrow: rockfalls. Tern: buildings see 60% further. Maren: repair 3 times as fast.
Anvil: gun towers reach 15% further. Skerry: others see things there from 60% of the distance. Lantern: the owner sees ships within 330 m, and the radio of the player hears the plans of the enemy (`sim/rival.gd`).
Black Tor: planes take 40% less damage. Redoubt: buildings 30% stronger. Kettle: ships do 25% less damage to buildings.

## Nature
One event at a time. The first comes after about 4 minutes, the next 3 to 5 minutes after the last. It has its own random numbers.
A warning comes 20 s before the start. A hit takes at most 25% of the full strength of a unit, and never touches the carrier or aircraft.

- Eruption (Cinder, 40 s): lava falls at marked places. Ash: others see things on the island only from 60% of the distance.
- High tide (Saltmarsh, 60 s): tanks drive at 45% speed.
- Rockfall (Harrow) and avalanche (Redoubt): two hits in the marked zone.
- Oil fire (Black Tor, 60 s): others see things there only from 35% of the distance.
- Signal fire (any island that is not yours, 150 s): the first tank that reaches it gets a new tank. At the unit limit, the people show the guns of two islands, or repair the units.

`Nature.begin(sim, kind, island)` starts an event at once, for tests and pictures.

## Jobs
Rules: `sim/roles.gd` (`IsleRoles`). State: `Island.job`, `job_t` (seconds until a change is done), `silent` (ids of guns that do not work), `known_job` (what the player saw last).
Order: `Sim.set_job(side, island, job)`. It returns "" or the reason why not. Each own island with a finished supply depot has one job.

| Job | Price | Goods | Guns that work | More |
|---|---|---|---|---|
| `supply` Supply | free | all | 3 | the job at first, and after a change of owner |
| `hold` Stronghold | free | half, and its boat carries half | 6 | buildings and trenches take 25% less damage, the capture takes 2 times as long |
| `port` Port, one for each side | 10 Steel | all, at once, without a boat | 1 | boats of other islands unload here when it is nearer than the ship. Who takes it gets up to 20 Steel and 20 Fuel of the old owner |

- For 5 s the player can take a change back (`IsleRoles.undo`), with the Steel. Not back to a port when another island is the port now.
- A change takes 45 s. Until then the island makes nothing and has no job (3 guns work). It cannot start while enemies are at the island (`Sim.siege`).
- No working depot = no job: 3 guns work, all goods stop. Only the capture of a stronghold still takes 2 times as long. So the depot of a stronghold is a good target for planes. The chosen job comes back with a new depot.
- Guns = gun towers and anti-air guns. Above the limit the newest are silent: they do not shoot and do not stop a capture. An island of nobody has no limit.
- At the start of a war, and in a save from before the jobs, an enemy island with more than 3 guns is a stronghold (Kettle).
- **The computer** (`Brain._give_jobs`, both sides): the island nearest to the other side becomes a stronghold with 4 or more islands. With 5 or more, the island that saves
  the boats the most (at least 4 goods each minute) becomes the port, never the front island. At most one change in 120 s. It builds no gun above the limit.
- **The leader** (`Leader.WORTH`) likes a port that she has seen (+0.6), and wants Fuel more when it is low (below 15) and less than her Steel can use.
  More weight for Fuel, or at all times below 30, cost the test player most of its wars (3 of 24 won).
- Balance with the levels before 2026-12-26, normal, wars won by the test player: mix of jobs 12 of 24, all Supply 11 of 24, all Stronghold 5 of 24 (seeds 1 to 24). Mix on new seeds 25 to 48: 10 of 24.
  A result of 24 wars can be wrong by 20 points. Compare: `tests/balance.gd -- normal 1 6 supply`.
- Tests: `tests/test_roles.gd`. Pictures: `map_jobs*` of `ui/dev/shots.tscn`.

## Add an island
Add a row to `Rules.ISLANDS` (each x must be different) and `Rules.ISLAND_START`, a row to `Land.SPEC`, and a row to `Traits.OF`. A new landscape needs a row in `IslandMesh.LOOK` and `SHAPE`.

## Buildings, trenches and houses
Rules: `sim/site.gd` (`SiteRules`). A building can stand anywhere on an own island where `why_not()` returns "". The eight building places (`Island.pads`)
stay: the computer and `Orders.best_pad` use them. A place is taken when any building covers a part of it (`count_pads`).

| | Steel | Manpower | What it does |
|---|---|---|---|
| Trench | 3 | 2 | Soldiers shoot at tanks and robots up to 40 m. An own tank in it takes 45% less damage, and the trench takes a part. Planes hit the tank fully. Enemy tanks and robots cross it at 45% speed |
| House | 5 | 0 | 1 Manpower each minute, by supply boat |

- At most 6 guns (gun towers and anti-air guns together; how many of them work depends on the job), 4 trenches, 4 houses, 1 pump and 1 factory on an island.
- The enemy can hit all of it: shells, bombs, missiles and eruptions. Tanks shoot at a house only with an order, so they do not stop for it.
- Who takes the island gets the buildings that are left.
- Trenches and houses are turned (`Ent.a`), other buildings stand straight. `AimRules.turn_of` and `World._stand` know this.
- Pictures: `world/dev/field.tscn`. Tests: `tests/test_site.gd`.
