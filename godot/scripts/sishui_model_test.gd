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

func discover(m: RefCounted, id: String) -> void:
	m.inspect(id)
	m.step(Session.INSPECT_SECONDS)
	m.close_inspection()

func to_toast(m: RefCounted) -> void:
	start_search(m)
	for id in Session.CLUE_IDS: discover(m, id)
	m.step(0.65)

func to_ready(m: RefCounted) -> void:
	to_toast(m)
	m.target("cup")
	m.step(Session.CONTROL_SECONDS)
	m.target("curtain")
	m.step(Session.REVEAL_SECONDS)

func run() -> void:
	for order in [["cup", "server", "monk"], ["cup", "monk", "server"], ["server", "cup", "monk"], ["server", "monk", "cup"], ["monk", "cup", "server"], ["monk", "server", "cup"]]:
		var m = Session.new()
		start_search(m)
		for id in order: discover(m, id)
		check(m.phase == "toast_ready" and m.clues.size() == 3, "all three clues work in order " + str(order))
		m.step(0.65)
		check(m.target("cup") and m.phase == "control", "clue order reaches a real cup counter")
		m.step(Session.CONTROL_SECONDS)
		check(m.target("curtain"), "curtain opens only after controlling cup")
		m.step(Session.REVEAL_SECONDS)
		m.prepare_throw()
		m.step((Session.BLOCK_START + Session.BLOCK_END) / 2.0)
		check(m.block() and m.victory_locked, "complete route blocks the hammer")
		m.step(Session.VICTORY_SECONDS)
		m.skip_cinematic()
		check(m.phase == "result", "complete route reaches results")
	var m = Session.new()
	check(not m.inspect("cup") and not m.prepare_throw() and not m.block(), "opening rejects all gameplay")
	start_search(m)
	check(not m.target("curtain") and m.clues.is_empty() and m.phase == "search", "early curtain inspection cannot skip clue gates")
	m.inspect("cup")
	check(not m.close_inspection(), "essential clue action must finish before closing")
	var remaining: float = m.search_left
	m.step(20.0)
	check(m.search_left == remaining and m.phase == "inspect", "reading and clue animation freeze the search timer")
	m.close_inspection()
	discover(m, "cup")
	check(m.clues.size() == 1 and m.phase == "search", "repeat inspection does not duplicate clue progress")
	m.step(Session.SEARCH_SECONDS)
	check(m.phase == "failed" and m.checkpoint == "search", "search timeout has a finite failure")
	m.retry()
	check(m.clues.is_empty() and m.search_left == 45.0 and m.retries == 1, "search retry restores forty-five seconds, clean objects and retries")
	m.restart()
	to_toast(m)
	check(not m.target("curtain") and m.phase == "toast", "wrong counter target does not reveal ambush")
	m.step(3.0)
	check(m.phase == "failed" and m.failure_reason.contains("击盏"), "missed cup signal explains failure")
	m.retry()
	check(m.phase == "toast_ready" and m.clues.size() == 3 and m.retries == 1, "cup failure preserves collected clues")
	m.step(0.65)
	m.target("cup")
	check(not m.target("curtain") and not m.target("cup") and m.phase == "control", "double clicks cannot advance through controlled movement")
	m.step(Session.CONTROL_SECONDS)
	check(not m.target("cup") and m.phase == "expose", "repeat cup input does not restart or complete reveal")
	m.step(Session.EXPOSE_SECONDS)
	check(m.phase == "failed" and m.checkpoint == "toast", "missed curtain returns to the counter checkpoint")
	m.retry()
	m.step(0.65)
	m.target("cup")
	m.step(Session.CONTROL_SECONDS)
	m.target("curtain")
	m.step(Session.REVEAL_SECONDS)
	check(m.phase == "ready" and m.revealed(), "actual reveal establishes the hammer checkpoint")
	m.prepare_throw()
	m.step(0.2)
	check(not m.block() and m.attempted and m.early, "early block consumes the round's single attempt")
	m.step(1.3)
	check(not m.block() and not m.victory_locked, "spamming after early block cannot recover that throw")
	m.step(Session.BLOCK_END)
	m.retry()
	check(m.phase == "ready" and m.revealed() and not m.attempted and not m.early and m.clues.size() == 3 and m.retries == 3, "hammer retry clears old input and keeps ambush revealed")
	m.prepare_throw()
	m.step(Session.BLOCK_END + 0.01)
	check(m.phase == "failed" and not m.victory_locked, "unanswered hammer fails once")
	for boundary in [Session.BLOCK_START, Session.BLOCK_END]:
		m.restart()
		to_ready(m)
		m.prepare_throw()
		m.step(boundary)
		check(m.block(), "inclusive timing edge accepts block at " + str(boundary))
		check(not m.block() and not m.target("cup") and not m.retry(), "victory locks out duplicate or late hostile transitions")
		m.step(10.0)
		m.skip_cinematic()
		check(m.phase == "result" and m.victory_locked, "late timeout cannot overwrite success")
	for selected in ["search", "inspect", "toast_ready", "toast", "control", "expose", "reveal", "ready", "throw", "victory"]:
		m.restart()
		start_search(m)
		if selected == "inspect": m.inspect("monk")
		elif selected not in ["search"]:
			for id in Session.CLUE_IDS: discover(m, id)
			if selected != "toast_ready": m.step(0.65)
			if selected in ["control", "expose", "reveal", "ready", "throw", "victory"]: m.target("cup")
			if selected in ["expose", "reveal", "ready", "throw", "victory"]: m.step(Session.CONTROL_SECONDS)
			if selected in ["reveal", "ready", "throw", "victory"]: m.target("curtain")
			if selected in ["ready", "throw", "victory"]: m.step(Session.REVEAL_SECONDS)
			if selected in ["throw", "victory"]: m.prepare_throw()
			if selected == "victory":
				m.step((Session.BLOCK_START + Session.BLOCK_END) / 2.0)
				m.block()
		var before = [m.phase, m.clock, m.search_left, m.clues.duplicate(), m.attempted, m.retries]
		m.paused = true
		m.step(20)
		m.target("cup")
		m.close_inspection()
		m.prepare_throw()
		m.block()
		m.retry()
		check(before == [m.phase, m.clock, m.search_left, m.clues, m.attempted, m.retries] and m.phase == selected, "pause freezes time and all actions in " + selected)
		m.paused = false
		m.step(0.1)
		check(m.clock > before[1] or m.phase != before[0], "resume advances from the same " + selected + " phase")
	print("SISHUI MODEL CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)

func start_search(m) -> void:
	m.begin()
	m.skip_cinematic()
	m.observe()
