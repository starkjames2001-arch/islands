class_name RefitSign
extends Node3D
## The plate at a place of the ship: its name, what stands there, and a lamp: grey = free, orange = work, green = it works, red = destroyed.

const GREY := 0x8d9498
const COLOR := {"free": GREY, "work": 0xffa030, "good": 0x5fe07a, "bad": 0xff4030}
const FAR := 45.0 ## metres: further away nobody sees it
const TEXT_FAR := 16.0

static var _plates := {} ## high on chains or not -> mesh
static var _lamps := {} ## colour -> mesh

var slot := ""
var name_text := Label3D.new()
var state_text := Label3D.new()
var _lamp := MeshInstance3D.new()
var _shown := ""


## Where the sign of a place is, in the coordinates of the ship: in front of ShipSlots stand.
static func place(id: String) -> Transform3D:
	var at: Dictionary = ShipSlots.AT[id]
	var way: float = at.stand[2]
	var out := Vector3(cos(way), 0, sin(way))
	var floor_y: float = at.box[1]
	if ShipPlan.ROOMS.has(at.room):
		floor_y = ShipPlan.ROOMS[at.room].y
	var p := Vector3(at.stand[0], floor_y, at.stand[1])
	var m := Transform3D(Basis(Vector3(-out.z, 0, out.x), Vector3.UP, -out), p)
	if hangs(id): # over the heads, on chains
		return m.translated_local(Vector3(0, 2.62, -0.62 if at.room == "main_deck" else -0.9))
	if id == "roof_mount": # on the wall of the bridge, over the lockers
		return m.translated_local(Vector3(0.45, 2.42, -1.84))
	return m.translated_local(Vector3(0, 1.2, -0.86)) * Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3.ZERO)


static func hangs(id: String) -> bool:
	return RefitRules.SLOTS[id].kind in ["bay", "hull"]


func setup(id: String, layer := 3) -> RefitSign:
	slot = id
	transform = place(id)
	var kind := "chain" if hangs(id) else "wall" if id == "roof_mount" else "post"
	if not _plates.has(kind):
		_plates[kind] = _plate(kind).mesh()
	var plate := MeshInstance3D.new()
	plate.mesh = _plates[kind]
	for n: MeshInstance3D in [plate, _lamp]:
		n.material_override = Models.material()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = FAR
		n.layers = layer
		add_child(n)
	_lamp.position = Vector3(0.62, 0.13, 0.04)
	name_text.text = RefitRules.SLOTS[id].name.to_upper()
	name_text.position = Vector3(-0.72, 0.13, 0.045)
	state_text.position = Vector3(-0.72, -0.12, 0.045)
	for l: Label3D in [name_text, state_text]:
		l.font = load("res://assets/fonts/barlow-condensed-latin-600-normal.woff2")
		l.font_size = 72
		l.pixel_size = 0.0029 if l == name_text else 0.0024
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.outline_size = 0
		l.modulate = Color("1a1f23") if l == name_text else Color("f1ede0")
		l.shaded = false
		l.double_sided = false
		l.visibility_range_end = TEXT_FAR
		l.layers = layer
		add_child(l)
	return self


static func _plate(kind: String) -> Kit:
	var k := Kit.new()
	k.box(1.64, 0.62, 0.06, 0, -0.31, 0, 0x2b3236)
	k.box(1.56, 0.25, 0.02, 0, 0.015, 0.032, CargoShip.YELLOW)
	k.box(0.2, 0.2, 0.03, 0.62, 0.03, 0.035, CargoShip.BLACK)
	match kind:
		"chain":
			for q: float in [-0.7, 0.7]:
				k.beam(Vector3(q, 0.3, 0), Vector3(q, 1.95, 0), 0.035, CargoShip.BLACK)
		"post":
			for q: float in [-0.6, 0.6]:
				k.add(Kit.new().box(0.07, 1.25, 0.06, q, 0, -0.06, CargoShip.DARK), Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, -1.2, 0)))
	return k


func show_refit(r: ShipRefit) -> void:
	var one: Dictionary = r.slots[slot]
	var job := {}
	for q in r.queue:
		if q.slot == slot:
			job = q
	var text := "FREE"
	var c := "free"
	var item: String = RefitRules.ITEMS[one.item].name if one.item != "" else ""
	match one.state:
		"junk": text = "Full of scrap"
		"locked": text = "The door is stuck"
		"ok":
			text = item + ("" if one.on else ": off") + (", damaged" if one.hp < RefitModels.DAMAGED else "")
			c = "good" if one.on else "free"
		"wreck":
			text = item + ": destroyed"
			c = "bad"
		"build": text = item
	if job:
		c = "work"
		text = "%s  %d%%" % [{"build": item, "swap": RefitRules.ITEMS.get(job.item, {}).get("name", ""), "repair": "Repair: " + item, "clear": "Clear it", "open": "Open the door"}.get(job.do, item), int(job.done * 100.0)]
	if text + c == _shown:
		return
	_shown = text + c
	state_text.text = text
	if not _lamps.has(c):
		_lamps[c] = Kit.new().box(0.13, 0.13, 0.05, 0, -0.065, 0, COLOR[c], 0, 0, 0, 1.0 if c == "free" else 0.0).mesh()
	_lamp.mesh = _lamps[c]
