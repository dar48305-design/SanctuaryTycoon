extends VBoxContainer

## Church view: resting sanctuary floor, building upgrades (submenu), and character recruitment (submenu).

signal toast_requested(message: String)
signal menu_requested(menu_type: String)

const BUILDINGS := [
	{ "id": "main", "name": "Chính điện" },
	{ "id": "infirmary", "name": "Bệnh xá" },
	{ "id": "altar", "name": "Bàn thờ" }
]
const RECRUIT_CLASSES := ["nun", "priest", "saint"]

@onready var status_label: Label = $InfoPanel/InfoMargin/StatusLabel
@onready var actor_layer: Node2D = $ArenaBox/ActorLayer
@onready var btn_menu_upgrade: Button = $MenuRow/BtnMenuUpgrade
@onready var btn_menu_recruit: Button = $MenuRow/BtnMenuRecruit


func _ready() -> void:
	btn_menu_upgrade.pressed.connect(func() -> void: menu_requested.emit("upgrade"))
	btn_menu_recruit.pressed.connect(func() -> void: menu_requested.emit("recruit"))

	GameManager.resources_changed.connect(func(_r: Dictionary) -> void: refresh())
	GameManager.church_level_changed.connect(func(_c: Dictionary) -> void: refresh())
	GameManager.characters_changed.connect(func(_ch: Array) -> void: refresh())
	refresh()


func get_actor_layer() -> Node2D:
	return actor_layer


func refresh() -> void:
	if status_label == null:
		return
	var max_roster := GameManager.get_max_roster_size()
	var total_chars := GameManager.characters.size()
	var resting_count := 0
	for c in GameManager.characters:
		if typeof(c) == TYPE_DICTIONARY and int(c.get("current_zone", 0)) == 0:
			resting_count += 1
	var priest_bonus_pct := int(round((GameManager.get_priest_buff_multiplier(1) - 1.0) * 100.0))
	var main_bonus_pct := (GameManager.get_church_level("main") - 1) * 12
	var inf_bonus_pct := (GameManager.get_church_level("infirmary") - 1) * 25
	var altar_bonus_pct := (GameManager.get_church_level("altar") - 1) * 12
	status_label.text = "Nhân sự: %d/%d • Nghỉ: %d • Thưởng: +%d%% • Hồi: +%d%% • Tịnh: +%d%% (LM +%d%%)" % [
		total_chars,
		max_roster,
		resting_count,
		main_bonus_pct,
		inf_bonus_pct,
		altar_bonus_pct,
		priest_bonus_pct
	]


func build_upgrade_options() -> Array:
	var options: Array = []
	for info in BUILDINGS:
		var building := str(info["id"])
		var display_name := str(info["name"])
		var lv := GameManager.get_church_level(building)
		var gold_cost := GameManager.get_upgrade_cost(building)
		var mat_cost := GameManager.get_upgrade_material_cost(building)
		var mat_text := " + %dNL" % mat_cost if mat_cost > 0 else ""
		var can_upgrade := GameManager.get_resource("gold") >= gold_cost and GameManager.get_resource("materials") >= mat_cost
		options.append({
			"id": building,
			"text": "%s Lv.%d  ->  Lv.%d\n%dV%s" % [display_name, lv, lv + 1, gold_cost, mat_text],
			"disabled": not can_upgrade,
			"font_size": 24
		})
	return options


func build_recruit_options() -> Array:
	var options: Array = []
	var full := GameManager.characters.size() >= GameManager.get_max_roster_size()
	for class_id in RECRUIT_CLASSES:
		var cls := DataLoader.get_class_data(class_id)
		var display_name := str(cls.get("name", class_id.capitalize()))
		var cost := int(cls.get("recruit_cost", 100))
		options.append({
			"id": class_id,
			"text": "Tuyển %s  —  %dV\n%s" % [display_name, cost, str(cls.get("description", ""))],
			"disabled": full or GameManager.get_resource("gold") < cost,
			"font_size": 22
		})
	return options


func try_upgrade(building: String) -> void:
	var display_name := _building_name(building)
	var unlocked_before: Array = GameManager.unlocked_zones.duplicate()
	if GameManager.upgrade_church(building):
		var message := "Đã nâng cấp %s lên Lv.%d" % [display_name, GameManager.get_church_level(building)]
		for zid in GameManager.unlocked_zones:
			if not unlocked_before.has(zid):
				message += " • Mở khóa Bãi %d!" % int(zid)
		toast_requested.emit(message)
	else:
		toast_requested.emit("Không đủ tài nguyên nâng cấp %s" % display_name)
	refresh()


func try_recruit(class_id: String) -> void:
	var entry := GameManager.recruit_character(class_id)
	if not entry.is_empty():
		var cls := DataLoader.get_class_data(class_id)
		toast_requested.emit("Đã tuyển %s (%s)" % [str(cls.get("name", class_id)), str(entry.get("id", ""))])
	else:
		toast_requested.emit("Chưa thể tuyển (đủ nhân sự hoặc thiếu vàng)")
	refresh()


func _building_name(building: String) -> String:
	for info in BUILDINGS:
		if str(info["id"]) == building:
			return str(info["name"])
	return building
