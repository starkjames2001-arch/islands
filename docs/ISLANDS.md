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
Anvil: gun towers reach 15% further. Skerry: others see things there from 60% of the distance. Lantern: the owner sees ships within 330 m.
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

## Add an island
Add a row to `Rules.ISLANDS` (each x must be different) and `Rules.ISLAND_START`, a row to `Land.SPEC`, and a row to `Traits.OF`. A new landscape needs a row in `IslandMesh.LOOK` and `SHAPE`.
