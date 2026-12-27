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
var rud := 0.0 ## rudder of the carrier now, -1 to 1. A tank or boat by hand: how fast it turns, radians each second

# orders
var order := {"t": "idle"} ## t: idle move go hold attack board patrol guard drop fetch. With x, z or target (an id)
var next: Array = [] ## orders after this one
var path := PackedVector2Array() ## the corners of the way that is left
var home := Vector2.ZERO
var aim := 0 ## id of the target of the gun
var loop: Array = [] ## the places of a patrol route: orders of the type move. Empty = no patrol
var waits := false ## stays here until Sim.go_signal()
var led := false ## the AI leader commands it
var guard := false ## enemy unit that always stays at its place
var aboard := false ## inside the carrier: in bay or in out. Then next holds the orders for later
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
var flies := false ## it is an aircraft
var plane := false ## it is an aircraft that needs the runway
var ride := 0 ## it moves with the ship but does not stand on it. Aircraft: 1 = goes straight up or down. Tanks and boats: 1 to 4 = leave by this door, -1 to -4 = come in
var lx := 0.0 ## place on the deck: along the ship and across it, in metres. la: heading against the ship
var lz := 0.0
var la := 0.0
var plx := 0.0 ## the same, one step ago
var plz := 0.0
var pla := 0.0
var long_air := false ## it has the large fuel tanks
var more_air := false ## it was filled from the fuel tanks of the ship (RefitRules)
var most_air := false ## the same, from plane tanks
var low := 0.0 ## lifter: seconds that it already hovers over the place for the tank
var miss := 0.0 ## the landing failed, and it flies around until this time
var climb := 0.0 ## metres each second up, or down

# barge
var load := 0.0
var cargo := ""
var folk := 0.0 ## people from the houses of its island

# tank with robots
var bots := 0.0

# soldiers on foot: InfantryRules
var dug := false ## they kneel or lie in cover
var still := 0.0 ## seconds since they stopped
var beach = null ## null, or [x, z, a]: where their rubber boat lies
var ashore := false
var den := Vector2.INF ## the place in cover that they run to
var den_t := 0.0 ## time for the next look for cover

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
var hands := {} ## how well the crew does each work: repair, guns, deck. 1 = normal, no entry = normal
var power_max := Rules.POWER ## units of power for the four systems. More with a generator, less when equipment takes some
var gun := "" ## the deck gun: a key of Rules.SHIP_GUNS
var ship := {} ## what the equipment of the ship does: engine, radar, repair, guns, gun, flak, planes, build. 1 = normal, no entry = normal. RefitRules writes it
var rally = null ## null, or a Vector2: new units go there
var eels := 0 ## torpedoes in the tubes of the carrier
var pings := 0 ## noisemakers
var eel_load := 0.0 ## seconds since the loading of the next torpedo began. 0 = nothing is loading
var eel_wait := 0.0 ## seconds until the next tube can fire
var gun_load := 0.0 ## seconds until the deck gun can fire at a far target again
var hold := false ## no take-offs
var doors: Array[float] = [0.0, 0.0, 0.0, 0.0] ## the side doors stay open until this time: left back, left front, right back, right front
var gate := -1 ## the door for the next unit that leaves
var busy := 0 ## id of the aircraft that uses the runway

# missile and torpedo
var target := 0 ## the thing that a missile follows
var goal = null ## null, or a Vector2: the place that a steered missile flies to
var life := 0.0 ## seconds of fuel that are left

# ---------- the rest is only for the rules ----------
enum {SHIP = 1, AIR = 2, MISSILE = 4, LAND = 8} ## what a weapon can hit

var cls := LAND
var spec: Spec ## the numbers of this unit with its kit
var base: Spec ## the numbers of its type without a kit

var repair := false ## the leader sent it away for repair
var stuck := 0.0
var best := INF ## smallest distance to the next corner of the way
var repath := 0.0 ## time for a new way to a moving target
var pace := 0.0 ## top speed in a formation, 0 = no limit
var mine := 0 ## id of the target of a squad gunboat
var from_id := 0 ## who hit it last
var nudge := Vector2.ZERO ## push from other units that Sim.frame() still has to do
# the last search for a target, so that far units do not search again in each step
var scan_t := -1.0
var scan_near := 0.0
var scan_version := -1
# hills between the gun and its target (Combat.sees, Combat.or_open)
var sight_id := 0 ## the target of the last look
var sight_t := -1.0 ## look again at this time
var sight_ok := true
var look_t := -1.0 ## when it may look for another target again
var blind_id := 0 ## gunboat: no water with a free line to this target, until blind_t
var blind_t := -1.0

var auto := false ## an attack plane that protects the ship alone
var by_hand := false ## the player started this take-off
var run := 0.0 ## speed on the runway
var spot_wait := -1 ## the place on the deck that a lifter flies to
var app_t := 0.0
var tried := false ## this landing already had its test for wind
var tries := 0 ## failed landings
var mark := 0 ## id of the thing that a guard plane attacks
var pass_t := 0.0 ## fly straight on until this time, after an attack run
var visit := "" ## the island that a patrol flies to

var task := "" ## barge: "" load home
var task_isle := ""
var wait := 0.0

var isle := "" ## robot: the island that it takes
var inside := false ## robot: in the command building

var out_t := 0.0
var out_side := 0
var out_fan := 0
var flare_t := 0.0
var close_t := 0.0
var ping_t := 0.0
var shoot_t := 0.0
var ground := -99.0 ## time when the carrier last touched the ground
var radio := {} ## when the deck crew said each line

var run_m := 0.0 ## torpedo: metres since the start
var tried_noise := 0
var seen_by_foe := false
var any := false ## a steered missile that also hits an enemy on its way


## It drives or walks on islands and takes them, and it crosses the water without the ways of ships.
func lands() -> bool:
	return type == "tank" or type == "soldiers"


func set_kit(new_kit: String) -> void:
	kit = new_kit
	refresh_spec()


func refresh_spec() -> void:
	base = Spec.of(type, "", false)
	spec = Spec.of(type, gun if type == "carrier" else kit, long_air, more_air, most_air)
	if Traits.reach(self) != 1.0:
		spec = Spec.high(type, Traits.reach(self))
	cls = base.cls
	flies = kind == "unit" and base.air > 0.0
	plane = flies and type != "lifter"


## The corners of a new way. An empty list stops the unit.
func set_path(corners: PackedVector2Array) -> void:
	path = corners
	best = INF


func set_goal_point(to_x: float, to_z: float) -> void:
	set_path(PackedVector2Array([Vector2(to_x, to_z)]))


func clear_path() -> void:
	if not path.is_empty():
		path = PackedVector2Array()
	best = INF


## Its place is lx, lz on the ship, and not a place in the world.
func on_ship() -> bool:
	return flies and deck or ride != 0


## No order, and this place is its post.
func stand_down() -> void:
	order = {"t": "idle"}
	home = Vector2(x, z)


func dist_to(e: Ent) -> float:
	var dx := x - e.x
	var dz := z - e.z
	return sqrt(dx * dx + dz * dz)


func dist_xz(to_x: float, to_z: float) -> float:
	var dx := x - to_x
	var dz := z - to_z
	return sqrt(dx * dx + dz * dz)


## Angle from this thing to e.
func bearing(e: Ent) -> float:
	return atan2(e.z - z, e.x - x)


## Remember where it is now. The world draws between this and the next place.
func snapshot() -> void:
	px = x
	pz = z
	pa = a
	pta = ta
	palt = alt
	if on_ship():
		plx = lx
		plz = lz
		pla = la
