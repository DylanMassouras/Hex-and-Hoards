class_name ScoringSystem
extends RefCounted


# Scores every card in the hand that matches the board. Matched cards are
# discarded. The result holds the scored cards, the tile groups each card
# matched (one list of matches per scored card), and the total damage.
static func score_hand(hand_owner: PlayerData, board: Node3D) -> Dictionary:
	var scored_cards: Array[CardData] = []
	var scored_matches: Array = []
	var total_damage: int = 0

	if hand_owner == null or board == null:
		return {
			"cards": scored_cards,
			"matches": scored_matches,
			"damage": total_damage
		}

	for card: CardData in hand_owner.hand.duplicate():
		var matches: Array = PatternMatcher.find_matches(card, board)
		if matches.is_empty():
			continue

		total_damage += card.damage * matches.size()
		scored_cards.append(card)
		scored_matches.append(matches)
		hand_owner.discard_card(card)

	return {
		"cards": scored_cards,
		"matches": scored_matches,
		"damage": total_damage
	}
