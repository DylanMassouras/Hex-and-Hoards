class_name TokenBagContents
extends RefCounted


static func create_tokens() -> Array[TokenData]:
	var tokens: Array[TokenData] = []

	for i in range(8):
		tokens.append(TokenData.new(
			TokenType.Type.MOVE_CLOSE,
			TokenColor.ColorType.RED
		))

		tokens.append(TokenData.new(
			TokenType.Type.EXTRA_TOKEN,
			TokenColor.ColorType.GREEN
		))

		tokens.append(TokenData.new(
			TokenType.Type.ACTIVATE_ADJACENT,
			TokenColor.ColorType.PURPLE
		))

		tokens.append(TokenData.new(
			TokenType.Type.SWAP,
			TokenColor.ColorType.BLUE
		))

		tokens.append(TokenData.new(
			TokenType.Type.MOVE_FAR,
			TokenColor.ColorType.YELLOW
		))

	return tokens
