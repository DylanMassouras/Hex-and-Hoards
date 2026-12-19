class_name PatternView
extends Control

# Draws a pattern as coloured hexes, scaled to fit this control.
# Cells use the board's axial offsets, so one offset step is one hex. The hexes
# are pointy top, the same shape the board uses.

# UI colours for each token colour, the same values the ability guide uses.
const COLORS: Dictionary = {
	TokenColor.ColorType.YELLOW: Color(0.9607843, 0.8117647, 0.24705882),
	TokenColor.ColorType.RED: Color(0.9372549, 0.3529412, 0.2901961),
	TokenColor.ColorType.BLUE: Color(0.454902, 0.6588235, 1.0),
	TokenColor.ColorType.GREEN: Color(0.3686275, 0.8313726, 0.4196078),
	TokenColor.ColorType.PURPLE: Color(0.7529412, 0.5411765, 0.9607843),
}

# length of one hex step at hex distance 1
const SQRT3: float = 1.7320508

# how much of the hex size the face and the outline take
const FACE_SCALE: float = 0.88
const OUTLINE_SCALE: float = 0.98
const OUTLINE_DARKENING: float = 0.75

# empty space kept around the pattern, in pixels
@export var padding: float = 12.0

# the largest a single hex may get, so a one cell pattern stays a tile
@export var max_hex_size: float = 26.0

# the last pattern shown, kept so a resize can redraw it
var cells: Array = []


func _ready() -> void:
	resized.connect(_redraw)
	_redraw()


# Shows a pattern. An empty array clears the view.
func show_pattern(pattern_cells: Array) -> void:
	cells = pattern_cells
	_redraw()


func _redraw() -> void:
	# take the old hexes off the view at once, so they are not drawn under the
	# new ones for a frame, and free them at the end of the frame
	for child in get_children():
		remove_child(child)
		child.queue_free()

	if cells.is_empty():
		return

	# before the first layout the control has no size, so use its minimum size
	var area: Vector2 = size.max(get_combined_minimum_size())
	var bounds: Rect2 = _bounds(cells)
	var hex_size: float = _hex_size(bounds, area)
	var origin: Vector2 = area * 0.5 - bounds.get_center() * hex_size

	for cell in cells:
		var centre: Vector2 = _offset(cell["offset"]) * hex_size + origin
		var colour: Color = COLORS.get(cell.get("color"), Color.WHITE)

		_hex(centre, hex_size * OUTLINE_SCALE, colour.darkened(OUTLINE_DARKENING))
		_hex(centre, hex_size * FACE_SCALE, colour)


# The space the pattern needs at hex distance 1, with half a hex around each
# cell.
func _bounds(pattern_cells: Array) -> Rect2:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)

	for cell in pattern_cells:
		low = low.min(_offset(cell["offset"]))
		high = high.max(_offset(cell["offset"]))

	low -= Vector2(SQRT3 * 0.5, 1.0)
	high += Vector2(SQRT3 * 0.5, 1.0)

	return Rect2(low, high - low)


# The hex distance that fits the pattern in the area, without going over the
# maximum hex size.
func _hex_size(bounds: Rect2, area: Vector2) -> float:
	var room: Vector2 = (area - Vector2.ONE * padding * 2.0).max(Vector2.ONE)
	var fit: float = minf(room.x / bounds.size.x, room.y / bounds.size.y)
	return minf(fit, max_hex_size)


# Turns an axial cell offset into a point at hex distance 1, pointy top.
func _offset(offset: Vector2i) -> Vector2:
	return Vector2(SQRT3 * (offset.x + offset.y * 0.5), 1.5 * offset.y)


func _hex(centre: Vector2, radius: float, colour: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()

	for i in range(6):
		points.append(Vector2.from_angle(deg_to_rad(60.0 * i - 90.0)) * radius)

	var hex: Polygon2D = Polygon2D.new()
	hex.polygon = points
	hex.color = colour
	hex.position = centre
	hex.antialiased = true
	add_child(hex)
