class_name TabStrip
extends HBoxContainer

## Shared tab bar used by every menu and popup (same look, same behaviour).

signal tab_changed(tab_id: String)

var _buttons: Dictionary = {}
var _active_id: String = ""
var _tabs: Array = []


func _ready() -> void:
	add_theme_constant_override("separation", 8)


func set_tabs(tabs: Array, active_id: String = "") -> void:
	for child in get_children():
		child.queue_free()
	_buttons.clear()
	_tabs = tabs
	add_theme_constant_override("separation", 8)
	var target := active_id
	if target.is_empty() and not tabs.is_empty():
		var first: Dictionary = tabs[0]
		target = str(first.get("id", ""))
	_active_id = target
	for raw in tabs:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var tab: Dictionary = raw
		var tab_id := str(tab.get("id", ""))
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 64.0)
		btn.add_theme_font_size_override("font_size", 21)
		btn.text = str(tab.get("label", tab_id))
		btn.toggle_mode = true
		btn.disabled = bool(tab.get("disabled", false))
		btn.pressed.connect(func() -> void: _on_tab_pressed(tab_id))
		add_child(btn)
		_buttons[tab_id] = btn
	_update_styles()


func get_active() -> String:
	return _active_id


func set_active(tab_id: String, emit_signal_now: bool = false) -> void:
	if not _buttons.has(tab_id):
		return
	_active_id = tab_id
	_update_styles()
	if emit_signal_now:
		tab_changed.emit(tab_id)


func _on_tab_pressed(tab_id: String) -> void:
	if tab_id == _active_id:
		_update_styles()
		return
	_active_id = tab_id
	_update_styles()
	tab_changed.emit(tab_id)


func _update_styles() -> void:
	for id_key in _buttons.keys():
		var btn: Button = _buttons[id_key]
		if btn == null or not is_instance_valid(btn):
			continue
		var active := str(id_key) == _active_id
		btn.button_pressed = active
		btn.add_theme_color_override("font_color", Color(0.98, 0.86, 0.45) if active else Color(0.82, 0.86, 0.92))
		btn.add_theme_color_override("font_pressed_color", Color(0.98, 0.86, 0.45))
		btn.add_theme_color_override("font_hover_pressed_color", Color(0.98, 0.86, 0.45))
		btn.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.72) if active else Color(0.92, 0.95, 1.0))
