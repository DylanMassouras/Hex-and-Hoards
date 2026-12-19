class_name MoveFarAbility
extends TokenAbility


func _init() -> void:
	super(
		"Move Far",
		"Move an adjacent token to any other available space, 
		including the using the ability."
	)
	target_count = 2 # the adjacent token to move and the tile to move it to
	uses_drag = true # the token is dragged onto its destination instead of clicked
	target_prompts = [ # the prompt for when the user needs to pick the token up
		"Drag a token on a hex beside the activating token onto a highlighted tile."
	]

# this function takes in a source token activating an ability, a current candidate
# and all previous candidates, then says why the candidate cannot be chosen.
# An empty reason means it can: the first candidate is the token being dragged,
# the second, with that token already chosen, is the tile it is dropped on.
func get_rejection_reason(
	source_token: Token,
	current_candidate: Node3D,
	existing_targets: Array[Node3D]
) -> String:
	# get the board our token is on
	if source_token.current_tile == null:
		return "The activating token is no longer on the board."

	var board = source_token.current_tile.board

	if board == null:
		return "The activating token is no longer on the board."

	# First selection, the token being dragged by the ability
	if existing_targets.is_empty():
		if current_candidate is not Token:
			return "Pick up a token beside the activating token, not a tile."

		var chosen_token: Token = current_candidate

		# The activating token cannot move itself
		if chosen_token == source_token:
			return "A token cannot use an ability to move itself."

		if chosen_token.current_tile == null:
			return "That token is not on the board."

		# the two tokens have to be next to each other
		if not board.are_adjacent(source_token.current_tile, chosen_token.current_tile):
			return "That token is not beside the activating token."

		return ""

	# Second selection, the tile the dragged token is dropped on.
	if existing_targets.size() == 1:
		if current_candidate == null or not current_candidate.is_in_group("hex_tiles"):
			return "Drop the token onto a highlighted tile."

		var chosen_token: Token = existing_targets[0]

		# you cannot move the token onto the tile it already sits on
		if current_candidate == chosen_token.current_tile:
			return "That token is already on that tile."

		if not current_candidate.can_add_token(chosen_token):
			return "That tile is full."

		return ""

	return "Drop the token onto a highlighted tile."

# a candidate can be chosen when there is nothing to complain about
func is_valid_target(
	source_token: Token,
	current_candidate: Node3D,
	existing_targets: Array[Node3D]
) -> bool:
	return get_rejection_reason(
		source_token,
		current_candidate,
		existing_targets
	).is_empty()

# actually activating the ability checks both targets of the ability then uses
# them to move an adjacent token to any tile
func activate(
	source_token: Token,
	targets: Array[Node3D] = []
) -> void:
	if targets.size() != target_count:
		push_error("Move Far requires a token and a destination tile")
		return

	# Check both selections again before changing the board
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
