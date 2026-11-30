extends Node2D
## Standalone local prototype: never loads ProgressStore or writes user://.
signal foley_played(cue: String)

const Session = preload("res://scripts/sishui_model.gd")
const CLUE_TITLES = {"cup": "杯盏暗号", "server": "衣下藏兵", "monk": "普净示警"}
const CLUE_TEXT = {
	"cup": "他一提茶盏，端茶人便停步等候。\n莫非以击盏传令？",
	"server": "衣摆掀起，腰间露出半截斧柄。\n奉茶的人，竟然藏着兵器。",
	"monk": "普净暗示戒刀，望向轻动的帘脚。\n伏兵，恐怕就在帘后。",
}

var model = Session.new()
var input_guard = 0.25
var release_required = true
var muted = false
var pause_kind = ""
var window_active = true
var focus_pause_enabled = true
var last_phase = "intro"
var last_clock = 0.0
var homes: Dictionary = {}
var targets: Dictionary = {}
var focus_id = ""

@onready var ui: Control = $UI/Root
@onready var card: Control = $UI/Root/Card
@onready var primary: Button = $UI/Root/Card/Primary
@onready var secondary: Button = $UI/Root/Card/Secondary

func _ready() -> void:
	$Camera.make_current()
	$Camera.force_update_scroll()
	for name in ["Hero", "BianXi", "Monk", "Server", "Cup"]:
		homes[name] = get_node("World/" + name).position
	homes["curtain_left"] = $World/Curtain/Left.position
	homes["curtain_right"] = $World/Curtain/Right.position
	targets = {"cup": $World/Cup/CupTarget, "server": $World/Server/ServerTarget,
		"monk": $World/Monk/MonkTarget, "curtain": $World/Curtain/CurtainTarget}
	for id in targets:
		targets[id].pressed.connect(_on_target.bind(id))
		targets[id].focus_entered.connect(_focused.bind(id))
	primary.pressed.connect(_on_primary)
	ui.get_node("Observation/Close").pressed.connect(_on_primary)
	secondary.pressed.connect(_restart)
	ui.get_node("Block").pressed.connect(_block)
	ui.get_node("Skip").pressed.connect(_skip_cinematic)
	ui.get_node("Header/Pause").pressed.connect(_toggle_pause)
	ui.get_node("Header/Help").pressed.connect(_open_help)
	ui.get_node("Header/Mute").pressed.connect(_toggle_sound)
	for i in 3:
		ui.get_node("Clue%d" % (i + 1)).pressed.connect(_on_target.bind(Session.CLUE_IDS[i]))
	_sync()

func _protect() -> void:
	input_guard = 0.25
	release_required = true
	focus_id = ""
	get_viewport().gui_release_focus()

func _released() -> bool:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): return false
	for key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_K, KEY_TAB]:
		if Input.is_physical_key_pressed(key): return false
	return true

func _can_act() -> bool:
	return window_active and input_guard <= 0.0 and not release_required

func _process(delta: float) -> void:
	if window_active:
		input_guard = maxf(0.0, input_guard - delta)
		if release_required and _released(): release_required = false
	var automatic: bool = model.cinematic() or model.phase in ["control", "reveal", "ready", "victory", "toast_ready"]
	if window_active and (_can_act() or automatic): model.step(delta)
	_enter_phase()
	if model.phase == "throw" and last_clock < Session.HAMMER_RELEASE and model.clock >= Session.HAMMER_RELEASE:
		if not muted:
			$Whoosh.play()
			$ChainSound.pitch_scale = 1.12
			_play_foley($ChainSound, "chain_throw")
	if model.phase == "ready" and last_clock < Session.CHAIN_DRAW and model.clock >= Session.CHAIN_DRAW and not muted:
		$ChainSound.pitch_scale = 1.0
		_play_foley($ChainSound, "chain_draw")
	if model.phase == "victory" and last_clock < Session.CONTACT_TIME and model.clock >= Session.CONTACT_TIME and not muted:
		_play_foley($ClangSound, "clang_contact")
	last_clock = model.clock
	_sync()
	$Heartbeat.advance(delta)

func _enter_phase() -> void:
	if last_phase == model.phase: return
	last_phase = model.phase
	last_clock = 0.0
	_protect()
	if model.phase in ["inspect", "expose"] and not muted:
		$Confirm.play()
	if model.phase in ["failed", "result", "victory"]:
		$Whoosh.stop()
	if model.phase in ["failed", "result"]:
		$ChainSound.stop()
		$ClangSound.stop()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key = event.physical_keycode if event.physical_keycode else event.keycode
	if key == KEY_M:
		_toggle_sound()
	elif key in [KEY_ESCAPE, KEY_P]:
		_toggle_pause()
	elif key == KEY_F1:
		_open_help()
	elif key == KEY_TAB and model.phase in ["search", "toast", "expose"] and not model.paused and _can_act():
		_cycle_focus(-1 if event.shift_pressed else 1)
	elif key in [KEY_ENTER, KEY_KP_ENTER] and _can_act():
		if model.cinematic(): _skip_cinematic()
		elif card.visible or model.phase == "inspect": _on_primary()
		elif not focus_id.is_empty(): _on_target(focus_id)
	elif key in [KEY_SPACE, KEY_K]:
		_block()
	else:
		if key not in [KEY_A, KEY_D, KEY_J, KEY_L, KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_ENTER, KEY_KP_ENTER]: return
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if not focus_pause_enabled: return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		window_active = false
		if is_node_ready():
			model.paused = true
			pause_kind = "pause"
			_pause_audio()
			_sync()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		window_active = true
		if is_node_ready(): _protect()

func _focused(id: String) -> void:
	focus_id = id

func _cycle_focus(direction: int) -> void:
	var ids = targets.keys()
	var index = ids.find(focus_id)
	if index < 0: index = -1 if direction > 0 else 0
	focus_id = ids[posmod(index + direction, ids.size())]
	targets[focus_id].grab_focus()

func _on_target(id: String) -> void:
	if not _can_act() or model.paused: return
	model.target(id)
	_enter_phase()
	_sync()

func _on_primary() -> void:
	if not _can_act(): return
	if model.paused:
		if pause_kind == "help": pause_kind = "pause"
		else:
			pause_kind = ""
			model.paused = false
		_pause_audio()
		_protect()
	else:
		match model.phase:
			"intro": model.begin()
			"seated": model.observe()
			"inspect": model.close_inspection()
			"ready": model.prepare_throw()
			"failed": model.retry()
			"result": model.restart()
		_enter_phase()
	_sync()

func _restart() -> void:
	if not _can_act(): return
	model.restart()
	pause_kind = ""
	$Confirm.stop()
	$Whoosh.stop()
	$ChainSound.stop()
	$ClangSound.stop()
	$Hooves.stop()
	$Footsteps.stop()
	_pause_audio()
	_enter_phase()
	_protect()
	_sync()

func _block() -> void:
	if not _can_act() or model.paused: return
	model.block()
	_enter_phase()
	_sync()

func _skip_cinematic() -> void:
	if not _can_act() or model.paused: return
	if model.skip_cinematic():
		$Hooves.stop()
		$Footsteps.stop()
		_enter_phase()
		_sync()

func _toggle_pause() -> void:
	if not window_active: return
	if model.paused and pause_kind == "help":
		pause_kind = "pause"
	else:
		model.paused = not model.paused
		pause_kind = "pause" if model.paused else ""
	_pause_audio()
	_protect()
	_sync()

func _open_help() -> void:
	if not window_active: return
	model.paused = true
	pause_kind = "help"
	_pause_audio()
	_protect()
	_sync()

func _toggle_sound() -> void:
	muted = not muted
	for sound in [$Confirm, $Whoosh, $ChainSound, $ClangSound, $Hooves, $Footsteps]:
		if muted: sound.stop()
	ui.get_node("Header/Mute").text = "开声" if muted else "静音"
	$Heartbeat.sync_session(model, muted, window_active)

func _pause_audio() -> void:
	for sound in [$Confirm, $Whoosh, $ChainSound, $ClangSound, $Hooves, $Footsteps]: sound.stream_paused = model.paused
	$Heartbeat.sync_session(model, muted, window_active)

func _sync() -> void:
	$Heartbeat.sync_session(model, muted, window_active)
	_sync_hooves()
	_sync_world()
	_sync_footsteps()
	_sync_ui()

func _sync_world() -> void:
	$World.render(model)
	$Courtyard.render(model)

func _sync_hooves() -> void:
	if muted or not $Courtyard.hooves_moving(model):
		$Hooves.stop()
		return
	$Hooves.stream_paused = model.paused or not window_active
	if model.paused or not window_active: return
	if not $Hooves.playing: $Hooves.play()

func _sync_footsteps() -> void:
	if muted or not $World.visible or not $World.walking:
		$Footsteps.stop()
		return
	$Footsteps.stream_paused = model.paused or not window_active
	if model.paused or not window_active: return
	if not $Footsteps.playing: $Footsteps.play()

func _sync_ui() -> void:
	var phase: String = model.phase
	var modal: bool = model.paused or phase in ["intro", "seated", "failed", "result"]
	var story: bool = phase in ["intro", "arrival", "entering", "farewell", "departure", "result"]
	ui.get_node("Skip").visible = model.cinematic() and not model.paused
	ui.get_node("Skip").disabled = not _can_act()
	ui.get_node("State").visible = not story
	ui.get_node("StateBacking").visible = not story
	card.visible = modal
	ui.get_node("Shade").visible = modal
	ui.get_node("Shade").color.a = 0.18 if phase == "intro" and not model.paused else 0.55
	ui.get_node("Observation").visible = phase == "inspect" and not model.paused
	ui.get_node("Observation/Text").text = CLUE_TEXT.get(model.inspected, "") if model.clock >= 1.7 else "凝神察看……"
	ui.get_node("Observation/Close").disabled = not _can_act() or model.clock < Session.INSPECT_SECONDS
	for id in targets:
		targets[id].disabled = modal or phase not in ["search", "toast", "expose"]
	ui.get_node("Block").visible = phase == "throw" and not model.paused
	ui.get_node("Block").disabled = model.attempted or not _can_act()
	var status = "赴宴"
	match phase:
		"search", "inspect": status = "察看  %ds  ·  线索 %d/3" % [ceili(model.search_left), model.clues.size()]
		"toast_ready": status = "卞喜将要举盏"
		"toast": status = "卞喜举盏  %.1fs" % maxf(0, Session.TOAST_SECONDS - model.clock)
		"control": status = "关羽起身，制住持杯手"
		"expose": status = "揭穿埋伏  %.1fs" % maxf(0, Session.EXPOSE_SECONDS - model.clock)
		"reveal": status = "普净揭幕，伏兵现形" if model.clock >= Session.CURTAIN_PULL else "普净移步，关羽制腕"
		"ready": status = "卞喜暗取流星锤"
		"throw": status = "现在格挡！" if model.clock >= Session.BLOCK_START else "看准飞锤"
		"victory", "result": status = "汜水关 · 破局"
		"failed": status = "止步汜水关"
	ui.get_node("State").text = status
	for i in 3:
		var id: String = Session.CLUE_IDS[i]
		var button: Button = ui.get_node("Clue%d" % (i + 1))
		button.visible = not story
		var found: bool = id in model.clues
		button.text = ["杯盏", "斧柄", "戒刀"][i] if found else "？"
		button.tooltip_text = CLUE_TITLES[id] if found else "尚未发现"
		var ink: Color = button.get_meta("found_color" if found else "empty_color")
		var backing: StyleBox = button.get_meta("found_style" if found else "empty_style")
		# A collected clue stays readable while its review button is unavailable.
		for state in ["font_color", "font_disabled_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, ink)
		for state in ["normal", "disabled", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, backing)
		button.disabled = modal or phase != "search" or id not in model.clues
	ui.get_node("Notice").text = model.notice if model.notice_left > 0.0 else ("观察席间的人与物" if phase == "search" else "")
	if not modal: return
	primary.disabled = not _can_act()
	secondary.visible = false
	var title = ""
	var body = ""
	var action = "继续"
	if model.paused:
		if pause_kind == "help":
			title = "操作"
			body = "点击查线索，举盏时制杯，再点帘幕。\n飞锤近身时按一次Space／K；Tab选目标，Enter确认。"
			action = "返回暂停"
		else:
			title = "已暂停"
			body = "宴席、动作与计时均已停止。"
			action = "继续"
			secondary.visible = true
	else:
		match phase:
			"intro":
				title = "卞喜的茶宴"
				body = "行至汜水关，卞喜相邀入寺奉茶。"
				action = "赴宴"
			"seated":
				title = "茶已奉上"
				body = "留意席间的人与物，找出三条线索。\n点击观察；飞锤近身时按一次Space／K。"
				action = "开始观察"
			"failed":
				title = "止步汜水关"
				body = model.failure_reason + "\n" + ("从挡锤前重试，保留已发现的线索。" if model.checkpoint == "ready" else ("从举盏前重试，保留三条线索。" if model.checkpoint == "toast" else "重新察看宴席，留意人物的小动作。"))
				action = "重试"
				secondary.visible = true
			"result":
				title = "汜水关 · 过关"
				body = "识暗号，揭伏兵，挡飞锤。重试 %d 次。\n据《三国演义》第二十七回作玩法改编。" % model.retries
				action = "再试一次"
	card.get_node("Title").text = title
	card.get_node("Body").text = body
	primary.text = action
	secondary.disabled = not _can_act()

func _play_foley(player: AudioStreamPlayer, cue: String) -> void:
	if muted or model.paused or not window_active: return
	player.play()
	foley_played.emit(cue)
