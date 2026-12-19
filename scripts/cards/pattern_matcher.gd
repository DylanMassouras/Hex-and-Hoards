class_name PatternMatcher
extends RefCounted

# Value used for a board tile that has no visible token.
const EMPTY_COLOR: int = -1


# Finds every different group of tiles that matches the card on the board.
# Each group is an Array of tile coordinates. Groups may overlap, but the same
# set of tiles is only listed once, even if several rotations or mirrors match.
static func find_matches(
	card: CardData,
	board: Node3D
) -> Array:
	if board == null:
		return []

	return find_matches_in_colors(card, get_board_colors(board))


# Finds every different matching group using a map of tile coordinate to visible
# token colour. The CPU uses this same matcher on a copied board.
static func find_matches_in_colors(
	card: CardData,
	tile_colors: Dictionary
) -> Array:
	var found: Array = []

	if card == null or card.cells.is_empty():
		return found

	var seen: Dictionary = {}

	# Try every tile as the starting point of the pattern
	for origin: Vector2i in tile_colors:

		# A hexagonal board has six possible rotations
		for rotation: int in range(6):

			for mirrored: bool in [false, true]:
				var positions: Array[Vector2i] = _match_in_colors(
					card, tile_colors, origin, rotation, mirrored
				)

				if positions.is_empty():
					continue

				# The same tiles can match from a different origin, rotation or
				# mirror. Keep only the first time this group is found.
				var key: String = _group_key(positions)
				if seen.has(key):
					continue

				seen[key] = true
				found.append(positions)

	return found


# Reads the visible top token of every tile. Empty tiles use EMPTY_COLOR.
static func get_board_colors(board: Node3D) -> Dictionary:
	var colors: Dictionary = {}

	if board == null:
		return colors

	for position: Vector2i in board.tiles:
		var tile: Node3D = board.tiles[position]
		var token: Token = tile.get_top_token()
		colors[position] = token.token_color if token != null else EMPTY_COLOR

	return colors


# Counts how many different groups of tiles match the card
static func count_matches(
	card: CardData,
	board: Node3D
) -> int:
	return find_matches(card, board).size()


# Gets the total damage for the card: full damage for each different match
static func get_match_damage(
	card: CardData,
	board: Node3D
) -> int:
	if card == null:
		return 0

	return card.damage * count_matches(card, board)


# Checks whether a card matches anywhere on the board
static func matches(
	card: CardData,
	board: Node3D
) -> bool:
	return count_matches(card, board) > 0


# Finds the most cells of a card that already match on the board in any one
# orientation. The CPU uses this to count how many tokens a card still needs.
static func best_matched_cells(
	card: CardData,
	tile_colors: Dictionary
) -> int:
	if card == null or card.cells.is_empty():
		return 0

	var best: int = 0

	for origin: Vector2i in tile_colors:
		for rotation: int in range(6):
			for mirrored: bool in [false, true]:
				var matched: int = _count_matched_in_orientation(
					card, tile_colors, origin, rotation, mirrored
				)
				if matched > best:
					best = matched

	return best


# Returns the tile positions for one position and orientation of the pattern.
# An empty array means this orientation does not match.
static func _match_in_colors(
	card: CardData,
	tile_colors: Dictionary,
	origin: Vector2i,
	rotation: int, # 0, 60, 120, 180, 240, 300
	mirrored: bool
) -> Array[Vector2i]:
	var positions: Array[Vector2i] = []

	if card.cells.is_empty():
		return positions

	# Loop through each required token in the pattern
	for cell: Dictionary in card.cells:

		# Get the relative position and required colour from the card
		var offset: Vector2i = cell["offset"] # in card data (0,0) first (1,0) second so on
		var required_color: TokenColor.ColorType = cell["color"]

		# Get the required board position for this cell
		var required_position: Vector2i = _required_position(
			origin, offset, rotation, mirrored
		)

		# Prevent checking positions outside the board
		if not tile_colors.has(required_position):
			return []

		# Only the top token of a stack counts towards a pattern
		var actual_color: int = tile_colors[required_position]

		# Empty tiles cannot complete a pattern
		if actual_color == EMPTY_COLOR:
			return []

		# Check whether the visible token has the required colour
		if actual_color != required_color:
			return []

		positions.append(required_position)

	# Every required position and colour matched
	return positions


# Counts the matching cells for one orientation, or returns -1 when the
# orientation does not fit fully on the board.
static func _count_matched_in_orientation(
	card: CardData,
	tile_colors: Dictionary,
	origin: Vector2i,
	rotation: int,
	mirrored: bool
) -> int:
	var matched: int = 0

	for cell: Dictionary in card.cells:
		var offset: Vector2i = cell["offset"]
		var required_color: TokenColor.ColorType = cell["color"]
		var required_position: Vector2i = _required_position(
			origin, offset, rotation, mirrored
		)

		if not tile_colors.has(required_position):
			return -1

		if tile_colors[required_position] == required_color:
			matched += 1

	return matched


# Flips then rotates a card cell offset into board space, then moves it to the
# origin tile.
static func _required_position(
	origin: Vector2i,
	start_offset: Vector2i,
	rotation: int,
	mirrored: bool
) -> Vector2i:
	var offset: Vector2i = start_offset

	# Flip the offset if we are checking the mirrored pattern
	if mirrored:
		offset = _mirror(offset)

	# Rotate the offset to the current orientation
	offset = _rotate(offset, rotation) # 0, 60, 120, 180, 240, 300 = 1-6

	return origin + offset


# Builds a stable key for a set of tiles, so card cell order does not matter
static func _group_key(positions: Array[Vector2i]) -> String:
	var sorted: Array[Vector2i] = []
	sorted.append_array(positions)
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x == b.x:
			return a.y < b.y
		return a.x < b.x
	)

	var parts: PackedStringArray = PackedStringArray()
	for position: Vector2i in sorted:
		parts.append("%d,%d" % [position.x, position.y])

	return "|".join(parts)


# Rotates a coordinate by 60 degrees per rotation 0 = 0, 60 = 1
static func _rotate(
	offset: Vector2i,
	rotations: int
) -> Vector2i:

	# Repeat the rotation for the requested number of turns
	for i: int in range(rotations):

		# Get the coordinates
		var q: int = offset.x
		var r: int = offset.y

		# Apply the 60 degree hexagonal rotation formula
		var rotated_q: int = -r
		var rotated_r: int = q + r

		# Update the offset for the next rotation
		offset = Vector2i(rotated_q, rotated_r)

	return offset


# Reflects a coordinate horizontally
static func _mirror(offset: Vector2i) -> Vector2i:

	# Get the original coordinates
	var q: int = offset.x
	var r: int = offset.y

	# Apply the hexagonal reflection formula
	var mirrored_q: int = q + r
	var mirrored_r: int = -r

	return Vector2i(mirrored_q, mirrored_r)
