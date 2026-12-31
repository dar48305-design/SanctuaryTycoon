extends CharacterState

## RETURN_TO_CHURCH: leaves the zone and walks back to the Church rest area.


func update(delta: float) -> void:
	if character == null or character.world == null:
		return

	# If player reassigned character back to a zone and stamina is sufficient, go right back.
	if character.assigned_zone != 0 and character.get_stamina_ratio() >= 0.35:
		request_transition("MOVE_TO_ZONE")
		return

	if character.active_area != 0:
		var exit_pos := character.get_area_exit_point()
		if character.move_toward_point(exit_pos, delta):
			character.world.transfer_character_to_area(character, 0)
		return

	var rest_pos: Vector2 = character.world.get_church_rest_point(character.char_id)
	if character.move_toward_point(rest_pos, delta):
		if character.stamina < character.get_max_stamina() * 0.98:
			request_transition("REST")
		else:
			request_transition("IDLE")
