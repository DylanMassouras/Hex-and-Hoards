class_name SwapAbility
extends TokenAbility


func _init() -> void:
	super(
		"Swap",
		"Swap two other tokens anywhere on the board."
	)

	target_count = 2
	uses_drag = false

	target_prompts = [
		"Choose the first token to swap, excluding the activating token.",
		"Choose a different token to swap with, excluding the activating token."
	]


func is_valid_target(
	source_token: Token,
	current_candidate: Node3D,
	existing_targets: Array[Node3D]
) -> bool:
	if current_candidate is not Token:
		return false

	var chosen_token: Token = current_candidate

	if chosen_token == source_token:
		return false

	if source_token.current_tile == null:
		return false

	var chosen_tile = chosen_token.current_tile

	if chosen_tile == null:
		return false

	# First selection.
	if existing_targets.is_empty():
		return true

	# Second selection.
	if existing_targets.size() == 1:
		var first_token: Token = existing_targets[0]

		if chosen_token == first_token:
			return false

		if chosen_tile == first_token.current_tile:
			return false

		return true

	return false


func activate(
	source_token: Token,
	targets: Array[Node3D] = []
) -> void:
	if targets.size() != target_count:
		push_error("Swap requires two tokens.")
		return

	# Check both selections before changing either stack
	var checked_targets: Array[Node3D] = []

	for target in targets:
		if not is_valid_target(source_token, target, checked_targets):
			return

		checked_targets.append(target)

	var first_token: Token = targets[0]
	var second_token: Token = targets[1]

	var first_tile: Node3D = first_token.current_tile
	var second_tile: Node3D = second_token.current_tile

	# Remove both first so even full stacks have room.
	first_tile.remove_token(first_token)
	second_tile.remove_token(second_token)

	first_token.current_tile = second_tile
	second_token.current_tile = first_tile

	second_tile.add_token(first_token)
	first_tile.add_token(second_token)
