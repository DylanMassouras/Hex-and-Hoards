extends Control

@onready var result_label: Label = $CenterContainer/VBoxContainer/ResultLabel
@onready var play_again_button: Button = $CenterContainer/VBoxContainer/PlayAgainButton
@onready var main_menu_button: Button = $CenterContainer/VBoxContainer/MainMenuButton


# Connect the buttons and display the result of the match
func _ready() -> void:
	play_again_button.pressed.connect(_on_play_again_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)

	display_result()


# Changes the screen depending on who won
func display_result() -> void:
	if GameState.current_state == GameState.State.VICTORY:
		result_label.text = "VICTORY"
		result_label.modulate = Color.GOLD
		play_again_button.text = "Play Again"

	elif GameState.current_state == GameState.State.DEFEAT:
		result_label.text = "DEFEAT"
		result_label.modulate = Color.INDIAN_RED
		play_again_button.text = "Retry"


# Start a fresh match
func _on_play_again_pressed() -> void:
	GameState.change_state(GameState.State.PLAY)


# Return to the title screen
func _on_main_menu_pressed() -> void:
	GameState.change_state(GameState.State.TITLE)
