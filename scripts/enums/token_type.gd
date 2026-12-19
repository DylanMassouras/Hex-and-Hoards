class_name TokenType
extends RefCounted

# The type/ability of the token
enum Type {
	MOVE_CLOSE, # move 2 adjacent 1 space
	EXTRA_TOKEN, # Draw 1 activate
	ACTIVATE_ADJACENT, # activate the ability of an adjacent token
	SWAP, # swap 2 other tokens
	MOVE_FAR # choose an adjacent tile to any space
}
