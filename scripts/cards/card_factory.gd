class_name CardFactory
extends RefCounted

const CARD_SCENE: PackedScene = preload("res://scenes/cards/card.tscn")


# Create a visual card only when its data needs to be displayed
static func create_card(data: CardData) -> Card:
	var card: Card = CARD_SCENE.instantiate()
	card.setup(data)
	return card
