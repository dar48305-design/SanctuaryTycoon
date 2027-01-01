extends Node

## Loads static JSON game data (classes, zones, items, skills) from res://data/.

signal data_loaded

const CLASSES_PATH := "res://data/classes.json"
const ZONES_PATH := "res://data/zones.json"
const ITEMS_PATH := "res://data/items.json"
const SKILLS_PATH := "res://data/skills.json"
const RELICS_PATH := "res://data/relics.json"
const QUESTS_PATH := "res://data/quests.json"
const HUNTING_PATH := "res://data/hunting.json"
const FIELD_BOSS_PATH := "res://data/field_boss.json"

var classes: Dictionary = {}
var zones: Dictionary = {}
var items: Dictionary = {}
var skills: Dictionary = {}
var relics: Dictionary = {}
var relic_sets: Dictionary = {}
var quests: Dictionary = {}
var difficulties: Dictionary = {}
var densities: Dictionary = {}
var bosses: Dictionary = {} # keyed by zone_id (int)
var is_loaded: bool = false


func _ready() -> void:
	load_all()


func load_all() -> bool:
	classes.clear()
	zones.clear()
	items.clear()
	skills.clear()
	relics.clear()
	relic_sets.clear()
	quests.clear()
	difficulties.clear()
	densities.clear()
	bosses.clear()

	var ok_classes := _load_string_indexed(CLASSES_PATH, "classes", classes)
	var ok_zones := _load_int_indexed(ZONES_PATH, "zones", zones)
	var ok_items := _load_string_indexed(ITEMS_PATH, "items", items)
	var ok_skills := _load_skills(SKILLS_PATH)
	var ok_relics := _load_relics(RELICS_PATH)
	var ok_quests := _load_string_indexed(QUESTS_PATH, "quests", quests)
	var ok_hunting := _load_string_indexed(HUNTING_PATH, "difficulties", difficulties) and _load_string_indexed(HUNTING_PATH, "densities", densities)
	var ok_bosses := _load_field_bosses()

	is_loaded = ok_classes and ok_zones and ok_items and ok_skills and ok_relics and ok_quests and ok_hunting and ok_bosses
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


func get_all_difficulties() -> Dictionary:
	return difficulties


func get_difficulty_data(difficulty_id: String) -> Dictionary:
	return difficulties.get(difficulty_id, {})


func get_all_densities() -> Dictionary:
	return densities


func get_density_data(density_id: String) -> Dictionary:
	return densities.get(density_id, {})


func get_field_boss_data(zone_id: int) -> Dictionary:
	return bosses.get(zone_id, {})


func get_all_bosses() -> Dictionary:
	return bosses


func get_item_data(item_id: String) -> Dictionary:
	return items.get(item_id, {})


func get_relic_data(relic_id: String) -> Dictionary:
	return relics.get(relic_id, {})


func get_all_relics() -> Dictionary:
	return relics


func get_relic_set_data(set_id: String) -> Dictionary:
	return relic_sets.get(set_id, {})


func get_all_quests() -> Dictionary:
	return quests


func get_all_items() -> Dictionary:
	return items


## Returns the list of tiers for a class. Each tier: { tier, level_req, branches: [...] }.
func get_class_skill_tiers(class_id: String) -> Array:
	var raw: Variant = skills.get(class_id, [])
	if typeof(raw) == TYPE_ARRAY:
		return raw as Array
	return []


func get_skill_tier(class_id: String, tier: int) -> Dictionary:
	for raw in get_class_skill_tiers(class_id):
		if typeof(raw) == TYPE_DICTIONARY and int((raw as Dictionary).get("tier", 0)) == tier:
			return raw as Dictionary
	return {}


func get_skill_data(class_id: String, branch_id: String) -> Dictionary:
	for raw_tier in get_class_skill_tiers(class_id):
		if typeof(raw_tier) != TYPE_DICTIONARY:
			continue
		var tier_data: Dictionary = raw_tier
		var branches: Variant = tier_data.get("branches", [])
		if typeof(branches) != TYPE_ARRAY:
			continue
		for raw_branch in branches:
			if typeof(raw_branch) == TYPE_DICTIONARY and str((raw_branch as Dictionary).get("id", "")) == branch_id:
				var out: Dictionary = (raw_branch as Dictionary).duplicate(true)
				out["tier"] = int(tier_data.get("tier", 1))
				out["level_req"] = int(tier_data.get("level_req", 1))
				return out
	return {}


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


func _load_relics(path: String) -> bool:
	if not _load_string_indexed(path, "relics", relics):
		return false
	var root := _read_json_dict(path)
	var raw_sets: Variant = root.get("sets", [])
	if typeof(raw_sets) == TYPE_ARRAY:
		for entry in (raw_sets as Array):
			if typeof(entry) == TYPE_DICTIONARY and entry.has("id"):
				relic_sets[str(entry["id"])] = entry
	return true


func _load_field_bosses() -> bool:
	var root := _read_json_dict(FIELD_BOSS_PATH)
	if root.is_empty():
		return false
	var entries: Variant = root.get("bosses", null)
	if typeof(entries) != TYPE_ARRAY:
		push_error("DataLoader: missing array 'bosses' in %s" % FIELD_BOSS_PATH)
		return false
	for entry in (entries as Array):
		if typeof(entry) == TYPE_DICTIONARY and entry.has("zone_id"):
			bosses[int(entry["zone_id"])] = entry
	return not bosses.is_empty()


func _load_skills(path: String) -> bool:
	var root := _read_json_dict(path)
	if root.is_empty():
		return false
	var raw_classes: Variant = root.get("classes", null)
	if typeof(raw_classes) != TYPE_DICTIONARY:
		push_error("DataLoader: missing object 'classes' in %s" % path)
		return false
	for class_id in (raw_classes as Dictionary).keys():
		var tiers: Variant = (raw_classes as Dictionary)[class_id]
		if typeof(tiers) == TYPE_ARRAY:
			skills[str(class_id)] = tiers
	return not skills.is_empty()
