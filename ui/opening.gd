class_name UiOpening
extends Control
## The card at the start of a new war: who you are, the aim, the first job. Game stops the time while it is open.
## A click or Enter closes it.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")

signal opened(on: bool) ## Game shows the pointer while the card is open

var ui: Ui
var open := false
var start_btn: Button
var _texts: Array[Label] = []


## [icon, title, words]
static func lines(s: Sim = null) -> Array:
	return [
		["carrier", "You", "You are the captain of an old cargo ship with %d people. The navy is gone." % RefitRules.BEDS],
		["take", "Your aim", "Sink the enemy carrier. The island Kettle powers its shield: take Kettle. After %d minutes the shield fails by itself, and the carrier comes for you." % int(Rules.LAST_BATTLE / 60.0)],
		["radio", "Your enemy", "%s leads the enemy.%s You will hear her on the radio." % [Rival.TITLE, " " + Rival.ABOUT[Rival.character(s)] if s else ""]],
		["star", "Your first job", Keys.fill("An enemy gunboat comes. Press {to_weapons} and fire. Then repair your ship.")],
	]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(T.BG, 0.55)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var mid := CenterContainer.new()
	mid.mouse_filter = MOUSE_FILTER_IGNORE
	mid.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(mid)
	var c := K.col(18, [K.label("Your orders", 40, T.TEXT, "title")])
	for l: Array in lines(ui.sim as Sim):
		var words := K.wrap(l[2], 19, T.TEXT)
		words.custom_minimum_size.x = 620.0 * T.k
		_texts.append(words)
		c.add_child(K.row(18, [K.icon(l[0], 32, T.ORANGE_HI), K.col(0, [K.label(l[1], 21, T.TEXT, "title"), words])]))
	start_btn = K.button("Start", "", "MainButton", close)
	start_btn.custom_minimum_size = Vector2(220, T.u(54))
	start_btn.add_theme_font_size_override("font_size", T.fs(21))
	start_btn.size_flags_horizontal = SIZE_SHRINK_BEGIN
	c.add_child(K.row(16, [start_btn, K.label("or press Enter", 16, T.MUTED)]))
	var card := K.panel(Vector2(36, 28), T.PANEL_CARD)
	card.mouse_filter = MOUSE_FILTER_IGNORE # a click on the card closes it too
	card.add_child(c)
	mid.add_child(card)
	look()


func look() -> void:
	visible = open and ui.mode == "bridge"


func show_card() -> void:
	var now := lines(ui.sim as Sim) # the enemy is another one in each war
	for i in now.size():
		_texts[i].text = now[i][2]
	open = true
	look()
	opened.emit(true)


func close() -> void:
	if not open:
		return
	open = false
	look()
	ui.sound.emit("ready")
	opened.emit(false)


func key(k: Key) -> void:
	if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or Keys.action(k) == "use":
		close()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()
