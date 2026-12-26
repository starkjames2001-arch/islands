class_name UiCrew
extends Control
## The crew: all people in five groups, what each of them does now, and three orders for all. Fires and damage are at the top.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const AMBER := Color("e8c25a")
const GROUP := {"engineer": "Engineers", "gunner": "Gunners", "deck": "Deck crew", "pilot": "Pilots", "soldier": "Soldiers"}
const SKILL := [["New", AMBER], ["Trained", T.MUTED], ["Skilled", T.TEAL], ["Expert", T.ORANGE_HI]]
## what each job is for
const ROLE := {"engineer": "Repair, build and fight fires", "gunner": "Fire the guns of the ship", "deck": "Fuel and load the planes", "pilot": "Fly the planes", "soldier": "Lead teams on land, ride in robot tanks, guard the ship"}
const WIDE := 262.0 ## one group
const NOUN := {"engine": "engines", "radar": "radar", "guns": "weapons", "repair": "repair system"}
const DOES := {"watch": "On watch", "shoot": "Fires the guns", "fuel": "Fuels a plane", "arm": "Arms a plane", "ready": "Ready",
	"drill": "Trains", "guard": "On guard", "rest": "Rests", "safe": "Away from the fire", "fire": "Fights the fire"}
## [name, [[value, text on the button, what it does]]]
const ORDERS := {
	"repair": ["Repair first", [["", "Auto", "The engineers choose the worst damage"], ["engine", "Engines", "The engines first"],
		["radar", "Radar", "The radar first"], ["guns", "Weapons", "The weapons first"], ["repair", "Repair", "The repair system first"]]],
	"fire": ["Guns", [["free", "Free fire", "The guns shoot at all enemies"], ["target", "My target", "Only at the enemy that you attacked last"],
		["hold", "Hold fire", "The guns stop missiles only"]]],
	"ready": ["Ready first", [["", "All", "All aircraft get the same help"], ["scout", "Scout", "Scouts get fuel first"],
		["striker", "Attack", "Attack planes get fuel and weapons first"], ["lifter", "Lifter", "Lifters get fuel first"]]],
}

var ui: Ui
var panel: PanelContainer
var fit: Label
var about: Label
var alerts: HFlowContainer
var people: HBoxContainer
var scroll: ScrollContainer
var groups := {} ## job -> {"count": Label, "rows": Array[Row]}
var picks := {} ## order -> {"cards": {value: UiCard}, "text": Label}
var _alerts := "-"
var _hurt: PackedStringArray = [] ## news that waits, so that one hit makes one message
var _dead: Array[Dictionary] = []
var _tell := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(20, 14))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	fit = K.label("", 17, T.MUTED)
	about = K.wrap("The crew are the people who run your ship. Manpower are recruits who wait, for tanks and planes.", 16, T.MUTED)
	about.custom_minimum_size.x = 640 # else its first height is wrong, and the list of the people is short for a moment
	alerts = HFlowContainer.new()
	alerts.add_theme_constant_override("h_separation", 8)
	alerts.add_theme_constant_override("v_separation", 6)
	people = K.row(10)
	for job in GROUP:
		people.add_child(_group(job))
	scroll = K.scroll(people)
	var orders := K.row(28)
	for what in ORDERS:
		orders.add_child(_order(what))
	panel.add_child(K.col(10, [K.row(12, [K.label("Crew", 24, T.TEXT, "title"), about, fit]), alerts, scroll, K.line(), orders]))
	place()


func _draw() -> void: # the console behind has large words: only a glow of it remains
	draw_rect(Rect2(Vector2.ZERO, size), Color(T.BG, 0.94))


func place() -> void:
	panel.offset_top = T.u(T.TOP) + 52 # room for the line with the goal or the danger
	panel.offset_bottom = panel.offset_top


func _group(job: String) -> Control:
	var count := K.label("", 17, T.MUTED, "num")
	var c := K.col(5, [K.row(8, [K.grow(K.label(GROUP[job], 20, T.TEXT, "title")), count])])
	var need := K.wrap("", 16, T.MUTED)
	need.custom_minimum_size.x = WIDE
	need.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	c.add_child(need)
	c.custom_minimum_size.x = WIDE
	var rows: Array[Row] = []
	groups[job] = {"count": count, "rows": rows, "col": c, "need": need}
	for i in int(CrewRules.JOBS[job].count):
		_row(job)
	return c


## One more row: with bunks on the ship there are more people.
func _row(job: String) -> void:
	var r := Row.new()
	r.own = self
	r.job = job
	groups[job].rows.append(r)
	groups[job].col.add_child(r)


func _order(what: String) -> Control:
	var h := K.row(4)
	var cards := {}
	for o: Array in ORDERS[what][1]:
		var l := K.label(o[1], 16, T.TEXT, "medium")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var c: UiCard = K.grow(UiCard.make(l, func(): _give(what, o[0]), Vector2(9, 4)))
		c.tooltip_text = o[2]
		h.add_child(c)
		cards[o[0]] = c
	var text := K.label("", 16, T.MUTED)
	picks[what] = {"cards": cards, "text": text}
	var all := K.grow(K.col(5, [K.label(ORDERS[what][0], 18, T.TEXT, "title"), h, text]))
	all.size_flags_stretch_ratio = ORDERS[what][1].size()
	return all


func _give(what: String, value: String) -> void:
	ui.result(ui.sim.crew_order(what, value), "click")


func hire(job: String) -> void:
	ui.result(ui.sim.hire(job), "ready")


func refresh() -> void:
	var crew: ShipCrew = ui.me().crew
	if crew == null:
		return
	var by := {}
	for job in GROUP:
		by[job] = []
	var well := 0
	for p in crew.people:
		by[p.job].append(p)
		if p.hp >= CrewRules.LIMIT and p.task not in ["heal", "carried"]:
			well += 1
	var gone := false
	for job in GROUP:
		var n := 0
		while groups[job].rows.size() < by[job].size():
			_row(job)
		for i in groups[job].rows.size():
			groups[job].rows[i].visible = i < by[job].size()
		for i in by[job].size():
			var p: Person = by[job][i]
			n += 1 if p.alive() else 0
			gone = gone or not p.alive() and p.relief == 0.0
			groups[job].rows[i].put(p, ui.sim.t)
		K.put(groups[job].count, "%d" % n if n == by[job].size() else "%d of %d" % [n, by[job].size()])
		K.tint(groups[job].count, T.MUTED if n == by[job].size() else T.DANGER)
	K.put(fit, "A new person costs 1 Manpower" if gone else "All %d are fit" % crew.people.size() if well == crew.people.size() else "%d of %d are fit" % [well, crew.people.size()])
	_show_needs()
	_show_alerts(crew)
	_fit_height()
	for what in picks:
		var now: String = {"repair": crew.fix_first, "fire": crew.fire_rule, "ready": crew.ready_first}[what]
		for o: Array in ORDERS[what][1]:
			picks[what].cards[o[0]].selected = o[0] == now
			if o[0] == now:
				K.put(picks[what].text, o[2])


## Who is needed at the equipment that runs now: {job: {n, have, items: [names]}}. have: only people who are fit and on board, like in the rules.
func needs() -> Dictionary:
	var out := {}
	var r := ui.refit()
	var crew: ShipCrew = ui.me().crew
	if r == null or crew == null:
		return out
	for id: String in RefitRules.FIRST:
		var one: Dictionary = r.slots[id]
		if one.state != "ok" or not one.on:
			continue
		var d: Dictionary = RefitRules.ITEMS[one.item]
		for job: String in d.crew:
			var q: Dictionary = out.get_or_add(job, {"n": 0, "have": 0, "items": []})
			q.n += d.crew[job]
			q.items.append(d.name.to_lower())
	for p in crew.people:
		if out.has(p.job) and CrewRules._worth(p) > 0.0 and p.back == 0.0:
			out[p.job].have += 1
	return out


## Short sentences for the station strip: what is wrong with the people.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var crew: ShipCrew = ui.me().crew
	if crew == null:
		return out
	for at: String in crew.fires:
		out.append("Fire in the %s" % CrewRules.PLACES[at].name)
	var gone := crew.people.filter(func(p: Person) -> bool: return not p.alive() and p.relief == 0.0).size()
	if gone:
		out.append("%d dead. Hire new people" % gone)
	var need := needs()
	for job: String in need:
		if need[job].have < need[job].n:
			out.append("Too few %s: %d of %d" % [GROUP[job].to_lower(), need[job].have, need[job].n])
	return out


## Under the name of each group: its work, and the equipment that needs it.
func _show_needs() -> void:
	var need := needs()
	var high := 0.0
	for job: String in GROUP:
		var l: Label = groups[job].need
		var words: String = ROLE[job]
		var few := false
		if need.has(job):
			var q: Dictionary = need[job]
			few = q.have < q.n
			var names := PackedStringArray()
			for name: String in q.items:
				var n: int = q.items.count(name)
				var one := name if n == 1 else "%d %ss" % [n, name]
				if one not in names:
					names.append(one)
			words = "Needed: %d (%s). %s %d%s" % [q.n, ", ".join(names), "Only" if few else "You have", q.have, " are fit" if few else ""]
		K.put(l, words)
		K.tint(l, T.DANGER if few else T.MUTED)
		var f := l.get_theme_font("font")
		high = maxf(high, f.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, WIDE, l.get_theme_font_size("font_size")).y)
	for job: String in GROUP: # the people of all groups begin at the same height
		groups[job].need.custom_minimum_size.y = high


## With large text the people scroll, and the orders stay on the screen.
func _fit_height() -> void:
	var need := people.get_combined_minimum_size()
	var others := panel.get_combined_minimum_size().y - scroll.custom_minimum_size.y
	var room := size.y - panel.offset_top - others - ui.strip.height() - T.EDGE - 10
	scroll.custom_minimum_size = Vector2(need.x + (10.0 if room < need.y else 0.0), minf(need.y, maxf(120.0, room)))


func _show_alerts(crew: ShipCrew) -> void:
	var list: Array = []
	for at in crew.fires:
		var n := crew.people.filter(func(p: Person) -> bool: return p.task == "fire" and p.goal == at and p.there()).size()
		var who := "The engineers run there" if n == 0 else "1 person fights it" if n == 1 else "%d people fight it" % n
		list.append([true, "Fire in the %s" % CrewRules.PLACES[at].name, who])
	var sys: Dictionary = ui.carrier().sys
	for key in sys:
		if sys[key].hp >= 99.0:
			continue
		var text: String = "%s broken" % Rules.SYSTEMS[key].name if sys[key].out else "%s: %d%% damage" % [Rules.SYSTEMS[key].name, ceili((100 - sys[key].hp) / 5.0) * 5]
		list.append([sys[key].out, text, "In repair" if crew.fixing == key else "Must wait"])
	var s := str(list)
	if s == _alerts:
		return
	_alerts = s
	K.clear(alerts)
	alerts.visible = not list.is_empty()
	for a: Array in list:
		var p := K.panel(Vector2(12, 6), T.DANGER_BG if a[0] else T.RAISED)
		p.add_child(K.row(8, [K.icon("warning", 18, T.DANGER if a[0] else AMBER), K.label(a[1], 17, Color("ffd9d2") if a[0] else T.TEXT, "bold"), K.label(a[2], 16, T.TEXT if a[0] else T.MUTED)]))
		alerts.add_child(p)


static func does(p: Person) -> String:
	if p.task == "carried":
		return "Carried to the %s" % _place(p.goal) if p.goal in CrewRules.PLACES else "Carried"
	if p.to != "":
		return "%s to the %s" % ["Runs" if p.run else "Goes", _place(p.goal)]
	match p.task:
		"unit":
			return "In a plane" if p.job == "pilot" else "On land with a team"
		"swim":
			return "Waits for a boat out there"
		"saved":
			return "Saved, on the way back"
		"heal":
			return "Hurt, in the %s" % _place(p.place) if p.place != "sick_bay" else "In the sick bay"
		"repair":
			return "Repairs the %s" % NOUN[p.thing]
		"build":
			return "Gets steel" if p.target == 1 else "Builds: %s" % RefitRules.SLOTS[p.thing].name.to_lower() if RefitRules.SLOTS.has(p.thing) else "Builds"
	return "%s, %s" % [DOES.get(p.task, "Works"), _place(p.place)]


## The two rooms beside the passage have the names of their places on the ship.
static func _place(at: String) -> String:
	return RefitRules.SLOTS.star_room.name.to_lower() if at == "workshop" else CrewRules.PLACES[at].name


# ---------- messages. ui.gd sends the events here ----------

func hear(e: Dictionary) -> void:
	match e.type:
		"crew_hurt":
			_hurt.append(e.name)
			_tell = maxf(_tell, ui.time + 0.8)
		"crew_dead":
			_dead.append(e)
			_tell = maxf(_tell, ui.time + 0.8)
		"crew_saved":
			ui.toast("%s took %s out of the water." % [{"lifter": "The lifter", "gunboat": "The gunboat"}.get(e.by, "A boat"), e.name], "good")
		"fire":
			ui.toast("Fire in the %s." % CrewRules.PLACES[e.place].name, "danger")
		"fire_out":
			ui.toast("The fire in the %s is out." % CrewRules.PLACES[e.place].name, "good")
		"hired":
			ui.toast("%s is on board, a new %s." % [e.name, _job(e.job)], "good")


static func _job(job: String) -> String:
	return "deck hand" if job == "deck" else job


## People who are hurt at the same moment come in one message.
func tell() -> void:
	if ui.time < _tell:
		return
	if not _dead.is_empty():
		if _dead.size() == 1:
			ui.toast(Keys.fill("%s is dead. Hire a new %s ({to_crew}).") % [_dead[0].name, _job(_dead[0].job)], "danger")
		else:
			ui.toast(Keys.fill("%s dead. Hire new people ({to_crew}).") % _several(PackedStringArray(_dead.map(func(e): return e.name))), "danger")
		_dead.clear()
	if not _hurt.is_empty():
		ui.toast("%s hurt." % _several(_hurt), "warn")
		_hurt.clear()


func forget() -> void:
	_hurt.clear()
	_dead.clear()


static func _several(names: PackedStringArray) -> String:
	match names.size():
		1:
			return names[0] + " is"
		2:
			return "%s and %s are" % [names[0], names[1]]
	return "%s and %d others are" % [names[0], names.size() - 1]


## One person: face, name, work and health. A dead one has the button for a new one.
class Row:
	extends PanelContainer
	var own: UiCrew
	var job := ""
	var face: Face
	var name_l: Label
	var skill: Label
	var what: Label
	var bar: UiBar
	var btn: Button
	var _look := ""

	func _ready() -> void:
		custom_minimum_size.y = T.u(52)
		mouse_filter = MOUSE_FILTER_PASS
		face = Face.new()
		face.custom_minimum_size = Vector2(34, 38)
		face.size_flags_vertical = SIZE_SHRINK_CENTER
		name_l = K.label("", 17, T.TEXT, "medium")
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		skill = K.label("", 16, T.MUTED, "cond")
		what = K.label("", 16, T.MUTED)
		what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bar = UiBar.make(5)
		bar.custom_minimum_size.x = 30
		bar.size_flags_horizontal = SIZE_SHRINK_END
		btn = K.button("Hire  1", "men", "MainButton", func(): own.hire(job))
		btn.icon = UiIcons.tex("men", 16 * maxf(1.0, T.k))
		btn.tooltip_text = "A new person comes in 1 minute. It costs 1 Manpower"
		add_child(K.row(10, [face, K.grow(K.col(-1, [K.row(8, [K.grow(name_l), skill, bar]), what])), btn]))

	func put(p: Person, t: float) -> void:
		var dead := not p.alive()
		var bad := not dead and (p.hp < CrewRules.LIMIT or p.task in ["heal", "carried"])
		var busy := p.task in ["repair", "build", "fire", "shoot", "fuel", "arm"]
		K.put(name_l, p.name)
		K.put(what, ("New one in %d s" % maxi(1, ceili(p.relief - t)) if p.relief > 0.0 else "Dead") if dead else UiCrew.does(p))
		btn.visible = dead and p.relief == 0.0
		bar.visible = not dead and p.hp < 99.0 # no bar: healthy
		skill.visible = not dead
		var level: Array = SKILL[clampi(floori(p.skill), 0, 3)]
		K.put(skill, level[0])
		K.tint(skill, level[1])
		tooltip_text = "" if dead else "Skill: %s. People learn when they work. Skilled people work faster" % level[0].to_lower()
		bar.put(p.hp / 100.0, K.hp_color(p.hp / 100.0))
		var look := "%d %s%s%s%s" % [p.id, dead, bad, busy, p.task == "rest"]
		if look == _look:
			return
		_look = look
		var st := T.box(Color(T.RAISED_LO, 0.8) if dead else T.DANGER_BG if bad else T.RAISED, T.DANGER if dead or bad else T.TEAL if busy else T.LINE, 0, Vector2(8, 3))
		st.border_width_left = 4
		st.content_margin_left = 10
		add_theme_stylebox_override("panel", st)
		K.tint(name_l, T.FAINT if dead else T.TEXT)
		K.tint(what, T.DANGER if dead else Color("ffd9d2") if bad else T.TEAL if busy else T.MUTED)
		face.put(p, dead)


## A small blocky face. The hat shows the job.
class Face:
	extends Control
	const SKIN := ["f0c8a4", "c98f63", "8a5a3c", "e2b088", "a8714a", "6d452e"]
	const HAIR := ["2a2320", "5a3b22", "8d6a3c", "1d1c22", "7a7670"]
	const HAT := {"engineer": "e07b2a", "gunner": "7f8f98", "deck": "e8c25a", "pilot": "dfe7ea", "soldier": "6f8250"}
	var id := 0
	var job := ""
	var dead := false

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func put(p: Person, gone: bool) -> void:
		id = p.id * 7 + p.name.length()
		job = p.job
		dead = gone
		queue_redraw()

	func _c(hex: String) -> Color:
		var c := Color(hex)
		return Color(c.v, c.v, c.v).darkened(0.62) if dead else c

	func _draw() -> void:
		if job == "":
			return
		var skin := _c(SKIN[id % SKIN.size()])
		var hair := _c(HAIR[id / 3 % HAIR.size()])
		var hat := _c(HAT[job])
		draw_rect(Rect2(3, 32, 28, 6), hat.darkened(0.35)) # shoulders
		draw_rect(Rect2(13, 27, 8, 6), skin.darkened(0.2))
		draw_rect(Rect2(7, 10, 20, 18), skin)
		draw_rect(Rect2(5, 10, 3, 8 + id % 3 * 4), hair)
		draw_rect(Rect2(26, 10, 3, 8 + id % 3 * 4), hair)
		if id % 5 == 1:
			draw_rect(Rect2(7, 22, 20, 6), hair) # beard
		var eye := _c("1a1a1e")
		draw_rect(Rect2(12, 17, 3, 3), eye)
		draw_rect(Rect2(20, 17, 3, 3), eye)
		draw_rect(Rect2(6, 3, 22, 8), hat)
		match job:
			"engineer", "deck":
				draw_rect(Rect2(4, 10, 26, 3), hat.darkened(0.2))
			"pilot":
				draw_rect(Rect2(4, 5, 26, 7), hat)
				draw_rect(Rect2(8, 9, 18, 4), _c("2f6f86"))
			"gunner":
				draw_rect(Rect2(3, 10, 5, 12), hat.darkened(0.25)) # ear protection
				draw_rect(Rect2(26, 10, 5, 12), hat.darkened(0.25))
			"soldier":
				draw_rect(Rect2(5, 9, 24, 4), hat.darkened(0.25))
