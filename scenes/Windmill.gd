extends Node3D

@export var rotation_speed_degrees: float = 90.0
@onready var label = $"../Label3D"
func _process(delta: float) -> void:
	rotate_object_local(Vector3.UP, deg_to_rad(rotation_speed_degrees) * delta)
	label.rotate_z(deg_to_rad(rotation_speed_degrees) * delta)
