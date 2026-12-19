class_name TokenFactory
extends RefCounted

const TOKEN_SCENE: PackedScene = preload("res://scenes/board/token.tscn") # takes from the token scn

# how much darker the edge is than the face of the token
const EDGE_DARKENING: float = 0.35

const COLORS: Dictionary = { # dictionary of enum colors to real colors
	TokenColor.ColorType.YELLOW: Color.YELLOW,
	TokenColor.ColorType.RED: Color.RED,
	TokenColor.ColorType.BLUE: Color.BLUE,
	TokenColor.ColorType.GREEN: Color.GREEN,
	TokenColor.ColorType.PURPLE: Color.PURPLE
}

const TYPE_IMAGES: Dictionary = { # dictionary of enum types to tile images
	TokenType.Type.MOVE_CLOSE: preload("res://assets/visual/sprites/dragon-solid-full.svg"),
	TokenType.Type.EXTRA_TOKEN: preload("res://assets/visual/sprites/fish-solid-full.svg"),
	TokenType.Type.ACTIVATE_ADJACENT: preload("res://assets/visual/sprites/frog-solid-full.svg"),
	TokenType.Type.SWAP: preload("res://assets/visual/sprites/hippo-solid-full.svg"),
	TokenType.Type.MOVE_FAR: preload("res://assets/visual/sprites/otter-solid-full.svg")
}


## Creates a token with the provided type, inner colour, outer colour, and icon
static func create_token(
	type: TokenType.Type,
	color: TokenColor.ColorType,
	outer_color = null
) -> Token:
	var token: Token = TOKEN_SCENE.instantiate()

	# the edge colour falls back to the face colour
	var edge = outer_color if outer_color != null else color

	token.token_type = type
	token.token_color = color
	token.token_outer_color = edge
	token.inner_color = COLORS[color]
	
	# the move far ability might make a dictionary later
	if type == TokenType.Type.MOVE_FAR:
		token.ability = MoveFarAbility.new()
	elif type == TokenType.Type.SWAP:
		token.ability = SwapAbility.new()
	elif type == TokenType.Type.MOVE_CLOSE:
		token.ability = MoveCloseAbility.new()
	elif type == TokenType.Type.EXTRA_TOKEN:
		token.ability = ExtraTokenAbility.new()
	elif type == TokenType.Type.ACTIVATE_ADJACENT:
		token.ability = ActivateAdjacentAbility.new()

	# the edge is a darker shade, so it reads as the outline around the face
	token.outer_color = COLORS[edge].darkened(EDGE_DARKENING)
	var icon: Sprite3D = token.get_node("Image") 
	var icon_size: float = 0.9 # the size that fits in the token
	icon.texture = TYPE_IMAGES[type]
	icon.pixel_size = icon_size / icon.texture.get_width() #makes the pixels fit the 0.9 width

	return token
