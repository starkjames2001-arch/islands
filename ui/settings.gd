class_name UiSettings
extends RefCounted
## The settings of the player, saved in user://settings.cfg.

signal changed(key: String, value: Variant)

const FILE := "user://settings.cfg"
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
	var f := ConfigFile.new()
	for k in values:
		f.set_value("settings", k, values[k])
	f.save(FILE)
	changed.emit(key, value)


func load_file() -> void:
	var f := ConfigFile.new()
	if f.load(FILE) != OK:
		return
	for k in DEFAULTS:
		var v = f.get_value("settings", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]):
			values[k] = v
	values["text"] = clampi(values["text"], 90, 140)
