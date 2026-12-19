class_name EnemyHand
extends Control

# Shows the CPU's hidden hand under its portrait as small card backs.

const CARD_SIZE: Vector2 = Vector2(42.0, 56.0)
const CARD_GAP: float = 6.0

@export var card_back_texture: Texture2D

var card_count: int = 0


func _ready() -> void:
	resized.connect(queue_redraw)
	queue_redraw()


# Shows this many card backs, from 0 up to the hand limit.
func set_card_count(count: int) -> void:
	var new_count: int = clampi(count, 0, PlayerData.MAX_CARDS)
	if new_count == card_count:
		return

	card_count = new_count
	queue_redraw()


## Center the visible card backs under the enemy portrait.
func _draw() -> void:
	if card_count <= 0:
		return

	var total_width: float = (
		card_count * CARD_SIZE.x + (card_count - 1) * CARD_GAP
	)
	var start_x: float = (size.x - total_width) * 0.5
	var top: float = (size.y - CARD_SIZE.y) * 0.5

	for i: int in range(card_count):
		var rect: Rect2 = Rect2(
			Vector2(start_x + i * (CARD_SIZE.x + CARD_GAP), top),
			CARD_SIZE
		)
		draw_texture_rect(card_back_texture, rect, false)
