class_name ShipRefit
extends RefCounted
## What stands in each place of the ship of the player, and the work that waits. The rules are in refit.gd.

## id of a place (RefitRules.SLOTS) -> {state, item, hp, on, find}
## state: empty | junk (rests: clear them first) | locked (the door is stuck: open it first) | build (under construction)
##   | ok (it works, hp 1 to 100) | wreck (destroyed: repair the same thing, or clear it)
## item: key of RefitRules.ITEMS or "". on: false = switched off, it takes no power and no people.
var slots := {}
var queue: Array[Dictionary] = [] ## the first one is in work: {slot, do: build repair clear open, item, done: 0 to 1, time: seconds for 2 engineers, steel, parts: what was paid}
var steel := 0.0 ## goods for the ship only: from wrecks at sea, from islands, and from rests on board
var found := 0 ## wrecks that were emptied
