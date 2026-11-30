extends SceneTree
const Session = preload("res://scripts/sishui_model.gd")
var checks = 0
var failures = 0
var cues: Array[String] = []

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func release(g: Node) -> void:
	g.input_guard = 0
	g.release_required = false

func tick(g: Node, delta: float) -> void:
	g.model.step(delta)
	g._sync()

func run() -> void:
	var g = load("res://scenes/prototypes/sishui_prototype.tscn").instantiate()
	g.focus_pause_enabled = false
	root.add_child(g)
	g.set_process(false)
	g.muted = true
	var hero = g.get_node("World/Hero")
	var monk = g.get_node("World/Monk")
	var server = g.get_node("World/Server")
	var bian = g.get_node("World/BianXi")
	for actor in [hero, monk, server, bian]:
		var textures = {}
		for frame in actor.walk_frames: textures[frame.region] = true
		check(actor.walk_frames.size() == 8 and textures.size() == 8, actor.name + " has eight independently authored gait slices")
	g.model.begin(); g.model.skip_cinematic(); g.model.observe()
	for id in Session.CLUE_IDS:
		g.model.inspect(id)
		tick(g, Session.INSPECT_SECONDS)
		g.model.close_inspection()
	tick(g, 0.65)
	g.model.target("cup")
	g._sync()
	tick(g, Session.APPROACH_START)
	tick(g, 0.03)
	check(hero.get_node("Previous").visible and hero.get_node("Sprite").modulate.a > 0 and hero.get_node("Sprite").modulate.a < 1, "standing-to-walking has a short pose transition")
	g.model.paused = true
	var frozen = [g.model.elapsed, hero.position, hero.walk_index, hero.get_node("Sprite").modulate.a, g.get_node("Camera").position, g.get_node("Camera").zoom]
	tick(g, 3.0)
	check(frozen == [g.model.elapsed, hero.position, hero.walk_index, hero.get_node("Sprite").modulate.a, g.get_node("Camera").position, g.get_node("Camera").zoom], "pause freezes gait phase, root, blend and camera together")
	g.model.paused = false
	var seen = {}
	var contacts = 0
	var previous_frame = -1
	var crowns: Array[float] = []
	var last_pos: Vector2 = hero.position
	var max_jump = 0.0
	while g.model.phase == "control" and g.model.clock < Session.APPROACH_END - 0.03:
		tick(g, 0.02)
		if hero.walk_index >= 0:
			seen[hero.walk_index] = true
			if hero.walk_index != previous_frame and hero.walk_index in [0, 4]: contacts += 1
			previous_frame = hero.walk_index
			var frame: AtlasTexture = hero.walk_frames[hero.walk_index]
			crowns.append((Vector2(frame.get_meta("crown")) - Vector2(frame.get_meta("pivot"))).y * hero.get_node("Sprite").scale.y)
		max_jump = maxf(max_jump, hero.position.distance_to(last_pos))
		last_pos = hero.position
	check(seen.size() == 6 and not seen.has(3) and not seen.has(7), "approach uses six grounded gait frames and excludes the two high-knee poses")
	check(contacts >= 3 and contacts <= 4, "table approach takes three or four deliberate steps instead of repeated shuffling")
	check(crowns.max() - crowns.min() < 0.1, "grounded gait keeps Guan Yu's crown height steady relative to his moving root")
	check(max_jump < 14.0, "faster curved approach remains continuous at twenty millisecond samples")
	tick(g, Session.CONTROL_SECONDS - g.model.clock)
	check(g.model.phase == "expose" and hero.anchor("Hand").distance_to(bian.anchor("Hand")) < 0.01, "walk lands into the exact paired wrist pose")
	check(not hero.get_node("Previous").visible and Session.CONTROL_SECONDS - Session.APPROACH_END >= 0.5, "wrist contact plants a clean silhouette with a readable hold")
	g.model.target("curtain")
	g._sync()
	tick(g, 0.45)
	var first: int = monk.walk_index
	tick(g, 0.25)
	check(monk.walk_index >= 0 and monk.walk_index != first and server.walk_index >= 0, "monk approaches and server backs away with visible gait changes")
	tick(g, Session.MONK_ARRIVAL - g.model.clock)
	check(monk.position.distance_to(g.get_node("World/MonkReveal").position) < 0.1 and monk.walk_index == -1, "monk plants feet before reaching for cloth")
	check(g.get_node("World/Curtain/Left").scale.x > 0.99, "curtain does not start opening before the monk arrives")
	var monk_before = monk.position
	tick(g, 0.12)
	check(monk.position == monk_before and monk.walk_index == -1 and g.get_node("World/Curtain/Left").scale.x > 0.99 and not monk.get_node("Previous").visible, "monk visibly stops and plants before the separate curtain pull")
	tick(g, Session.REVEAL_SECONDS - g.model.clock)
	tick(g, 0.7)
	check(bian.walk_index >= 0 and hero.walk_index >= 0, "both sides visibly step out of the restraint")
	var directions = {}
	while g.model.phase == "ready":
		directions[hero.get_node("Sprite").scale.x < 0] = true
		tick(g, 0.04)
	check(directions.size() == 2 and hero.position.distance_to(g.get_node("World/HeroFight").position) < 0.1, "return route turns around the table and lands at its editable fighting marker")
	check(g.get_node("ChainSound").stream.get_length() <= 1.3 and g.get_node("ClangSound").stream.get_length() <= 1.65, "dedicated chain and impact clips have bounded natural tails")
	check(g.get_node("ChainSound").playback_type == 1 and g.get_node("ClangSound").playback_type == 1, "metal recordings explicitly use web-compatible stream playback")
	if "--audio-check" in OS.get_cmdline_user_args():
		g.foley_played.connect(func(cue: String): cues.append(cue))
		g.model.phase = "ready"
		g.model.clock = Session.CHAIN_DRAW - 0.04
		g.last_phase = "ready"
		g.last_clock = g.model.clock
		g.muted = false
		release(g)
		g._process(0.05)
		check(cues == ["chain_draw"] and g.get_node("ChainSound").playing, "actual chain recording starts on the draw motion")
		g._toggle_pause()
		await create_timer(0.08).timeout
		var pos: float = g.get_node("ChainSound").get_playback_position()
		await create_timer(0.12).timeout
		check(g.get_node("ChainSound").stream_paused and absf(pos - g.get_node("ChainSound").get_playback_position()) < 0.02, "pause suspends the real chain playback position")
		g._toggle_pause()
		await create_timer(0.08).timeout
		check(not g.get_node("ChainSound").stream_paused and g.get_node("ChainSound").get_playback_position() > pos, "resume continues the chain without restarting the cue")
		g._toggle_sound()
		check(not g.get_node("ChainSound").playing and not g.get_node("ClangSound").playing, "mute stops both dedicated metal channels")
		g._toggle_sound()
		g.model.prepare_throw()
		g.last_phase = "throw"
		g.model.clock = 0.2
		g.last_clock = 0.2
		release(g)
		g._block()
		check(g.model.early and not cues.has("clang_contact"), "early input does not falsely play a successful parry")
		g.model.clock = Session.HAMMER_RELEASE - 0.01
		g.last_clock = g.model.clock
		release(g)
		g._process(0.02)
		check(cues.count("chain_throw") == 1 and g.get_node("ChainSound").playing and g.get_node("Whoosh").playing, "release plays one chain flick alongside the existing air whoosh")
		g._process(0.02)
		check(cues.count("chain_throw") == 1, "subsequent flight frames cannot repeat the release sound")
		g.model.step(Session.BLOCK_END)
		g._enter_phase()
		g.model.retry()
		g.model.prepare_throw()
		g._enter_phase()
		g.model.step((Session.BLOCK_START + Session.BLOCK_END) / 2.0)
		release(g)
		g._block()
		release(g)
		g._process(Session.CONTACT_TIME - 0.01)
		check(not cues.has("clang_contact"), "impact waits for actual blade contact rather than key press")
		g._process(0.02)
		check(cues.count("clang_contact") == 1 and g.get_node("ClangSound").playing, "contact starts one real metal impact")
		g._process(0.02)
		g._toggle_pause()
		release(g)
		g._process(1.0)
		check(cues.count("clang_contact") == 1 and g.get_node("ClangSound").stream_paused, "contact tail pauses and cannot retrigger during repeated sync")
		g._toggle_pause()
		g._toggle_sound()
	g.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	print("SISHUI MOTION CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
