class_name ActivateAdjacentAbility
extends TokenAbility


func _init() -> void:
	super(
		"Activate Adjacent",
		"Activate the ability of an adjacent token"
	)

	target_count = 1
	uses_drag = false

	target_prompts = [
		"Choose an adjacent token to activate its ability"
	]


func is_valid_target(
	source_token: Token,
	current_candidate: Node3D,
	_existing_targets: Array[Node3D]
) -> bool:
	if current_candidate is not Token:
		return false

	var chosen_token: Token = current_candidate

	if chosen_token.ability == null:
		return false

	if chosen_token.ability is ActivateAdjacentAbility:
		return false

	if chosen_token.current_tile == null:
		return false

	var board = source_token.current_tile.board

	return board.are_adjacent(
		source_token.current_tile,
		chosen_token.current_tile
	)
