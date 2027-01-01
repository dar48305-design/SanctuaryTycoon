extends CharacterState

## REST: recovers stamina and HP in Church using Infirmary bonus.


func update(delta: float) -> void:
	if character == null or character.world == null:
		return

	if character.active_area != 0:
		request_transition("RETURN_TO_CHURCH")
		return

	var stats := character.get_effective_stats()
	var rest_rate := float(stats.get("rest_rate", 14.0))
	character.restore_stamina(rest_rate * delta)
	character.restore_hp(rest_rate * 0.8 * delta)

	if character.get_stamina_ratio() >= 0.98 and character.get_hp_ratio() >= 0.9:
		if character.assigned_zone != 0 and not character.is_hp_low():
			request_transition("MOVE_TO_ZONE")
		else:
			request_transition("IDLE")
