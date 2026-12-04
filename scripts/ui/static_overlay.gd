class_name StaticOverlay
extends Control
## Screen noise near the precursor wreck (arc doc: "a constant low static"), plus a quiet
## generated radio hiss (no audio files in v1).

var on := false
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _burst := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.2
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = -26.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback()


## A short burst of hiss (static comms lines).
func burst(seconds: float) -> void:
	_burst = maxf(_burst, seconds)


func _process(delta: float) -> void:
	_burst = maxf(0.0, _burst - delta)
	var hissing := on or _burst > 0.0
	if _playback:
		var frames := _playback.get_frames_available()
		for i in frames:
			var v := (randf() * 2.0 - 1.0) * (0.25 if hissing else 0.0)
			_playback.push_frame(Vector2(v, v))
	queue_redraw()


func _draw() -> void:
	if not on:
		return
	var s := size
	for i in 70:
		var y := randf() * s.y
		var x := randf() * s.x
		draw_line(Vector2(x, y), Vector2(minf(x + randf() * 300.0, s.x), y), Color(0.75, 0.95, 1.0, randf() * 0.12), 1.0)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.5, 0.88, 0.94, 0.03 + randf() * 0.02))
