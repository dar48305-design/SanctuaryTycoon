extends Node

## Central runtime state and persistence coordinator matching PLAN.md save schema.

signal resources_changed(resources: Dictionary)
signal church_level_changed(church_level: Dictionary)
signal characters_changed(characters: Array)
signal inventory_changed(inventory: Dictionary)
signal area_changed(area_id: int)
signal game_loaded
signal game_saved

var resources: Dictionary = {}
var church_level: Dictionary = {}
var characters: Array = []
var inventory: Dictionary = {}
var unlocked_zones: Array = []
var current_area: int = 0 # 0 = Church, 1..3 = Zones


func _ready() -> void:
	if not DataLoader.is_loaded:
		DataLoader.load_all()
	if not load_game():
		new_game()


func _notification(what: int) -> void:
	# Android lifecycle safety: persist progress when app goes to background or closes.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func new_game() -> void:
	resources = {
		"gold": 100,
		"faith": 0,
		"materials": 0
	}
	church_level = {
		"main": 1,
		"infirmary": 1,
		"altar": 1
	}
	characters = [
		_create_character_entry("nun_01", "nun", 1, 0)
	]
	inventory = {}
	unlocked_zones = [1, 2, 3]
	current_area = 0
	_emit_all_changed()
	game_loaded.emit()
	save_game()


func to_save_dict() -> Dictionary:
	return {
		"resources": resources.duplicate(true),
		"church_level": church_level.duplicate(true),
		"characters": characters.duplicate(true),
		"inventory": inventory.duplicate(true),
		"unlocked_zones": unlocked_zones.duplicate(true)
	}


func save_game() -> bool:
	var ok := SaveManager.save_data(to_save_dict())
	if ok:
		game_saved.emit()
	return ok


func load_game() -> bool:
	var data := SaveManager.load_data()
	if data.is_empty():
		return false

	resources = _normalize_int_dict(data.get("resources", { "gold": 100, "faith": 0, "materials": 0 }))
	church_level = _normalize_int_dict(data.get("church_level", { "main": 1, "infirmary": 1, "altar": 1 }))
	inventory = _normalize_int_dict(data.get("inventory", {}))

	characters = []
	var raw_chars = data.get("characters", [])
	if typeof(raw_chars) == TYPE_ARRAY:
		for entry in raw_chars:
			if typeof(entry) == TYPE_DICTIONARY:
				characters.append(_normalize_character(entry))

	unlocked_zones = []
	var raw_zones = data.get("unlocked_zones", [1, 2, 3])
	if typeof(raw_zones) == TYPE_ARRAY:
		for z in raw_zones:
			unlocked_zones.append(int(z))
	if unlocked_zones.is_empty():
		unlocked_zones = [1, 2, 3]

	_emit_all_changed()
	game_loaded.emit()
	return true


func set_current_area(area_id: int) -> void:
	if area_id < 0 or area_id > 3:
		return
	if current_area == area_id:
		return
	current_area = area_id
	area_changed.emit(current_area)


func get_resource(key: String) -> int:
	return int(resources.get(key, 0))


func add_resource(key: String, amount: int) -> void:
	if amount == 0:
		return
	resources[key] = max(0, get_resource(key) + amount)
	resources_changed.emit(resources)


func spend_resource(key: String, amount: int) -> bool:
	if amount < 0 or get_resource(key) < amount:
		return false
	resources[key] = get_resource(key) - amount
	resources_changed.emit(resources)
	return true


func get_church_level(building: String = "main") -> int:
	return int(church_level.get(building, 1))


func get_upgrade_cost(building: String = "main") -> int:
	var lv := get_church_level(building)
	return 80 * lv * lv


func upgrade_church(building: String = "main") -> bool:
	var cost := get_upgrade_cost(building)
	if not spend_resource("gold", cost):
		return false
	church_level[building] = get_church_level(building) + 1
	church_level_changed.emit(church_level)
	save_game()
	return true


func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


func add_item(item_id: String, quantity: int = 1) -> void:
	if quantity <= 0 or item_id.is_empty():
		return
	inventory[item_id] = get_item_count(item_id) + quantity
	inventory_changed.emit(inventory)


func remove_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0 or get_item_count(item_id) < quantity:
		return false
	var remaining := get_item_count(item_id) - quantity
	if remaining <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = remaining
	inventory_changed.emit(inventory)
	return true


func get_character(char_id: String) -> Dictionary:
	for entry in characters:
		if str(entry.get("id", "")) == char_id:
			return entry
	return {}


func assign_character_zone(char_id: String, zone_id: int) -> bool:
	if zone_id != 0 and not unlocked_zones.has(zone_id):
		return false
	var entry := get_character(char_id)
	if entry.is_empty():
		return false
	entry["current_zone"] = zone_id
	characters_changed.emit(characters)
	return true


func _create_character_entry(char_id: String, class_id: String, level: int, zone_id: int) -> Dictionary:
	var class_data := DataLoader.get_class_data(class_id)
	var base_stamina := float(class_data.get("base_stamina", 100.0))
	var stats := {
		"max_hp": float(class_data.get("base_hp", 100.0)),
		"max_stamina": base_stamina,
		"purify_power": float(class_data.get("purify_power", 15.0)),
		"move_speed": float(class_data.get("move_speed", 180.0)),
		"purify_range": float(class_data.get("purify_range", 70.0)),
		"aoe_radius": float(class_data.get("aoe_radius", 0.0)),
		"rest_rate": float(class_data.get("rest_rate", 14.0)),
		"buff_multiplier": float(class_data.get("buff_multiplier", 1.0))
	}
	return {
		"id": char_id,
		"class": class_id,
		"level": level,
		"stats": stats,
		"current_zone": zone_id,
		"stamina": base_stamina,
		"equipped_items": []
	}


func _normalize_character(entry: Dictionary) -> Dictionary:
	var class_id := str(entry.get("class", "nun"))
	var level := int(entry.get("level", 1))
	var fallback := _create_character_entry(str(entry.get("id", "char_01")), class_id, level, int(entry.get("current_zone", 0)))
	var stats: Dictionary = fallback["stats"]
	var raw_stats = entry.get("stats", {})
	if typeof(raw_stats) == TYPE_DICTIONARY:
		for key in raw_stats.keys():
			stats[str(key)] = float(raw_stats[key])
	var equipped: Array = []
	var raw_eq = entry.get("equipped_items", [])
	if typeof(raw_eq) == TYPE_ARRAY:
		for item_id in raw_eq:
			equipped.append(str(item_id))
	return {
		"id": str(entry.get("id", fallback["id"])),
		"class": class_id,
		"level": level,
		"stats": stats,
		"current_zone": int(entry.get("current_zone", 0)),
		"stamina": float(entry.get("stamina", stats["max_stamina"])),
		"equipped_items": equipped
	}


func _normalize_int_dict(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for key in raw.keys():
		out[str(key)] = int(raw[key])
	return out


func _emit_all_changed() -> void:
	resources_changed.emit(resources)
	church_level_changed.emit(church_level)
	characters_changed.emit(characters)
	inventory_changed.emit(inventory)
