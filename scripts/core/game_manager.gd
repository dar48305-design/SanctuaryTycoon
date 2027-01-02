extends Node

## Central runtime state and persistence coordinator.
## Save JSON: 5 core keys (resources, church_level, characters, inventory, unlocked_zones)
## plus "meta" (last_seen timestamp, auto_dispatch flag) for AFK progress.

signal resources_changed(resources: Dictionary)
signal church_level_changed(church_level: Dictionary)
signal characters_changed(characters: Array)
signal inventory_changed(inventory: Dictionary)
signal area_changed(area_id: int)
signal game_loaded
signal game_saved
signal character_progressed(char_id: String, level: int, star: int, star_up: bool)

const AUTOSAVE_INTERVAL := 15.0
const MAX_EQUIP_SLOTS := 3
const MAX_LEVEL := 100
const MAX_STARS := 7
const ZONE_IDS: Array[int] = [1, 2, 3]
const BUILDING_KEYS: Array[String] = ["main", "infirmary", "altar", "mess_hall", "dormitory"]

# Upgrade costs per building: gold = gold_base * level^2, materials = (level - 1) * material_per_level.
const BUILDING_UPGRADE_CONFIG := {
	"main": { "gold_base": 80, "material_per_level": 2 },
	"infirmary": { "gold_base": 60, "material_per_level": 1 },
	"altar": { "gold_base": 100, "material_per_level": 3 },
	"mess_hall": { "gold_base": 70, "material_per_level": 2 },
	"dormitory": { "gold_base": 90, "material_per_level": 2 }
}

var resources: Dictionary = {}
var church_level: Dictionary = {}
var characters: Array = []
var inventory: Dictionary = {}
var unlocked_zones: Array = []
var current_area: int = 0 # 0 = Church, 1..3 = Zones
var meta: Dictionary = { "last_seen": 0, "auto_dispatch": false }
var auto_dispatch: bool = false
var last_offline_result: Dictionary = {}

var _dirty: bool = false
var _autosave_timer: float = 0.0


func _ready() -> void:
	if not DataLoader.is_loaded:
		DataLoader.load_all()
	if not load_game():
		new_game()


func _process(delta: float) -> void:
	if not _dirty:
		return
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		save_game()


func _notification(what: int) -> void:
	# Android lifecycle safety: persist progress when app goes to background or closes.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func mark_dirty() -> void:
	_dirty = true


func new_game() -> void:
	resources = {
		"gold": 100,
		"faith": 0,
		"materials": 0
	}
	church_level = {}
	for b_key in BUILDING_KEYS:
		church_level[b_key] = 1
	characters = [
		_create_character_entry("nun_01", "nun", 1, 0)
	]
	inventory = {}
	meta = _default_meta()
	auto_dispatch = false
	last_offline_result = {}
	_refresh_unlocked_zones()
	current_area = 0
	_dirty = false
	_autosave_timer = 0.0
	_emit_all_changed()
	game_loaded.emit()
	save_game()


func to_save_dict() -> Dictionary:
	return {
		"resources": resources.duplicate(true),
		"church_level": church_level.duplicate(true),
		"characters": characters.duplicate(true),
		"inventory": inventory.duplicate(true),
		"unlocked_zones": unlocked_zones.duplicate(true),
		"meta": meta.duplicate(true)
	}


func save_game() -> bool:
	meta["last_seen"] = int(Time.get_unix_time_from_system())
	meta["auto_dispatch"] = auto_dispatch
	var ok := SaveManager.save_data(to_save_dict())
	if ok:
		_dirty = false
		_autosave_timer = 0.0
		game_saved.emit()
	return ok


func load_game() -> bool:
	var data := SaveManager.load_data()
	if data.is_empty():
		return false

	resources = _normalize_int_dict(data.get("resources", { "gold": 100, "faith": 0, "materials": 0 }))
	for res_key in ["gold", "faith", "materials"]:
		if not resources.has(res_key):
			resources[res_key] = 100 if res_key == "gold" else 0

	church_level = _normalize_int_dict(data.get("church_level", {}))
	for b_key in BUILDING_KEYS:
		if not church_level.has(b_key):
			church_level[b_key] = 1
		else:
			church_level[b_key] = maxi(1, int(church_level[b_key]))

	inventory = _normalize_int_dict(data.get("inventory", {}))

	characters = []
	var raw_chars: Variant = data.get("characters", [])
	if typeof(raw_chars) == TYPE_ARRAY:
		for entry in raw_chars:
			if typeof(entry) == TYPE_DICTIONARY:
				characters.append(_normalize_character(entry))
	if characters.is_empty():
		characters.append(_create_character_entry("nun_01", "nun", 1, 0))

	# Zones open again from the saved church level so old saves follow the unlock rule too.
	unlocked_zones = []
	_refresh_unlocked_zones()

	meta = _normalize_meta(data.get("meta", {}))
	auto_dispatch = bool(meta.get("auto_dispatch", false))
	# Clamp HP/stamina against effective stats (buildings, star, gear, skills, relics).
	_clamp_character_vitals()
	_refresh_daily_quests()

	_dirty = false
	_autosave_timer = 0.0

	# AFK farm: simulate the time passed while the app was closed.
	last_offline_result = {}
	var now := int(Time.get_unix_time_from_system())
	var last_seen := int(meta.get("last_seen", 0))
	meta["last_seen"] = now
	if last_seen > 0:
		var elapsed := clampf(float(now - last_seen), 0.0, AfkProgress.MAX_OFFLINE_SECONDS)
		if elapsed >= 60.0:
			last_offline_result = AfkProgress.simulate(elapsed, true)

	_emit_all_changed()
	game_loaded.emit()
	return true


func skip_time(seconds: float) -> Dictionary:
	var result := AfkProgress.simulate(seconds, true)
	save_game()
	return result


func set_current_area(area_id: int) -> void:
	if area_id < 0 or area_id > 3:
		return
	if current_area == area_id:
		return
	current_area = area_id
	area_changed.emit(current_area)


func is_zone_unlocked(zone_id: int) -> bool:
	return unlocked_zones.has(zone_id)


func get_zone_unlock_level(zone_id: int) -> int:
	var zone_data := DataLoader.get_zone_data(zone_id)
	return maxi(1, int(zone_data.get("unlock_church_level", 1)))


# --- Hunting ground difficulty & density (Evil Hunter Tycoon style) -------------

func _default_zone_setting() -> Dictionary:
	return { "difficulty": "normal", "density": "normal" }


func get_zone_setting(zone_id: int) -> Dictionary:
	var out := _default_zone_setting()
	var all: Variant = meta.get("zone_settings", {})
	if typeof(all) != TYPE_DICTIONARY:
		return out
	var raw: Variant = (all as Dictionary).get(str(zone_id), null)
	if typeof(raw) == TYPE_DICTIONARY:
		var d: Dictionary = raw
		var diff_id := str(d.get("difficulty", "normal"))
		var dens_id := str(d.get("density", "normal"))
		if not DataLoader.get_difficulty_data(diff_id).is_empty():
			out["difficulty"] = diff_id
		if not DataLoader.get_density_data(dens_id).is_empty():
			out["density"] = dens_id
	return out


func get_zone_difficulty(zone_id: int) -> String:
	return str(get_zone_setting(zone_id).get("difficulty", "normal"))


func get_zone_density(zone_id: int) -> String:
	return str(get_zone_setting(zone_id).get("density", "normal"))


func is_difficulty_unlocked(difficulty_id: String) -> bool:
	var data := DataLoader.get_difficulty_data(difficulty_id)
	if data.is_empty():
		return false
	return get_church_level("main") >= maxi(1, int(data.get("unlock_church_level", 1)))


func is_density_unlocked(density_id: String) -> bool:
	var data := DataLoader.get_density_data(density_id)
	if data.is_empty():
		return false
	return get_church_level("main") >= maxi(1, int(data.get("unlock_church_level", 1)))


func set_zone_difficulty(zone_id: int, difficulty_id: String) -> bool:
	if not is_zone_unlocked(zone_id) or not is_difficulty_unlocked(difficulty_id):
		return false
	_set_zone_setting_value(zone_id, "difficulty", difficulty_id)
	return true


func set_zone_density(zone_id: int, density_id: String) -> bool:
	if not is_zone_unlocked(zone_id) or not is_density_unlocked(density_id):
		return false
	_set_zone_setting_value(zone_id, "density", density_id)
	return true


func _set_zone_setting_value(zone_id: int, key: String, value: String) -> void:
	var all: Dictionary = {}
	var raw_all: Variant = meta.get("zone_settings", {})
	if typeof(raw_all) == TYPE_DICTIONARY:
		all = (raw_all as Dictionary).duplicate(true)
	var setting: Dictionary = get_zone_setting(zone_id)
	setting[key] = value
	all[str(zone_id)] = setting
	meta["zone_settings"] = all
	mark_dirty()


## Combined modifiers of a zone: base zone data x difficulty x density.
func get_zone_modifiers(zone_id: int) -> Dictionary:
	var data := DataLoader.get_zone_data(zone_id)
	var diff := DataLoader.get_difficulty_data(get_zone_difficulty(zone_id))
	var dens := DataLoader.get_density_data(get_zone_density(zone_id))
	var hp_mult := float(data.get("corruption_hp_mult", 1.0)) * float(diff.get("hp_mult", 1.0))
	var reward_mult := float(data.get("reward_mult", 1.0)) * float(diff.get("reward_mult", 1.0)) * float(dens.get("reward_mult", 1.0))
	var spawn_interval := maxf(0.8, float(data.get("spawn_interval", 4.0)) * float(dens.get("spawn_interval_mult", 1.0)))
	var max_believers := maxi(1, int(round(float(data.get("max_believers", 4)) * float(dens.get("count_mult", 1.0)))))
	return {
		"hp_mult": hp_mult,
		"reward_mult": reward_mult,
		"spawn_interval": spawn_interval,
		"max_believers": max_believers,
		"monster_damage_mult": float(diff.get("damage_mult", 1.0)) * float(dens.get("damage_mult", 1.0)),
		"loot_chance_mult": float(diff.get("loot_chance_mult", 1.0)),
		"kill_rate_mult": float(dens.get("kill_rate_mult", 1.0)),
		"difficulty": get_zone_difficulty(zone_id),
		"density": get_zone_density(zone_id)
	}


func _refresh_unlocked_zones() -> void:
	var main_lv := get_church_level("main")
	var unlocked: Array[int] = []
	for zid in ZONE_IDS:
		var zone_data := DataLoader.get_zone_data(zid)
		var unlocked_by_default := bool(zone_data.get("unlocked_by_default", false))
		var required_lv := get_zone_unlock_level(zid)
		if unlocked_by_default or main_lv >= required_lv:
			unlocked.append(zid)
	if unlocked.is_empty():
		unlocked.append(1)
	unlocked_zones = unlocked


func get_resource(key: String) -> int:
	return int(resources.get(key, 0))


func add_resource(key: String, amount: int) -> void:
	if amount == 0:
		return
	resources[key] = maxi(0, get_resource(key) + amount)
	mark_dirty()
	resources_changed.emit(resources)


func spend_resource(key: String, amount: int) -> bool:
	if amount < 0 or get_resource(key) < amount:
		return false
	resources[key] = get_resource(key) - amount
	mark_dirty()
	resources_changed.emit(resources)
	return true


func get_church_level(building: String = "main") -> int:
	return maxi(1, int(church_level.get(building, 1)))


func get_upgrade_cost(building: String = "main") -> int:
	var lv := get_church_level(building)
	var cfg := _get_building_config(building)
	return int(cfg.get("gold_base", 80)) * lv * lv


func get_upgrade_material_cost(building: String = "main") -> int:
	var lv := get_church_level(building)
	var cfg := _get_building_config(building)
	return maxi(0, (lv - 1) * int(cfg.get("material_per_level", 0)))


func _get_building_config(building: String) -> Dictionary:
	var cfg: Variant = BUILDING_UPGRADE_CONFIG.get(building, null)
	if typeof(cfg) == TYPE_DICTIONARY:
		return cfg as Dictionary
	return BUILDING_UPGRADE_CONFIG["main"] as Dictionary


func get_church_reward_multiplier() -> float:
	var main_lv := get_church_level("main")
	var relic_bonus := get_relic_bonuses()
	return 1.0 + float(main_lv - 1) * 0.12 + float(relic_bonus.get("reward_pct", 0.0))


func get_max_roster_size() -> int:
	return 3 + get_church_level("main") * 2 + (get_church_level("dormitory") - 1)


func upgrade_church(building: String = "main") -> bool:
	var gold_cost := get_upgrade_cost(building)
	var mat_cost := get_upgrade_material_cost(building)
	if get_resource("gold") < gold_cost or get_resource("materials") < mat_cost:
		return false
	resources["gold"] = get_resource("gold") - gold_cost
	resources["materials"] = get_resource("materials") - mat_cost
	church_level[building] = get_church_level(building) + 1
	_refresh_unlocked_zones()
	resources_changed.emit(resources)
	church_level_changed.emit(church_level)
	save_game()
	return true


func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


func add_item(item_id: String, quantity: int = 1) -> void:
	if quantity <= 0 or item_id.is_empty():
		return
	inventory[item_id] = get_item_count(item_id) + quantity
	mark_dirty()
	inventory_changed.emit(inventory)


func remove_item(item_id: String, quantity: int = 1) -> bool:
	if quantity <= 0 or get_item_count(item_id) < quantity:
		return false
	var remaining := get_item_count(item_id) - quantity
	if remaining <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = remaining
	mark_dirty()
	inventory_changed.emit(inventory)
	return true


func get_character(char_id: String) -> Dictionary:
	for entry in characters:
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == char_id:
			return entry
	return {}


func assign_character_zone(char_id: String, zone_id: int) -> bool:
	if zone_id != 0 and not unlocked_zones.has(zone_id):
		return false
	var entry := get_character(char_id)
	if entry.is_empty():
		return false
	var prev_zone := int(entry.get("current_zone", 0))
	if prev_zone == zone_id:
		return true
	entry["current_zone"] = zone_id
	mark_dirty()
	characters_changed.emit(characters)
	if zone_id > 0 and prev_zone == 0:
		add_quest_progress("dispatch", 1)
	return true


func set_character_stamina(char_id: String, value: float) -> void:
	var entry := get_character(char_id)
	if entry.is_empty():
		return
	var eff := get_character_effective_stats(char_id)
	var max_stamina := float(eff.get("max_stamina", 100.0))
	var clamped := clampf(value, 0.0, max_stamina)
	if absf(float(entry.get("stamina", max_stamina)) - clamped) < 0.05:
		return
	entry["stamina"] = clamped
	mark_dirty()


func set_character_hp(char_id: String, value: float) -> void:
	var entry := get_character(char_id)
	if entry.is_empty():
		return
	var eff := get_character_effective_stats(char_id)
	var max_hp := float(eff.get("max_hp", 100.0))
	var clamped := clampf(value, 0.0, max_hp)
	if absf(float(entry.get("hp", max_hp)) - clamped) < 0.05:
		return
	entry["hp"] = clamped
	mark_dirty()


func recruit_character(class_id: String) -> Dictionary:
	var class_data := DataLoader.get_class_data(class_id)
	if class_data.is_empty() or str(class_data.get("category", "")) != "playable":
		return {}
	if characters.size() >= get_max_roster_size():
		return {}
	var cost := int(class_data.get("recruit_cost", 100))
	if not spend_resource("gold", cost):
		return {}
	var char_id := _generate_character_id(class_id)
	var entry := _create_character_entry(char_id, class_id, 1, 0)
	characters.append(entry)
	characters_changed.emit(characters)
	save_game()
	return entry


# --- Experience, level, star --------------------------------------------------

## Exp needed to fill the 100% bar at this level. Higher levels need more exp.
func get_exp_required(level: int) -> float:
	return 100.0 + float(maxi(1, level) - 1) * 15.0


func get_character_total_level(entry: Dictionary) -> int:
	var star := clampi(int(entry.get("star", 1)), 1, MAX_STARS)
	var level := maxi(1, int(entry.get("level", 1)))
	return (star - 1) * MAX_LEVEL + level


## Adds exp from purifying monsters. Fills 100% -> level up. At Lv.100 -> star up (max 7 stars).
func add_character_exp(char_id: String, amount: float) -> Dictionary:
	var out := { "levels": 0, "stars": 0, "star_up": false, "level": 0, "star": 0 }
	var entry := get_character(char_id)
	if entry.is_empty() or amount <= 0.0:
		return out
	var level := maxi(1, int(entry.get("level", 1)))
	var star := clampi(int(entry.get("star", 1)), 1, MAX_STARS)
	var exp_gain := float(entry.get("exp", 0.0)) + amount
	var changed := false
	var star_up := false
	while true:
		if level >= MAX_LEVEL and star >= MAX_STARS:
			exp_gain = minf(exp_gain, get_exp_required(MAX_LEVEL))
			break
		var req := get_exp_required(level)
		if exp_gain < req:
			break
		exp_gain -= req
		if level >= MAX_LEVEL:
			star += 1
			level = 1
			out["stars"] = int(out["stars"]) + 1
			star_up = true
			_apply_level_growth(entry, 3.0)
			entry["skill_points"] = int(entry.get("skill_points", 0)) + 2
		else:
			level += 1
			out["levels"] = int(out["levels"]) + 1
			_apply_level_growth(entry, 1.0)
			entry["skill_points"] = int(entry.get("skill_points", 0)) + 1
		changed = true
	entry["level"] = level
	entry["star"] = star
	entry["exp"] = exp_gain
	out["level"] = level
	out["star"] = star
	out["star_up"] = star_up
	if changed:
		var eff := get_character_effective_stats(char_id)
		entry["stamina"] = float(eff.get("max_stamina", entry.get("stats", {}).get("max_stamina", 100.0)))
		entry["hp"] = float(eff.get("max_hp", entry.get("stats", {}).get("max_hp", 100.0)))
		characters_changed.emit(characters)
		character_progressed.emit(char_id, level, star, star_up)
		mark_dirty()
	return out


func _apply_level_growth(entry: Dictionary, mult: float) -> void:
	var stats: Dictionary = entry.get("stats", {})
	stats["max_hp"] = float(stats.get("max_hp", 100.0)) + 15.0 * mult
	stats["max_stamina"] = float(stats.get("max_stamina", 100.0)) + 10.0 * mult
	stats["purify_power"] = float(stats.get("purify_power", 15.0)) + 4.5 * mult
	stats["rest_rate"] = float(stats.get("rest_rate", 14.0)) + 1.5 * mult
	entry["stats"] = stats


# --- Skills -------------------------------------------------------------------

func get_character_skill_totals(entry: Dictionary) -> Dictionary:
	var totals: Dictionary = {}
	var chosen: Variant = entry.get("skills", {})
	if typeof(chosen) != TYPE_DICTIONARY:
		return totals
	var class_id := str(entry.get("class", "nun"))
	for tier_key in (chosen as Dictionary).keys():
		var branch_id := str((chosen as Dictionary)[tier_key])
		if branch_id.is_empty():
			continue
		var skill := DataLoader.get_skill_data(class_id, branch_id)
		var eff: Variant = skill.get("effect", {})
		if typeof(eff) != TYPE_DICTIONARY:
			continue
		for k in (eff as Dictionary).keys():
			totals[str(k)] = float(totals.get(str(k), 0.0)) + float((eff as Dictionary)[k])
	return totals


func get_character_chosen_skill(entry: Dictionary, tier: int) -> String:
	var chosen: Variant = entry.get("skills", {})
	if typeof(chosen) != TYPE_DICTIONARY:
		return ""
	return str((chosen as Dictionary).get(str(tier), ""))


func learn_skill(char_id: String, tier: int, branch_id: String) -> bool:
	var entry := get_character(char_id)
	if entry.is_empty():
		return false
	var class_id := str(entry.get("class", "nun"))
	var skill := DataLoader.get_skill_data(class_id, branch_id)
	if skill.is_empty() or int(skill.get("tier", 0)) != tier:
		return false
	var tier_data := DataLoader.get_skill_tier(class_id, tier)
	if tier_data.is_empty():
		return false
	if get_character_total_level(entry) < int(tier_data.get("level_req", 1)):
		return false
	if tier > 1 and get_character_chosen_skill(entry, tier - 1).is_empty():
		return false
	var skills: Dictionary = {}
	var raw_chosen: Variant = entry.get("skills", {})
	if typeof(raw_chosen) == TYPE_DICTIONARY:
		skills = (raw_chosen as Dictionary).duplicate(true)
	if str(skills.get(str(tier), "")) == branch_id:
		return false
	if int(entry.get("skill_points", 0)) < 1:
		return false
	entry["skill_points"] = int(entry.get("skill_points", 0)) - 1
	skills[str(tier)] = branch_id
	entry["skills"] = skills
	mark_dirty()
	characters_changed.emit(characters)
	return true


func get_priest_buff_multiplier(zone_id: int) -> float:
	var bonus := 0.0
	for entry in characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var class_data := DataLoader.get_class_data(str(entry.get("class", "")))
		if str(class_data.get("category", "")) != "playable":
			continue
		var priest_zone := int(entry.get("current_zone", 0))
		var eff_raw: Dictionary = entry.get("stats", {})
		var mult := float(eff_raw.get("buff_multiplier", class_data.get("buff_multiplier", 1.0)))
		var eq_list: Variant = entry.get("equipped_items", [])
		if typeof(eq_list) == TYPE_ARRAY:
			for item_id in eq_list:
				var item_data := DataLoader.get_item_data(str(item_id))
				var effect: Dictionary = item_data.get("effect", {})
				mult += float(effect.get("buff_multiplier", 0.0))
		var skill_totals := get_character_skill_totals(entry)
		mult += float(skill_totals.get("buff_multiplier_flat", 0.0))
		var contribution := maxf(0.0, mult - 1.0)
		# Characters stationed in Church provide global passive support (50% strength);
		# Characters assigned to a specific zone provide full support there.
		if priest_zone == zone_id:
			bonus += contribution
		elif priest_zone == 0:
			bonus += contribution * 0.5
	return 1.0 + minf(bonus, 1.5)


func get_character_effective_stats(char_id: String, priest_buff_mult: float = 1.0) -> Dictionary:
	var entry := get_character(char_id)
	if entry.is_empty():
		return {}
	var base: Dictionary = entry.get("stats", {})
	var eff := base.duplicate(true)
	var purify_bonus := 0.0
	var eq_list: Variant = entry.get("equipped_items", [])
	if typeof(eq_list) == TYPE_ARRAY:
		for item_id in eq_list:
			var item_data := DataLoader.get_item_data(str(item_id))
			var effect: Dictionary = item_data.get("effect", {})
			for stat_key in effect.keys():
				var sk := str(stat_key)
				if sk == "purify_bonus":
					purify_bonus += float(effect[sk])
				elif eff.has(sk):
					eff[sk] = float(eff[sk]) + float(effect[sk])

	var skill_totals := get_character_skill_totals(entry)
	var star := clampi(int(entry.get("star", 1)), 1, MAX_STARS)
	var star_mult := 1.0 + 0.15 * float(star - 1)
	var altar_mult := 1.0 + float(get_church_level("altar") - 1) * 0.12
	var infirmary_mult := 1.0 + float(get_church_level("infirmary") - 1) * 0.25
	var mess_mult := 1.0 + float(get_church_level("mess_hall") - 1) * 0.15
	var dorm_mult := 1.0 + float(get_church_level("dormitory") - 1) * 0.05

	var relic_bonus := get_relic_bonuses()
	eff["max_hp"] = float(eff.get("max_hp", 100.0)) * (1.0 + float(skill_totals.get("max_hp_pct", 0.0))) * (1.0 + float(relic_bonus.get("max_hp_pct", 0.0))) * star_mult * dorm_mult
	eff["max_stamina"] = (float(eff.get("max_stamina", 100.0)) + float(skill_totals.get("max_stamina_flat", 0.0))) \
		* (1.0 + float(skill_totals.get("max_stamina_pct", 0.0))) * (1.0 + float(relic_bonus.get("max_stamina_pct", 0.0))) * star_mult * mess_mult
	eff["move_speed"] = float(eff.get("move_speed", 180.0)) * (1.0 + float(skill_totals.get("move_speed_pct", 0.0)))
	eff["aoe_radius"] = float(eff.get("aoe_radius", 0.0)) + float(skill_totals.get("aoe_radius_flat", 0.0))
	eff["buff_multiplier"] = float(eff.get("buff_multiplier", 1.0)) + float(skill_totals.get("buff_multiplier_flat", 0.0))
	eff["purify_power"] = (float(eff.get("purify_power", 15.0)) * (1.0 + float(skill_totals.get("purify_power_pct", 0.0))) \
		* (1.0 + float(relic_bonus.get("purify_power_pct", 0.0))) \
		+ float(skill_totals.get("purify_power_flat", 0.0))) * altar_mult * priest_buff_mult * star_mult + purify_bonus
	eff["rest_rate"] = float(eff.get("rest_rate", 14.0)) * infirmary_mult * (1.0 + float(skill_totals.get("rest_rate_pct", 0.0)))
	return eff


func _generate_character_id(class_id: String) -> String:
	var idx := 1
	while true:
		var candidate := "%s_%02d" % [class_id, idx]
		if get_character(candidate).is_empty():
			return candidate
		idx += 1
	return "%s_%d" % [class_id, Time.get_ticks_msec()]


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
		"level": maxi(1, level),
		"star": 1,
		"exp": 0.0,
		"skill_points": 1,
		"skills": {},
		"stats": stats,
		"current_zone": zone_id,
		"stamina": base_stamina,
		"hp": float(stats["max_hp"]),
		"equipped_items": []
	}


func _normalize_character(entry: Dictionary) -> Dictionary:
	var class_id := str(entry.get("class", "nun"))
	var level := clampi(int(entry.get("level", 1)), 1, MAX_LEVEL)
	var star := clampi(int(entry.get("star", 1)), 1, MAX_STARS)
	var fallback: Dictionary = _create_character_entry(str(entry.get("id", "char_01")), class_id, level, int(entry.get("current_zone", 0)))
	var stats: Dictionary = fallback["stats"]
	var raw_stats: Variant = entry.get("stats", {})
	if typeof(raw_stats) == TYPE_DICTIONARY:
		for key in raw_stats.keys():
			stats[str(key)] = float(raw_stats[key])
	var equipped: Array = []
	var raw_eq: Variant = entry.get("equipped_items", [])
	if typeof(raw_eq) == TYPE_ARRAY:
		for item_id in raw_eq:
			equipped.append(str(item_id))
	var skills: Dictionary = {}
	var raw_skills: Variant = entry.get("skills", {})
	if typeof(raw_skills) == TYPE_DICTIONARY:
		for k in (raw_skills as Dictionary).keys():
			skills[str(k)] = str((raw_skills as Dictionary)[k])
	# Keep the saved values here; load_game() clamps them to effective stats later.
	var max_stam := maxf(1.0, float(stats.get("max_stamina", 100.0)))
	var stamina := maxf(0.0, float(entry.get("stamina", max_stam)))
	var max_hp := maxf(1.0, float(stats.get("max_hp", 100.0)))
	var hp := maxf(0.0, float(entry.get("hp", max_hp)))
	var zone_id := int(entry.get("current_zone", 0))
	if zone_id < 0 or zone_id > 3:
		zone_id = 0
	var skill_points_default := level + (star - 1) * 2
	return {
		"id": str(entry.get("id", fallback["id"])),
		"class": class_id,
		"level": level,
		"star": star,
		"exp": maxf(0.0, float(entry.get("exp", 0.0))),
		"skill_points": maxi(0, int(entry.get("skill_points", skill_points_default))),
		"skills": skills,
		"stats": stats,
		"current_zone": zone_id,
		"stamina": stamina,
		"hp": hp,
		"equipped_items": equipped
	}


## Caps saved HP/stamina with effective stats after meta (relics) and buildings are loaded.
func _clamp_character_vitals() -> void:
	for entry in characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var cid := str(entry.get("id", ""))
		var eff := get_character_effective_stats(cid)
		if eff.is_empty():
			continue
		var max_hp := maxf(1.0, float(eff.get("max_hp", 100.0)))
		var max_stam := maxf(1.0, float(eff.get("max_stamina", 100.0)))
		entry["hp"] = clampf(float(entry.get("hp", max_hp)), 0.0, max_hp)
		entry["stamina"] = clampf(float(entry.get("stamina", max_stam)), 0.0, max_stam)


# --- Relics & daily quests (Evil Hunter Tycoon style collection/quests) -----------

func _default_meta() -> Dictionary:
	return {
		"last_seen": 0,
		"auto_dispatch": false,
		"relics": [],
		"quests": { "day": _today_index(), "progress": {}, "claimed": [] },
		"zone_settings": {},
		"field_boss_kills": {}
	}


## Local calendar day (YYYYMMDD) so daily quests reset at local midnight, not 07:00.
func _today_index() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d.get("year", 1970)) * 10000 + int(d.get("month", 1)) * 100 + int(d.get("day", 1))


func _normalize_meta(raw: Variant) -> Dictionary:
	var out := _default_meta()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var raw_dict: Dictionary = raw
	out["last_seen"] = int(raw_dict.get("last_seen", 0))
	out["auto_dispatch"] = bool(raw_dict.get("auto_dispatch", false))
	var relic_list: Array = []
	var raw_relics: Variant = raw_dict.get("relics", [])
	if typeof(raw_relics) == TYPE_ARRAY:
		for rid in (raw_relics as Array):
			var rid_str := str(rid)
			if not DataLoader.get_relic_data(rid_str).is_empty() and not relic_list.has(rid_str):
				relic_list.append(rid_str)
	out["relics"] = relic_list
	var raw_quests: Variant = raw_dict.get("quests", {})
	if typeof(raw_quests) == TYPE_DICTIONARY:
		var qd: Dictionary = raw_quests
		var progress: Dictionary = {}
		var raw_progress: Variant = qd.get("progress", {})
		if typeof(raw_progress) == TYPE_DICTIONARY:
			for k in (raw_progress as Dictionary).keys():
				progress[str(k)] = maxi(0, int((raw_progress as Dictionary)[k]))
		var claimed: Array = []
		var raw_claimed: Variant = qd.get("claimed", [])
		if typeof(raw_claimed) == TYPE_ARRAY:
			for qid in (raw_claimed as Array):
				claimed.append(str(qid))
		out["quests"] = { "day": int(qd.get("day", 0)), "progress": progress, "claimed": claimed }
	var raw_zone_settings: Variant = raw_dict.get("zone_settings", {})
	var zone_settings: Dictionary = {}
	if typeof(raw_zone_settings) == TYPE_DICTIONARY:
		for zkey in (raw_zone_settings as Dictionary).keys():
			var zid := int(str(zkey))
			if zid < 1 or zid > 3:
				continue
			var raw_entry: Variant = (raw_zone_settings as Dictionary)[zkey]
			if typeof(raw_entry) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = raw_entry
			var setting := _default_zone_setting()
			var diff_id := str(entry.get("difficulty", "normal"))
			var dens_id := str(entry.get("density", "normal"))
			if not DataLoader.get_difficulty_data(diff_id).is_empty():
				setting["difficulty"] = diff_id
			if not DataLoader.get_density_data(dens_id).is_empty():
				setting["density"] = dens_id
			zone_settings[str(zid)] = setting
	out["zone_settings"] = zone_settings
	var boss_kills: Dictionary = {}
	var raw_boss: Variant = raw_dict.get("field_boss_kills", {})
	if typeof(raw_boss) == TYPE_DICTIONARY:
		for bkey in (raw_boss as Dictionary).keys():
			var bzid := int(str(bkey))
			if bzid >= 1 and bzid <= 3:
				boss_kills[str(bzid)] = maxi(0, int((raw_boss as Dictionary)[bkey]))
	out["field_boss_kills"] = boss_kills
	return out


# --- Field Boss (Evil Hunter Tycoon style): kill N monsters -> boss appears -----

func get_field_boss_kills(zone_id: int) -> int:
	var raw: Variant = meta.get("field_boss_kills", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return 0
	return maxi(0, int((raw as Dictionary).get(str(zone_id), 0)))


## Adds kills in a zone. Returns the new kill count.
func add_field_boss_kill(zone_id: int, amount: int = 1) -> int:
	if amount <= 0:
		return get_field_boss_kills(zone_id)
	var all: Dictionary = {}
	var raw: Variant = meta.get("field_boss_kills", {})
	if typeof(raw) == TYPE_DICTIONARY:
		all = (raw as Dictionary).duplicate(true)
	var new_count := get_field_boss_kills(zone_id) + amount
	all[str(zone_id)] = new_count
	meta["field_boss_kills"] = all
	mark_dirty()
	return new_count


func reset_field_boss_kills(zone_id: int) -> void:
	var all: Dictionary = {}
	var raw: Variant = meta.get("field_boss_kills", {})
	if typeof(raw) == TYPE_DICTIONARY:
		all = (raw as Dictionary).duplicate(true)
	all[str(zone_id)] = 0
	meta["field_boss_kills"] = all
	mark_dirty()


func _refresh_daily_quests() -> void:
	var today := _today_index()
	var quests_state: Dictionary = meta.get("quests", {})
	if int(quests_state.get("day", 0)) == today:
		return
	meta["quests"] = { "day": today, "progress": {}, "claimed": [] }
	mark_dirty()


func get_unlocked_relics() -> Array:
	var out: Array = []
	var raw: Variant = meta.get("relics", [])
	if typeof(raw) == TYPE_ARRAY:
		for rid in (raw as Array):
			out.append(str(rid))
	return out


func is_relic_unlocked(relic_id: String) -> bool:
	return get_unlocked_relics().has(relic_id)


func get_relic_set_progress(set_id: String) -> Dictionary:
	var total := 0
	var owned := 0
	for rid in DataLoader.get_all_relics().keys():
		var relic := DataLoader.get_relic_data(str(rid))
		if str(relic.get("set", "")) != set_id:
			continue
		total += 1
		if is_relic_unlocked(str(rid)):
			owned += 1
	return { "owned": owned, "total": total, "complete": total > 0 and owned >= total }


func get_relic_bonuses() -> Dictionary:
	var totals: Dictionary = {}
	for rid in get_unlocked_relics():
		var relic := DataLoader.get_relic_data(str(rid))
		var eff: Variant = relic.get("effect", {})
		if typeof(eff) == TYPE_DICTIONARY:
			for k in (eff as Dictionary).keys():
				totals[str(k)] = float(totals.get(str(k), 0.0)) + float((eff as Dictionary)[k])
	for set_id in DataLoader.relic_sets.keys():
		var prog := get_relic_set_progress(str(set_id))
		if not bool(prog.get("complete", false)):
			continue
		var set_data := DataLoader.get_relic_set_data(str(set_id))
		var bonus: Variant = set_data.get("bonus", {})
		if typeof(bonus) == TYPE_DICTIONARY:
			for k in (bonus as Dictionary).keys():
				totals[str(k)] = float(totals.get(str(k), 0.0)) + float((bonus as Dictionary)[k])
	return totals


func unlock_relic(relic_id: String) -> bool:
	var relic := DataLoader.get_relic_data(relic_id)
	if relic.is_empty() or is_relic_unlocked(relic_id):
		return false
	var cost_item := str(relic.get("cost_item", "ancient_relic"))
	var cost := maxi(1, int(relic.get("cost", 1)))
	if not remove_item(cost_item, cost):
		return false
	var unlocked: Array = get_unlocked_relics()
	unlocked.append(relic_id)
	meta["relics"] = unlocked
	mark_dirty()
	characters_changed.emit(characters)
	save_game()
	return true


func add_quest_progress(stat: String, amount: int) -> void:
	if stat.is_empty() or amount <= 0:
		return
	_refresh_daily_quests()
	var quests_state: Dictionary = meta.get("quests", {})
	var progress_raw: Variant = quests_state.get("progress", {})
	var progress: Dictionary = progress_raw if typeof(progress_raw) == TYPE_DICTIONARY else {}
	var changed := false
	for qid in DataLoader.get_all_quests().keys():
		var quest: Dictionary = DataLoader.get_all_quests()[qid]
		if str(quest.get("stat", "")) != stat:
			continue
		var target := maxi(1, int(quest.get("target", 1)))
		var cur := int(progress.get(str(qid), 0))
		if cur >= target:
			continue
		progress[str(qid)] = mini(target, cur + amount)
		changed = true
	if changed:
		quests_state["progress"] = progress
		meta["quests"] = quests_state
		mark_dirty()


func get_quest_progress(quest_id: String) -> int:
	_refresh_daily_quests()
	var quest: Dictionary = DataLoader.get_all_quests().get(quest_id, {}) as Dictionary
	var target := maxi(1, int(quest.get("target", 1)))
	var quests_state: Dictionary = meta.get("quests", {})
	var progress: Variant = quests_state.get("progress", {})
	if typeof(progress) != TYPE_DICTIONARY:
		return 0
	return clampi(int((progress as Dictionary).get(quest_id, 0)), 0, target)


func is_quest_claimed(quest_id: String) -> bool:
	_refresh_daily_quests()
	var quests_state: Dictionary = meta.get("quests", {})
	var claimed: Variant = quests_state.get("claimed", [])
	return typeof(claimed) == TYPE_ARRAY and (claimed as Array).has(quest_id)


func is_quest_complete(quest_id: String) -> bool:
	var quest: Dictionary = DataLoader.get_all_quests().get(quest_id, {}) as Dictionary
	if quest.is_empty():
		return false
	return get_quest_progress(quest_id) >= maxi(1, int(quest.get("target", 1)))


func claim_quest(quest_id: String) -> bool:
	if is_quest_claimed(quest_id) or not is_quest_complete(quest_id):
		return false
	var quest: Dictionary = DataLoader.get_all_quests().get(quest_id, {}) as Dictionary
	if quest.is_empty():
		return false
	var reward: Dictionary = quest.get("reward", {})
	var gold := int(reward.get("gold", 0))
	var faith := int(reward.get("faith", 0))
	var materials := int(reward.get("materials", 0))
	if gold > 0:
		add_resource("gold", gold)
	if faith > 0:
		add_resource("faith", faith)
	if materials > 0:
		add_resource("materials", materials)
	var items: Variant = reward.get("items", [])
	if typeof(items) == TYPE_ARRAY:
		for raw in (items as Array):
			if typeof(raw) == TYPE_DICTIONARY:
				add_item(str((raw as Dictionary).get("item_id", "")), int((raw as Dictionary).get("quantity", 1)))
	var quests_state: Dictionary = meta.get("quests", {})
	var claimed: Array = []
	var raw_claimed: Variant = quests_state.get("claimed", [])
	if typeof(raw_claimed) == TYPE_ARRAY:
		claimed = (raw_claimed as Array).duplicate()
	if not claimed.has(quest_id):
		claimed.append(quest_id)
	quests_state["claimed"] = claimed
	meta["quests"] = quests_state
	mark_dirty()
	save_game()
	return true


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
