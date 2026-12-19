class_name MoveCloseAbility
extends TokenAbility

# Prevents moving the same token twice.
var moved_tokens: Array[Token] = []


func _init() -> void:
	super(
		"Move Close",
		"Move up to two different adjacent tokens one space each"
	)
	target_count = 2
	uses_drag = true
	target_prompts = [
		"Drag an adjacent token one space, or choose Skip",
		"Drop onto a highlighted neighboring tile"
	]


func is_valid_target(
	source_token: Token,
	current_candidate: Node3D,
	existing_targets: Array[Node3D]
) -> bool:
	if source_token.current_tile == null or current_candidate == null:
		return false

	var board = source_token.current_tile.board

	if board == null:
		return false

	# Choose a token beside the activating token.
	if existing_targets.is_empty():
		if current_candidate is not Token:
			return false

		var chosen_token: Token = current_candidate

		if chosen_token == source_token:
			return false

		if moved_tokens.has(chosen_token):
			return false

		if chosen_token.current_tile == null:
			return false

		return board.are_adjacent(
			source_token.current_tile,
			chosen_token.current_tile
		)

	# Choose a destination beside the chosen token.
	if existing_targets.size() == 1:
		if not current_candidate.is_in_group("hex_tiles"):
			return false

		var chosen_token: Token = existing_targets[0]

		if not board.are_adjacent(
			chosen_token.current_tile,
			current_candidate
		):
			return false

		return current_candidate.can_add_token(chosen_token)

	return false


func activate(
	source_token: Token,
	targets: Array[Node3D] = []
) -> void:
	if targets.size() != target_count:
		push_error("Move Close requires a token and a destination.")
		return

	var checked_targets: Array[Node3D] = []

	for target in targets:
		if not is_valid_target(source_token, target, checked_targets):
			return

		checked_targets.append(target)

	var chosen_token: Token = targets[0]
	var destination: Node3D = targets[1]
	var previous_tile: Node3D = chosen_token.current_tile

	previous_tile.remove_token(chosen_token)
	chosen_token.current_tile = destination
	destination.add_token(chosen_token)

	moved_tokens.append(chosen_token)

	# Instructions shown after completing the first move.
	target_prompts[0] = "Drag a different adjacent token one space, or choose Skip to finish."

func has_more_moves() -> bool:
	return moved_tokens.size() < 2
