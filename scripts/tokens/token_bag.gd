class_name TokenBag
extends RefCounted

# Token data is its color and type
var tokens: Array[TokenData] = []


# Adds the provided token data to the bag
func add_tokens(new_tokens: Array[TokenData]) -> void:
	tokens.append_array(new_tokens)


# Randomizes the order of the tokens
func shuffle() -> void:
	tokens.shuffle()


# Removes one entry from the array and uses the factory to create its token
func draw_token() -> Token:
	if tokens.is_empty(): # if theres no tokens return null
		return null

	# returns the last token as token data
	var token_data: TokenData = tokens.pop_back()
	
	# creates the token from the factory
	var token: Token = TokenFactory.create_token(
		token_data.type,
		token_data.color,
		token_data.outer_color
	)

	return token


# Puts a token that was drawn but never placed back into the bag
func return_token(token: Token) -> void:
	tokens.append(TokenData.new(
		token.token_type,
		token.token_color,
		token.token_outer_color
	))


# Returns the number of tokens left
func get_remaining_count() -> int:
	return tokens.size()
