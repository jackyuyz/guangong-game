extends SceneTree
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

func release(game: Node) -> void:
	game.input_guard = 0.0
	game.release_required = false

func key(game: Node, code: Key, echo = false) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	game._input(event)

func run() -> void:
	var exercise_audio = "--audio-check" in OS.get_cmdline_user_args()
	if "--exported" in OS.get_cmdline_user_args():
		check(not ResourceLoader.exists("res://scripts/progress_store.gd") and not ResourceLoader.exists("res://scenes/main.tscn"), "standalone pack excludes real progress and main-game entry")
		check(not ResourceLoader.exists("res://assets/sishui-prototype/hall.png") and not ResourceLoader.exists("res://assets/sishui-polish/hero-actions-v1.png"), "standalone pack excludes retired blockout art and the unused first hero candidate")
		check(FileAccess.file_exists("res://assets/ui/FONT-LICENSE-KAI.txt") and FileAccess.file_exists("res://assets/ui/FONT-LICENSE-READING.txt"), "standalone pack retains font license notices")
	var game = load("res://scenes/prototypes/sishui_prototype.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	check(game.get_node("Camera") == root.get_camera_2d() and game.get_node("Camera").position == Vector2(480, 270), "standalone scene explicitly owns its camera")
	check(game.get_node("UI/Root/Header").scene_file_path == "res://scenes/ui/chapter_header.tscn" and game.get_node("UI/Root/Header/Title").text == "汜水关", "chapter instances the shared header")
	check(game.get_node("World/Table") is Sprite2D and game.get_node("World/Cup") is Node2D and game.get_node("World/Curtain/Left/Cloth") is Sprite2D, "furniture and curtain are independent authored nodes")
	check(not game.get_node("UI/Root/Header/Health/HP").visible, "tea encounter hides the unused health meter")
	check(game.get_node("World/Server").pose_index == 4 and game.get_node("World/Curtain/Guard1").visible == false, "opening conceals axe handle and ambush")
	check(game.get_node("UI/Root/Card/Body").get_theme_font("font").has_char("卞".unicode_at(0)) and game.get_node("UI/Root/Card/Body").get_theme_font("font").has_char("锤".unicode_at(0)), "prototype text has glyphs for new clue and weapon words")
	release(game)
	game.primary.pressed.emit()
	check(game.model.phase == "arrival" and game.get_node("Courtyard").visible, "real opening button starts exterior arrival")
	release(game)
	game.ui.get_node("Skip").pressed.emit()
	check(game.model.phase == "seated", "skip arrival lands at seated confirmation")
	release(game)
	game.primary.pressed.emit()
	check(game.model.phase == "search", "seated confirmation begins search")
	game.primary.pressed.emit()
	check(game.model.phase == "search", "opening button cannot double advance")
	for id in ["monk", "server", "cup"]:
		release(game)
		game.targets[id].pressed.emit()
		check(game.model.phase == "inspect" and game.model.inspected == id and not game.card.visible and game.ui.get_node("Observation").visible, "wired target opens " + id + " inspection")
		release(game)
		game._process(Session.INSPECT_SECONDS)
		check(game.ui.get_node("Observation/Close").disabled == false, "essential observation makes confirmation available")
		var remaining: float = game.model.search_left
		game._process(5.0)
		check(game.model.search_left == remaining, "reading a real clue card stops search time")
		game.ui.get_node("Observation/Close").pressed.emit()
		check(id in game.model.clues and game.release_required, "close records clue once and arms release protection")
		game.targets["cup"].pressed.emit()
		check(game.model.phase != "control", "card-closing click cannot pass through into cup counter")
	release(game)
	game._process(0.7)
	check(game.model.phase == "toast", "third clue leads to a fresh cup counter window")
	check(game.targets.cup.get_global_rect().get_center().is_equal_approx(game.get_node("World/Cup").position + Vector2(0, -3)), "cup interaction moves with its raised visual node")
	release(game)
	game.targets.cup.pressed.emit()
	release(game)
	game._process(1.0)
	var moved: Vector2 = game.get_node("World/Hero").position
	check(moved.x > game.homes.Hero.x and moved.x < game.get_node("World/HeroControl").position.x, "counter traverses authored room space rather than teleporting")
	if exercise_audio: game.get_node("Whoosh").play()
	game._toggle_pause()
	var frozen_clock: float = game.model.clock
	var frozen_pos: Vector2 = game.get_node("World/Hero").position
	release(game)
	game._process(5.0)
	check(game.model.clock == frozen_clock and game.get_node("World/Hero").position == frozen_pos, "pause stops staged motion")
	if exercise_audio: check(game.get_node("Whoosh").stream_paused, "pause suspends an actually playing independent audio channel")
	game._toggle_pause()
	game.get_node("Whoosh").stop()
	release(game)
	game._process(Session.CONTROL_SECONDS - 1.0)
	check(game.model.phase == "expose" and game.get_node("World/Hero").anchor("Hand").distance_to(game.get_node("World/BianXi").anchor("Hand")) < 0.01, "resume finishes cup control into curtain choice")
	release(game)
	game.targets.curtain.pressed.emit()
	release(game)
	game._process(Session.REVEAL_SECONDS)
	check(game.model.phase == "ready" and game.get_node("World/Curtain/Guard1").visible and game.get_node("World/Monk").position.x > game.homes.Monk.x + 300, "monk crosses behind table and reveals real hidden guards")
	check(game.get_node("World/Curtain/Left").scale.x < 0.31 and not game.card.visible, "curtain remains open at the hammer checkpoint")
	release(game)
	game._process(Session.READY_SECONDS)
	key(game, KEY_SPACE)
	check(not game.model.attempted and game.model.phase == "throw", "automatic hammer transition protects against a held key")
	release(game)
	game._process((Session.BLOCK_START + Session.BLOCK_END) / 2.0)
	key(game, KEY_K, true)
	check(not game.model.attempted, "keyboard repeat does not count as a block")
	key(game, KEY_K)
	release(game)
	game._process(0.10)
	check(game.model.victory_locked and game.get_node("World/Spark").visible, "K really blocks the rendered hammer with contact feedback")
	key(game, KEY_SPACE)
	check(game.model.phase == "victory", "multiple sources cannot change a locked victory")
	release(game)
	game._process(2.7)
	check(game.model.phase == "farewell", "successful parry leads to farewell before results")
	release(game)
	game.ui.get_node("Skip").pressed.emit()
	check(game.model.phase == "result" and game.primary.text == "再试一次", "actual scene reaches a replayable result")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.model.paused and game.pause_kind == "pause", "losing focus pauses the session")
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(game.model.paused and game.release_required, "returning focus requires explicit resume and new input")
	release(game)
	game._open_help()
	release(game)
	game._on_primary()
	check(game.model.paused and game.pause_kind == "pause", "closing help returns to pause rather than restarting time")
	game.queue_free()
	await process_frame
	# Give the audio thread time to release the playback exercised above.
	await create_timer(0.15).timeout
	print("SISHUI SCENE CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
