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

func release(g) -> void:
	g.input_guard = 0.0
	g.release_required = false

func advance(g, seconds: float) -> void:
	release(g)
	g._process(seconds)

func win(g) -> void:
	g.model.restart()
	g.model.begin()
	g.model.skip_cinematic()
	g.model.observe()
	for id in Session.CLUE_IDS:
		g.model.inspect(id)
		g.model.step(Session.INSPECT_SECONDS)
		g.model.close_inspection()
	g.model.step(0.65)
	g.model.target("cup")
	g.model.step(Session.CONTROL_SECONDS)
	g.model.target("curtain")
	g.model.step(Session.REVEAL_SECONDS)
	g.model.step(Session.READY_SECONDS)
	g.model.step(2.0)
	g._enter_phase()
	g._sync()
	g.model.block()
	g._enter_phase()
	g._sync()

func run() -> void:
	var g = load("res://scenes/prototypes/sishui_prototype.tscn").instantiate()
	g.focus_pause_enabled = false
	root.add_child(g)
	g.set_process(false)
	g.muted = true
	var court = g.get_node("Courtyard")
	var world = g.get_node("World")
	check(court.visible and not world.visible and not g.get_node("Room").visible, "first frame establishes temple exterior instead of seating the player in the room")
	check(not g.ui.get_node("Clue1").visible and not g.get_node("Heartbeat").observing, "arrival hides investigation UI and suspense heartbeat")
	check(g.primary.text == "赴宴" and not g.model.observe() and not g.model.skip_cinematic(), "opening has one deliberate arrival action and cannot start search or skip into victory")
	for actor in [court.get_node("Hero"), court.get_node("BianXi"), court.get_node("Monk"), world.get_node("Hero"), world.get_node("Monk")]:
		check(actor.story_frames.size() == 8, actor.get_path().get_concatenated_names() + " has real dedicated story poses")
	release(g)
	g._on_primary()
	advance(g, 0.8)
	check(g.model.phase == "arrival" and court.get_node("Carriage").position.x > court.get_node("CartStart").position.x and court.get_node("Hero").position.x > court.get_node("HeroStart").position.x, "carriage and Guan Yu visibly approach the welcoming host")
	var escort_offset: Vector2 = court.get_node("HeroStart").position - court.get_node("CartStart").position
	check((court.get_node("Hero").position - court.get_node("Carriage").position).distance_to(escort_offset) < 0.1, "arrival keeps Guan Yu alongside the carriage with matching progress")
	var frozen = [g.model.elapsed, court.get_node("Hero").position, court.get_node("Hero").walk_index, court.get_node("Carriage").position, court.get_node("Carriage").pose_index]
	g._toggle_pause()
	advance(g, 4.0)
	check(frozen == [g.model.elapsed, court.get_node("Hero").position, court.get_node("Hero").walk_index, court.get_node("Carriage").position, court.get_node("Carriage").pose_index] and not g.ui.get_node("Skip").visible, "pause freezes arrival movement, gait, cart frames and skip input")
	g._toggle_pause()
	advance(g, Session.ARRIVAL_PARK_SECONDS - g.model.clock + 0.001)
	check(court.get_node("Carriage").position.is_equal_approx(court.get_node("CartPark").position) and court.get_node("Hero").position.is_equal_approx(court.get_node("EscortStart").position), "both arrive at their shared courtyard landing before Guan Yu approaches the door")
	advance(g, 0.25)
	check(court.get_node("Carriage").position.x > 300 and court.get_node("Carriage").position.x < 500 and court.get_node("Carriage").scale.is_equal_approx(Vector2(1.65, 1.65)) and not court.hooves_moving(g.model) and court.get_node("Hero").position.is_equal_approx(court.get_node("EscortStart").position), "larger carriage and hero pause together in the central courtyard with horse audio stopped")
	advance(g, Session.ARRIVAL_SECONDS - g.model.clock + 0.001)
	check(g.model.phase == "entering" and world.visible and not court.visible and g.ui.get_node("Transition").color.a > 0.99, "doorway transition changes scenes under a complete fade")
	g._toggle_pause()
	check(g.card.visible and g.ui.get_node("Transition").z_index <= g.card.z_index and g.ui.get_node("Transition").get_index() < g.card.get_index(), "transition black frame cannot cover the pause card or its continue button")
	g._toggle_pause()
	advance(g, 1.0)
	check(world.get_node("Hero").position.x > world.get_node("RoomEntrance").position.x and world.get_node("Hero").walk_index >= 0, "Guan Yu enters along the room entrance marker rather than appearing seated")
	advance(g, 1.15)
	check(world.get_node("Hero").clip.begins_with("story-1"), "entry includes an authored lowering-to-chair pose")
	advance(g, Session.ENTRY_SECONDS - g.model.clock + 0.001)
	check(g.model.phase == "seated" and g.model.search_left == 45.0 and not g.get_node("Heartbeat").observing, "seating preserves forty-five seconds without starting search or heartbeat")
	check(g.primary.text == "开始观察" and world.get_node("LeaningBlade").visible and not world.get_node("CarriedBlade").visible, "blade is placed beside the chair before the observation prompt")
	g._on_target("cup")
	check(g.model.phase == "seated" and g.model.clues.is_empty(), "entry completion cannot leak a held click into investigation")
	release(g)
	g._on_primary()
	check(g.model.phase == "search" and g.get_node("Heartbeat").observing and g.ui.get_node("Clue1").visible, "only explicit observation confirmation reveals investigation UI and heartbeat")
	win(g)
	advance(g, Session.VICTORY_SECONDS)
	check(g.model.phase == "farewell" and g.model.victory_locked and not g.card.visible, "successful parry locks victory before starting farewell instead of an immediate result card")
	advance(g, 2.5)
	check(world.get_node("Hero").clip.begins_with("story-6") and world.get_node("Monk").clip.begins_with("story-5-true"), "Guan Yu bows with fist-and-palm salute while Pu Jing returns a facing bow")
	check(world.get_node("LeaningBlade").visible and not world.get_node("CarriedBlade").visible, "Guan Yu sets down his weapon to salute rather than bowing through a floating blade")
	var salute = [world.get_node("Hero").position, world.get_node("Hero").clip, world.get_node("Monk").clip, g.model.clock]
	g._toggle_pause()
	advance(g, 3.0)
	check(salute == [world.get_node("Hero").position, world.get_node("Hero").clip, world.get_node("Monk").clip, g.model.clock], "pause preserves both farewell gestures and the cinematic clock")
	g._toggle_pause()
	advance(g, 1.5)
	check(world.get_node("Hero").position.x < world.get_node("HeroFarewell").position.x and world.get_node("CarriedBlade").visible, "Guan Yu takes his blade and walks back out after thanking Pu Jing")
	advance(g, Session.FAREWELL_SECONDS - g.model.clock + 0.001)
	check(g.model.phase == "departure" and court.visible and not world.visible, "exit returns to the same exterior under the transition")
	advance(g, 2.4)
	check(court.get_node("Carriage").position.x > court.get_node("CartPark").position.x and court.get_node("Hero").position.x > court.get_node("EscortStart").position.x, "Guan Yu escorts the departing carriage while Pu Jing remains by the door")
	advance(g, Session.DEPARTURE_SECONDS - g.model.clock + 0.001)
	check(g.model.phase == "result" and g.card.visible and court.visible and not g.ui.get_node("Skip").visible, "results appear only after the party has left the courtyard")
	release(g)
	g._on_primary()
	check(g.model.phase == "intro" and court.visible and not world.visible and not g.get_node("Hooves").playing, "replay resets to a silent exterior without leaving props or cutscene motion behind")
	release(g)
	g._on_primary()
	advance(g, 0.5)
	release(g)
	g._skip_cinematic()
	check(g.model.phase == "seated" and g.model.search_left == 45.0 and not g.model.victory_locked, "skip opening lands at ready-to-observe, preserving a full forty-five seconds")
	g._on_primary()
	check(g.model.phase == "seated", "skip button cannot also start observation in the same input")
	win(g)
	advance(g, Session.VICTORY_SECONDS)
	release(g)
	g._skip_cinematic()
	check(g.model.phase == "result" and g.model.victory_locked and not g.model.skip_cinematic() and not g.get_node("Hooves").playing, "skip farewell settles one existing victory and cannot duplicate it or leave travel audio")
	for selected in ["arrival", "entering", "seated", "farewell", "departure"]:
		var m = Session.new()
		m.phase = selected
		m.paused = true
		var before = [m.phase, m.clock, m.search_left]
		m.step(99)
		check(before == [m.phase, m.clock, m.search_left] and not m.skip_cinematic() and not m.begin() and not m.observe(), "paused " + selected + " rejects timers, skip and confirmation")
	if "--audio-check" in OS.get_cmdline_user_args():
		g.model.restart()
		g.model.begin()
		g.model.step(0.4)
		g.muted = false
		g._sync()
		check(g.get_node("Hooves").playing and g.get_node("Hooves").playback_type == 1, "moving exterior carriage plays the existing horse recording through web-compatible Stream")
		await create_timer(0.08).timeout
		g._toggle_pause()
		await create_timer(0.04).timeout
		var position: float = g.get_node("Hooves").get_playback_position()
		await create_timer(0.10).timeout
		check(g.get_node("Hooves").stream_paused and absf(position - g.get_node("Hooves").get_playback_position()) < 0.02, "real horse recording stays at its playback position during cinematic pause")
		g._toggle_pause()
		await create_timer(0.08).timeout
		check(g.get_node("Hooves").get_playback_position() > position, "travel audio resumes rather than starting again")
		g._toggle_sound()
		check(not g.get_node("Hooves").playing, "mute silences travel audio during an active arrival")
	g.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	print("SISHUI STORY CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
