extends StaticBody3D

# ==========================
# Constants and Variables
# ==========================

signal clicked(tile: Node3D)

# the max amount of tokens allowed to be placed on a tile.
const MAX_TOKENS: int = 3

# an array of Node3Ds (Tokens) that represents the amount of tokens stacked on a tile.
var tokens: Array[Node3D] = []

# token spacing variables, exported to be able to change in inspector.
@export var token_base_height: float = 0.3
@export var stack_spacing: float = 0.25

# axial coordinates set in the inspector (manually for now)
@export var q: int = 0
@export var r: int = 0

# Reference to the board
var board: Node3D

# ==========================
# Flashing
# ==========================

# how much brighter than its own colour the tile flashes.
@export var flash_brightness: float = 0.5

# how much of that extra brightness the tile keeps on the dimmer half of the
# flash, 1.0 meaning both ends of the flash are the same colour.
@export var flash_dim: float = 0.5

# the seconds it takes the tile to fade to the dimmer colour, and again back to
# the brighter one.
@export var flash_speed: float = 0.4

# true while the tile is flashing to show it can be selected.
var flashing: bool = false

# the looping tween that fades the tile between its two flash colours.
var flash_tween: Tween

# the colour a tile turns to show that it is part of a card match.
const MATCH_FLASH_COLOR: Color = Color.WHITE

# the short tween that flashes the tile for a card match.
var match_flash_tween: Tween

# this tile's own materials, so it can flash without changing the other tiles.
var flash_materials: Array[StandardMaterial3D] = []

# the colour each of those materials started with.
var original_colors: Array[Color] = []

@onready var outline_mesh: MeshInstance3D = $TileOutline
@onready var inside_mesh: MeshInstance3D = $TileInside
@onready var place_sound: AudioStreamPlayer3D = $PlaceSound

# =====================
# Methods
# =====================

func _input_event(_camera, event, _event_position, _normal, _shape_idx):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			clicked.emit(self)

func _ready() -> void:
	# Add tile to the hex_tiles group.
	add_to_group("hex_tiles")

	# Give this tile its own materials so it can flash on its own.
	_setup_flash_materials()


# returns a boolean to check whether this tile can accept a token
func can_add_token(token: Node3D) -> bool:
	return tokens.has(token) or tokens.size() < MAX_TOKENS


# adds a token to this tile, returning a bool based on if it was successful or not.
func add_token(token: Node3D) -> bool:
	if not can_add_token(token):
		return false

	if not tokens.has(token):
		tokens.append(token)
		# a token landing on this tile makes a short drop sound
		place_sound.play()

	update_token_positions()
	return true
	
# Returns the top token on the stack
func get_top_token() -> Token:
	if tokens.is_empty():
		return null

	return tokens.back()


# removes a token from this tile
func remove_token(token: Node3D):
	tokens.erase(token)
	update_token_positions()


# flashes the tile to show it can be selected, or stops the flash and returns the
# tile to its normal colours.
func set_flashing(value: bool) -> void:
	if flashing == value:
		return

	flashing = value
	_stop_flash_tween()

	if flashing:
		_start_flash_tween()
	else:
		_restore_colors()


# fades the tile between its bright and dim colour forever while it flashes.
func _start_flash_tween() -> void:
	# start on the brighter colour instead of waiting for the first fade in.
	_apply_flash(1.0)

	flash_tween = create_tween()
	flash_tween.set_loops()

	flash_tween.tween_method(
		_apply_flash, 1.0, 0.0, flash_speed
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	flash_tween.tween_method(
		_apply_flash, 0.0, 1.0, flash_speed
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_flash_tween() -> void:
	if flash_tween and flash_tween.is_running():
		flash_tween.kill()

	flash_tween = null


# blends each material between its dim and bright flash colour, weight 1 being
# the brighter colour the tile flashes up to.
func _apply_flash(weight: float) -> void:
	for i in range(flash_materials.size()):
		var original: Color = original_colors[i]
		var bright: Color = original.lightened(flash_brightness)
		var dim: Color = original.lightened(flash_brightness * flash_dim)

		flash_materials[i].albedo_color = dim.lerp(bright, weight)


# puts every material back to the colour the tile started with.
func _restore_colors() -> void:
	for i in range(flash_materials.size()):
		flash_materials[i].albedo_color = original_colors[i]


# Flashes the tile white to show that it is part of a card match, then fades it
# back to its normal colours. A new flash restarts the effect.
func flash_match(up_time: float, down_time: float) -> void:
	_stop_match_flash()
	_stop_flash_tween()

	match_flash_tween = create_tween()
	match_flash_tween.tween_method(
		_apply_match_flash, 0.0, 1.0, up_time
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	match_flash_tween.tween_method(
		_apply_match_flash, 1.0, 0.0, down_time
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	match_flash_tween.tween_callback(_on_match_flash_finished)


func _stop_match_flash() -> void:
	if match_flash_tween and match_flash_tween.is_running():
		match_flash_tween.kill()

	match_flash_tween = null


# blends each material between its normal colour and white, weight 1 being
# fully white.
func _apply_match_flash(weight: float) -> void:
	for i in range(flash_materials.size()):
		flash_materials[i].albedo_color = original_colors[i].lerp(
			MATCH_FLASH_COLOR, weight
		)


# the match flash is done, so the normal colours are back. If the tile was
# flashing for an ability, the looping flash starts again.
func _on_match_flash_finished() -> void:
	match_flash_tween = null

	if flashing:
		_start_flash_tween()


# duplicates the tile's materials so this tile can flash on its own.
func _setup_flash_materials() -> void:
	flash_materials.clear()
	original_colors.clear()

	for mesh: MeshInstance3D in [outline_mesh, inside_mesh]:
		var material: Material = mesh.get_active_material(0)

		if material == null:
			continue

		var flash_material: StandardMaterial3D = material.duplicate()

		mesh.material_override = flash_material
		flash_materials.append(flash_material)
		original_colors.append(flash_material.albedo_color)


# Position all tokens in the stack
func update_token_positions():
	# loops through token stack.
	for i in range(tokens.size()):
		var token = tokens[i]

		token.smooth_move(
			global_position + Vector3.UP * (
				token_base_height +
				i * stack_spacing +
				token.token_height / 2.0
			)
		)

		token.input_ray_pickable = (i == tokens.size() - 1)
