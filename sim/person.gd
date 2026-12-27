class_name Person
extends RefCounted
## One of the people on the ship of the player. CrewRules writes it. World and UI only read it.

var id := 0
var name := ""
var job := "" ## a key of CrewRules.JOBS
var hp := 100.0 ## 0 = dead, for good
var skill := 1.0 ## 0 to 3. 1 = normal, new people start at 0, from 2.5 on an expert

# where: while `to` is "", the person stands at `place`. Else the person is on the way, walk 0 to 1
var place := "cabins" ## a key of CrewRules.PLACES
var to := ""
var walk := 0.0
var goal := "cabins" ## the place where the task is. A person who already walks to another place goes there after it
var run := false

# what
var task := "rest" ## watch repair build fire shoot fuel arm ready drill guard rest safe heal carried unit swim learn saved dead
var thing := "" ## for watch, repair and fire: the system, a key of Rules.SYSTEMS. For build: the place, a key of RefitRules.SLOTS
var target := 0 ## for fuel and arm: the id of the aircraft. For build: 1 = gets steel from the dock
var since := 0.0 ## time of the war when this task began
var unit := 0 ## id of the unit that this pilot or soldier belongs to. See CrewRules.assign()
var back := 0.0 ## saved from a lost unit: time when this person is on the ship again. 0 = not lost, INF = still in the water. See SwimRules
var saved := 0.0 ## time of the last rescue, 0 = never
var saved_by := "" ## the type of the unit that did it

var learns := 0.0 ## time when this person can do the new job. 0 = learns nothing
var relief := 0.0 ## a dead person: time when the hired person takes this place. 0 = nobody comes


## Stands at its place and does its task. False on the way.
func there() -> bool:
	return to == "" and place == goal


func alive() -> bool:
	return hp > 0.0
