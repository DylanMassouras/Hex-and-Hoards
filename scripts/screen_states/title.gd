extends Control

@onready var play_button: Button = $VBoxContainer/PlayButton
@onready var instructions_button: Button = $VBoxContainer/InstructionsButton
@onready var settings_button: Button = $VBoxContainer/SettingsButton
@onready var quit_button: Button = $VBoxContainer/QuitButton


# Connect the title screen buttons
func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	instructions_button.pressed.connect(_on_instructions_pressed)
	settings_button.pressed.connect(Settings.open)
	quit_button.pressed.connect(_on_quit_pressed)


# Start a new match
func _on_play_pressed() -> void:
	GameState.change_state(GameState.State.PLAY)


## Show the rules before starting a match.
func _on_instructions_pressed() -> void:
	GameState.change_state(GameState.State.INSTRUCTIONS)


# Close the game
func _on_quit_pressed() -> void:
	get_tree().quit()
