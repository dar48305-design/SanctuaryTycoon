extends Control

## Compact bottom-sheet menu used by every submenu. Uses the shared TabStrip UI.
## Open with open(title, options) or open_tabs(title, tabs, columns).

signal option_selected(option_id: String)

var _tabs: Array = []
var _active_tab_id: String = ""
var _columns: int = 2

@onready var title_label: Label = $Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var btn_close: Button = $Panel/Margin/VBox/HeaderRow/BtnClose
@onready var tabs: TabStrip = $Panel/Margin/VBox/Tabs
@onready var option_grid: GridContainer = $Panel/Margin/VBox/OptionGrid
@onready var dim_bg: ColorRect = $DimBg


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close)
	dim_bg.gui_input.connect(_on_dim_input)
	tabs.tab_changed.connect(_on_tab_changed)


func open(title: String, options: Array, columns: int = 1) -> void:
	open_tabs(title, [{ "id": "main", "label": title, "options": options }], columns)


func open_tabs(title: String, p_tabs: Array, columns: int = 2) -> void:
	_tabs = p_tabs
	_columns = maxi(1, columns)
	visible = true
	if title_label != null:
		title_label.text = title
	var tab_defs: Array = []
	for raw in _tabs:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var tab: Dictionary = raw
		tab_defs.append({ "id": str(tab.get("id", "")), "label": str(tab.get("label", "")) })
	if _tabs.size() > 1:
		tabs.visible = true
		if _active_tab_id.is_empty() or not _has_tab(_active_tab_id):
			_active_tab_id = str(tab_defs[0].get("id", "")) if not tab_defs.is_empty() else ""
		tabs.set_tabs(tab_defs, _active_tab_id)
	else:
		tabs.visible = false
		_active_tab_id = str(tab_defs[0].get("id", "")) if not tab_defs.is_empty() else ""
	_rebuild()


func close() -> void:
	visible = false


func _has_tab(tab_id: String) -> bool:
	for raw in _tabs:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == tab_id:
			return true
	return false


func _on_tab_changed(tab_id: String) -> void:
	_active_tab_id = tab_id
	_rebuild()


func _current_tab() -> Dictionary:
	for raw in _tabs:
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == _active_tab_id:
			return raw as Dictionary
	if not _tabs.is_empty() and typeof(_tabs[0]) == TYPE_DICTIONARY:
		return _tabs[0] as Dictionary
	return {}


func _rebuild() -> void:
	if option_grid == null:
		return
	for child in option_grid.get_children():
		child.queue_free()
	var tab := _current_tab()
	var cols := int(tab.get("columns", _columns))
	option_grid.columns = maxi(1, cols)
	var options: Variant = tab.get("options", [])
	if typeof(options) != TYPE_ARRAY:
		return
	for raw in (options as Array):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var opt: Dictionary = raw
		var btn := Button.new()
		var font_size := int(opt.get("font_size", 22))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 64.0 if font_size <= 22 else 78.0)
		btn.add_theme_font_size_override("font_size", font_size)
		btn.text = str(opt.get("text", ""))
		btn.disabled = bool(opt.get("disabled", false))
		var opt_id := str(opt.get("id", ""))
		btn.pressed.connect(func() -> void:
			close()
			option_selected.emit(opt_id)
		)
		option_grid.add_child(btn)


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	elif event is InputEventScreenTouch and event.pressed:
		close()
