extends CharacterState

## IDLE: waits in Church or dispatches to assigned zone when stamina and HP allow.

var _recheck_timer: float = 0.0


func enter() -> void:
	_recheck_timer = 0.0


func update(delta: float) -> void:
	if character == null:
		return
	_recheck_timer -= delta
	if _recheck_timer > 0.0:
		return
	_recheck_timer = 0.25

	var assigned := character.assigned_zone
	var max_stam := character.get_max_stamina()

	if character.is_hp_low():
		if character.active_area == 0:
			request_transition("REST")
		else:
			request_transition("FLEE")
		return

	if assigned == 0:
		if character.active_area != 0:
			request_transition("RETURN_TO_CHURCH")
		elif character.stamina < max_stam * 0.98 or character.get_hp_ratio() < 0.9:
			request_transition("REST")
		return

	if character.is_stamina_low():
		if character.active_area == 0:
			request_transition("REST")
		else:
			request_transition("RETURN_TO_CHURCH")
		return

	if character.has_pending_loot():
		request_transition("COLLECT_LOOT")
		return

	request_transition("MOVE_TO_ZONE")
