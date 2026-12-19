class_name CardData
extends RefCounted

# One card holds one pattern: a shape of cells, each cell a colour.
# A cell is a dictionary: { "offset": Vector2i, "color": TokenColor.ColorType }

var id: String
var display_name: String
var damage: int
var cells: Array


func _init(
	card_id: String = "",
	card_name: String = "",
	card_damage: int = 0,
	pattern_cells: Array = []
) -> void:
	id = card_id
	display_name = card_name
	damage = card_damage
	cells = pattern_cells
