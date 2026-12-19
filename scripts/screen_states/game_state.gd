extends Node

# All states the game can be in
enum State {
	TITLE,
	PLAY,
	VICTORY,
	DEFEAT,
	INSTRUCTIONS
}

# The state the game is in
var current_state: State = State.TITLE

# The scene associated with each state
const SCENES: Dictionary = {
	State.TITLE: "res://scenes/title.tscn",
	State.PLAY: "res://scenes/play.tscn",
	State.VICTORY: "res://scenes/end.tscn",
	State.DEFEAT: "res://scenes/end.tscn",
	State.INSTRUCTIONS: "res://scenes/instructions.tscn"
}


# Changes the current state and loads its scene
func change_state(new_state: State) -> void:
	var scene_path: String = SCENES[new_state]

	var error: Error = get_tree().change_scene_to_file(scene_path)

	if error != OK:
		push_error("Failed to load scene: " + scene_path)
		return

	current_state = new_state
