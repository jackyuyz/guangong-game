extends SceneTree
## Cover lifecycle, saved preferences and native input use disposable saves only.
var failures = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
func key(code: int, echo: bool = false) -> void:
	for down in [true, false]:
		var event = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		event.echo = echo
		root.push_input(event, true)
func run() -> void:
	var path = "/tmp/guangong-cover-test-%d.cfg" % Time.get_ticks_usec()
	var game = load("res://scenes/main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_process(false)
	game.window_active = true
	game._sync_scene()
	var menu = game.ui.get_node("Root/MainMenu")
	var music = menu.music
	var button: Button = menu.get_node("Music")
	var missing = ""
	for character in "音乐：开关已静音点击播放":
		if not button.get_theme_font("font").has_char(character.unicode_at(0)): missing += character
	check(missing.is_empty(), "the actual button font covers every new label character: " + missing)
	check(game.progress.cover_music_enabled() and not game.muted, "fresh cover defaults to music enabled without changing global sound")
	check(music.playing and not music.stream_paused and music.stream.loop and music.playback_type == 1, "cover starts the real MP3 as a looping Web Stream")
	check(music.stream.get_length() > 279 and music.stream.get_length() < 280, "complete user recording is retained")
	await create_timer(.9).timeout
	check(is_equal_approx(music.volume_db, music.listening_db), "cover fades in to its authored listening level")
	music.seek(12.0)
	game._action("settings")
	check(music.playing and not music.stream_paused and not button.visible, "settings preserves music and hides covered controls")
	game._action("cover_music")
	check(game.progress.cover_music_enabled(), "covered music action cannot toggle through settings")
	game._action("utility_close")
	game._action("credits")
	check(music.playing and not music.stream_paused, "credits preserves the same cover stream")
	game._action("utility_close")
	game._pause_for_focus_loss()
	check(music.stream_paused, "focus loss pauses music inside the notification before Web stops rendering frames")
	var position: float = music.get_playback_position()
	await create_timer(.15).timeout
	check(music.stream_paused and absf(music.get_playback_position() - position) < .05, "focus loss pauses playback in place")
	game.window_active = true
	game._sync_scene()
	check(not music.stream_paused and music.get_playback_position() >= 11.9, "returning focus resumes the existing position")
	game._action("mute")
	check(game.muted and music.stream_paused and button.text == "音乐：已静音" and game.progress.cover_music_enabled(), "global mute takes precedence without erasing the music preference")
	game._action("mute")
	# Web Audio may become ready between a human pointer-down and pointer-up.
	music.waiting_for_audio = true
	menu._down(button)
	music.waiting_for_audio = false
	game._action("cover_music")
	check(game.progress.cover_music_enabled() and not music.stream_paused, "a slow first activation cannot switch music off after Web Audio unlocks")
	button.grab_focus()
	key(KEY_ENTER)
	check(not game.progress.cover_music_enabled() and not game.muted and game.state == "menu" and music.stream_paused, "Enter toggles only cover music once without departure")
	key(KEY_ENTER, true)
	check(not game.progress.cover_music_enabled(), "held confirmation never toggles the preference repeatedly")
	key(KEY_SPACE)
	check(game.progress.cover_music_enabled() and not music.stream_paused and game.state == "menu", "Space enables music once without leaking into start")
	game._action("cover_music")
	var saved = load("res://scripts/progress_store.gd").new()
	saved.load_file(path)
	check(not saved.cover_music_enabled() and not saved.muted(), "independent cover preference survives reload")
	game.progress.mark_cleared("dongling", 1234)
	game.progress.config.set_value("settings", "future_setting", "preserved")
	game._action("cover_music")
	saved.load_file(path)
	check(saved.is_cleared("dongling") and saved.best_score() == 1234 and saved.config.get_value("settings", "future_setting") == "preserved", "music saves retain chapter progress, scores and unknown preferences")
	game.progress.writable = false
	game.progress.error_text = "本次进度未能保存"
	game._action("cover_music")
	check(not game.progress.cover_music_enabled() and menu.get_node("Record").visible, "save failure retains the session choice and exposes the existing error")
	game.progress.writable = true
	game._action("cover_music")
	music.seek(music.stream.get_length() - .08)
	await create_timer(.3).timeout
	check(music.playing and music.get_playback_position() < 1.0, "end of recording loops back without stopping the player")
	game.show_culture = true
	game._sync_scene()
	game._action("prologue_replay")
	check(game.state == "prologue" and not music.playing, "replaying narration stops cover music before the voice starts")
	game._action("menu")
	await create_timer(.9).timeout
	check(game.state == "menu" and music.playing and music.get_playback_position() < 2.0, "returning to cover starts a fresh fade from the beginning")
	game._action("start")
	check(game._menu_departing and game.state == "menu" and not menu.active, "departure holds the cover while its music fades")
	game._action("start")
	game._action("cover_music")
	key(KEY_ENTER)
	check(game._menu_departing and game.progress.cover_music_enabled(), "repeated clicks and keyboard confirmation cannot duplicate the transition")
	await create_timer(.35).timeout
	check(game.state == "prologue" and not music.playing and not game._menu_departing, "music is stopped before the opening narration appears")
	game.prologue.stop()
	game.state = "menu"
	game.progress.set_intro("completed")
	game._sync_scene()
	await create_timer(.9).timeout
	game._action("start")
	await create_timer(.35).timeout
	check(game.state == "map" and not music.playing, "returning players leave cover music behind when continuing to the map")
	game._action("menu")
	game.progress.config.set_value("journey", "intro_state", "unseen")
	game._sync_scene()
	await create_timer(.9).timeout
	game._action("start")
	game._pause_for_focus_loss()
	await create_timer(.35).timeout
	check(game.state == "pause" and game.resume_state == "prologue" and game.prologue.voice.stream_paused and not music.playing, "losing focus during departure keeps the following narration paused")
	game.queue_free()
	await create_timer(.2).timeout
	print("COVER MUSIC CHECKS COMPLETE; failures=", failures)
	quit(1 if failures else 0)
