class_name StateMachine
extends Node

## Finite State Machine coordinating IDLE -> MOVE_TO_ZONE -> CHASE_ATTACK -> COLLECT_LOOT -> RETURN_TO_CHURCH -> REST.

signal state_changed(from_state: String, to_state: String)

@export var initial_state_name: String = "IDLE"

var current_state: CharacterState = null
var current_state_name: String = ""
var _states: Dictionary = {}
var _character: CharacterBase = null


func setup(character: CharacterBase) -> void:
	_character = character
	_states.clear()
	for child in get_children():
		if child is CharacterState:
			var st: CharacterState = child
			var key := st.name.to_upper()
			st.character = _character
			_states[key] = st
			if not st.transition_requested.is_connected(_on_transition_requested):
				st.transition_requested.connect(_on_transition_requested)

	if _states.has(initial_state_name.to_upper()):
		transition_to(initial_state_name.to_upper())
	elif not _states.is_empty():
		var first_key := str(_states.keys()[0])
		transition_to(first_key)


func update(delta: float) -> void:
	if current_state != null:
		current_state.update(delta)


func transition_to(next_state_name: String) -> void:
	var key := next_state_name.to_upper()
	if not _states.has(key):
		push_warning("StateMachine: unknown state '%s'" % key)
		return
	if current_state_name == key and current_state != null:
		return

	var prev_name := current_state_name
	if current_state != null:
		current_state.exit()

	current_state = _states[key]
	current_state_name = key
	if _character != null:
		_character.set_state_display(current_state_name)
	current_state.enter()
	state_changed.emit(prev_name, current_state_name)


func _on_transition_requested(next_state_name: String) -> void:
	transition_to(next_state_name)
