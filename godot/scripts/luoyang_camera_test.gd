extends SceneTree
## Exercise the real host/map handoff after a first-chapter run, never player saves.
var checks = 0
var failures = 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)
func enter(game: Node) -> Node:
	game.journey._process(0.9)
	game.journey._release_pending = false
	game._enter_chapter("luoyang")
	game.chapter_two.set_process(false)
	return game.chapter_two
func run() -> void:
	for distance in [0.0, 1800.0, 2400.0]:
		var game = load("res://scenes/main.tscn").instantiate()
		game.save_path = "/private/tmp/guangong-camera-test-%d.cfg" % Time.get_ticks_usec()
		root.add_child(game)
		game.set_process(false)
		game.muted = true
		game.progress.mark_cleared("dongling", 2000)
		game.camera_x = distance
		game._return_to_map()
		var first: Camera2D = game.level.get_node("Camera")
		first.force_update_scroll()
		await process_frame
		check(root.get_camera_2d() == first, "journey starts with the first-chapter camera, road distance %.0f" % distance)
		var chapter = enter(game)
		await process_frame
		await process_frame
		var camera: Camera2D = chapter.get_node("Camera")
		check(root.get_camera_2d() == camera and root.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "map entry resets the rendered world independently of the old camera at %.0f" % distance)
		for phase in ["intro", "meng_strike", "ambush", "han_strike", "ending"]:
			chapter.model._story(phase)
			chapter.model.phase_clock = 0.6
			chapter._sync_world()
			var backdrop: Sprite2D = chapter.get_node("Cutscene/Backdrop")
			var screen_rect = backdrop.get_global_transform_with_canvas() * backdrop.get_rect()
			check(chapter.get_node("Cutscene").visible and screen_rect.has_point(Vector2(480, 200)) and root.get_camera_2d() == camera, "integrated %s backdrop stays in the viewport after a completed first-chapter road" % phase)
		chapter.model._story("escape")
		chapter.model.phase_clock = 0.6
		chapter._sync_world()
		var fork: Sprite2D = chapter.get_node("ForkLandscape")
		check(fork.visible and (fork.get_global_transform_with_canvas() * fork.get_rect()).has_point(Vector2(480, 200)) and root.get_camera_2d() == camera, "escape retains its forward-view fork instead of the side-view cutscene backdrop")
		for phase in ["tutorial", "chase", "sprint"]:
			chapter.model._begin_play(phase)
			chapter._sync_world()
			check(root.get_camera_2d() == camera and chapter.rider.get_global_transform_with_canvas().origin.distance_to(chapter.rider.global_position) < 0.01, "integrated %s rider uses the same screen coordinates as its HUD" % phase)
		chapter._toggle_pause()
		chapter._process(0.2)
		check(root.get_camera_2d() == camera and root.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "pause retains the second-chapter view")
		game._leave_luoyang()
		await process_frame
		check(root.get_camera_2d() == first and game.state == "map" and game.ui.visible and game.level.visible and is_equal_approx(root.canvas_transform.origin.x, -distance), "return restores the first camera and map without changing the previous road offset")
		chapter = enter(game)
		await process_frame
		check(root.get_camera_2d() == chapter.get_node("Camera") and root.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "re-entering from the journey reacquires the chapter camera")
		game._leave_luoyang()
		await process_frame
		game._enter_chapter("dongling")
		first.force_update_scroll()
		check(game.state == "play" and root.get_camera_2d() == first and root.canvas_transform.is_equal_approx(Transform2D.IDENTITY), "starting chapter one again restores its normal starting view")
		game.queue_free()
		await process_frame
	await create_timer(0.25).timeout
	print("LUOYANG CAMERA CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
