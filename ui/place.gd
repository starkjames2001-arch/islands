class_name UiPlace
extends VBoxContainer
## One place of the ship: what stands there and how it is, or what fits, with prices and with what changes on the ship before you pay.
## The Ship station shows it at the right. UiBuild shows the same over the view when the player stands at the place.

signal looked ## the pointer or the keys touch another choice

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const AMBER := Color("e8c25a")
const KIND := {"room": "room", "bay": "bay", "engine": "bed", "gun": "ring", "mount": "mount", "hull": "hull"} ## the icon of an empty place
const STATE := {"empty": "Free", "junk": "Scrap", "locked": "Locked", "wreck": "Wreck"}
const STATE_ICON := {"empty": "free", "junk": "rests", "locked": "lock", "wreck": "wreck"}
const JOB := {"engineer": "engineer", "gunner": "gunner", "deck": "deck hand", "pilot": "pilot", "soldier": "soldier"}
const GO := {"engine": "Open Power", "crew": "Hire people"} ## a station that helps: the words of the button
const WORK := {"mark": "Upgrade: %s", "build": "Builds: %s", "repair": "Repairs: %s", "clear": "Clears the place", "open": "Opens the door"}
const ROLE_COLOR := {"gun": Color("f0504a"), "plane": Color("5aa2f7"), "yard": Color("ffd21f")}
const ROLE_ICON := {"gun": "role_gun", "plane": "role_plane", "yard": "role_yard"}

var ui: Ui
var slot := ""
var numbers := false ## each choice shows a number key
var focus := -1 ## the choice of the keys, or -1
var rows: Array[Choice] = []
var sure := false ## the next click on Remove does it
var have: Choice ## the upgrade that stands here already. It is not one of the rows
var _key := "-"
var _live: Array[Callable] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)


func open(id: String) -> void:
	var up := _scroll()
	if id != slot:
		slot = id
		focus = -1
		sure = false
		if up:
			up.scroll_vertical = 0
	refresh()


## The list that holds this panel
func _scroll() -> ScrollContainer:
	var n := get_parent()
	while n != null and n is not ScrollContainer:
		n = n.get_parent()
	return n


static func title(id: String) -> String:
	return RefitRules.SLOTS[id].name


## "port room", for the middle of a sentence
static func small(id: String) -> String:
	return title(id).to_lower()


static func job(r: ShipRefit, id: String) -> Dictionary:
	for j in r.queue:
		if j.slot == id:
			return j
	return {}


## The choice that the pointer or the keys touch now, as {item, hp, off, mark} for the totals: see RefitRules.after(). Empty: none.
func look() -> Dictionary:
	for c in rows:
		if c.card.hot and c.do not in ["first", "cancel"]:
			return c.look()
	if focus >= 0 and focus < rows.size() and rows[focus].do not in ["first", "cancel"]:
		return rows[focus].look()
	return {}


# ---------- upgrades and roles ----------

## The upgrades for this kind of thing, or []
static func branches(item: String) -> Array:
	return RefitRules.MARKS.keys().filter(func(b: String) -> bool: return RefitRules.MARKS[b].item == item)


## The name of the thing in this place: with an upgrade it has another one.
static func name_of(one: Dictionary) -> String:
	return RefitRules.MARKS[one.mark].name if one.get("mark", "") != "" else RefitRules.ITEMS[one.item].name


## "Gun" from "Gun ship"
static func short_role(role: String) -> String:
	return RefitRules.ROLES[role].name.get_slice(" ", 0)


## The upgrades of the ship as they will be when the queue is done: {place: branch}
static func plan(r: ShipRefit) -> Dictionary:
	var out := {}
	for id: String in r.slots:
		if r.slots[id].get("mark", "") != "":
			out[id] = r.slots[id].mark
	for j in r.queue:
		if j.do == "mark":
			out[j.slot] = j.item
	return out


## {role: upgrades} of such a plan
static func count(them: Dictionary) -> Dictionary:
	var out := {"gun": 0, "plane": 0, "yard": 0}
	for id: String in them:
		out[RefitRules.MARKS[them[id]].role] += 1
	return out


## Units of power, tonnes, Fuel and people of a thing with its upgrade
static func numbers_of(item: String, mark := "") -> Dictionary:
	return {"power": int(RefitRules._num("power", item, mark)), "weight": RefitRules._num("weight", item, mark), "fuel": RefitRules._num("fuel", item, mark), "crew": RefitRules.people(item, mark)}


func refresh() -> void:
	var r := ui.refit()
	if r == null or not r.slots.has(slot):
		return
	var one: Dictionary = r.slots[slot]
	var j := job(r, slot)
	var key := "%s %s %s %s %s %s %s %d" % [slot, one.state, one.item, one.get("mark", ""), j.get("do", ""), one.on, _full(r, one), RefitRules.marks(ui.sim)]
	if key != _key:
		_key = key
		_fill(one, j)
	for f in _live:
		f.call()
	for c in rows:
		c.refresh()
	if have:
		have.refresh()


## All upgrades are used, and this place has none.
func _full(r: ShipRefit, one: Dictionary) -> bool:
	return one.state == "ok" and one.get("mark", "") == "" and not branches(one.item).is_empty() and RefitRules.marks(ui.sim) >= RefitRules.MARKS_MAX and job(r, slot).is_empty()


func _fill(one: Dictionary, j: Dictionary) -> void:
	_live.clear()
	rows.clear()
	have = null
	sure = false
	focus = -1
	K.clear(self)
	var d: Dictionary = RefitRules.ITEMS.get(one.item, {})
	var icon: String = one.item if one.item != "" else KIND[RefitRules.SLOTS[slot].kind]
	var sub := K.label("", 16, T.MUTED)
	var top := K.row(12, [K.icon(icon, 32, T.ORANGE_HI), K.grow(K.col(-2, [K.label(title(slot), 24, T.TEXT, "title"), sub]))])
	add_child(top)
	if one.get("mark", "") != "":
		top.add_child(Lamp.make(RefitRules.MARKS[one.mark].role, "on", 28))
	if not j.is_empty():
		var what: String = RefitRules.MARKS[j.item].name if j.do == "mark" else d.get("name", "")
		sub.text = WORK[j.do] % what.to_lower() if "%" in WORK[j.do] else WORK[j.do]
		_work(j)
		return
	match one.state:
		"empty":
			sub.text = "Free. Choose what to build"
			for item: String in RefitRules.ITEMS:
				if RefitRules.SLOTS[slot].kind in RefitRules.ITEMS[item].fits:
					_choice("build", item)
		"junk":
			sub.text = "Full of scrap"
			_choice("clear", "", "Clear the scrap", "rests", "Old things lie here. You get some Steel." if one.get("find", "") == "" else "Between the scrap lie %s." % {"tools": "steel plates", "spares": "crates full of tools", "drums": "full fuel drums"}.get(one.find, "useful things"))
			_later()
		"locked":
			sub.text = "The door is stuck"
			_choice("open", "", "Open the door", "lock", "Nobody knows what is behind it.")
			_later()
		"wreck":
			sub.text = "%s: destroyed" % d.name
			K.tint(sub, T.DANGER)
			add_child(K.wrap(RefitRules.LOST[one.item] + ".", 17, T.TEXT))
			_choice("repair", one.item, "Repair it", "repair", "The same thing again, for half the price.")
			_choice("clear", "", "Clear it", "rests", "Then you can build something else.")
		"ok":
			K.put(sub, name_of(one))
			_thing(one, d)


# ---------- a thing that stands here ----------

func _thing(one: Dictionary, d: Dictionary) -> void:
	var bar := UiBar.make(8)
	var hp := K.label("", 17, T.TEXT, "num")
	var how := K.label("", 17, T.TEXT, "bold")
	var why := K.wrap("", 16, T.TEXT)
	why.add_theme_constant_override("line_spacing", -2)
	var help := K.button("Open Power", "engine", "", func() -> void: ui.station.emit(RefitRules.problem(ui.sim, slot).get("go", "crew")))
	var ways := branches(one.item)
	if ways.is_empty():
		add_child(K.wrap(d.text, 17, T.TEXT))
	if ways.is_empty():
		add_child(K.row(12, [bar, hp]))
		add_child(K.col(2, [how, why]))
	else: # the upgrades need the room
		add_child(K.col(2, [K.row(12, [how, bar, hp]), why]))
	add_child(help)
	_live.append(func() -> void:
		bar.put(one.hp / 100.0, K.hp_color(one.hp / 100.0))
		K.put(hp, "Health %d%%" % ceili(one.hp))
		var w := works(ui, slot)
		K.put(how, w[0])
		K.tint(how, w[1])
		var bad := RefitRules.problem(ui.sim, slot)
		why.visible = not bad.is_empty() and one.on
		help.visible = why.visible and bad.go in GO
		if not bad.is_empty():
			K.put(why, "%s. %s." % [bad.effect, bad.cure])
			K.put(help, GO.get(bad.go, ""))
			help.icon = UiIcons.tex(bad.go, 20 * maxf(1.0, T.k)) if help.visible else null)
	add_theme_constant_override("separation", 10 if ways.is_empty() else 5)
	if not ways.is_empty():
		var top := get_child(0) as Control # what it is and what it takes is in the tooltip there
		top.mouse_filter = MOUSE_FILTER_PASS
		top.tooltip_text = "%s\nIt takes: %s" % [d.text, ", ".join(_takes(one.item, one.get("mark", "")).map(func(t: Array) -> String: return t[1]))]
		_upgrades(one, ways)
		var both := K.row(8)
		add_child(both)
		if d.power != 0 or not d.crew.is_empty() or d.fuel > 0.0:
			_choice("off" if one.on else "on", "-", "Switch off" if one.on else "Switch on", "power", "", both)
		_choice("clear", "", "Remove", "close", "", both)
		if one.mark != "":
			var gone := K.wrap("", 16, AMBER)
			add_child(gone)
			_live.append(func() -> void: K.put(gone, "Remove: " + loses(ui, slot)))
		return
	var takes := HFlowContainer.new()
	takes.add_theme_constant_override("h_separation", 14)
	takes.add_theme_constant_override("v_separation", 4)
	for t: Array in _takes(one.item, ""):
		takes.add_child(K.row(5, [K.icon(t[0], 16, T.FAINT), K.label(t[1], 16, T.MUTED)]))
	add_child(takes)
	add_child(K.gap(2))
	if d.power != 0 or not d.crew.is_empty() or d.fuel > 0.0:
		_choice("off" if one.on else "on", "-", "Switch off" if one.on else "Switch on", "power",
			"It takes no power, people and Fuel while it is off." if one.on else "")
	_choice("clear", "", "Remove", "close", "")


## The two upgrades of a thing. The one that is there is marked, the other one offers the change.
func _upgrades(one: Dictionary, ways: Array) -> void:
	var now: String = one.get("mark", "")
	var full := _full(ui.refit(), one)
	if now == "":
		add_child(K.heading("Upgrade: choose one", K.label("%d of %d used" % [RefitRules.MARKS_MAX, RefitRules.MARKS_MAX], 16, T.MUTED) if full else null))
	if full:
		_limit()
	else:
		var cost := K.wrap("", 16, AMBER)
		cost.add_theme_constant_override("line_spacing", -2)
		add_child(cost)
		_live.append(func() -> void:
			K.put(cost, during(ui, slot))
			cost.visible = cost.text != "")
		var short := K.wrap("", 16, AMBER, "medium") # both cost the same, so it is said one time
		add_child(short)
		_live.append(func() -> void:
			K.put(short, ". ".join(RefitRules.blocks(ui.sim, slot, "mark", ways[0] if ways[0] != now else ways[1])))
			short.visible = short.text != "")
	for b: String in ways:
		var d: Dictionary = RefitRules.MARKS[b]
		var c := Choice.new()
		c.own = self
		c.do = "mark"
		c.item = one.item
		c.mark = b
		c.small = full
		if b != now:
			c.n = rows.size() + 1
			rows.append(c)
		else:
			have = c
		c.build(d.name, "", "+ " + d.good)
		add_child(c.card)


## What the ship misses while the engineers put an upgrade into this thing: "During the work (about 50 s): speed 34 → 9 kn". "" = nothing.
static func during(ui: Ui, id: String) -> String:
	var s := ui.sim as Sim
	var one: Dictionary = ui.refit().slots[id]
	var a := RefitRules.after(s)
	var b := RefitRules.after(s, id, one.item, one.hp, true, "") # the present upgrade does not count for the role now
	var out: PackedStringArray = []
	for key: String in ["engine", "guns", "repair", "radar"]: # the thing keeps its power and its people, so only its own effect goes away
		var v0 := RefitRules.number(s, key, a.rate[key])
		var v1 := RefitRules.number(s, key, a.rate[key] / a.ship[key] * b.ship[key])
		if v1 < v0:
			out.append({"engine": "speed", "guns": "guns load", "repair": "repair", "radar": "the ship sees"}[key] + " " + RefitRules.step_words(key, v0, v1))
	if a.ship.gun > 0.0 and b.ship.gun <= 0.0:
		out.append("no deck gun")
	for q: Array in [["flak", "anti-air"], ["planes", "planes ready"], ["hit", "attack planes hit"], ["build", "hangar builds"]]:
		if b.ship[q[0]] < a.ship[q[0]]:
			out.append("%s %d%% → %d%%" % [q[1], roundi(a.ship[q[0]] * 100.0), roundi(b.ship[q[0]] * 100.0)])
	if b.ship.bay < a.ship.bay:
		out.append("room for units %d → %d" % [a.ship.bay, b.ship.bay])
	if b.ship.air < a.ship.air:
		out.append("planes fly for a shorter time")
	if one.mark == "ship_tanks" and b.fuel > a.fuel:
		out.append("Fuel used %s → %s a minute" % [K.num(snappedf(a.fuel, 0.1)), K.num(snappedf(b.fuel, 0.1))])
	if a.role != "" and b.role != a.role:
		out.append("the ship is not a %s" % RefitRules.ROLES[a.role].name.to_lower())
	if out.is_empty():
		return ""
	var time := work_time(ui, id, RefitRules.price("mark", "", one).time, b.ship.repair)
	return "During the work (about %d s): %s" % [maxi(1, roundi(time / 10.0)) * 10, ", ".join(out)]


## Seconds for a job here when the engineers who have no post come now. rate: what the workshop does.
static func work_time(ui: Ui, id: String, time: float, rate: float) -> float:
	var crew: ShipCrew = ui.me().crew
	var ways: Array[float] = []
	for p: Person in crew.people if crew else []:
		if p.job == "engineer" and CrewRules.fit(p) and not crew.posts.has(p.id):
			ways.append(CrewRules._time_to(p, RefitRules.SLOTS[id].place) / CrewRules.HURRY)
	ways.sort()
	ways.resize(mini(ways.size(), RefitRules.TEAM))
	ways.append(INF)
	var t := 0.0
	for i in ways.size():
		var team := i - 1 if i > 2 else i # one of them gets the steel
		var speed := maxf(RefitRules.ALONE, team / RefitRules.PAIR) * rate * (CrewRules.TIRED if crew and crew.tired else 1.0)
		if t + time / speed <= ways[i]:
			return t + time / speed
		time -= maxf(0.0, ways[i] - t) * speed
		t = maxf(t, ways[i])
	return t


## What is gone when the thing in this place is removed: its upgrade, and the role of the ship. "" = no upgrade.
static func loses(ui: Ui, id: String) -> String:
	var one: Dictionary = ui.refit().slots[id]
	if one.state != "ok" or one.get("mark", "") == "":
		return ""
	var d: Dictionary = RefitRules.MARKS[one.mark]
	var words := "you lose the upgrade %s." % d.name
	if RefitRules.role(ui.sim) == d.role and RefitRules.role_count(ui.sim)[d.role] <= RefitRules.ROLE_AT:
		words += " The ship is not a %s then." % RefitRules.ROLES[d.role].name.to_lower()
	return words


## All upgrades are used: what the player can do, and where they are.
func _limit() -> void:
	add_child(K.wrap("The ship carries only %d upgrades. Open one of them to change it for %d Steel, or remove that equipment." % [RefitRules.MARKS_MAX, RefitRules.MARK_SWAP.steel], 16, AMBER, "medium"))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var them := plan(ui.refit())
	for id: String in them:
		var d: Dictionary = RefitRules.MARKS[them[id]]
		var l := K.label(d.name, 17, T.TEXT, "num")
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var c: UiCard = K.grow(UiCard.make(K.row(8, [Lamp.make(d.role, "on", 20), K.grow(l)]), func() -> void:
			ui.sound.emit("click")
			if ui.build.slot != "":
				ui.build.slot = id
				open(id)
			else:
				leave_list()
				ui.ship.open(id), Vector2(9, 3)))
		c.tooltip_text = "%s, %s" % [d.name, title(id)]
		g.add_child(c)
	add_child(g)


## [words, colour]: does the thing in this place work?
static func works(ui: Ui, id: String) -> Array:
	var bad := RefitRules.problem(ui.sim, id)
	if bad.is_empty():
		return ["It works", T.GOOD]
	return [bad.text, T.FAINT if not ui.refit().slots[id].on else T.DANGER if bad.bad == 2 else AMBER]


static func crew_words(crew: Dictionary) -> String:
	var l: PackedStringArray = []
	for who: String in crew:
		l.append("%d %s%s" % [crew[who], JOB[who], "s" if crew[who] != 1 else ""])
	return ", ".join(l)


func _takes(item: String, mark: String) -> Array:
	var d := numbers_of(item, mark)
	d.fuel *= RefitRules.thrift(ui.sim)
	var l := [["weight", "%d t" % d.weight]]
	if d.power != 0:
		l.append(["engine", "%d power" % d.power if d.power > 0 else "gives %d power" % -d.power])
	if not d.crew.is_empty():
		l.append(["crew", crew_words(d.crew)])
	if d.fuel > 0.0:
		l.append(["fuel", "%s Fuel a minute" % K.num(d.fuel)])
	return l


# ---------- the work of the engineers ----------

func _work(j: Dictionary) -> void:
	var bar := UiBar.make(12, T.TEAL)
	var text := K.label("", 17, T.TEXT, "medium")
	var left := K.label("", 20, T.TEXT, "num")
	add_child(K.row(8, [K.grow(text), left]))
	add_child(bar)
	_live.append(func() -> void:
		var at := ui.refit().queue.find(j)
		bar.put(j.done)
		var other: String = ui.refit().mend
		K.put(left, "%d%%" % int(j.done * 100.0))
		K.put(text, "It waits. %d before it" % at if at > 0 else "They repair the %s first" % name_of(ui.refit().slots[other]).to_lower() if other != "" else "The engineers work on it"))
	if j.do == "mark":
		var up: Dictionary = RefitRules.MARKS[j.item]
		add_child(K.wrap("+ " + up.good, 16, T.GOOD))
		add_child(K.wrap("- " + up.bad, 16, T.DANGER))
		var stands := K.wrap("", 16, T.MUTED)
		add_child(stands)
		_live.append(func() -> void: K.put(stands, "It stands still until they are ready." if ui.refit().queue.find(j) == 0 and ui.refit().mend == "" else "It works until they come."))
	if ui.refit().queue.find(j) > 0:
		_choice("first", "-", "Do this first", "arrow", "The other work waits.")
	_choice("cancel", "-", "Cancel", "close", "You get the goods back that are not used yet." if j.steel > 0.0 else "")


## What fits here later: only names, so that the player can plan.
func _later() -> void:
	add_child(K.gap(4))
	add_child(K.label("Later you can build here", 16, T.MUTED))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 8)
	for item: String in RefitRules.ITEMS:
		if RefitRules.SLOTS[slot].kind in RefitRules.ITEMS[item].fits:
			var h := K.row(8, [K.icon(item, 20, T.FAINT), K.label(RefitRules.ITEMS[item].name, 17, T.MUTED)])
			for b: String in branches(item):
				h.add_child(Lamp.make(RefitRules.MARKS[b].role, "on", 12))
			g.add_child(K.grow(h))
	add_child(g)
	if slot != "" and RefitRules.ITEMS.keys().any(func(q: String) -> bool: return RefitRules.SLOTS[slot].kind in RefitRules.ITEMS[q].fits and not branches(q).is_empty()):
		add_child(K.wrap("The coloured lamps: what an upgrade can make of it. Red is Gun ship, blue is Plane ship, yellow is Yard ship.", 16, T.FAINT))


# ---------- choices ----------

func _choice(do: String, item: String, name := "", icon := "", text := "", into: Control = self) -> void:
	var c := Choice.new()
	c.own = self
	c.do = do
	c.item = item
	c.n = rows.size() + 1
	c.small = into != self
	c.build(name if name != "" else RefitRules.ITEMS[item].name, icon if icon != "" else item, text if name != "" else RefitRules.ITEMS[item].text)
	rows.append(c)
	into.add_child(c.card)
	if c.small:
		K.grow(c.card)


## Does the choice: one click, Enter or a number.
func pick(i: int) -> void:
	if i < 0 or i >= rows.size():
		return
	var c := rows[i]
	var s := ui.sim
	match c.do:
		"on", "off":
			RefitRules.switch(s, slot, c.do == "on")
			ui.sound.emit("click")
		"first":
			RefitRules.hurry(s, slot)
			ui.sound.emit("click")
			_key = "-"
		"cancel":
			RefitRules.cancel(s, slot)
			ui.sound.emit("click")
		"mark":
			if ui.result(RefitRules.order(s, slot, "mark", c.mark), "order"):
				ui.used["mark"] = true
		_:
			if c.do == "clear" and ui.refit().slots[slot].state == "ok" and not sure and RefitRules.can(s, slot, "clear") == "":
				sure = true # the second click does it
				ui.sound.emit("click")
				c.refresh()
				return
			if ui.result(RefitRules.order(s, slot, c.do, c.item), "order"):
				ui.used["refit"] = true
	sure = false
	ui.refresh()
	refresh()
	looked.emit()


## Up and down in the list. Returns false when it leaves the list at the top.
func step(by: int) -> bool:
	if rows.is_empty():
		return false
	focus += by
	if focus < 0:
		focus = -1
		_mark()
		return false
	focus = mini(focus, rows.size() - 1)
	_mark()
	return true


func leave_list() -> void:
	focus = -1
	sure = false
	_mark()


func _mark() -> void:
	sure = false
	for c in rows:
		c.refresh()
	if focus >= 0:
		var up := _scroll()
		if up:
			up.ensure_control_visible(rows[focus].card)
	looked.emit()


# ---------- what changes ----------

## [icon, words, colour]: what the ship is like when this stands in the place. item "": nothing stands there.
## off: it stands there, but it is switched off. Red: something stops.
## mark: with this upgrade, "-" = with the present one.
static func changes(ui: Ui, id: String, item: String, hp := 100.0, off := false, mark := "-") -> Array:
	var s := ui.sim as Sim
	var a := RefitRules.after(s)
	var b := RefitRules.after(s, id, item, hp, off, mark)
	var out := []
	var comes := item != "" and not off
	# weight, and what it does to the speed
	var top := func(rate: float) -> int: return RefitRules.number(s, "engine", rate)
	var t0: int = top.call(a.rate.engine)
	var heavy := clampf(a.lift / maxf(b.weight, 1.0), RefitRules.SLOWEST, 1.0)
	var tw: int = top.call(a.rate.engine / a.speed * heavy) # with the new weight, then with the new engine too
	var t1: int = top.call(a.rate.engine / a.ship.engine * b.ship.engine)
	var d := roundi(b.weight - a.weight)
	if d != 0:
		var words := "%s%d t" % ["+" if d > 0 else "-", absi(d)]
		if t0 != tw and tw == t1:
			words += ": " + RefitRules.step_words("engine", t0, tw)
		elif d > 0 and b.speed >= 1.0:
			words += ", still full speed"
		out.append(["weight", words, T.MUTED if t0 == tw or tw != t1 else AMBER if tw < t0 else T.GOOD])
	if t0 != t1 and (d == 0 or tw != t1):
		out.append(["speed", "Top speed " + RefitRules.step_words("engine", t0, t1), AMBER if t1 < t0 else T.GOOD])
	# power
	var one: Dictionary = ui.refit().slots[id]
	var up := RefitRules._mark_for(s, id, item, mark)
	var need: int = maxi(0, numbers_of(item, up).power) if comes else 0
	if mark != "-" and one.on: # the thing has its units already
		need -= maxi(0, numbers_of(item, one.mark).power)
	var taken := 0
	for key: String in b.sys:
		var less: int = a.sys[key] - b.sys[key]
		var v0: int = RefitRules.number(s, key, a.rate[key]) if key != "engine" else t1
		var v1 := RefitRules.number(s, key, b.rate[key])
		var name: String = Rules.SYSTEMS[key].name
		if less > 0:
			taken += less
			out.append(["engine", ("Takes %d power from %s: %s" if comes else "%d power less for %s: %s") % [less, name, RefitRules.step_words(key, v0, v1)], AMBER])
		elif v0 != v1 and key != "engine":
			out.append([UiEngine.ICON[key], "%s %s" % [{"radar": "The ship sees", "guns": "Guns load", "repair": "Repair"}[key], RefitRules.step_words(key, v0, v1)], AMBER if v1 < v0 else T.GOOD])
	if need > taken and id not in b.stops:
		out.append(["engine", "Uses %d free power" % (need - taken), T.MUTED])
	if b.power > a.power:
		out.append(["engine", "%d more power to give" % (b.power - a.power), T.GOOD])
	elif b.free > a.free:
		out.append(["engine", "%d power is free again" % (b.free - a.free), T.GOOD])
	for q: String in b.stops:
		if q == id and mark != "-" and id in a.stops:
			continue
		if q == id:
			out.append(["engine", "It cannot run: too little power", T.DANGER])
		elif q not in a.stops:
			out.append(["engine", "%s stops: no power" % RefitRules.ITEMS[ui.refit().slots[q].item].name, T.DANGER])
	for q: String in a.stops:
		if q != id and q not in b.stops:
			out.append(["engine", "%s runs again" % RefitRules.ITEMS[ui.refit().slots[q].item].name, T.GOOD])
	# people
	for who: String in JOB:
		var more: int = b.need.get(who, 0) - a.need.get(who, 0)
		var f0 := spare(ui, a, who)
		var f1 := spare(ui, b, who)
		if more > 0:
			var there := f0 > f1 or posts(ui, b, who) > posts(ui, a, who)
			out.append(["crew", "Needs %s" % crew_words({who: more}) + (". Free people: %d → %d" % [f0, f1] if f0 != f1 else ": an expert does it too" if there else ": nobody is free"), T.MUTED if there else AMBER])
		elif more < 0:
			out.append(["crew", "%s less" % crew_words({who: -more}) + (". Free people: %d → %d" % [f0, f1] if f0 != f1 else ""), T.GOOD])
	for q: String in b.manned:
		if not b.manned[q] and a.manned[q]:
			out.append(["crew", "%s works at half" % ("It" if q == id else RefitRules.ITEMS[ui.refit().slots[q].item].name), AMBER])
	var f: float = b.fuel - a.fuel
	if absf(f) > 0.01:
		out.append(["fuel", "%s %s Fuel a minute" % ["Burns" if f > 0 else "Saves", K.num(snappedf(absf(f), 0.1))], AMBER if f > 0 else T.GOOD])
	# planes and the hangar
	if a.ship.planes != b.ship.planes:
		out.append(["striker", "Planes ready: %d%% → %d%%" % [roundi(a.ship.planes * 100.0), roundi(b.ship.planes * 100.0)], AMBER if b.ship.planes < a.ship.planes else T.GOOD])
	if a.ship.get("hit", 1.0) != b.ship.get("hit", 1.0):
		out.append(["striker", "Attack planes hit: %d%% → %d%%" % [roundi(a.ship.get("hit", 1.0) * 100.0), roundi(b.ship.get("hit", 1.0) * 100.0)], AMBER if b.ship.get("hit", 1.0) < a.ship.get("hit", 1.0) else T.GOOD])
	if a.ship.build != b.ship.build:
		out.append(["hangar", "Hangar builds: %d%% → %d%%" % [roundi(a.ship.build * 100.0), roundi(b.ship.build * 100.0)], AMBER if b.ship.build < a.ship.build else T.GOOD])
	if a.ship.bay != b.ship.bay:
		out.append(["units", "Room for units: %d → %d" % [a.ship.bay, b.ship.bay], AMBER if b.ship.bay < a.ship.bay else T.GOOD])
	if mark == "gun_radar" and b.ship.flak <= 0.0:
		out.append(["flak", "The ship has no anti-air gun now", AMBER])
	return out


## People of this job who can work and run no equipment. now: from after()
static func spare(ui: Ui, now: Dictionary, who: String) -> int:
	var busy: int = ui.me().crew.people.filter(func(p: Person) -> bool: return p.job == who and now.posts.has(p.id)).size() if ui.me().crew else 0
	return now.fit.get(who, 0) - busy


## Posts of this job that have somebody
static func posts(ui: Ui, now: Dictionary, who: String) -> int:
	var n := 0
	for p: Person in ui.me().crew.people if ui.me().crew else []:
		if p.job == who:
			n += now.posts.get(p.id, []).size()
	return n


## One thing to choose: icon, name, price, one line, and what changes. An upgrade also says what it makes of the ship.
class Choice:
	extends RefCounted
	var own: UiPlace
	var do := ""
	var item := "" ## for the totals: "" = nothing stands there, "-" = no change
	var mark := "" ## the upgrade, for do "mark"
	var n := 0 ## 0: it is there already, a click does nothing
	var small := false ## only the name. What changes is in the tooltip, and in the totals while the pointer is on it
	var card: UiCard
	var name_l: Label
	var icon: Control
	var text: Label
	var bad: Label
	var makes: Label
	var why: Label
	var flow: HFlowContainer
	var cost := {} ## steel, time -> [Label, TextureRect]
	var _flow := "-"

	func build(name: String, ic: String, line: String) -> void:
		var role: String = RefitRules.MARKS[mark].role if mark != "" else ""
		name_l = K.label(name, 18, T.TEXT, "bold")
		icon = K.icon(ic, 30 if not small else 20, T.TEXT) if role == "" else Lamp.make(role, "on", 28)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if not small or role != "" else Control.SIZE_SHRINK_CENTER
		var top := K.row(4, [K.grow(name_l)])
		if role != "" and n == 0:
			top.add_child(K.icon("check", 15, T.TEAL))
			top.add_child(K.label("Chosen", 17, T.TEAL, "bold"))
		elif do in ["build", "repair", "clear", "open", "mark"] and not small:
			var p := RefitRules.price(do, item if mark == "" else mark, own.ui.refit().slots[own.slot], RefitRules.marks(own.ui.sim))
			for g: Array in [["steel", T.ORANGE_HI, p.steel], ["men", T.GOOD, p.men], ["time", T.MUTED, p.time]]:
				if g[2] <= 0.0:
					continue
				var i := K.icon("clock" if g[0] == "time" else g[0], 15, g[1])
				var l := K.label("%d s" % g[2] if g[0] == "time" else "%d" % g[2], 18, T.TEXT if g[0] != "time" else T.MUTED, "num")
				i.tooltip_text = {"steel": "Steel", "men": "Manpower", "time": "Time for 2 engineers"}[g[0]]
				top.add_child(i)
				top.add_child(l)
				top.add_child(K.gap(0, 4))
				cost[g[0]] = l
		elif do == "clear" and small:
			top.add_child(K.label("+%d" % UiPlace.steel_back(own.ui.refit().slots[own.slot]), 18, T.GOOD, "num"))
			top.add_child(K.icon("steel", 15, T.ORANGE_HI))
		text = K.wrap(line, 16, T.MUTED if role == "" else T.GOOD)
		text.visible = line != ""
		makes = K.wrap("", 16, ROLE_COLOR.get(role, T.TEXT), "medium")
		makes.visible = role != ""
		bad = K.wrap("- " + RefitRules.MARKS[mark].bad if role != "" else "", 16, T.DANGER)
		bad.visible = role != ""
		why = K.wrap("", 16, AMBER, "medium")
		for l: Label in [text, makes, bad, why]:
			l.add_theme_constant_override("line_spacing", -2)
		flow = HFlowContainer.new()
		flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 0)
		var row := K.row(12 if not small else 9, [icon, K.grow(K.col(1, [top, makes, text, bad, why, flow]))])
		row.get_child(1).size_flags_vertical = Control.SIZE_SHRINK_CENTER if small else Control.SIZE_FILL
		if own.numbers and n > 0:
			var cap := UiKeyCard.cap(str(n))
			(cap.get_child(0) as PanelContainer).add_theme_stylebox_override("panel", T.box(T.TEXT, Color.TRANSPARENT, 0, Vector2(7, 1)))
			(cap.get_child(0).get_child(0) as Label).add_theme_color_override("font_color", T.BG)
			cap.size_flags_vertical = icon.size_flags_vertical
			row.add_child(cap)
			row.move_child(cap, 0)
		card = UiCard.make(row, func() -> void: own.pick(n - 1), Vector2(12, 7) if role == "" else Vector2(12, 5))
		card.custom_minimum_size.y = T.u(48 if not small else 44)
		card.mouse_entered.connect(func() -> void: own.looked.emit())
		card.mouse_exited.connect(func() -> void: own.sure = false; own.looked.emit())

	## The ship with this choice, for the totals
	func look() -> Dictionary:
		var one: Dictionary = own.ui.refit().slots[own.slot]
		match do:
			"on", "off":
				return {"item": one.item, "hp": one.hp, "off": do == "off", "mark": "-"}
			"mark":
				return {"item": item, "hp": one.hp, "off": not one.on, "mark": mark}
		return {"item": item, "hp": 100.0, "off": false, "mark": "-"}

	## What the ship becomes with this upgrade: "Gun ship: 2 of 3"
	func _role_words() -> String:
		var them := UiPlace.plan(own.ui.refit())
		var before := UiPlace.count(them)
		them[own.slot] = mark
		var after := UiPlace.count(them)
		var role: String = RefitRules.MARKS[mark].role
		var most := RefitRules.ROLE_AT
		var gives: String = RefitRules.ROLES[role].text
		var words := "%s: %d of %d. With %d: %s" % [RefitRules.ROLES[role].name, mini(after[role], most), most, most, gives.substr(0, 1).to_lower() + gives.substr(1)]
		if n > 0 and after[role] >= most and before[role] < most:
			words = "This makes you: %s %d of %d. %s" % [RefitRules.ROLES[role].name, most, most, gives]
		for q: String in before:
			if before[q] >= most and after[q] < most:
				words = "%s. You are not a %s then" % [words.trim_suffix("."), RefitRules.ROLES[q].name.to_lower()]
		return words

	func refresh() -> void:
		var ui := own.ui
		var one: Dictionary = ui.refit().slots[own.slot]
		var no: PackedStringArray = []
		var danger: bool = own.sure and do == "clear" and one.state == "ok"
		if n > 0 and do in ["build", "repair", "clear", "open", "mark"]:
			var what := item if mark == "" else mark
			no = RefitRules.blocks(ui.sim, own.slot, do, what)
			var p := RefitRules.price(do, what, one, RefitRules.marks(ui.sim))
			if cost.has("steel"):
				K.tint(cost.steel, T.TEXT if ui.me().steel >= p.steel else T.DANGER)
			if cost.has("men"):
				K.tint(cost.men, T.TEXT if ui.me().men >= p.men else T.DANGER)
		var free := no.is_empty()
		card.off = not free
		card.selected = n == 0 or own.focus == n - 1
		K.tint(name_l, T.TEXT if free else T.MUTED)
		if mark == "":
			K.tint(icon, T.TEXT if free else T.FAINT)
		else:
			K.put(makes, _role_words())
		why.visible = not free and mark == "" # for an upgrade it is over the cards
		K.put(why, "\n".join(no)) # the reason is one more line: what the thing does stays there
		if do == "clear" and one.state == "ok":
			K.put(name_l, ("Click again" if small else "Click again to remove it") if danger else "Remove")
			K.tint(name_l, T.DANGER if danger else T.TEXT)
			K.put(text, back(ui))
			text.visible = not small
		var list := []
		if do == "build" and RefitRules.count(ui.refit(), item) >= RefitRules.ITEMS[item].max:
			pass # the ship cannot have one more
		elif do in ["build", "repair"] or do == "clear" and one.state == "ok":
			list = UiPlace.changes(ui, own.slot, item)
		elif do in ["on", "off"]:
			list = UiPlace.changes(ui, own.slot, one.item, one.hp, do == "off")
		elif do == "mark" and n > 0 and not small:
			list = UiPlace.changes(ui, own.slot, item, one.hp, not one.on, mark)
		elif do == "clear":
			list = [["steel", back(ui), T.GOOD]]
		var s := str(list)
		if s == _flow:
			return
		_flow = s
		if small:
			if mark == "":
				card.tooltip_text = "\n".join(([back(ui)] if do == "clear" else []) + list.map(func(q: Array) -> String: return q[1]))
			flow.hide()
			return
		K.clear(flow)
		var ways := UiPlace.branches(item) if do == "build" else []
		flow.visible = not list.is_empty() or not ways.is_empty()
		for q: Array in list:
			flow.add_child(K.row(5, [K.icon(q[0], 15, q[2]), K.label(q[1], 16, q[2], "medium")]))
		if not ways.is_empty(): # so that the player can plan
			var h := K.row(5)
			for b: String in ways:
				h.add_child(Lamp.make(RefitRules.MARKS[b].role, "on", 15))
			h.add_child(K.label("Can be upgraded: " + " or ".join(ways.map(func(b: String) -> String: return UiPlace.short_role(RefitRules.MARKS[b].role))), 16, T.TEXT))
			flow.add_child(h)

	## What the player gets when the place is cleared
	func back(ui: Ui) -> String:
		var one: Dictionary = ui.refit().slots[own.slot]
		var n_ := UiPlace.steel_back(one)
		if one.state != "ok":
			return "+%d Steel" % n_
		var gone := UiPlace.loses(ui, own.slot)
		return "You get %d Steel back. The rest is lost." % n_ + (" Also: " + gone if gone != "" else "")


static func steel_back(one: Dictionary) -> int:
	return int(RefitRules.scrap(one))


## A lamp in the colour of a role. on: the upgrade is there. work: it comes. free: nothing.
class Lamp:
	extends Control
	var role := ""
	var how := "free"

	static func make(r: String, h: String, px: float) -> Lamp:
		var l := Lamp.new()
		px = roundf(px * maxf(1.0, T.k))
		l.custom_minimum_size = Vector2(px, px)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = MOUSE_FILTER_PASS
		l.put(r, h)
		return l

	func put(r: String, h: String) -> void:
		if r != role or h != how:
			role = r
			how = h
			queue_redraw()

	func _draw() -> void:
		var px := custom_minimum_size.x
		var c: Color = ROLE_COLOR.get(role, T.FAINT)
		var box := T.box(c if how == "on" else Color(T.BG, 0.6), c if how != "free" else T.FAINT, 0 if how == "on" else 2, Vector2.ZERO, int(px * 0.25))
		draw_style_box(box, Rect2((size - custom_minimum_size) / 2.0, custom_minimum_size))
		if role != "" and px >= 14.0:
			UiDraw.icon(self, size / 2.0, ROLE_ICON[role], roundf(px * 0.68), T.BG if how == "on" else c)


## At the bottom edge of a list that is longer than its panel: there is more.
class More:
	extends Control
	var list: ScrollContainer

	## The list with this sign over it
	static func over(s: ScrollContainer) -> Control:
		var box := MarginContainer.new()
		box.mouse_filter = MOUSE_FILTER_IGNORE
		box.size_flags_vertical = SIZE_EXPAND_FILL
		var m := More.new()
		m.list = s
		m.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_child(s)
		box.add_child(m)
		var bar := s.get_v_scroll_bar()
		bar.changed.connect(m.queue_redraw)
		bar.value_changed.connect(func(_v: float) -> void: m.queue_redraw())
		return box

	func _draw() -> void:
		var bar := list.get_v_scroll_bar()
		if bar.max_value - bar.page - bar.value < 12.0:
			return
		var h := T.u(22.0)
		var c := T.BG
		draw_polygon([Vector2(0, size.y - h * 1.6), Vector2(size.x, size.y - h * 1.6), Vector2(size.x, size.y - h), Vector2(0, size.y - h)], [Color(c, 0.0), Color(c, 0.0), c, c])
		draw_rect(Rect2(0, size.y - h, size.x, h), c)
		UiDraw.text(self, Vector2(size.x / 2.0, size.y - h * 0.45), "More below", 16, T.TEAL, "bold", 0.5)
