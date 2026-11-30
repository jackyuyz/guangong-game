extends "res://scripts/sishui_prototype.gd"
## Journey adapter; the host owns progress, preferences and scene lifetime.
signal return_requested
signal cleared
signal preferences_changed(sound_muted: bool)
var save_notice = ""
var reported_victory = false
var leaving = false
var exit_confirmation = false
var exit_was_paused = false
var exit_pause_kind = ""
var reduced_motion = false

func _ready() -> void:
	super._ready()
	ui.get_node("Card/MapReturn").pressed.connect(_request_map)

func apply_preferences(sound_muted: bool, reduce_motion: bool) -> void:
	muted = sound_muted
	reduced_motion = reduce_motion
	ui.get_node("Header/Mute").text = "开声" if muted else "静音"
	_sync()

func set_window_active(active: bool) -> void:
	if not focus_pause_enabled or leaving: return
	window_active = active
	if not active:
		model.paused = true
		if not exit_confirmation: pause_kind = "pause"
	_pause_audio()
	_protect()
	_sync()

func _input(event: InputEvent) -> void:
	if leaving: return
	if exit_confirmation and event is InputEventKey and event.pressed and not event.echo:
		var key = event.physical_keycode if event.physical_keycode else event.keycode
		if key in [KEY_ESCAPE, KEY_P]: _cancel_map_exit()
		elif key in [KEY_ENTER, KEY_KP_ENTER]: _on_primary()
		elif key == KEY_M: _toggle_sound()
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _on_primary() -> void:
	if not _can_act() or leaving: return
	if exit_confirmation or (model.phase == "result" and not model.paused):
		_leave()
		return
	super._on_primary()

func _restart() -> void:
	if not _can_act() or leaving: return
	if exit_confirmation:
		_cancel_map_exit()
		return
	reported_victory = false
	super._restart()

func _toggle_pause() -> void:
	if exit_confirmation:
		_cancel_map_exit()
		return
	super._toggle_pause()

func _toggle_sound() -> void:
	if leaving: return
	super._toggle_sound()
	preferences_changed.emit(muted)

func _request_map() -> void:
	if not _can_act() or leaving: return
	if model.phase == "intro" or model.victory_locked:
		_leave()
		return
	exit_was_paused = model.paused
	exit_pause_kind = pause_kind
	exit_confirmation = true
	model.paused = true
	_pause_audio()
	_protect()
	_sync()

func _cancel_map_exit() -> void:
	if not _can_act() or not exit_confirmation: return
	exit_confirmation = false
	model.paused = exit_was_paused
	pause_kind = exit_pause_kind
	_pause_audio()
	_protect()
	_sync()

func stop_audio() -> void:
	for player in [$Confirm, $Whoosh, $ChainSound, $ClangSound, $Hooves, $Footsteps, $Heartbeat]: player.stop()

func _leave() -> void:
	if leaving: return
	leaving = true
	stop_audio()
	return_requested.emit()

func _sync_world() -> void:
	super._sync_world()
	if reduced_motion:
		$Camera.position = Vector2(480, 270)
		$Camera.zoom = Vector2.ONE
		$Camera.force_update_scroll()

func _sync_ui() -> void:
	super._sync_ui()
	secondary.text = "重新开始"
	# Persist the locked success before a player can leave during the farewell.
	if model.victory_locked and not reported_victory:
		reported_victory = true
		cleared.emit()
	ui.get_node("SaveNotice").text = save_notice
	var back = ui.get_node("Card/MapReturn")
	back.visible = card.visible and (model.phase in ["intro", "failed"] or (model.paused and pause_kind != "help"))
	back.disabled = not _can_act()
	if model.phase == "result" and not model.paused:
		primary.text = "返回旅图"
		secondary.visible = true
		secondary.text = "再次挑战"
		back.visible = false
	if exit_confirmation:
		card.get_node("Title").text = "返回旅图？"
		card.get_node("Body").text = "返回后将结束本次闯关。\n已保存的通关记录会保留。"
		primary.text = "返回旅图"
		secondary.visible = true
		secondary.text = "继续本关"
		back.visible = false
