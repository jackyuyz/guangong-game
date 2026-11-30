extends AudioStreamPlayer
## One recorded lub-dub per cycle. Change cadence without shifting its pitch.
signal beat_started(bpm: float)

const BASE_BPM = 72.0
const FINAL_BPM = 132.0
const ACCEL_SECONDS = 15.0

var bpm = BASE_BPM
var beat_phase = 0.0
var observing = false
var suspended = false
var quiet = false

func sync_session(session, muted: bool, window_active: bool) -> void:
	var next: bool = session.phase in ["search", "inspect"]
	var urgency = clampf((ACCEL_SECONDS - session.search_left) / ACCEL_SECONDS, 0.0, 1.0)
	bpm = lerpf(BASE_BPM, FINAL_BPM, urgency)
	volume_db = lerpf(-14.0, -11.0, urgency)
	if not next:
		stop()
		beat_phase = 0.0
	elif not observing:
		beat_phase = 1.0
	observing = next
	suspended = session.paused or not window_active
	quiet = muted
	if quiet: stop()
	stream_paused = suspended

func advance(delta: float) -> void:
	if not observing or suspended or delta <= 0.0 or not is_finite(delta): return
	beat_phase += delta * bpm / 60.0
	if beat_phase < 1.0: return
	# Preserve fractional cadence, but never burst missed beats after a slow frame.
	beat_phase = fmod(beat_phase, 1.0)
	if quiet: return
	play()
	beat_started.emit(bpm)
