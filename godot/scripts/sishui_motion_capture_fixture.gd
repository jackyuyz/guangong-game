extends SceneTree
## Simulated input, real native rendering. Frames never read player progress.
const Session = preload("res://scripts/sishui_model.gd")
var game: Node
var output = ""
var frame_index = 0
func _initialize() -> void: call_deferred("run")
func capture() -> void:
	game._sync()
	await process_frame
	await RenderingServer.frame_post_draw
	var file = output.path_join("frame-%04d.png" % frame_index)
	var status = root.get_texture().get_image().save_png(file)
	if status != OK: push_error("Capture failed " + file)
	frame_index += 1
func clip(seconds: float) -> void:
	game._sync()
	var count = ceili(seconds * 24)
	for i in count:
		game.model.step(minf(1.0 / 24, seconds - i / 24.0))
		await capture()
func run() -> void:
	output = ProjectSettings.globalize_path("res://../builds/previews/sishui-stride/frames")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(960, 540)
	game = load("res://scenes/prototypes/sishui_prototype.tscn").instantiate()
	game.focus_pause_enabled = false
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	game.model.begin(); game.model.skip_cinematic(); game.model.observe()
	await capture()
	for id in Session.CLUE_IDS:
		game.model.inspect(id)
		game._sync()
		game.model.step(Session.INSPECT_SECONDS)
		game.model.close_inspection()
	game.model.step(0.65)
	game.model.target("cup")
	await clip(Session.CONTROL_SECONDS)
	game.model.step(0.001)
	game.model.target("curtain")
	await clip(Session.REVEAL_SECONDS)
	game.model.step(0.001)
	await clip(Session.READY_SECONDS)
	game.model.step(0.001)
	await clip((Session.BLOCK_START + Session.BLOCK_END) / 2.0)
	game.model.block()
	await clip(2.6)
	print("CAPTURED MOTION FRAMES: ", frame_index)
	game.queue_free()
	await process_frame
	quit()
