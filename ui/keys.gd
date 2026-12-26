class_name Keys
extends RefCounted
## The one table of all keys. Game and Pilot ask it what a key does, and all hints, help pages and goals ask it for the name of a key.
## In a text, {home} becomes the present key of the action "home". One key has one job in the whole game.

## action: [words, key, second key that always works]
const LIST := {
	"forward": ["Forward, faster", KEY_W, KEY_UP],
	"back": ["Back, slower", KEY_S, KEY_DOWN],
	"left": ["Left", KEY_A, KEY_LEFT],
	"right": ["Right", KEY_D, KEY_RIGHT],
	"run": ["Walk faster", KEY_SHIFT, KEY_NONE],
	"use": ["Use, or leave", KEY_E, KEY_NONE],
	"pause": ["Stop the time", KEY_SPACE, KEY_NONE],
	"help": ["Show the keys", KEY_H, KEY_NONE],
	"zoom": ["Zoom on, off", KEY_V, KEY_NONE],
	"autopilot": ["Autopilot", KEY_F, KEY_NONE],
	"missile": ["Cruise missile", KEY_R, KEY_NONE],
	"torpedo": ["Torpedo", KEY_G, KEY_NONE],
	"decoys": ["Decoys", KEY_Z, KEY_NONE],
	"next": ["Next vehicle", KEY_TAB, KEY_NONE],
	"home": ["Bring it home", KEY_B, KEY_NONE],
	"supplies": ["Supplies: goods in and out", KEY_C, KEY_NONE],
}
## These keep their job, so the player always finds the way out.
const FIXED := [KEY_ESCAPE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_CTRL, KEY_META, KEY_CAPSLOCK]
const WALK := "{forward} {left} {back} {right}"

## The keys of each station: [keys, words]. For the key H and the Controls page.
const PAGES := {
	"all": ["Everywhere", [["{stations}", "open a station"], ["{use}", "use, or leave a station"], ["Esc", "one step back"], ["{pause}", "stop the time"], ["{decoys}", "decoys against missiles"], ["{supplies}", "supplies: what comes in and goes out"], ["{help}", "show the keys"]]],
	"bridge": ["Bridge", [[WALK, "walk"], ["{run}", "walk faster"], ["Mouse", "look around"], ["{use}", "use a console, talk, build, take the lift"]]],
	"helm": ["Helm", [["{forward} {back}", "engine"], ["{left} {right}", "steer"], ["{autopilot}", "sail to the island in view"], ["{zoom}", "zoom on, off"], ["Pinch", "zoom"], ["Hold right", "zoom for a moment"]]],
	"map": ["Map", [["Click, drag", "select"], ["Right click", "give an order"], ["Shift", "add to it"], ["Two fingers", "move the map"], ["Pinch, wheel", "zoom"], ["{home}", "bring the selected units home"], ["{missile}", "missile, then click an enemy"]]],
	"weapons": ["Weapons", [["Click", "deck gun"], ["{zoom}", "zoom on, off"], ["Pinch", "zoom"], ["Hold right", "zoom for a moment"], ["{forward} {back}", "engine of the ship"], ["{left} {right}", "turn the ship"], ["{missile}", "cruise missile"], ["{torpedo}", "torpedo"], ["{decoys}", "decoys"]]],
	"vehicles": ["Vehicles", [[WALK, "drive"], ["Click", "fire"], ["{zoom}", "zoom on, off"], ["Pinch", "zoom"], ["Hold right", "zoom for a moment"], ["{next}", "next vehicle"], ["{home}", "bring it home"], ["{missile}", "missile at the enemy in view"]]],
	"plane": ["Planes", [["Mouse", "fly there"], ["{forward} {back}", "faster, slower"], ["Click", "fire"], ["Right click", "camera under the plane"], ["{zoom}", "zoom on, off"], ["{missile}", "missile at the enemy in view"], ["{next}", "next vehicle"], ["{home}", "bring it home"]]],
	"camera": ["Camera under a plane", [["Click", "deck gun, on a target"], ["{missile}", "cruise missile"], ["{zoom}", "zoom on, off"], ["Pinch, wheel", "zoom"], ["Right click", "camera off"], ["{home}", "bring it home"]]],
	"hangar": ["Hangar", [["Click Build", "a new unit"], ["Click a weapon", "for the next unit"], ["{to_map}", "map, to send units"]]],
	"engine": ["Power", [["Click, drag", "set the power"]]],
	"crew": ["Crew", [["Click", "give an order or hire"]]],
	"ship": ["Ship", [["Click", "a place, then what to build"], [WALK, "from place to place"], ["Enter", "into the list, build it"]]],
}
## At most three hints for the first visits of a station
const HINTS := {
	"bridge": [[WALK, "walk"], ["{use}", "use a console, talk"], ["{help}", "all keys"]],
	"helm": [["{forward} {back}", "engine"], ["{left} {right}", "steer"], ["{autopilot}", "sail to an island"]],
	"weapons": [["Click", "fire"], ["{zoom}", "zoom"], [WALK, "steer the ship"]],
	"vehicles": [["{zoom}", "zoom"], ["{home}", "bring it home"], ["{use}", "leave"]],
	"plane": [["Right click", "camera"], ["{zoom}", "zoom"], ["{home}", "bring it home"]],
}

static var own := {} ## action -> key. Only those that the player changed


## All actions, with one for each station: to_helm, to_map and so on.
static func actions() -> Array:
	return LIST.keys() + Ui.STATIONS.map(func(s: Array) -> String: return "to_" + s[0])


static func words(act: String) -> String:
	for s in Ui.STATIONS:
		if act == "to_" + s[0]:
			return s[1]
	return LIST[act][0]


static func standard(act: String) -> Key:
	for i in Ui.STATIONS.size():
		if act == "to_" + Ui.STATIONS[i][0]:
			return (KEY_1 + i) as Key
	return LIST[act][1]


static func key(act: String) -> Key:
	return own.get(act, standard(act))


## The action of a key, or "".
static func action(k: Key) -> String:
	for act in LIST:
		if LIST[act][2] == k and k != KEY_NONE:
			return act
	for act: String in own: # a new action of a later version must not take the key that the player chose
		if own[act] == k:
			return act
	for act in actions():
		if key(act) == k:
			return act
	return ""


static func down(act: String) -> bool:
	return Input.is_physical_key_pressed(key(act)) or LIST[act][2] != KEY_NONE and Input.is_physical_key_pressed(LIST[act][2])


## Another action with the same key, or "".
static func clash(act: String, k := key(act)) -> String:
	for other in actions():
		if other != act and key(other) == k:
			return other
	return ""


static func put(act: String, k: Key) -> void:
	if k == standard(act):
		own.erase(act)
	else:
		own[act] = k


## The two actions change their keys, so none is left without one.
static func swap(act: String, other: String) -> void:
	var k := key(act)
	put(act, key(other))
	put(other, k)


## What is written on the key, also on a keyboard with another order of letters.
static func name_of(k: Key) -> String:
	if k in [KEY_SPACE, KEY_TAB, KEY_SHIFT, KEY_ALT]:
		return {KEY_SPACE: "Space", KEY_TAB: "Tab", KEY_SHIFT: "Shift", KEY_ALT: "Option" if OS.get_name() == "macOS" else "Alt"}[k]
	var l := DisplayServer.keyboard_get_label_from_physical(k) if DisplayServer.get_name() != "headless" else k
	return OS.get_keycode_string(l if l != KEY_NONE else k)


static func label(act: String) -> String:
	return name_of(key(act))


## Puts the names of the keys into a text.
static func fill(text: String) -> String:
	if not text.contains("{"):
		return text
	if text.contains("{stations}"):
		text = text.replace("{stations}", stations())
	for act in actions():
		if text.contains("{" + act + "}"):
			text = text.replace("{" + act + "}", label(act))
	return text


## "1 to 6", or all of them when the player changed one.
static func stations() -> String:
	var l: Array = Ui.STATIONS.map(func(s: Array) -> String: return label("to_" + s[0]))
	for s in Ui.STATIONS:
		if own.has("to_" + s[0]):
			return " ".join(l)
	return "%s to %s" % [l[0], l[-1]]
