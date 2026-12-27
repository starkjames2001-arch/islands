class_name Side
extends RefCounted
## One of the two sides of the war: its goods, its carrier, and what it has reached.

var steel := 0.0 ## for units, buildings and the ship
var men := 0.0 ## Manpower: people who wait on board for a unit or for work on the ship
var fuel := 0.0
var carrier: Ent
var lost := 0 ## units
var built := 0
var kit := {"soldiers": "rifles", "tank": "cannon", "gunboat": "cannon", "striker": "rocket", "scout": "camera"} ## weapons for new units
var crew: ShipCrew ## the people on the ship. null for the enemy
var refit: ShipRefit ## what is built on the ship. null for the enemy: a normal ship
var trade_t := 0.0 ## seconds until the port can trade again
var prizes := {} ## key of the prize -> true. See Rules.PRIZES


func has_prize(key: String) -> bool:
	return prizes.has(key)
