# Controls and UI: the design

The browser version felt clunky: too many boxes, two systems for one job, about 25 keys, three ways to give an order,
a mouse that had to be captured again and again, hard cuts between stations. This version is designed new. Do not copy the old UI.

## Rules
1. **One screen, one job.** Each station shows only its own things. Never more than one side panel at a time.
   The only thing that is always there is a thin top line: Steel, Manpower, Fuel, Hull, the goal, weather, time, speed.
   A small plate under it gives the reason of a new goal for 12 s. It comes back, with the aim of the war, while the pointer is on the goal:
   a plate that stays would hide names on the map. In danger the red line takes its place.
   C, or a click on the goods, opens the list Supplies: where each good comes from, and where the boats are.
   "Messages" in the top line opens the last 20 messages with their time and "Show", in the same place.
2. **One set of keys.** WASD moves (walk, steer, drive, pan the map). The mouse looks or points. Left click = act.
   V, or a short right click = zoom on and off in 3D views. Holding right zooms while it is down, a pinch zooms by any amount.
   Leaving the station ends the zoom. On the map the right button gives an order. E = use, and leave. Esc = one step back, always:
   from a vehicle that was opened from the map, both go back to the map.
   1 to 8 = stations. Tab = next vehicle. Space = pause. B = bring it home. R = missile. H = show the keys of the station.
   One key has one job in all stations. All else is a button on the screen of the station.
   The table is in `ui/keys.gd`. No other file names a key: texts write `{home}`, and `Keys.fill` puts in the present key of the player.
3. **One order model.** Select, then right click on the target. The game picks the right order from what is under the
   pointer: water or own land = move, enemy = attack, free or enemy island = attack and take it, own carrier = come back.
   The orange mark of people in the water = take them on board (with nothing selected the nearest boat goes; the mark also has a button for it).
   Units that are still inside the carrier can be selected and ordered too. They launch alone. There is no separate launch step.
4. **No precision work.** The player chooses where a building stands (James asked for this): click the island, click "Gun tower", click the ground.
   A see-through model shows it. Within 9 m of a bad place it moves to a good one alone. Hold and drag = turn. Shift = build more.
   A second click on the card takes the best free place. Code: `ui/placer.gd`.
5. **No second click to look.** The 3D views capture the mouse at once. Map, hangar and power show the pointer.
6. **No hard cuts.** The camera glides (0.45 s) between the bridge and a station.
7. **Direct control answers at once.** The carrier at the helm and a driven vehicle move each frame, not each rule step.
8. **Mac trackpad is a first class input.** Two fingers = pan, pinch = zoom, Control and click = right click.
   No function may need a mouse wheel, a middle button, or two buttons at one time.
   A click shorter than a step of the rules still fires: it is remembered until a step has read it, at most 0.25 s. One click = one shot.
9. **Help at the moment of need.** One line at the bottom centre, at most 3 key hints. One short goal line in the top line.
   Later the key H, or the last cell of the station strip, shows all keys of the station. The menu has a page Controls.
10. One name for one thing, everywhere: Power (station), Engines (system), Hull, Scout plane, Attack plane, Lifter.
11. On the map no icon covers another. Units of one side join in a group with a number, all others move apart, and a thin line shows the true place.
12. No choice hides a cost: say what gets worse, with numbers (100% → 50%). In a list of changes green is better and red is worse. For the state of the ship red means that something stops. A problem names its cure. "Not enough" says how much and how long: "14 Steel short: about 70 s".
13. Plain places on the ship: back, front, left, right. No port, starboard, aft, forward.
14. One colour is one role: red = Gun ship, blue = Plane ship, yellow = Yard ship. Each lamp also has its own sign, for people who do not see the colours.
15. Icons with text. The most important action of a screen is one orange button. In the Hangar this is only the unit that the goal names.
16. Messages (`ui/toasts.gd`) are never in the way. They have only the free part of the screen (`area()`), at each text size: no panel, button or station strip under them.
    A click goes through them, only "Show" takes it. A red one is not pushed out by a green or blue one: it waits until there is room. A new yellow one, often the answer to a click, comes first for 4 s.
    Equal news within 10 s joins ("3 tanks lost"). "The enemy took X" is larger and stays 14 s. When the station changes, its limit counts at once (Crew, Ship 1; Power 2; others 3).
    The enemy commander has a violet message with a radio and a name line ("Enemy radio", "Commander Korr"). It is never red, has no alarm, takes only a free place, and waits for one like a red message.
17. The state of a thing is always its health in %, not its damage. Broken is "Broken".

## Stations
| Key | Station | Mouse | What the player does |
|---|---|---|---|
| Esc / E | Bridge | captured | Walk, look at a console, E to use it |
| 1 | Helm | captured | W and S move the engine lever in steps and it stays there (Back, Stop, Slow, Half, Full). A and D steer while held. F = sail to the island in the middle of the view (autopilot). The view turns first to the island of the goal, and F takes that one while it is on the screen. Any W, S, A, D ends the autopilot |
| 2 | Map | pointer | The command view. See below |
| 3 | Hangar | pointer | Build units: each card has one button Build with the price. When it cannot build, the button says why and how long. A click on a weapon only chooses it, for the next unit. At the right: when a tank is better and when soldiers are. See the deck. A Yard ship shows two units in work |
| 4 | Weapons | captured | Left = deck gun, V = zoom. W, S, A, D = lever and rudder like at the helm, shown small over the weapons. Broken or no power: one line with the cure, no other hints. R = cruise missile, G = torpedo, Z = decoys |
| 5 | Vehicles | captured | Drive a unit. Tab = next one. B = bring it home. R = missile at the enemy in view |
| 6 | Power | pointer | Three buttons set all cells: Fight, Sail, Repair (`UiEngine.preset`). The present one is marked, equipment without power gets its units first. Free power: one green line, and a + on the next cell of each system. The pointer on a cell shows before the click which cells go out, and the effect with numbers. A broken system gives its power first |
| 7 | Crew | pointer | See all people, what they do, how good they are (New, Trained, Skilled, Expert), and how many jobs at the equipment are filled. Three orders: repair first, guns, ready first. Hire a new person for a dead one. See "Posts" below |
| 8 | Ship | pointer | Shipbuilding (docs/REFIT.md): the ship cut open with its 12 places, BACK and FRONT at its ends. Click a place, click what to build. Each choice says before you pay what it takes and from whom. The worst problems stand at the top right with their cure. The same choice opens with E at the place itself (`ui/build.gd`) |

## Upgrades and roles (`ui/ship.gd`, `ui/place.gd`)
- **Badge** over the ship, always there: four lamps (filled = the upgrade works, only a frame = it comes, grey = free) and two lines: "No role yet", "HALF A GUN SHIP. 1 more for the full role" with what half a role does, or "GUN SHIP" with the full ability. When no role can have three (`role_hopeless`): "No full role possible: change one upgrade for 10 Steel".
  A click on it opens "The three roles" (`UiShip.Roles`): for whom each role is good, what 2 and 3 upgrades give, and the upgrades that count. This is the only place with the full text of a role. Esc or any click closes it.
- **Panel of a place:** the title is the thing, the small line is the place. What the thing is and takes is in the tooltip. No health bar while it is healthy.
- **An upgrade card has three parts:** name, price and real time (`work_time`, with the way of the engineers); the role, "Gun ship 1 of 3"; what changes, with numbers. The sentences of `MARKS` are there only when no number says the same (`UiPlace.SAYS`). Both cards fit without scrolling at text 90 and 100.
- **Replace** (`do: "swap"`): engine, gun and hull show "Replace with" in place of Remove, with the price minus the Steel that comes back, "Pushes 340 t, not 170 t" (`UiPlace.swap_words`) and the changes. A thing with upgrades has it as one small button. In rooms, bays and mounts "Replace" opens the list, next to a small Remove.
- **Build lists:** first what the player can build now, then what is too dear, then what needs an island (only that, no numbers). Nothing moves while the pointer or the keys are in the list. What the ship has already is one last line. Weight only when it changes the speed.
- **Names and picture:** cards of left places are over the ship, cards of right places under it. The Left room is drawn at the left of the Right room. Only the chosen place and the one under the pointer have a line to the ship.
- **Weight:** "(engine damaged)" when the limit is lower for that reason.
- **The cost of the work** stands over the cards: "During the work: speed 34 → 9 kn" (`UiPlace.during`). No line when nothing gets worse. What is short is there too, one time for both cards.
- **Remove** asks one time and says then which upgrade is lost, and what happens to the role (`UiPlace.loses`). A Replace card says it too.
- **Something else is repaired first** (`mend`): the panel says "They repair the vehicle store first", and the thing still works.
- **Large text:** the panel scrolls, and "More below" stands at its edge (`UiPlace.More`).
- **All 4 used:** the panel says it and shows the four. A click opens the place, there the change costs less.
- **Planning:** a choice of equipment says "Later: Gun or Yard upgrade".
- `UiPlace.plan()` = the upgrades with those in the queue, `UiPlace.Lamp` = one lamp.

## Posts (`ui/crew.gd`)
- The head line says the rule: "A person who runs equipment cannot repair or build. A star marks an expert, who can run two things."
- Each group: "2 of 2 jobs filled, 3 spare". No percent while there are enough people, else "Too few engineers: repair is 14% slower" (`Ent.hands`, only the people; too few beds are said at the top right). People who run something come first: "Runs the workshop".
- A click on a person, or the arrows and Enter: "Learn another job" with the price, what is lost, what it does to the ship ("Repair 86% → 98%", `UiCrew.speeds`), and the reason when it is not possible. Esc closes it.
- Messages on Crew and Ship are low and wide, so that they cover no button. On Ship the reason of the goal goes away for as long as there is a message.

## The start and the goals
- **Opening card** (`ui/opening.gd`): only in a new war. Who you are, the aim with the clock of the shield (`Rules.LAST_BATTLE`), the first job, and the enemy commander with her character. The time stands still until a click or Enter.
- **Goals** (`ui/goals.gd`): each step has `text` and `why`. A step can have other words for a station (`"ship": ...`), at the place (`near`) and in its panel (`panel`),
  so the goal never names a key that does something else there. A step with `wait` stands aside while it makes no sense (the engineers still work, no wreck is known),
  comes back later, and goes away after 3 minutes. The first work on the ship (`room`, `clear`, `first`) also waits when the player takes Cinder first: until Cinder has its depot, and in each fight. A step with `most` goes away after so many seconds: the gun tower on Foundry, one more ship part, driving a tank.
- **First upgrade:** when 3 things are built and there is Steel for it, one goal names a place and the reason. It goes away with the first upgrade or after 3 minutes.
- **At the helm** the plate with the reason stands in the window, under the screens.
- **The first minute:** one enemy gunboat comes at the ship (`Setup.raid`, only in a new war with a player). The ship alone sinks it, so nobody can fail.
- **The next island** (`ui/next.gd`, `UiNext`): "Take Tern next: no guns (key 2). You have 4 of 6 islands". It is the weakest near one, from what the player knows, and it stays at least 60 s.
  An island that was ours comes a little earlier: "Take Foundry back: 5 guns. Bomb it first". An island without a scout: "Scout Harrow next".
- **What holds an island** (`ui/advice.gd`, `UiAdvice`): after Foundry, or when Foundry takes more than 2 minutes, the goal line asks for 3 gun towers on each island, 10 tanks when there is enough Steel and Manpower,
  a house when Manpower is under 12, an upgrade, and enough tanks before an attack.
  With one upgrade on the ship it names the next one of the same role, or a thing to build that can get it. Each one stays 100 s at most, then it is away for 200 s. The reason always says how much the player has.
  Measured with a scripted player who does only what the goals say: before, he had 341 Steel and no island at the end. On easy he now keeps 2 or 3 islands for 30 minutes.
- **Time after a capture** (`Leader._must_turn`, `_in_the_way`, `grace` in `Rules.LEVELS`): the enemy does not attack an island that the player took just now, and no enemy group drives over it on its way to another one.
- **Goals that come back** (`UiNext.step`), never in a fight for an island and up to 15 s after it: Fuel below 5 without a Fuel island that works (names the island, then 3 minutes rest),
  an island at the front after the first attack of the enemy leader, with 3 or more islands ("Make it a Stronghold", one time in a war), and engineers without a job for 60 s with more than 40 Steel (then 2 minutes rest). State: `Sim.notes.next`.
- **The goal line never asks for something impossible.** A lost island: "Take Foundry back" with its guns and the way to do it. Tanks on their way: "Your tanks swim to Foundry". Autopilot: "Your ship sails to Cinder".
  No tanks: build some. An enemy who stops the building: who it is, and what to send. In the last 5 minutes of the shield the line counts down. Code: `UiGoals._tell()`.
- **People in the water** (`ui/swimmers.gd`, docs/RESCUE.md): the first time in a war the goal line says how to send a boat. It stands aside when the case is over.
- **The last battle has up to three rounds** (`TorpedoRules`, goal step `sink`). At about 66% and 33% hull the enemy carrier runs away behind smoke, to her islands or units. One line gives both sides of the choice:
  "Follow it, 620 m NE: 65% hull, 3 guns there. Or repair: it is back in 1:10 with 79%". When your ship is the weaker one and sails away, she lets you go: "Repair now: the enemy carrier comes in 1:05". In the last round nobody runs.
  This line stands before all other goals. A red mark with name and way shows the enemy carrier in the outside views, an arrow at the side when she is out of the picture. The arrow stays above the messages.
- **Save:** `Sim.notes` keeps the step and `used`. A war without it finds the step from the islands that were taken.
- **The enemy commander** (`sim/rival.gd`): Korr is proud, patient or reckless (the seed decides). Only her words change, never a rule: no line may promise what the rules do not do.
  At most one message each 45 s. The radio reads her orders only when they are still true and matter to the player: an island of his, or one that his units go to. "She looks at", until she attacks.
  Without a radar mast or the island Lantern the name of the island is missing. The rule stands in the first such message, on the page Last messages and on Lantern.
  She speaks one time each: the first gunboat, the first island in both directions, a hunt that failed, the middle of the shield clock, no shield, her flight. Her last words are on the end screen.
- **End screen:** who sank the ship, how the islands stood, one piece of advice, up to 7 moments of the war (also each round of the last battle) and the names of the dead. Data: `sim/war_log.gd`.
- **Station strip:** a red number on Ship, Power and Crew = things that are wrong there, with the words in the tooltip (`Ui.problems()`).
  A small orange bar on Ship = the engineers have no job, and there is something that they can do (`Ui.idle_engineers()`).
- **Helm:** a ship with too much weight shows its top speed next to the speed.

## Map: one zoom from chart to battle
The real 3D world seen from above, with one continuous zoom. Far away it reads like a chart (icons, names, range circles).
Near, it is the battle itself. Left click selects, left drag draws a box, right click orders. Click an island: a card on the right
with what it makes, its guns, and big buttons (ours: Build supply depot / factory / tower. Not ours: Send tanks, Scout).
- **The name of an island** shows a gun sign and the number of guns that work, as the player saw them last ("?" = not seen, also for own islands "0"). A shield means only Stronghold and protection.
- **Card of another island** (`ui/intel.gd`, `UiIntel`): one sentence before the buttons says if the free units are enough: "3 guns. 4 tanks are enough", "5 guns. 6 tanks are too few: use planes or missiles first".
  The orange button is the good choice: Send, or Scout for an island that nobody has seen. Nobody free: grey, with the reason. The numbers of tanks are measured (`UiIntel.TANKS`). Never use things here that the player has not seen.
- **Jobs** on the card of an own island come with the third island, or when the player has used one. Each button says goods and guns; the pointer gives the exact numbers. A Stronghold is worth it with 4 guns.
  The best island for a Port says so when it brings 7 goods a minute or more, and is not at the front.
- **Supplies list:** "a minute" stands over the numbers. One sentence for each good fits the moment (short, runs out, more than you use, enough for so many tanks).

Bottom: one row of cards for the units, in groups by type, also those on board. Click a card = select, double click = go there.

## Driving
- Tank and gunboat: W/S throttle, A/D turn the hull. The gun follows the mouse on its own. Camera behind, smooth.
- Planes: the aircraft flies to where the mouse looks (also up and down). W/S = faster, slower. No rudder work.

- **Shots at a tank or boat that the player drives can miss.** The gun aims at the place where the vehicle will be. The shell is slow (66 m/s), so turns and speed changes get out of its way.
  An endless circle helps less near the enemy, because the gun guesses a part of the turn. Standing still or a straight way does not help. Near the enemy (20 m) nearly all shots hit.
  A miss is a column of water or earth next to the vehicle, with its sound. Aircraft, the carrier, and all units with their crew are hit as before.
- **Hills stop direct shots**, for both sides: tanks, boats, gun towers, trenches and deck guns. Bombs, cruise missiles, the far shells of the deck gun and all shots at or from aircraft go over them.
  A tank whose target is behind a hill drives nearer until it sees it. A ship looks for water with a free line. When there is none, it says so and ends the order.
- A hit and a kill by hand have their own sounds (metal, a plate that breaks). The deck gun kicks the view a little when the player fires it.
- A hit on the driven vehicle: red edge, red arc on the side of the attacker, shake, sound. Hits on the carrier shake the view less when it is far away.
- After a loss the view stays at the wreck and says what was lost and who did it. After 3.5 s it offers the nearest other vehicle (Tab) and the map.
  Nothing jumps alone.
- "E use" stands at 68% of the height, under the sign that the player looks at. No island names during a talk.

## Look
Blocky low-poly like Carrier Command 2. Grey ships with orange (#e07b2a) for the player, dark red (#9c2420) for the enemy.
UI: near-black blue-grey panels (#10171b, 88%), text #e6f2ef, muted #b3d1cc, teal lines #5cc9c0, orange #e07b2a for the main action,
danger #ff7a66, good #7ccf5e. Barlow for text, Barlow Condensed for numbers and titles. Smallest text 16 px at 1440x810.
All text in the game uses short, plain English sentences.
