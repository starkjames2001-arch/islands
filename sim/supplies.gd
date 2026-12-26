class_name SupplyRules
extends RefCounted
## Where the goods come from and where they go. The amounts are for each minute of the war. For the Supplies list and the top line.

const ON_BOARD := {"parts": 18.0, "fuel": 4.8} ## the ship makes this alone
const PUMP := 16.8 ## one pump on an island
const FARM := 6 ## units that one Food island feeds
const BASE := 20 ## units that the ship feeds alone


## {"in": [{name, n, wait}], "out": [{name, n}], "net": all together, "sea": goods on barges}. n: each minute. wait: goods at the dock of the island.
static func flow(s: Object, good: String) -> Dictionary:
	var out := {"in": [], "out": [], "net": 0.0, "sea": 0.0}
	var r: ShipRefit = s.sides[0].get("refit") # the test war of the UI has none
	if ON_BOARD.has(good):
		out["in"].append({"name": "Made on board", "n": ON_BOARD[good], "wait": -1.0})
		for i: Object in s.islands:
			if i.owner == 0 and i.res == good:
				out["in"].append({"name": i.name, "n": PUMP if s.has_pump(i) else 0.0, "wait": i.stock, "isle": i.id})
		for u: Ent in s.units:
			if u.side == 0 and u.type == "barge" and u.cargo == good:
				out.sea += u.load
	elif good == "steel" and r != null:
		for i: Object in s.islands:
			if i.owner == 0 and i.res == "parts" and s.has_pump(i):
				out["in"].append({"name": i.name, "n": SalvageRules.PUMP, "wait": -1.0})
		for id: String in r.slots:
			var one: Dictionary = r.slots[id]
			if one.item == "smelter" and one.state == "ok" and one.on and one.stop == "":
				out["in"].append({"name": "Smelter", "n": RefitRules.SMELT * RefitRules.works(s, id), "wait": -1.0})
	if good == "fuel" and r != null:
		for id: String in r.slots:
			var one: Dictionary = r.slots[id]
			if one.state == "ok" and one.on and one.stop == "" and RefitRules.ITEMS[one.item].fuel > 0.0:
				out.out.append({"name": RefitRules.ITEMS[one.item].name, "n": RefitRules.ITEMS[one.item].fuel})
	for one: Dictionary in out["in"]:
		out.net += one.n
	for one: Dictionary in out.out:
		out.net -= one.n
	return out


## Barges of the player that still swim
static func barges(s: Object) -> int:
	var n := 0
	for u: Ent in s.units:
		n += int(u.side == 0 and u.type == "barge")
	return n
