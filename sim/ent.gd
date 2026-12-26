class_name Ent
extends RefCounted
## One thing in the war: a unit, a building or a missile. The sim writes it. World and UI only read it.

# who and where
var id := 0
var kind := "unit" ## unit, building, missile, torp
var type := "tank" ## a key of Rules.UNITS or Rules.BUILDINGS
var kit := "" ## a key of Rules.KITS[type], or ""
var side := 0 ## 0 = player, 1 = enemy, 2 = nobody
var x := 0.0
var z := 0.0
var a := 0.0 ## heading
var ta := 0.0 ## heading of the gun turret, in world angles
var alt := 0.0 ## height of an aircraft above the sea, in metres. 0 for others
# the values one step ago, to draw smooth movement between two steps
var px := 0.0
var pz := 0.0
var pa := 0.0
var pta := 0.0
var palt := 0.0
var live := false ## true: Sim.frame() moves this each picture. Then draw x, z, a, ta, alt directly

# condition
var hp := 1.0
var hp_max := 1.0
var r := 1.0
var hurt := -99.0 ## time of the last damage
var cd := 0.0 ## seconds until the gun is ready
var sight := 0.0
var v := 0.0 ## speed now, always positive
var sp := 0.0 ## speed, negative = backwards
var rud := 0.0 ## rudder of the carrier now, -1 to 1

# orders
var order := {"t": "idle"} ## t: idle move go hold attack board patrol guard drop fetch. With x, z or target (an id)
var next: Array = [] ## orders after this one
var path := PackedVector2Array() ## the corners of the way that is left
var home := Vector2.ZERO
var aim := 0 ## id of the target of the gun
var hand = null ## null, or a Dictionary while the player controls it. See docs/ARCHITECTURE.md
var helm = null ## carrier only: null, or {gas: -0.3 to 1, rudder: -1 to 1}
var squad := "" ## name of the squad, or ""

# aircraft
var deck := false ## on the deck of its carrier
var below := false ## in the hangar under the deck
var ph := "" ## on the deck: "" taxi turn run stop park
var back := false ## flies home
var app := 0 ## 1 and 2: landing approach
var lock := false ## automatic take-off or landing, the player has no control
var air := 0.0 ## seconds of fuel
var ammo := 0.0
var spot := -1
var slung: Ent = null ## the tank under a lifter

# barge
var load := 0.0
var cargo := ""

# tank with robots
var bots := 0.0

# building
var prog := 1.0 ## 0 to 1 while it is built
var known := false ## the player has seen it
var island := "" ## id of the island
var pad := -1

# carrier and factory
var queue: Array = [] ## {type, left, kit}
var bay: Array[Ent] = [] ## units inside the carrier
var out: Array[Ent] = [] ## units that leave now
var missiles := 0
var flares := 0
var tube := 0.0 ## seconds until the missile launcher is ready
var sys := {} ## engine, radar, guns, repair: {hp, power, out}
