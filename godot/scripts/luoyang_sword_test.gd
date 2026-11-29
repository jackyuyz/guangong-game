extends SceneTree
## Real audio playback, with a save-free scene and no focus-driven interruption.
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
	var game = load("res://scenes/levels/luoyang_chapter.tscn").instantiate()
	game.set_script(load("res://scripts/luoyang_art_capture_view_fixture.gd"))
	root.add_child(game)
	game.set_process(false)
	game.muted = false
	game.begin_chapter()
	var effects: AudioStreamPlayer = game.get_node("Effects")
	var stream: AudioStreamWAV = game.art.SWORD
	check(effects.stream == stream and game.art.sounds.slash == stream and stream.resource_path.ends_with("qubodup-whoosh.wav") and effects.playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "authored effects player and every slash cue use the imported user recording with explicit stream playback for Web")
	check(stream.mix_rate == 44100 and stream.stereo and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and is_equal_approx(stream.get_length(), 18794.0 / 44100.0), "complete stereo recording retains original duration and speed without looping")
	for phase in ["intro", "meng_strike", "han_strike"]:
		var onset = 1.5 if phase == "intro" else 0.86
		game.model._story(phase)
		game.model.phase_clock = onset - 0.01
		game._sync_world()
		check(not effects.playing, phase + ": no early sword sound")
		game.model.phase_clock = onset + 0.01
		game._sync_world()
		var playback = effects.get_stream_playback()
		check(effects.playing and effects.stream == stream and effects.pitch_scale == 1.0, phase + ": drawn swing triggers the recording at its authored time")
		await create_timer(0.07).timeout
		game.model.phase_clock = onset + 0.17
		game._sync_world()
		check(effects.get_stream_playback() == playback and not game.get_node("BowCue").playing, phase + ": contact keeps the same whoosh without a synthesized impact layer")
		game.model.pause()
		game._sync_world()
		await create_timer(0.06).timeout
		var held = effects.get_playback_position()
		await create_timer(0.12).timeout
		check(effects.stream_paused and absf(effects.get_playback_position() - held) < 0.02, phase + ": pause freezes the short recording")
		game.model.resume()
		game._sync_world()
		check(not effects.stream_paused and effects.get_stream_playback() == playback, phase + ": resume retains the playback instead of repeating the swing")
		await create_timer(0.5).timeout
		game.model.phase_clock = onset + 0.4
		game._sync_world()
		check(not effects.playing, phase + ": recording finishes once and later frames do not retrigger it")
	game.model._story("meng_strike")
	game.model.phase_clock = 0.8
	game._sync_world()
	game.muted = true
	game.model.phase_clock = 0.9
	game._sync_world()
	check(not effects.playing, "mute suppresses the sword cue")
	game.muted = false
	game.model.phase_clock = 1.1
	game._sync_world()
	check(not effects.playing, "unmuting after the swing does not play it late")
	game.model._story("han_strike")
	game.model.phase_clock = 0.9
	game._sync_world()
	game.model._story("ending")
	game._sync_world()
	check(not effects.playing, "skipping into the next scene stops the old sword recording")
	game.art.release_audio(game)
	check(effects.stream == null and not effects.playing, "leaving the chapter releases the recording")
	game.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	print("LUOYANG SWORD CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
