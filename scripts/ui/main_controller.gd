extends Control

## Root scene controller wiring HUD, 4 live area views (Church + Zones 1..3), managers, and popups.

var _toast_timer: float = 0.0
var _fast_mode: bool = false

@onready var resource_label: Label = $SafeLayout/HeaderBar/HeaderMargin/HeaderContent/ResourceLabel
@onready var btn_dispatch: Button = $SafeLayout/QuickActionBar/BtnDispatch
@onready var btn_inventory: Button = $SafeLayout/QuickActionBar/BtnInventory
@onready var btn_speed: Button = $SafeLayout/QuickActionBar/BtnSpeed
@onready var btn_mute: Button = $SafeLayout/QuickActionBar/BtnMute
@onready var btn_save: Button = $SafeLayout/QuickActionBar/BtnSave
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
	_update_mute_button()
	_show_area(GameManager.current_area)
	_show_toast("Sẵn sàng! Bấm 'Điều phối' để cử Nữ tu ra bãi.")


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and toast_label != null:
			toast_label.modulate.a = 0.45


func _connect_signals() -> void:
	btn_church.pressed.connect(func() -> void: _switch_area(0))
	btn_zone1.pressed.connect(func() -> void: _switch_area(1))
	btn_zone2.pressed.connect(func() -> void: _switch_area(2))
	btn_zone3.pressed.connect(func() -> void: _switch_area(3))

	btn_dispatch.pressed.connect(func() -> void: dispatch_popup.open(-1))
	btn_inventory.pressed.connect(func() -> void: inventory_popup.open())
	btn_speed.pressed.connect(_on_speed_pressed)
	btn_mute.pressed.connect(_on_mute_pressed)
	btn_save.pressed.connect(_on_save_pressed)

	church_view.toast_requested.connect(_show_toast)
	dispatch_popup.toast_requested.connect(_show_toast)
	inventory_popup.toast_requested.connect(_show_toast)

	zone_view_1.dispatch_requested.connect(func(zid: int) -> void: dispatch_popup.open(zid))
	zone_view_2.dispatch_requested.connect(func(zid: int) -> void: dispatch_popup.open(zid))
	zone_view_3.dispatch_requested.connect(func(zid: int) -> void: dispatch_popup.open(zid))

	zone_manager.loot_collected.connect(_on_loot_collected)
	zone_manager.zone_stats_updated.connect(_on_zone_stats_updated)

	GameManager.resources_changed.connect(func(_r: Dictionary) -> void: _refresh_header())
	GameManager.church_level_changed.connect(func(_c: Dictionary) -> void:
		_refresh_header()
		_refresh_nav_counts()
		_show_area(GameManager.current_area)
	)
	GameManager.area_changed.connect(_show_area)
	GameManager.game_saved.connect(func() -> void: _update_save_button_label())
	GameManager.characters_changed.connect(func(_ch: Array) -> void:
		_refresh_zone_headers()
		_refresh_nav_counts()
	)
	LocalAssetLoader.mute_changed.connect(func(_m: bool) -> void: _update_mute_button())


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


func _on_speed_pressed() -> void:
	_fast_mode = not _fast_mode
	Engine.time_scale = 2.0 if _fast_mode else 1.0
	if btn_speed != null:
		btn_speed.text = "2x" if _fast_mode else "1x"
	_show_toast("Tốc độ game: %s" % ("2x" if _fast_mode else "1x"))


func _on_mute_pressed() -> void:
	var muted := LocalAssetLoader.toggle_muted()
	_show_toast("Âm thanh SFX: %s" % ("Tắt" if muted else "Bật"))


func _update_mute_button() -> void:
	if btn_mute != null:
		btn_mute.text = "Tắt SFX" if LocalAssetLoader.is_muted else "SFX"


func _on_save_pressed() -> void:
	if GameManager.save_game():
		_show_toast("Đã lưu tiến trình vào máy!")
	else:
		_show_toast("Lưu thất bại — kiểm tra bộ nhớ!")


func _update_save_button_label() -> void:
	if btn_save != null:
		btn_save.text = "Đã lưu ✓"
		var tw := create_tween()
		tw.tween_interval(1.2)
		tw.tween_callback(func() -> void:
			if btn_save != null:
				btn_save.text = "Lưu"
		)


func _show_toast(message: String) -> void:
	if toast_label == null:
		return
	toast_label.text = message
	toast_label.modulate.a = 1.0
	_toast_timer = 3.2
