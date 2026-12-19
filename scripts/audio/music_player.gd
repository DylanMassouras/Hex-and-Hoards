class_name MusicPlayer
extends AudioStreamPlayer

## Music player. The track is set on the Stream property in the Inspector, so
## swapping the song never needs a code change, and the Music bus and looping
## are enforced here so a badly set up import cannot leave the scene silent.
## The node's Process Mode is Always, so music keeps playing behind the paused
## settings page.

## the bus the music is played through, which the settings page has a slider for
@export var music_bus: StringName = &"Music"

## loop the track, even if the imported resource has looping turned off
@export var force_loop: bool = true

## start the track as soon as the scene loads
@export var play_on_start: bool = true


func _ready() -> void:
	if AudioServer.get_bus_index(music_bus) == -1:
		push_error("MusicPlayer: Audio bus \"%s\" does not exist, playing on Master instead." % music_bus)
		music_bus = &"Master"

	bus = music_bus

	if stream == null:
		push_error("MusicPlayer: No music track has been assigned.")
		return

	# the import setting is the normal way to loop, this only covers imports that missed it
	if force_loop and "loop" in stream:
		stream.set("loop", true)

	if play_on_start:
		play()
