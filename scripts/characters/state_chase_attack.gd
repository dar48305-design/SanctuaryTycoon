extends CharacterState

## CHASE_ATTACK: pursues corrupted believers (monsters chase characters too) and attacks
## them while in range. Low HP makes the character flee back to Church.

const ATTACK_INTERVAL := 0.55
const CHASE_SPEED_MULT := 1.18

var _attack_timer: float = 0.0
var _retarget_timer: float = 0.0


func enter() -> void:
	_attack_timer = 0.15
	_retarget_timer = 0.0


func update(delta: float) -> void:
	if character == null or character.world == null:
		return

	if character.assigned_zone == 0:
		request_transition("RETURN_TO_CHURCH")
		return

	if character.active_area != character.assigned_zone:
		request_transition("MOVE_TO_ZONE")
		return

	if character.is_hp_low():
		request_transition("FLEE")
		return

	if character.stamina <= 0.0:
		request_transition("RETURN_TO_CHURCH")
		return
	if character.is_stamina_low():
		if character.active_area == 0:
			request_transition("REST")
		else:
			request_transition("RETURN_TO_CHURCH")
		return

	_retarget_timer -= delta
	if not character.has_valid_target() or _retarget_timer <= 0.0:
		character.target_believer = character.world.find_nearest_believer(character.active_area, character.position)
		_retarget_timer = 0.3

	if not character.has_valid_target():
		if character.has_pending_loot():
			request_transition("COLLECT_LOOT")
		else:
			request_transition("MOVE_TO_ZONE")
		return

	var target_pos: Vector2 = character.target_believer.position
	var dist := character.position.distance_to(target_pos)
	var attack_range := character.get_purify_range()

	# Chase the target while it moves; attack only when close enough.
	if dist > attack_range:
		character.move_toward_point(target_pos, delta, CHASE_SPEED_MULT)
		return

	_attack_timer -= delta
	if _attack_timer > 0.0:
		return
	_attack_timer = ATTACK_INTERVAL

	var zone_data := DataLoader.get_zone_data(character.active_area)
	var drain_per_purify := float(zone_data.get("stamina_drain_per_purify", 12.0))
	character.consume_stamina(drain_per_purify * 0.28)

	var stats := character.get_effective_stats()
	var pulse_damage := float(stats.get("purify_power", 18.0)) * ATTACK_INTERVAL
	var aoe_radius := float(stats.get("aoe_radius", 0.0))

	character.play_action_bounce()
	var purified_count: int = character.world.apply_purify_pulse(
		character,
		character.active_area,
		character.target_believer,
		pulse_damage,
		aoe_radius
	)

	if purified_count > 0 or not character.has_valid_target():
		_retarget_timer = 0.0
		if character.has_pending_loot():
			request_transition("COLLECT_LOOT")
