extends VBoxContainer

## Church view: resting sanctuary floor, building upgrades, and character recruitment.

signal toast_requested(message: String)

@onready var status_label: Label = $InfoPanel/InfoMargin/StatusLabel
@onready var actor_layer: Node2D = $ArenaBox/ActorLayer
@onready var btn_up_main: Button = $UpgradeRow/BtnUpgradeMain
@onready var btn_up_infirmary: Button = $UpgradeRow/BtnUpgradeInfirmary
@onready var btn_up_altar: Button = $UpgradeRow/BtnUpgradeAltar
@onready var btn_rec_nun: Button = $RecruitRow/BtnRecruitNun
@onready var btn_rec_priest: Button = $RecruitRow/BtnRecruitPriest
@onready var btn_rec_saint: Button = $RecruitRow/BtnRecruitSaint


func _ready() -> void:
	btn_up_main.pressed.connect(func() -> void: _try_upgrade("main", "Chính điện"))
	btn_up_infirmary.pressed.connect(func() -> void: _try_upgrade("infirmary", "Bệnh xá"))
	btn_up_altar.pressed.connect(func() -> void: _try_upgrade("altar", "Bàn thờ"))
	btn_rec_nun.pressed.connect(func() -> void: _try_recruit("nun"))
	btn_rec_priest.pressed.connect(func() -> void: _try_recruit("priest"))
	btn_rec_saint.pressed.connect(func() -> void: _try_recruit("saint"))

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

	_update_upgrade_btn(btn_up_main, "main", "Chính điện")
	_update_upgrade_btn(btn_up_infirmary, "infirmary", "Bệnh xá")
	_update_upgrade_btn(btn_up_altar, "altar", "Bàn thờ")
	_update_recruit_btn(btn_rec_nun, "nun")
	_update_recruit_btn(btn_rec_priest, "priest")
	_update_recruit_btn(btn_rec_saint, "saint")


func _update_upgrade_btn(btn: Button, building: String, display_name: String) -> void:
	var lv := GameManager.get_church_level(building)
	var gold_cost := GameManager.get_upgrade_cost(building)
	var mat_cost := GameManager.get_upgrade_material_cost(building)
	var mat_text := " + %dNL" % mat_cost if mat_cost > 0 else ""
	btn.text = "%s Lv.%d\n%dV%s" % [display_name, lv, gold_cost, mat_text]
	btn.disabled = GameManager.get_resource("gold") < gold_cost or GameManager.get_resource("materials") < mat_cost


func _update_recruit_btn(btn: Button, class_id: String) -> void:
	var cls := DataLoader.get_class_data(class_id)
	var display_name := str(cls.get("name", class_id.capitalize()))
	var cost := int(cls.get("recruit_cost", 100))
	var full := GameManager.characters.size() >= GameManager.get_max_roster_size()
	btn.text = "+ %s\n%dV" % [display_name, cost]
	btn.disabled = full or GameManager.get_resource("gold") < cost


func _try_upgrade(building: String, display_name: String) -> void:
	var unlocked_before: Array = GameManager.unlocked_zones.duplicate()
	if GameManager.upgrade_church(building):
		var message := "Đã nâng cấp %s lên Lv.%d" % [display_name, GameManager.get_church_level(building)]
		for zid in GameManager.unlocked_zones:
			if not unlocked_before.has(zid):
				message += " • Mở khóa Bãi %d!" % int(zid)
		toast_requested.emit(message)
	else:
		toast_requested.emit("Không đủ tài nguyên nâng cấp %s" % display_name)


func _try_recruit(class_id: String) -> void:
	var entry := GameManager.recruit_character(class_id)
	if not entry.is_empty():
		var cls := DataLoader.get_class_data(class_id)
		toast_requested.emit("Đã tuyển %s (%s)" % [str(cls.get("name", class_id)), str(entry.get("id", ""))])
	else:
		toast_requested.emit("Chưa thể tuyển (đủ nhân sự hoặc thiếu vàng)")
