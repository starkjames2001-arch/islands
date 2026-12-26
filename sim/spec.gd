class_name Spec
extends RefCounted
## The numbers of one type of unit or building, together with its weapon kit.
## Typed fields are much faster than the dictionaries in Rules, and the war reads them all the time.

const LONG_AIR := 1.4 ## the prize "Large fuel tanks"
const TANKS_AIR := 1.3 ## filled from the fuel tanks of the ship
const PLANE_TANKS_AIR := 1.6 ## with the upgrade "Plane tanks"

var name := ""
var low_name := "" ## for the middle of a sentence
var steel := 0.0
var men := 0.0 ## people in it
var fuel := 0.0
var time := 0.0
var hp := 0.0
var speed := 0.0
var water := 0.0
var range := 0.0
var dmg := 0.0
var reload := 1.0
var r := 0.0
var sight := 0.0
var air := 0.0 ## seconds of fuel. More than 0: an aircraft
var turn := 0.0
var ammo := 0.0
var vs := {} ## more or less damage against some targets
var hits := 0 ## what it can hit: bits of Ent.SHIP, AIR, MISSILE, LAND
var cls := Ent.LAND ## what it is itself
var big_shot := false
var far := 0.0 ## carrier: how far the deck gun reaches by hand, and at a target that a plane sees
var salvo := 0.0 ## carrier: damage of one shell at such a target

static var _known := {}


## kit of a carrier: its deck gun, a key of Rules.SHIP_GUNS.
static func of(type: String, kit := "", long_air := false, more_air := false, most_air := false) -> Spec:
	var key := type + "|" + kit + ("|long" if long_air else "") + ("|more" if more_air else "") + ("|most" if most_air else "")
	var found: Spec = _known.get(key)
	if found == null:
		found = _make(type, kit, long_air, more_air, most_air)
		_known[key] = found
	return found


## The same building with a gun that reaches further.
static func high(type: String, k: float) -> Spec:
	var key := type + "|high"
	if not _known.has(key):
		var out := _make(type, "", false, false)
		out.range *= k
		_known[key] = out
	return _known[key]


static func _make(type: String, kit: String, long_air: bool, more_air: bool, most_air := false) -> Spec:
	var out := Spec.new()
	var building: bool = Rules.BUILDINGS.has(type)
	var numbers: Dictionary = (Rules.BUILDINGS[type] if building else Rules.UNITS[type]).duplicate()
	out.name = numbers.name
	out.low_name = out.name.to_lower()
	out.vs = Rules.VERSUS.get(type, {})
	var only := ""
	if Rules.KITS.has(type) and Rules.KITS[type].has(kit):
		var extra: Dictionary = Rules.KITS[type][kit]
		numbers.merge(extra, true)
		out.vs = extra.get("vs", out.vs)
		only = extra.get("only", "")
	if type == "carrier":
		numbers.merge(Rules.SHIP_GUNS[kit], true)
	for key: String in ["steel", "men", "fuel", "time", "hp", "speed", "water", "range", "dmg", "reload", "r", "sight", "air", "turn", "ammo", "far", "salvo"]:
		if numbers.has(key):
			out.set(key, numbers[key])
	if long_air:
		out.air *= LONG_AIR
	if more_air:
		out.air *= TANKS_AIR
	if most_air:
		out.air *= PLANE_TANKS_AIR
	out.cls = _class_of(type, out.air)
	out.big_shot = type in ["carrier", "tower"] or kit in ["missile", "torpedo", "bomb"]
	if type == "flak":
		out.hits = Ent.AIR | Ent.MISSILE
	elif type == "trench":
		out.hits = Ent.LAND
	elif kit == "robots" or kit == "none":
		out.hits = 0
	elif only == "ship":
		out.hits = Ent.SHIP
	elif only == "ground":
		out.hits = Ent.SHIP | Ent.LAND
	else:
		out.hits = Ent.SHIP | Ent.AIR | Ent.MISSILE | Ent.LAND
	return out


static func _class_of(type: String, air_time: float) -> int:
	if type == "missile":
		return Ent.MISSILE
	if type in ["carrier", "gunboat", "barge"]:
		return Ent.SHIP
	return Ent.AIR if air_time > 0.0 else Ent.LAND
