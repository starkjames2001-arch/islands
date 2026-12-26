class_name Squad
extends RefCounted
## A group of 2 or more tanks and gunboats with one order. Squads moves it.

var name := ""
var units: Array[Ent] = []
var kind := "defend" ## the order: attack, defend or back
var place := Vector2.ZERO ## defend: here
var island := "" ## attack or defend: this island
var target := 0 ## attack: this enemy
var target_name := ""
var after_losses := false ## it moves back because it lost too much
var phase := "go" ## go, fight, hold or back
var now := "Ready" ## what it does, in words for the player

var start := Vector2.ZERO ## where the attack began
var full := 0.0 ## its strength when it got the order
var count := 0
var said := {} ## what it said on the radio since the last order
var resting := {} ## ids of damaged units that stay behind the others
var slots := {} ## id of the unit -> its place: x, z, until, e, of, cover, far
var last := Vector2.ZERO

var moving := false ## it has a way
var route := PackedVector2Array()
var route_end := Vector2.ZERO
var route_t := 0.0 ## time for a new way
var at := Vector2.ZERO ## the middle of the formation
var dir := 0.0

var goal := 0 ## the target of all guns
var turn := false ## which half may move now
var turn_t := 0.0
var join_t := 0.0 ## until this time the first ones wait for the others
var quiet_t := 0.0


func forget_route() -> void:
	moving = false
	route = PackedVector2Array()
