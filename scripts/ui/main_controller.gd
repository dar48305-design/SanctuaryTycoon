extends Control

## Root scene controller wiring HUD, 4 live area views (Church + Zones 1..3), managers, popups.
## Bottom dock: [Nhân vật] [Túi đồ] [Thêm ...] + area tabs. All menus/popups use TabStrip.
## Also handles AFK status strip, time skip, offline summary and NPC focus.

var _toast_timer: float = 0.0
var _fast_mode: bool = false
var _auto_dispatch_timer: float = 0.0
var _option_callback: Callable = Callable()
var _focused_char_id: String = ""
var _afk_seconds: float = 0.0
var _afk_rate_text: String = "+0V/giờ"
var _strip_timer: float = 0.0
var _rate_timer: float = 0.0

@onready var resource_label: Label = $SafeLayout/HeaderBar/HeaderMargin/HeaderContent/ResourceLabel
@onready var afk_label: Label = $SafeLayout/StatusStrip/AfkLabel
@onready var focus_label: Label = $SafeLayout/StatusStrip/FocusLabel
@onready var btn_unfocus: Button = $SafeLayout/StatusStrip/BtnUnfocus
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
@onready var skill_popup: Control = $SkillPopup
@onready var collection_popup: Control = $CollectionPopup

@onready var inventory_manager: InventoryManager = $InventoryManager
@onready var zone_manager: ZoneManager = $ZoneManager

@onready var safe_layout: Control = $SafeLayout

var _zone_views: Dictionary = {}
var _nav_buttons: Dictionary = {}

const SAFE_MARGIN := 36.0


func _ready() -> void:
	_apply_safe_area()
	if not get_viewport().size_changed.is_connected(_apply_safe_area):
		get_viewport().size_changed.connect(_apply_safe_area)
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
	_refresh_afk_rate()
	_show_area(GameManager.current_area)
	_refresh_status_strip()

	if not GameManager.last_offline_result.is_empty():
		_afk_seconds = float(GameManager.last_offline_result.get("seconds", 0.0))
		var offline_text := AfkProgress.format_summary(GameManager.last_offline_result)
		if not offline_text.is_empty():
			_show_toast(offline_text)
		else:
			_show_toast("Sẵn sàng! Bấm 'Nhân vật' ở thanh dưới để cử Nữ tu ra bãi.")
	else:
		_show_toast("Sẵn sàng! Bấm 'Nhân vật' ở thanh dưới để cử Nữ tu ra bãi.")


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	# UI timers use real time so 2x speed does not make the clock/toast run twice as fast.
	var ui_delta := delta / maxf(0.01, Engine.time_scale)
	if _toast_timer > 0.0:
		_toast_timer -= ui_delta
		if _toast_timer <= 0.0 and toast_label != null:
			toast_label.modulate.a = 0.45
	_tick_auto_dispatch(delta)
	_afk_seconds += ui_delta
	_strip_timer += ui_delta
	if _strip_timer >= 0.5:
		_strip_timer = 0.0
		_rate_timer += 0.5
		if _rate_timer >= 4.0:
			_rate_timer = 0.0
			_refresh_afk_rate()
		_refresh_status_strip()
		_follow_focused()


func _connect_signals() -> void:
	btn_church.pressed.connect(func() -> void: _switch_area(0))
	btn_zone1.pressed.connect(func() -> void: _switch_area(1))
	btn_zone2.pressed.connect(func() -> void: _switch_area(2))
	btn_zone3.pressed.connect(func() -> void: _switch_area(3))

	btn_characters.pressed.connect(_on_characters_pressed)
	btn_inventory.pressed.connect(func() -> void: inventory_popup.open())
	btn_more.pressed.connect(_open_more_menu)
	btn_unfocus.pressed.connect(_clear_focus)

	church_view.toast_requested.connect(_show_toast)
	church_view.menu_requested.connect(_on_church_menu)
	dispatch_popup.toast_requested.connect(_show_toast)
	dispatch_popup.focus_requested.connect(focus_character)
	dispatch_popup.skill_requested.connect(_on_skill_requested)
	inventory_popup.toast_requested.connect(_show_toast)
	option_popup.option_selected.connect(_on_option_selected)
	skill_popup.toast_requested.connect(_show_toast)
	skill_popup.character_changed.connect(_on_skill_changed)
	collection_popup.toast_requested.connect(_show_toast)
	collection_popup.data_changed.connect(_on_collection_changed)

	zone_manager.loot_collected.connect(_on_loot_collected)
	zone_manager.zone_stats_updated.connect(_on_zone_stats_updated)
	zone_manager.field_boss_spawned.connect(_on_field_boss_spawned)
	zone_manager.field_boss_defeated.connect(_on_field_boss_defeated)

	GameManager.resources_changed.connect(func(_r: Dictionary) -> void: _refresh_header())
	GameManager.church_level_changed.connect(func(_c: Dictionary) -> void:
		_refresh_header()
		_refresh_nav_counts()
		_refresh_zone_headers()
		_show_area(GameManager.current_area)
	)
	for zid_key in _zone_views.keys():
		var z_view: VBoxContainer = _zone_views[zid_key]
		if z_view.has_signal("difficulty_selected"):
			z_view.difficulty_selected.connect(_on_zone_difficulty_selected)
			z_view.density_selected.connect(_on_zone_density_selected)
	GameManager.area_changed.connect(_show_area)
	GameManager.characters_changed.connect(func(_ch: Array) -> void:
		_refresh_zone_headers()
		_refresh_nav_counts()
	)
	GameManager.character_progressed.connect(_on_character_progressed)


func _on_characters_pressed() -> void:
	var suggested := GameManager.current_area if GameManager.current_area > 0 else -1
	dispatch_popup.open(suggested)


func _open_more_menu() -> void:
	var settings_opts := [
		{ "id": "speed", "text": "Tốc độ: %s" % ("2x" if _fast_mode else "1x") },
		{ "id": "sound", "text": "Âm thanh: %s" % ("Tắt" if LocalAssetLoader.is_muted else "Bật") },
		{ "id": "auto", "text": "Tự ra bãi: %s" % ("Bật" if GameManager.auto_dispatch else "Tắt") },
		{ "id": "collection", "text": "Nhiệm vụ & Thánh tích" },
		{ "id": "save", "text": "Lưu tiến trình" }
	]
	var afk_opts := [
		{ "id": "skip_600", "text": "Tua +10 phút" },
		{ "id": "skip_3600", "text": "Tua +1 giờ" },
		{ "id": "skip_14400", "text": "Tua +4 giờ" },
		{ "id": "skip_28800", "text": "Tua +8 giờ" }
	]
	var tabs := [
		{ "id": "settings", "label": "Cài đặt", "options": settings_opts },
		{ "id": "afk", "label": "AFK", "options": afk_opts }
	]
	_open_options_tabs("Thêm", tabs, 2, _on_more_option)


func _on_church_menu(menu_type: String) -> void:
	if menu_type == "recruit":
		_open_options_tabs("Tuyển nhân vật", church_view.build_recruit_tabs(), 1, church_view.try_recruit)


func _open_options_tabs(title: String, tabs: Array, columns: int, on_select: Callable) -> void:
	_option_callback = on_select
	option_popup.open_tabs(title, tabs, columns)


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
		"collection":
			collection_popup.open()
		"save":
			_manual_save()
		"skip_600":
			_time_skip(600.0)
		"skip_3600":
			_time_skip(3600.0)
		"skip_14400":
			_time_skip(14400.0)
		"skip_28800":
			_time_skip(28800.0)


func _toggle_speed() -> void:
	_fast_mode = not _fast_mode
	Engine.time_scale = 2.0 if _fast_mode else 1.0
	_show_toast("Tốc độ game: %s" % ("2x" if _fast_mode else "1x"))
	_refresh_status_strip()


func _toggle_mute() -> void:
	var muted := LocalAssetLoader.toggle_muted()
	_show_toast("Âm thanh SFX: %s" % ("Tắt" if muted else "Bật"))


func _toggle_auto_dispatch() -> void:
	GameManager.auto_dispatch = not GameManager.auto_dispatch
	# Sync meta right away so AfkProgress (rate strip, time skip) sees the new value.
	GameManager.meta["auto_dispatch"] = GameManager.auto_dispatch
	GameManager.mark_dirty()
	_auto_dispatch_timer = 0.0
	_show_toast("Tự động ra bãi: %s" % ("Bật" if GameManager.auto_dispatch else "Tắt"))
	_refresh_afk_rate()
	_refresh_status_strip()


func _manual_save() -> void:
	if GameManager.save_game():
		_show_toast("Đã lưu tiến trình vào máy!")
	else:
		_show_toast("Lưu thất bại — kiểm tra bộ nhớ!")


func _time_skip(seconds: float) -> void:
	var result: Dictionary = GameManager.skip_time(seconds)
	_afk_seconds += seconds
	_refresh_afk_rate()
	_refresh_status_strip()
	var text := AfkProgress.format_summary(result)
	if text.is_empty():
		text = "Không có ai đang farm để tua thời gian."
	_show_toast(text)


func _tick_auto_dispatch(delta: float) -> void:
	if not GameManager.auto_dispatch:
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
		if node.get_stamina_ratio() < 0.75 or node.is_hp_low():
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


# --- AFK status strip ----------------------------------------------------------

func _refresh_afk_rate() -> void:
	var estimate := AfkProgress.simulate(3600.0, false)
	if int(estimate.get("characters", 0)) <= 0:
		_afk_rate_text = "chưa có ai ra bãi"
		return
	_afk_rate_text = "+%dV +%dTN/giờ" % [int(estimate.get("gold", 0)), int(estimate.get("faith", 0))]


func _refresh_status_strip() -> void:
	if afk_label != null:
		var t := int(maxf(0.0, _afk_seconds))
		var speed_text := "2x" if _fast_mode else "1x"
		var auto_text := " • Tự động" if GameManager.auto_dispatch else ""
		afk_label.text = "AFK %02d:%02d:%02d • %s • Tốc độ %s%s" % [
			int(t / 3600), int((t % 3600) / 60), t % 60, _afk_rate_text, speed_text, auto_text
		]
	_refresh_focus_strip()


func _refresh_focus_strip() -> void:
	if focus_label == null:
		return
	if _focused_char_id.is_empty():
		focus_label.text = ""
		btn_unfocus.visible = false
		return
	var entry := GameManager.get_character(_focused_char_id)
	if entry.is_empty():
		_focused_char_id = ""
		focus_label.text = ""
		btn_unfocus.visible = false
		return
	var cls_name := str(DataLoader.get_class_data(str(entry.get("class", "nun"))).get("name", ""))
	focus_label.text = "Focus: %s Lv.%d" % [cls_name, maxi(1, int(entry.get("level", 1)))]
	btn_unfocus.visible = true


# --- NPC focus -----------------------------------------------------------------

func focus_character(char_id: String) -> void:
	var entry := GameManager.get_character(char_id)
	if entry.is_empty():
		return
	var node := zone_manager.get_character_node(char_id)
	var area := node.active_area if node != null else int(entry.get("current_zone", 0))
	if area > 0 and not GameManager.is_zone_unlocked(area):
		area = 0
	if GameManager.current_area != area:
		GameManager.set_current_area(area)
		_show_area(area)
	_set_focus(char_id)
	var cls_name := str(DataLoader.get_class_data(str(entry.get("class", "nun"))).get("name", ""))
	_show_toast("Đang theo dõi %s (%s)" % [cls_name, char_id])
	_refresh_status_strip()


func _set_focus(char_id: String) -> void:
	if not _focused_char_id.is_empty() and _focused_char_id != char_id:
		var old_node := zone_manager.get_character_node(_focused_char_id)
		if old_node != null:
			old_node.set_focused(false)
	_focused_char_id = char_id
	var node := zone_manager.get_character_node(char_id)
	if node != null:
		node.set_focused(true)
	_refresh_focus_strip()


func _clear_focus() -> void:
	if not _focused_char_id.is_empty():
		var old_node := zone_manager.get_character_node(_focused_char_id)
		if old_node != null:
			old_node.set_focused(false)
	_focused_char_id = ""
	_refresh_focus_strip()
	_show_toast("Đã bỏ theo dõi")


func _follow_focused() -> void:
	if _focused_char_id.is_empty():
		return
	var node := zone_manager.get_character_node(_focused_char_id)
	if node == null:
		return
	if node.active_area != GameManager.current_area:
		var area := node.active_area
		if area > 0 and not GameManager.is_zone_unlocked(area):
			return
		GameManager.set_current_area(area)
		_show_area(area)


func _unhandled_input(event: InputEvent) -> void:
	var click_pos := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		click_pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_pos = event.position
	if click_pos == Vector2.INF:
		return
	if dispatch_popup.visible or inventory_popup.visible or option_popup.visible or skill_popup.visible or collection_popup.visible:
		return
	var area_id := GameManager.current_area
	var view: Control = church_view if area_id == 0 else _zone_views.get(area_id, null)
	if view == null or not view.has_method("get_arena_rect"):
		return
	var rect: Rect2 = view.get_arena_rect()
	if not rect.has_point(click_pos):
		return
	var local_pos := click_pos - rect.position
	var best_id := ""
	var best_dist := 64.0
	for entry in GameManager.characters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var cid := str(entry.get("id", ""))
		var node := zone_manager.get_character_node(cid)
		if node == null or node.active_area != area_id:
			continue
		var d := node.position.distance_to(local_pos)
		if d < best_dist:
			best_dist = d
			best_id = cid
	if not best_id.is_empty():
		focus_character(best_id)
		get_viewport().set_input_as_handled()


func _on_skill_requested(char_id: String) -> void:
	skill_popup.open(char_id)


func _on_skill_changed(char_id: String) -> void:
	zone_manager.notify_character_stats_updated(char_id)
	_refresh_header()
	if dispatch_popup.visible:
		dispatch_popup.refresh()


func _on_collection_changed() -> void:
	for entry in GameManager.characters:
		if typeof(entry) == TYPE_DICTIONARY:
			zone_manager.notify_character_stats_updated(str(entry.get("id", "")))
	_refresh_header()
	_refresh_afk_rate()
	if dispatch_popup.visible:
		dispatch_popup.refresh()


func _on_character_progressed(char_id: String, level: int, star: int, star_up: bool) -> void:
	var entry := GameManager.get_character(char_id)
	var cls_name := str(DataLoader.get_class_data(str(entry.get("class", "nun"))).get("name", ""))
	if star_up:
		_show_toast("%s (%s) thăng %d sao!" % [cls_name, char_id, star])
	else:
		_show_toast("%s (%s) lên Lv.%d!" % [cls_name, char_id, level])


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


## Keeps the HUD clear of notches and Android navigation bars using the real safe area.
func _apply_safe_area() -> void:
	if safe_layout == null:
		return
	var view_size := get_viewport().get_visible_rect().size
	var win_px := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var left := SAFE_MARGIN
	var top := SAFE_MARGIN
	var right := SAFE_MARGIN
	var bottom := SAFE_MARGIN
	if win_px.x > 0 and win_px.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var sx := view_size.x / float(win_px.x)
		var sy := view_size.y / float(win_px.y)
		left = maxf(SAFE_MARGIN, float(safe.position.x) * sx)
		top = maxf(SAFE_MARGIN, float(safe.position.y) * sy)
		right = maxf(SAFE_MARGIN, float(win_px.x - safe.end.x) * sx)
		bottom = maxf(SAFE_MARGIN, float(win_px.y - safe.end.y) * sy)
	safe_layout.offset_left = left
	safe_layout.offset_top = top
	safe_layout.offset_right = -right
	safe_layout.offset_bottom = -bottom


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
			z_view.refresh_modifiers()
			z_view.update_stats(zone_manager.get_zone_stats(zid))


func _on_zone_difficulty_selected(zone_id: int, difficulty_id: String) -> void:
	var data := DataLoader.get_difficulty_data(difficulty_id)
	if data.is_empty():
		return
	var display_name := str(data.get("name", difficulty_id))
	if not GameManager.is_difficulty_unlocked(difficulty_id):
		_show_toast("Độ khó %s cần Chính điện Lv.%d." % [display_name, maxi(1, int(data.get("unlock_church_level", 1)))])
		return
	if GameManager.set_zone_difficulty(zone_id, difficulty_id):
		zone_manager.refresh_zone_modifiers(zone_id)
		_refresh_zone_headers()
		_refresh_afk_rate()
		_show_toast("Bãi %d: Độ khó %s" % [zone_id, display_name])
	else:
		_show_toast("Bãi %d chưa mở." % zone_id)


func _on_zone_density_selected(zone_id: int, density_id: String) -> void:
	var data := DataLoader.get_density_data(density_id)
	if data.is_empty():
		return
	var display_name := str(data.get("name", density_id))
	if not GameManager.is_density_unlocked(density_id):
		_show_toast("Mật độ %s cần Chính điện Lv.%d." % [display_name, maxi(1, int(data.get("unlock_church_level", 1)))])
		return
	if GameManager.set_zone_density(zone_id, density_id):
		zone_manager.refresh_zone_modifiers(zone_id)
		_refresh_zone_headers()
		_refresh_afk_rate()
		_show_toast("Bãi %d: Mật độ %s" % [zone_id, display_name])
	else:
		_show_toast("Bãi %d chưa mở." % zone_id)


func _on_zone_stats_updated(zone_id: int, stats: Dictionary) -> void:
	var z_view: VBoxContainer = _zone_views.get(zone_id, null)
	if z_view != null:
		z_view.update_stats(stats)


func _on_field_boss_spawned(zone_id: int, boss_name: String) -> void:
	_show_toast("Bãi %d: TRÙM %s xuất hiện!" % [zone_id, boss_name])
	_refresh_zone_headers()


func _on_field_boss_defeated(zone_id: int, boss_name: String, _summary: String) -> void:
	_show_toast("Bãi %d: Hạ trùm %s! Nhặt phần thưởng lớn ngay." % [zone_id, boss_name])
	_refresh_zone_headers()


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
	_toast_timer = 4.0
