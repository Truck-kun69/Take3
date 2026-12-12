extends Node
## A fresh-profile boot and quit (tools/gate_check.py runs it with an empty XDG_DATA_HOME): the real main scene boots,
## the title's bed plays (title_bed.ogg on the director's own title_player: the run's stems, on `player`, never play on
## the title), then the window's close request arrives. main silences every sound and quits a beat later; the process
## must exit clean (no "leaked at exit", no "still in use"). Before 0.11.7 a quit with the bed playing leaked 18 objects
## and 8 resources on about 1 boot in 3: the audio server frees a stopped playback on its next mix.
## `playing` is the title bed's player (what the gate requires: a quit with the bed playing); `run` is the stems'.
func _ready() -> void:
	var m: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(m)
	await get_tree().create_timer(2.0).timeout
	print("QUITPROBE music playing=%s mode=%s run=%s" % [str(Sfx.music.title_player.playing), Sfx.music.mode, str(Sfx.music.player.playing)])
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	await get_tree().create_timer(5.0).timeout
	print("QUITPROBE FAIL: still running 5 s after the close request")
	get_tree().quit(1)
