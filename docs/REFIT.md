# Shipbuilding

The player starts with a wreck and builds their own ship during the war. The places are fixed; what stands in them is the choice of the player.
There is never room for everything, and everything has a cost.

**Story:** the navy is gone. An old cargo ship, a crew of 24, and a new captain. One long war, a little in the future.

## Rules (`sim/refit.gd`, `sim/ship_refit.gd`)
- 12 places (`SLOTS`), each of one kind: room, bay (main deck), engine, gun, mount, hull. 18 things to build (`ITEMS`).
- States of a place: `empty`, `junk` (rests), `locked`, `build`, `ok`, `wreck`. See `ShipRefit`.
- Orders: `RefitRules.can / order / cancel / hurry / switch`. Questions: `has`, `works`, `stats` (also "as if this stood there"), `price`.
- **Steel** is only for the ship. It comes from rests on board, from each island that is taken, from islands with Parts, and from wrecks at sea (sail near one).
- **Engineers build it.** The first job in the queue is in work. They walk to the place (`SLOTS.place`), carry steel and weld. Fires and heavy damage come first.
- **Weight:** more than the engine can push (`LIFT`) makes the ship slower. **Power:** equipment takes units from the 8 of the ship; a generator gives more. When there is too little, the last thing that was switched on stops. **People:** a thing without its people works at half. **Fuel:** engines, generator and smelter burn it.
- **Damage:** a hit on a system also hits the things with this `part`. At 0 health a thing is a `wreck`. Repair it for half the price, or clear it and build something else. A magazine explodes, fuel tanks burn.
- The enemy has no refit (`null`) and works at the normal rates.

## On the ship (`ship/slots.gd`)
`ShipSlots.AT`: the box of each place, and where the player stands to choose. At each place there is a sign with its name. E opens the choice for this place.
Each state looks different: empty (marks on the floor, "FREE"), rests, a stuck door, a building site (scaffold, plates, sparks, grows with `done`), the finished thing, a burnt wreck.
The ways of the crew are the same in all states. Everything of a place stays in its box.

## Screen
Station 8, "Ship": the ship from the side with its 12 places, the choice with prices and effects before you pay, the queue, and the totals of weight, power, people and Fuel.
