extends SceneTree
## Run against source or the actual formal pack with an isolated ConfigFile.
const Session = preload("res://scripts/sishui_model.gd")
var checks = 0
var failures = 0

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func release(chapter) -> void:
	chapter.input_guard = 0.0
	chapter.release_required = false
	chapter.window_active = true

func map_ready(game) -> void:
	game.window_active = true
	game.journey.set_reduced_motion(true)
	game.journey._process(1.0)
	game.journey._release_pending = false

func enter(game):
	map_ready(game)
	game._enter_chapter("sishui")
	var chapter = game.chapter_three
	chapter.focus_pause_enabled = false
	chapter.set_process(false)
	release(chapter)
	return chapter

func win(chapter) -> void:
	chapter.model.restart()
	chapter.model.begin()
	chapter.model.skip_cinematic()
	chapter.model.observe()
	for id in Session.CLUE_IDS:
		chapter.model.inspect(id)
		chapter.model.step(Session.INSPECT_SECONDS)
		chapter.model.close_inspection()
	chapter.model.step(0.65)
	chapter.model.target("cup")
	chapter.model.step(Session.CONTROL_SECONDS)
	chapter.model.target("curtain")
	chapter.model.step(Session.REVEAL_SECONDS)
	chapter.model.step(Session.READY_SECONDS)
	chapter.model.step(2.0)
	release(chapter)
	chapter._block()

func run() -> void:
	var path = "/private/tmp/guangong-sishui-integration-%d.cfg" % Time.get_ticks_usec()
	var game = load("res://scenes/main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_process(false)
	check(game.prologue.available, "formal game retains all six prologue panels, narration and effects")
	game.progress.set_intro("completed")
	game.progress.config.set_value("custom", "note", "preserve")
	game._return_to_map()
	map_ready(game)
	check(not game.journey.can_enter("sishui"), "fresh progress cannot enter the third chapter")
	game._enter_chapter("sishui")
	check(game.state == "map" and game.chapter_three == null, "direct entry cannot bypass the second-chapter prerequisite")
	game.progress.mark_cleared("dongling", 4200)
	game.progress.save_preferences(true, true, 4200)
	game.muted = true
	game.reduced_motion = true
	check(not game.journey.can_enter("sishui"), "clearing only the first chapter keeps the tea banquet locked")
	game.progress.record_luoyang({"seconds": 60.0, "hits": 1, "retries": 0, "switches": 3})
	game.journey.select_chapter(2)
	game.journey.present()
	check(game.journey.can_enter("sishui") and game.journey.recommended() == 2 and not game.journey.get_node("ScrollClip/Veils/Pass3").visible, "second clear opens and recommends the third stop without mist")
	check(game.journey.get_node("ScrollClip/Details/Start").text == "开始挑战" and game.journey.get_node("ScrollClip/Details/Reason").text.is_empty(), "released third stop has an enabled challenge and no unavailable notice")
	var description = game.journey.get_node("ScrollClip/Details/Description")
	var missing = ""
	for character in description.text:
		if not description.get_theme_font("font").has_char(character.unicode_at(0)): missing += character
	check(missing.is_empty(), "third-stop map description has every glyph in its actual reading font: " + missing)
	game.camera_x = 2300.0
	game._sync_scene()
	var first_camera = game.level.get_node("Camera")
	var chapter = enter(game)
	await process_frame
	check(game.state == "chapter_three" and chapter.scene_file_path.ends_with("levels/sishui_chapter.tscn"), "formal map enters the journey adapter around the tested tea scene")
	check(chapter.muted and chapter.reduced_motion and chapter.ui.get_node("Header/Mute").text == "开声", "chapter inherits the host's saved sound and motion preferences")
	check(root.get_camera_2d() == chapter.get_node("Camera") and root.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "third chapter takes the camera from a completed first-chapter road")
	check(not game.ui.visible and not game.level.visible and game.ui.process_mode == Node.PROCESS_MODE_DISABLED, "parent world, controls and combat are suspended")
	game._enter_chapter("sishui")
	game._action("menu")
	var key = InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_M
	game._unhandled_input(key)
	check(game.chapter_three == chapter and game.state == "chapter_three" and game.muted, "duplicate entry and stale parent input cannot replace the chapter or toggle sound twice")
	chapter._request_map()
	await process_frame
	check(game.state == "map" and game.chapter_three == null and game.ui.visible and game.level.visible and root.get_camera_2d() == first_camera, "leaving the unstarted banquet restores map, controls and parent camera")
	check(not game.progress.is_cleared("sishui"), "unstarted exit does not award a clear")
	chapter = enter(game)
	chapter.model.begin()
	chapter._skip_cinematic()
	release(chapter)
	chapter._on_primary()
	check(chapter.model.phase == "search" and chapter.model.search_left == 45.0, "formal opening still requires explicit confirmation for forty-five-second observation")
	chapter._toggle_sound()
	check(not game.muted and game.progress.muted() == chapter.muted and game.progress.is_cleared("luoyang"), "chapter sound preference is persisted without erasing previous clears")
	release(chapter)
	chapter._toggle_pause()
	release(chapter)
	chapter._request_map()
	var remaining: float = chapter.model.search_left
	chapter._process(1.0)
	check(chapter.exit_confirmation and chapter.model.paused and chapter.model.search_left == remaining and chapter.primary.text == "返回旅图", "active exit asks for confirmation while freezing observation")
	release(chapter)
	chapter.secondary.pressed.emit()
	check(not chapter.exit_confirmation and chapter.model.paused and chapter.model.search_left == remaining and chapter.secondary.text == "重新开始", "cancelling exit restores the paused attempt and the correct restart action")
	release(chapter)
	chapter._on_primary()
	chapter.model.step(45.0)
	chapter._sync()
	check(chapter.model.phase == "failed" and not game.progress.is_cleared("sishui"), "observation failure cannot mark the third chapter complete")
	release(chapter)
	chapter._on_primary()
	check(chapter.model.phase == "search" and chapter.model.search_left == 45.0, "formal failure keeps the original checkpoint retry")
	win(chapter)
	check(chapter.model.victory_locked and chapter.model.phase == "victory" and game.progress.is_cleared("sishui"), "real clue and parry path saves a locked victory before the farewell")
	var saved = FileAccess.get_file_as_bytes(path)
	game._clear_sishui()
	chapter._sync()
	check(saved == FileAccess.get_file_as_bytes(path) and game.progress.completed_count() == 3, "duplicate success reports do not write or award another completion")
	check(game.progress.best_score() == 4200 and game.progress.luoyang_record().seconds == 60.0 and game.progress.config.get_value("custom", "note") == "preserve", "third clear preserves first score, second route and unknown save fields")
	chapter.model.step(Session.VICTORY_SECONDS)
	chapter._sync()
	check(chapter.model.phase == "farewell", "normal success keeps the farewell animation before settlement")
	release(chapter)
	chapter._skip_cinematic()
	check(chapter.model.phase == "result" and chapter.primary.text == "返回旅图" and chapter.secondary.text == "再次挑战", "settlement offers explicit map return and replay")
	release(chapter)
	chapter._on_primary()
	await process_frame
	check(game.state == "map" and game.journey.selected == 2 and game.journey.get_node("ScrollClip/Stops/Pass3/Seal").visible, "settlement returns to a stamped third stop")
	check(game.journey.get_node("ScrollClip/Caravan").position == game.journey.get_node("ScrollClip/TravelSishuiEnd").position, "party advances to the editor-authored third-pass exit")
	check(not game.journey.can_enter("xingyang") and not game.journey.can_enter("yellow_river"), "unimplemented fourth and fifth stops remain unavailable")
	chapter = enter(game)
	check(game.journey.chapters[2].released and game.progress.is_cleared("sishui") and chapter.model.phase == "intro", "completed third chapter remains replayable from a fresh opening")
	chapter.model.begin()
	chapter.model.skip_cinematic()
	chapter.model.observe()
	chapter.model.step(45.0)
	chapter._sync()
	check(game.progress.is_cleared("sishui"), "a failed replay never revokes the previous clear")
	release(chapter)
	chapter._request_map()
	release(chapter)
	chapter._on_primary()
	await process_frame
	game.queue_free()
	await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.set_process(false)
	game._start()
	check(game.state == "map" and game.progress.is_cleared("sishui") and game.journey.can_enter("sishui"), "reload restores all three clears and the formal tea banquet entry")
	check(not game.muted and game.reduced_motion and game.progress.best_score() == 4200, "reload preserves preferences and the first chapter's record")
	chapter = enter(game)
	chapter.focus_pause_enabled = true
	game._pause_for_focus_loss()
	check(chapter.model.paused and not chapter.window_active, "host focus loss freezes the embedded chapter")
	chapter.set_window_active(true)
	check(chapter.model.paused and chapter.window_active, "restoring focus still requires deliberate resume")
	chapter.focus_pause_enabled = false
	chapter.model.paused = false
	game.progress.writable = false
	game.progress.error_text = "本次进度未能保存"
	win(chapter)
	check(not chapter.save_notice.is_empty() and chapter.ui.get_node("SaveNotice").text == chapter.save_notice, "failed storage is visible without discarding the earned in-memory result")
	game._leave_sishui()
	game.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	print("SISHUI INTEGRATION CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
