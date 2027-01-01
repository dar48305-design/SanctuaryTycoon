extends CharacterState

## COLLECT_LOOT: picks up dropped reward packets after purifying believers.

var _pickup_delay: float = 0.0


func enter() -> void:
	_pickup_delay = 0.0


func update(delta: float) -> void:
	if character == null or character.world == null:
		return

	if character.is_hp_low() and character.active_area > 0:
		request_transition("FLEE")
		return

	if _pickup_delay > 0.0:
		_pickup_delay -= delta
		return

	if not character.has_pending_loot():
		if character.assigned_zone == 0 or character.is_stamina_low():
			request_transition("RETURN_TO_CHURCH")
		else:
			request_transition("MOVE_TO_ZONE")
		return

	var packet: Dictionary = character.pending_loot[0]
	var loot_pos: Vector2 = packet.get("position", character.position)
	if character.move_toward_point(loot_pos, delta, 1.15):
		character.world.collect_loot_packet(character, character.active_area, packet)
		character.pending_loot.pop_front()
		character.play_action_bounce()
		_pickup_delay = 0.12
