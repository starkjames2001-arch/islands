class_name ShipRefit
extends RefCounted
## What stands in each place of the ship of the player, and the work that waits. The rules are in refit.gd.

## id of a place (RefitRules.SLOTS) -> {state, item, hp, on, find, stop, manned, since}
## state: empty | junk (rests: clear them first) | locked (the door is stuck: open it first) | build (under construction)
##   | ok (it works, hp 1 to 100) | wreck (destroyed: repair the same thing, or clear it)
## item: key of RefitRules.ITEMS or "". on: false = switched off, it takes no power and no people.
## find: in the rests behind a door: "" or a key of RefitRules.FINDS. The goods come when the rests are cleared.
## stop: why a thing that is on does nothing now: "" | "power" | "fuel". manned: false = people are missing, it works at half.
## since: time when it was switched on. When there is too little power, the newest thing stops first.
var slots := {}
var queue: Array[Dictionary] = [] ## the first one is in work: {slot, do: build repair clear open, item, done: 0 to 1, time: seconds for 2 engineers, steel, parts: what was paid}
var steel := 0.0 ## goods for the ship only: from wrecks at sea, from islands, and from rests on board
var found := 0 ## wrecks that were emptied
var mend := "" ## the damaged place that the engineers repair now, without an order and without a price
var bay := 12 ## how many units travel inside the ship now
var speed := 0.0 ## how fast the first job goes now: 1 = the time of the job. See RefitRules.left()
var taken := {} ## id of an island -> true: it gave its steel already
