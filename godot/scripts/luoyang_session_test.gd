extends SceneTree
const Chapter = preload("res://scripts/luoyang_chapter_model.gd")
const Pacing = preload("res://scripts/luoyang_pacing.gd")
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
	var patterns = {}
	var safe = true
	for seed_value in 64:
		var m = Chapter.new()
		m.start()
		m.obstacle_rng.seed = seed_value
		m._begin_play("chase")
		patterns[str(m.chase_rows)] = true
		var previous_open = [-1, 0, 1]
		for i in m.chase_rows.size():
			var row = m.chase_rows[i]
			var lanes: Array = row[1]
			safe = safe and row[0] == Pacing.ROWS[i][0] and lanes.size() == Pacing.ROWS[i][1].size() and lanes.size() <= 2
			for lane in lanes: safe = safe and lane in [-1, 0, 1] and lanes.count(lane) == 1
			var shared = false
			for lane in previous_open: shared = shared or lane not in lanes
			safe = safe and shared
			previous_open = [-1, 0, 1]
			for lane in lanes: previous_open.erase(lane)
	check(patterns.size() >= 60, "new runs vary their random lanes rather than repeating a fixed course")
	check(safe, "64 seeded courses retain authored warning times, row sizes and a shared opening between adjacent rows")
	for dt in [1.0 / 120.0, 1.0 / 15.0]:
		var m = Chapter.new()
		m.start()
		m._begin_play("chase")
		var layout = m.chase_rows.duplicate(true)
		m.step(1.3)
		check(m.hazards.is_empty(), "chase begins with a clear road at %d FPS" % roundi(1.0 / dt))
		m.step(0.2)
		check(not m.hazards.is_empty() and m.hazards[0].distance > m.gap + 30.0, "the first fresh row appears ahead of both horses after the opening grace period")
		m.pause()
		m.retry()
		check(m.hazards.is_empty() and m.chase_rows == layout and m.hp == 4 and m.elapsed == 0.0, "chase retry clears the road and retains this run's learnable random course")
		for remaining_hp in [1, 2, 3]:
			m.start()
			m._begin_play("chase")
			m.hp = remaining_hp
			m.hits = 4 - remaining_hp
			m.seconds = 41.0
			m._story("meng_strike")
			m.step(0.3)
			m.advance_story("meng_strike")
			m.step(0.3)
			m.advance_story("ambush")
			check(m.phase == "sprint" and m.hp == remaining_hp and m.checkpoint.hp == remaining_hp and m.hits == 4 - remaining_hp, "pursuit and arrow stages share %d remaining HP, including a skipped ambush" % remaining_hp)
			m.invulnerable = 0.0
			m._hit("arrow")
			check(m.hp == remaining_hp - 1, "the first arrow continues damaging the same health pool")
			if m.state == "story": m.step(1.0)
			else: m.pause()
			m.retry()
			check(m.phase == "sprint" and m.hp == remaining_hp and m.hits == 4 - remaining_hp and m.retries == 1 and m.seconds == 41.0, "arrow retry restores entry HP and successful pursuit statistics without healing that pursuit")
			m.next_spawn = INF
			m.elapsed = m.SPRINT_SECONDS - dt * 0.5
			m.step(dt)
			check(m.victory_locked and m.hp == remaining_hp, "gate victory does not heal before the ending")
			m.step(20.0)
			check(m.phase == "culture" and m.hp == 4 and m.hits == 4 - remaining_hp, "finishing the whole chapter restores health without erasing scored hits")
			m.finish_culture()
			m.start()
			check(m.hp == 4 and m.hazards.is_empty() and m.hits == 0, "a new challenge starts full and never inherits old hazards or HP")
	var game = load("res://scenes/levels/luoyang_chapter.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	game.model._begin_play("tutorial")
	game.model.step(1.1)
	game._sync_world()
	var old: Node2D = game.hazard_nodes.values()[0]
	check(old.visible, "tutorial barricade is a real visible node before the handoff")
	game.model.request_lane(-1)
	game.model.step(0.21)
	game.model.request_lane(1)
	game.model.step(0.21)
	game._sync_world()
	check(game.model.phase == "chase" and game.hazard_nodes.is_empty() and not old.visible and old.is_queued_for_deletion(), "tutorial barricade hides in the same frame as chase entry instead of lingering until deferred deletion")
	game.model.step(1.5)
	game._sync_world()
	var departing: Node2D = game.hazard_nodes.values()[0]
	game.model.pause()
	game._retry()
	check(game.hazard_nodes.is_empty() and not departing.visible, "retry also immediately hides every old obstacle")
	game.model._begin_play("sprint")
	game.model.hp = 2
	game._sync_world()
	check(game.get_node("UI/Header/Health/HP").value == 2, "the shared header shows the carried health in the arrow stage")
	game.queue_free()
	await process_frame
	var host = load("res://scenes/main.tscn").instantiate()
	host.save_path = "/private/tmp/guangong-shared-health-%d.cfg" % Time.get_ticks_usec()
	root.add_child(host)
	host.set_process(false)
	host.muted = true
	host.progress.mark_cleared("dongling", 2000)
	host.hp = 1
	host._return_to_map()
	host.journey.set_reduced_motion(true)
	host.journey._process(1.0)
	host.journey._release_pending = false
	host._enter_chapter("luoyang")
	var second = host.chapter_two
	second.set_process(false)
	check(second.model.hp == 4, "entering chapter two starts at its own full health instead of carrying chapter-one damage")
	second.model.hp = 2
	second.model.seconds = 66.0
	second.model.hits = 2
	second.model.victory_locked = true
	second.model._story("ending")
	second.model.step(20.0)
	second._handle_chapter_events()
	check(second.model.hp == 4 and host.progress.is_cleared("luoyang"), "the chapter ending heals and records a completed damaged run")
	host._leave_luoyang()
	await process_frame
	check(host.hp == 6 and host.state == "map", "returning after the clear restores the host's full health for the next chapter")
	if host.journey.can_enter("sishui"):
		host.journey._process(1.0)
		host.journey._release_pending = false
		host._enter_chapter("sishui")
		check(host.state == "chapter_three" and host.hp == 6 and host.chapter_three.model.phase == "intro" and host.chapter_three.model.search_left == 45.0, "chapter three begins fresh with no inherited damage or failed attempt state")
	host.queue_free()
	await process_frame
	await create_timer(0.2).timeout
	print("LUOYANG SESSION CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
