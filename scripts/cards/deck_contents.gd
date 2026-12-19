class_name DeckContents
extends RefCounted

# The second cell is the middle of the line or the bend of the L.
const LINE: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
const TRIANGLE: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]
const L_SHAPE: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]


static func create_cards() -> Array[CardData]:
	var cards: Array[CardData] = []

	# Keep the original three-colour line.
	cards.append(_build("line_of_three", "Line of Three", 3, LINE, [
		TokenColor.ColorType.YELLOW, TokenColor.ColorType.RED, TokenColor.ColorType.BLUE
	]))

	for color: int in TokenColor.ColorType.values():
		var color_name: String = TokenColor.ColorType.find_key(color).to_lower()
		var solid: Array[int] = [color, color, color]
		cards.append(_build("line_" + color_name, "Line of Three", 3, LINE, solid))

		# Preserve the original red triangle's ID.
		var triangle_id: String = "triangle_" + color_name
		if color == TokenColor.ColorType.RED:
			triangle_id = "triangle"
		cards.append(_build(triangle_id, "Triangle", 5, TRIANGLE, solid))

		for other: int in TokenColor.ColorType.values():
			if color == other:
				continue

			var other_name: String = TokenColor.ColorType.find_key(other).to_lower()
			var pair: String = color_name + "_" + other_name
			# Flipping or rotating swaps the ends, so only one end is needed.
			var end: Array[int] = [other, color, color]
			cards.append(_build("line_" + pair + "_end", "Line of Three", 3, LINE, end))

			# Preserve the original green-purple-purple L's ID.
			var l_id: String = "l_shape_" + pair + "_end"
			if color == TokenColor.ColorType.PURPLE and other == TokenColor.ColorType.GREEN:
				l_id = "l_shape"
			cards.append(_build(l_id, "L Shape", 4, L_SHAPE, end))

	return cards


# Pair each offset with its colour to give every card its own cells.
static func _build(
	id: String, display_name: String, damage: int,
	offsets: Array[Vector2i], colors: Array[int]
) -> CardData:
	var cells: Array = []
	for i: int in range(offsets.size()):
		cells.append({"offset": offsets[i], "color": colors[i]})

	return CardData.new(id, display_name, damage, cells)


static func get_card(card_id: String) -> CardData:
	for card: CardData in create_cards():
		if card.id == card_id:
			return card

	push_warning("Unknown card id: " + card_id)
	return CardData.new()
