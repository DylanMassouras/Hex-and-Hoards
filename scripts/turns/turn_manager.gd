class_name TurnManager
extends Node

# Runs the turn order and the placement allowance for each turn.

signal turn_started(owner: int)
signal phase_changed(phase: int)
signal turn_ended(owner: int)

enum Owner {
	PLAYER,
	CPU
}

const PLACEMENTS_PER_TURN: int = 1

var active_owner: int = Owner.PLAYER
var phase: int = TurnPhase.Phase.START
var placements_left: int = 0


# Starts the match with the player's turn.
func start_game() -> void:
	active_owner = Owner.PLAYER
	_begin_turn()


# Gives the active side its normal token placement for this turn.
func begin_placement() -> void:
	placements_left = PLACEMENTS_PER_TURN
	_set_phase(TurnPhase.Phase.PLACE)


# Uses one placement after a token lands on the board.
func placement_used() -> void:
	if placements_left > 0:
		placements_left -= 1


# Adds a placement from the Extra Token ability.
func grant_extra_placement() -> void:
	placements_left += 1


# Removes any placement still left, for example when the bag is empty.
func forfeit_placements() -> void:
	placements_left = 0


# Ends the placement step and moves to scoring.
func finish_placement() -> void:
	placements_left = 0
	_set_phase(TurnPhase.Phase.SCORE)


# Ends the active turn and starts the other side's turn.
func end_turn() -> void:
	if phase == TurnPhase.Phase.END:
		return

	var finished_owner: int = active_owner
	_set_phase(TurnPhase.Phase.END)
	turn_ended.emit(finished_owner)

	if finished_owner == Owner.PLAYER:
		active_owner = Owner.CPU
	else:
		active_owner = Owner.PLAYER

	_begin_turn()


func _begin_turn() -> void:
	placements_left = 0
	_set_phase(TurnPhase.Phase.START)
	turn_started.emit(active_owner)


func _set_phase(new_phase: int) -> void:
	if phase == new_phase:
		return

	phase = new_phase
	phase_changed.emit(phase)
