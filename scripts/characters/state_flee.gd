extends CharacterState

## FLEE: low HP. Runs to the zone exit and back to Church while monsters chase
## inside the zone bounds (monsters never leave their zone).

const FLEE_SPEED_MULT := 1.28


func update(delta: float) -> void:
	if character == null or character.world == null:
		return

	if character.active_area == 0:
		request_transition("RETURN_TO_CHURCH")
		return

	var exit_pos := character.get_area_exit_point()
	if character.move_toward_point(exit_pos, delta, FLEE_SPEED_MULT):
		character.world.transfer_character_to_area(character, 0)
		request_transition("RETURN_TO_CHURCH")
