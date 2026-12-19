extends Control

@onready var back_button: Button = $MarginContainer/VBoxContainer/BackButton
@onready var example: CenterContainer = $MarginContainer/VBoxContainer/HBoxContainer/VBoxContainer/Example


## Connect navigation and show a matching pattern.
func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	display_example_card()


## Use the card definition without drawing from the shared deck.
func display_example_card() -> void:
	for data: CardData in DeckContents.create_cards():
		if data.id == "line_of_three":
			var card: Card = CardFactory.create_card(data)
			example.add_child(card)
			return


## Return to the main menu.
func _on_back_pressed() -> void:
	GameState.change_state(GameState.State.TITLE)
