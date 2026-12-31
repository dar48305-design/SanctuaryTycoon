class_name CharacterState
extends Node

## Base class for modular character states in StateMachine.

signal transition_requested(next_state_name: String)

var character: CharacterBase = null


func enter() -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


func request_transition(next_state_name: String) -> void:
	transition_requested.emit(next_state_name)
