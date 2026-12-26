class_name ShipCrew
extends RefCounted
## All people of the ship of the player, the fires, and the orders of the player for them. The rules are in crew.gd.

var people: Array[Person] = [] ## 24, or 28 with bunks. A dead person stays in the list until a new one takes the place
var lost: Array = [] ## the dead who have a successor: {name, job, t}
var fires := {} ## place -> {key: the system, heat: 0 to 1, since}
var alarm := false ## a battle: nobody rests

# the orders of the player
var fix_first := "" ## "" = the crew decides, or a key of Rules.SYSTEMS
var fire_rule := "free" ## free, target (only at my target), hold
var ready_first := "" ## "" = all the same, or a type of aircraft

var target := 0 ## the last enemy that the player attacked with the ship: "my target"
var fixing := "" ## the system that the engineers repair now
var late := 0.0 ## seconds of work that they still have to catch up after the way
var posts := {} ## job -> places of the equipment that needs these people: [[place, task in a battle]]
var tired := false ## more people than beds: all work slower
var calls := {} ## id of a unit that waits for its people -> since when
var meals: Array = [] ## times until which hired people take a place in the unit limit
var names := 0 ## how many names are used
var hull := 0.0 ## health of the ship at the end of the last step
