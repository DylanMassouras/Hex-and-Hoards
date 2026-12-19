class_name Deck
extends RefCounted

# A shuffled pile of cards. Drawing takes the top card.
# The deck holds two copies of each pattern.

const COPIES: int = 2

var _cards: Array[CardData] = []


func _init() -> void:
	for i in range(COPIES):
		_cards.append_array(DeckContents.create_cards())

	_cards.shuffle()


# Returns the top card and takes it out of the deck, or returns null when the
# deck is empty. In a debug build each draw prints what is left, so a tested
# game can show the deck running out.
func draw() -> CardData:
	if _cards.is_empty():
		if OS.is_debug_build():
			print("Deck: no cards left")

		return null

	var card: CardData = _cards.pop_back()

	if OS.is_debug_build():
		print("Deck: drew %s, %d left" % [card.id, _cards.size()])

	return card


func size() -> int:
	return _cards.size()
