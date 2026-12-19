class_name Hand
extends Control

# Displays and animates the player's cards.

# One card before scaling. X is its width and Y is its height in pixels
const CARD_SIZE: Vector2 = Vector2(220.0, 300.0)
# The whole row grows from 50% to 90% of its original size over 0.15 seconds
const NORMAL_SCALE: float = 0.5
const HOVER_SCALE: float = 0.9
const HOVER_TIME: float = 0.15
# Enter the smaller rectangle to open the hand. Leave the larger one to close it
const NORMAL_HOVER_SIZE: Vector2 = Vector2(340.0, 170.0)
const EXPANDED_HOVER_SIZE: Vector2 = Vector2(680.0, 320.0)

# space between cards, and the space kept at the sides and under the row
const GAP: float = 3.0
const SIDE_MARGIN: float = 24.0
const BOTTOM_MARGIN: float = 10.0

# seconds a drawn card takes to reach its place, and the shorter time the cards
# already in the hand take to make room for it
const DEAL_TIME: float = 0.4
const SHIFT_TIME: float = 0.2
# seconds between each queued card starting to slide into the hand
const DEAL_INTERVAL: float = 0.2

var cards: Array[Card] = []
var pending_cards: Array[CardData] = []
var dealing: bool = false
var row: Control = Control.new()
var expanded: bool = false
var hover_tween: Tween


func _ready() -> void:
	# The row's origin is the bottom centre Only the row scales
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.scale = Vector2.ONE * NORMAL_SCALE
	resized.connect(_relayout)
	_relayout()


func _process(_delta: float) -> void:
	# Use fixed dimensions so the moving cards cannot change the hover boundary
	var hover_size: Vector2 = NORMAL_HOVER_SIZE
	if expanded:
		hover_size = EXPANDED_HOVER_SIZE

	# Find the hover rectangle's top-left corner inside the Hand control
	# size is the entire Hand control. hover_size is the active rectangle
	var corner: Vector2 = Vector2(
		# X: split the unused width equally between the left and right sides
		(size.x - hover_size.x) / 2.0,
		# Y: start at the bottom of Hand and go up by the rectangle's height
		# For a 340 px tall Hand, the small area starts at 340 - 170 = 170
		size.y - hover_size.y
	)
	# Both the rectangle and mouse position use Hand's top-left corner as (0, 0)
	var area: Rect2 = Rect2(corner, hover_size)
	_set_expanded(not cards.is_empty() and area.has_point(get_local_mouse_position()))


func _set_expanded(inside: bool) -> void:
	# We check every frame, but only animate when the pointer enters or leaves
	if inside == expanded:
		return

	expanded = inside
	# If the mouse changes direction mid-animation, continue from the current scale
	if hover_tween:
		hover_tween.kill()

	var target_scale: float = NORMAL_SCALE
	if expanded:
		target_scale = HOVER_SCALE

	hover_tween = create_tween()
	hover_tween.set_trans(Tween.TRANS_CUBIC)
	hover_tween.set_ease(Tween.EASE_OUT)
	hover_tween.tween_property(row, "scale", Vector2.ONE * target_scale, HOVER_TIME)


# Queues a card drawn by the player so each card slides in one at a time.
func add_card(data: CardData) -> void:
	pending_cards.append(data)

	if not dealing:
		_deal_next_card()


# Slides the next queued card into the hand, then waits before the next one.
func _deal_next_card() -> void:
	if pending_cards.is_empty():
		dealing = false
		return

	dealing = true
	var data: CardData = pending_cards.pop_front()
	_add_card_now(data)

	await get_tree().create_timer(DEAL_INTERVAL).timeout
	if not is_inside_tree():
		return

	_deal_next_card()


# Creates one card and slides it into the visible hand.
func _add_card_now(data: CardData) -> void:
	var card: Card = CardFactory.create_card(data)
	row.add_child(card)
	card.size = CARD_SIZE
	cards.append(card)

	var step: float = _step()
	var target: Vector2 = _slot(cards.size() - 1, step)

	# Keep the target X and move down by Hand's height plus the bottom margin
	# Positive Y moves down, so the new card starts below its final slot
	card.position = target + Vector2(0.0, size.y + BOTTOM_MARGIN)

	# the cards already in the hand slide aside to make room
	for i in cards.size() - 1:
		_move_card(cards[i], _slot(i, step), SHIFT_TIME)

	_move_card(card, target, DEAL_TIME)


# Removes one card from the visible hand after it is scored.
func remove_card(data: CardData) -> void:
	# A scored card may still be waiting to be dealt.
	var pending_index: int = pending_cards.find(data)
	if pending_index != -1:
		pending_cards.remove_at(pending_index)
		return

	for i: int in range(cards.size()):
		if cards[i].card != data:
			continue

		var card: Card = cards[i]
		cards.remove_at(i)
		if card.position_tween:
			card.position_tween.kill()
		card.queue_free()
		_relayout()
		return

# Stops any previous movement before moving a card
func _move_card(card: Card, target: Vector2, duration: float) -> void:
	if card.position_tween:
		card.position_tween.kill()

	card.position_tween = create_tween()
	card.position_tween.set_trans(Tween.TRANS_CUBIC)
	card.position_tween.set_ease(Tween.EASE_OUT)
	card.position_tween.tween_property(card, "position", target, duration)

# Puts every card in its place at once, for when the hand changes size
func _relayout() -> void:
	# X: half of Hand's width puts the row's origin in the middle
	# Y: subtract the margin from Hand's height to lift the row above the bottom
	row.position = Vector2(size.x / 2.0, size.y - BOTTOM_MARGIN)
	var step: float = _step()

	for i in cards.size():
		# Stop any slide towards the old slot before setting the new position
		if cards[i].position_tween:
			cards[i].position_tween.kill()
		cards[i].position = _slot(i, step)


# Each slot is a card's top-left corner relative to the row's bottom centre
func _slot(index: int, step: float) -> Vector2:
	# Three cards span one card width plus two steps between their left edges
	var hand_width: float = CARD_SIZE.x + (cards.size() - 1) * step
	# X: start half a row width left of centre, then move right one step per card
	# Y: move up one card height so the card's bottom sits on the row's origin
	return Vector2(index * step - hand_width / 2.0, -CARD_SIZE.y)


# The distance from one card's left edge to the next. A row that does not fit
# the hand overlaps its cards instead of leaving the hand
func _step() -> float:
	var count: int = cards.size()
	var width: float = CARD_SIZE.x
	# Reserve a margin on both sides and allow at least one card width
	var room: float = maxf(width, size.x - SIDE_MARGIN * 2.0)

	# the row with a full gap between every card
	if count < 2 or count * width + (count - 1) * GAP <= room:
		return width + GAP

	# Reserve the last card's width and divide the remaining space between steps
	return (room - width) / (count - 1)
