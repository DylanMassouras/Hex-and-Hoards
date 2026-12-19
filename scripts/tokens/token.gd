class_name Token
extends Area3D

## Emitted when a token taken out of the bag is dropped where it cannot be placed,
## so the bag can take it back instead of the token being lost.
signal bag_return_requested(token: Token)
signal first_placed(token: Token)
signal clicked(token: Token, camera: Camera3D)
## Emitted when a held token is dropped where it cannot be placed, so the play
## state can play the error sound from a node that outlives this token.
signal placement_failed(token: Token)

# Tile collision settings
@export var tile_collision_mask: int = 1

# Token colours
@export var outer_color: Color
@export var inner_color: Color

var ability: TokenAbility = null
var has_been_placed: bool = false

@export var token_type: TokenType.Type
@export var token_color: TokenColor.ColorType
@export var token_outer_color: TokenColor.ColorType

@onready var inner_mesh = $InnerMesh
@onready var outer_mesh = $OuterMesh

var inner_material: StandardMaterial3D
var outer_material: StandardMaterial3D

# Hovering and collision
@export var token_clearance: float = 0.05
@export var ground_collision_mask: int = 3

# Movement
@export var move_speed: float = 0.08

var move_tween: Tween
var token_height: float

# Camera
var camera_pivot: Node3D

# Dragging
var dragging: bool = false
var original_position: Vector3
var drag_camera: Camera3D

# When this callable is set, a drop is handed to it instead of the token placing
# itself, so an ability can decide where the token is allowed to go.
var drop_handler: Callable

# How high above the board a freshly drawn token floats while it is carried.
@export var drag_height: float = 0.5

# True while a token drawn from the bag is being carried and has not touched the
# board yet. Only those tokens may ride along with the cursor.
var free_drag: bool = false

# Tile references
var current_tile: Node3D = null
var hovered_tile: Node3D = null
var last_hovered_tile: Node3D = null
var source_tile: Node3D = null

# Match glow: how bright the token shines and how much it grows while it
# shows that it is part of a card match.
@export var match_glow_energy: float = 1.6
@export var match_glow_scale: float = 1.12

var match_glow_tween: Tween
var default_scale: Vector3

# Hover sway
@export var sway_angle: float = 4.0
@export var sway_speed: float = 3.0

var sway_time: float = 0.0
var hovering: bool = false
var original_rotation: Vector3


func _ready():
	# Allow the token to be selected with the mouse.
	input_ray_pickable = true

	# Calculate the height of the token.
	token_height = $OuterMesh.get_aabb().size.y * $OuterMesh.global_basis.y.length()

	# Find the camera pivot.
	camera_pivot = get_tree().get_first_node_in_group("camera_pivot")

	# Store the token's starting rotation.
	original_rotation = rotation

	# Create unique materials for this token.
	inner_material = inner_mesh.get_active_material(0).duplicate()
	outer_material = outer_mesh.get_active_material(0).duplicate()

	inner_mesh.material_override = inner_material
	outer_mesh.material_override = outer_material

	# Apply the token colours.
	inner_material.albedo_color = inner_color
	outer_material.albedo_color = outer_color

	# Get the token ready to glow when it is part of a card match. The glow
	# starts off so the token looks normal until then.
	for material: StandardMaterial3D in [inner_material, outer_material]:
		material.emission_enabled = true
		material.emission = Color.WHITE
		material.emission_energy_multiplier = 0.0

	default_scale = scale


func _input_event(camera, event, _event_position, _normal, _shape_idx):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			clicked.emit(self, camera)


# Makes the token glow and swell for a moment to show that it is part of a card
# match, then fades it back to normal. A new glow restarts the effect.
func flash_match(up_time: float, down_time: float) -> void:
	_stop_match_glow()

	match_glow_tween = create_tween()
	match_glow_tween.tween_method(
		_apply_match_glow, 0.0, 1.0, up_time
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	match_glow_tween.tween_method(
		_apply_match_glow, 1.0, 0.0, down_time
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	match_glow_tween.tween_callback(_on_match_glow_finished)


func _stop_match_glow() -> void:
	if match_glow_tween and match_glow_tween.is_running():
		match_glow_tween.kill()

	match_glow_tween = null


# sets the glow and the size for one point of the pulse. Weight 1 is the full
# glow and size, weight 0 is the normal look.
func _apply_match_glow(weight: float) -> void:
	inner_material.emission_energy_multiplier = match_glow_energy * weight
	outer_material.emission_energy_multiplier = match_glow_energy * weight
	scale = default_scale * lerpf(1.0, match_glow_scale, weight)


# puts the glow out and the token back to its normal size.
func _on_match_glow_finished() -> void:
	match_glow_tween = null
	_apply_match_glow(0.0)


# Picks a token that is already on the board up so it can be moved to another
# tile. It never leaves the grid while it is carried.
func start_drag(view_camera: Camera3D) -> void:
	dragging = true
	drag_camera = view_camera

	# Store the token's original position.
	original_position = global_position

	# Remember which tile the token came from.
	source_tile = current_tile

	# Remove the token from its previous tile.
	if current_tile:
		current_tile.remove_token(self)
		current_tile = null

	# A token that has not touched the board yet has no tile to go back to, so it
	# starts under the cursor and follows it until it reaches a tile.
	if free_drag:
		global_position = _mouse_on_drag_plane()

	hovered_tile = null
	last_hovered_tile = null

	# Prevent the token from being selected again while dragging.
	input_ray_pickable = false


# Picks a freshly drawn token up out of the bag. Unlike a token from the board it
# may ride along with the cursor, and it goes back to the bag if it is not placed.
func start_bag_drag(view_camera: Camera3D) -> void:
	free_drag = true
	start_drag(view_camera)


func _input(event):
	if not dragging:
		return

	# Move the token while the mouse is held.
	if event is InputEventMouseMotion:
		move_token()

	# Drop the token when the mouse is released.
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			drop_token()


func _process(delta):
	if not dragging or not hovering:
		return

	# Calculate side-to-side sway.
	sway_time += delta * sway_speed
	var sway = sin(sway_time) * deg_to_rad(sway_angle)

	# Apply the sway to the token.
	rotation.z = original_rotation.z + sway


func move_token():
	# Check which tile the mouse is currently over.
	update_hovered_tile()


func update_hovered_tile():
	var new_tile: Node3D = _tile_under_mouse()

	# Nothing free under the mouse. A token that already touched the board stays
	# where it is and only jumps to a new tile; one still in hand keeps following
	# the cursor, floating clear of any stack it passes over.
	if new_tile == null:
		hovered_tile = null
		hovering = false

		if free_drag:
			_stop_move_tween()
			global_position = _mouse_on_drag_plane()

		return

	# Do nothing if the hovered tile has not changed.
	if new_tile == hovered_tile:
		return

	hovered_tile = new_tile
	last_hovered_tile = new_tile
	hovering = true

	# touching a tile makes it a board token, so it jumps between tiles from now on
	free_drag = false

	# Calculate the token's height in the stack.
	var stack_height = hovered_tile.tokens.size() * hovered_tile.stack_spacing

	var target_position = hovered_tile.global_position + Vector3.UP * (
		hovered_tile.token_base_height +
		stack_height +
		token_height / 2.0 +
		token_clearance
	)

	# Smoothly move the token onto the new tile.
	smooth_move(target_position)


# Finds the tile under the mouse. With only_free set, tiles that cannot take
# another token are ignored.
func _tile_under_mouse(only_free: bool = true) -> Node3D:
	var mouse_pos = get_viewport().get_mouse_position()

	# Create a ray from the camera through the mouse position.
	var ray_origin = drag_camera.project_ray_origin(mouse_pos)
	var ray_direction = drag_camera.project_ray_normal(mouse_pos)

	var query = PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_origin + ray_direction * 1000
	)

	# Only detect tiles.
	query.collision_mask = tile_collision_mask
	query.collide_with_areas = false

	var result = get_world_3d().direct_space_state.intersect_ray(query)

	if result:
		var hit = result.collider

		if hit.is_in_group("hex_tiles") and (not only_free or hit.can_add_token(self)):
			var tile: Node3D = hit
			return tile

	return null


# The point the mouse is over on the plane a carried token floats at, used to put
# a freshly drawn token under the cursor.
func _mouse_on_drag_plane() -> Vector3:
	var mouse_pos = get_viewport().get_mouse_position()
	var ray_origin = drag_camera.project_ray_origin(mouse_pos)
	var ray_direction = drag_camera.project_ray_normal(mouse_pos)

	var hit = Plane(Vector3.UP, _carry_height()).intersects_ray(ray_origin, ray_direction)

	if hit == null:
		return global_position

	var point: Vector3 = hit
	return point


# The height a carried token floats at: the drag height, raised over the stack
# under the mouse so the token is never drawn inside a full stack.
func _carry_height() -> float:
	var tile: Node3D = _tile_under_mouse(false)

	if tile == null or tile.tokens.is_empty():
		return drag_height

	var stack_top: float = (
		tile.global_position.y
		+ tile.token_base_height
		+ (tile.tokens.size() - 1) * tile.stack_spacing
		+ token_height
	)

	return maxf(drag_height, stack_top + token_height / 2.0 + token_clearance)


func drop_token():
	# Check the tile currently under the mouse.
	update_hovered_tile()

	# an ability using the drag decides where the token goes, so let it take the drop
	if drop_handler.is_valid():
		drop_handler.call(self)
		_finish_drag()
		return

	var placed: bool = false

	# Try adding the token to the hovered tile.
	if hovered_tile and hovered_tile.add_token(self):
		current_tile = hovered_tile
		placed = true

		# the token is on the board now, so it is held to the grid from here on
		free_drag = false

		# Shake the camera when the token is placed.
		if camera_pivot:
			camera_pivot.shake()

	# The hovered tile did not take the token, so fall back to where it was last
	# seen on the board. The sound only plays for a drop that does not place the
	# token on a valid tile, and the play state owns it so a token freed below
	# cannot cut it off.
	if not placed:
		if last_hovered_tile and last_hovered_tile.add_token(self):
			# it was last seen resting over this tile, so drop it there instead of
			# letting it vanish back into the bag
			current_tile = last_hovered_tile
		elif source_tile:
			# a token from the board goes back where it came from, so the move did
			# not happen and the player is told so
			placement_failed.emit(self)
			source_tile.add_token(self)
			current_tile = source_tile
		else:
			# it never left the bag, so hand it back instead of dropping it on the board
			placement_failed.emit(self)
			bag_return_requested.emit(self)
			queue_free()
			return

	_finish_drag()
	
	# Announce the first placement
	if current_tile != null and not has_been_placed:
		has_been_placed = true
		first_placed.emit(self)


# Clears the drag state once a token is put down, without moving it.
func _finish_drag() -> void:
	# Reset the dragging variables.
	hovered_tile = null
	last_hovered_tile = null
	source_tile = null
	dragging = false

	# Reset the token's sway.
	hovering = false
	sway_time = 0.0
	rotation = original_rotation

	# Allow the token to be selected again.
	input_ray_pickable = true


func _stop_move_tween() -> void:
	if move_tween and move_tween.is_running():
		move_tween.kill()


func smooth_move(target_position: Vector3):
	# Stop the previous movement if one is still running.
	_stop_move_tween()

	# Smoothly move the token to its target position.
	move_tween = create_tween()

	move_tween.tween_property(
		self,
		"global_position",
		target_position,
		move_speed
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
