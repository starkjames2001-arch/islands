# Shipbuilding

The player starts with a wreck and builds their own ship during the war. The places are fixed; what stands in them is the choice of the player.
There is never room for everything, and everything has a cost.

**Story:** the navy is gone. An old cargo ship, a crew of 24, and a new captain. One long war, a little in the future.

## Rules (`sim/refit.gd`, `sim/ship_refit.gd`)
- 12 places (`SLOTS`), each of one kind: room, bay (main deck), engine, gun, mount, hull. 18 things to build (`ITEMS`).
- States of a place: `empty`, `junk` (rests), `locked`, `build`, `ok`, `wreck`. See `ShipRefit`.
- Orders: `RefitRules.can / order / cancel / hurry / switch`. Questions: `has`, `works`, `stats` (also "as if this stood there"), `price`.
- **Steel** builds everything: units, buildings and the ship. For the ship it also comes from rests on board, from each island that is taken, and from wrecks at sea (sail near one). The steady income is in `docs/SUPPLIES.md`.
- **Engineers build it.** The first job in the queue is in work. They walk to the place (`SLOTS.place`), carry steel and weld. Fires and heavy damage come first.
- **Weight:** more than the engine can push (`LIFT`) makes the ship slower. **Power:** equipment takes units from the 8 of the ship; a generator gives more. When there is too little, the last thing that was switched on stops. **People:** who runs a thing does no other work, and a thing without its people works at half (see "Posts"). **Fuel:** engines, generator and smelter burn it.
- **Damage:** a hit on a system also hits the things with this `part`. At 0 health a thing is a `wreck`. Repair it for half the price, or clear it and build something else. A magazine explodes, fuel tanks burn.
- The enemy has no refit (`null`) and works at the normal rates.

## Upgrades and roles
A ship carries only **4 upgrades** (`MARKS_MAX`). They are the lasting decision: more than 4 only by taking something else apart.
- Two upgrades for each of 6 things (`MARKS`), one thing carries one. Order: `do: "mark"`, item = the upgrade, 40 s. **Each one that the ship has makes the next one dearer** (`MARK`, `MARK_MORE`): 15, 25, 35, 45 Steel and 3, 8, 13, 18 Manpower. The first is for minute 5 to 10, the last ones are a choice against 5 to 7 tanks. From one to the other of the same thing: 10 Steel, 20 s. A cancelled job gives the goods back, and a cancelled change leaves the old one.
- The thing must be `ok`. It stands still while the job is the first in the queue (`in_work`). Jobs in the queue count for the limit.
- Clearing or destroying the thing loses the upgrade. A repaired wreck has none.

| Thing | Upgrade | Role | Better | Worse |
|---|---|---|---|---|
| Workshop | Shell workshop | gun | weapons load 15% faster | bonus of the workshop 50% → 20% |
| | Dock workshop | yard | bonus 50% → 150% | 1 more engineer |
| Large engine | Race engine | gun | speed x1.2 | Fuel 3 → 5 a minute |
| | Tug engine | yard | lift 340 → 440 t | speed x0.9 |
| Heavy gun | Twin barrel | gun | reload 1.35 → 1.0 s, far salvos each 14.8 s, not 20 | 30 t, 1 more gunner |
| | Long barrel | plane | far shots 640 → 820 m, 50 → 70 damage | reload 1.35 → 1.5 s, far salvos each 22.2 s, not 20 |
| Radar mast | Gun radar | gun | anti-air x1.4 | sight bonus 35% → 15% |
| | Search radar | plane | sight bonus 35% → 60% | anti-air x0.8 |
| Vehicle store | Flight store | plane | attack planes hit 25% harder, planes ready 25% → 60% faster | no room for more units |
| | Assembly line | yard | the hangar builds 35% faster | no help for planes |
| Fuel tanks | Plane tanks | plane | planes fly 30% → 60% longer | 20 t |
| | Ship tanks | yard | equipment burns 40% less Fuel | no help for planes |

**Roles** (`ROLES`): 3 upgrades of one role on things that are `ok` and not in work. Too little power or too few people do not end it.
Gun ship: all weapons load 25% faster. Plane ship: attack planes hit 50% harder (`Ent.ship.hit`, used in `Combat.hit`), and planes on the deck are ready in half the time. Yard ship: the hangar builds `queue[0]` and `queue[1]` at the same time, each at 70% speed: 40% more in total (`ROLE_YARD`). One unit alone has the full speed.

`Ent.ship` holds all effects. `RefitRules._does` makes it for the war and for the preview (`after`), so both say the same.

## Posts (`sim/crew.gd`)
- **One person, one post.** Who runs a thing (`ShipCrew.posts`: id of the person → 1 or 2 places) does not build, repair or load planes. They still fight fires, get hurt, and sleep in one of 4 shifts (the thing goes on).
- **Experts** (skill 2.5 or more) fill two posts. At the start: 1 engineer, 1 gunner, 1 deck hand. Others learn by work.
- `CrewRules.share` chooses: experts when there are two posts or more, then the people with the least skill. Who has a post keeps it. The order of the things is `RefitRules.FIRST`.
- **Rates** (`CrewRules.hands`): 30% + 70% x (people without a post / (full number - 1)), at most 100%. For the weapons all gunners count, because their posts are the weapons.

| Ship | Repair | At half |
|---|---|---|
| start (gun, anti-air gun) | 100% | - |
| + sick bay, workshop, launcher | 100% (86% without the expert engineer) | - |
| workshop + large engine + smelter | 86% | - |
| the same with dock workshop, twin barrel, launcher, tubes, magazine | 72% | tubes, magazine |

- **No dead end:** without free engineers up to 2 soldiers do the work, building never stops, and each work goes on at 30%.
- **Another job:** 1 Manpower, 60 s (task `learn`), skill 0. 2 people stay in each job.

## How it works in detail
- **Building.** `CrewRules._build` sends up to 4 engineers to `SLOTS[id].place` (task `build`, `thing` = id of the place). One of them at a time runs to the dock for steel (`target` 1). `RefitRules.work_speed`: skill of the people who are there / 2, never less than 0.2, workshop +50%. Soldiers help (at half) when fewer than 2 engineers are left. Order: fires, badly damaged systems (below 50), badly damaged equipment, the first job, small damage.
- **Repair for free.** A thing that is damaged but not a wreck gets health back alone (`ShipRefit.mend` = where they work now).
- **Power.** The four systems use the same units. A new thing takes its units from the system that has the most (the last unit of a system stays; the engine gives last). `Ent.power_max` = units that the systems may use now. Too little: the newest things stop (`stop` = "power") and come back alone when units are free.
- **Fuel.** Each running thing burns its `fuel` all the time. At 0: `stop` = "fuel". They start again at 2 Fuel. The large engine then pushes like the old one.
- **Bunks:** 4 people come one time (they cost 4 Manpower), `crew.people` is then 28 long. Without working bunks everybody works at 88% (`crew.tired`).
- **Deck gun.** `Ent.gun` is a key of `Rules.SHIP_GUNS` ("" = enemy, "none" = no gun). All numbers are in `c.spec`: range, dmg, reload, `far` (reach by hand and at far targets), `salvo`. `Ent.kit` of a carrier stays "".
- **Damage.** Each hit on a system also hits one thing with the same `part`. A torpedo hits the thing that is nearest to its place (`ShipSlots.AT`). A hit below 200 takes at most 60 health. Plates wear off. Guns and engines take 70%.
- **Finds.** Behind a stuck door are always rests, and sometimes a find (`FINDS`). The goods come when the rests are cleared.

| Steel from | How much |
|---|---|
| rests | 5 for each place |
| something that works / a wreck on board, taken apart | 60% / 30% of its price |
| an island, the first time, by level 1 2 3 | 5, 8, 12 |
| smelter | 6 each minute |
| 7 wrecks at sea (`Rules.WRECKS`) | see `Rules.WRECKS` |
| enemy gunboat / supply boat that sinks within 230 m of the ship | 2 / 1 |

`Sim.wrecks`: Array of {id, name, x, z, steel, found: 0 to 1 = empty, known: draw it on the map}. The ship must be within 70 m and slower than 5 m/s for 12 s.

### Functions and fields for screens and models
```
RefitRules.trouble(sim, slot) -> String      # why it does not work well, and what helps. "" = fine
RefitRules.problems(sim) -> Array[Dictionary] # all that is wrong, the worst first: equipment, systems, weight, people.
                                             # {slot, system, text, effect, cure, bad: 0 to 2, go: the station that helps}
RefitRules.after(sim, slot, item, hp, off, mark = "-") # "-" = the present upgrade. the whole ship as if the item stood there: weight, speed, power of each system, what stops,
                                             # people. It changes nothing. Without slot: the ship now. The tests compare it with what happens
RefitRules.blocks(sim, slot, do, item)       # all that is missing for an order. can() gives the first one
RefitRules.short(sim, good, need) -> String  # "14 Steel short: about 70 s"
RefitRules.left(sim, job) -> float           # seconds until this job is ready
RefitRules.scrap(slots[id]) -> float         # Steel that comes back when it is cleared
RefitRules.stands(sim, side, item) -> bool   # one is there and not destroyed (it can be switched off)
RefitRules.has_job(refit, slot) -> bool
RefitRules.price(do, item, slots[id], marks(sim)) # for an upgrade: the third value gives the lower price for a change, the fourth the higher price of the next one
RefitRules.marks(sim) -> int                 # upgrades on the ship and in the queue
RefitRules.role(sim) -> String               # gun | plane | yard | ""
RefitRules.role_count(sim) -> Dictionary     # {gun, plane, yard}: how many count now
RefitRules.in_work(sim, slot) -> bool        # gets its upgrade now
RefitRules.burns(sim, slot) -> float         # Fuel each minute, with the upgrades
RefitRules.people(item, mark) -> Dictionary  # {job: people}
CrewRules.posts(sim) -> Dictionary           # {job: {need, filled, free, people}}
CrewRules.post_of(sim, person) -> String     # the place, or ""
CrewRules.expert(person) -> bool
CrewRules.can_change / change_job(sim, person_id, job) -> String    # "" = done
RefitRules.site(sim) -> String               # where the engineers work now, or ""
RefitRules.refresh(sim)                      # after a test changed a slot by hand
SalvageRules.at_work(sim) -> Dictionary      # the wreck at sea that the ship empties now, or {}
CarrierRules.bay_size(sim, side) -> int      # in place of Rules.BAY: 8, and 4 more for each store
CarrierRules.gun_rate(c) -> float            # loading speed of the deck gun, 0 = it cannot fire
CrewRules.ward(sim) -> String                # where hurt people lie: "sick_bay" or "cabins"
slots[id]: + stop "" | "power" | "fuel", manned, since, mark      ShipRefit: + mend, bay, speed, taken, role
Ent: + power_max (in place of Rules.POWER), gun, ship, more_air      Person.task: + "build", "learn" (until Person.learns)
```

### Events
All have `text`: a finished sentence for the player. No `say` comes with them. An empty text needs no message.

| type | fields |
|---|---|
| `refit` | slot, do, item: a job is done. The text says what the ship can do now, and what is worse |
| `refit_lost` | slot, item: destroyed. A magazine or tanks also start a `fire` |
| `steel` | amount, from: ship, island, wreck, sunk. More: slot / island / id / x, z |
| `wreck_found` | id, x, z: a wreck at sea is on the map now |
| `power_out` | slot, item: it stops because of too little power |
| `role` | role, text: the ship has a role now. role "" = it ended |
| `learned` | who, name, job, text: ready for the new job |

### Balance
`godot --headless --path . --script tests/balance.gd -- normal 1 16`: the computer plays both sides and builds with `ShipBrain`. `bare_normal`: it does not build. `normal@gun` (`plane`, `yard`, `none`): the plan for the upgrades, else the seed chooses. Results: 

With upgrades and posts, level normal, seeds 1 to 12 (`none`: 1 to 18):

| Plan | With upgrades | The same things without upgrades (`gun0` ...) |
|---|---|---|
| gun | 10 of 12 | 9 of 12 |
| yard | 7 of 12 | 8 of 12 |
| plane | 6 of 12 | 8 of 12 |
| all three | 23 of 36 (64%) | 25 of 36 (69%) |
| `none` (the old plan) | | 12 of 18 (67%) |

**What this says, and what not:** one row of 12 wars can be wrong by 28 points, the sums of 36 by 16. No upgrade effect can be seen in these wars, and the difference between the roles is not proved.
The computer wins more than before because it now shares the power well, builds the large engine before the heavy gun, and fires salvos at far targets. Without the far salvos it won 11 of 32. It uses planes badly, so the plane ship is probably better for a person.

Before upgrades and posts (0.7.1):

| Level | Won | Usual length | Places in use at the end |
|---|---|---|---|
| easy | 14 of 16 | 12 to 22 min | 3 to 11 |
| normal | 28 of 48 | 15 to 32 min, average about 28 | 8 on average, 10 in wins |
| hard | 4 of 16 | 10 to 37 min | 2 to 12 |
| normal, builds nothing | 5 of 16 | 15 to 32 min | |

Seeds 1 to 32 of normal were used to choose the numbers (19 won). Seeds 33 to 48 were only measured (9 won). With 16 wars a result can be wrong by 12 points or more.

## On the ship (`ship/slots.gd`)
`ShipSlots.AT`: the box of each place, and where the player stands to choose. At each place there is a sign with its name. E opens the choice for this place.
Each state looks different: empty (marks on the floor, "FREE"), rests, a stuck door, a building site (scaffold, plates, sparks, grows with `done`), the finished thing, a burnt wreck.
The ways of the crew are the same in all states. Everything of a place stays in its box.

## Screen
Station 8, "Ship": the ship from the side with its 12 places, the choice with prices and effects before you pay, the queue, and the totals of weight, power (who uses it), people and Fuel. While the pointer is on a choice, the totals show the ship with it.

Names of the places (one name everywhere): Left room, Right room, Back left bay, Back right bay, Front left bay, Front right bay, Engine bed, Deck gun, Bow deck, Flight deck side, Bridge roof, Hull sides. Left and right as seen by somebody who looks to the front.
