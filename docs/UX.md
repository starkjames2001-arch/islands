# Controls and UI: the design

The browser version felt clunky: too many boxes, two systems for one job, about 25 keys, three ways to give an order,
a mouse that had to be captured again and again, hard cuts between stations. This version is designed new. Do not copy the old UI.

## Rules
1. **One screen, one job.** Each station shows only its own things. Never more than one side panel at a time.
   The only thing that is always there is a thin top line: Steel, Manpower, Fuel, Hull, the goal, weather, time, speed.
   A small plate under it gives the reason of the goal and the aim of the war. In danger the red line takes its place.
   C, or a click on the goods, opens the list Supplies: where each good comes from, and where the boats are.
2. **One set of keys.** WASD moves (walk, steer, drive, pan the map). The mouse looks or points. Left click = act.
   Right mouse button = zoom in 3D views, order on the map. E = use, and leave. Esc = one step back, always.
   1 to 8 = stations. Tab = next vehicle. Space = pause. B = bring it home. R = missile. H = show the keys of the station.
   One key has one job in all stations. All else is a button on the screen of the station.
   The table is in `ui/keys.gd`. No other file names a key: texts write `{home}`, and `Keys.fill` puts in the present key of the player.
3. **One order model.** Select, then right click on the target. The game picks the right order from what is under the
   pointer: water or own land = move, enemy = attack, free or enemy island = attack and take it, own carrier = come back.
   Units that are still inside the carrier can be selected and ordered too. They launch alone. There is no separate launch step.
4. **No precision work.** The player chooses where a building stands (James asked for this): click the island, click "Gun tower", click the ground.
   A see-through model shows it. Within 9 m of a bad place it moves to a good one alone. Hold and drag = turn. Shift = build more.
   A second click on the card takes the best free place. Code: `ui/placer.gd`.
5. **No second click to look.** The 3D views capture the mouse at once. Map, hangar and power show the pointer.
6. **No hard cuts.** The camera glides (0.45 s) between the bridge and a station.
7. **Direct control answers at once.** The carrier at the helm and a driven vehicle move each frame, not each rule step.
8. **Mac trackpad is a first class input.** Two fingers = pan, pinch = zoom, Control and click = right click.
   No function may need a mouse wheel or a middle button.
9. **Help at the moment of need.** One line at the bottom centre, at most 3 key hints. One short goal line in the top line.
   Later the key H, or the last cell of the station strip, shows all keys of the station. The menu has a page Controls.
10. One name for one thing, everywhere: Power (station), Engines (system), Hull, Scout plane, Attack plane, Lifter.
11. On the map no icon covers another. Units of one side join in a group with a number, all others move apart, and a thin line shows the true place.
12. No choice hides a cost: say what gets worse, with numbers (100% → 50%). Red only when something stops. A problem names its cure. "Not enough" says how much and how long: "14 Steel short: about 70 s".
13. Plain places on the ship: back, front, left, right. No port, starboard, aft, forward.
14. One colour is one role: red = Gun ship, blue = Plane ship, yellow = Yard ship. Each lamp also has its own sign, for people who do not see the colours.
15. Icons with text. The most important action of a screen is one orange button.

## Stations
| Key | Station | Mouse | What the player does |
|---|---|---|---|
| Esc / E | Bridge | captured | Walk, look at a console, E to use it |
| 1 | Helm | captured | W and S move the engine lever in steps and it stays there (Back, Stop, Slow, Half, Full). A and D steer while held. F = sail to the island in the middle of the view (autopilot). Any W, S, A, D ends the autopilot |
| 2 | Map | pointer | The command view. See below |
| 3 | Hangar | pointer | Build units, choose the weapon of the next unit on its card, see the deck. A Yard ship shows two units in work |
| 4 | Weapons | captured | Left = deck gun, right = zoom, R = cruise missile, G = torpedo, Z = decoys |
| 5 | Vehicles | captured | Drive a unit. Tab = next one. B = bring it home. R = missile at the enemy in view |
| 6 | Power | pointer | Power and repair |
| 7 | Crew | pointer | See all people, what they do, how good they are (New, Trained, Skilled, Expert), and how many the equipment needs. Three orders: repair first, guns, ready first. Hire a new person for a dead one. See "Posts" below |
| 8 | Ship | pointer | Shipbuilding (docs/REFIT.md): the ship cut open with its 12 places, BACK and FRONT at its ends. Click a place, click what to build. Each choice says before you pay what it takes and from whom. The worst problems stand at the top right with their cure. The same choice opens with E at the place itself (`ui/build.gd`) |

## Upgrades and roles (`ui/ship.gd`, `ui/place.gd`)
- **Badge** over the ship, always there: four lamps (filled = the upgrade works, only a frame = it comes, grey = free) and one sentence: "No role yet: 3 upgrades of one colour", "2 of 3 for Gun ship", "GUN SHIP. All weapons ...". An upgraded place has the colour at its left edge and its sign, and its thing has the name of the upgrade.
- **Panel of a place:** a thing that can be upgraded shows two cards: name, role with "2 of 3", what is better (green), what is worse (red), the price, and what changes on this ship (`UiPlace.changes` with `RefitRules.after`). The one that is there says "Chosen" and is no choice for the keys. "Switch off" and "Remove" are small there; what they change is in the totals and the tooltip. The list of problems is one line.
- **All 4 used:** the panel says it and shows the four. A click opens the place, there the change costs less.
- **Planning:** a choice of equipment says "Can be upgraded: Gun or Yard".
- `UiPlace.plan()` = the upgrades with those in the queue, `UiPlace.Lamp` = one lamp.

## Posts (`ui/crew.gd`)
- Each group says how many posts are filled and who is free, in words for its job: "Posts 3 of 4. 1 free to repair and build". People with a post come first: "Runs the workshop". A star = an expert, who fills two posts.
- A click on a person, or the arrows and Enter: "Learn another job" with the price, what is lost, and the reason when it is not possible. Esc closes it.
- Messages on Crew and Ship are low and wide, so that they cover no button. On Ship the reason of the goal goes away for as long as there is a message.

## The start and the goals
- **Opening card** (`ui/opening.gd`): only in a new war. Who you are, the aim, the first job. The time stands still until a click or Enter.
- **Goals** (`ui/goals.gd`): each step has `text` and `why`. A step can have other words for a station (`"ship": ...`), at the place (`near`) and in its panel (`panel`),
  so the goal never names a key that does something else there. A step with `wait` stands aside while it makes no sense (the engineers still work, no wreck is known),
  comes back later, and goes away after 3 minutes.
- **First upgrade:** when 3 things are built and there is Steel for it, one goal names a place and the reason. It goes away with the first upgrade or after 3 minutes.
- **At the helm** the plate with the reason stands in the window, under the screens.
- **Station strip:** a red number on Ship, Power and Crew = things that are wrong there, with the words in the tooltip (`Ui.problems()`).
  A small orange bar on Ship = the engineers have no job, and there is something that they can do (`Ui.idle_engineers()`).
- **Helm:** a ship with too much weight shows its top speed next to the speed.

## Map: one zoom from chart to battle
The real 3D world seen from above, with one continuous zoom. Far away it reads like a chart (icons, names, range circles).
Near, it is the battle itself. Left click selects, left drag draws a box, right click orders. Click an island: a card on the right
with what it makes, its guns, and big buttons (ours: Build supply depot / factory / tower. Not ours: Send tanks, Scout).
Bottom: one row of cards for the units, in groups by type, also those on board. Click a card = select, double click = go there.

## Driving
- Tank and gunboat: W/S throttle, A/D turn the hull. The gun follows the mouse on its own. Camera behind, smooth.
- Planes: the aircraft flies to where the mouse looks (also up and down). W/S = faster, slower. No rudder work.

## Look
Blocky low-poly like Carrier Command 2. Grey ships with orange (#e07b2a) for the player, dark red (#9c2420) for the enemy.
UI: near-black blue-grey panels (#10171b, 88%), text #e6f2ef, muted #b3d1cc, teal lines #5cc9c0, orange #e07b2a for the main action,
danger #ff7a66, good #7ccf5e. Barlow for text, Barlow Condensed for numbers and titles. Smallest text 16 px at 1440x810.
All text in the game uses short, plain English sentences.
