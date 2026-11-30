extends RefCounted
## Save-free prototype session. Presentation clocks also stop at pause boundaries.
const SEARCH_SECONDS = 45.0
const TOAST_SECONDS = 3.0
const EXPOSE_SECONDS = 5.0
const INSPECT_SECONDS = 2.2
const CONTROL_SECONDS = 3.0
const REVEAL_SECONDS = 2.3
const READY_SECONDS = 2.4
const APPROACH_START = 0.5
const APPROACH_END = 2.25
const MONK_ARRIVAL = 1.3
const CURTAIN_PULL = 1.55
const FIGHT_ARRIVAL = 1.7
const CHAIN_DRAW = 1.9
const CONTACT_TIME = 0.10
const HAMMER_RELEASE = 1.10
const BLOCK_START = 1.70
const BLOCK_END = 2.45
const CLUE_IDS = ["cup", "server", "monk"]
const ARRIVAL_PARK_SECONDS = 2.6
const ARRIVAL_APPROACH_START = 3.15
const ARRIVAL_DOOR_SECONDS = 4.85
const ARRIVAL_SECONDS = 5.2
const ENTRY_SECONDS = 3.2
const VICTORY_SECONDS = 2.6
const FAREWELL_SECONDS = 5.1
const DEPARTURE_SECONDS = 3.8

var phase = "intro"
var clock = 0.0
var elapsed = 0.0
var search_left = SEARCH_SECONDS
var clues: Array[String] = []
var inspected = ""
var paused = false
var attempted = false
var early = false
var victory_locked = false
var retries = 0
var failure_reason = ""
var checkpoint = "search"
var notice = ""
var notice_left = 0.0

func restart() -> void:
	elapsed = 0.0
	clues.clear()
	search_left = SEARCH_SECONDS
	inspected = ""
	paused = false
	attempted = false
	early = false
	victory_locked = false
	retries = 0
	failure_reason = ""
	checkpoint = "search"
	_transition("intro")

func begin() -> bool:
	if paused or phase != "intro": return false
	_transition("arrival")
	return true

func observe() -> bool:
	if paused or phase != "seated": return false
	_transition("search")
	return true

func cinematic() -> bool:
	return phase in ["arrival", "entering", "farewell", "departure"]

func skip_cinematic() -> bool:
	if paused: return false
	if phase in ["arrival", "entering"]:
		_transition("seated")
		return true
	if phase in ["farewell", "departure"] and victory_locked:
		_transition("result")
		return true
	return false

func inspect(id: String) -> bool:
	if paused or phase != "search": return false
	if id not in CLUE_IDS:
		message("厚帘后似有轻响，先观察席间的人。")
		return false
	inspected = id
	_transition("inspect")
	return true

func close_inspection() -> bool:
	if paused or phase != "inspect" or clock < INSPECT_SECONDS: return false
	if inspected not in clues: clues.append(inspected)
	inspected = ""
	if clues.size() == CLUE_IDS.size():
		checkpoint = "toast"
		_transition("toast_ready")
	else:
		_transition("search")
	return true

func target(id: String) -> bool:
	if paused or victory_locked: return false
	if phase == "search": return inspect(id)
	if phase == "toast":
		if id == "cup":
			_transition("control")
			return true
		message("且看他手中。")
	elif phase == "expose":
		if id == "curtain":
			_transition("reveal")
			return true
		message("暗号已止，伏兵藏在哪里？")
	return false

func prepare_throw() -> bool:
	if paused or phase != "ready": return false
	attempted = false
	early = false
	_transition("throw")
	return true

func block() -> bool:
	if paused or phase != "throw" or attempted or victory_locked: return false
	attempted = true
	if clock >= BLOCK_START and clock <= BLOCK_END:
		victory_locked = true
		_transition("victory")
		return true
	early = clock < BLOCK_START
	message("早了，等飞锤近身再出刀。" if early else "未能挡住飞锤。")
	return false

func retry() -> bool:
	if paused or phase != "failed": return false
	retries += 1
	failure_reason = ""
	attempted = false
	early = false
	victory_locked = false
	inspected = ""
	if checkpoint == "search":
		clues.clear()
		search_left = SEARCH_SECONDS
		_transition("search")
	elif checkpoint == "toast":
		_transition("toast_ready")
	else:
		_transition("ready")
	return true

func message(text: String) -> void:
	notice = text
	notice_left = 2.0

func _transition(next: String) -> void:
	phase = next
	clock = 0.0
	notice = ""
	notice_left = 0.0

func _fail(reason: String) -> void:
	if victory_locked or phase == "failed": return
	failure_reason = reason
	_transition("failed")

func step(delta: float) -> void:
	if paused or delta <= 0.0 or not is_finite(delta): return
	clock += delta
	elapsed += delta
	notice_left = maxf(0.0, notice_left - delta)
	match phase:
		"arrival":
			if clock >= ARRIVAL_SECONDS: _transition("entering")
		"entering":
			if clock >= ENTRY_SECONDS: _transition("seated")
		"search":
			search_left = maxf(0.0, search_left - delta)
			if search_left <= 0.0: _fail("未能在击盏前识破宴席。")
		"toast_ready":
			if clock >= 0.65: _transition("toast")
		"toast":
			if clock >= TOAST_SECONDS: _fail("未能阻止击盏，伏兵已动。")
		"control":
			if clock >= CONTROL_SECONDS: _transition("expose")
		"expose":
			if clock >= EXPOSE_SECONDS: _fail("未及揭穿伏兵，卞喜挣脱传令。")
		"reveal":
			if clock >= REVEAL_SECONDS:
				checkpoint = "ready"
				_transition("ready")
		"ready":
			if clock >= READY_SECONDS: prepare_throw()
		"throw":
			if clock > BLOCK_END:
				_fail("出刀过早，飞锤仍然袭来。" if early else "未能挡住流星锤。")
		"victory":
			if clock >= VICTORY_SECONDS: _transition("farewell")
		"farewell":
			if clock >= FAREWELL_SECONDS: _transition("departure")
		"departure":
			if clock >= DEPARTURE_SECONDS: _transition("result")

func revealed() -> bool:
	return phase in ["ready", "throw", "victory", "farewell", "departure", "result"] or (phase == "failed" and checkpoint == "ready")

func hint_target() -> String:
	if phase != "search": return ""
	var elapsed = SEARCH_SECONDS - search_left
	if elapsed < 20.0: return ""
	for id in ["server", "monk", "cup"]:
		if id not in clues: return id
	return ""
