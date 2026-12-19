class_name TokenData
extends RefCounted

var type: TokenType.Type
var color: TokenColor.ColorType
var outer_color: TokenColor.ColorType


func _init(
	token_type: TokenType.Type,
	token_color: TokenColor.ColorType,
	token_outer_color = null) -> void:
	type = token_type
	color = token_color

	# the edge colour defaults to the face colour, the factory darkens it
	outer_color = token_outer_color if token_outer_color != null else token_color
