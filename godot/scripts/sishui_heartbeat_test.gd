extends SceneTree
var checks = 0
var failures = 0
var beats: Array[float] = []

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func release(g) -> void:
	g.input_guard = 0.0
	g.release_required = false

func run() -> void:
	var scene = load("res://scenes/prototypes/sishui_prototype.tscn")
	if scene == null:
		push_error("Missing tea banquet scene in test project or pack")
		quit(1)
		return
	var g = scene.instantiate()
	g.focus_pause_enabled = false
	root.add_child(g)
	g.set_process(false)
	var h = g.get_node("Heartbeat")
	h.beat_started.connect(func(bpm: float): beats.append(bpm))
	check(not h.observing and not h.playing, "intro is silent")
	check(h.playback_type == 1 and h.stream is AudioStreamWAV and h.stream.get_length() <= 0.44 and h.pitch_scale == 1.0, "short dedicated PCM heartbeat uses web stream playback without pitch shifting")
	g.model.begin(); g.model.skip_cinematic(); g.model.observe()
	g._sync()
	h.advance(0.01)
	check(g.model.search_left == 45.0 and h.playing and beats == [72.0], "entering forty-five-second observation starts one heartbeat")
	for remaining in [45.0, 30.0, 15.0]:
		g.model.search_left = remaining
		g._sync()
		check(is_equal_approx(h.bpm, 72.0), "stable tempo before last fifteen seconds: %.0f" % remaining)
	for remaining in [12.0, 7.5, 3.0, 0.1]:
		var previous: float = h.bpm
		g.model.search_left = remaining
		g._sync()
		check(h.bpm > previous and is_equal_approx(h.bpm, 132.0 - 4.0 * remaining), "continuous countdown acceleration at %.1fs" % remaining)
	g.model.search_left = 7.5
	g.model.inspect("cup")
	g._sync()
	var saved_time: float = g.model.search_left
	var saved_tempo: float = h.bpm
	release(g)
	g._process(0.1)
	check(h.observing and g.model.search_left == saved_time and h.bpm == saved_tempo, "clue inspection keeps background rhythm without spending search time or accelerating")
	g._toggle_pause()
	var saved_phase: float = h.beat_phase
	var count: int = beats.size()
	release(g)
	g._process(2.0)
	check(h.stream_paused and h.beat_phase == saved_phase and beats.size() == count and g.model.search_left == saved_time, "pause freezes countdown, beat phase and playback together")
	g._toggle_pause()
	release(g)
	g._process(0.01)
	check(not h.stream_paused and absf(h.beat_phase - saved_phase) < 0.03, "resume continues fractional rhythm without restarting or catching up")
	g._open_help()
	h.advance(3.0)
	check(h.stream_paused and beats.size() <= count + 1, "help modal also suspends heartbeat")
	release(g)
	g._on_primary()
	check(g.model.paused and h.stream_paused, "return from help stays paused")
	release(g)
	g._on_primary()
	g.window_active = false
	g._sync()
	saved_phase = h.beat_phase
	h.advance(1.0)
	check(h.stream_paused and h.beat_phase == saved_phase, "inactive window freezes heartbeat")
	g.window_active = true
	g._sync()
	g._toggle_sound()
	count = beats.size()
	h.advance(4.0)
	check(not h.playing and beats.size() == count, "mute stops voice and never queues missed beats")
	g._toggle_sound()
	check(not h.playing, "unmute does not replay an old heartbeat tail")
	h.advance(0.7)
	check(h.playing and beats.size() == count + 1 and h.pitch_scale == 1.0, "next current-tempo beat returns on unmute, without a burst or pitch change")
	g.model.phase = "toast_ready"
	g._sync()
	check(not h.playing and not h.observing and h.beat_phase == 0.0, "third clue ends observation heartbeat before counteraction")
	g.model.phase = "search"
	g.model.search_left = 0.01
	release(g)
	g._process(0.02)
	check(g.model.phase == "failed" and not h.playing and not h.observing, "timeout stops heartbeat immediately")
	release(g)
	g._on_primary()
	h.advance(0.01)
	check(g.model.search_left == 45.0 and h.bpm == 72.0 and h.playing, "search retry restarts at forty-five seconds and base tempo")
	release(g)
	g._restart()
	check(g.model.phase == "intro" and not h.playing and h.beat_phase == 0.0, "restart returns to silent intro")
	if "--audio-check" in OS.get_cmdline_user_args():
		g.model.begin(); g.model.skip_cinematic(); g.model.observe()
		g._sync()
		h.advance(0.01)
		await create_timer(0.08).timeout
		g._toggle_pause()
		await create_timer(0.04).timeout
		var position: float = h.get_playback_position()
		await create_timer(0.10).timeout
		check(h.stream_paused and absf(position - h.get_playback_position()) < 0.02, "real CoreAudio heartbeat position stays fixed during pause")
		g._toggle_pause()
		await create_timer(0.06).timeout
		check(h.get_playback_position() > position and not h.stream_paused, "real CoreAudio resumes the same recorded heartbeat")
	g.queue_free()
	await process_frame
	await create_timer(0.1).timeout
	print("SISHUI HEARTBEAT CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
