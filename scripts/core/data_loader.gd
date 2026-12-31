extends Node

## Loads static JSON game data (classes, zones, items) from res://data/.

signal data_loaded

const CLASSES_PATH := "res://data/classes.json"
const ZONES_PATH := "res://data/zones.json"
const ITEMS_PATH := "res://data/items.json"

var classes: Dictionary = {}
var zones: Dictionary = {}
var items: Dictionary = {}
var is_loaded: bool = false


func _ready() -> void:
	load_all()


func load_all() -> bool:
	classes.clear()
	zones.clear()
	items.clear()

	var ok_classes := _load_string_indexed(CLASSES_PATH, "classes", classes)
	var ok_zones := _load_int_indexed(ZONES_PATH, "zones", zones)
	var ok_items := _load_string_indexed(ITEMS_PATH, "items", items)

	is_loaded = ok_classes and ok_zones and ok_items
	if is_loaded:
		data_loaded.emit()
	return is_loaded


func get_class_data(class_id: String) -> Dictionary:
	return classes.get(class_id, {})


func get_all_classes() -> Dictionary:
	return classes


func get_zone_data(zone_id: int) -> Dictionary:
	return zones.get(zone_id, {})


func get_all_zones() -> Dictionary:
	return zones


func get_item_data(item_id: String) -> Dictionary:
	return items.get(item_id, {})


func get_all_items() -> Dictionary:
	return items


func _read_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: missing file at %s" % path)
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DataLoader: failed to open %s (err=%d)" % [path, FileAccess.get_open_error()])
		return {}

	var content := file.get_as_text()
	file.close()

	var json := JSON.new()
	var err := json.parse(content)
	if err != OK:
		push_error("DataLoader: JSON parse error in %s at line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}

	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("DataLoader: root JSON must be a Dictionary in %s" % path)
		return {}

	return json.data


func _load_string_indexed(path: String, list_key: String, target: Dictionary) -> bool:
	var root := _read_json_dict(path)
	if root.is_empty():
		return false

	var entries = root.get(list_key, null)
	if typeof(entries) != TYPE_ARRAY:
		push_error("DataLoader: missing array '%s' in %s" % [list_key, path])
		return false

	for entry in entries:
		if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
			var entry_id := str(entry["id"])
			target[entry_id] = entry
	return true


func _load_int_indexed(path: String, list_key: String, target: Dictionary) -> bool:
	var root := _read_json_dict(path)
	if root.is_empty():
		return false

	var entries = root.get(list_key, null)
	if typeof(entries) != TYPE_ARRAY:
		push_error("DataLoader: missing array '%s' in %s" % [list_key, path])
		return false

	for entry in entries:
		if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
			var entry_id := int(entry["id"])
			target[entry_id] = entry
	return true
