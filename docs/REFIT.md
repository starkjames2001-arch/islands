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
- **Weight:** more than the engine can push (`LIFT`) makes the ship slower. **Power:** equipment takes units from the 8 of the ship; a generator gives more. When there is too little, the last thing that was switched on stops. **People:** a thing without its people works at half. **Fuel:** engines, generator and smelter burn it.
- **Damage:** a hit on a system also hits the things with this `part`. At 0 health a thing is a `wreck`. Repair it for half the price, or clear it and build something else. A magazine explodes, fuel tanks burn.
- The enemy has no refit (`null`) and works at the normal rates.

## How it works in detail
- **Building.** `CrewRules._build` sends up to 4 engineers to `SLOTS[id].place` (task `build`, `thing` = id of the place). One of them at a time runs to the dock for steel (`target` 1). `RefitRules.work_speed`: skill of the people who are there / 2, never less than 0.2, workshop +50%. Soldiers help (at half) when fewer than 2 engineers are left. Order: fires, badly damaged systems (below 50), badly damaged equipment, the first job, small damage.
- **Repair for free.** A thing that is damaged but not a wreck gets health back alone (`ShipRefit.mend` = where they work now).
- **Power.** The four systems use the same units. A new thing takes its units from the system that has the most (the last unit of a system stays; the engine gives last). `Ent.power_max` = units that the systems may use now. Too little: the newest things stop (`stop` = "power") and come back alone when units are free.
- **Fuel.** Each running thing burns its `fuel` all the time. At 0: `stop` = "fuel". They start again at 2 Fuel. The large engine then pushes like the old one.
- **People.** The guns and the engine get their people first (`RefitRules.FIRST`). A thing with too few people works at half (`manned` false). Hurt people and people out there do not count.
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
RefitRules.after(sim, slot, item, hp, off)   # the whole ship as if the item stood there: weight, speed, power of each system, what stops,
                                             # people. It changes nothing. Without slot: the ship now. The tests compare it with what happens
RefitRules.blocks(sim, slot, do, item)       # all that is missing for an order. can() gives the first one
RefitRules.short(sim, good, need) -> String  # "14 Steel short: about 70 s"
RefitRules.left(sim, job) -> float           # seconds until this job is ready
RefitRules.scrap(slots[id]) -> float         # Steel that comes back when it is cleared
RefitRules.stands(sim, side, item) -> bool   # one is there and not destroyed (it can be switched off)
RefitRules.has_job(refit, slot) -> bool
RefitRules.site(sim) -> String               # where the engineers work now, or ""
RefitRules.refresh(sim)                      # after a test changed a slot by hand
SalvageRules.at_work(sim) -> Dictionary      # the wreck at sea that the ship empties now, or {}
CarrierRules.bay_size(sim, side) -> int      # in place of Rules.BAY: 8, and 4 more for each store
CarrierRules.gun_rate(c) -> float            # loading speed of the deck gun, 0 = it cannot fire
CrewRules.ward(sim) -> String                # where hurt people lie: "sick_bay" or "cabins"
slots[id]: + stop "" | "power" | "fuel", manned, since      ShipRefit: + mend, bay, speed, taken
Ent: + power_max (in place of Rules.POWER), gun, ship, more_air      Person.task: + "build"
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

### Balance
`godot --headless --path . --script tests/balance.gd -- normal 1 16`: the computer plays both sides and builds with `ShipBrain`. `bare_normal`: it does not build. Results: 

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

Names of the places (one name everywhere): Left room, Right room, Back left bay, Back right bay, Front left bay, Front right bay, Engine bed, Front gun, Bow deck, Flight deck side, Bridge roof, Hull sides. Left and right as seen by somebody who looks to the front.
