extends Control

const DIALOGUE_PATH: String = "res://data/enemy_dialogue.json"
const SOUNDS_PATH: String = "res://assets/sound/dialogue"
# seconds a line stays on screen before the box hides
const SHOW_TIME: float = 3.0
# Dialogue lines grouped by event name, such as "match_start".
var lines: Dictionary = {}
# sounds used by the script to make noise.
var sounds: Array = []
# tween that hides the box after a line has been shown for SHOW_TIME
var hide_tween: Tween

@onready var line_label: RichTextLabel = $RichTextLabel

func _ready() -> void:
	lines = load_dialogue(DIALOGUE_PATH)
	hide()

# Reads a JSON dialogue file and returns lines grouped by event name.
# Returns an empty dictionary and logs an error if the file is missing or invalid.
func load_dialogue(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Dialogue file not found: " + path)
		return {}

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Could not open dialogue file: " + path)
		return {}

	var json: JSON = JSON.new()
	var error: Error = json.parse(file.get_as_text())
	if error != OK:
		push_error("Dialogue JSON error in %s at line %d: %s" % [
			path, json.get_error_line(), json.get_error_message()
		])
		return {}

	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("Dialogue JSON must be an object of event names to line arrays: " + path)
		return {}

	var loaded: Dictionary = {}
	for event: String in json.data:
		var event_lines: Variant = json.data[event]
		if typeof(event_lines) != TYPE_ARRAY:
			push_warning("Dialogue event '%s' must be an array of lines." % event)
			continue

		var event_texts: Array[String] = []
		for value: Variant in event_lines:
			if typeof(value) != TYPE_STRING:
				continue
			var text: String = String(value).strip_edges()
			if not text.is_empty():
				event_texts.append(text)
		loaded[event] = event_texts

	return loaded

# Returns a random line for an event, or "" if the event has no lines.
func get_line(event: String) -> String:
	var event_lines: Array = lines.get(event, [])
	if event_lines.is_empty():
		return ""

	return String(event_lines.pick_random())

# Shows a random line for an event in the dialogue box, then hides the box
# after SHOW_TIME. A new line replaces the current line and timer.
func say(event: String) -> void:
	var line: String = get_line(event)
	if line.is_empty():
		return

	line_label.text = line
	show()
	# kill the tween incase its already there
	if hide_tween:
		hide_tween.kill()
	# create new tween
	hide_tween = create_tween()
	hide_tween.tween_interval(SHOW_TIME)
	hide_tween.tween_callback(hide)

# Loads all OGG syllables from a folder.
# Returns a dictionary where the filename (without extension) is the key
# and the loaded AudioStream is the value.
func load_sounds(path: String) -> Dictionary:
	var directory: DirAccess = DirAccess.open(path)

	if directory == null:
		push_error("Could not open sound folder: " + path)
		return {}

	var loaded: Dictionary = {}

	directory.list_dir_begin()

	var file_name: String = directory.get_next()

	while file_name != "":
		if not directory.current_is_dir() and file_name.ends_with(".ogg"):
			var syllable: String = file_name.get_basename()
			var file_path: String = path.path_join(file_name)

			var audio: AudioStream = load(file_path) as AudioStream

			if audio != null:
				loaded[syllable] = audio
			else:
				push_warning("Could not load sound: " + file_path)

		file_name = directory.get_next()

	directory.list_dir_end()

	return loaded
