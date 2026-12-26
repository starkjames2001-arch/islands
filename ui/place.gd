class_name UiPlace
extends VBoxContainer
## One place of the ship: what stands there and how it is, or what fits, with prices and with what changes on the ship before you pay.
## The Ship station shows it at the right. UiBuild shows the same over the view when the player stands at the place.

signal looked ## the pointer or the keys touch another choice

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const AMBER := Color("e8c25a")
const KIND := {"room": "room", "bay": "bay", "engine": "bed", "gun": "ring", "mount": "mount", "hull": "hull"} ## the icon of an empty place
const STATE := {"empty": "Free", "junk": "Rests", "locked": "Locked", "wreck": "Wreck"}
const STATE_ICON := {"empty": "free", "junk": "rests", "locked": "lock", "wreck": "wreck"}
const JOB := {"engineer": "engineer", "gunner": "gunner", "deck": "deck hand", "pilot": "pilot", "soldier": "soldier"}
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
			sub.text = "Full of rests"
			_choice("clear", "", "Clear the rests", "rests", "Old things and scrap lie here. You get some Steel." if one.get("find", "") == "" else "Between the scrap lie %s." % {"tools": "steel plates", "spares": "crates with spare parts", "drums": "full fuel drums"}.get(one.find, "useful things"))
			_later()
		"locked":
			sub.text = "The door is stuck"
			_choice("open", "", "Open the door", "lock", "Nobody knows what is behind it.")
			_later()
		"wreck":
			sub.text = "%s: destroyed" % d.name
			K.tint(sub, T.DANGER)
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
	add_child(K.wrap(d.text, 17, T.TEXT))
	add_child(K.row(12, [bar, hp]))
	add_child(how)
	_live.append(func() -> void:
		bar.put(one.hp / 100.0, K.hp_color(one.hp / 100.0))
		K.put(hp, "Health %d%%" % ceili(one.hp))
		var w := works(ui, slot)
		K.put(how, w[0])
		K.tint(how, w[1]))
	var takes := HFlowContainer.new()
	takes.add_theme_constant_override("h_separation", 14)
	takes.add_theme_constant_override("v_separation", 4)
	for t: Array in _takes(d):
		takes.add_child(K.row(5, [K.icon(t[0], 16, T.FAINT), K.label(t[1], 16, T.MUTED)]))
	add_child(takes)
	add_child(K.gap(2))
	if d.power != 0 or not d.crew.is_empty() or d.fuel > 0.0:
		_choice("off" if one.on else "on", "-", "Switch off" if one.on else "Switch on", "power",
			"It takes nothing while it is off." if one.on else "It works again at once.")
	_choice("clear", "", "Remove", "close", "")


## [words, colour]: does the thing in this place work?
static func works(ui: Ui, id: String) -> Array:
	var one: Dictionary = ui.refit().slots[id]
	var d: Dictionary = RefitRules.ITEMS[one.item]
	if not one.on:
		return ["Switched off", T.FAINT]
	if one.get("stop", "") == "fuel":
		return ["Stopped: no Fuel", T.DANGER]
	if one.get("stop", "") != "":
		return ["Stopped: not enough power", T.DANGER]
	if not one.get("manned", true):
		return ["Works at half: it needs %s" % crew_words(d.crew), AMBER]
	if one.hp < 99.0:
		return ["Damaged. The engineers repair it", AMBER]
	return ["It works", T.GOOD]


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
	_choice("cancel", "-", "Cancel", "close", "You get the goods back that are not used yet." if j.steel > 0.0 or j.parts > 0.0 else "")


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
static func changes(ui: Ui, id: String, item: String) -> Array:
	var a := RefitRules.stats(ui.sim)
	var b := RefitRules.stats(ui.sim, id, item)
	var out := []
	var d := int(roundf(b.weight - a.weight))
	if d != 0:
		out.append(["weight", "%s%d t" % ["+" if d > 0 else "-", absi(d)], T.MUTED])
	var s0 := roundi(a.speed * 100.0)
	var s1 := roundi(b.speed * 100.0)
	if s0 != s1:
		out.append(["speed", "Speed %d%% → %d%%" % [s0, s1], T.DANGER if s1 < s0 else T.GOOD])
	var u0 := ui.power_used(a)
	var u1 := ui.power_used(b)
	if u0 != u1 or a.power != b.power:
		var good: bool = u1 - u0 < b.power - a.power
		out.append(["engine", "Power %d → %d of %d" % [u0, u1, b.power] if a.power == b.power else "Power %d of %d → %d of %d" % [u0, a.power, u1, b.power], T.DANGER if u1 > b.power else T.GOOD if good else T.TEXT])
	for who: String in JOB:
		var more: int = b.crew.get(who, 0) - a.crew.get(who, 0)
		if more != 0:
			var few: bool = more > 0 and b.crew[who] > ui.people(who)
			out.append(["crew", crew_words({who: absi(more)}) + (" free again" if more < 0 else " too few" if few else ""), T.DANGER if few else T.TEXT if more > 0 else T.GOOD])
	var f: float = b.fuel - a.fuel
	if absf(f) > 0.01:
		out.append(["fuel", "%s%s Fuel a minute" % ["-" if f > 0 else "+", K.num(absf(f))], AMBER if f > 0 else T.GOOD])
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
	var words := ""
	var why: Label
	var flow: HFlowContainer
	var cost := {} ## steel, parts, time -> [Label, TextureRect]
	var _flow := "-"

	func build(name: String, ic: String, line: String) -> void:
		words = line
		name_l = K.label(name, 18, T.TEXT, "bold")
		icon = K.icon(ic, 30, T.TEXT)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var top := K.row(4, [K.grow(name_l)])
		if do in ["build", "repair", "clear", "open"]:
			var p := RefitRules.price(do, item)
			for g: Array in [["steel", T.TEXT, p.steel], ["parts", T.ORANGE_HI, p.parts], ["time", T.MUTED, p.time]]:
				if g[2] <= 0.0:
					continue
				var i := K.icon("clock" if g[0] == "time" else g[0], 15, g[1])
				var l := K.label("%d s" % g[2] if g[0] == "time" else "%d" % g[2], 18, T.TEXT if g[0] != "time" else T.MUTED, "num")
				i.tooltip_text = {"steel": "Steel", "parts": "Parts", "time": "Time for 2 engineers"}[g[0]]
				top.add_child(i)
				top.add_child(l)
				top.add_child(K.gap(0, 4))
				cost[g[0]] = l
		text = K.wrap(line, 16)
		text.add_theme_constant_override("line_spacing", -2)
		text.visible = line != ""
		why = K.label("", 16, T.DANGER, "medium")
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
		var no := ""
		var danger: bool = own.sure and do == "clear" and ui.refit().slots[own.slot].state == "ok"
		if do in ["build", "repair", "clear", "open"]:
			no = RefitRules.can(ui.sim, own.slot, do, item)
			if cost.has("steel"):
				K.tint(cost.steel, T.TEXT if ui.refit().steel >= RefitRules.price(do, item).steel else T.DANGER)
			if cost.has("parts"):
				K.tint(cost.parts, T.TEXT if ui.me().parts >= RefitRules.price(do, item).parts else T.DANGER)
		var goods := no.begins_with("Not enough")
		card.off = no != ""
		card.selected = own.focus == n - 1
		K.tint(name_l, T.TEXT if no == "" else T.MUTED)
		K.tint(icon, T.TEXT if no == "" else T.FAINT)
		why.visible = no != ""
		K.put(why, no)
		K.tint(why, T.DANGER if goods else AMBER)
		if do == "clear" and ui.refit().slots[own.slot].state == "ok":
			K.put(name_l, "Click again to remove it" if danger else "Remove")
			K.tint(name_l, T.DANGER if danger else T.TEXT)
			K.put(text, back(ui))
			text.visible = true
		else:
			text.visible = words != "" and (no == "" or goods and item == "")
		var list := []
		if (no == "" or goods) and do in ["build", "repair"] or do == "clear" and ui.refit().slots[own.slot].state == "ok":
			list = UiPlace.changes(ui, own.slot, item)
		if do == "clear" and ui.refit().slots[own.slot].state != "ok":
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
