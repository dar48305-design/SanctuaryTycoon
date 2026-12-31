extends CharacterState

## PURIFY: channels purification pulses (single-target or AoE) on corrupted believers.

const PULSE_INTERVAL := 0.55

var _pulse_timer: float = 0.0


func enter() -> void:
	_pulse_timer = 0.25


func update(delta: float) -> void:
	if character == null or character.world == null:
		return

	if character.assigned_zone == 0:
		request_transition("RETURN_TO_CHURCH")
		return

	if character.active_area != character.assigned_zone:
		request_transition("MOVE_TO_ZONE")
		return

	if not character.has_valid_target():
		if character.has_pending_loot():
			request_transition("COLLECT_LOOT")
		else:
			request_transition("MOVE_TO_ZONE")
		return

	var max_range := character.get_purify_range() + 18.0
	if character.position.distance_to(character.target_believer.position) > max_range:
		request_transition("MOVE_TO_ZONE")
		return

	_pulse_timer -= delta
	if _pulse_timer > 0.0:
		return
	_pulse_timer = PULSE_INTERVAL

	var zone_data := DataLoader.get_zone_data(character.active_area)
	var drain_per_purify := float(zone_data.get("stamina_drain_per_purify", 12.0))
	var pulse_drain := drain_per_purify * 0.28
	character.consume_stamina(pulse_drain)

	var stats := character.get_effective_stats()
	var pulse_damage := float(stats.get("purify_power", 18.0)) * PULSE_INTERVAL
	var aoe_radius := float(stats.get("aoe_radius", 0.0))

	character.play_action_bounce()
	var purified_count: int = character.world.apply_purify_pulse(
		character,
		character.active_area,
		character.target_believer,
		pulse_damage,
		aoe_radius
	)

	if purified_count > 0 or character.has_pending_loot():
		request_transition("COLLECT_LOOT")
	elif character.stamina <= 0.0:
		request_transition("RETURN_TO_CHURCH")
