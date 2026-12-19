class_name Combatant
extends RefCounted

# Holds one side's health for the match.

signal health_changed(current_health: int, max_health: int)

const STARTING_HEALTH: int = 20

var max_health: int = STARTING_HEALTH
var health: int = STARTING_HEALTH


# Loses health without going below zero.
func take_damage(amount: int) -> void:
	if amount <= 0 or health <= 0:
		return

	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)


func is_defeated() -> bool:
	return health <= 0
