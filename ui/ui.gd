class_name Ui
extends CanvasLayer
## Everything that is flat on the screen. Game sets `mode`, calls sync() each picture and event() for each event of the Sim.
## Orders go to the Sim from here. The reason that the Sim returns becomes a toast.

signal station(id: String) ## a click on the station strip: bridge helm map hangar weapons vehicles engine crew ship
signal start(level: String)
signal resume_game
signal continue_saved
signal quit_game
signal main_menu
signal speed(v: int)
signal drive(ent: Ent)
signal look_at(x: float, z: float)
signal map_pan(delta_px: Vector2) ## the camera moves by this many pixels over the ground
signal map_zoom(factor: float, at: Vector2) ## more than 1 = nearer. The point of the ground at `at` stays there
signal ride(stop: int) ## take the lift to this stop of ShipLift
signal pointer(free: bool) ## a panel over the 3D view needs the pointer, or needs it no more
signal setting(key: String, value: Variant)
signal sound(name: String) ## click order no ready good alarm

const T := preload("res://ui/theme.gd")
const POINTER := ["title", "map", "hangar", "engine", "crew", "ship", "pause", "end"]
const HUD := ["bridge", "helm", "weapons", "vehicles"]
const SHELL := ["title", "pause", "end"]
const STATIONS := [["helm", "Helm", "Helm"], ["map", "Map", "Map"], ["hangar", "Hangar", "Hangar"], ["weapons", "Weapons", "Weapons"], ["vehicles", "Vehicles", "Vehicles"], ["engine", "Power", "Power"], ["crew", "Crew", "Crew"], ["ship", "Ship", "Ship"]]
const SAME := 10.0 ## seconds in which the same message is not shown again

var sim: Object
var view := {}
var mode := "title": set = _set_mode
var can_continue := false: set = _set_can_continue
var settings: UiSettings
var goals: UiGoals

var sel := {} ## id -> true. The selected units
var isle := "" ## id of the island with the open card
var armed := "" ## "missile": the next click on the map picks its target
var placer := UiPlacer.new() ## the building that the player puts on an island now
var used := {} ## what the player did, for the goals: helm, map, hangar, engine, order, drive, job
var mine: Array[Ent] = [] ## all units of the player, also those on board. Fresh five times a second
var aboard := {} ## ids of the units that are inside or on the deck
var alpha := 1.0 ## 0 to 1 between the last two steps of the Sim
var time := 0.0
var keys_on := false ## the card with the keys of the station is open

var root: Control
var map: UiMap
var hud: UiHud
var top: UiTop
var strip: UiStrip
var tray: UiTray
var side: UiSide
var hangar: UiHangar
var engine: UiEngine
var crew: UiCrew
var ship: UiShip
var toasts: UiToasts
var menu: UiMenu
var keycard: UiKeyCard
var talk: UiTalk
var build: UiBuild
var lift: UiLift
var supplies: UiSupplies
var swim: UiSwimmers ## people who wait for a boat
var opening: UiOpening ## the card at the start of a new war

var _tick := 0.0
var _t := -1.0
var _since := 0.0


func _init() -> void:
	layer = 10
	settings = UiSettings.new()
	goals = UiGoals.new()


func _ready() -> void:
	settings.load_file()
	settings.changed.connect(_on_setting)
	T.k = settings.get_value("text") / 100.0
	_build()


## Game calls this once after it connected `setting`: it gets each stored value.
func send_settings() -> void:
	for key in settings.values:
		setting.emit(key, settings.values[key])


func setup(new_sim: Object) -> void:
	sim = new_sim
	sel.clear()
	mine.clear()
	aboard.clear()
	used = {}
	isle = ""
	armed = ""
	placer.ui = self
	placer.stop()
	_t = -1.0
	goals.reset()
	_idle_at = -9.0
	if opening:
		opening.close()
	if root:
		toasts.reset()
		crew.forget()
		top.reset()
		_layout()
		refresh()


func _build() -> void:
	if root:
		remove_child(root)
		root.queue_free()
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = T.make()
	add_child(root)
	map = UiMap.new()
	hud = UiHud.new()
	tray = UiTray.new()
	side = UiSide.new()
	hangar = UiHangar.new()
	engine = UiEngine.new()
	crew = UiCrew.new()
	ship = UiShip.new()
	var old := toasts
	toasts = UiToasts.new()
	if old:
		toasts.log = old.log
	strip = UiStrip.new()
	top = UiTop.new()
	menu = UiMenu.new()
	keycard = UiKeyCard.new()
	talk = UiTalk.new()
	build = UiBuild.new()
	lift = UiLift.new()
	swim = UiSwimmers.new()
	var open := supplies != null and supplies.open
	supplies = UiSupplies.new()
	supplies.open = open
	open = opening != null and opening.open
	opening = UiOpening.new()
	opening.open = open
	opening.opened.connect(func(on: bool) -> void: pointer.emit(on))
	build.opened.connect(func(on: bool) -> void: pointer.emit(on))
	lift.opened.connect(func(on: bool) -> void: pointer.emit(on))
	lift.go.connect(func(stop: int) -> void: ride.emit(stop))
	for c in [map, hud, swim, talk, engine, crew, ship, strip, build, lift, hangar, tray, side, toasts, keycard, supplies, top, opening, menu]:
		c.ui = self
		root.add_child(c)
	root.resized.connect(_layout)
	_set_mode(mode)


func _on_setting(key: String, value: Variant) -> void:
	if key == "text":
		T.k = value / 100.0
		var page := menu.page
		_build()
		menu.open(page)
	setting.emit(key, value)


## The player gave an action another key: all words with keys are made again.
func keys_changed() -> void:
	settings.save()
	var page := menu.page
	_build()
	menu.open(page)


func show_keys(on: bool) -> void:
	keys_on = on
	sound.emit("click")
	strip.look()
	keycard.refresh()


## Which page of Keys.PAGES fits to what the player does now
func keys_page() -> String:
	if mode == "vehicles":
		if view.get("top", {}).get("spot") is Dictionary:
			return "camera"
		var u = view.get("driven")
		if u and u.flies:
			return "plane"
	return mode


func _set_can_continue(v: bool) -> void:
	can_continue = v
	if menu:
		menu.rebuild()


func _set_mode(m: String) -> void:
	var old := mode
	mode = m
	if not root:
		return
	if old != m:
		armed = ""
		placer.stop()
		used[m] = true
	var shell := m in SHELL
	map.visible = m == "map"
	hud.visible = m in HUD
	tray.visible = m == "map"
	side.visible = m == "map"
	hangar.visible = m == "hangar"
	engine.visible = m == "engine"
	crew.visible = m == "crew"
	ship.visible = m == "ship"
	if m != "bridge":
		build.close()
		lift.close()
	strip.visible = not shell
	top.visible = not shell
	toasts.visible = not shell
	supplies.visible = not shell
	menu.visible = shell
	if not shell and m != "bridge":
		opening.close()
	opening.look()
	if shell:
		menu.open("")
	strip.look()
	if sim:
		refresh()
	_layout()


func _layout() -> void:
	if not root:
		return
	for c in [strip, tray, side, hangar, engine, crew, ship, toasts, top, keycard, talk, build, lift, supplies]:
		c.place()


## Esc. True: the UI closed something of its own (a page, a card, a selection), so Game stays in this mode.
func back() -> bool:
	if opening.visible:
		opening.close()
		return true
	if talk.open():
		talk.close()
		return true
	if build.slot != "":
		build.close()
		return true
	if lift.at >= 0:
		lift.close()
		return true
	if supplies.open:
		supplies.toggle()
		return true
	if toasts.page.panel.visible:
		toasts.page.close()
		return true
	if mode == "ship" and ship.back() or mode == "crew" and crew.back():
		return true
	if menu.visible and menu.page != "":
		menu.open("settings" if menu.page == "keys" else "")
		return true
	if mode == "map":
		if placer.active():
			placer.stop()
			return true
		if armed != "":
			armed = ""
			return true
		if sel.size() or isle != "":
			select([])
			return true
	return false


func pointer_free() -> bool:
	return mode in POINTER or build != null and build.slot != "" or lift != null and lift.at >= 0 or opening != null and opening.visible


func sync(dt: float, new_view: Dictionary) -> void:
	view = new_view
	time += dt
	toasts.sync(dt)
	if sim == null or mode in SHELL:
		return
	if sim.t != _t: # between two steps of the rules: draw a smooth movement
		_t = sim.t
		_since = 0.0
	else:
		_since += dt * maxf(1.0, float(view.get("speed", 1)))
	alpha = sim.alpha() if sim.has_method("alpha") else clampf(_since / Rules.DT, 0, 1)
	_tick -= dt
	if _tick <= 0:
		_tick = 0.2
		refresh()
	talk.sync(dt)
	swim.sync()
	if mode == "map":
		map.sync(dt)
	elif hud.visible:
		hud.queue_redraw()


## Reads the war again and gives new values to all open panels.
func refresh() -> void:
	if sim == null or not root:
		return
	_list_mine()
	for id in sel.keys():
		if ent(id) == null:
			sel.erase(id)
	goals.update(self)
	strip.refresh()
	crew.tell()
	if mode == "map":
		tray.refresh()
		side.refresh()
	elif mode == "hangar":
		hangar.refresh()
	elif mode == "engine":
		engine.refresh()
	elif mode == "crew":
		crew.refresh()
	elif mode == "ship":
		ship.refresh()
	build.refresh()
	lift.refresh()
	supplies.refresh()
	top.refresh() # after the panels that its plate must not cover
	keycard.refresh()


# ---------- reading the war ----------
func me() -> Object:
	return sim.sides[0]


func carrier() -> Ent:
	return sim.sides[0].carrier


## What is built on the ship, or null when this war has no shipbuilding.
func refit() -> ShipRefit:
	return sim.sides[0].get("refit") if sim else null


## People of this job who are alive
func people(job: String) -> int:
	var c: ShipCrew = me().crew
	return c.people.filter(func(p: Person) -> bool: return p.job == job and p.alive()).size() if c else 0


## "" = the ship has this thing. Else the short reason for the player.
func missing(item: String) -> String:
	var r := refit()
	if r == null or RefitRules.has(sim, 0, item) > 0.0:
		return ""
	var state := ""
	for id: String in r.slots:
		if r.slots[id].item == item:
			state = r.slots[id].state if r.slots[id].on else "off"
	return {"": "Not built", "build": "In work", "wreck": "Destroyed", "off": "Switched off"}.get(state, "No power")


## All that is wrong on the ship now: [{at: the station that shows it, text, bad}]. For the numbers on the station strip.
func problems() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for one in RefitRules.problems(sim):
		if one.go != "crew" or one.slot != "": # the Crew station has its own words for people
			out.append({"at": "engine" if one.system != "" else "ship", "text": one.text, "bad": one.bad >= 1})
	for words: String in crew.problems():
		out.append({"at": "crew", "text": words, "bad": true})
	return out


var _idle := false
var _idle_at := -9.0
## The engineers have no job, and there is something that they can do now with this Steel.
func idle_engineers() -> bool:
	var r := refit()
	if r == null or not r.queue.is_empty() or r.mend != "":
		return false
	if absf(sim.t - _idle_at) < 1.0: # many questions to the rules: one time each second is enough
		return _idle
	_idle_at = sim.t
	_idle = false
	for id: String in r.slots:
		match r.slots[id].state:
			"junk", "locked", "wreck":
				_idle = true
			"empty":
				_idle = RefitRules.ITEMS.keys().any(func(item: String) -> bool: return RefitRules.can(sim, id, "build", item) == "")
		if _idle:
			break
	return _idle


## Wrecks at sea that the player knows and that are not empty
func wrecks() -> Array:
	var l = sim.get("wrecks")
	return l.filter(func(w: Dictionary) -> bool: return w.get("known", true) and w.get("found", 0.0) < 1.0) if l is Array else []


## Opens the Ship station at the place where this item stands, or at the best place for it.
func go_build(item: String) -> void:
	var r := refit()
	if r == null:
		return
	var best := ""
	for id: String in RefitRules.SLOTS:
		if r.slots[id].item == item:
			best = id
			break
		if RefitRules.SLOTS[id].kind in RefitRules.ITEMS[item].fits and (best == "" or r.slots[id].state == "empty" and r.slots[best].state != "empty"):
			best = id
	ship.slot = best
	station.emit("ship")


func _list_mine() -> void:
	mine.clear()
	aboard.clear()
	var has := {}
	var c := carrier()
	for l in [c.bay, c.out]:
		for u: Ent in l:
			has[u.id] = true
			aboard[u.id] = true
			mine.append(u)
	for u: Ent in sim.units:
		if u.side == 0 and u.type != "robot" and not has.has(u.id):
			has[u.id] = true
			mine.append(u)
			if u.deck:
				aboard[u.id] = true
			if u.slung and not has.has(u.slung.id):
				has[u.slung.id] = true
				mine.append(u.slung)


func ent(id: int) -> Ent:
	var e = sim.by_id.get(id)
	if e:
		return e
	for u in mine:
		if u.id == id and u.hp > 0 and (aboard.has(id) or u.lands()):
			return u
	return null


func selected() -> Array[Ent]:
	var out: Array[Ent] = []
	for u in mine:
		if sel.has(u.id):
			out.append(u)
	return out


## Place of a thing between two steps, so that marks move smoothly together with the models.
func at(e: Ent) -> Vector2:
	if e.live:
		return Vector2(e.x, e.z)
	return Vector2(lerpf(e.px, e.x, alpha), lerpf(e.pz, e.z, alpha))


## Screen place of a point of the world, or null when it is behind the camera.
func project(x: float, y: float, z: float) -> Variant:
	var f = view.get("project")
	return f.call(x, y, z) if f is Callable and f.is_valid() else null


## Height of a thing over the sea. view.height is optional: Callable(x, z) -> float, for example world.ground_y.
func height(e: Ent) -> float:
	if e.alt > 0:
		return e.alt
	var f = view.get("height")
	return maxf(0, f.call(e.x, e.z)) if f is Callable and f.is_valid() else 2.0 if e.kind == "building" else 0.0


func ground(p: Vector2) -> Variant:
	var f = view.get("ground")
	return f.call(p) if f is Callable and f.is_valid() else null


func island_at(x: float, z: float) -> Object:
	for i in sim.islands:
		if Rules.dist(i.x, i.z, x, z) < i.r * 1.2 and Rules.land_depth(i.x, i.z, i.r, x, z) > -4:
			return i
	return null


static func spec(e: Ent) -> Dictionary:
	return e.get_meta("spec") if e.has_meta("spec") and e.get_meta("spec_kit") == e.kit else _spec(e)


static func _spec(e: Ent) -> Dictionary:
	var d: Dictionary = (Rules.UNITS.get(e.type, Rules.BUILDINGS.get(e.type, {})) as Dictionary).duplicate()
	d.merge(Rules.KITS.get(e.type, {}).get(e.kit, {}), true)
	d["name"] = title(e)
	e.set_meta("spec", d)
	e.set_meta("spec_kit", e.kit)
	return d


## The name for more than one: tanks, supply boats, soldiers.
static func many(name: String, n: int) -> String:
	return name if n == 1 or name.ends_with("s") else name + "s"


## "2 Tanks", "Soldiers: 2"
static func count(name: String, n: int) -> String:
	return "%s: %d" % [name, n] if name.ends_with("s") else "%d %s" % [n, many(name, n)]


## "3 tanks, 1 team of soldiers"
static func force(units: Array[Ent]) -> String:
	var teams := units.filter(func(u: Ent) -> bool: return u.type == "soldiers").size()
	var out := PackedStringArray()
	if units.size() > teams:
		out.append("%d %s" % [units.size() - teams, many("tank", units.size() - teams)])
	if teams > 0:
		out.append("%d %s of soldiers" % [teams, many("team", teams)])
	return ", ".join(out)


static func title(e: Ent) -> String:
	return "Robot tank" if e.kit == "robots" else Rules.UNITS.get(e.type, Rules.BUILDINGS.get(e.type, {})).get("name", e.type)


# ---------- orders ----------
func select(ids: Array, add := false) -> void:
	if not add:
		sel.clear()
	for id in ids:
		if add and ids.size() == 1 and sel.has(id):
			sel.erase(id)
		else:
			sel[id] = true
	if sel.size():
		isle = ""
		sound.emit("click")
	elif not add:
		isle = ""
	armed = ""
	refresh()


func open_island(id: String) -> void:
	placer.stop()
	sel.clear()
	armed = ""
	isle = id
	sound.emit("click")
	refresh()


## Shows the reason of the Sim, or plays the sound of an order. True: it worked.
func result(why: Variant, good := "order") -> bool:
	if why is String and why != "":
		toast(why, "warn")
		sound.emit("no")
		refresh()
		return false
	sound.emit(good)
	refresh()
	return true


func command(x: float, z: float, target: Ent, add := false) -> bool:
	var list := selected()
	if list.is_empty():
		return false
	var ok := result(sim.command(0, list, x, z, target, add))
	if ok:
		used["order"] = true
		map.mark(x, z, target != null and target.side != 0, list)
	return ok


func order_all(o: Dictionary) -> void:
	var list := selected()
	if list.size():
		sim.order(list, o)
		used["order"] = true
		result("")


## The next click on the map fires a cruise missile.
func arm_missile() -> void:
	if armed == "missile":
		armed = ""
	elif carrier().missiles < 1:
		result("No missiles. Build one in the hangar.")
		return
	else:
		armed = "missile"
	sound.emit("click")


func come_back() -> void:
	var c := carrier()
	var list := selected()
	if list.is_empty():
		result("Select units first.")
	else:
		result(sim.command(0, list, c.x, c.z, c, false))


## Tanks and soldiers that can go now: those on board first, then those that do nothing.
func free_tanks() -> Array[Ent]:
	var out: Array[Ent] = []
	for u in mine:
		if u.lands() and u.squad == "" and u.hand == null and (aboard.has(u.id) or u.order.get("t", "idle") in ["idle", "hold"]):
			out.append(u)
	return out


func send_tanks(i: Object) -> void:
	var l := free_tanks()
	if l.is_empty():
		result("You have no free tanks or soldiers. Build some in the hangar.")
		return
	sel.clear()
	for u in l:
		sel[u.id] = true
	if command(i.x, i.z, null):
		toast("%s for %s." % [force(l), i.name], "info", i)


func scout_it(i: Object) -> void:
	var best: Ent = null
	for u in mine:
		if u.type == "scout" and (best == null or u.order.get("t", "") != "move" and best.order.get("t", "") == "move"):
			best = u
	if best == null:
		result("You have no scout plane. Build one in the hangar.")
		return
	var l: Array[Ent] = [best]
	if result(sim.command(0, l, i.x, i.z, null, false)):
		map.mark(i.x, i.z, false, l)
		toast("The scout plane flies to %s." % i.name, "info", i)


# ---------- messages ----------
## kind: info, good, warn, danger. at: null, Vector2, {x, z}, an Ent or an Island
func toast(text: String, kind := "info", where: Variant = null) -> void:
	toasts.add(text, kind, place_of(where))


static func place_of(p: Variant) -> Variant:
	if p == null or p is Vector2:
		return p
	return Vector2(p.x, p.z)


func event(e: Dictionary) -> void:
	if sim == null:
		return
	var id = e.get("id", 0)
	var thing: Ent = sim.by_id.get(id) if id is int else null
	var name := title(thing) if thing else ""
	match e.type:
		"say":
			toast(e.text, e.get("kind", "info"), e.get("at"))
		"dead":
			if e.get("side", 1) == 0 and e.get("unit", "") not in ["carrier", "robot", "missile", "barge"]: # a sunk supply boat has its own message: boat_lost
				var u: String = e.get("unit", "")
				var n: String = Rules.UNITS.get(u, Rules.BUILDINGS.get(u, {"name": u})).name
				toasts.several(n, "lost.", "danger", place_of(e if e.has("x") else null))
			hud.event(e)
		"hit":
			hud.event(e)
		"made":
			if e.get("side", 1) == 0:
				var n: String = Rules.UNITS.get(e.get("unit", "tank"), {"name": "Unit"}).name
				toasts.several(n, "ready.", "good", place_of(thing if thing and not thing.deck else null))
		"built":
			if e.get("side", 1) == 0 and thing:
				toasts.several(name, "ready on %s." % sim.island(thing.island).name, "good", place_of(thing))
		"capture":
			var i: Object = sim.island(e.island)
			if e.side == 0:
				toast("You took %s." % i.name, "good", i)
			elif e.get("old", -1) == 0:
				toasts.add("The enemy took %s." % i.name, "danger", place_of(i), true)
			elif i.known != null:
				toasts.add("The enemy took %s." % i.name, "warn", place_of(i), true)
		"found":
			if sim.t > 3:
				var i: Object = sim.island(e.island)
				toast("You found %s. %s" % [i.name, "The enemy holds it." if i.known == 1 else "People there can join you." if i.res == "men" else "It makes %s." % SupplyRules.NAMES[i.res]], "info", i)
		"underfire":
			if thing and thing.side == 0:
				map.ping(thing.x, thing.z)
				if thing.type == "carrier":
					toast("Your carrier is under fire.", "danger")
				elif thing.type == "barge" or thing.kind == "building":
					toast("%s under fire%s." % [name, " on " + sim.island(thing.island).name if thing.island != "" else ""], "danger", thing)
		"system":
			if e.side == 0:
				toast(Keys.fill("%s: broken. Give power to Repair ({to_engine})." % Rules.SYSTEMS[e.key].name), "danger")
		"fixed":
			if e.side == 0:
				toast("%s: working again.%s" % [Rules.SYSTEMS[e.key].name, " %s did it." % e.name if e.get("name", "") != "" else ""], "good")
		"swim_call", "rescue", "swim_lost":
			swim.hear(e)
		"crew_hurt", "crew_dead", "crew_saved", "fire", "fire_out", "hired":
			crew.hear(e)
		"aground":
			if e.side == 0:
				toast(Keys.fill("The carrier touches the ground. Press {back} to go back."), "danger")
		"aboard":
			if e.get("side", 1) == 0 and e.has("unit"):
				toasts.several(Rules.UNITS[e.unit].name, "on board.", "info")
		"dropped":
			if e.get("side", 1) == 0:
				toast("The lifter put a unit down.", "info", thing)
		"prize":
			var i: Object = sim.island(e.island)
			var p = i.get("prize")
			if p is Dictionary and p.size():
				toast("Prize: %s. %s" % [p.name, p.text] if e.side == 0 else p.foe, "good" if e.side == 0 else "warn", i)
		"refit":
			toast(_refit_words(e), "good", null)
		"role":
			toast(e.text, "warn" if e.get("less", e.get("role", "") == "") else "good")
		"learned":
			toast(e.text, "good")
		"refit_lost":
			toast(e.get("text", "%s: the %s is destroyed." % [_place_name(e), _item_name(e)]), "danger")
		"power_out":
			toast(e.get("text", "Too little power. The %s stops." % _item_name(e)), "warn")
		"boat_lost":
			var i: Object = sim.island(e.island)
			toast("The enemy sank the supply boat of %s%s. A new one is ready in %d s." % [i.name, " with %d %s" % [int(e.load), SupplyRules.NAMES[e.good]] if e.load >= 1.0 else "", int(SupplyRules.NEXT_BOAT)], "danger", e)
		"steel":
			if e.get("from", "") != "ship": # the message of the work names it already
				toast(e.get("text", "%d Steel came on board." % e.get("amount", 0.0)), "good", e if e.has("x") and e.get("from", "") != "wreck" else null)
		"wreck_found":
			toast(e.get("text", "A wreck: %s. Stop next to it to take its Steel." % e.get("name", "an old ship")), "info", e if e.has("x") else null)
		"shield":
			toast("Kettle powers the shield of the enemy carrier. Take Kettle first.", "warn", sim.island("kettle"))
		"last":
			toast("The enemy carrier comes for you. Sink it.", "danger")


static func _place_name(e: Dictionary) -> String:
	return RefitRules.SLOTS.get(e.get("slot", ""), {"name": "The ship"}).name


static func _item_name(e: Dictionary) -> String:
	return RefitRules.ITEMS.get(e.get("item", ""), {"name": "equipment"}).name.to_lower()


static func _refit_words(e: Dictionary) -> String:
	if e.get("text", "") != "":
		return e.text
	match e.get("do", ""):
		"open":
			return "%s: the door is open. Clear the scrap." % _place_name(e)
		"clear":
			return "%s: the place is free." % _place_name(e)
	return "%s: the %s is ready." % [_place_name(e), _item_name(e)]
