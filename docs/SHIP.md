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
| People | `ship/people.gd`, `ship/figure.gd`, `ship/ways.gd`, `ship/lines.gd`, `ui/talk.gd` | The 24 people: body, clothes, walking, work, and talking to them |

`ShipInside` (Node3D, in ship coordinates): `setup(sim)`, `sync(dt, state)`, `rooms_near(p: Vector3)`: it shows only the rooms that the player can see.
`ShipWalk` (pure): `move(p: Vector3, by: Vector2) -> Vector3`: floors, walls, stairs, things in the way. No physics engine: the ship moves, the plan does not.
`ShipPeople` (Node3D, in ship coordinates): `setup(sim)`, `sync(dt, eye: Transform3D)`, `facing(eye) -> Person or null`, `talk(person) -> String`.
More of it: `rooms` (null, or the ids of the rooms that are visible: only people there are drawn), `leave()` (end of the talk), `head_of(person)`, `ShipPeople.fire_at(place)`
(where the crew fights a fire: draw the flames there), `MESS` (chairs in the mess) and `PILOTS` (pilots who wait on the deck). Top of a bed 0.55 m, seat 0.46 m, table 0.8 m over the floor.
`ShipWays.length(from, to)`: metres between two places of `CrewRules`. All walking times come from it.
Pictures without the rooms: `ship/dev/people.tscn` and `ship/dev/figures.tscn`.
