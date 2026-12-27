# Standing Orders

You are the captain of an old cargo ship that was rebuilt for war, with a crew of 24. Take the islands, build tanks, boats and planes, and sink the enemy carrier.
At the start the ship is a wreck. It has 12 places for equipment: guns, engines, armour, a sick bay, a workshop and more. You choose what your engineers build there, and Steel from islands and from wrecks at sea pays for it.
Walk through the whole ship: from the bridge down to the engine room, through the hangar, and over the decks. The people on board work, eat, sleep and fight fires. Look at a person and press E to talk or to give an order.
The game is made with [Godot 4.7](https://godotengine.org/download/).

## Play

**With the Mac app:** unzip `StandingOrders-mac.zip` and open *Standing Orders*. The app is not signed by a registered Apple developer, so macOS stops it the first time. Open *System Settings > Privacy & Security*, go down to *Security* and click *Open Anyway*. You do this one time.

**With Godot:** install Godot 4.7.2, click *Import*, select `project.godot`, and press *Run* (Cmd+B on a Mac, F5 on Windows and Linux).

## Controls

| Key | What it does |
| --- | --- |
| Mouse | look, aim, point at things |
| W A S D (Shift: run) | walk, steer the ship, drive, fly, move the map |
| 1 to 8 | helm, map, hangar, weapons, vehicles, power, crew, ship |
| H | show or hide the keys of the station |
| E | use the console in front of you, talk to a person, or leave a station |
| Esc | one step back, then pause |
| F (helm) | sail to the island that you look at |
| Click, then right click (map) | select units, then send them |
| Tab | the next vehicle |
| V, or a short right click, or a pinch | zoom. Holding right zooms while it is down. In a plane a right click opens the camera under it, which aims the deck gun |
| R | cruise missile (weapons, vehicles, map) |
| G | torpedo (weapons) |
| Z | decoys |
| B | bring it home: the vehicle that you drive, or the selected units on the map |
| Space | pause or continue the time |

All keys can be changed in *Settings > Change keys*. The menu page *Controls* lists all of them.

The game saves the war by itself.

## For developers

- `docs/ARCHITECTURE.md`: the parts and the rules between them. `docs/UX.md`: the design of the controls and the screens.
- `sim/` rules of the game, `world/` sea, islands and models, `bridge/` the bridge, `ship/` the other rooms and the people (`docs/SHIP.md`, shipbuilding: `docs/REFIT.md`, goods and supply boats: `docs/SUPPLIES.md`, lost people at sea: `docs/RESCUE.md`, soldiers on foot: `docs/SOLDIERS.md`), `ui/` screens, `audio/` sound, `main/` input and camera.

Run `godot --headless --path . --import` one time after a fresh clone. Then:

```
sh tests/all.sh                                                   # all rules, in 4 parts at the same time
godot --headless --path . --script tests/run_tests.gd -- refit   # only the tests with this word in the name
godot --headless --path . res://main/dev/play.tscn               # a scripted player goes through all stations
godot --headless --path . res://ui/dev/pointer_test.tscn         # clicks on the screens
godot --headless --path . --script tests/balance.gd -- normal 1 4   # computer against computer
godot --headless --path . --export-release macOS build/StandingOrders-mac.zip
```

The export needs the export templates of the same Godot version. The font is Barlow (`assets/fonts`, Open Font License). `tools/make_sounds.py` makes all sounds.
