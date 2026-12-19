class_name PlayerData
extends RefCounted

const MAX_CARDS: int = 3

var hand: Array[CardData] = []
var discard_pile: Array[CardData] = []


# Check for room before removing a card from the shared deck
func draw_card(deck: Deck) -> CardData:
	if is_hand_full():
		return null

	var card: CardData = deck.draw()
	if card == null:
		return null

	hand.append(card)
	return card


func is_hand_full() -> bool:
	return hand.size() >= MAX_CARDS


# Discard only the specific copy held by this player
func discard_card(card: CardData) -> void:
	if hand.has(card):
		hand.erase(card)
		discard_pile.append(card)
