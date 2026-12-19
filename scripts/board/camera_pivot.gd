extends Node3D

@export var rotation_speed: float = 0.005

# ===========================
# constants and variables
# ===========================

# controls the speed that the zoom goes.
@export var zoom_speed: float = 0.1
# controls the smoothness of the zoom.
@export var zoom_smoothing: float = 5.0

# the height of camera on max zoom.
@export var zoom_in_height: float = 3.0
# the horizontal distance on max zoom.
@export var zoom_in_distance: float = 9.0

# the height of camera on min zoom.
@export var zoom_out_height: float = 13.0
# the horizontal distance on min zoom.
@export var zoom_out_distance: float = 4.0


var zoom_level: float = 0.5
var target_zoom: float = 0.5

var rotating: bool = false

@onready var camera: Camera3D = $Camera3D

# Camera shake
@export var shake_strength: float = 0.08
@export var shake_duration: float = 0.25

var original_position: Vector3
var shake_tween: Tween

# ==========-------
# Methods
# =================

func _ready():
	# Store the camera rig's starting position.
	original_position = position

	# Set the camera to its starting zoom.
	update_camera()


func _input(event):
	# Camera rotation
	if event is InputEventMouseButton:
		# Check if the right mouse button is being pressed or released.
		if event.button_index == MOUSE_BUTTON_RIGHT:
			rotating = event.pressed

		# Zoom in
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			target_zoom -= zoom_speed

		# Zoom out
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			target_zoom += zoom_speed

		# Keep the zoom level between 0.0 and 1.0.
		target_zoom = clampf(target_zoom, 0.0, 1.0)

	# Rotate camera
	if event is InputEventMouseMotion and rotating:
		# Rotate the camera horizontally based on mouse movement.
		rotate_y(-event.relative.x * rotation_speed)


func _process(delta):
	# Smoothly transition zoom
	zoom_level = lerpf(
		zoom_level,
		target_zoom,
		1.0 - exp(-zoom_smoothing * delta)
	)

	# Update the camera position and angle based on the current zoom.
	update_camera()


func update_camera():
	# Calculate the camera's height based on the current zoom level.
	var height = lerpf(
		zoom_in_height,
		zoom_out_height,
		zoom_level
	)

	# Calculate the camera's horizontal distance based on the current zoom level.
	var distance = lerpf(
		zoom_in_distance,
		zoom_out_distance,
		zoom_level
	)

	# Set the camera's position using the calculated height and distance.
	camera.position = Vector3(0, height, distance)

	# Calculate angle to look toward the board center.
	camera.rotation.x = -atan2(height, distance)


func shake():
	# Stop the previous shake if one is already running.
	if shake_tween and shake_tween.is_running():
		shake_tween.kill()

	# Reset the camera rig to its original position.
	position = original_position

	# Create a new tween to animate the camera shake.
	shake_tween = create_tween()

	# Move the camera rig to a random offset.
	shake_tween.tween_property(
		self,
		"position",
		original_position + Vector3(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		),
		shake_duration / 2
	)

	# Move the camera rig back to its original position.
	shake_tween.tween_property(
		self,
		"position",
		original_position,
		shake_duration / 2
	)
