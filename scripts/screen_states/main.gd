extends Node


# Start the game on the title screen
func _ready() -> void:
	await get_tree().process_frame
	GameState.change_state(GameState.State.TITLE)
