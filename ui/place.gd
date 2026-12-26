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
const WORK := {"build": "Builds: %s", "repair": "Repairs: %s", "clear": "Clears the place", "open": "Opens the door"}

var ui: Ui
var slot := ""
var numbers := false ## each choice shows a number key
var focus := -1 ## the choice of the keys, or -1
var rows: Array[Choice] = []
var sure := false ## the next click on Remove does it
var _key := "-"
var _live: Array[Callable] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)


func open(id: String) -> void:
	if id != slot:
		slot = id
		focus = -1
		sure = false
	refresh()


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


## The item that the pointer or the keys touch now, as {item} for the totals. Empty: none.
func look() -> Dictionary:
	for c in rows:
		if c.card.hot and c.item != "-":
			return {"item": c.item}
	if focus >= 0 and focus < rows.size() and rows[focus].item != "-":
		return {"item": rows[focus].item}
	return {}


func refresh() -> void:
	var r := ui.refit()
	if r == null or not r.slots.has(slot):
		return
	var one: Dictionary = r.slots[slot]
	var j := job(r, slot)
	var key := "%s %s %s %s %s" % [slot, one.state, one.item, j.get("do", ""), one.on]
	if key != _key:
		_key = key
		_fill(one, j)
	for f in _live:
		f.call()
	for c in rows:
		c.refresh()


func _fill(one: Dictionary, j: Dictionary) -> void:
	_live.clear()
	rows.clear()
	sure = false
	focus = -1
	K.clear(self)
	var d: Dictionary = RefitRules.ITEMS.get(one.item, {})
	var icon: String = one.item if one.item != "" else KIND[RefitRules.SLOTS[slot].kind]
	var sub := K.label("", 16, T.MUTED)
	add_child(K.row(12, [K.icon(icon, 32, T.ORANGE_HI), K.grow(K.col(-2, [K.label(title(slot), 24, T.TEXT, "title"), sub]))]))
	if not j.is_empty():
		sub.text = WORK[j.do] % d.get("name", "").to_lower() if "%" in WORK[j.do] else WORK[j.do]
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
			K.put(sub, d.name)
			_thing(one, d)


# ---------- a thing that stands here ----------

func _thing(one: Dictionary, d: Dictionary) -> void:
	var bar := UiBar.make(8)
	var hp := K.label("", 17, T.TEXT, "num")
	var how := K.label("", 17, T.TEXT, "bold")
	var why := K.wrap("", 16, T.TEXT)
	why.add_theme_constant_override("line_spacing", -2)
	var help := K.button("Open Power", "engine", "", func() -> void: ui.station.emit(RefitRules.problem(ui.sim, slot).get("go", "crew")))
	add_child(K.wrap(d.text, 17, T.TEXT))
	add_child(K.row(12, [bar, hp]))
	add_child(K.col(2, [how, why]))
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
	var takes := HFlowContainer.new()
	takes.add_theme_constant_override("h_separation", 14)
	takes.add_theme_constant_override("v_separation", 4)
	for t: Array in _takes(d):
		takes.add_child(K.row(5, [K.icon(t[0], 16, T.FAINT), K.label(t[1], 16, T.MUTED)]))
	add_child(takes)
	add_child(K.gap(2))
	if d.power != 0 or not d.crew.is_empty() or d.fuel > 0.0:
		_choice("off" if one.on else "on", "-", "Switch off" if one.on else "Switch on", "power",
			"It takes no power, people and Fuel while it is off." if one.on else "")
	_choice("clear", "", "Remove", "close", "")


## [words, colour]: does the thing in this place work?
static func works(ui: Ui, id: String) -> Array:
	var bad := RefitRules.problem(ui.sim, id)
	if bad.is_empty():
		return ["It works", T.GOOD]
	return [bad.text, T.FAINT if not ui.refit().slots[id].on else T.DANGER if bad.bad == 2 else AMBER]


static func crew_words(crew: Dictionary) -> String:
	var l: PackedStringArray = []
	for who: String in crew:
		l.append("%d %s%s" % [crew[who], JOB[who], "s" if crew[who] > 1 else ""])
	return ", ".join(l)


func _takes(d: Dictionary) -> Array:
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
		K.put(left, "%d%%" % int(j.done * 100.0))
		K.put(text, "The engineers work on it" if at == 0 else "It waits. %d before it" % at))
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
			g.add_child(K.grow(K.row(8, [K.icon(item, 20, T.FAINT), K.label(RefitRules.ITEMS[item].name, 17, T.MUTED)])))
	add_child(g)


# ---------- choices ----------

func _choice(do: String, item: String, name := "", icon := "", text := "") -> void:
	var c := Choice.new()
	c.own = self
	c.do = do
	c.item = item
	c.n = rows.size() + 1
	c.build(name if name != "" else RefitRules.ITEMS[item].name, icon if icon != "" else item, text if name != "" else RefitRules.ITEMS[item].text)
	rows.append(c)
	add_child(c.card)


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
		var up := get_parent() as ScrollContainer
		if up:
			up.ensure_control_visible(rows[focus].card)
	looked.emit()


# ---------- what changes ----------

## [icon, words, colour]: what the ship is like when this stands in the place. item "": nothing stands there.
## off: it stands there, but it is switched off. Red: something stops.
static func changes(ui: Ui, id: String, item: String, hp := 100.0, off := false) -> Array:
	var s := ui.sim as Sim
	var a := RefitRules.after(s)
	var b := RefitRules.after(s, id, item, hp, off)
	var out := []
	var comes := item != "" and not off
	# weight, and what it does to the speed
	var top := func(rate: float) -> int: return RefitRules.number(s, "engine", rate)
	var t0: int = top.call(a.rate.engine)
	var heavy := clampf(a.lift / maxf(b.weight, 1.0), RefitRules.SLOWEST, 1.0)
	var tw: int = top.call(a.rate.engine / a.speed * heavy) # with the new weight, then with the new engine too
	var t1: int = top.call(a.rate.engine / a.speed * b.speed)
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
	var need: int = maxi(0, RefitRules.ITEMS[item].power) if comes else 0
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
		if more > 0:
			var free: int = maxi(0, b.fit.get(who, 0) - b.need[who] + more)
			out.append(["crew", "Needs %s: %d of %d %s free" % [crew_words({who: more}), free, ui.people(who), "is" if free == 1 else "are"], T.MUTED if free >= more else AMBER])
		elif more < 0:
			out.append(["crew", "%s free again" % crew_words({who: -more}), T.GOOD])
	for q: String in b.manned:
		if not b.manned[q] and a.manned[q]:
			out.append(["crew", "%s works at half" % ("It" if q == id else RefitRules.ITEMS[ui.refit().slots[q].item].name), AMBER])
	var f: float = b.fuel - a.fuel
	if absf(f) > 0.01:
		out.append(["fuel", "%s %s Fuel a minute" % ["Burns" if f > 0 else "Saves", K.num(absf(f))], AMBER if f > 0 else T.GOOD])
	return out


## One thing to choose: icon, name, price, one line, and what changes.
class Choice:
	extends RefCounted
	var own: UiPlace
	var do := ""
	var item := "" ## for the totals: "" = nothing stands there, "-" = no change
	var n := 0
	var card: UiCard
	var name_l: Label
	var icon: TextureRect
	var text: Label
	var why: Label
	var flow: HFlowContainer
	var cost := {} ## steel, time -> [Label, TextureRect]
	var _flow := "-"

	func build(name: String, ic: String, line: String) -> void:
		name_l = K.label(name, 18, T.TEXT, "bold")
		icon = K.icon(ic, 30, T.TEXT)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var top := K.row(4, [K.grow(name_l)])
		if do in ["build", "repair", "clear", "open"]:
			var p := RefitRules.price(do, item)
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
		text = K.wrap(line, 16)
		text.add_theme_constant_override("line_spacing", -2)
		text.visible = line != ""
		why = K.wrap("", 16, AMBER, "medium")
		why.add_theme_constant_override("line_spacing", -2)
		flow = HFlowContainer.new()
		flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flow.add_theme_constant_override("h_separation", 12)
		flow.add_theme_constant_override("v_separation", 0)
		var row := K.row(12, [icon, K.grow(K.col(1, [top, text, why, flow]))])
		if own.numbers:
			var cap := UiKeyCard.cap(str(n))
			(cap.get_child(0) as PanelContainer).add_theme_stylebox_override("panel", T.box(T.TEXT, Color.TRANSPARENT, 0, Vector2(7, 1)))
			(cap.get_child(0).get_child(0) as Label).add_theme_color_override("font_color", T.BG)
			cap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(cap)
			row.move_child(cap, 0)
		card = UiCard.make(row, func() -> void: own.pick(n - 1), Vector2(12, 7))
		card.custom_minimum_size.y = T.u(48)
		card.mouse_entered.connect(func() -> void: own.looked.emit())
		card.mouse_exited.connect(func() -> void: own.sure = false; own.looked.emit())

	func refresh() -> void:
		var ui := own.ui
		var one: Dictionary = ui.refit().slots[own.slot]
		var no: PackedStringArray = []
		var danger: bool = own.sure and do == "clear" and one.state == "ok"
		if do in ["build", "repair", "clear", "open"]:
			no = RefitRules.blocks(ui.sim, own.slot, do, item)
			if cost.has("steel"):
				K.tint(cost.steel, T.TEXT if ui.me().steel >= RefitRules.price(do, item).steel else T.DANGER)
			if cost.has("men"):
				K.tint(cost.men, T.TEXT if ui.me().men >= RefitRules.price(do, item).men else T.DANGER)
		var free := no.is_empty()
		card.off = not free
		card.selected = own.focus == n - 1
		K.tint(name_l, T.TEXT if free else T.MUTED)
		K.tint(icon, T.TEXT if free else T.FAINT)
		why.visible = not free
		K.put(why, "\n".join(no)) # the reason is one more line: what the thing does stays there
		if do == "clear" and one.state == "ok":
			K.put(name_l, "Click again to remove it" if danger else "Remove")
			K.tint(name_l, T.DANGER if danger else T.TEXT)
			K.put(text, back(ui))
			text.visible = true
		var list := []
		if do == "build" and RefitRules.count(ui.refit(), item) >= RefitRules.ITEMS[item].max:
			pass # the ship cannot have one more
		elif do in ["build", "repair"] or do == "clear" and one.state == "ok":
			list = UiPlace.changes(ui, own.slot, item)
		elif do in ["on", "off"]:
			list = UiPlace.changes(ui, own.slot, one.item, one.hp, do == "off")
		elif do == "clear":
			list = [["steel", back(ui), T.GOOD]]
		var s := str(list)
		if s != _flow:
			_flow = s
			K.clear(flow)
			flow.visible = not list.is_empty()
			for q: Array in list:
				flow.add_child(K.row(5, [K.icon(q[0], 15, q[2]), K.label(q[1], 16, q[2], "medium")]))

	## What the player gets when the place is cleared
	func back(ui: Ui) -> String:
		var one: Dictionary = ui.refit().slots[own.slot]
		var n_ := UiPlace.steel_back(one)
		return "+%d Steel" % n_ if one.state != "ok" else "You get %d Steel back. The rest is lost." % n_


static func steel_back(one: Dictionary) -> int:
	if one.item == "":
		return int(RefitRules.CLEAR.steel)
	return int(floorf(RefitRules.ITEMS[one.item].steel * (0.6 if one.state == "ok" else 0.3)))
