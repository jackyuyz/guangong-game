extends SceneTree
var checks = 0
var failures = 0

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func run() -> void:
	var g = load("res://scenes/prototypes/sishui_prototype.tscn").instantiate()
	g.focus_pause_enabled = false
	root.add_child(g)
	g.set_process(false)
	var feet = g.get_node("Footsteps")
	var horse = g.get_node("Hooves")
	check(feet.stream.resource_path.ends_with("freesound_community-pasos-steps-40285.mp3") and feet.playback_type == 1 and not feet.stream.loop and feet.pitch_scale == 1.0, "indoor footsteps use the user's unchanged recording through Stream at its original speed")
	for sample in [
		["arrival", 0.8, false, true],
		["entering", 0.1, false, false],
		["entering", 0.8, true, false],
		["entering", 2.6, false, false],
		["seated", 0.0, false, false],
		["search", 1.0, false, false],
		["control", 0.2, false, false],
		["control", 0.8, true, false],
		["control", 2.6, false, false],
		["reveal", 0.5, true, false],
		["reveal", 1.5, false, false],
		["ready", 0.8, true, false],
		["victory", 1.0, false, false],
		["farewell", 0.7, true, false],
		["farewell", 2.5, false, false],
		["farewell", 3.8, true, false],
		["farewell", 4.9, false, false],
		["departure", 0.8, false, false],
		["departure", 2.0, false, true],
		["result", 0.0, false, false],
	]:
		g.model.phase = sample[0]
		g.model.clock = sample[1]
		g._sync()
		check(feet.playing == sample[2] and horse.playing == sample[3], "%s %.1fs selects footsteps only for indoor movement and hooves only for the carriage" % [sample[0], sample[1]])
	g.model.phase = "farewell"
	g.model.clock = 3.8
	g._sync()
	await create_timer(0.08).timeout
	g._toggle_pause()
	await create_timer(0.04).timeout
	var position: float = feet.get_playback_position()
	await create_timer(0.10).timeout
	check(feet.stream_paused and absf(feet.get_playback_position() - position) < 0.02, "pause preserves the actual indoor footstep playback position")
	g._toggle_pause()
	await create_timer(0.08).timeout
	check(not feet.stream_paused and feet.get_playback_position() > position, "resume continues the same footstep recording")
	g.window_active = false
	g._sync()
	check(feet.stream_paused, "loss of focus suspends indoor audio")
	g.window_active = true
	g._sync()
	g._toggle_sound()
	check(not feet.playing and not horse.playing, "mute immediately stops both movement recordings")
	g._sync()
	check(not feet.playing, "muted walking cannot restart footsteps")
	g._toggle_sound()
	g._sync()
	check(feet.playing and not horse.playing, "unmute during indoor walking plays only footsteps")
	g.input_guard = 0.0
	g.release_required = false
	g.model.victory_locked = true
	g._skip_cinematic()
	check(g.model.phase == "result" and not feet.playing and not horse.playing, "skipping the exit stops all movement audio")
	g.queue_free()
	await process_frame
	await create_timer(0.1).timeout
	print("SISHUI FOOTSTEP CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
