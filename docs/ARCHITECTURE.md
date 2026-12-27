# Architecture

Godot 4.7.2, GDScript with static types, Forward+. Three layers: **sim** (rules, no nodes) -> **world, bridge, ui** (read the sim, draw)
-> **main** (input, camera, joins all). Only `main` and `ui` call functions that change the sim. All shapes, textures and sounds are made by code or by scripts in `tools/`.

Tabs for indent. `class_name` on each script. Run `godot --headless --import` once after new files, or class names are not found.

| Folder | Class | Job |
|---|---|---|
| `sim/rules.gd` | `Rules` | All tables and geometry helpers |
| `sim/land.gd`, `traits.gd`, `nature.gd` | `Land`, `Traits`, `Nature` | Shape, special rule and events of each island: `docs/ISLANDS.md` |
| `sim/ent.gd` | `Ent` | One unit, building or missile |
| `sim/sim.gd` | `Sim` | The war. More files next to it: nav, weather, islands, flight, torpedo, spot, squads, brain, save |
| `world/world.gd` | `World` (Node3D) | Islands, sea, sky, weather, all models, effects |
| `world/soldiers.gd`, `world/men.gdshaderinc` | `Soldiers` | All people of the units "soldiers", their boats and the fallen. One MultiMesh entry for each person; the shader moves legs and arms. Pictures and time: `world/dev/soldiers.tscn` |
| `bridge/bridge.gd` | `Bridge` (Node3D) | The room, its stations and screens |
| `audio/audio.gd` | `Audio` (Node) | All sound |
| `ui/ui.gd` | `Ui` (CanvasLayer) | Top line, station screens, menus |
| `ui/keys.gd` | `Keys` | The one table of all keys. `Keys.action(k)`, `Keys.down(act)`, `Keys.fill("Press {home}")`. A new row in `Ui.STATIONS` gets its key by itself |
| `main/game.gd` | `Game` (Node3D) | States, input, cameras |

## Space
1 unit = 1 m. Ground plane x, z. y is up. Heading a: 0 = +x, x = cos a, z = sin a, so `node.rotation.y = -a`. Models point to +x. The sea is at y = -0.6.

## Sim (`Sim extends RefCounted`)
```
Sim.new(level: String, seed: int, autoplay := false)   # level: easy normal hard
t: float, over (null or {win, t}), sides: Array[Side], units: Array[Ent], buildings: Array[Ent], missiles: Array[Ent]
islands: Array[Island], by_id: Dictionary (id -> Ent), events: Array[Dictionary], torps, noise
Side:   steel, men, fuel, carrier: Ent, lost, built, kit: {tank, gunboat, striker, scout...}, prizes
Island: id, name, x, z, r, res, look, dock, owner (-1 nobody seen, 0, 1), known (null, or the owner that the player saw last),
        cap 0..1, cap_side, stock, boat (id of its supply boat), boat_t, pads [{x, z, b}], solid [{x, z, r, a}], dock_at: Vector2, level, contest
step()              # one fixed step of 0.1 s
frame(dt)           # each picture: moves only Ents with live = true (the driven unit, the carrier at the helm)
island(id), weather() -> {id, from, k, name, sight, wind}, seen(side, ent) -> bool, visible(ent) -> bool  # does the player see it now (cached)
shielded(ent), count(side, type := ""), cap(side), has_pump(island), siege(island, side)
```
Functions that change the war return "" if it works, or the reason in words for the player:
```
train(maker, type), cancel(maker, i), set_kit(side, type, kit), set_power(side, key, +1 or -1) -> bool
build(side, island, type)                    # picks the best free pad
order(units: Array, order: Dictionary, add := false)
command(side, units: Array, x, z, target: Ent = null, add := false) -> String
                                             # the one order of the player. It picks move, attack, take the island, board, drop or fetch.
                                             # units may be in the bay or on the deck: they launch and then do it
launch(side, type := "") -> int
fire_missile(side, target_id), steer_missile(side, x, z), decoys(side) -> bool, fire_torp(side, a), drop_noise(side) -> bool, spot_fire(side, id)
take_hand(ent), free_hand(ent)               # the player starts / stops to control it. The carrier too, for its gun
```
`Ent.hand` = {gas: -1..1, rudder: -1..1, point: Vector3 (the place under the crosshair, the gun turns and fires there), aim: angle (only without point), climb: -1..1, fire: bool}. For aircraft under control: `steer_to: angle` (fly to this heading) in place of rudder.
`Ent.helm` = {gas, rudder}; `sail_to(x, z)` = autopilot of the player carrier.
Shots are not Ents. They come as events.

### Crew
`sides[0].crew: ShipCrew` (null for the enemy) = {people: 24 `Person` (28 with bunks), fires: {place: {key, heat 0..1, since}}, alarm, fix_first, fire_rule, ready_first, lost}. Rules and numbers: `sim/crew.gd`.
`Person` = {id, name, job, hp, skill 0..3, place, to, walk 0..1, goal, run, task, thing, target, since, unit}. `to == ""`: stands at `place`.
Else on the way from `place` to `to`, and `walk` is the part of the way that is done. `there()`: at work. `task`: watch repair fire shoot fuel arm ready drill guard rest safe heal carried unit saved swim dead.
The places are in `CrewRules.PLACES`. The walking times come from the real ways of `ShipPlan` (`ShipWays`: 1.6 m/s, running 3.4 m/s).
An aircraft waits for a pilot, and a tank with robots for 2 soldiers (`CrewRules.pilot_in()`, `riders_in()`; after 12 s they go without; when nobody is free, after 3 s). An aircraft without a pilot does 30% less damage (`CrewRules.no_pilot()`, used in `Combat.hit`). `away(sim, person)`: out there in the unit. `Ent.hands` of the carrier = how well the people do their work (1 = normal).
`crew_order(what, value)`, `hire(job)`, `CrewRules.assign(sim, person, unit_id)` (pilots and soldiers).

### Lost people at sea
`Sim.rafts`, `Sim.swim`, `rescue(id)`. Rules: `sim/swimmers.gd`. All of it: `docs/RESCUE.md`.

### Soldiers on foot
`Ent.lands()`, `dug`, `beach`. Rules: `sim/infantry.gd`. All of it: `docs/SOLDIERS.md`.

### Shipbuilding
`sides[0].refit: ShipRefit` (null for the enemy), `Sim.wrecks`. Rules: `sim/refit.gd`, `sim/salvage.gd`. All of it: `docs/REFIT.md`.

### Shots
`Combat.fire` books the damage for later, and it always arrives. At a tank or boat with `hand` it calls `fire_ahead`: the shot has a place (x, z), and `is_there` decides when it lands.
Hills: `Combat.sees(s, gun, e)` (one look in a second, kept in the Ent), `is_open` (the same from any place, not kept), `or_open` (another target when a hill hides the first one).
Everything on the ground that fires at a target asks `sees` first, and moves on when the answer is no (`GroundRules._fight`, `view_place`).

### The last battle
`Sim.duel` = the round, who is away, where she went, when she is back, her smoke. Defaults: `TorpedoRules.DUEL`; an old save gets the missing keys. All numbers are constants at the top of `sim/torpedo.gd`.
Event `flee` {round, who, hull}. Nobody breaks off later than `FIGHT_MOST` seconds after the first hit, so the war always ends.
Measure: `godot --headless --path . --script tests/duel.gd -- <level> <first> <count> [folder] [from]` plays whole wars and prints length, rounds and changes of the lead. With a folder it stores each war at the start of the last battle; `from` plays only the battle again.

### What the war remembers
`Sim.story` (large moments), `harm` (who hurt the ship in the last attack), `notes` (the step of the goals, written by the UI), `raid` (id of the gunboat of the first minute). All optional in a save. Code: `sim/war_log.gd`.

### The enemy commander
`Sim.rival` = {last, did, wait, hunt}. `Rival.hear` gets each sentence of `Leader` of side 1 from `Sim.say`, `Rival.event` and `Rival.step` come from `WarLog`. It only reads the war and takes no random number (`test_rival_changes_nothing`).
A new sentence in `Leader` needs a row in `Rival.ORDERS` (a test finds it). `tests/radio.gd` measures the messages in wars that the computer plays: how many, how often they come true, how long before the first shot.

### Events
Dictionaries with `type`, `t` and: shot {from, to or x+z, time, big, close, kit; hand: a shell by hand; aimed: at a unit that the player drives, with to and x, y, z. Both end with impact}, hit {id, dead} (by the hand of the player), dead {id, x, z, unit, side, big}, missile {id, side}, burst {id, x, z, side},
flares {side}, shell {from, x, z, time, side}, impact {x, y, z, side, kit, big, id, hits} (a shell by hand comes down, see `AimRules`; aimed: a shell at the unit that the player drives, id 0 = it missed), splash {x, z, hits}, torpedo, noise, torpend {x, z, kind}, launch, takeoff, landed, run, aboard, dropped, made {id, side, unit}, place, built {id, side}, capture {island, side, old},
crew_hurt {who, name, job, place}, crew_dead (the same), crew_saved {who, name, job, by: type of the unit}, hired {who, name, job}, fire {place, key}, fire_out {place, key, name}, repaired {side, key, name},
found {island}, underfire {id}, system {side, key}, fixed, aground {side}, shield {id}, last, over {win}, nature {kind, stage: warn start fall hit help end, island, x, z} (see `Nature`), gift {id, side}, say {text, at: null or {x, z}, kind: info good warn, radio (her orders, read by our radio) rival (she speaks)}.
`Game` takes them out of `sim.events` each frame and gives each one to `world.event(e)`, `audio.event(e)` and `ui.event(e)`.

## World
```
setup(sim), sync(alpha, dt)       # alpha: 0..1 between the last two steps. Ents with live = true are drawn at x, z, a
event(e), ground_y(x, z) -> float (sea = -0.6), view_pos(id) -> Transform3D (what is drawn now), camera: Camera3D (set by Game, for the sea and the rain)
set_hidden(id, bool)              # do not draw this Ent (the camera is in it)
carrier_xf() -> Transform3D       # the player carrier, with the movement of the waves
show_part(part, on)               # the ship of the player: "shell", "house", "dark", "dock", "hull". on = null: World decides
night: float 0..1, shake: float (Game reads it)
```
## Bridge
The top floor of the house. Its floor is at `Bridge.FLOOR` of the ship (`bridge.global_transform = carrier_xf() * FLOOR`). The other rooms: `ShipInside`, see `docs/SHIP.md`.
```
STATIONS: Array[Dictionary] {id, name, text, key, eye: Transform3D (local camera place when you use it), ...}
setup(sim), sync(dt, state)       # state: {rudder, gas, alarm, chart: Texture2D or null}
walk(pos: Vector2, move: Vector2) -> Vector2 (uses ShipWalk), facing(cam_local: Transform3D) -> String (station id, or "")
```
## Audio
`setup(sim)`, `event(e)`, `sync(dt, listener: Transform3D, state)`, `ui(name)` (click, order, no, ready, good, alarm), `volume(bus, 0..1)`.

## Ui
Emits `station(id)`, `resume`, `start(level)`, `quit`; holds no rules. Game sets `ui.mode`. See `docs/UX.md`.

The ship of the player, its rooms and its people: `docs/SHIP.md`.
