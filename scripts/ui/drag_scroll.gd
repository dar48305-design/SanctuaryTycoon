class_name DragScroll
extends ScrollContainer

## ScrollContainer that also scrolls when a finger drags anywhere inside it
## (buttons and labels inside no longer block the drag).

const DRAG_CLICK_TOLERANCE := 16.0

var _dragging: bool = false
var _drag_distance: float = 0.0


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_dragging = false
		return
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _inside(event.position):
				_dragging = true
				_drag_distance = 0.0
		else:
			if _dragging and _drag_distance > DRAG_CLICK_TOLERANCE:
				get_viewport().set_input_as_handled()
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_apply_scroll(event.relative.y)


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _inside(event.position):
			_dragging = true
			_drag_distance = 0.0
	else:
		if _dragging and _drag_distance > DRAG_CLICK_TOLERANCE:
			get_viewport().set_input_as_handled()
		_dragging = false


func _handle_drag(event: InputEventScreenDrag) -> void:
	if _dragging:
		_apply_scroll(event.relative.y)


func _apply_scroll(delta_y: float) -> void:
	scroll_vertical = maxi(0, int(scroll_vertical - int(round(delta_y))))
	_drag_distance += absf(delta_y)
	if _drag_distance > DRAG_CLICK_TOLERANCE:
		get_viewport().set_input_as_handled()


func _inside(pos: Vector2) -> bool:
	return get_global_rect().has_point(pos)
