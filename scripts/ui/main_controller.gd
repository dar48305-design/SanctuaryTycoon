extends Control

## Root scene controller wiring HUD, 4 live area views (Church + Zones 1..3), managers, and popups.
## All action buttons sit in the bottom dock: [Nhân vật] [Túi đồ] [Thêm ...] + area tabs.
## Sub-functions (speed, SFX, auto dispatch, save, upgrades, recruit) open as submenus.

var _toast_timer: float = 0.0
var _fast_mode: bool = false
var _auto_dispatch: bool = false
var _auto_dispatch_timer: float = 0.0
var _option_callback: Callable = Callable()

@onready var resource_label: Label = $SafeLayout/HeaderBar/HeaderMargin/HeaderContent/ResourceLabel
@onready var btn_characters: Button = $SafeLayout/ActionBar/BtnCharacters
@onready var btn_inventory: Button = $SafeLayout/ActionBar/BtnInventory
@onready var btn_more: Button = $SafeLayout/ActionBar/BtnMore
@onready var toast_label: Label = $SafeLayout/ToastLabel

@onready var church_view: VBoxContainer = $SafeLayout/ContentStack/ChurchView
@onready var zone_view_1: VBoxContainer = $SafeLayout/ContentStack/ZoneView1
@onready var zone_view_2: VBoxContainer = $SafeLayout/ContentStack/ZoneView2
@onready var zone_view_3: VBoxContainer = $SafeLayout/ContentStack/ZoneView3

@onready var btn_church: Button = $SafeLayout/BottomNavBar/BtnChurch
@onready var btn_zone1: Button = $SafeLayout/BottomNavBar/BtnZone1
@onready var btn_zone2: Button = $SafeLayout/BottomNavBar/BtnZone2
@onready var btn_zone3: Button = $SafeLayout/BottomNavBar/BtnZone3

@onready var dispatch_popup: Control = $DispatchPopup
@onready var inventory_popup: Control = $InventoryPopup
@onready var option_popup: Control = $OptionPopup

@onready var inventory_manager: InventoryManager = $InventoryManager
@onready var zone_manager: ZoneManager = $ZoneManager

var _zone_views: Dictionary = {}
var _nav_buttons: Dictionary = {}


func _ready() -> void:
	_zone_views = {
		1: zone_view_1,
		2: zone_view_2,
		3: zone_view_3
	}
	_nav_buttons = {
		0: btn_church,
		1: btn_zone1,
		2: btn_zone2,
		3: btn_zone3
	}

	zone_view_1.configure(1)
	zone_view_2.configure(2)
	zone_view_3.configure(3)

	zone_manager.configure_layers(
		church_view.get_actor_layer(),
		{
			1: zone_view_1.get_actor_layer(),
			2: zone_view_2.get_actor_layer(),
			3: zone_view_3.get_actor_layer()
		},
		{
			1: zone_view_1.get_believer_layer(),
			2: zone_view_2.get_believer_layer(),
			3: zone_view_3.get_believer_layer()
		},
		{
			1: zone_view_1.get_loot_layer(),
			2: zone_view_2.get_loot_layer(),
			3: zone_view_3.get_loot_layer()
		},
		inventory_manager
	)

	dispatch_popup.setup(zone_manager)
	inventory_popup.setup(inventory_manager, zone_manager)

	_connect_signals()
	_refresh_header()
	_refresh_nav_counts()
	_show_area(GameManager.current_area)
	_show_toast("Sẵn sàng! Bấm 'Nhân vật' ở thanh dưới để cử Nữ tu ra bãi.")


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and toast_label != null:
			toast_label.modulate.a = 0.45
	_tick_auto_dispatch(delta)


func _connect_signals() -> void:
	btn_church.pressed.connect(func() -> void: _switch_area(0))
	btn_zone1.pressed.connect(func() -> void: _switch_area(1))
	btn_zone2.pressed.connect(func() -> void: _switch_area(2))
	btn_zone3.pressed.connect(func() -> void: _switch_area(3))

	btn_characters.pressed.connect(_on_characters_pressed)
	btn_inventory.pressed.connect(func() -> void: inventory_popup.open())
	btn_more.pressed.connect(_open_more_menu)

	church_view.toast_requested.connect(_show_toast)
	church_view.menu_requested.connect(_on_church_menu)
	dispatch_popup.toast_requested.connect(_show_toast)
	inventory_popup.toast_requested.connect(_show_toast)
	option_popup.option_selected.connect(_on_option_selected)

	zone_manager.loot_collected.connect(_on_loot_collected)
	zone_manager.zone_stats_updated.connect(_on_zone_stats_updated)

	GameManager.resources_changed.connect(func(_r: Dictionary) -> void: _refresh_header())
	GameManager.church_level_changed.connect(func(_c: Dictionary) -> void:
		_refresh_header()
		_refresh_nav_counts()
		_show_area(GameManager.current_area)
	)
	GameManager.area_changed.connect(_show_area)
	GameManager.characters_changed.connect(func(_ch: Array) -> void:
		_refresh_zone_headers()
		_refresh_nav_counts()
	)


func _on_characters_pressed() -> void:
	var suggested := GameManager.current_area if GameManager.current_area > 0 else -1
	dispatch_popup.open(suggested)


func _open_more_menu() -> void:
	var options := [
		{ "id": "speed", "text": "Tốc độ game: %s" % ("2x" if _fast_mode else "1x") },
		{ "id": "sound", "text": "Âm thanh SFX: %s" % ("Tắt" if LocalAssetLoader.is_muted else "Bật") },
		{ "id": "auto", "text": "Tự động ra bãi: %s" % ("Bật" if _auto_dispatch else "Tắt") },
		{ "id": "save", "text": "Lưu tiến trình" }
	]
	_open_options("Thêm", options, _on_more_option)


func _on_church_menu(menu_type: String) -> void:
	if menu_type == "upgrade":
		_open_options("Nâng cấp công trình", church_view.build_upgrade_options(), church_view.try_upgrade)
	elif menu_type == "recruit":
		_open_options("Tuyển nhân vật", church_view.build_recruit_options(), church_view.try_recruit)


func _open_options(title: String, options: Array, on_select: Callable) -> void:
	_option_callback = on_select
	option_popup.open(title, options)


func _on_option_selected(option_id: String) -> void:
	if not _option_callback.is_valid():
		return
	_option_callback.call(option_id)
	_option_callback = Callable()


func _on_more_option(option_id: String) -> void:
	match option_id:
		"speed":
			_toggle_speed()
		"sound":
			_toggle_mute()
		"auto":
			_toggle_auto_dispatch()
		"save":
			_manual_save()


func _toggle_speed() -> void:
	_fast_mode = not _fast_mode
	Engine.time_scale = 2.0 if _fast_mode else 1.0
	_show_toast("Tốc độ game: %s" % ("2x" if _fast_mode else "1x"))


func _toggle_mute() -> void:
	var muted := LocalAssetLoader.toggle_muted()
	_show_toast("Âm thanh SFX: %s" % ("Tắt" if muted else "Bật"))


func _toggle_auto_dispatch() -> void:
	_auto_dispatch = not _auto_dispatch
	_auto_dispatch_timer = 0.0
	_show_toast("Tự động ra bãi: %s" % ("Bật" if _auto_dispatch else "Tắt"))


func _manual_save() -> void:
	if GameManager.save_game():
		_show_toast("Đã lưu tiến trình vào máy!")
	else:
		_show_toast("Lưu thất bại — kiểm tra bộ nhớ!")


func _tick_auto_dispatch(delta: float) -> void:
	if not _auto_dispatch:
		return
	_auto_dispatch_timer -= delta
	if _auto_dispatch_timer > 0.0:
		return
	_auto_dispatch_timer = 1.2

	var unlocked: Array = []
	for zid in [1, 2, 3]:
		if GameManager.is_zone_unlocked(zid):
			unlocked.append(zid)
	if unlocked.is_empty():
		return

	for entry in GameManager.characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if int(entry.get("current_zone", 0)) != 0:
			continue
		var char_id := str(entry.get("id", ""))
		var node := zone_manager.get_character_node(char_id)
		if node == null:
			continue
		var state_name: String = node.get_state_name()
		if state_name != "IDLE" and state_name != "REST":
			continue
		if node.get_stamina_ratio() < 0.75:
			continue
		var best_zone := -1
		var best_count := 999999
		for zid in unlocked:
			var cnt := int(zone_manager.get_zone_stats(int(zid)).get("characters", 0))
			if cnt < best_count:
				best_count = cnt
				best_zone = int(zid)
		if best_zone > 0:
			zone_manager.assign_character_zone(char_id, best_zone)


func _switch_area(area_id: int) -> void:
	if area_id > 0 and not GameManager.is_zone_unlocked(area_id):
		_show_toast("Bãi %d chưa mở. Nâng cấp Chính điện lên Lv.%d để mở." % [area_id, GameManager.get_zone_unlock_level(area_id)])
		return
	GameManager.set_current_area(area_id)
	_show_area(area_id)


func _show_area(area_id: int) -> void:
	church_view.visible = (area_id == 0)
	zone_view_1.visible = (area_id == 1)
	zone_view_2.visible = (area_id == 2)
	zone_view_3.visible = (area_id == 3)

	for id_key in _nav_buttons.keys():
		var btn: Button = _nav_buttons[id_key]
		if btn != null:
			var zid := int(id_key)
			var locked := zid > 0 and not GameManager.is_zone_unlocked(zid)
			btn.disabled = (zid == area_id) or locked


func _refresh_header() -> void:
	if resource_label == null:
		return
	resource_label.text = "Vàng: %d  |  Tín ngưỡng: %d  |  Nguyên liệu: %d  |  Nhà thờ Lv.%d" % [
		GameManager.get_resource("gold"),
		GameManager.get_resource("faith"),
		GameManager.get_resource("materials"),
		GameManager.get_church_level("main")
	]


func _refresh_nav_counts() -> void:
	var counts: Dictionary = { 0: 0, 1: 0, 2: 0, 3: 0 }
	for entry in GameManager.characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var z := clampi(int(entry.get("current_zone", 0)), 0, 3)
		counts[z] = int(counts[z]) + 1

	var labels := {
		0: "Nhà thờ",
		1: "Bãi 1",
		2: "Bãi 2",
		3: "Bãi 3"
	}
	for id_key in _nav_buttons.keys():
		var zid := int(id_key)
		var btn: Button = _nav_buttons[id_key]
		if btn != null:
			var base_text := str(labels.get(zid, ""))
			if zid > 0 and not GameManager.is_zone_unlocked(zid):
				btn.text = "%s (khóa)" % base_text
				continue
			var cnt := int(counts.get(zid, 0))
			btn.text = "%s (%d)" % [base_text, cnt] if cnt > 0 else base_text


func _refresh_zone_headers() -> void:
	for zid in [1, 2, 3]:
		var z_view: VBoxContainer = _zone_views.get(zid, null)
		if z_view != null:
			z_view.update_stats(zone_manager.get_zone_stats(zid))


func _on_zone_stats_updated(zone_id: int, stats: Dictionary) -> void:
	var z_view: VBoxContainer = _zone_views.get(zone_id, null)
	if z_view != null:
		z_view.update_stats(stats)


func _on_loot_collected(zone_id: int, summary: String) -> void:
	var z_view: VBoxContainer = _zone_views.get(zone_id, null)
	if z_view != null:
		z_view.show_loot_summary(summary)
	if GameManager.current_area == zone_id:
		_show_toast("Bãi %d: %s" % [zone_id, summary])


func _show_toast(message: String) -> void:
	if toast_label == null:
		return
	toast_label.text = message
	toast_label.modulate.a = 1.0
	_toast_timer = 3.2
