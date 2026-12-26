class_name UiSettings
extends RefCounted
## The settings of the player, saved in user://settings.cfg.

signal changed(key: String, value: Variant)

static var file := "user://settings.cfg" ## tests use another one
const DEFAULTS := {
	"mouse": 100, ## percent
	"invert": false,
	"fov": 70,
	"text": 100, ## percent
	"vol_main": 80,
	"vol_fx": 90,
	"vol_room": 70,
	"quality": 1, ## 0 low, 1 medium, 2 high
	"full_screen": true,
}

var values := DEFAULTS.duplicate()


func get_value(key: String) -> Variant:
	return values[key]


func put(key: String, value: Variant) -> void:
	if values[key] == value:
		return
	values[key] = value
	save()
	changed.emit(key, value)


func save() -> void:
	var f := ConfigFile.new()
	for k in values:
		f.set_value("settings", k, values[k])
	for act in Keys.own:
		f.set_value("keys", act, int(Keys.own[act]))
	f.save(file)


func load_file() -> void:
	var f := ConfigFile.new()
	if f.load(file) != OK:
		return
	for k in DEFAULTS:
		var v = f.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]):
			values[k] = v
	values["text"] = clampi(values["text"], 90, 140)
	Keys.own.clear()
	for act in Keys.actions():
		var k = f.get_value("keys", act, 0)
		if k is int and k > 0 and k not in Keys.FIXED:
			Keys.put(act, k)
