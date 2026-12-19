class_name CpuMoveEvaluator
extends RefCounted

# Evaluates board positions for the CPU using only its own hand and the public
# board. A copied board maps each tile coordinate to a stack of token colours,
# listed from bottom to top.


# Reads the visible token stacks of a board into a plain dictionary. A teensy bit costly at 2(n) but whatever.
static func read_stacks(board: Node3D) -> Dictionary:
	var stacks: Dictionary = {}

	if board == null:
		return stacks

	for position: Vector2i in board.tiles:
		var tile: Node3D = board.tiles[position]
		var colors: Array = []

		for token: Token in tile.tokens:
			colors.append(token.token_color)

		stacks[position] = colors

	return stacks


# Makes a deep copy so a move can be tested without changing the real board.
static func copy_stacks(stacks: Dictionary) -> Dictionary:
	return stacks.duplicate(true)


# Returns the tile coordinates in a fixed order for stable CPU choices. AI was definitely used for this function.
static func sorted_positions(stacks: Dictionary) -> Array[Vector2i]:
	var positions: Array[Vector2i] = []

	for position: Vector2i in stacks:
		positions.append(position)

	positions.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x == b.x:
			return a.y < b.y
		return a.x < b.x
	)

	return positions


# Adds a token colour on top of one stack in a copied board.
static func push_token(
	stacks: Dictionary,
	position: Vector2i,
	color: int
) -> void:
	if not stacks.has(position):
		return

	var stack: Array = stacks[position]
	stack.append(color)


# Moves the top token of one stack onto another stack in a copied board.
static func move_top_token(
	stacks: Dictionary,
	from_position: Vector2i,
	to_position: Vector2i
) -> void:
	if from_position == to_position:
		return
	if not stacks.has(from_position) or not stacks.has(to_position):
		return

	var from_stack: Array = stacks[from_position]
	if from_stack.is_empty():
		return

	var token_color: int = from_stack.pop_back()
	var to_stack: Array = stacks[to_position]
	to_stack.append(token_color)


# Swaps the top token colours of two stacks in a copied board.
static func swap_top_tokens(
	stacks: Dictionary,
	first_position: Vector2i,
	second_position: Vector2i
) -> void:
	if first_position == second_position:
		return
	if not stacks.has(first_position) or not stacks.has(second_position):
		return

	var first_stack: Array = stacks[first_position]
	var second_stack: Array = stacks[second_position]
	if first_stack.is_empty() or second_stack.is_empty():
		return

	var first_color: int = first_stack.pop_back()
	var second_color: int = second_stack.pop_back()
	first_stack.append(second_color)
	second_stack.append(first_color)


# Builds the colour grid that PatternMatcher reads from a copied board.
static func top_colors(stacks: Dictionary) -> Dictionary:
	var colors: Dictionary = {}

	for position: Vector2i in stacks:
		var stack: Array = stacks[position]
		if stack.is_empty():
			colors[position] = PatternMatcher.EMPTY_COLOR
		else:
			colors[position] = stack.back()

	return colors


# Scores a copied board for the CPU hand. Higher score damage means the CPU
# scores a card now. When damage is equal, fewer missing cells is better. 
# Later when adding multipliers for combos, lets look back into this one!
static func evaluate(
	stacks: Dictionary,
	hand: Array[CardData]
) -> Dictionary:
	var colors: Dictionary = top_colors(stacks)
	var total_damage: int = 0
	var total_missing: int = 0
	var cards_ready: int = 0

	for card: CardData in hand:
		var match_count: int = PatternMatcher.find_matches_in_colors(
			card, colors
		).size()

		if match_count > 0:
			total_damage += card.damage * match_count
			cards_ready += 1

		var matched_cells: int = PatternMatcher.best_matched_cells(
			card, colors
		)
		total_missing += card.cells.size() - matched_cells

	return {
		"score_damage": total_damage,
		"missing_cells": total_missing,
		"cards_ready": cards_ready
	}


# Says whether one evaluated board is better for the CPU than another.
static func is_better(candidate: Dictionary, current: Dictionary) -> bool:
	# An immediate score is always the first goal.
	if candidate["score_damage"] != current["score_damage"]:
		return candidate["score_damage"] > current["score_damage"]

	# Otherwise pick the board that leaves fewer missing card cells.
	if candidate["missing_cells"] != current["missing_cells"]:
		return candidate["missing_cells"] < current["missing_cells"]

	if candidate["cards_ready"] != current["cards_ready"]:
		return candidate["cards_ready"] > current["cards_ready"]

	return false


# Chooses the legal tile where placing this token colour gives the CPU hand the
# best position. Returns null when every tile is full.
static func choose_placement(
	board: Node3D,
	hand: Array[CardData],
	token_color: int
) -> Node3D:
	if board == null:
		return null

	var stacks: Dictionary = read_stacks(board)
	var best_tile: Node3D = null
	var best_evaluation: Dictionary = {}

	for position: Vector2i in sorted_positions(stacks):
		var tile: Node3D = board.tiles[position]

		if tile.tokens.size() >= tile.MAX_TOKENS:
			continue

		var simulated: Dictionary = copy_stacks(stacks)
		push_token(simulated, position, token_color)
		var evaluation: Dictionary = evaluate(simulated, hand)

		if best_tile == null or is_better(evaluation, best_evaluation):
			best_tile = tile
			best_evaluation = evaluation

	return best_tile
