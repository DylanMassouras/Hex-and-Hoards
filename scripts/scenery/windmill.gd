extends MeshInstance3D

func _process(delta: float) -> void:
	$".".rotation += Vector3() * delta
