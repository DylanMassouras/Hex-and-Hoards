extends CanvasLayer

## Settings page. During gameplay it opens and closes with Escape, and on the title
## screen it is opened by the settings button.
## Every audio bus in the default bus layout gets its own volume slider, and all
## settings are saved to the user folder so they survive closing the game.

## settings file, kept in user:// so each user on the machine has their own
const SAVE_PATH: String = "user://settings.cfg"
const AUDIO_SECTION: String = "audio"
const DISPLAY_SECTION: String = "display"

## sliders keyed by the audio bus each one controls
@onready var bus_sliders: Dictionary = {
	"Master": $Menu/Panel/MarginContainer/VBoxContainer/MasterSlider,
	"Music": $Menu/Panel/MarginContainer/VBoxContainer/MusicSlider,
	"Sfx": $Menu/Panel/MarginContainer/VBoxContainer/SfxSlider,
	"Dialogue": $Menu/Panel/MarginContainer/VBoxContainer/DialogueSlider,
}

@onready var menu: Control = $Menu
@onready var fullscreen_toggle: CheckButton = $Menu/Panel/MarginContainer/VBoxContainer/FullscreenToggle
@onready var back_button: Button = $Menu/Panel/MarginContainer/VBoxContainer/BackButton
@onready var exit_button: Button = $Menu/Panel/MarginContainer/VBoxContainer/ExitButton


func _ready() -> void:
	var config: ConfigFile = _load_config()

	# saved values are applied before the signals are connected, so loading doesn't save them back
	for bus_name: String in bus_sliders:
		var slider: HSlider = bus_sliders[bus_name]
		var volume: float = config.get_value(AUDIO_SECTION, bus_name, _get_bus_volume(bus_name))

		slider.value = clampf(volume, 0.0, 100.0)
		_apply_bus_volume(bus_name, slider.value)
		slider.value_changed.connect(_on_bus_volume_changed.bind(bus_name))

	var is_fullscreen: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	var fullscreen: bool = config.get_value(DISPLAY_SECTION, "fullscreen", is_fullscreen)

	fullscreen_toggle.set_pressed_no_signal(fullscreen)

	# only touch the window when it differs, so a maximised window is left alone
	if fullscreen != is_fullscreen:
		_apply_fullscreen(fullscreen)

	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	back_button.pressed.connect(_on_back_pressed)
	exit_button.pressed.connect(_on_exit_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return

	# Only gameplay uses Escape to open settings.
	if GameState.current_state != GameState.State.PLAY:
		return

	get_viewport().set_input_as_handled()
	set_open(not menu.visible)


# called by the title screen's settings button
func open() -> void:
	set_open(true)


# show or hide the page, pausing the game so the board stops reacting behind it
func set_open(is_open: bool) -> void:
	menu.visible = is_open
	get_tree().paused = is_open


# a missing file is normal on the first launch, so only other errors are reported
func _load_config() -> ConfigFile:
	var config: ConfigFile = ConfigFile.new()
	var error: Error = config.load(SAVE_PATH)

	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_error("Settings: Failed to load settings. Error: %s" % error)

	return config


# the whole file is rewritten on every change, which keeps the latest values on disk
func _save_settings() -> void:
	var config: ConfigFile = ConfigFile.new()

	for bus_name: String in bus_sliders:
		config.set_value(AUDIO_SECTION, bus_name, bus_sliders[bus_name].value)

	config.set_value(DISPLAY_SECTION, "fullscreen", fullscreen_toggle.button_pressed)

	var error: Error = config.save(SAVE_PATH)

	if error != OK:
		push_error("Settings: Failed to save settings. Error: %s" % error)


# the bus stores decibels, so convert them to the 0 to 100 scale the sliders use
func _get_bus_volume(bus_name: String) -> float:
	var bus: int = AudioServer.get_bus_index(bus_name)

	if AudioServer.is_bus_mute(bus):
		return 0.0

	return clampf(db_to_linear(AudioServer.get_bus_volume_db(bus)) * 100.0, 0.0, 100.0)


func _apply_bus_volume(bus_name: String, value: float) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(bus, value <= 0.0)

	if value > 0.0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(value / 100.0))


func _apply_fullscreen(enabled: bool) -> void:
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _on_bus_volume_changed(value: float, bus_name: String) -> void:
	_apply_bus_volume(bus_name, value)
	_save_settings()


func _on_fullscreen_toggled(enabled: bool) -> void:
	_apply_fullscreen(enabled)
	_save_settings()


func _on_back_pressed() -> void:
	set_open(false)


# closes the settings page and returns to the title screen
func _on_exit_pressed() -> void:
	set_open(false)

	GameState.change_state(GameState.State.TITLE)
