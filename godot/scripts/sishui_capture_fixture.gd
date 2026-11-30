extends SceneTree
const Session = preload("res://scripts/sishui_model.gd")
## Native renderer captures; these do not count as manual playthroughs.
var game: Node
var output = ""

func _initialize() -> void: call_deferred("run")

func capture(name: String) -> void:
	game._sync()
	await process_frame
	await RenderingServer.frame_post_draw
	var status = root.get_texture().get_image().save_png(output.path_join(name + ".png"))
	if status != OK: push_error("Capture failed: " + name)
	print("CAPTURE: ", name)

func run() -> void:
	output = ProjectSettings.globalize_path("res://../builds/previews/sishui-polish")
	DirAccess.make_dir_recursive_absolute(output)
	game = load("res://scenes/prototypes/sishui_prototype.tscn").instantiate()
	game.focus_pause_enabled = false
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	game.model.begin(); game.model.skip_cinematic(); game.model.observe()
	await capture("search")
	game.model.inspect("cup")
	game.model.step(1.1)
	await capture("clue-cup")
	game.model.step(Session.INSPECT_SECONDS)
	game.model.close_inspection()
	for id in ["server", "monk"]:
		game.model.inspect(id)
		game.model.step(Session.INSPECT_SECONDS)
		await capture("clue-" + id)
		game.model.close_inspection()
	game.model.step(0.65)
	game.model.step(0.8)
	await capture("toast")
	game.model.target("cup")
	game.model.step(1.0)
	await capture("control-moving")
	game.model.step(Session.CONTROL_SECONDS - 1.0)
	await capture("expose")
	game.model.target("curtain")
	game.model.step(1.2)
	await capture("reveal-moving")
	game.model.step(Session.REVEAL_SECONDS - 1.2)
	await capture("hammer-ready")
	game.model.prepare_throw()
	game.model.step((Session.BLOCK_START + Session.BLOCK_END) / 2.0)
	await capture("hammer-window")
	game.model.block()
	game.model.step(0.10)
	await capture("block-contact")
	game.model.step(2.7)
	game.model.step(Session.FAREWELL_SECONDS)
	game.model.step(Session.DEPARTURE_SECONDS)
	await capture("result")
	game.queue_free()
	await process_frame
	quit()
