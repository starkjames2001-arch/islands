# The ship of the player: an old cargo ship, rebuilt for war

Rust-red hull, white house at the back, two yellow cranes, a raised flight deck on posts over the old holds. The rough model is
`cargo()` in `world/dev/ships.gd`. It must not look like the ship of Carrier Command. The enemy keeps the old grey-and-red carrier.

## Sizes (metres, x to the bow, z to the right, y = 0 is the water)
Hull x -52 to 50, half width 11.5. Main deck y 9.5. Bow deck y 12.1 with the deck gun at x 37, z 0. Flight deck y 15.5, x -31 to 31, z -15 to 15 (front part z -11 to 11).
House x -51 to -31, z -11 to 11, five floors: 9.5, 12.5, 15.5, 18.4, 21.4. The bridge (room of 16 x 12) is the top floor, x -44.5 to -28.5, and stands out 2.5 m over the flight deck.
`Bridge.FLOOR` = (-36.5, 21.4, 0). The door of the house on floor 15.5 opens to the flight deck.
In the hull: hold (dock and hangar) floor 2.4, engine room floor -2.0, barracks 2.4, gun room 5.5.
The numbers of all rooms, stairs, walking points and work places are in `ship/plan.gd` (`ShipPlan`). It is the only place for them.

## Aircraft
The house closes the back of the runway. So an aircraft of the player takes off to the front after a short run (runway z 4, x -27 to 28), and lands
straight down: it comes from behind and above the house, stops over the deck, turns its engines down and sinks to the runway, then rolls to its place.
Lift for aircraft at (-18, -9). The deck numbers of the two sides are different: `Rules.deck(side)`.

## Tanks and boats
They leave through the large doors in both sides of the dock (x -22 and x 2), over a ramp that opens. No door at the back.

## Parts
| Part | Files | Job |
|---|---|---|
| Outside | `world/models.gd`, `world/world.gd`, `sim/flight.gd`, `sim/rules.gd`, `sim/aim.gd`, `sim/torpedo.gd` | Model, deck rules, guns, hit boxes, wake, lights |
| Inside | `ship/plan.gd`, `ship/inside.gd`, `ship/rooms/*.gd`, `ship/walk.gd`, `main/game.gd` | Rooms, stairs, light, walking of the player |
| People | `ship/people.gd`, `ship/figure.gd` | The 24 people: body, clothes, walking, work, and talking to them |

`ShipInside` (Node3D, in ship coordinates): `setup(sim)`, `sync(dt, state)`, `rooms_near(p: Vector3)`: it shows only the rooms that the player can see.
`ShipWalk` (pure): `move(p: Vector3, by: Vector2) -> Vector3`: floors, walls, stairs, things in the way. No physics engine: the ship moves, the plan does not.
`ShipPeople` (Node3D, in ship coordinates): `setup(sim)`, `sync(dt, eye: Transform3D)`, `facing(eye) -> Person or null`, `talk(person) -> String`.

## The outside
`CargoShip` (world/cargo_ship.gd) is the model of side 0. The enemy has the old carrier (`Models._carrier`).
- All numbers of a flight deck are in `Rules.deck(side)`: height, lane, run, lift, places, side doors.
- Parts that the world can show or hide (`World.show_part`): "shell" = outside of the bridge, "house" = walls of the floors below it, "hull" = all the rest, "dark" = black doorways for a look from far away, "dock" = what an open side door shows from outside. "dark" and "dock" are off while the camera is on the ship.
- The lamps of the main deck light only things on render layer 2 (`layers = 3`), so that no light gets into the rooms.
- Hull and house are thin and only look to the outside. The test `test_model_leaves_the_rooms_free` checks that nothing goes through a room.
- `CargoShip.blocks("main" / "flight" / "bow")` = where people cannot walk. The stairs through the flight deck have a rail on three sides, open to z = +3.
- Side doors: x -22 and 2, 8.4 m wide, y 2.5 to 7.4. `Ent.doors[i] > sim.t` = open. `Ent.ride` = a unit on the ramp, or an aircraft that goes straight up or down.
- The deck gun turns 117 degrees to each side. Behind that `AimRules.no_shot` stops it: "Blocked by the ship".
