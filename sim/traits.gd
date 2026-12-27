class_name Traits
extends RefCounted
## The one special rule of each island. It is the same for both sides. The things that happen from time to time are in Nature.

## name and text are for the player.
const OF := {
	"cinder": {"name": "Volcano", "text": "It erupts from time to time, and lava falls on the island."},
	"saltmarsh": {"name": "Marsh", "text": "Tanks are slow in shallow water, and very slow at high tide."},
	"foundry": {"name": "Old steelworks", "text": "A factory here builds units 50% faster."},
	"harrow": {"name": "Sharp ridge", "text": "Rocks can fall on tanks below the ridge."},
	"tern": {"name": "High cliffs", "text": "Buildings here see 60% further."},
	"maren": {"name": "Safe bay", "text": "Units of the owner repair 3 times as fast here."},
	"anvil": {"name": "High ground", "text": "Gun towers here reach 15% further."},
	"skerry": {"name": "Hidden rocks", "text": "Units and buildings here are only seen from near."},
	"lantern": {"name": "Lighthouse", "text": "The owner sees all ships within 330 m, and its radio hears what the enemy plans."},
	"blacktor": {"name": "Oil smoke", "text": "Smoke hides planes: they take 40% less damage over the island."},
	"redoubt": {"name": "Fortress", "text": "Buildings here are 30% stronger."},
	"kettle": {"name": "Crater wall", "text": "The wall protects buildings: ships do 25% less damage to them."},
}
const FACTORY := 1.5
const EYES := 1.6
const REPAIR := 3.0
const REACH := 1.15
const HIDDEN := 0.6 ## part of the normal distance from which others see a thing on Skerry
const LIGHT := 330.0
const SMOKE := 0.6
const STRONG := 1.3
const WALL := 0.75


static func of(id: String) -> Dictionary:
	return OF.get(id, {"name": "", "text": ""})


static func build_speed(maker: Ent) -> float:
	return FACTORY if maker.kind == "building" and maker.island == "foundry" else 1.0


## The strength of a new building of this type.
static func strength(id: String, hp: float) -> float:
	return hp * STRONG if id == "redoubt" else hp


static func sight(id: String, far: float) -> float:
	return far * EYES if id == "tern" else far


## The gun of this building reaches this many times as far as normal.
static func reach(b: Ent) -> float:
	return REACH if b.kind == "building" and b.type == "tower" and b.island == "anvil" else 1.0


static func repair_speed(id: String) -> float:
	return REPAIR if id == "maren" else 1.0


## 1 = normal. Less: others see it only from this part of the normal distance.
static func hidden(s: Sim, e: Ent) -> float:
	if e.cls != Ent.LAND:
		return 1.0
	if on(s, e, "skerry"):
		return HIDDEN
	return Nature.hidden(s, e)


## Does the lighthouse show this ship to the side?
static func lit(s: Sim, side: int, e: Ent) -> bool:
	if e.cls != Ent.SHIP:
		return false
	var at := s.island("lantern")
	return at != null and at.owner == side and at.dist_to(e) < LIGHT


## What is left of the damage of a hit.
static func damage(s: Sim, e: Ent, from: Ent, dmg: float) -> float:
	if e.kind == "building":
		return dmg * WALL if e.island == "kettle" and from != null and from.cls == Ent.SHIP else dmg
	if e.flies and not e.deck and on(s, e, "blacktor"):
		return dmg * SMOKE
	return dmg


## How fast a tank drives on this island, 0.4 to 1.
static func going(s: Sim, at: Island, u: Ent, a: float) -> float:
	var k := IslandHeight.of(at).going(u.x, u.z, a)
	if u.type == "soldiers": # people climb where a tank is slow
		k = maxf(k, 0.8)
	k *= SiteRules.crossing(at, u.side, u.x, u.z)
	return minf(k, Nature.TIDE) if Nature.runs(s, "tide") and at.id == s.nature.island else k


static func on(s: Sim, e: Ent, id: String) -> bool:
	if e.kind == "building":
		return e.island == id
	var at := s.island(id)
	if at == null:
		return false
	var dx := e.x - at.x
	var dz := e.z - at.z
	return dx * dx + dz * dz < at.reach * at.reach and at.depth(e.x, e.z) > 0.0


## A building of a war that was saved before the islands had rules.
static func fit(b: Ent) -> void:
	var d := Spec.of(b.type)
	b.sight = sight(b.island, SiteRules.SIGHT.get(b.type, 125.0))
	if b.hp_max == d.hp and strength(b.island, d.hp) != d.hp:
		b.hp *= STRONG
		b.hp_max *= STRONG
