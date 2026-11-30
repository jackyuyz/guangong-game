extends SceneTree
## Isolated simulated input, real rendering; no player progress or audio capture.
const Session = preload("res://scripts/sishui_model.gd")
var game: Node
var output = ""
var samples: Array = []

func _initialize() -> void: call_deferred("run")
func capture() -> void:
	game._sync()
	await process_frame
	await RenderingServer.frame_post_draw
	var name = "frame-%04d.png" % samples.size()
	var status = root.get_texture().get_image().save_png(output.path_join(name))
	if status != OK: push_error("Capture failed: " + name)
	samples.append({"file":name,"phase":game.model.phase,"clock":game.model.clock})

func clip(phase: String) -> void:
	for i in 150:
		if game.model.phase != phase: return
		game.model.step(1.0 / 12.0)
		await capture()
	push_error("Unfinished capture phase: " + phase)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): output = arg.trim_prefix("--output=")
	if output.is_empty():
		push_error("Provide an isolated --output= directory")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(960, 540)
	game = load("res://scenes/prototypes/sishui_prototype.tscn").instantiate()
	game.focus_pause_enabled = false
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	await capture()
	game.model.begin()
	await clip("arrival")
	await clip("entering")
	await capture()
	game.model.observe()
	for id in Session.CLUE_IDS:
		game.model.inspect(id)
		game.model.step(Session.INSPECT_SECONDS)
		game.model.close_inspection()
	game.model.step(0.65)
	game.model.target("cup")
	game.model.step(Session.CONTROL_SECONDS)
	game.model.target("curtain")
	game.model.step(Session.REVEAL_SECONDS)
	game.model.step(Session.READY_SECONDS)
	game.model.step(2.0)
	game._sync()
	game.model.block()
	await clip("victory")
	await clip("farewell")
	await clip("departure")
	await capture()
	var index = FileAccess.open(output.path_join("index.json"), FileAccess.WRITE)
	index.store_string(JSON.stringify(samples, "\t"))
	index.close()
	print("CAPTURED STORY FRAMES: ", samples.size())
	game.queue_free()
	await process_frame
	quit()
