class_name ShipRefit
extends RefCounted
## What stands in each place of the ship of the player, and the work that waits. The rules are in refit.gd.

## id of a place (RefitRules.SLOTS) -> {state, item, hp, on, find, stop, manned, since, mark}
## state: empty | junk (rests: clear them first) | locked (the door is stuck: open it first) | build (under construction)
##   | ok (it works, hp 1 to 100) | wreck (destroyed: repair the same thing, or clear it)
## item: key of RefitRules.ITEMS or "". on: false = switched off, it takes no power and no people.
## find: in the rests behind a door: "" or a key of RefitRules.FINDS. The goods come when the rests are cleared.
## stop: why a thing that is on does nothing now: "" | "power" | "fuel". manned: false = people are missing, it works at half.
## mark: the upgrade, "" or a key of RefitRules.MARKS. It is lost with the thing.
## since: time when it was switched on. When there is too little power, the newest thing stops first.
var slots := {}
var queue: Array[Dictionary] = [] ## the first one is in work: {slot, do: build swap repair clear open mark, item (mark: the upgrade, swap: the new thing), done: 0 to 1, time: seconds for 2 engineers, steel: what was paid}
var found := 0 ## wrecks that were emptied
var mend := "" ## the damaged place that the engineers repair now, without an order and without a price
var bay := 12 ## how many units travel inside the ship now
var speed := 0.0 ## how fast the first job goes now: 1 = the time of the job. See RefitRules.left()
var taken := {} ## id of an island -> true: it gave its steel already
var role := "" ## what the ship is now: "" or a key of RefitRules.ROLES. For the event; ask RefitRules.role()
var part := 0.0 ## 0.5 = half the ability of the role, 1 = all. Ask RefitRules.role_part()
var plan := "" ## only for ShipBrain: gun, plane, yard, none, or gun0 = without upgrades. "" = by the seed of the war
