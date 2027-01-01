extends CharacterState

## MOVE_TO_ZONE: leaves Church to assigned zone, then approaches nearest corrupted believer.

var _retarget_timer: float = 0.0


func enter() -> void:
	_retarget_timer = 0.0


func update(delta: float) -> void:
	if character == null or character.world == null:
		return

	var assigned := character.assigned_zone
	if assigned == 0:
		if character.active_area != 0:
			request_transition("RETURN_TO_CHURCH")
		else:
			request_transition("IDLE")
		return

	if character.is_hp_low():
		if character.active_area == 0:
			request_transition("REST")
		else:
			request_transition("FLEE")
		return

	if character.is_stamina_low():
		if character.active_area == 0:
			request_transition("REST")
		else:
			request_transition("RETURN_TO_CHURCH")
		return

	if character.active_area != assigned:
		var exit_pos := character.get_area_exit_point()
		if character.move_toward_point(exit_pos, delta):
			character.world.transfer_character_to_area(character, assigned)
		return

	if character.has_pending_loot():
		request_transition("COLLECT_LOOT")
		return

	_retarget_timer -= delta
	if not character.has_valid_target() or _retarget_timer <= 0.0:
		character.target_believer = character.world.find_nearest_believer(character.active_area, character.position)
		_retarget_timer = 0.35

	if not character.has_valid_target():
		var patrol_pt: Vector2 = character.world.get_zone_patrol_point(character.active_area, character.char_id)
		character.move_toward_point(patrol_pt, delta, 0.55)
		return

	var dist := character.position.distance_to(character.target_believer.position)
	if dist <= character.get_purify_range():
		request_transition("CHASE_ATTACK")
		return

	character.move_toward_point(character.target_believer.position, delta)
