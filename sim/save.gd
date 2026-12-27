class_name Save
extends RefCounted
## Packs a whole war into a small Dictionary that is safe for JSON, and brings it back.
## It walks through all variables of all objects, so new fields need no work here.
## Only values that differ from a new object are stored, so an old save still opens after new fields were added.

const FORMAT := 1
const LEVELS: Array[String] = ["easy", "normal", "hard"]
## Things that the war makes again alone.
const NOT_SAVED := {
	"nav": true, "nav_big": true, "numbers": true, "events": true,
	"spec": true, "base": true, "cls": true, "flies": true, "plane": true,
	"_seen": true, "_foe_buildings": true, "_own_buildings": true, "_buildings_version": true,
	"_by_name": true, "_weather": true, "_weather_t": true, "_sim": true,
}

static var _fields := {} ## name of a class -> names of its variables


## {format, level, t, size, check, war}. level and t (seconds) are for the menu.
static func pack(sim: Sim) -> Dictionary:
	var writer := Writer.new()
	writer.number_of(sim)
	var i := 0
	while i < writer.objects.size():
		writer.write(writer.objects[i])
		i += 1
	var bytes := var_to_bytes(writer.rows)
	var war := Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_DEFLATE))
	return {"format": FORMAT, "level": sim.level, "t": sim.t, "size": bytes.size(), "check": war.md5_text(), "war": war}


## Returns null when the save is damaged or from another version.
static func unpack(d: Dictionary) -> Sim:
	if int(d.get("format", 0)) != FORMAT or not d.get("war") is String or d.war.md5_text() != d.get("check"):
		return null
	var size := int(d.get("size", 0))
	if size <= 0 or size > 50000000:
		return null
	var bytes := Marshalls.base64_to_raw(d.war).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if bytes.size() != size:
		return null
	var rows = bytes_to_var(bytes) # this never makes objects or runs code
	if not rows is Array or rows.is_empty() or rows[0][0] != "Sim":
		return null
	var sim := Sim.new("")
	var objects: Array[Object] = []
	for row: Array in rows:
		var o := _make(row[0], sim)
		if o == null:
			return null
		objects.append(o)
	for i in rows.size():
		_fill(objects[i], rows[i][1], objects)
	if not sim.level in LEVELS or sim.sides.size() != 2:
		return null
	_from_parts(sim, objects, rows)
	_wake(sim)
	return sim


## A war from before 0.5: Parts and Steel are one good now, Manpower takes the place of Food, and each island has its own supply boat.
static func _from_parts(sim: Sim, objects: Array[Object], rows: Array) -> void:
	for i in rows.size():
		if rows[i][0] == "Side":
			objects[i].steel += rows[i][1].get("parts", 0.0)
		elif rows[i][0] == "ShipRefit":
			sim.sides[0].steel += rows[i][1].get("steel", 0.0)
	var old := false
	for one in sim.islands:
		if one.res in ["parts", "food"]:
			one.res = "steel" if one.res == "parts" else "men"
			old = true
	if not old:
		return
	for side in sim.sides:
		side.men = 20.0
	for u: Ent in sim.units.duplicate():
		if u.type == "barge" and (u.task_isle == "" or sim.island(u.task_isle).boat != u.id):
			sim.sides[u.side].steel += u.load
			sim.leave(u)
	for side in sim.sides:
		for list: Array in [side.carrier.bay, side.carrier.out]:
			for u: Ent in list.duplicate():
				if u.type == "barge":
					list.erase(u)
	var makers: Array[Ent] = sim.buildings.duplicate()
	makers.append_array([sim.sides[0].carrier, sim.sides[1].carrier])
	for m in makers:
		m.queue = m.queue.filter(func(q: Dictionary) -> bool: return q.type != "barge")


static func _make(type: String, sim: Sim) -> Object:
	match type:
		"Sim":
			return sim
		"Side":
			return Side.new()
		"ShipRefit":
			return ShipRefit.new()
		"ShipCrew":
			return ShipCrew.new()
		"Person":
			return Person.new()
		"Island":
			return Island.new()
		"Ent":
			return Ent.new()
		"Squad":
			return Squad.new()
		"Squads":
			return Squads.new(sim)
		"Leader":
			return Leader.new(sim, 0)
		"Brain":
			return Brain.new(sim, null, {})
	return null


static func _fill(o: Object, values: Dictionary, objects: Array[Object]) -> void:
	var known := _names(o)
	for name: String in values:
		if not known.has(name): # an old field that is gone
			continue
		var value = _read(values[name], objects)
		var now = o.get(name)
		if now is Array and value is Array:
			now.assign(value) # keeps the type of the list
		else:
			o.set(name, value)


static func _read(value, objects: Array[Object]):
	if value is StringName: # "#12" = the object number 12
		return objects[int(value.substr(1))]
	if value is Array:
		return value.map(func(item): return _read(item, objects))
	if value is Dictionary:
		var out := {}
		for key in value:
			out[key] = _read(value[key], objects)
		return out
	return value


## Makes everything that is not stored. Nobody drives a unit after loading, but the helm stays as it was.
static func _wake(sim: Sim) -> void:
	sim.numbers = Rules.LEVELS[sim.level]
	sim.make_nav()
	for side in sim.sides:
		side.kit.merge(Side.new().kit) # a new type of unit
	for one in sim.islands: # the ground can be newer than the save
		Setup.shape(one)
		for b in one.buildings:
			if b.pad >= 0:
				b.x = one.pads[b.pad].x
				b.z = one.pads[b.pad].z
				b.a = SiteRules.facing(one, b.x, b.z)
			Traits.fit(b)
		SiteRules.count_pads(one)
	if sim.nature.is_empty(): # a war from before things happened on the islands
		Nature.start(sim)
	var all: Array[Ent] = sim.units + sim.buildings + sim.missiles
	for side in sim.sides:
		all.append_array(side.carrier.bay)
		all.append_array(side.carrier.out)
	for u: Ent in all.duplicate():
		if u.slung != null:
			all.append(u.slung)
	for u in all:
		u.refresh_spec()
		if u.type != "carrier" and u.hand != null:
			HandRules.free_unit(sim, u)
		elif u.hand != null:
			u.hand = null
	if sim.sides[0].crew == null: # a war from before there were people on the ship
		CrewRules.start(sim)
	if sim.sides[0].refit == null: # a war from before there was shipbuilding
		RefitRules.start(sim, true)
	_new_posts(sim)
	if not sim.has_jobs: # a war from before the islands had jobs
		IsleRoles.start(sim)
	if sim.wrecks.is_empty():
		SalvageRules.start(sim)


## A war from before there were upgrades, half roles and posts.
static func _new_posts(sim: Sim) -> void:
	for one: Dictionary in sim.sides[0].refit.slots.values():
		one.get_or_add("mark", "")
	if sim.sides[0].refit.role != "" and sim.sides[0].refit.part == 0.0: # there were only full roles
		sim.sides[0].refit.part = 1.0
	var crew := sim.sides[0].crew
	if crew.experts:
		return
	crew.experts = true
	crew.posts = {}
	for job: String in ["engineer", "gunner", "deck"]:
		var best: Person = null
		for p in crew.people:
			if p.job == job and p.alive() and (best == null or p.skill > best.skill):
				best = p
		if best != null:
			best.skill = maxf(best.skill, CrewRules.EXPERT)
	RefitRules.refresh(sim)


static func _class_name(o: Object) -> String:
	return (o.get_script() as Script).get_global_name()


static func _names(o: Object) -> Dictionary:
	var type := _class_name(o)
	if not _fields.has(type):
		var names := {}
		for row in o.get_property_list():
			if row.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not NOT_SAVED.has(row.name):
				names[row.name] = true
		_fields[type] = names
	return _fields[type]


## Gives each object a number, and writes one row for each object: [class, {name: value}].
class Writer:
	var objects: Array[Object] = []
	var rows: Array = []
	var _numbers := {}
	var _new := {} # a fresh object of each class, to see what changed

	func number_of(o: Object) -> StringName:
		if not _numbers.has(o):
			_numbers[o] = objects.size()
			objects.append(o)
		return StringName("#%d" % _numbers[o])

	func write(o: Object) -> void:
		var type := Save._class_name(o)
		if not _new.has(type):
			_new[type] = Save._make(type, Sim.new("")) if type != "Sim" else Sim.new("")
		var fresh: Object = _new[type]
		var values := {}
		for name: String in Save._names(o):
			var value = o.get(name)
			if not is_same(value, null) and typeof(value) == typeof(fresh.get(name)) and value == fresh.get(name):
				continue
			if value == null and fresh.get(name) == null:
				continue
			values[name] = _plain(value)
		rows.append([type, values])

	func _plain(value):
		if value is Object:
			return number_of(value)
		if value is Array:
			var out := []
			for item in value:
				out.append(_plain(item))
			return out
		if value is Dictionary:
			var out := {}
			for key in value:
				out[key] = _plain(value[key])
			return out
		return value
