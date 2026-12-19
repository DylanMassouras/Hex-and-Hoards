extends Node3D

# ==========================
# Constants and Variables
# ==========================

# a import of the base tile scene to manipulate.
@export var tile_scene: PackedScene

# width of grid, in tiles.
@export var grid_width: int = 4

# length of grid, in tiles.
@export var grid_height : int = 4

# a tile size used for generating grid.
@export var tile_size = 1.0

# a import of the camera tile to be able to move and rotate it.
@export var camera: Camera3D

# all tiles indexed by their axial coordinates
var tiles: Dictionary = {}

# Six axial directions
const DIRECTIONS: Array = [
	Vector2i(1, 0),
	Vector2i(1, -1),
	Vector2i(0, -1),
	Vector2i(-1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1)
]

# called when the node is instantiated in the scene tree, aka immideatly.
func _ready():
	register_tiles()


# find all manually placed tiles.
func register_tiles():
	# clear the tiles to reset.
	tiles.clear()
	# looping through all children, as in tiles in hex_board.
	for child in get_children():
		# if the node isn't a tile, ignore it.
		if not child.is_in_group("hex_tiles"):
			continue
		
		var tile = child
		var coordinate = Vector2i(tile.q, tile.r)

		if tiles.has(coordinate):
			push_error("Duplicate tile coordinate: " + str(coordinate))
			continue

		tiles[coordinate] = tile
		tile.board = self

	print("Registered ", tiles.size(), " hex tiles")


# Get a tile using its coordinates
func get_tile(q: int, r: int) -> Node3D:

	return tiles.get(Vector2i(q, r), null)


# Get all six neighboring tiles
func get_neighbors(tile: Node3D) -> Array:

	var neighbors: Array = []

	for direction in DIRECTIONS:

		var coordinate = Vector2i(
			tile.q + direction.x,
			tile.r + direction.y
		)

		var neighbor = tiles.get(coordinate)

		if neighbor != null:
			neighbors.append(neighbor)

	return neighbors


# Get neighbors that have available token space
func get_available_neighbors(tile: Node3D) -> Array:

	var available: Array = []

	for neighbor in get_neighbors(tile):

		if neighbor.tokens.size() < neighbor.MAX_TOKENS:
			available.append(neighbor)

	return available


# Check whether two tiles are adjacent
func are_adjacent(a: Node3D, b: Node3D) -> bool:

	if a == null or b == null:
		return false

	var distance = (
		abs(a.q - b.q)
		+ abs(a.q + a.r - b.q - b.r)
		+ abs(a.r - b.r)
	) / 2

	return distance == 1


# Get distance between two tiles
func get_distance(a: Node3D, b: Node3D) -> int:

	return (
		abs(a.q - b.q)
		+ abs(a.q + a.r - b.q - b.r)
		+ abs(a.r - b.r)
	) / 2
