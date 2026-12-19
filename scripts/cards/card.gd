class_name Card
extends PanelContainer

# Fills a card scene from CardData: the name, the damage, and the pattern.

@onready var name_label: Label = %CardName
@onready var damage_label: Label = %Damage
@onready var pattern_view: PatternView = %Pattern

var position_tween: Tween

var card: CardData


func _ready() -> void:
	# the card can be filled before it enters the tree
	if card != null:
		_apply()

# Shows a card. Call this right after the scene is created.
func setup(data: CardData) -> void:
	card = data

	if is_node_ready():
		_apply()


func _apply() -> void:
	name_label.text = card.display_name
	damage_label.text = str(card.damage)
	pattern_view.show_pattern(card.cells)
