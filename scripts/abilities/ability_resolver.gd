class_name AbilityResolver
extends Node

signal ability_offered(ability: TokenAbility)
signal target_requested(selection_number: int)
signal resolution_finished
signal target_rejected(message: String)

enum State {
	IDLE,
	WAITING_FOR_CHOICE,
	SELECTING_TARGETS,
	ACTIVATING
}

var state: State = State.IDLE
var source_token: Token
var current_ability: TokenAbility
var selected_targets: Array[Node3D] = []

# the tiles currently flashing to show they are legal choices.
var flashing_tiles: Array[Node3D] = []

# the token the player is dragging to use a drag ability, if there is one.
var dragged_token: Token = null


# Starts the process after a token is first placed getting the token and its ability
func begin(token: Token, ability: TokenAbility) -> void:
	if state != State.IDLE: # if the state isnt idle end
		return
	
	# reset all values
	source_token = token
	current_ability = ability
	selected_targets.clear()
	
	# change state and let others know the ability is being offered
	state = State.WAITING_FOR_CHOICE
	ability_offered.emit(current_ability)


# Called when the player chooses to use the ability
func use_ability() -> void:
	if state != State.WAITING_FOR_CHOICE: # should only happen in waiting state
		return
	
	# if the ability has no targets activate it
	if current_ability.target_count == 0:
		_activate()
	else: # else change to the selecting targets state
		state = State.SELECTING_TARGETS
		target_requested.emit(1)
		_flash_selectable_tiles(selected_targets)


# Called when the player skips, including during target selection
func skip_ability() -> void:
	if state != State.WAITING_FOR_CHOICE and state != State.SELECTING_TARGETS:
		return

	_finish()


# Receives a token or tile clicked by the player after emitting target_requested
func select_target(clicked_object: Node3D) -> bool:
	if state != State.SELECTING_TARGETS:
		return false

	# drag abilities pick their targets by dragging a token, not by clicking
	if current_ability.uses_drag:
		return false

	if clicked_object == null:
		return false

	var candidate: Node3D = clicked_object
	
	# we call the abilities validation to make sure we are activating with correct values
	if not current_ability.is_valid_target(source_token, candidate, selected_targets):
		_reject(candidate, selected_targets)
		return false
	
	# add the candidate to the selected targets list for abilities requiring multiple targets
	selected_targets.append(candidate)
	
	if selected_targets.size() == current_ability.target_count:
		_activate()
	else:
		target_requested.emit(selected_targets.size() + 1)
		# the choices for the next selection are different, so flash those instead
		_flash_selectable_tiles(selected_targets)

	return true


# Performs the ability with the accepted selections
func _activate() -> void:
	state = State.ACTIVATING

	# This if statement says if we activate the otters ability it is now the source token
	if current_ability is ActivateAdjacentAbility:
		source_token = selected_targets[0]
		current_ability = source_token.ability

		selected_targets.clear()
		_clear_flashing_tiles()

		# Move Close needs to be made fresh for moving 2 tokens
		if current_ability is MoveCloseAbility:
			current_ability = MoveCloseAbility.new()

		state = State.WAITING_FOR_CHOICE
		use_ability()
		return

	current_ability.activate(source_token, selected_targets)

	if current_ability.has_more_moves():
		selected_targets.clear()
		state = State.SELECTING_TARGETS

		target_requested.emit(1)
		_flash_selectable_tiles(selected_targets)
	else:
		_finish()

# Called when the player presses on a token while a drag ability is picking its
# targets. Starts the drag and returns true if that token is a legal first target.
func begin_drag(token: Token, view_camera: Camera3D) -> bool:
	if state != State.SELECTING_TARGETS or not current_ability.uses_drag:
		return false

	if not current_ability.is_valid_target(source_token, token, selected_targets):
		_reject(token, selected_targets)
		return false

	dragged_token = token
	token.start_drag(view_camera)

	# the drag takes the token off its tile, but the ability moves it from that
	# tile, so keep the reference
	token.current_tile = token.source_tile

	# the token asks the ability where it may be dropped instead of placing itself
	token.drop_handler = _on_ability_drag_dropped

	# flash the tiles this token could be moved onto
	var chosen: Array[Node3D] = [token]
	_flash_selectable_tiles(chosen)

	return true


# Receives the dragged token when it is released, so the ability can move it or
# put it back where it was picked up.
func _on_ability_drag_dropped(token: Token) -> void:
	var destination: Node3D = token.hovered_tile
	var previous_tile: Node3D = token.source_tile

	dragged_token = null
	token.drop_handler = Callable()

	# put the token back on the tile it came from, since the drag took it out of
	# the stack and the ability moves it from there
	if previous_tile:
		previous_tile.add_token(token)
		token.current_tile = previous_tile

	var chosen: Array[Node3D] = [token]
	var valid: bool = destination != null and current_ability.is_valid_target(
		source_token,
		destination,
		chosen
	)

	if valid:
		selected_targets.clear()
		selected_targets.append(token)
		selected_targets.append(destination)

		_activate()
		return

	# not a legal destination, so the token stays where it was picked up, the
	# player is told why, and they can try another tile
	_reject(destination, chosen)
	_flash_selectable_tiles(selected_targets)


# tells the player why a target they offered was not accepted, using the
# ability's own explanation when it has one and the target prompt otherwise
func _reject(candidate: Node3D, existing_targets: Array[Node3D]) -> void:
	var reason: String = current_ability.get_rejection_reason(
		source_token,
		candidate,
		existing_targets
	)

	if reason.is_empty():
		# existing targets is always 1 behind the selection, so +1
		var selection_number: int = existing_targets.size() + 1
		reason = "Try Again: " + current_ability.get_target_prompt(selection_number)

	target_rejected.emit(reason)


# lets go of a dragged token without moving it, used when the ability ends early
func _cancel_drag() -> void:
	if dragged_token != null and is_instance_valid(dragged_token):
		dragged_token.drop_handler = Callable()

	dragged_token = null


# Clears the current ability and emits completion
func _finish() -> void:
	_cancel_drag()
	_clear_flashing_tiles()

	selected_targets.clear()
	source_token = null
	current_ability = null
	state = State.IDLE

	resolution_finished.emit()


# the board the activating token is on, or null if it has none.
func _board() -> Node3D:
	if source_token == null or source_token.current_tile == null:
		return null

	return source_token.current_tile.board


# flashes every tile the player could legally choose next, given the targets
# already chosen for the current selection
func _flash_selectable_tiles(existing_targets: Array[Node3D]) -> void:
	_clear_flashing_tiles()

	var board: Node3D = _board()

	if board == null:
		return

	for tile in board.tiles.values():
		if _is_selectable_tile(tile, existing_targets):
			tile.set_flashing(true)
			flashing_tiles.append(tile)


# a tile is a legal choice when it is a legal target itself, or when one of the
# tokens stacked on it is a legal target.
func _is_selectable_tile(
	tile: Node3D,
	existing_targets: Array[Node3D]
) -> bool:
	if current_ability == null:
		return false

	if current_ability.is_valid_target(source_token, tile, existing_targets):
		return true

	if tile.tokens.is_empty():
		return false

	var top_token: Token = tile.tokens.back()

	return current_ability.is_valid_target(
		source_token,
		top_token,
		existing_targets
	)


# stops the flashes started for the current selection
func _clear_flashing_tiles() -> void:
	for tile in flashing_tiles:
		if is_instance_valid(tile):
			tile.set_flashing(false)

	flashing_tiles.clear()


# Other code can use this to block dragging and bag draws
func is_resolving() -> bool:
	return state != State.IDLE
