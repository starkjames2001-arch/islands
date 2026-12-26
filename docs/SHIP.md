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
| People | `ship/people.gd`, `ship/figure.gd`, `ship/ways.gd`, `ship/lines.gd`, `ui/talk.gd` | The people: body, clothes, walking, work, and talking to them |

`ShipInside` (Node3D, in ship coordinates): `setup(sim)`, `sync(dt, state)`, `rooms_near(p: Vector3)`: it shows only the rooms that the player can see.
`ShipWalk` (pure): `move(p: Vector3, by: Vector2) -> Vector3`: floors, walls, stairs, things in the way. No physics engine: the ship moves, the plan does not.
`ShipPeople` (Node3D, in ship coordinates): `setup(sim)`, `sync(dt, eye: Transform3D)`, `facing(eye) -> Person or null`, `talk(person) -> String`.
More of it: `rooms` (null, or the ids of the rooms that are visible: only people there are drawn), `leave()` (end of the talk), `head_of(person)`, `ShipPeople.fire_at(place)`
(where the crew fights a fire: draw the flames there), `PILOTS` (pilots who wait on the deck). Top of a bed 0.55 m, seat 0.46 m, table 0.8 m over the floor.
`ShipWays.length(from, to)`: metres between two places of `CrewRules`. All walking times come from it.
Pictures without the rooms: `ship/dev/people.tscn` and `ship/dev/figures.tscn`.

## The outside
`CargoShip` (world/cargo_ship.gd) is the model of side 0. The enemy has the old carrier (`Models._carrier`).
- All numbers of a flight deck are in `Rules.deck(side)`: height, lane, run, lift, places, side doors.
- Parts that the world can show or hide (`World.show_part`): "shell" = outside of the bridge, "house" = walls of the floors below it, "hull" = all the rest, "dark" = black doorways for a look from far away, "dock" = what an open side door shows from outside. "dark" and "dock" are off while the camera is on the ship.
- The lamps of the main deck light only things on render layer 2 (`layers = 3`), so that no light gets into the rooms.
- Hull and house are thin and only look to the outside. The test `test_model_leaves_the_rooms_free` checks that nothing goes through a room.
- `CargoShip.blocks("main" / "flight" / "bow")` = where people cannot walk.
- Side doors: x -22 and 2, 8.4 m wide, y 2.5 to 7.4. `Ent.doors[i] > sim.t` = open. `Ent.ride` = a unit on the ramp, or an aircraft that goes straight up or down.
- What stands in the places of shipbuilding (`ShipSlots`) is not in `CargoShip`: `RefitDecks` shows it with the shapes of `RefitModels`, made in worker threads. A shape never leaves the box of its place. Signs: `RefitSign`. Wrecks at sea: `SeaWrecks`. Pictures: `gshot . res://world/dev/refit.tscn -- <folder> [names]`, the names are in world/dev/refit.gd.
- The numbers of the two deck guns are in `AimRules.DECK_GUNS`, those of the models in `RefitModels`. A test compares them.
- The deck gun turns 117 degrees to each side. Behind that `AimRules.no_shot` stops it: "Blocked by the ship".

## Inside: how it works
- **Plan.** Next to rooms, points and work places, `ShipPlan` has `DOORS`, `JOINS` (floors that go on without a wall), `EXTRA` (the bridge of steel in the engine room), `FLIGHTS`, `LANDINGS`, `DECK_SOLID` (what stands on the open decks, the same as `CargoShip.blocks()`), `CONSOLES` and `PARKING`.
  From the `in` point of a place there is a straight free way to each work place. The points `up_...` are the turns of the stairs, so each link is a straight line on a floor or a flight.
- **Stairs.** The large well at the back joins all floors from the engine room to the bridge. The front well joins hold, gun room, main deck and bow, and ends there. From the bow an open flight goes up to the front end of the flight deck (x 31.3 to 32.7, z -4.6 to -8.6).
- **Rooms.** Each file in `ship/rooms/` fills a `ShipRoom` (a collector of shapes, no nodes, made in a worker thread). `ShipInside.MAKERS` says which file makes which room. After furniture moved: `godot --headless --path . --script ship/dev/solids.gd` writes `ship/solid.gd`, which `ShipWalk` reads. Then run the tests with `-- ship`.
- **Shipbuilding inside.** `ShipFit` (`ship/fit.gd`) says how each place looks now, as a short text: `empty`, `junk 0`, `locked`, `build bunks 2`, `ok bunks`, `bad bunks`, `wreck bunks`. Rooms, walking, people and their words all read it. When the text of a room changes, `ShipInside` makes the new model in a thread and then swaps it. The furniture is drawn for one side and turned round for the other. `ship/solid.gd` has a row for each look (`sick_bay:ok bunks`).
- **Builders.** `ShipSites.spots(slot)` gives up to four free places in front of the thing that is built, with the way to them. The rules send a person with the task `build`; `target` 1 means: he fetches steel in the dock.
- **What is drawn.** `rooms_near` follows the view through the doors. `sees_out` is false when no window and no open door to the sea can be seen; then Game hides the whole world.
- **Light.** Each closed room has its own render layer, and its lamps shine only on that layer and on `ShipInside.PEOPLE`. Things in a room: `layers = inside.layers_of(room)`. People: `inside.light_of(room)`. The sun leaves out `inside.dark_layers()`. Only two lamps in the room of the player make shadows.
- **Hooks.** `inside.room(id)` is the node of a room (its id is its name). Fires in `crew.fires` make smoke, flames and a red light in their room; a damaged system throws sparks at its place in `CrewRules.HOME`. The shutters of the side doors follow `carrier.doors`. `ShipInside.hidden_parts(room, visible rooms)` names the parts of the ship model that are in the way.
- **On foot.** `Game.feet` is a place in ship coordinates. `CONSOLES` are the consoles outside of the bridge: E uses them and brings the player back to the same place; the keys 1 to 7 bring him back to the bridge.
- **Pictures.** `gshot . res://ship/dev/shots.tscn -- /tmp/x "engine_room,sick_bay:ok bunks,work:bow_gun,carry" [fire,alarm,care0]` also prints draw calls and triangles.

## Render layers: a trap in Godot 4.7.2
Never change `layers` of a visible model that a lamp shines on: when the lamp is freed later, the game crashes ("indexing did not unpair geometries from light", then signal 11).
`ShipFigure.light()` hides the body in the renderer for the change. The same goes for `light_cull_mask` of a lamp that is in use (torches in `ship/people.gd`). Headless tests cannot find this fault. After a change to rooms, people or lamps, run:
`godot --path . --fixed-fps 10 --resolution 320x180 res://main/dev/rooms_test.tscn -- 200`. It must end with "ok: ...".

## The lift
`ship/lift.gd` (`ShipLift.STOPS`: 11 doors, 7 in the house and 4 at the front stairs), `ui/lift.gd` (the panel: a number, or a click), `Game.ride()`. E at a door opens the panel. A ride takes 1 to 3 seconds, and the player comes out with the view to the room.
The mark to the place of the goal leads to the lift when that is shorter (`Game.way_to`), and the panel shows the stop of the goal in orange. Only the player uses the lift: the crew takes the stairs, because the walking times of the rules come from them.
