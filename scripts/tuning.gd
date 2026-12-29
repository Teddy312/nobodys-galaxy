## Settings the player can change while testing, saved on the phone.
class_name Tuning
extends RefCounted

const PATH := "user://tuning.cfg"

## key, label, default, lowest, highest, step
const ITEMS := [
	["turn_speed", "Turn speed", 1.6, 0.6, 3.4, 0.2],
	["thumb_range", "Thumb travel", 220.0, 100.0, 400.0, 20.0],
	["grip", "Grip after turning", 2.2, 0.6, 6.0, 0.4],
	["drift_turn_boost", "Drift turn boost", 1.5, 1.0, 3.0, 0.25],
	["top_speed", "Top speed", 90.0, 40.0, 180.0, 10.0],
	["invert", "Invert up/down", 0.0, 0.0, 1.0, 1.0],
	["sound", "Sound volume", 8.0, 0.0, 10.0, 1.0],
	["music", "Music volume", 6.0, 0.0, 10.0, 1.0],
]

var values := {}
var path := PATH


func _init(file := PATH) -> void:
	path = file
	var cfg := ConfigFile.new()
	cfg.load(path)
	for item in ITEMS:
		values[item[0]] = clampf(float(cfg.get_value("flight", item[0], item[2])), item[3], item[4])


func nudge(key: String, direction: int) -> void:
	for item in ITEMS:
		if item[0] == key:
			values[key] = clampf(snappedf(values[key] + item[5] * direction, 0.01), item[3], item[4])
	_save()


func reset() -> void:
	for item in ITEMS:
		values[item[0]] = item[2]
	_save()


func text(key: String) -> String:
	if key == "invert":
		return "on" if values[key] > 0.5 else "off"
	if values[key] >= 20.0:
		return str(roundi(values[key]))
	return String.num(values[key], 2)


func apply(flight: Flight) -> void:
	for key in ["turn_speed", "grip", "drift_turn_boost", "top_speed"]:
		flight.set(key, values[key])


func _save() -> void:
	var cfg := ConfigFile.new()
	for key in values:
		cfg.set_value("flight", key, values[key])
	cfg.save(path)
