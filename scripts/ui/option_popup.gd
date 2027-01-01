extends Control

## Reusable bottom-sheet submenu: shows a list of choices and emits the selected id.

signal option_selected(option_id: String)

var _options: Array = []

@onready var title_label: Label = $Panel/Margin/VBox/HeaderRow/TitleLabel
@onready var btn_close: Button = $Panel/Margin/VBox/HeaderRow/BtnClose
@onready var option_list: VBoxContainer = $Panel/Margin/VBox/Scroll/OptionList
@onready var dim_bg: ColorRect = $DimBg


func _ready() -> void:
	visible = false
	btn_close.pressed.connect(close)
	dim_bg.gui_input.connect(_on_dim_input)


func open(title: String, options: Array) -> void:
	_options = options
	visible = true
	if title_label != null:
		title_label.text = title
	_rebuild()


func close() -> void:
	visible = false


func _rebuild() -> void:
	if option_list == null:
		return
	for child in option_list.get_children():
		child.queue_free()
	for raw in _options:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var opt: Dictionary = raw
		var btn := Button.new()
		var font_size := int(opt.get("font_size", 26))
		btn.custom_minimum_size = Vector2(0.0, 88.0 if font_size >= 24 else 104.0)
		btn.add_theme_font_size_override("font_size", font_size)
		btn.text = str(opt.get("text", ""))
		btn.disabled = bool(opt.get("disabled", false))
		var opt_id := str(opt.get("id", ""))
		btn.pressed.connect(func() -> void:
			close()
			option_selected.emit(opt_id)
		)
		option_list.add_child(btn)


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()
	elif event is InputEventScreenTouch and event.pressed:
		close()
