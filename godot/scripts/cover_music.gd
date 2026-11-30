extends AudioStreamPlayer
## The cover owns this stream; it never enables the prologue's HTML audio gate.
const FADE_IN = 0.8
const FADE_OUT = 0.25
const QUIET_DB = -60.0
@export var listening_db = -14.0
var on_cover = false
var enabled = true
var muted = false
var focused = true
var waiting_for_audio = false
var departing = false
var _audio_bridge: JavaScriptObject

func _ready() -> void:
	if OS.has_feature("web"):
		_audio_bridge = JavaScriptBridge.get_interface("GuangongAudio")
	volume_db = QUIET_DB

func sync(cover: bool, preference: bool, silence: bool, window_focused: bool) -> void:
	on_cover = cover
	enabled = preference
	muted = silence
	focused = window_focused
	if not on_cover:
		stop_cover()
		return
	_refresh_playback()

func request_audio() -> void:
	if _audio_bridge != null: _audio_bridge.request()

func audio_ready() -> bool:
	return not OS.has_feature("web") or (_audio_bridge != null and bool(_audio_bridge.isReady()))

func _refresh_playback() -> void:
	waiting_for_audio = enabled and not muted and not audio_ready()
	var paused = not enabled or muted or not focused or waiting_for_audio
	if paused:
		stream_paused = true
		volume_db = QUIET_DB
		return
	stream_paused = false
	if not playing and not departing:
		volume_db = QUIET_DB
		play()

func begin_departure() -> bool:
	departing = true
	return playing and not stream_paused and volume_db > QUIET_DB

func stop_cover() -> void:
	stop()
	stream_paused = false
	volume_db = QUIET_DB
	waiting_for_audio = false
	departing = false

func _process(dt: float) -> void:
	if not on_cover: return
	_refresh_playback()
	if playing and not stream_paused:
		var target = QUIET_DB if departing else listening_db
		var seconds = FADE_OUT if departing else FADE_IN
		volume_db = move_toward(volume_db, target, (listening_db - QUIET_DB) * dt / seconds)
