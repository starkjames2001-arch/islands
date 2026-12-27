class_name UiShip
extends Control
## The Ship station: the ship cut open from the side with its 12 places, the choice for one place at the right,
## what the whole ship can carry under it, and the work that waits at the bottom.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const AMBER := Color("e8c25a")
## The cards over and under the ship, from the stern to the bow. The keys move in the same two rows. Left things are over the right ones.
const ROWS := [["port_room", "roof_mount", "aft_port", "fore_port", "deck_mount", "bow_gun"], ["engine", "star_room", "aft_star", "fore_star", "hull", "bow_mount"]]
const TOTALS := [["weight", "Weight"], ["engine", "Power"], ["crew", "People"], ["fuel", "Fuel used"]]
const TROUBLES := 2 ## so many problems have a line at the right. The others are only counted

var ui: Ui
var left: PanelContainer
var right: PanelContainer
var wait: PanelContainer
var cut: Cut
var place_ui: UiPlace
var totals := {} ## key -> [Label, UiBar or null, Label with the words under it]
var lamps: Array[UiPlace.Lamp] = [] ## one for each upgrade that the ship can carry
var badge: UiCard
var role: Label ## what the ship is
var gives: Label ## what that does, or how to get it
var roles: Roles ## what the roles do. A click on the badge opens it
var wrong: VBoxContainer ## the worst problems of the ship. A click opens the place or the station that helps
var _wrong := "-"
var chips: HBoxContainer
var cards := {} ## place -> Spot
var slot := "port_room"
var _queue := "-"


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	left = K.panel(Vector2(16, 10))
	right = K.panel(Vector2(16, 14))
	wait = K.panel(Vector2(10, 0))
	for p in [left, right, wait]:
		add_child(p)
	left.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	right.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	wait.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	cut = Cut.new()
	cut.own = self
	cut.size_flags_vertical = SIZE_EXPAND_FILL
	for line: Array in ROWS:
		for id: String in line:
			var c := Spot.new()
			c.own = self
			c.slot = id
			cards[id] = c
			cut.add_child(c)
	var sums := K.row(24)
	for t: Array in TOTALS:
		sums.add_child(_total(t[0], t[1]))
	left.add_child(K.col(8, [_badge(), cut, K.line(), sums]))
	place_ui = UiPlace.new()
	place_ui.ui = ui
	place_ui.looked.connect(_sums)
	wrong = K.col(6)
	right.add_child(UiPlace.More.over(K.scroll(K.col(6, [wrong, place_ui]))))
	chips = K.row(6)
	wait.add_child(chips)
	roles = Roles.new()
	roles.own = self
	add_child(roles)
	visibility_changed.connect(func() -> void:
		if not visible:
			roles.hide())
	place()


func _draw() -> void: # the console behind has large words: only a glow of it remains
	draw_rect(Rect2(Vector2.ZERO, size), Color(T.BG, T.COVER))


func place() -> void:
	var wide := 446.0 * maxf(1.0, 1.0 + (T.k - 1.0) * 0.5)
	var low := -T.EDGE - ui.strip.height() - 8.0
	right.offset_right = -T.EDGE
	right.offset_left = -T.EDGE - wide
	left.offset_left = T.EDGE
	left.offset_right = right.offset_left - 10.0
	for p in [left, right]:
		p.offset_top = T.u(T.TOP) + 50.0 # room for the line with the goal or the danger
		p.offset_bottom = low
	wait.offset_left = T.EDGE
	wait.offset_right = -T.EDGE - ui.strip.width() - 10.0
	wait.offset_bottom = -T.EDGE
	wait.offset_top = -T.EDGE - ui.strip.height()


## Four lamps for the upgrades, and the role that they make. A click says what the roles do.
func _badge() -> Control:
	var h := K.row(6)
	for i in RefitRules.MARKS_MAX:
		lamps.append(UiPlace.Lamp.make("", "free", 22))
		h.add_child(lamps[-1])
	role = K.label("", 18, T.TEXT, "bold")
	gives = K.label("", 16, T.MUTED)
	for l: Label in [role, gives]:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(K.gap(0, 4))
	h.add_child(K.grow(K.col(-4, [role, gives])))
	h.add_child(K.label("Roles", 17, T.TEAL, "bold"))
	badge = UiCard.make(h, func() -> void:
		ui.sound.emit("click")
		roles.open(), Vector2(8, 3))
	return badge


func _role() -> void:
	var r := ui.refit()
	var them := UiPlace.plan(r)
	var i := 0
	for want: String in UiPlace.ROLE_COLOR: # the same colours stand together
		for id: String in them:
			var d: Dictionary = RefitRules.MARKS[them[id]]
			if d.role == want and i < lamps.size():
				var there: bool = r.slots[id].get("mark", "") == them[id] and UiPlace.job(r, id).get("do", "") != "mark"
				lamps[i].put(want, "on" if there else "work")
				lamps[i].tooltip_text = "%s: %s%s" % [UiPlace.title(id), d.name, "" if there else ", in work"]
				i += 1
	for q in range(i, lamps.size()):
		lamps[q].put("", "free")
		lamps[q].tooltip_text = "Free: one more upgrade"
	var words := role_words(ui)
	K.put(role, words[0])
	K.put(gives, words[1])
	K.tint(role, words[2])
	badge.tooltip_text = "%s\n%s\nClick: what the three roles do" % [words[0], words[1]]


## [what the ship is, what that does or how to get it, colour]. Only upgrades that work count.
static func role_words(u: Ui) -> Array:
	var now := RefitRules.role(u.sim)
	var part := RefitRules.role_part(u.sim)
	var hopeless := "No full role possible: change one upgrade for %d Steel" % RefitRules.MARK_SWAP.steel if RefitRules.role_hopeless(u.sim) else ""
	if now == "" or part <= 0.0:
		return ["No role yet", hopeless if hopeless != "" else "%d upgrades of one colour make half a role, %d a full one" % [UiPlace.HALF, RefitRules.ROLE_AT], T.TEXT]
	var d: Dictionary = RefitRules.ROLES[now]
	if part >= 1.0:
		return [d.name.to_upper(), d.text, UiPlace.ROLE_COLOR[now]]
	if hopeless != "":
		return ["HALF A %s" % d.name.to_upper(), hopeless, UiPlace.ROLE_COLOR[now]]
	return ["HALF A %s. %d more for the full role" % [d.name.to_upper(), RefitRules.ROLE_AT - UiPlace.HALF], d.half, UiPlace.ROLE_COLOR[now]]


func _total(key: String, name: String) -> Control:
	var v := K.label("", 21, T.TEXT, "num")
	var bar: UiBar = UiBar.make(5) if key in ["weight", "engine"] else null
	var under := K.wrap("", 16)
	under.add_theme_constant_override("line_spacing", -3)
	under.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	under.custom_minimum_size.y = T.u(40) # two lines: the ship does not jump when the words change
	var c := K.grow(K.col(2, [K.row(6, [K.icon(key, 15, T.FAINT), K.label(name, 16, T.MUTED)]), v]))
	c.add_child(bar if bar else K.gap(5))
	c.add_child(under)
	c.size_flags_stretch_ratio = 0.8 if key == "fuel" else 1.1
	totals[key] = [v, bar, under]
	return c


func open(id: String) -> void:
	slot = id
	refresh()


func refresh() -> void:
	if ui.refit() == null:
		return
	place_ui.open(slot)
	for id: String in cards:
		cards[id].refresh()
	_role()
	roles.refresh()
	_problems()
	_sums()
	_wait()
	cut.look()


## The worst problems, without the one of the place that is open: its panel says it already.
func _problems() -> void:
	var list := RefitRules.problems(ui.sim).filter(func(p: Dictionary) -> bool: return p.bad > 0 and (p.slot != slot or p.slot == ""))
	var one: Dictionary = ui.refit().slots[slot]
	var short: bool = one.state == "ok" and not UiPlace.branches(one.item).is_empty() # the two upgrades need the room
	var key := str(list.map(func(p: Dictionary) -> Array: return [p.text, p.cure])) + str(short)
	if key == _wrong:
		return
	_wrong = key
	K.clear(wrong)
	wrong.visible = not list.is_empty()
	if list.is_empty():
		return
	if short:
		var go := func() -> void:
			ui.sound.emit("click")
			_go(list[0])
		var c: Color = T.DANGER if list[0].bad == 2 else AMBER
		var l := K.label(list[0].text, 17, c, "medium")
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var card := UiCard.make(K.row(10, [K.icon("warning", 18, c), K.grow(l), K.label("%d more" % (list.size() - 1) if list.size() > 1 else "", 16, T.MUTED)]), go, Vector2(10, 3))
		card.tooltip_text = "\n".join(list.map(func(p: Dictionary) -> String: return "%s. %s" % [p.text, p.cure]))
		wrong.add_child(card)
		return
	wrong.add_child(K.heading("Problems", K.row(0, [K.label("%d more" % (list.size() - TROUBLES), 16, T.MUTED), K.gap(0, 8)]) if list.size() > TROUBLES else null))
	for p: Dictionary in list.slice(0, TROUBLES):
		var c: Color = T.DANGER if p.bad == 2 else AMBER
		var cure := K.wrap(p.cure, 16)
		cure.add_theme_constant_override("line_spacing", -2)
		var card := UiCard.make(K.row(10, [K.icon("warning", 18, c), K.grow(K.col(-1, [K.label(p.text, 17, c, "medium"), cure]))]), func() -> void:
			ui.sound.emit("click")
			_go(p), Vector2(10, 4))
		card.tooltip_text = p.effect
		wrong.add_child(card)
	wrong.add_child(K.gap(2))
	wrong.add_child(K.line())


## To the station or the place that helps
func _go(p: Dictionary) -> void:
	if p.go in UiPlace.GO:
		ui.station.emit(p.go)
	elif p.slot != "":
		place_ui.leave_list()
		open(p.slot)


## The numbers of the ship. While the player looks at a choice: how they would be with it.
func _sums() -> void:
	if ui.refit() == null:
		return
	var s := ui.sim as Sim
	var a := RefitRules.after(s)
	var l := place_ui.look()
	var b := RefitRules.after(s, slot, l.item, l.hp, l.off, l.mark) if not l.is_empty() else a
	var over: bool = b.weight > b.lift
	_total_is("weight", "%d of %d t" % [b.weight, b.lift], b.weight / maxf(1.0, b.lift), AMBER if over else T.GOOD, _weight_words(s, b, l), a.weight != b.weight or a.lift != b.lift, over)
	var in_use: int = b.power - b.free
	var who: PackedStringArray = []
	for key in UiEngine.KEYS:
		who.append("%s %d" % [Rules.SYSTEMS[key].name, b.sys[key]])
	who.append("Equipment %d" % b.gear)
	_total_is("engine", "%d of %d" % [in_use, b.power], float(in_use) / maxf(1.0, b.power), T.ORANGE, ", ".join(who), a.sys != b.sys or a.gear != b.gear or a.power != b.power, false)
	var free: PackedStringArray = []
	var few := 0
	var sum := 0
	for job: String in b.need:
		sum += b.need[job]
		few += maxi(0, b.need[job] - UiPlace.posts(ui, b, job))
	for job: String in ["engineer", "gunner", "deck"]:
		free.append(UiPlace.crew_words({job: UiPlace.spare(ui, b, job)}))
	_total_is("crew", "%d of %d jobs" % [sum - few, sum] if sum > 0 else "No jobs yet", 0.0, T.GOOD, "Free: " + ", ".join(free), a.need != b.need or a.posts.size() != b.posts.size(), few > 0)
	var burns: PackedStringArray = []
	var saves := false
	for id: String in RefitRules.SLOTS:
		var one: Dictionary = ui.refit().slots[id]
		var here: bool = id == slot and not l.is_empty()
		var item: String = ("" if l.off else l.item) if here else one.item if one.state == "ok" and one.on else ""
		if item == "":
			continue
		var up: String = RefitRules._mark_for(s, id, item, l.mark) if here else one.mark
		var f := RefitRules._num("fuel", item, up)
		saves = saves or up == "ship_tanks"
		if f > 0.0:
			burns.append("%s %s" % [RefitRules.MARKS[up].name if up != "" else RefitRules.ITEMS[item].name, K.num(f)])
	if saves and burns.size():
		burns.append("less with ship tanks")
	_total_is("fuel", "%s a minute" % K.num(snappedf(b.fuel, 0.1)), 0.0, T.GOOD, ", ".join(burns) if burns.size() else "Nothing burns Fuel", absf(a.fuel - b.fuel) > 0.01, false)


## l: the choice under the pointer. A damaged engine pushes less: it is said, or nobody knows where the limit comes from.
func _weight_words(s: Sim, now: Dictionary, l: Dictionary) -> String:
	var one: Dictionary = ui.refit().slots.engine
	var hurt: bool = one.state == "ok" and one.on and one.stop == "" and one.hp < 99.0 and (slot != "engine" or l.is_empty() or l.hp < 99.0 and not l.off)
	if not hurt:
		return RefitRules.weight_words(s, now)
	if now.weight <= now.lift:
		return "%d t free (engine damaged)" % floori(now.lift - now.weight)
	return "%d t too heavy (engine damaged): %d of %d kn" % [ceili(now.weight - now.lift), RefitRules.number(s, "engine", now.rate.engine), RefitRules.number(s, "engine", now.rate.engine / now.speed)]


func _total_is(key: String, words: String, k: float, color: Color, under: String, changed: bool, bad: bool) -> void:
	K.put(totals[key][0], words)
	K.tint(totals[key][0], AMBER if bad else T.TEAL if changed else T.TEXT)
	K.put(totals[key][2], under)
	if totals[key][1]:
		totals[key][1].put(k, color)


## The queue. The first job is in work. A click on another one makes it the first, the cross takes it away.
func _wait() -> void:
	var r := ui.refit()
	var key := ",".join(r.queue.map(func(j: Dictionary) -> String: return j.slot + j.do))
	var lost := ""
	for id: String in r.slots:
		if r.slots[id].state == "wreck" and lost == "":
			lost = id
	if r.queue.is_empty():
		key = "%s %s" % [lost, r.mend]
	if key != _queue:
		_queue = key
		K.clear(chips)
		if r.queue.is_empty():
			if lost != "":
				var c := UiCard.make(K.row(9, [K.icon("wreck", 20, T.DANGER), K.label("The %s is destroyed. Choose it to repair" % RefitRules.ITEMS[r.slots[lost].item].name.to_lower(), 17, T.TEXT)]), func() -> void:
					ui.sound.emit("click")
					place_ui.leave_list()
					open(lost), Vector2(10, 0))
				c.size_flags_vertical = SIZE_SHRINK_CENTER
				chips.add_child(c)
			else:
				var words := "The engineers have nothing to build. Choose a place"
				if r.mend != "":
					words = "The engineers repair the %s" % RefitRules.ITEMS[r.slots[r.mend].item].name.to_lower()
				chips.add_child(K.row(9, [K.icon("repair", 20, T.FAINT), K.label(words, 17, T.MUTED)]))
		for i in r.queue.size():
			chips.add_child(_chip(r.queue[i], i))
		if r.queue.size() in range(1, 4): # one chip is not as wide as the whole line
			var free := K.grow(K.gap())
			free.size_flags_stretch_ratio = 4 - r.queue.size()
			chips.add_child(free)
	if r.queue.size() and chips.get_child_count():
		var c := chips.get_child(0)
		if c.has_meta("bar"):
			c.get_meta("bar").put(r.queue[0].done)


func _chip(j: Dictionary, i: int) -> Control:
	var icon: String = RefitRules.MARKS[j.item].item if j.do == "mark" else j.item if j.item != "" else "rests" if j.do == "clear" else "lock"
	var text: String = RefitRules.MARKS[j.item].name if j.do == "mark" else RefitRules.ITEMS[j.item].name if j.item != "" else "Clear" if j.do == "clear" else "Door"
	var name := K.label(text, 17, T.TEXT, "num")
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	name.custom_minimum_size.x = T.u(56)
	var x := K.button("", "", "FlatButton", func() -> void:
		RefitRules.cancel(ui.sim, j.slot)
		ui.result("", "click"))
	x.icon = UiIcons.tex("close", 12)
	x.tooltip_text = "Cancel. You get the goods back that are not used yet"
	x.custom_minimum_size = Vector2(42, 42)
	var under: Control = UiBar.make(5, T.TEAL) if i == 0 else K.label("Do it first", 16, T.TEAL, "cond")
	var pic := K.icon(icon, 22, T.TEAL if i == 0 else T.MUTED)
	pic.visible = T.k < 1.2 # with large text the words need the room
	var c := UiCard.make(K.row(7, [pic, K.grow(K.col(4 if i == 0 else -3, [name, under])), x]), func() -> void:
		if i > 0:
			RefitRules.hurry(ui.sim, j.slot)
		ui.sound.emit("click")
		open(j.slot), Vector2(10, 0))
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.custom_minimum_size.y = T.u(46)
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	c.tooltip_text = "%s: %s" % [UiPlace.title(j.slot), {"mark": "upgrade", "swap": "replace", "build": "build", "repair": "repair", "clear": "clear", "open": "open the door"}[j.do]]
	if i == 0:
		c.set_meta("bar", under)
	return c


# ---------- keys ----------

## Arrows and WASD go from place to place. Enter goes into the list, and there it orders.
func key(k: Key) -> bool:
	var act := Keys.action(k)
	if roles.visible and (k in [KEY_ENTER, KEY_KP_ENTER] or act in ["forward", "back", "left", "right"]):
		roles.hide()
		return true
	if k in [KEY_ENTER, KEY_KP_ENTER]:
		if place_ui.focus < 0:
			place_ui.step(1)
		else:
			place_ui.pick(place_ui.focus)
		return true
	if act not in ["forward", "back", "left", "right"]:
		return false
	if place_ui.focus >= 0:
		if act in ["forward", "back"]:
			place_ui.step(1 if act == "back" else -1)
			return true
		place_ui.leave_list()
	var y := 0 if slot in ROWS[0] else 1
	var x: int = ROWS[y].find(slot)
	match act:
		"left":
			x = maxi(0, x - 1)
		"right":
			x = mini(5, x + 1)
		_:
			y = 1 if act == "back" else 0
	if ROWS[y][x] != slot:
		ui.sound.emit("click")
		open(ROWS[y][x])
	return true


## Esc: first out of the roles, then out of the list.
func back() -> bool:
	if roles.visible:
		roles.hide()
		return true
	if place_ui.focus < 0 and not place_ui.listing:
		return false
	place_ui.leave_list()
	refresh()
	return true


## The three roles: what each one gives, and the upgrades that count for it. Under the badge, a click anywhere closes it.
class Roles:
	extends Control
	const GOOD_IF := {"gun": "Good if you fight with the ship", "plane": "Good if you attack islands from the air", "yard": "Good if you win with many units"}
	var own: UiShip
	var box: PanelContainer
	var _key := ""

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		hide()
		box = PanelContainer.new()
		box.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_theme_stylebox_override("panel", T.box(T.BG, T.FAINT, 1, Vector2(16, 10)))
		add_child(box)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(T.BG, 0.55))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			own.ui.sound.emit("click")
			hide()

	func open() -> void:
		_key = ""
		show()
		refresh()

	func refresh() -> void:
		var there := UiPlace.plan(own.ui.refit()).values()
		if not visible or str(there) == _key:
			return
		_key = str(there)
		K.clear(box)
		var most := RefitRules.ROLE_AT
		var x := K.icon("close", 14, T.MUTED)
		var col := K.col(8, [K.row(8, [K.grow(K.label("The three roles", 20, T.TEXT, "title")), x]),
			K.wrap("The ship carries only %d upgrades: choose one colour." % RefitRules.MARKS_MAX, 16, T.TEXT)])
		for role: String in RefitRules.ROLES:
			var c: Color = UiPlace.ROLE_COLOR[role]
			var d: Dictionary = RefitRules.ROLES[role]
			var all := HFlowContainer.new()
			all.mouse_filter = MOUSE_FILTER_IGNORE
			all.add_theme_constant_override("h_separation", 14)
			all.add_theme_constant_override("v_separation", 0)
			var n := 0
			for b: String in RefitRules.MARKS:
				if RefitRules.MARKS[b].role != role:
					continue
				var has := b in there
				n += there.count(b)
				var l := K.label("%s (%s)" % [RefitRules.MARKS[b].name, RefitRules.ITEMS[RefitRules.MARKS[b].item].name.to_lower()], 16, T.TEXT if has else T.MUTED)
				all.add_child(K.row(4, [K.icon("check", 13, T.TEAL), l]) if has else l)
			var gives := K.col(-2)
			for step: Array in [[UiPlace.HALF, d.half], [most, d.text]]:
				var l := K.wrap("%d: %s" % step, 16, T.TEXT if n >= step[0] else T.MUTED, "medium")
				l.add_theme_constant_override("line_spacing", -3)
				gives.add_child(l)
			var lamp := UiPlace.Lamp.make(role, "on", 26)
			lamp.mouse_filter = MOUSE_FILTER_IGNORE
			lamp.size_flags_vertical = SIZE_SHRINK_BEGIN
			col.add_child(K.line())
			col.add_child(K.row(12, [lamp, K.grow(K.col(1, [K.row(8, [K.label(d.name, 18, c, "bold"), K.grow(K.label(GOOD_IF[role], 16, T.TEXT)), K.label("%d of %d" % [mini(n, most), most], 17, T.TEXT if n else T.MUTED, "num")]), gives, all]))]))
		box.add_child(col)
		_put.call_deferred()

	## Under the badge, as wide as it. The height is right only when the lines have their width.
	func _put() -> void:
		var at := own.badge.get_global_rect()
		box.position = Vector2(at.position.x, at.end.y + 6.0).round()
		box.custom_minimum_size.x = at.size.x if T.k <= 1.2 else own.right.get_global_rect().end.x - at.position.x # large words need the whole screen
		box.reset_size()
		await get_tree().process_frame
		box.reset_size()
		box.position.y = minf(box.position.y, own.ui.strip.panel.get_global_rect().position.y - box.size.y - 6.0) # with very large text it covers a part of the badge


# ---------- one place on the picture ----------

## [icon, words, colour, progress 0 to 1 or -1, health 0 to 1 or -1]
static func state(ui: Ui, id: String) -> Array:
	var r := ui.refit()
	var one: Dictionary = r.slots[id]
	var j := UiPlace.job(r, id)
	var icon: String = one.item if one.item != "" else UiPlace.STATE_ICON.get(one.state, "free")
	if not j.is_empty() and (j.do not in ["mark", "swap"] or r.queue[0] == j and r.mend == ""): # an upgrade or a new thing that waits changes nothing yet
		var first := r.queue[0] == j
		return [icon, "%d%%" % int(j.done * 100.0) if first or j.done > 0.0 else "Waits", T.TEAL if first else T.MUTED, j.done, -1.0]
	match one.state:
		"empty":
			return ["free", "Free", T.TEAL, -1.0, -1.0]
		"junk":
			return ["rests", "Scrap", AMBER, -1.0, -1.0]
		"locked":
			return ["lock", "Locked", T.MUTED, -1.0, -1.0]
		"wreck":
			return [icon, "Destroyed", T.DANGER, -1.0, 0.0]
	var w := UiPlace.works(ui, id)
	var name := UiPlace.name_of(one)
	if not one.on:
		return [icon, "Off", T.FAINT, -1.0, one.hp / 100.0]
	return [icon, name if w[1] != T.DANGER else "No Fuel" if one.get("stop", "") == "fuel" else "No power", T.DANGER if w[1] == T.DANGER else AMBER if not one.get("manned", true) else T.TEXT, -1.0, one.hp / 100.0]


## The card of a place: its name, and what is there.
class Spot:
	extends UiCard
	var own: UiShip
	var slot := ""
	var name_l: Label
	var icon: TextureRect
	var words: Label
	var bar: UiBar
	var ring: Ring
	var red := false
	var role := "" ## the colour of the upgrade that stands here
	var _fits := ""

	func _ready() -> void:
		super()
		pad = Vector2(9, 5)
		name_l = K.label(UiPlace.title(slot), 16.0 * minf(1.0, 1.08 / T.k), T.MUTED, "cond")
		words = K.label("", 19.0, T.TEXT, "num")
		icon = K.icon("free", 22.0 / maxf(1.0, T.k))
		ring = Ring.new()
		ring.custom_minimum_size = Vector2(28, 28)
		ring.add_child(icon)
		icon.position = Vector2(3, 3)
		bar = UiBar.make(4)
		for l: Label in [name_l, words]:
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(K.col(1, [name_l, K.row(7, [ring, K.grow(words)]), bar]))
		pressed.connect(func(_s: bool) -> void:
			own.ui.sound.emit("click")
			own.place_ui.leave_list()
			own.open(slot))
		resized.connect(_fit)
		mouse_entered.connect(own.cut.queue_redraw)
		mouse_exited.connect(own.cut.queue_redraw)
		accent = T.ORANGE
		look()

	func refresh() -> void:
		var s := UiShip.state(own.ui, slot)
		K.set_icon(icon, s[0])
		K.put(words, s[1])
		_fit()
		var one: Dictionary = own.ui.refit().slots[slot]
		var up: String = RefitRules.MARKS[one.mark].role if one.get("mark", "") != "" else ""
		if up != role:
			role = up
			queue_redraw()
		K.tint(words, s[2])
		K.tint(icon, s[2])
		ring.put(s[3])
		var hurt: bool = s[4] >= 0.0 and s[4] < 0.99
		bar.modulate.a = 1.0 if hurt else 0.0
		if hurt:
			bar.put(s[4], K.hp_color(s[4]))
		var lost: bool = own.ui.refit().slots[slot].state == "wreck"
		if lost != red:
			red = lost
			look()
		selected = own.slot == slot
		tooltip_text = "%s: %s" % [UiPlace.title(slot), s[1].to_lower()]

	## The whole name is on the card: with large words the icon goes away first, then the letters get smaller.
	func _fit() -> void:
		var key := "%s %d" % [words.text, size.x]
		if key == _fits or size.x < 20.0:
			return
		_fits = key
		var room := size.x - 2.0 * pad.x - 1.0
		var px := T.fs(19.0 * minf(1.0, 1.08 / T.k))
		var wide := func(n: int) -> float: return T.font("num").get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
		ring.visible = wide.call(maxi(16, px - 2)) <= room - 35.0
		if ring.visible:
			room -= 35.0
		while px > 16 and wide.call(px) > room:
			px -= 1
		words.add_theme_font_size_override("font_size", px)

	func _draw() -> void:
		if role == "":
			return
		var c: Color = UiPlace.ROLE_COLOR[role]
		draw_rect(Rect2(0, 0, 4, size.y), c)
		var px := 18.0
		var box := Rect2(size.x - px - 5.0, 5.0, px, px)
		draw_rect(box, c)
		UiDraw.icon(self, box.get_center(), UiPlace.ROLE_ICON[role], 13, T.BG)

	func look() -> void:
		super()
		if own and own.ui.refit() and own.ui.refit().slots.get(slot, {}).get("state", "") == "wreck":
			add_theme_stylebox_override("panel", T.box(T.DANGER_BG, accent if selected else T.DANGER, 1, pad))


## How far the work is, around the icon.
class Ring:
	extends Control
	var k := -1.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size_flags_vertical = SIZE_SHRINK_CENTER

	func put(v: float) -> void:
		if absf(v - k) > 0.004:
			k = v
			queue_redraw()

	func _draw() -> void:
		if k >= 0.0:
			var c := custom_minimum_size / 2.0
			draw_arc(c, 15, 0, TAU, 40, Color(T.TEAL, 0.25), 2.5, true)
			draw_arc(c, 15, -PI / 2, -PI / 2 + TAU * maxf(k, 0.01), 40, T.TEAL, 2.5, true)


# ---------- the picture ----------

## The ship from the side, the bow at the right, in metres of the ship. The places come from ShipSlots.
class Cut:
	extends Control
	const HULL := Color("5c3227")
	const HULL_LOW := Color("3d241e")
	const WALL := Color("6b7a81")
	const WALL_HI := Color("93a1a6")
	const INSIDE := Color("151d22")
	const ROOM := Color("26343c")
	const LAMP := Color("d9a860")
	const CRANE := Color("a8842c")
	const SPAN := Rect2(-54.0, -6.0, 106.0, 38.5) ## what the picture shows: x, lowest y, metres along, metres up
	var own: UiShip
	var k := 8.0 ## points for one metre along the ship
	var ky := 8.0 ## and up: a little more, so that the low rooms are easy to see
	var o := Vector2.ZERO ## the place of x 0, y 0
	var mouse := Vector2(-1, -1)
	var _was := ""

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_PASS
		resized.connect(_sort)
		mouse_exited.connect(func() -> void: mouse = Vector2(-1, -1); queue_redraw())

	func _get_minimum_size() -> Vector2:
		return Vector2(600, 300)

	## The cards stand in two rows, over and under the ship.
	func _sort() -> void:
		var n := 6
		var w := (size.x - 8.0 * (n - 1)) / n
		var h := T.u(62)
		for y in 2:
			for x in n:
				var c: Spot = own.cards[ROWS[y][x]]
				c.custom_minimum_size = Vector2.ZERO
				c.position = Vector2(x * (w + 8.0), 0.0 if y == 0 else size.y - h).round()
				c.size = Vector2(w, h).round()
		var room := Rect2(0, h + 8.0, size.x, size.y - 2.0 * h - 20.0)
		k = minf(room.size.x / SPAN.size.x, room.size.y / SPAN.size.y)
		ky = minf(room.size.y / SPAN.size.y, k * 1.25)
		o = Vector2(room.get_center().x - SPAN.get_center().x * k, room.end.y + SPAN.position.y * ky)
		queue_redraw()

	func look() -> void:
		var s := own.slot
		var r := own.ui.refit()
		for id: String in r.slots:
			var q := UiShip.state(own.ui, id)
			s += "%s%s%d" % [q[0], q[2], int(q[3] * 40.0)]
		if s != _was:
			_was = s
			queue_redraw()

	func at(x: float, y: float) -> Vector2:
		return o + Vector2(x * k, -y * ky)

	func _r(x0: float, y0: float, x1: float, y1: float) -> Rect2:
		var a := at(x0, y1)
		return Rect2(a, at(x1, y0) - a)

	func _pts(l: Array) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in range(0, l.size(), 2):
			p.append(at(l[i], l[i + 1]))
		return p

	## The box of a place in the picture. Two places on both sides of the ship would cover each other from the side:
	## the left bays stand behind and higher, and the left room is at the left of the other one, like their names say.
	func box(id: String) -> Rect2:
		var b: Array = ShipSlots.AT[id].box
		var x0: float = b[0] - b[3] / 2.0
		var x1: float = b[0] + b[3] / 2.0
		match RefitRules.SLOTS[id].kind:
			"room":
				var m := (x0 + x1) / 2.0
				return _r(x0, b[1] + 0.1, m - 0.2, b[1] + 2.7) if b[2] < 0 else _r(m + 0.2, b[1] + 0.1, x1, b[1] + 2.7)
			"bay":
				return _r(x0, 12.45, x1, 15.0) if b[2] < 0 else _r(x0, 9.6, x1, 12.15)
			"engine":
				return _r(x0, b[1], x1, b[1] + b[4])
			"hull":
				return _r(-26.0, -3.4, 24.0, -1.4)
			"gun":
				return _r(33.4, 12.2, 41.4, 16.0)
		if id == "bow_mount":
			return _r(28.4, 12.2, 32.2, 15.4)
		return _r(x0, b[1], x1, b[1] + minf(b[4], 3.4))

	func _over() -> String:
		for id: String in own.cards:
			if own.cards[id].hot or box(id).grow(3).has_point(mouse):
				return id
		return ""

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouse:
			mouse = e.position
		if e is InputEventMouseMotion:
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if _over() != "" else CURSOR_ARROW
			queue_redraw()
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _over() != "":
			accept_event()
			own.ui.sound.emit("click")
			own.place_ui.leave_list()
			own.open(_over())

	func _room(x0: float, y0: float, x1: float, y1: float, c := ROOM) -> void:
		draw_rect(_r(x0, y0, x1, y1), c)
		draw_rect(_r(x0, y1 - 0.25, x1, y1), Color(LAMP, 0.35))

	func _draw() -> void:
		if own.ui.sim == null or own.ui.refit() == null:
			return
		_sea()
		_body()
		var over := _over()
		for id: String in own.cards:
			_place(id, id == own.slot, id == over)

	func _sea() -> void:
		var y := at(0, 0).y
		draw_rect(Rect2(0, y, size.x, at(0, SPAN.position.y).y - y), Color("16323c", 0.55))
		draw_rect(Rect2(0, y, size.x, 1.5), Color(T.TEAL, 0.5))

	func _body() -> void:
		# far side: posts under the flight deck, cranes
		for c: Array in [[-12.0, 26.0, 11.0], [22.0, 28.0, -21.0]]:
			draw_rect(_r(c[0] - 1.3, 9.5, c[0] + 1.3, 21.5), CRANE.darkened(0.35))
			draw_rect(_r(c[0] - 1.9, 21.5, c[0] + 1.9, 24.0), CRANE.darkened(0.2))
			var a := at(c[0], 23.0)
			var b := at(c[0] + c[2], c[1])
			draw_line(a, b, CRANE.darkened(0.2), 0.8 * k, true)
			draw_line(at(c[0], 26.5), b, CRANE.darkened(0.4), 1.5, true)
			draw_line(at(c[0], 24.0), at(c[0], 26.5), CRANE.darkened(0.2), 2.0, true)
			draw_line(b, b + Vector2(0, 3.0 * k), Color(T.FAINT, 0.7), 1.0)
		# hull
		draw_colored_polygon(_pts([-52, 9.5, 24, 9.5, 24, 12.1, 34, 12.1, 34, 13.2, 50, 13.2, 41.4, -2, 38.5, -5, -47, -5, -51.6, -1.2]), HULL)
		draw_colored_polygon(_pts([-51.6, 0.6, 43.0, 0.6, 41.4, -2, 38.5, -5, -47, -5, -51.6, -1.2]), HULL_LOW)
		draw_colored_polygon(_pts([-51.7, 1.9, 43.7, 1.9, 43.0, 0.6, -51.6, 0.6]), T.ORANGE.darkened(0.25))
		# cut open: the rooms below the main deck
		draw_colored_polygon(_pts([-45, 9.0, 37.6, 9.0, 37.6, 5.1, 21.2, 5.1, 21.2, 2.0, -28.4, 2.0, -28.4, -2.4, -45, -2.4]), INSIDE)
		_room(-44.4, -2, -29, 8.6)
		_room(-27.4, 2.4, 12.2, 8.6)
		_room(12.8, 2.4, 20.6, 8.6)
		_room(24.8, 5.5, 37, 8.6)
		draw_rect(_r(-44.4, 2.2, -29, 2.5), WALL.darkened(0.45)) # the bridge of steel over the engine
		draw_rect(_r(-8.2, 2.4, -7.8, 8.6), INSIDE)
		for x: float in [-23.5, -14.5, -3.5, 5.0]: # what stands in the dock and the hangar
			UiDraw.icon(self, at(x, 4.7), "gunboat" if x < -20.0 else "tank", 5.0 * k, Color(WALL, 0.55))
		for x: float in [14.7, 18.6]:
			draw_rect(_r(x - 1.3, 2.4, x + 1.3, 6.4), Color(WALL, 0.25))
			draw_rect(_r(x - 1.3, 4.2, x + 1.3, 4.6), Color(WALL, 0.6))
		for x: float in [27.0, 29.5, 32.0]:
			draw_rect(_r(x, 5.5, x + 1.2, 7.6), Color(WALL, 0.45))
		for x: float in range(-24, 24, 4): # windows are gone, but ribs of the ship show
			draw_line(at(x, 9.4), at(x, 8.7), Color(1, 1, 1, 0.08), 1.0)
		# propeller and rudder
		draw_rect(_r(-53.4, -5.0, -52.4, -1.4), WALL)
		draw_rect(_r(-52.4, -3.5, -47.0, -2.9), WALL.darkened(0.3))
		# main deck and flight deck
		draw_rect(_r(-52, 9.2, 24, 9.6), WALL)
		draw_rect(_r(24, 11.8, 50, 12.15), WALL)
		for x: float in [-27.0, -14.0, -1.0, 12.0, 21.5]:
			draw_rect(_r(x - 0.35, 9.5, x + 0.35, 15.1), WALL.darkened(0.35))
		draw_rect(_r(-31, 15.05, 31, 15.55), WALL_HI)
		draw_rect(_r(-31, 15.45, 31, 15.6), T.ORANGE)
		UiDraw.icon(self, at(-17, 17.0), "lifter", 4.4 * k, Color(WALL_HI, 0.7))
		UiDraw.icon(self, at(16.5, 16.6), "scout", 3.6 * k, Color(WALL_HI, 0.7))
		# the house
		draw_colored_polygon(_pts([-51, 9.5, -51, 24.4, -45, 24.4, -45, 21.0, -30.6, 21.0, -30.6, 9.5]), WALL)
		draw_colored_polygon(_pts([-45.2, 21.0, -45.2, 24.9, -26.9, 24.9, -28.4, 21.0]), WALL_HI)
		for f: Array in [[9.5, 2.7], [12.5, 2.7], [15.5, 2.7], [18.4, 2.5], [21.4, 3.0]]:
			draw_rect(_r(-44.2, f[0], -31.2 if f[0] < 21 else -29.0, f[0] + f[1]), INSIDE)
			if f[0] > 12.0:
				_room(-44.2, f[0], -31.2 if f[0] < 21 else -29.0, f[0] + f[1])
		for f: float in [12.5, 15.5]: # beds and tables
			for x: float in [-42.8, -39.4, -36.0]:
				draw_rect(_r(x, f, x + 2.4, f + 0.6), Color(WALL, 0.6))
		for x: float in [-42.5, -40.0, -37.5]:
			draw_rect(_r(x, 18.6, x + 1.8, 19.8), Color(T.TEAL, 0.35))
		for x: float in [-41.0, -36.0, -31.6]:
			draw_rect(_r(x, 21.5, x + 1.8, 22.7), Color(T.TEAL, 0.35))
		for i in 6: # the stairs at the stern
			var y := 9.5 + i * 2.4
			draw_line(at(-50.2, y), at(-46.0, y + 1.2), Color(INSIDE, 0.8), 2.0, true)
			draw_line(at(-46.0, y + 1.2), at(-50.2, y + 2.4), Color(INSIDE, 0.8), 2.0, true)
		# funnel and mast
		draw_colored_polygon(_pts([-50.3, 24.4, -51.1, 31.4, -47.3, 31.4, -45.8, 24.4]), HULL.lightened(0.08))
		draw_colored_polygon(_pts([-50.6, 26.4, -50.85, 28.6, -46.7, 28.6, -46.25, 26.4]), T.ORANGE)
		draw_colored_polygon(_pts([-51.0, 30.2, -51.2, 31.6, -47.3, 31.6, -47.1, 30.2]), INSIDE)
		draw_line(at(-34.6, 24.9), at(-33.6, 32.0), CRANE, 2.0, true)
		draw_line(at(-32.4, 24.9), at(-33.6, 32.0), CRANE, 2.0, true)
		draw_line(at(-34.3, 27.3), at(-32.8, 27.3), CRANE, 1.5)
		# rail of the bow
		draw_line(at(43, 14.3), at(49.6, 14.3), Color(WALL_HI, 0.6), 1.0)
		var px := 17.0 / maxf(1.0, T.k) # the picture does not grow with the text
		UiDraw.text(self, at(-48.4, 7.0), "BACK", px, T.TEXT, "title", 0.5)
		UiDraw.text(self, at(42.2, 7.0), "FRONT", px, T.TEXT, "title", 0.5)

	func _place(id: String, on: bool, hot: bool) -> void:
		var s := UiShip.state(own.ui, id)
		var one: Dictionary = own.ui.refit().slots[id]
		var b := box(id)
		var c: Color = T.ORANGE_HI if on else T.TEXT if hot else s[2]
		if id == "hull":
			_plates(one, s, b)
		else:
			var full: bool = one.state in ["ok", "build", "wreck"]
			draw_rect(b, Color(T.DANGER_BG if one.state == "wreck" else T.BG, 0.9 if full else 0.6))
			if one.state == "empty":
				_dashes(b, Color(s[2], 0.9))
			elif one.state == "junk":
				for i in int(b.size.x / (1.7 * k)):
					var h := (0.5 + fmod(i * 0.37, 0.5)) * b.size.y * 0.75
					draw_rect(Rect2(b.position.x + 3 + i * 1.7 * k, b.end.y - h, 1.4 * k, h), Color(AMBER.darkened(0.25 + fmod(i * 0.21, 0.3)), 0.8))
			elif one.state == "locked":
				for i in int(b.size.x / 9.0):
					draw_line(Vector2(b.position.x + i * 9.0, b.end.y), Vector2(minf(b.position.x + i * 9.0 + 12.0, b.end.x), b.position.y), Color(T.FAINT, 0.3), 1.5, true)
			if s[3] > 0.0: # the building site grows
				draw_rect(Rect2(b.position.x, b.end.y - b.size.y * s[3], b.size.x, b.size.y * s[3]), Color(T.TEAL, 0.3))
			if one.state != "junk":
				var px := minf(b.size.y - 3.0, 30.0)
				UiDraw.icon(self, b.get_center(), s[0], px, s[2])
			if one.state != "empty" or on or hot:
				draw_rect(b, c if on or hot else Color(c, 0.75), false, 2.5 if on or hot else 1.5)
			if one.get("mark", "") != "":
				draw_rect(Rect2(b.position, Vector2(5, b.size.y)), UiPlace.ROLE_COLOR[RefitRules.MARKS[one.mark].role])
			if s[4] >= 0.0 and s[4] < 0.99 and one.state == "ok":
				UiDraw.bar(self, Rect2(b.position.x + 2, b.end.y - 4, b.size.x - 4, 3), s[4], UiKit.hp_color(s[4]))
		if not on and not hot:
			return
		# the line to its card
		var card: Control = own.cards[id]
		var up: bool = id in ROWS[0]
		var end := Vector2(card.position.x + card.size.x / 2.0, card.position.y + (card.size.y if up else 0.0))
		var from := Vector2(b.position.x + 8.0 if id == "fore_port" else clampf(end.x, b.position.x + 5.0, b.end.x - 5.0), b.position.y if up else b.end.y)
		var way := PackedVector2Array([from])
		if id in ["port_room", "star_room", "deck_mount"]: # out at the side, other things are over it
			from = Vector2(b.position.x if id == "port_room" else b.end.x, b.get_center().y)
			way = PackedVector2Array([from, Vector2(end.x, from.y)])
		elif absf(from.x - end.x) > 1.0:
			var y := end.y + (10.0 if up else -10.0)
			way.append_array([Vector2(from.x, y), Vector2(end.x, y)])
		way.append(end)
		draw_polyline(way, Color(0, 0, 0, 0.5), 4.0)
		draw_polyline(way, c, 2.0)
		draw_circle(way[0], 3.0, c, true, -1, true)

	## The hull shows its plates along the water.
	func _plates(one: Dictionary, s: Array, b: Rect2) -> void:
		var n := 12
		var w := b.size.x / n
		for i in n:
			var r := Rect2(b.position.x + i * w + 1, b.position.y, w - 2, b.size.y)
			var there: bool = one.state in ["ok", "wreck"] or s[3] > 0.0 and i < s[3] * n
			if there:
				draw_rect(r, (T.DANGER_BG if one.state == "wreck" else WALL_HI if one.item == "plates" else WALL_HI.lightened(0.25)))
			else:
				_dashes(r, Color(s[2], 0.55))
		if own.slot == "hull":
			draw_rect(b.grow(2), T.ORANGE_HI, false, 2.0)

	func _dashes(r: Rect2, c: Color) -> void:
		var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_dashed_line(p[i], p[(i + 1) % 4], c, 1.5, 6.0)
