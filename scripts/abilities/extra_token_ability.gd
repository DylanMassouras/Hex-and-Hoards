class_name ExtraTokenAbility
extends TokenAbility

signal extra_token_requested

func _init() -> void:
	super(
		"Extra Token",
		"Draw another token from the bag and place it"
	)

	target_count = 0
	uses_drag = false


func activate(
	_source_token: Token,
	_targets: Array[Node3D] = []
) -> void:
	extra_token_requested.emit()
