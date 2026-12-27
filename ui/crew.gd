class_name UiCrew
extends Control
## The crew: all people in five groups, who has which post, what each of them does now, and three orders for all. Fires and damage are at the top.
## A click on a person opens the choice of another job.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const AMBER := Color("e8c25a")
const GROUP := {"engineer": "Engineers", "gunner": "Gunners", "deck": "Deck crew", "pilot": "Pilots", "soldier": "Soldiers"}
const SKILL := [["New", AMBER], ["Trained", T.MUTED], ["Skilled", T.TEAL], ["Expert", T.ORANGE_HI]]
## what the people do who run no equipment: "3 free to repair and build"
const FREE := {"engineer": "free to repair and build", "gunner": "more help to load the guns", "deck": "free to load the planes", "pilot": "free to fly planes", "soldier": "free for teams on land and robot tanks"}
const NONE := {"engineer": "Nobody is free to repair and build", "gunner": "Nobody is free to help", "deck": "Nobody is free to load the planes", "pilot": "Nobody is free to fly", "soldier": "Nobody is free"}
## how fast each group does its work: a key of Ent.hands, the words in the group, the short words
const SPEED := {"engineer": ["repair", "Repair speed", "repair"], "gunner": ["guns", "Guns load at", "guns"], "deck": ["deck", "Deck speed", "planes ready"]}
const ICON := {"engineer": "repair", "gunner": "weapons", "deck": "load", "pilot": "striker", "soldier": "robots"}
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
var learn: Learn ## the choice of another job for one person
var focus := 0 ## id of the person that the keys are on, 0 = nobody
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
	about = K.wrap("One person has one post. Click a person to teach another job. Manpower are recruits who wait.", 16, T.MUTED)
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
	learn = Learn.new()
	learn.own = self
	add_child(learn)
	visibility_changed.connect(func() -> void:
		if not visible:
			learn.close()
			focus = 0)
	place()


func _draw() -> void: # the console behind has large words: only a glow of it remains
	draw_rect(Rect2(Vector2.ZERO, size), Color(T.BG, T.COVER))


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


## "Repair 90% → 72%, guns 80% → 100%": when this person has learned the other job. "" = no change.
## The rules calculate with the person as they will be, then all is as before.
func speeds(p: Person, job: String) -> String:
	var was := RefitRules.after(ui.sim).hands as Dictionary
	var old := [p.job, p.skill, p.task]
	p.job = job
	p.skill = 0.0
	p.task = "watch"
	var then := RefitRules.after(ui.sim).hands as Dictionary
	p.job = old[0]
	p.skill = old[1]
	p.task = old[2]
	var out: PackedStringArray = []
	for one: Array in SPEED.values():
		var a := roundi(was[one[0]] * 100.0)
		var b := roundi(then[one[0]] * 100.0)
		if a != b:
			out.append("%s %d%% → %d%%" % [one[2], a, b])
	var words := ", ".join(out)
	return words.substr(0, 1).to_upper() + words.substr(1)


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
	for p in _sorted(crew):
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
			groups[job].rows[i].put(p, ui.sim.t, post_words(p))
		K.put(groups[job].count, "%d" % n if n == by[job].size() else "%d of %d" % [n, by[job].size()])
		K.tint(groups[job].count, T.MUTED if n == by[job].size() else T.DANGER)
	K.put(fit, "A new person costs 1 Manpower" if gone else "All %d are fit" % crew.people.size() if well == crew.people.size() else "%d of %d are fit" % [well, crew.people.size()])
	_show_needs()
	_show_alerts(crew)
	_fit_height()
	learn.refresh()
	for what in picks:
		var now: String = {"repair": crew.fix_first, "fire": crew.fire_rule, "ready": crew.ready_first}[what]
		for o: Array in ORDERS[what][1]:
			picks[what].cards[o[0]].selected = o[0] == now
			if o[0] == now:
				K.put(picks[what].text, o[2])


## The dead first, then the people with a post, then the others.
func _sorted(crew: ShipCrew) -> Array[Person]:
	var out: Array[Person] = []
	for part in 3:
		for p in crew.people:
			if part == (0 if not p.alive() else 1 if crew.posts.has(p.id) else 2):
				out.append(p)
	return out


## The equipment that this person runs: "workshop", or two things for an expert, or "".
func post_words(p: Person) -> String:
	var r := ui.refit()
	var names := PackedStringArray()
	if r != null:
		for id: String in ui.me().crew.posts.get(p.id, []):
			if r.slots[id].item != "" and UiPlace.name_of(r.slots[id]).to_lower() not in names:
				names.append(UiPlace.name_of(r.slots[id]).to_lower())
	return " and ".join(names)


## The posts of the equipment that runs now: see CrewRules.posts(). {} without shipbuilding.
func posts() -> Dictionary:
	return CrewRules.posts(ui.sim) if ui.refit() != null and ui.me().crew != null else {}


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
	var all := posts()
	for job: String in all:
		if all[job].filled < all[job].need:
			out.append("%d of %d posts for %s are empty" % [all[job].need - all[job].filled, all[job].need, GROUP[job].to_lower()])
	return out


## Under the name of each group: its posts, and what the others do.
func _show_needs() -> void:
	var all := posts()
	var high := 0.0
	for job: String in GROUP:
		var l: Label = groups[job].need
		var q: Dictionary = all.get(job, {"need": 0, "filled": 0, "free": groups[job].rows.size()})
		var few: bool = q.filled < q.need
		var words: String = "%d %s" % [q.free, FREE[job]] if q.free > 0 else NONE[job]
		if few:
			words = "Posts %d of %d: too few people" % [q.filled, q.need]
		elif q.need > 0:
			words = "Posts %d of %d. " % [q.filled, q.need] + words
		if SPEED.has(job) and not all.is_empty():
			words += ". %s %d%%" % [SPEED[job][1], roundi(ui.carrier().hands.get(SPEED[job][0], 1.0) * 100.0)]
		K.put(l, words)
		K.tint(l, T.DANGER if few else AMBER if q.free == 0 and job != "gunner" else T.MUTED)
		var f := l.get_theme_font("font")
		high = maxf(high, f.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, WIDE, l.get_theme_font_size("font_size")).y)
	for job: String in GROUP: # the people of all groups begin at the same height
		groups[job].need.custom_minimum_size.y = high


# ---------- keys ----------

## Arrows and WASD go from person to person, Enter opens the choice of another job. In the choice they go up and down.
func key(k: Key) -> bool:
	var act := Keys.action(k)
	var enter := k in [KEY_ENTER, KEY_KP_ENTER]
	if learn.who != 0:
		if enter:
			learn.pick(learn.focus)
		elif act in ["forward", "back"]:
			learn.step(1 if act == "back" else -1)
		elif act not in ["left", "right"]:
			return false
		return true
	if ui.me().crew == null or not enter and act not in ["forward", "back", "left", "right"]:
		return false
	var jobs := GROUP.keys()
	var x := 0
	var y := -1
	for i in jobs.size():
		for q in groups[jobs[i]].rows.size():
			if focus != 0 and groups[jobs[i]].rows[q].visible and groups[jobs[i]].rows[q].who == focus:
				x = i
				y = q
	if enter and y >= 0:
		groups[jobs[x]].rows[y].use()
		return true
	if y < 0:
		y = 0
	else:
		x = clampi(x + (1 if act == "right" else -1 if act == "left" else 0), 0, jobs.size() - 1)
		y += 1 if act == "back" else -1 if act == "forward" else 0
	var most: int = groups[jobs[x]].rows.filter(func(one: Row) -> bool: return one.visible).size() - 1
	var row: Row = groups[jobs[x]].rows[clampi(y, 0, most)]
	focus = row.who
	ui.sound.emit("click")
	refresh()
	scroll.ensure_control_visible(row)
	return true


## Esc: first out of the choice.
func back() -> bool:
	if learn.who == 0:
		return false
	learn.close()
	return true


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
		"learn":
			return "Learns the new job"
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


## One person: face, name, post or work, and health. A click opens the choice of another job. A dead one has the button for a new one.
class Row:
	extends PanelContainer
	var own: UiCrew
	var job := ""
	var who := 0
	var hot := false
	var dead := false
	var face: Face
	var name_l: Label
	var star: TextureRect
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
		star = K.icon("star", 14, T.ORANGE_HI)
		skill = K.label("", 16, T.MUTED, "cond")
		what = K.label("", 16, T.MUTED)
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # two lines for an expert with two posts
		what.add_theme_constant_override("line_spacing", -3)
		bar = UiBar.make(5)
		bar.custom_minimum_size.x = 30
		bar.size_flags_horizontal = SIZE_SHRINK_END
		btn = K.button("Hire  1", "men", "MainButton", func(): own.hire(job))
		btn.icon = UiIcons.tex("men", 16 * maxf(1.0, T.k))
		btn.tooltip_text = "A new person comes in 1 minute. It costs 1 Manpower"
		add_child(K.row(10, [face, K.grow(K.col(-1, [K.row(6, [K.grow(name_l), star, skill, bar]), what])), btn]))
		mouse_entered.connect(func() -> void: hot = true; own.refresh())
		mouse_exited.connect(func() -> void: hot = false; own.refresh())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			accept_event()
			own.focus = 0
			use()

	## A click or Enter
	func use() -> void:
		if btn.visible:
			own.hire(job)
		elif dead:
			own.ui.sound.emit("no")
		else:
			own.ui.sound.emit("click")
			own.learn.open(who, self)

	func put(p: Person, t: float, post: String) -> void:
		who = p.id
		dead = not p.alive()
		var bad := not dead and (p.hp < CrewRules.LIMIT or p.task in ["heal", "carried"])
		var busy := p.task in ["repair", "build", "fire", "shoot", "fuel", "arm"]
		K.put(name_l, p.name)
		K.put(what, ("New one in %d s" % maxi(1, ceili(p.relief - t)) if p.relief > 0.0 else "Dead") if dead else "Learns the job, %d s" % maxi(1, ceili(p.learns - t)) if p.task == "learn" else words(p, post))
		btn.visible = dead and p.relief == 0.0
		bar.visible = not dead and p.hp < 99.0 # no bar: healthy
		skill.visible = not dead and not (T.k > 1.2 and CrewRules.expert(p)) # with large text the star is enough
		var expert := CrewRules.expert(p)
		var level: Array = SKILL[3 if expert else clampi(floori(p.skill), 0, 2)]
		star.visible = expert and not dead
		K.put(skill, level[0])
		K.tint(skill, level[1])
		mouse_default_cursor_shape = CURSOR_ARROW if dead else CURSOR_POINTING_HAND
		tooltip_text = "" if dead else "%s%s. %s\nClick: learn another job" % [p.name, ": runs the " + post if post != "" else "", "Expert: fills two posts at the same time" if expert else "Skill: %s. People learn when they work" % level[0].to_lower()]
		bar.put(p.hp / 100.0, K.hp_color(p.hp / 100.0))
		var on: bool = own.focus == who or own.learn.who == who
		var look := "%d %s%s%s%s%s%s%s" % [p.id, dead, bad, busy, p.task == "rest", post != "", on, hot]
		if look == _look:
			return
		_look = look
		var st := T.box(Color(T.RAISED_LO, 0.8) if dead else T.DANGER_BG if bad else T.RAISED, T.DANGER if dead or bad else T.TEAL if busy or post != "" else T.LINE, 0, Vector2(8, 3))
		if hot and not dead:
			st.bg_color = st.bg_color.lightened(0.06)
		st.border_width_left = 4
		st.content_margin_left = 10
		if on: # the keys are here
			st.border_color = T.ORANGE_HI
			st.set_border_width_all(2)
			st.border_width_left = 4
		add_theme_stylebox_override("panel", st)
		K.tint(name_l, T.FAINT if dead else T.TEXT)
		K.tint(what, T.DANGER if dead else Color("ffd9d2") if bad else T.TEAL if busy or post != "" else T.MUTED)
		face.put(p, dead)

	## With a post: which one. Else what the person does now.
	static func words(p: Person, post: String) -> String:
		if post == "" or p.task not in ["watch", "shoot", "rest"]:
			return UiCrew.does(p)
		return "Rests. Post: " + post if p.task == "rest" else "Runs the " + post


## The choice of another job for one person, next to the row.
class Learn:
	extends Control
	var own: UiCrew
	var who := 0 ## id of the person, 0 = closed
	var focus := -1
	var box: PanelContainer
	var cards: Array = [] ## [job, UiCard, Label with the reason]
	var _key := ""
	var _at := Rect2()

	func _ready() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_STOP # a click next to it closes it
		visible = false
		box = PanelContainer.new()
		box.add_theme_stylebox_override("panel", T.box(T.BG, T.FAINT, 1, Vector2(16, 12)))
		add_child(box)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(T.BG, 0.55))

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			close()

	func open(id: int, row: Control) -> void:
		who = id
		focus = -1
		_key = ""
		_at = row.get_global_rect()
		visible = true
		own.refresh()

	func close() -> void:
		if who == 0:
			return
		who = 0
		visible = false
		own.refresh()

	func _person() -> Person:
		for p: Person in own.ui.me().crew.people:
			if p.id == who:
				return p
		return null

	func refresh() -> void:
		if who == 0:
			return
		var p := _person()
		if p == null or not p.alive():
			close()
			return
		var all := own.posts()
		var why := {}
		for job: String in GROUP:
			if job != p.job:
				why[job] = CrewRules.can_change(own.ui.sim, who, job) if not all.is_empty() else "This is not possible."
		var key := str([p.id, p.job, CrewRules.expert(p), own.post_words(p), all, why, own.ui.carrier().hands])
		if key != _key:
			_key = key
			_fill(p, all, why)
		for i in cards.size():
			cards[i][1].selected = i == focus

	func _fill(p: Person, all: Dictionary, why: Dictionary) -> void:
		K.clear(box)
		cards.clear()
		var face := Face.new()
		face.custom_minimum_size = Vector2(34, 38)
		face.put(p, false)
		var x := K.button("", "", "FlatButton", close)
		x.icon = UiIcons.tex("close", 14)
		x.tooltip_text = "Close (Esc)"
		var post := own.post_words(p)
		var job: String = CrewRules.JOBS[p.job].name if p.job != "deck" else "Deck hand"
		var col := K.col(7, [K.row(10, [face, K.grow(K.col(-2, [K.label(p.name, 20, T.TEXT, "title"), K.label("%s. %s" % [job, "Runs the " + post if post != "" else "Runs no equipment"], 16, T.MUTED)])), x]), K.line()])
		col.add_child(K.row(5, [K.grow(K.label("Learn another job", 18, T.TEXT, "bold")), K.icon("men", 15, T.GOOD), K.label("%d" % CrewRules.TRAIN_MEN, 18, T.TEXT, "num"), K.gap(0, 4), K.icon("clock", 15, T.MUTED), K.label("%d s" % CrewRules.TRAIN_TIME, 18, T.MUTED, "num")]))
		var note := "The star is lost: the skill begins at New" if CrewRules.expert(p) else "The skill begins at New"
		col.add_child(K.wrap(note, 16, AMBER if CrewRules.expert(p) else T.MUTED))
		if post != "" and all[p.job].free == 0:
			col.add_child(K.wrap("Nobody is free to take the post after that", 16, AMBER))
		var same: Array = why.values()
		var one: bool = same[0] != "" and same.all(func(w: String) -> bool: return w == same[0])
		if one:
			col.add_child(K.wrap(same[0], 16, AMBER, "medium"))
		for q: String in why:
			var there: Dictionary = all.get(q, {"need": 0, "filled": 0, "free": 0, "people": 0})
			var few: bool = there.filled < there.need
			var words := "Posts %d of %d" % [there.filled, there.need] if few else "%d free" % there.free
			var name: String = CrewRules.JOBS[q].name if q != "deck" else "Deck hand"
			var reason := K.wrap(why[q], 16, AMBER)
			reason.visible = why[q] != "" and not one
			var i := cards.size()
			var speed := K.wrap(own.speeds(p, q) if not all.is_empty() else "", 16, T.TEXT if why[q] == "" else T.MUTED)
			speed.visible = speed.text != ""
			var col2 := K.col(0, [K.row(8, [K.grow(K.label(name, 17, T.TEXT if why[q] == "" else T.MUTED, "medium")), K.label(words, 16, T.DANGER if few else T.MUTED)]), speed, reason])
			col2.alignment = BoxContainer.ALIGNMENT_CENTER
			var c := UiCard.make(K.row(10, [K.icon(ICON[q], 20, T.TEXT if why[q] == "" else T.FAINT), K.grow(col2)]), pick.bind(i), Vector2(12, 5))
			c.off = why[q] != ""
			cards.append([q, c])
			col.add_child(c)
		box.add_child(col)
		box.custom_minimum_size.x = 340.0 * maxf(1.0, T.k)
		_put.call_deferred()

	## Next to the row, at the side with room
	func _put() -> void:
		box.size = Vector2.ZERO
		var x := _at.end.x + 8.0
		if x + box.size.x > size.x - T.EDGE:
			x = _at.position.x - 8.0 - box.size.x
		var low := size.y - T.EDGE - own.ui.strip.height() - 10.0
		box.position = Vector2(x, clampf(_at.position.y, T.u(T.TOP) + 8.0, maxf(T.u(T.TOP) + 8.0, low - box.size.y))).round()

	func step(by: int) -> void:
		focus = clampi(focus + by, 0, cards.size() - 1)
		refresh()

	func pick(i: int) -> void:
		if i < 0:
			step(1)
			return
		if own.ui.result(CrewRules.change_job(own.ui.sim, who, cards[i][0]), "ready"):
			own.ui.used["learn"] = true
			close()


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
