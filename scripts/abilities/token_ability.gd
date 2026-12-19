class_name TokenAbility
extends RefCounted

var ability_name: String #the name of the ability ex: fire
var description: String # the description of the ability
var target_count: int = 0 # 0 if we are not targeting anything, 1 for 1, 2 for 2 and so on.
var target_prompts: Array[String] = []
# true when the ability picks its targets by dragging a token instead of
# clicking a token and then a destination.
var uses_drag: bool = false


func _init(
	name_value: String = "",
	description_value: String = ""
) -> void:
	ability_name = name_value
	description = description_value

# this is used to get the prompt the user should be seeing to activate an ability
func get_target_prompt(selection_number: int) -> String:
	var index = selection_number - 1 # transforms to index

	# makes sure you stay in index
	if index >= 0 and index < target_prompts.size():
		return target_prompts[index]

	return "Choose target " + str(selection_number) + "." # A fall back if things break

# why a candidate cannot be chosen as the next target, worded for the player.
# An empty string means the choice is legal, or that the ability has nothing to
# add and the generic target prompt should be shown instead.
func get_rejection_reason(
	_source_token: Token,
	_current_candidate: Node3D,
	_existing_targets: Array[Node3D]
) -> String:
	return ""

# we take the token that is activating the ability, the tile/token
# that is currently being checked for if it is valid, then all the previously 
# validated candidates in an array to check if the selection is still valid
func is_valid_target(
	_source_token: Token,
	_current_candidate: Node3D,
	_existing_targets: Array[Node3D]
) -> bool:
	if target_count > 0:
		push_error("Targeted abilities must implement is_valid_target().")

	return false

# Receives the source token and validated targets, then activates the ability.
# If targets are omitted, the array defaults to empty.
func activate(
	_token: Token,
	_targets: Array[Node3D] = []
) -> void:
	push_error("This ability must implement activate().")
	
# Most abilities finish after activating once
func has_more_moves() -> bool:
	return false
