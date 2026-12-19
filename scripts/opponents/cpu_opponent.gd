class_name CpuOpponent
extends Node

# Emitted after a CPU token is added to the scene, so the play state can make
# it clickable when the player later uses an ability on it.
signal token_placed(token: Token)

# Runs the CPU's turn using only its own hand and the public board.
# The CPU draws random tokens from the shared bag, places them, uses abilities,
# and leaves scoring and end of turn to the play state.

# Delays between actions so the player can follow the CPU turn.
const TURN_START_DELAY: float = 0.5
const PLACEMENT_PAUSE: float = 0.35
const ABILITY_PAUSE: float = 0.35
const EXTRA_ABILITY_PAUSE: float = 0.25

# Prefix for console logs so CPU actions are easy to find.
const LOG_PREFIX: String = "[CPU]"

# References for the current CPU turn. These are reset on every turn.
var _board: Node3D
var _token_bag: TokenBag
var _hand: Array[CardData]
var _turn_manager: TurnManager
var _token_parent: Node


# Takes one complete CPU placement turn. The play state calls this at the start
# of the CPU turn, then scores the CPU hand after this method finishes.
func take_turn(
	board: Node3D,
	token_bag: TokenBag,
	hand: Array[CardData],
	turn_manager: TurnManager,
	token_parent: Node
) -> void:
	_board = board
	_token_bag = token_bag
	_hand = hand
	_turn_manager = turn_manager
	_token_parent = token_parent

	print("%s Turn start. Hand: %d card(s), tokens left: %d" % [
		LOG_PREFIX, _hand.size(), _token_bag.get_remaining_count()
	])

	await _wait(TURN_START_DELAY)

	# Keep placing while a normal or extra placement is left and tokens remain.
	while _is_cpu_turn_active():
		if _turn_manager.placements_left <= 0:
			break

		var token: Token = _token_bag.draw_token()
		if token == null:
			print("%s Bag is empty. Placements forfeited." % LOG_PREFIX)
			_turn_manager.forfeit_placements()
			break

		await _place_and_resolve_ability(token)


# True while the CPU is still in its placement step.
func _is_cpu_turn_active() -> bool:
	if not is_inside_tree() or _turn_manager == null:
		return false

	return (
		_turn_manager.active_owner == TurnManager.Owner.CPU
		and _turn_manager.phase == TurnPhase.Phase.PLACE
	)


# Waits for a short time without blocking the rest of the game.
func _wait(seconds: float) -> void:
	if not is_inside_tree():
		return

	await get_tree().create_timer(seconds).timeout


# Places one drawn token on the best legal tile, then uses its ability.
func _place_and_resolve_ability(token: Token) -> void:
	var destination: Node3D = CpuMoveEvaluator.choose_placement(
		_board, _hand, token.token_color
	)

	# The board is full, so the token goes back and the turn stops placing.
	if destination == null:
		print("%s No legal tile for %s token. Placement forfeited." % [
			LOG_PREFIX, _color_name(token.token_color)
		])
		_token_bag.return_token(token)
		token.free()
		_turn_manager.forfeit_placements()
		return

	_token_parent.add_child(token)
	token_placed.emit(token)
	token.current_tile = destination
	destination.add_token(token)
	token.has_been_placed = true
	_turn_manager.placement_used()

	# Log the placed token and the hand progress after this placement.
	var evaluation: Dictionary = _current_evaluation()
	print("%s Place %s token at %s -> score damage %d, missing cells %d" % [
		LOG_PREFIX,
		_color_name(token.token_color),
		_tile_text(destination),
		evaluation["score_damage"],
		evaluation["missing_cells"]
	])

	await _wait(PLACEMENT_PAUSE)

	# An ability still resolves after the last normal placement is used.
	if not _is_cpu_turn_active():
		return

	if token.ability != null:
		await _resolve_ability(token, token.ability)


# Uses one token ability. Each ability only changes the board when the move
# gives the CPU hand a better position; otherwise the CPU skips it.
func _resolve_ability(source_token: Token, ability: TokenAbility) -> void:
	if ability is ExtraTokenAbility:
		await _use_extra_token_ability(
			source_token, ability as ExtraTokenAbility
		)
	elif ability is ActivateAdjacentAbility:
		await _use_activate_adjacent_ability(
			source_token, ability as ActivateAdjacentAbility
		)
	elif ability is MoveFarAbility:
		await _use_move_far_ability(source_token, ability as MoveFarAbility)
	elif ability is MoveCloseAbility:
		await _use_move_close_ability(
			source_token, ability as MoveCloseAbility
		)
	elif ability is SwapAbility:
		await _use_swap_ability(source_token, ability as SwapAbility)


# Extra Token always helps when the bag still has a token. Its signal adds a
# placement in the same way that the player's Extra Token does.
func _use_extra_token_ability(
	source_token: Token,
	ability: ExtraTokenAbility
) -> void:
	if _token_bag.get_remaining_count() <= 0:
		print("%s Skip Extra Token at %s: the bag is empty." % [
			LOG_PREFIX, _tile_text(source_token.current_tile)
		])
		return

	print("%s Use Extra Token at %s -> extra placement." % [
		LOG_PREFIX, _tile_text(source_token.current_tile)
	])

	ability.extra_token_requested.connect(
		_turn_manager.grant_extra_placement
	)
	ability.activate(source_token)
	ability.extra_token_requested.disconnect(
		_turn_manager.grant_extra_placement
	)

	await _wait(EXTRA_ABILITY_PAUSE)


# Move Far moves one adjacent token to any other tile with room.
func _use_move_far_ability(
	source_token: Token,
	ability: MoveFarAbility
) -> void:
	if not _is_cpu_turn_active():
		return

	var plan: Dictionary = _plan_move_far(source_token, ability)
	var targets: Array[Node3D] = plan["targets"]

	if targets.is_empty():
		print("%s Skip Move Far at %s: no move improves the hand." % [
			LOG_PREFIX, _tile_text(source_token.current_tile)
		])
		return

	var evaluation: Dictionary = plan["evaluation"]
	print("%s Use Move Far at %s: move %s to %s -> score damage %d, missing cells %d" % [
		LOG_PREFIX,
		_tile_text(source_token.current_tile),
		_token_label(targets[0]),
		_tile_text(targets[1]),
		evaluation["score_damage"],
		evaluation["missing_cells"]
	])

	ability.activate(source_token, targets)
	await _wait(ABILITY_PAUSE)


# Move Close moves up to two different adjacent tokens one tile each. The CPU
# tries each move in turn and stops early when no second move helps.
func _use_move_close_ability(
	source_token: Token,
	ability: MoveCloseAbility
) -> void:
	if not _is_cpu_turn_active():
		return

	while ability.has_more_moves():
		var plan: Dictionary = _plan_move_close(source_token, ability)
		var targets: Array[Node3D] = plan["targets"]

		if targets.is_empty():
			# Only log a skip before the first move, not between moves.
			if ability.moved_tokens.is_empty():
				print("%s Skip Move Close at %s: no move improves the hand." % [
					LOG_PREFIX, _tile_text(source_token.current_tile)
				])
			break

		var evaluation: Dictionary = plan["evaluation"]
		print("%s Use Move Close at %s: move %s to %s -> score damage %d, missing cells %d" % [
			LOG_PREFIX,
			_tile_text(source_token.current_tile),
			_token_label(targets[0]),
			_tile_text(targets[1]),
			evaluation["score_damage"],
			evaluation["missing_cells"]
		])

		ability.activate(source_token, targets)
		await _wait(ABILITY_PAUSE)

		if not _is_cpu_turn_active():
			return


# Swap trades two other top tokens on different tiles.
func _use_swap_ability(
	source_token: Token,
	ability: SwapAbility
) -> void:
	if not _is_cpu_turn_active():
		return

	var plan: Dictionary = _plan_swap(source_token, ability)
	var targets: Array[Node3D] = plan["targets"]

	if targets.is_empty():
		print("%s Skip Swap at %s: no swap improves the hand." % [
			LOG_PREFIX, _tile_text(source_token.current_tile)
		])
		return

	var evaluation: Dictionary = plan["evaluation"]
	print("%s Use Swap at %s: swap %s with %s -> score damage %d, missing cells %d" % [
		LOG_PREFIX,
		_tile_text(source_token.current_tile),
		_token_label(targets[0]),
		_token_label(targets[1]),
		evaluation["score_damage"],
		evaluation["missing_cells"]
	])

	ability.activate(source_token, targets)
	await _wait(ABILITY_PAUSE)


# Activate Adjacent uses the ability of one token beside the new token.
func _use_activate_adjacent_ability(
	source_token: Token,
	ability: ActivateAdjacentAbility
) -> void:
	if not _is_cpu_turn_active() or source_token.current_tile == null:
		return

	var valid_candidates: Array[Token] = []
	for candidate: Token in _adjacent_top_tokens(source_token.current_tile):
		if ability.is_valid_target(source_token, candidate, []):
			valid_candidates.append(candidate)

	if valid_candidates.is_empty():
		print("%s Skip Activate Adjacent at %s: no valid neighbor." % [
			LOG_PREFIX, _tile_text(source_token.current_tile)
		])
		return

	# An Extra Token next to the new token gives a free placement, so use it
	# first when the bag still has a token.
	if _token_bag.get_remaining_count() > 0:
		for candidate: Token in valid_candidates:
			if candidate.ability is ExtraTokenAbility:
				await _activate_adjacent_target(candidate)
				return

	# Otherwise choose the adjacent ability that gives the best board for the
	# CPU hand. Skip when no adjacent ability makes the board better.
	var baseline: Dictionary = _current_evaluation()
	var best_candidate: Token = null
	var best_evaluation: Dictionary = baseline

	for candidate: Token in valid_candidates:
		var preview: Dictionary = _preview_adjacent_ability(candidate)
		if CpuMoveEvaluator.is_better(preview, best_evaluation):
			best_evaluation = preview
			best_candidate = candidate

	if best_candidate == null:
		print("%s Skip Activate Adjacent at %s: no neighbor ability improves the hand." % [
			LOG_PREFIX, _tile_text(source_token.current_tile)
		])
		return

	await _activate_adjacent_target(best_candidate)


# Activates the chosen adjacent token's ability. This follows the same special
# rule as AbilityResolver: enable that token's own ability, and use a fresh
# Move Close so it can move up to two tokens.
func _activate_adjacent_target(target_token: Token) -> void:
	var next_ability: TokenAbility = target_token.ability

	if next_ability is MoveCloseAbility:
		next_ability = MoveCloseAbility.new()

	print("%s Activate Adjacent: trigger %s of %s" % [
		LOG_PREFIX, next_ability.ability_name, _token_label(target_token)
	])

	await _resolve_ability(target_token, next_ability)


# Previews the best board an adjacent token's ability can make in one use.
func _preview_adjacent_ability(target_token: Token) -> Dictionary:
	var ability: TokenAbility = target_token.ability

	if ability is MoveFarAbility:
		return _plan_move_far(target_token, ability as MoveFarAbility)["evaluation"]

	if ability is MoveCloseAbility:
		var fresh_ability: MoveCloseAbility = MoveCloseAbility.new()
		return _plan_move_close(target_token, fresh_ability)["evaluation"]

	if ability is SwapAbility:
		return _plan_swap(target_token, ability as SwapAbility)["evaluation"]

	return _current_evaluation()


# Evaluates the current public board for the CPU hand.
func _current_evaluation() -> Dictionary:
	var stacks: Dictionary = CpuMoveEvaluator.read_stacks(_board)
	return CpuMoveEvaluator.evaluate(stacks, _hand)


# Finds the best legal Move Far token and destination. Returns no targets when
# the current board is already as good as every possible move.
func _plan_move_far(
	source_token: Token,
	ability: MoveFarAbility
) -> Dictionary:
	var stacks: Dictionary = CpuMoveEvaluator.read_stacks(_board)
	var baseline: Dictionary = CpuMoveEvaluator.evaluate(stacks, _hand)
	var best_targets: Array[Node3D] = []
	var best_evaluation: Dictionary = baseline
	var source_tile: Node3D = source_token.current_tile

	if source_tile == null or source_tile.board == null:
		return {"targets": best_targets, "evaluation": best_evaluation}

	var board: Node3D = source_tile.board

	for candidate: Token in _adjacent_top_tokens(source_tile):
		if not ability.is_valid_target(source_token, candidate, []):
			continue

		var from_position: Vector2i = _tile_position(candidate.current_tile)

		for position: Vector2i in CpuMoveEvaluator.sorted_positions(stacks):
			var destination: Node3D = board.tiles[position]
			if not ability.is_valid_target(
				source_token, destination, [candidate]
			):
				continue

			var simulated: Dictionary = CpuMoveEvaluator.copy_stacks(stacks)
			CpuMoveEvaluator.move_top_token(
				simulated, from_position, position
			)
			var evaluation: Dictionary = CpuMoveEvaluator.evaluate(
				simulated, _hand
			)

			if CpuMoveEvaluator.is_better(evaluation, best_evaluation):
				best_evaluation = evaluation
				best_targets.clear()
				best_targets.append(candidate)
				best_targets.append(destination)

	return {"targets": best_targets, "evaluation": best_evaluation}


# Finds the best legal single Move Close move: an adjacent token and a
# neighboring tile. Returns no targets when no move helps the CPU hand.
func _plan_move_close(
	source_token: Token,
	ability: MoveCloseAbility
) -> Dictionary:
	var stacks: Dictionary = CpuMoveEvaluator.read_stacks(_board)
	var baseline: Dictionary = CpuMoveEvaluator.evaluate(stacks, _hand)
	var best_targets: Array[Node3D] = []
	var best_evaluation: Dictionary = baseline
	var source_tile: Node3D = source_token.current_tile

	if source_tile == null or source_tile.board == null:
		return {"targets": best_targets, "evaluation": best_evaluation}

	var board: Node3D = source_tile.board

	for candidate: Token in _adjacent_top_tokens(source_tile):
		if not ability.is_valid_target(source_token, candidate, []):
			continue

		var from_position: Vector2i = _tile_position(candidate.current_tile)

		for destination: Node3D in board.get_neighbors(candidate.current_tile):
			if not ability.is_valid_target(
				source_token, destination, [candidate]
			):
				continue

			var to_position: Vector2i = _tile_position(destination)
			var simulated: Dictionary = CpuMoveEvaluator.copy_stacks(stacks)
			CpuMoveEvaluator.move_top_token(
				simulated, from_position, to_position
			)
			var evaluation: Dictionary = CpuMoveEvaluator.evaluate(
				simulated, _hand
			)

			if CpuMoveEvaluator.is_better(evaluation, best_evaluation):
				best_evaluation = evaluation
				best_targets.clear()
				best_targets.append(candidate)
				best_targets.append(destination)

	return {"targets": best_targets, "evaluation": best_evaluation}


# Finds the best legal Swap pair: two other top tokens on different tiles.
# Returns no targets when no swap helps the CPU hand.
func _plan_swap(
	source_token: Token,
	ability: SwapAbility
) -> Dictionary:
	var stacks: Dictionary = CpuMoveEvaluator.read_stacks(_board)
	var baseline: Dictionary = CpuMoveEvaluator.evaluate(stacks, _hand)
	var best_targets: Array[Node3D] = []
	var best_evaluation: Dictionary = baseline

	if _board == null:
		return {"targets": best_targets, "evaluation": best_evaluation}

	var top_tokens: Array[Token] = _all_top_tokens()

	for i: int in range(top_tokens.size()):
		var first_token: Token = top_tokens[i]
		if not ability.is_valid_target(source_token, first_token, []):
			continue

		var first_position: Vector2i = _tile_position(first_token.current_tile)

		for j: int in range(i + 1, top_tokens.size()):
			var second_token: Token = top_tokens[j]
			if not ability.is_valid_target(
				source_token, second_token, [first_token]
			):
				continue

			var second_position: Vector2i = _tile_position(
				second_token.current_tile
			)
			var simulated: Dictionary = CpuMoveEvaluator.copy_stacks(stacks)
			CpuMoveEvaluator.swap_top_tokens(
				simulated, first_position, second_position
			)
			var evaluation: Dictionary = CpuMoveEvaluator.evaluate(
				simulated, _hand
			)

			if CpuMoveEvaluator.is_better(evaluation, best_evaluation):
				best_evaluation = evaluation
				best_targets.clear()
				best_targets.append(first_token)
				best_targets.append(second_token)

	return {"targets": best_targets, "evaluation": best_evaluation}


# Returns the top token on every tile that has a token.
func _all_top_tokens() -> Array[Token]:
	var top_tokens: Array[Token] = []

	if _board == null:
		return top_tokens

	var stacks: Dictionary = CpuMoveEvaluator.read_stacks(_board)

	for position: Vector2i in CpuMoveEvaluator.sorted_positions(stacks):
		var tile: Node3D = _board.tiles[position]
		var token: Token = tile.get_top_token()
		if token != null:
			top_tokens.append(token)

	return top_tokens


# Returns the top token of each tile next to the given tile. Only top tokens
# can be picked with the mouse, so the CPU only targets these tokens.
func _adjacent_top_tokens(tile: Node3D) -> Array[Token]:
	var top_tokens: Array[Token] = []

	if tile == null or tile.board == null:
		return top_tokens

	for neighbor: Node3D in tile.board.get_neighbors(tile):
		var token: Token = neighbor.get_top_token()
		if token != null:
			top_tokens.append(token)

	return top_tokens


# Gets the board coordinates of a tile.
func _tile_position(tile: Node3D) -> Vector2i:
	return Vector2i(tile.q, tile.r)


# Formats a tile as (q,r) for console logs.
func _tile_text(tile: Node3D) -> String:
	if tile == null:
		return "(no tile)"

	return "(%d,%d)" % [tile.q, tile.r]


# Formats a token with its colour and tile for console logs.
func _token_label(token: Token) -> String:
	if token == null:
		return "unknown token"

	return "%s token at %s" % [
		_color_name(token.token_color), _tile_text(token.current_tile)
	]


# Gets the readable name of a token colour for console logs.
func _color_name(color: int) -> String:
	return str(TokenColor.ColorType.find_key(color)).to_lower()
