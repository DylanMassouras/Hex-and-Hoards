extends Node3D

# how bright the bag glows while a token can be drawn, and the seconds each half
# of that glow's pulse takes
const BAG_GLOW_ALPHA: float = 0.9
const BAG_GLOW_FADE: float = 0.9

# how small a scored card shrinks during its pulse, and the seconds each part
# of the animation takes
const SCORED_CARD_SHRINK_SCALE: float = 0.65
const SCORED_CARD_SHRINK_TIME: float = 0.12
const SCORED_CARD_GROW_TIME: float = 0.2
const SCORED_CARD_SLIDE_TIME: float = 0.35
# how many semitones the score sound rises for each extra sound in the scoring
# sequence, from repeated matches on one card or from later scored cards
const SCORE_PITCH_STEP_SEMITONES: float = 2.0
# short pause after the CPU places tokens and abilities before it scores
const CPU_SCORE_PAUSE: float = 0.2
# how long a matched tile takes to flash white and fade back. The token on the
# tile glows at the same time.
const MATCH_FLASH_UP_TIME: float = 0.08
const MATCH_FLASH_DOWN_TIME: float = 0.22

var token_bag: TokenBag = TokenBag.new()
var ability_resolver: AbilityResolver = AbilityResolver.new()
var turn_manager: TurnManager = TurnManager.new()
var cpu_opponent: CpuOpponent = CpuOpponent.new()
var awaiting_extra_token: bool = false

# the tween that pulses the bag's glow while it is on
var bag_glow_tween: Tween


# the token currently held by the mouse, so the bag cannot be drawn from twice
var dragged_token: Token = null

# Both players draw from one deck and keep separate hands and discard piles.
var deck: Deck = Deck.new()
var player: PlayerData = PlayerData.new()
var cpu: PlayerData = PlayerData.new()
var player_combatant: Combatant = Combatant.new()
var cpu_combatant: Combatant = Combatant.new()
var match_over: bool = false
var scoring_in_progress: bool = false

@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var ui: Control = $UI
@onready var hand_ui: Hand = $UI/Hand
@onready var card_draw_sound: AudioStreamPlayer = $UI/CardDrawSound
@onready var placement_error_sound: AudioStreamPlayer = $UI/PlacementErrorSound
@onready var score_sound: AudioStreamPlayer = $UI/ScoreSound
@onready var bag_glow: Sprite2D = $UI/TokenBag/Glow
@onready var bag_sound: AudioStreamPlayer = $UI/TokenBag/DrawSound
@onready var bag_area: Area2D = $UI/TokenBag
@onready var deck_sprite: TextureRect = $UI/Deck
@onready var card_count_label: Label = $UI/Deck/CardCountLabel
@onready var token_count_label: Label = $UI/TokenBag/TokenCountLabel
@onready var ability_choice: VBoxContainer = $UI/AbilityChoice
@onready var ability_label: Label = $UI/AbilityChoice/AbilityLabel
@onready var use_button: Button = $UI/AbilityChoice/AbilityChoiceButtons/UseButton
@onready var skip_button: Button = $UI/AbilityChoice/AbilityChoiceButtons/SkipButton
@onready var turn_label: Label = $UI/TurnLabel
@onready var end_turn_button: Button = $UI/EndTurnButton
@onready var player_health_bar: ProgressBar = $UI/PlayerUI/ProgressBar
@onready var enemy_health_bar: ProgressBar = $UI/EnemyUI/ProgressBar
@onready var player_health_text: Label = $UI/PlayerUI/ProgressBar/HealthText
@onready var enemy_health_text: Label = $UI/EnemyUI/ProgressBar/HealthText
@onready var enemy_hand_ui: EnemyHand = $UI/EnemyUI/EnemyHand


func _ready() -> void:
	deck_sprite.mouse_entered.connect(_on_deck_mouse_entered)
	deck_sprite.mouse_exited.connect(card_count_label.hide)
	bag_area.mouse_entered.connect(_on_bag_mouse_entered)
	bag_area.mouse_exited.connect(token_count_label.hide)

	# hide the areas that only show when needed
	ability_choice.hide()

	# all the signals being connected when the play state is made
	ability_resolver.ability_offered.connect(_on_ability_offered)
	ability_resolver.resolution_finished.connect(_on_resolution_finished)
	use_button.pressed.connect(_on_use_ability_pressed)
	skip_button.pressed.connect(_on_skip_ability_pressed)
	end_turn_button.pressed.connect(_on_end_turn_pressed)
	ability_resolver.target_requested.connect(_on_target_requested)
	ability_resolver.target_rejected.connect(_on_target_rejected)
	turn_manager.turn_started.connect(_on_turn_started)
	turn_manager.phase_changed.connect(_on_turn_phase_changed)
	player_combatant.health_changed.connect(_on_player_health_changed)
	cpu_combatant.health_changed.connect(_on_enemy_health_changed)
	cpu_opponent.token_placed.connect(_on_cpu_token_placed)
	_update_health_bars()
	
	add_child(turn_manager)
	add_child(ability_resolver)
	add_child(cpu_opponent)
	token_bag.add_tokens(TokenBagContents.create_tokens())
	token_bag.shuffle()
	# gets each tile and connects clicked so we know wether theyre being interacted with
	for tile in $HexBoard.tiles.values():
		tile.clicked.connect(_on_tile_clicked)

	_update_turn_ui()
	_update_bag_glow()

	# Wait for the scene change to finish before the first cards are dealt.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return

	turn_manager.start_game()
	$UI/Dialogue.say("match_start")


# Draws cards for the side whose turn is starting until its hand is full.
# Only the player's cards are shown.
func _draw_cards_until_full(owner: int) -> void:
	var hand_owner: PlayerData = player if owner == TurnManager.Owner.PLAYER else cpu
	var drawn_count: int = 0

	while not hand_owner.is_hand_full():
		var data: CardData = hand_owner.draw_card(deck)
		if data == null:
			break

		drawn_count += 1
		if owner == TurnManager.Owner.PLAYER:
			hand_ui.add_card(data)

	if owner == TurnManager.Owner.PLAYER and drawn_count > 0:
		card_draw_sound.play()

	if owner == TurnManager.Owner.CPU:
		enemy_hand_ui.set_card_count(hand_owner.hand.size())


# Starts a turn: fill the hand, then let the active side place a token.
func _on_turn_started(owner: int) -> void:
	ability_choice.hide()
	_draw_cards_until_full(owner)
	turn_manager.begin_placement()

	if owner == TurnManager.Owner.PLAYER:
		# With no tokens left, the player cannot place one this turn.
		if token_bag.get_remaining_count() == 0:
			ability_label.text = "The token bag is empty."
			use_button.hide()
			skip_button.hide()
			ability_choice.show()
			turn_manager.finish_placement()
	else:
		_run_cpu_turn()

	_update_bag_glow()


# Updates the turn label and the End Turn button for the current phase.
func _on_turn_phase_changed(_phase: int) -> void:
	_update_turn_ui()
	_update_bag_glow()


func _update_turn_ui() -> void:
	var is_player: bool = turn_manager.active_owner == TurnManager.Owner.PLAYER

	if match_over:
		end_turn_button.hide()
		return

	if not is_player:
		turn_label.text = "Enemy Turn"
	elif turn_manager.phase == TurnPhase.Phase.PLACE:
		turn_label.text = "Your Turn - Place a token"
	elif turn_manager.phase == TurnPhase.Phase.SCORE:
		turn_label.text = "Your Turn - End turn to score"
	else:
		turn_label.text = "Your Turn"

	if is_player:
		end_turn_button.text = "END TURN"
	else:
		end_turn_button.text = "ENEMY TURN"

	end_turn_button.disabled = (
		not is_player or turn_manager.phase != TurnPhase.Phase.SCORE or scoring_in_progress
	)


# The player finishes this turn. Matching cards score at this point.
func _on_end_turn_pressed() -> void:
	if match_over or scoring_in_progress:
		return
	if turn_manager.active_owner != TurnManager.Owner.PLAYER:
		return
	if turn_manager.phase != TurnPhase.Phase.SCORE:
		return

	scoring_in_progress = true
	_update_turn_ui()
	await _score_hand_for(TurnManager.Owner.PLAYER)
	scoring_in_progress = false

	if not is_inside_tree() or match_over:
		return
	if _check_match_over():
		return

	turn_manager.end_turn()


# Enemy turn: the CPU places tokens and uses abilities, then scores and passes.
func _run_cpu_turn() -> void:
	# The CPU sees its own hand and the public board, not the player's hand or
	# the order of the deck or token bag.
	await cpu_opponent.take_turn(
		$HexBoard, token_bag, cpu.hand, turn_manager, self
	)

	if not is_inside_tree() or match_over:
		return
	if turn_manager.active_owner != TurnManager.Owner.CPU:
		return
	if turn_manager.phase != TurnPhase.Phase.PLACE:
		return

	turn_manager.finish_placement()
	await get_tree().create_timer(CPU_SCORE_PAUSE).timeout

	if not is_inside_tree() or match_over:
		return
	if turn_manager.active_owner != TurnManager.Owner.CPU:
		return
	if turn_manager.phase == TurnPhase.Phase.SCORE:
		await _score_hand_for(TurnManager.Owner.CPU)
		if not is_inside_tree() or match_over:
			return
		if _check_match_over():
			return
		turn_manager.end_turn()


# Scores matching cards for one side and damages the other side.
func _score_hand_for(owner: int) -> void:
	if owner == TurnManager.Owner.PLAYER:
		await _score_player_hand()
	else:
		await _score_cpu_hand()


# Scores the player's matching cards and plays an animation for each one.
func _score_player_hand() -> void:
	var result: Dictionary = ScoringSystem.score_hand(player, $HexBoard)
	var scored_cards: Array = result["cards"]
	var card_matches: Array = result["matches"]
	var sound_index: int = 0

	# Remove each card from the hand when its own scoring animation starts.
	for i: int in range(scored_cards.size()):
		var card: CardData = scored_cards[i]
		hand_ui.remove_card(card)
		await _play_scored_card_animation(
			card, card_matches[i], sound_index
		)
		sound_index += maxi(1, card_matches[i].size())

	if not is_inside_tree():
		return

	var damage: int = result["damage"]
	cpu_combatant.take_damage(damage)
	if damage > 0:
		$UI/Dialogue.say("damage_taken")


# Scores the CPU's matching cards, revealing only the scored card in the middle
# while the rest of its hand stays hidden as card backs.
func _score_cpu_hand() -> void:
	var result: Dictionary = ScoringSystem.score_hand(cpu, $HexBoard)
	var scored_cards: Array = result["cards"]
	var card_matches: Array = result["matches"]
	var remaining_cards: int = cpu.hand.size() + scored_cards.size()

	# Log which cards scored, or that none scored this turn.
	var scored_names: PackedStringArray = PackedStringArray()
	for card: CardData in scored_cards:
		scored_names.append(card.display_name)
	print("[CPU] Score: %d card(s) for %d damage (%s)" % [
		scored_cards.size(),
		result["damage"],
		"none" if scored_names.is_empty() else ", ".join(scored_names)
	])

	var sound_index: int = 0
	for i: int in range(scored_cards.size()):
		remaining_cards -= 1
		enemy_hand_ui.set_card_count(remaining_cards)
		await _play_scored_card_animation(
			scored_cards[i], card_matches[i], sound_index
		)
		sound_index += maxi(1, card_matches[i].size())

	if not is_inside_tree():
		return

	enemy_hand_ui.set_card_count(cpu.hand.size())
	var damage: int = result["damage"]
	player_combatant.take_damage(damage)
	if damage > 0:
		$UI/Dialogue.say("damage_dealt")


# Pops a scored card in the middle of the screen, pulses it down and back to
# normal size once for each match, then slides it off the bottom. Each tile
# match flashes while its pulse plays, one match after another, so a card that
# matched twice pulses and flashes twice. Each pulse also plays the score sound
# at the next pitch step in the scoring sequence.
func _play_scored_card_animation(
	data: CardData, matches: Array, first_sound_index: int
) -> void:
	var card: Card = CardFactory.create_card(data)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(card)
	card.size = Hand.CARD_SIZE
	card.pivot_offset = Hand.CARD_SIZE * 0.5

	var area_size: Vector2 = ui.size
	if area_size.x <= 0.0 or area_size.y <= 0.0:
		area_size = get_viewport().get_visible_rect().size
	card.position = (area_size - Hand.CARD_SIZE) * 0.5

	var tween: Tween = create_tween()

	# The card pulses once for every match it scored, while that match's tiles
	# flash. A scored card always has a match, but pulse at least once. Each
	# pulse plays the next score sound when the pulse starts.
	for pulse: int in range(maxi(1, matches.size())):
		tween.tween_callback(
			_play_score_sound.bind(first_sound_index + pulse)
		)
		tween.tween_property(
			card,
			"scale",
			Vector2.ONE * SCORED_CARD_SHRINK_SCALE,
			SCORED_CARD_SHRINK_TIME
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(
			card,
			"scale",
			Vector2.ONE,
			SCORED_CARD_GROW_TIME
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	tween.tween_property(
		card,
		"position",
		Vector2(card.position.x, area_size.y + Hand.CARD_SIZE.y),
		SCORED_CARD_SLIDE_TIME
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

	# Flash the tiles and tokens of every match in turn while the card pulses.
	for match_positions: Array in matches:
		await _play_match_flash(match_positions)

	# The flashes can take longer than the card tween, so only wait for the
	# tween when it is still running.
	if tween.is_running():
		await tween.finished

	if is_instance_valid(card):
		card.queue_free()


# Plays one score sound at the pitch for its place in the scoring sequence.
# The place counts every pulse, from repeated matches on one card or from later
# cards, so the pitch always rises from one sound to the next.
func _play_score_sound(sound_index: int) -> void:
	score_sound.pitch_scale = pow(
		2.0, (sound_index * SCORE_PITCH_STEP_SEMITONES) / 12.0
	)
	score_sound.play()


# Flashes every tile of one match white and makes its top token glow at the same
# time. Waits until the flash has faded before it returns.
func _play_match_flash(match_positions: Array) -> void:
	var board: Node3D = $HexBoard

	for position: Vector2i in match_positions:
		var tile: Node3D = board.tiles.get(position)

		if tile == null:
			continue

		tile.flash_match(MATCH_FLASH_UP_TIME, MATCH_FLASH_DOWN_TIME)

		# Only the top token counts for a match, so only it glows.
		var token: Token = tile.get_top_token()

		if token != null:
			token.flash_match(MATCH_FLASH_UP_TIME, MATCH_FLASH_DOWN_TIME)

	await get_tree().create_timer(
		MATCH_FLASH_UP_TIME + MATCH_FLASH_DOWN_TIME
	).timeout


# Updates both health bars from the combatants' health.
# Each bar shows its current and max health as text, such as "17/20".
func _update_health_bars() -> void:
	player_health_bar.max_value = player_combatant.max_health
	player_health_bar.value = player_combatant.health
	enemy_health_bar.max_value = cpu_combatant.max_health
	enemy_health_bar.value = cpu_combatant.health
	player_health_text.text = "%d/%d" % [
		player_combatant.health, player_combatant.max_health
	]
	enemy_health_text.text = "%d/%d" % [
		cpu_combatant.health, cpu_combatant.max_health
	]


func _on_player_health_changed(_health: int, _max_health: int) -> void:
	_update_health_bars()


func _on_enemy_health_changed(_health: int, _max_health: int) -> void:
	_update_health_bars()


## After scoring, the player must lead on health if the bag is empty.
func _check_match_over() -> bool:
	if cpu_combatant.is_defeated():
		_finish_match(GameState.State.VICTORY)
		return true

	if player_combatant.is_defeated():
		_finish_match(GameState.State.DEFEAT)
		return true

	if token_bag.get_remaining_count() == 0:
		if player_combatant.health > cpu_combatant.health:
			_finish_match(GameState.State.VICTORY)
		else:
			_finish_match(GameState.State.DEFEAT)
		return true

	return false


## Show the final result, let the enemy's last line play, then open the end screen.
func _finish_match(result: GameState.State) -> void:
	match_over = true
	ability_choice.hide()
	end_turn_button.hide()
	_update_bag_glow()

	if result == GameState.State.VICTORY:
		$UI/Dialogue.say("defeat")
	else:
		$UI/Dialogue.say("victory")

	# Wait for the line to leave the screen before the scene changes.
	if $UI/Dialogue.hide_tween and $UI/Dialogue.hide_tween.is_running():
		await $UI/Dialogue.hide_tween.finished
	if not is_inside_tree():
		return
	GameState.change_state(result)


# Moves from placement to the score phase once the token and any ability are
# finished and no extra token is still waiting.
func _check_placement_done() -> void:
	if turn_manager.phase != TurnPhase.Phase.PLACE:
		return
	if turn_manager.placements_left > 0:
		return
	if ability_resolver.is_resolving() or awaiting_extra_token:
		return
	if is_instance_valid(dragged_token) and dragged_token.dragging:
		return

	turn_manager.finish_placement()
	_update_bag_glow()


## Show the remaining cards in the shared deck.
func _on_deck_mouse_entered() -> void:
	card_count_label.text = str(deck.size())
	card_count_label.show()


## Show the remaining tokens in the bag.
func _on_bag_mouse_entered() -> void:
	token_count_label.text = str(token_bag.get_remaining_count())
	token_count_label.show()


## Either player can draw while the mouse stays over a counter.
func _process(_delta: float) -> void:
	if card_count_label.visible:
		card_count_label.text = str(deck.size())
	if token_count_label.visible:
		token_count_label.text = str(token_bag.get_remaining_count())


# pressing the bag with the mouse grabs a token out of it
func _on_token_bag_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			draw_token_from_bag()


# true while the bag can be clicked: it is the player's turn to place a token,
# no ability is resolving and no token is already being carried
func _can_draw() -> bool:
	if match_over:
		return false
	if turn_manager.active_owner != TurnManager.Owner.PLAYER:
		return false
	if turn_manager.phase != TurnPhase.Phase.PLACE:
		return false
	if turn_manager.placements_left <= 0:
		return false
	if ability_resolver.is_resolving():
		return false

	return not (is_instance_valid(dragged_token) and dragged_token.dragging)


# glow the bag while a token can be drawn so the player knows where to click.
# It pulses rather than holding still so it reads as a prompt.
func _update_bag_glow() -> void:
	var glowing: bool = _can_draw() and token_bag.get_remaining_count() > 0

	if bag_glow_tween:
		bag_glow_tween.kill()
		bag_glow_tween = null

	if not glowing:
		bag_glow.modulate.a = 0.0
		return

	bag_glow.modulate.a = 0.0

	bag_glow_tween = create_tween().set_loops()
	bag_glow_tween.tween_property(
		bag_glow, "modulate:a", BAG_GLOW_ALPHA, BAG_GLOW_FADE
	)
	bag_glow_tween.tween_property(
		bag_glow, "modulate:a", BAG_GLOW_ALPHA * 0.6, BAG_GLOW_FADE
	)


# drags a freshly drawn token out of the bag and into the cursor
func draw_token_from_bag() -> void:
	if not _can_draw():
		return

	var token: Token = token_bag.draw_token()

	if token == null:
		var was_awaiting_extra: bool = awaiting_extra_token
		awaiting_extra_token = false
		ability_label.text = "The token bag is empty."
		use_button.hide()
		skip_button.hide()
		ability_choice.show()
		if was_awaiting_extra:
			turn_manager.forfeit_placements()
			_check_placement_done()

		_update_bag_glow()
		return

	# the bag rustles as a token comes out of it
	bag_sound.play()

	if awaiting_extra_token:
		awaiting_extra_token = false
		ability_choice.hide()

	add_child(token)

	token.bag_return_requested.connect(_on_token_bag_return_requested)
	token.placement_failed.connect(_on_token_placement_failed)
	token.first_placed.connect(_on_token_first_placed)
	token.clicked.connect(_on_token_clicked)

	if token.ability is ExtraTokenAbility:
		token.ability.extra_token_requested.connect(
			_on_extra_token_requested
		)

	# The token follows the mouse and places itself on release.
	dragged_token = token
	token.start_bag_drag(camera)
	token.move_token()

	_update_bag_glow()


# a held token was dropped where it cannot go, so the player hears that the drop
# did not work
func _on_token_placement_failed(_token: Token) -> void:
	placement_error_sound.play()


# a token dropped where it cannot be placed goes back into the bag
func _on_token_bag_return_requested(token: Token) -> void:
	token_bag.return_token(token)
	_update_bag_glow()

# when we first place a token we activate its ability
func _on_token_first_placed(token: Token) -> void:
	# Later drags of this token belong to the ability resolver.
	dragged_token = null
	turn_manager.placement_used()

	if token.ability != null:
		ability_resolver.begin(token, token.ability)

	_check_placement_done()
	_update_bag_glow()

# when we are offered to activate an ability we show the ability area
func _on_ability_offered(ability: TokenAbility) -> void:
	ability_label.text = "Use " + ability.ability_name + "?"
	use_button.show()
	skip_button.show()
	ability_choice.show()

# we change the ability overlay when someone clicks the use ability button
func _on_use_ability_pressed() -> void:
	if match_over:
		return
	if turn_manager.active_owner != TurnManager.Owner.PLAYER:
		return

	use_button.hide()
	ability_label.text = "Select ability targets."
	ability_resolver.use_ability()

# activates when we click the skip button calls the skip function
func _on_skip_ability_pressed() -> void:
	if match_over:
		return
	if turn_manager.active_owner != TurnManager.Owner.PLAYER:
		return

	ability_resolver.skip_ability()

# the ability has resolved
func _on_resolution_finished() -> void:
	if awaiting_extra_token:
		ability_label.text = "Draw another token from the bag."
		use_button.hide()
		skip_button.hide()
		ability_choice.show()
	else:
		ability_choice.hide()

	_check_placement_done()
	_update_bag_glow()

# CPU tokens can also be targeted by the players abilities
func _on_cpu_token_placed(token: Token) -> void:
	token.clicked.connect(_on_token_clicked)

	if token.ability is ExtraTokenAbility:
		token.ability.extra_token_requested.connect(
			_on_extra_token_requested
		)


# a placed token only moves when an ability moves it, so a click on one does
# nothing unless an ability is picking its targets, where it either starts a drag
# for the ability or selects the token as a target
func _on_token_clicked(token: Token, view_camera: Camera3D) -> void:
	if turn_manager.active_owner != TurnManager.Owner.PLAYER:
		return
	if not ability_resolver.is_resolving():
		return

	# drag abilities pick their targets by dragging a token, not by clicking
	if ability_resolver.begin_drag(token, view_camera):
		return

	ability_resolver.select_target(token)

# whenever you click a token we check if an ability is resolving if no we ignore the click
func _on_tile_clicked(tile: Node3D) -> void:
	if turn_manager.active_owner != TurnManager.Owner.PLAYER:
		return

	if ability_resolver.is_resolving():
		ability_resolver.select_target(tile)
		
# we change the label text so the user knows what to select
func _on_target_requested(selection_number: int) -> void:
	ability_label.text = ability_resolver.current_ability.get_target_prompt(
		selection_number
	)

# show error text and play the error sound when an ability target is rejected
func _on_target_rejected(message: String) -> void:
	ability_label.text = message
	placement_error_sound.play()
	
func _on_extra_token_requested() -> void:
	if turn_manager.active_owner != TurnManager.Owner.PLAYER:
		return

	if token_bag.get_remaining_count() == 0:
		return

	awaiting_extra_token = true
	turn_manager.grant_extra_placement()
