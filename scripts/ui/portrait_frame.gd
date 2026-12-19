class_name PortraitFrame
extends Control

# Draws a rounded arch behind a character portrait. The outline gets thicker
# and changes colour while its side is taking a turn.

@export var fill_color: Color = Color(0.075, 0.094, 0.145, 0.94)
@export var outline_color: Color = Color(0.04, 0.03, 0.06, 1.0)
@export var active_color: Color = Color(0.96, 0.81, 0.25, 1.0)
@export var line_width: float = 5.0
@export var active_line_width: float = 9.0

var is_active: bool = false


func _ready() -> void:
	resized.connect(queue_redraw)
	queue_redraw()


# Turns the thicker, brighter outline on or off for this portrait.
func set_active(value: bool) -> void:
	if is_active == value:
		return

	is_active = value
	queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return

	var fill_points: PackedVector2Array = _arch_points(1.0)
	if fill_points.is_empty():
		return

	draw_colored_polygon(fill_points, fill_color)

	var width: float = active_line_width if is_active else line_width
	var color: Color = active_color if is_active else outline_color
	var line_points: PackedVector2Array = _arch_points(1.0 + width * 0.5)
	if line_points.is_empty():
		return

	var closed: PackedVector2Array = line_points.duplicate()
	closed.append(line_points[0])
	draw_polyline(closed, color, width, true)


# Builds the tombstone-like shape: a flat bottom with rounded corners, straight
# sides, and a rounded dome on top.
func _arch_points(inset: float) -> PackedVector2Array:
	var left: float = inset
	var top: float = inset
	var right: float = size.x - inset
	var bottom: float = size.y - inset

	if right <= left or bottom <= top:
		return PackedVector2Array()

	var width: float = right - left
	var height: float = bottom - top
	var centre_x: float = (left + right) * 0.5
	var dome_height: float = height * 0.5
	var shoulder_y: float = top + dome_height
	var corner_radius: float = minf(width * 0.09, height * 0.09)
	var dome_steps: int = 28
	var corner_steps: int = 6

	var points: PackedVector2Array = PackedVector2Array()

	# Flat bottom, from left to right.
	points.append(Vector2(left + corner_radius, bottom))
	points.append(Vector2(right - corner_radius, bottom))

	# Rounded bottom-right corner, up onto the right side.
	for i: int in range(1, corner_steps + 1):
		var angle: float = (PI * 0.5) * (1.0 - float(i) / float(corner_steps))
		points.append(Vector2(
			right - corner_radius + corner_radius * cos(angle),
			bottom - corner_radius + corner_radius * sin(angle)
		))

	# Right side up to the dome.
	points.append(Vector2(right, shoulder_y))

	# Rounded top, from right shoulder to left shoulder.
	for i: int in range(1, dome_steps + 1):
		var angle: float = PI * float(i) / float(dome_steps)
		points.append(Vector2(
			centre_x + width * 0.5 * cos(angle),
			shoulder_y - dome_height * sin(angle)
		))

	# Left side down to the bottom-left corner.
	points.append(Vector2(left, bottom - corner_radius))

	# Rounded bottom-left corner, stopping before the first point so the
	# closing edge finishes the curve.
	for i: int in range(1, corner_steps):
		var angle: float = PI - (PI * 0.5) * float(i) / float(corner_steps)
		points.append(Vector2(
			left + corner_radius + corner_radius * cos(angle),
			bottom - corner_radius + corner_radius * sin(angle)
		))

	return points
