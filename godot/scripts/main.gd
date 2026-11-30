extends Node2D
## Game rules and session state. Presentation lives in editor-authored scenes.

const GOLD = Color("dfbc76")
const PAPER = Color("f3e8cd")
const MUTED = Color("b8b6a2")
const INK = Color("111c1b")
const JADE = Color("72b69a")
const RED = Color("cf6950")
const VIEWPORT_WIDTH = 960.0
const SCORE_VERSION = "ch01-v2-checkpoint"
const ATTACK_TIME = 0.24
const ATTACK_CONTACT = 0.08
const FINISH_HOLD = 0.28
const ENEMY_STRIKE_TIME = 0.24
const ENEMY_CONTACT = 0.08
var player_fallen = false
var death_elapsed = 0.0
var death_facing = 1.0
var death_attack_left = 0.0
var death_attacker: Dictionary = {}
var defeated_boss: Dictionary = {}
var finish_elapsed = 0.0
var finish_attack_left = 0.0
var ext = preload("res://scripts/combat_extensions.gd").new()

@onready var level = $Level
@onready var ui = $UI
@onready var prologue = $UI/Root/Prologue
@onready var journey = $UI/Root/JourneyMap
var progress = preload("res://scripts/progress_store.gd").new()
var reduced_motion = false
var window_active = true
var utility_panel = ""
var _menu_departing = false
var _first_clear_pending = false
var _confirm_origin = "pause"
var _confirm_to_map = false
var prologue_return_state = ""
var await_input_release = false
var _web_focus_callback: JavaScriptObject
var _web_document: JavaScriptObject
var _web_window: JavaScriptObject
var story: Dictionary
var state = "menu"
var resume_state = "play"
var phase = 0
var x = 180.0
var player_y: float
var rest_x: float:
	get: return level.rest_origin.x
var moving = false
var facing = 1.0
var camera_x = 0.0
var hp = 6
var enemies: Array[Dictionary] = []
var attack_time = 0.0
var attack_cooldown = 0.0
var combo_window = 0.0
var combo = 0
var swing_id = 0
var dodge_time = 0.0
var dodge_cooldown = 0.0
var invincible = 0.0
var combat_seconds = 0.0
var hits = 0
var retries = 0
var checkpoint: Dictionary = {}
var clock = 0.0
var shake = 0.0
var hit_stop = 0.0
var particles: Array[Dictionary] = []
var floaters: Array[Dictionary] = []
var dialogue: Array = []
var dialogue_index = 0
var dialogue_after = "play"
var message = "向右前行，抵达旗标"
var message_time = 0.0
var tutorial_hits = 0
var tutorial_forward_dodge = false
var tutorial_dodge_completed = false
var score = 0
var best = 0
var cleared = false
var show_culture = false
var muted = false
var save_path = "user://progress.cfg"
var tone_player: AudioStreamPlayer
var chapter_two: Node
var chapter_three: Node
var _sishui_clear_recorded = false

func _ready() -> void:
	get_window().title = "关公 · 过五关斩六将"
	story = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	progress.load_file(save_path)
	best = progress.best_score()
	cleared = progress.is_cleared("dongling")
	muted = progress.muted()
	reduced_motion = progress.reduced_motion()
	journey.progress = progress
	journey.set_reduced_motion(reduced_motion)
	journey.chapter_requested.connect(_enter_chapter)
	if progress.needs_migration:
		progress.save_file()
	tone_player = $Sound
	ui.action_requested.connect(_action)
	prologue.completed.connect(_finish_prologue)
	prologue.silence_requested.connect(_action.bind("prologue_silent"))
	prologue.narration_requested.connect(_action.bind("prologue_relisten"))
	if OS.has_feature("web"):
		_web_document = JavaScriptBridge.get_interface("document")
		_web_window = JavaScriptBridge.get_interface("window")
		_web_focus_callback = JavaScriptBridge.create_callback(_on_web_focus_change)
		_web_document.addEventListener("visibilitychange", _web_focus_callback)
		_web_window.addEventListener("blur", _web_focus_callback)
	_place_player(level.player_origin)
	camera_x = level.world_left
	_sync_scene()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		window_active = true
		if is_instance_valid(ui) and ui.is_node_ready(): ui.get_node("Root/MainMenu").present_music(self)
		if is_instance_valid(chapter_three): chapter_three.set_window_active(true)
		if is_instance_valid(journey): journey.set_suspended(state != "map" or not utility_panel.is_empty())
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or (what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and not OS.has_feature("web")):
		_pause_for_focus_loss()

func _on_web_focus_change(_arguments: Array) -> void:
	window_active = not _web_document.hidden and _web_document.hasFocus()
	ui.get_node("Root/MainMenu").present_music(self)
	if is_instance_valid(chapter_three): chapter_three.set_window_active(window_active)
	journey.set_suspended(state != "map" or not window_active or not utility_panel.is_empty())
	if _web_document.hidden or not _web_document.hasFocus():
		_pause_for_focus_loss()

func _pause_for_focus_loss() -> void:
	window_active = false
	if is_instance_valid(ui) and ui.is_node_ready(): ui.get_node("Root/MainMenu").present_music(self)
	if is_instance_valid(chapter_three): chapter_three.set_window_active(false)
	if is_instance_valid(journey): journey.set_suspended(true)
	if state in ["play", "finishing", "dying", "dialogue", "prologue"]:
		resume_state = state
		state = "pause"
		if is_instance_valid(prologue):
			prologue.set_suspended(true)
			_sync_scene()

func _exit_tree() -> void:
	if _web_focus_callback != null:
		_web_document.removeEventListener("visibilitychange", _web_focus_callback)
		_web_window.removeEventListener("blur", _web_focus_callback)
	if tone_player != null:
		tone_player.stop()

func _unhandled_input(event: InputEvent) -> void:
	if _menu_departing: return
	if state in ["chapter_two", "chapter_three"]:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key = event.physical_keycode
	if not utility_panel.is_empty():
		if key in [KEY_ESCAPE, KEY_P]:
			_action("utility_close")
		elif key == KEY_M:
			_action("mute")
		get_viewport().set_input_as_handled()
		return
	if key == KEY_F1:
		_action("help")
		return
	if key == KEY_M:
		muted = not muted
		_save()
	if key in [KEY_ESCAPE, KEY_P]:
		if show_culture and state in ["menu", "victory"]:
			show_culture = false
		elif state == "confirm":
			state = _confirm_origin
		elif state == "map":
			state = "menu"
		elif state == "pause":
			state = resume_state
		elif state in ["play", "finishing", "dying", "dialogue", "prologue"]:
			resume_state = state
			state = "pause"
		_sync_scene()
		return
	if key == KEY_ENTER:
		if show_culture and state in ["menu", "victory"]:
			show_culture = false
		elif state == "menu":
			_action("start")
		elif state == "dialogue":
			_next_dialogue()
		elif state == "prologue":
			prologue.advance()
		elif state == "dead":
			_retry()
		elif state == "victory":
			_return_to_map()
		return
	if state != "play" or await_input_release:
		return
	if ext.handle_key(self, key):
		if key == KEY_E and ext.rest_feedback > 0:
			message_time = 0.0
		return
	if key == KEY_J and attack_cooldown <= 0.0 and dodge_time <= 0.0:
		combo = combo + 1 if combo_window > 0.0 else 1
		if combo > 3:
			combo = 1
		attack_time = ATTACK_TIME
		attack_cooldown = 0.29 if combo < 3 else 0.48
		combo_window = 0.64
		swing_id += 1
		_tone(180.0 + combo * 55.0, 0.07, 0.08)
	if key == KEY_SPACE and dodge_cooldown <= 0.0 and attack_time <= 0.0:
		dodge_time = 0.36
		dodge_cooldown = 0.8
		tutorial_forward_dodge = phase == 2 and not tutorial_dodge_completed and facing > 0
		_tone(120, 0.09, 0.06)

func _action(action: String) -> void:
	if _menu_departing: return
	if state in ["chapter_two", "chapter_three"]: return
	if not utility_panel.is_empty() and action not in ["settings", "help", "utility_close", "mute", "motion", "sound_on", "sound_off", "motion_on", "motion_off"]:
		return
	if action in ["sound_on", "sound_off", "motion_on", "motion_off"]:
		if utility_panel != "settings": return
		if action.begins_with("sound_"):
			var next_muted = action == "sound_off"
			if muted == next_muted: return
			muted = next_muted
		else:
			var next_reduced = action == "motion_on"
			if reduced_motion == next_reduced: return
			reduced_motion = next_reduced
			journey.set_reduced_motion(reduced_motion)
		_save()
		_sync_scene()
		return
	match action:
		"cover_music":
			if state != "menu" or show_culture or not window_active: return
			var menu = ui.get_node("Root/MainMenu")
			var music = menu.music
			var unlock_press: bool = menu.consume_music_unlock_press()
			# A blocked first click enables sound without toggling the default off.
			if progress.cover_music_enabled() and not muted and (unlock_press or music.waiting_for_audio):
				music.request_audio()
			else:
				progress.save_cover_music(not progress.cover_music_enabled())
		"credits":
			if state != "menu" or show_culture: return
			ui.remember_utility_focus()
			utility_panel = "credits"
			_sync_scene()
			ui.focus_utility()
			return
		"settings", "help":
			if state not in ["menu", "map", "pause", "play", "finishing", "dying"]: return
			if utility_panel.is_empty(): ui.remember_utility_focus()
			if state in ["play", "finishing", "dying"]:
				resume_state = state
				state = "pause"
			utility_panel = action
			_sync_scene()
			ui.focus_utility()
			return
		"utility_close":
			utility_panel = ""
			if state == "map": journey._release_pending = true
			_sync_scene()
			ui.restore_utility_focus()
			return
		"victory_details":
			if state == "victory": ui.stats_expanded = not ui.stats_expanded
		"map_back":
			if state == "map": state = "menu"
		"map_replay":
			if state == "map":
				journey.remember_focus()
				prologue_return_state = "map"
				if prologue.begin(true, "map"): state = "prologue"
		"map_return":
			if state == "victory": _return_to_map()
		"map_confirm":
			if state in ["pause", "dead"]:
				_confirm_origin = state
				_confirm_to_map = true
				state = "confirm"
		"map_exit":
			if state == "confirm" and _confirm_to_map:
				_reset_run()
				_return_to_map()
		"motion":
			reduced_motion = not reduced_motion
			journey.set_reduced_motion(reduced_motion)
			_save()
		"start":
			if state == "menu": _depart_menu()
			elif state == "victory": _start()
		"culture": show_culture = not show_culture
		"prologue_sound":
			if prologue.waiting_for_audio:
				prologue.request_audio()
			else:
				muted = not muted
				_save()
		"prologue_silent":
			muted = true
			_save()
		"prologue_relisten":
			muted = false
			_save()
		"prologue_replay":
			if show_culture and state in ["menu", "victory"]:
				ui.get_node("Root/MainMenu/CoverMusic").stop_cover()
				prologue_return_state = state
				if prologue.begin(true):
					state = "prologue"
					show_culture = false
		"next":
			if state == "dialogue": _next_dialogue()
		"skip":
			if state == "dialogue": _finish_dialogue()
		"resume": state = resume_state
		"pause_click":
			resume_state = state
			state = "pause"
		"retry":
			if state == "dead": _retry()
		"restart":
			if state == "dead":
				checkpoint.clear()
				_retry()
		"menu_confirm":
			_confirm_origin = state
			_confirm_to_map = false
			state = "confirm"
		"menu":
			prologue.stop()
			prologue_return_state = ""
			_reset_run()
			phase = 0
			_place_player(level.player_origin)
			camera_x = level.world_left
			state = "menu"
			show_culture = false
		"cancel": state = _confirm_origin
		"mute":
			muted = not muted
			_save()
	_sync_scene()

func _depart_menu() -> void:
	_menu_departing = true
	var music = ui.get_node("Root/MainMenu/CoverMusic")
	var fading: bool = music.begin_departure()
	_sync_scene()
	if fading: await get_tree().create_timer(music.FADE_OUT).timeout
	if not is_inside_tree(): return
	_menu_departing = false
	_start()
	if not window_active: _pause_for_focus_loss()

func _start() -> void:
	ui.get_node("Root/MainMenu/CoverMusic").stop_cover()
	show_culture = false
	prologue_return_state = ""
	if progress.intro_state() == "unseen":
		prologue.set_muted(muted)
		if prologue.begin(false, "first"):
			state = "prologue"
		else:
			# Fallback still ends at the map; it never bypasses selection.
			_begin_dialogue(story.opening, "map_intro")
	else:
		_return_to_map()
	_sync_scene()

func _return_to_map(preserve: bool = false) -> void:
	prologue.stop()
	show_culture = false
	state = "map"
	journey.open(preserve, _first_clear_pending)
	_first_clear_pending = false
	_sync_scene()

func _enter_chapter(id: String) -> void:
	if state != "map" or not utility_panel.is_empty() or journey.suspended or not journey.ready_to_start or journey._release_pending or not journey.can_enter(id) or id not in ["dongling", "luoyang", "sishui"]:
		return
	if id == "sishui":
		state = "chapter_three"
		_sishui_clear_recorded = false
		_sync_scene()
		ui.get_node("BladeCursor")._hide_cursor()
		level.hide()
		ui.hide()
		level.process_mode = Node.PROCESS_MODE_DISABLED
		ui.process_mode = Node.PROCESS_MODE_DISABLED
		tone_player.stop()
		chapter_three = preload("res://scenes/levels/sishui_chapter.tscn").instantiate()
		chapter_three.return_requested.connect(_leave_sishui)
		chapter_three.cleared.connect(_clear_sishui)
		chapter_three.preferences_changed.connect(_sishui_preferences)
		add_child(chapter_three)
		chapter_three.apply_preferences(muted, reduced_motion)
		return
	if id == "luoyang":
		state = "chapter_two"
		_sync_scene()
		ui.get_node("BladeCursor")._hide_cursor()
		level.hide()
		ui.hide()
		level.process_mode = Node.PROCESS_MODE_DISABLED
		ui.process_mode = Node.PROCESS_MODE_DISABLED
		tone_player.stop()
		chapter_two = preload("res://scenes/levels/luoyang_chapter.tscn").instantiate()
		chapter_two.embedded = true
		chapter_two.return_requested.connect(_leave_luoyang)
		chapter_two.cleared.connect(_clear_luoyang)
		chapter_two.preferences_changed.connect(_luoyang_preferences)
		add_child(chapter_two)
		chapter_two.apply_preferences(muted, reduced_motion)
		return
	_reset_run()
	phase = 0
	_place_player(level.player_origin)
	camera_x = level.world_left
	show_culture = false
	prologue_return_state = ""
	state = "play"
	await_input_release = true
	_banner("护送二位夫人，过关寻刘备。向右前行，抵达旗标")
	_sync_scene()

func _clear_luoyang(_result: Dictionary) -> void:
	if state != "chapter_two" or not is_instance_valid(chapter_two) or not chapter_two.model.victory_locked:
		return
	var first_clear = not progress.is_cleared("luoyang")
	if not progress.record_luoyang(chapter_two.model.result()):
		chapter_two.save_notice = progress.error_text
	_first_clear_pending = first_clear

func _luoyang_preferences(sound_muted: bool, reduce_motion: bool) -> void:
	muted = sound_muted
	reduced_motion = reduce_motion
	journey.set_reduced_motion(reduced_motion)
	_save()
	if is_instance_valid(chapter_two):
		chapter_two.save_notice = progress.error_text

func _leave_luoyang() -> void:
	if state != "chapter_two" or not is_instance_valid(chapter_two):
		return
	if chapter_two.model.victory_locked: hp = 6
	chapter_two.set_process(false)
	chapter_two.set_process_input(false)
	chapter_two.get_node("UI").hide()
	chapter_two.queue_free()
	chapter_two = null
	if OS.has_feature("web"):
		JavaScriptBridge.eval("document.getElementById('canvas').removeAttribute('aria-label')")
	level.process_mode = Node.PROCESS_MODE_INHERIT
	ui.process_mode = Node.PROCESS_MODE_INHERIT
	level.show()
	ui.show()
	level.get_node("Camera").make_current()
	level.get_node("Camera").force_update_scroll()
	journey.selected = journey.recommended() if progress.is_cleared("luoyang") else 1
	_return_to_map(true)

func _clear_sishui() -> void:
	if state != "chapter_three" or not is_instance_valid(chapter_three) or not chapter_three.model.victory_locked or _sishui_clear_recorded:
		return
	_sishui_clear_recorded = true
	_first_clear_pending = not progress.is_cleared("sishui")
	progress.mark_cleared("sishui", 0)
	progress.save_file()
	chapter_three.save_notice = progress.error_text

func _sishui_preferences(sound_muted: bool) -> void:
	muted = sound_muted
	_save()
	if is_instance_valid(chapter_three): chapter_three.save_notice = progress.error_text

func _leave_sishui() -> void:
	if state != "chapter_three" or not is_instance_valid(chapter_three): return
	chapter_three.stop_audio()
	chapter_three.process_mode = Node.PROCESS_MODE_DISABLED
	chapter_three.get_node("UI").hide()
	chapter_three.queue_free()
	chapter_three = null
	level.process_mode = Node.PROCESS_MODE_INHERIT
	ui.process_mode = Node.PROCESS_MODE_INHERIT
	level.show()
	ui.show()
	level.get_node("Camera").make_current()
	level.get_node("Camera").force_update_scroll()
	journey.selected = 2
	_return_to_map(true)

func _finish_prologue() -> void:
	if state != "prologue": return
	var origin = prologue_return_state
	prologue_return_state = ""
	if origin == "map":
		_return_to_map(true)
	elif not origin.is_empty():
		state = origin
		show_culture = true
	else:
		progress.set_intro("skipped" if prologue.was_skipped else "completed")
		_save()
		_return_to_map()
	_sync_scene()

func _inputs_held() -> bool:
	for key in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_J, KEY_K, KEY_L, KEY_E, KEY_SPACE]:
		if Input.is_physical_key_pressed(key):
			return true
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func _reset_run() -> void:
	set_meta("dummy_hits", 0)
	tutorial_hits = 0
	tutorial_dodge_completed = false
	await_input_release = false
	hp = 6
	facing = 1
	combat_seconds = 0
	hits = 0
	retries = 0
	checkpoint.clear()
	enemies.clear()
	ext.reset()
	_reset_effects()

func _reset_effects() -> void:
	tutorial_forward_dodge = false
	player_fallen = false
	death_elapsed = 0.0
	death_attack_left = 0.0
	death_attacker = {} # Do not clear the dictionary of a still-live enemy.
	defeated_boss.clear()
	finish_elapsed = 0.0
	finish_attack_left = 0.0
	moving = false
	attack_time = 0
	attack_cooldown = 0
	dodge_time = 0
	dodge_cooldown = 0
	combo_window = 0
	combo = 0
	invincible = 0
	hit_stop = 0
	shake = 0
	particles.clear()
	floaters.clear()

func _begin_dialogue(lines: Array, after: String) -> void:
	dialogue = lines
	dialogue_index = 0
	dialogue_after = after
	state = "dialogue"

func _next_dialogue() -> void:
	dialogue_index += 1
	if dialogue_index >= dialogue.size():
		_finish_dialogue()

func _finish_dialogue() -> void:
	if dialogue_after == "map_intro":
		progress.set_intro("skipped")
		_save()
		_return_to_map()
		return
	state = dialogue_after
	if phase == 5:
		_enter_boss()
	elif dialogue_after == "victory":
		show_culture = true

func _place_player(origin: Vector2) -> void:
	x = origin.x
	player_y = origin.y

func _spawn(origin: Vector2, view: Node2D, boss: bool = false) -> void:
	enemies.append({"x": origin.x, "y": origin.y, "view": view, "hp": 16 if boss else 2, "max_hp": 16 if boss else 2,
		"boss": boss, "mode": "approach", "timer": 0.4, "facing": -1.0,
		"last_swing": -1, "flash": 0.0, "move": 0, "struck": false, "combo_pending": false,
		"recover_age": 0.0, "settling": false})

func _enter_boss() -> void:
	phase = 6
	hp = maxi(hp, 4)
	_place_player(level.boss_player_origin)
	checkpoint = {"hp": hp, "seconds": combat_seconds, "hits": hits}
	enemies.clear()
	_reset_effects()
	_spawn_boss_group()
	state = "play"
	ext.update(self, 0.0)
	_banner("孔秀 · 东岭关守将  /  看清蓄力，闪避后反击")

func _spawn_boss_group() -> void:
	# Boss first: lethal contact keeps victory priority over either escort's strike.
	_spawn(level.boss_origin, level.boss, true)
	for spawn in level.authored_boss_guards:
		_spawn(spawn.origin, spawn.view)

func _retry() -> void:
	prologue.stop()
	await_input_release = false
	retries += 1
	ext.reset()
	_reset_effects()
	enemies.clear()
	if not checkpoint.is_empty():
		hp = checkpoint.hp
		combat_seconds = checkpoint.seconds
		hits = checkpoint.hits
		_place_player(level.boss_player_origin)
		phase = 6
		_spawn_boss_group()
	else:
		hp = 6
		_place_player(level.wave_retry_origin)
		phase = 3
		hits = 0
		combat_seconds = 0
		_spawn_wave(1)
	state = "play"
	ext.update(self, 0.0)

func _process(dt: float) -> void:
	if state in ["chapter_two", "chapter_three"]:
		return
	if await_input_release and not _inputs_held():
		await_input_release = false
	if state == "menu" or (state == "play" and hit_stop <= 0):
		clock += dt
	if state == "play" and not await_input_release:
		if hit_stop > 0:
			hit_stop -= dt
		else:
			_update_play(minf(dt, 0.04))
	elif state == "finishing":
		if hit_stop > 0:
			hit_stop = maxf(0, hit_stop - dt)
		else:
			_update_finish(minf(dt, 0.04))
	elif state == "dying":
		if hit_stop > 0:
			hit_stop = maxf(0, hit_stop - dt)
		else:
			_update_death(minf(dt, 0.04))
	if state in ["play", "finishing", "dying", "dialogue", "victory"]:
		var camera_end = maxf(level.world_left, level.world_right - VIEWPORT_WIDTH)
		if phase < 3 and not tutorial_dodge_completed:
			camera_end = minf(camera_end, maxf(level.world_left, level.training_exit_x - VIEWPORT_WIDTH))
		var target = camera_end if phase in [5, 6, 7] else clampf(x - 350, level.world_left, camera_end)
		camera_x = clampf(lerpf(camera_x, target, minf(dt * 5, 1)), level.world_left, camera_end)
	if state in ["play", "finishing", "dying", "victory"] and hit_stop <= 0:
		shake = maxf(0, shake - dt * 20)
		for p in particles:
			p.life -= dt
			p.pos += p.vel * dt
			p.vel.y += dt * 420
		particles = particles.filter(func(p): return p.life > 0)
		for f in floaters:
			f.life -= dt
			f.y -= dt * 26
		floaters = floaters.filter(func(f): return f.life > 0)
	_sync_scene()

func _update_play(dt: float) -> void:
	ext.update(self, dt)
	if state != "play":
		return # A lethal heavy contact has priority over every enemy in this tick.
	attack_time = maxf(0, attack_time - dt)
	attack_cooldown = maxf(0, attack_cooldown - dt)
	combo_window = maxf(0, combo_window - dt)
	dodge_cooldown = maxf(0, dodge_cooldown - dt)
	invincible = maxf(0, invincible - dt)
	message_time = maxf(0, message_time - dt)
	var direction = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	moving = false
	if ext.rest_feedback > 0:
		moving = false
	elif dodge_time > 0:
		dodge_time = maxf(0, dodge_time - dt)
		x += facing * 580 * dt
	elif attack_time <= 0 and ext.heavy_time <= 0:
		moving = direction != 0
		x += direction * 215 * dt
		if direction != 0:
			facing = direction
	x = _clamp_player_x(x)
	if phase in [3, 4, 6] and not enemies.is_empty():
		combat_seconds += dt
	if phase == 0 and x >= level.flag_origin.x:
		phase = 1
		_banner("按 J 挥刀，击中前方训练靶两次")
	if phase == 1 and attack_time > 0.03 and attack_time <= ATTACK_TIME - ATTACK_CONTACT and (level.dummy_origin.x - x) * facing > -24 and absf(x - level.dummy_origin.x) < 135:
		if tutorial_hits != swing_id:
			tutorial_hits = swing_id
			var count = mini(2, int(get_meta("dummy_hits", 0)) + 1)
			set_meta("dummy_hits", count)
			_sparks(level.dummy_hit_origin.x, level.dummy_hit_origin.y, GOLD)
			if count >= 2:
				phase = 2
				_banner("按空格向右闪避，完成后迎战守军")
	if phase == 2 and tutorial_forward_dodge and dodge_time <= 0:
		tutorial_forward_dodge = false
		tutorial_dodge_completed = true
		_banner("向右前行，迎战守军")
	if phase == 2 and tutorial_dodge_completed and x >= level.training_encounter_x:
		phase = 3
		_spawn_wave(1, true)
		_banner("第一阵 · 击退两名守军")
	for enemy in enemies:
		if enemy.hp <= 0:
			continue
		enemy.flash = maxf(0, enemy.flash - dt)
		if attack_time > 0.03 and attack_time <= ATTACK_TIME - ATTACK_CONTACT and enemy.last_swing != swing_id:
			var distance: float = (enemy.x - x) * facing
			if distance > -24 and distance < 145:
				enemy.last_swing = swing_id
				var damage = 2 if combo == 3 else 1
				enemy.hp -= damage
				ext.on_attack_hit(self, enemy, damage)
				enemy.flash = 0.15
				if not enemy.boss:
					enemy.x += facing * 20
				_sparks(enemy.x, enemy.y - 60, GOLD)
				floaters.append({"x": enemy.x, "y": enemy.y - 110, "life": 0.6, "text": "重斩 −2" if combo == 3 else "−1"})
				shake = 2.5 if combo < 3 else 5.0
				hit_stop = 0.035
				_tone(360, 0.055, 0.12)
				if enemy.boss and enemy.hp <= 0:
					_win()
					return
		if enemy.hp > 0:
			_update_enemy(enemy, dt)
		if state != "play":
			return
	enemies = enemies.filter(func(e): return e.hp > 0)
	if phase == 3 and enemies.is_empty():
		phase = 4
		_spawn_wave(2)
		_banner("第二阵 · 三名守军正在集结")
	elif phase == 4 and enemies.is_empty() and x > level.gate_x:
		phase = 5
		_begin_dialogue(story.boss, "play")

func _update_enemy(e: Dictionary, dt: float) -> void:
	e.timer -= dt
	var distance: float = absf(e.x - x)
	match e.mode:
		"approach":
			e.facing = signf(x - e.x)
			var reach = 145.0 if e.boss else 95.0
			if distance > reach:
				e.x += e.facing * (110 if e.boss else 90) * dt
			elif e.timer <= 0:
				var active = enemies.filter(func(other): return other.mode in ["windup", "strike"])
				if active.size() < 2:
					e.mode = "windup"
					e.move += 1
					var sweep: bool = e.boss and e.move % 2 == 0
					e.timer = (0.78 if e.hp <= 8 else 0.9) if sweep else (0.55 if e.boss and e.hp <= 8 else 0.65)
		"windup":
			if e.timer <= 0:
				e.mode = "strike"
				e.timer = ENEMY_STRIKE_TIME
				e.struck = false
		"strike":
			var reach = 190.0 if e.boss else 120.0
			if e.boss and e.move % 2 != 0:
				e.x += e.facing * 390 * dt
			e.x = _clamp_player_x(e.x)
			distance = absf(e.x - x)
			if e.timer > 0 and e.timer <= ENEMY_STRIKE_TIME - ENEMY_CONTACT and not e.struck and (x - e.x) * e.facing > -25 and distance < reach:
				e.struck = true
				_hurt(e.facing, e)
				if state != "play":
					return
			if e.timer <= 0:
				e.mode = "recover"
				e.timer = 0.85 if e.boss else 1.0
				e.recover_age = 0.0
				e.settling = true
				e.combo_pending = e.boss and e.hp <= 8 and e.move % 3 == 0
		"recover":
			e.recover_age = float(e.get("recover_age", 0.0)) + dt
			if e.combo_pending and e.timer < 0.35:
				e.combo_pending = false
				e.move = 2
				e.mode = "windup"
				e.timer = 0.55
			elif e.timer <= 0:
				e.mode = "approach"
				e.timer = 0.2
	# Lunges and knockback share the same authored road limits as the player.
	e.x = _clamp_player_x(e.x)

func _clamp_player_x(position_x: float) -> float:
	var left: float = level.world_left + 65 if phase < 6 else level.arena_min_x
	var right: float = level.world_right - 80
	if phase < 3 and not tutorial_dodge_completed:
		right = minf(right, level.training_exit_x - 80)
	if phase < 2:
		right = minf(right, level.dummy_origin.x - 95)
	return clampf(position_x, left, maxf(left, right))

func _hurt(direction: float, attacker: Dictionary = {}) -> void:
	if invincible > 0 or (dodge_time > 0.06 and dodge_time < 0.30) or state != "play":
		return
	if ext.absorb_damage(self, direction, attacker):
		return
	hp = maxi(0, hp - 1)
	hits += 1
	invincible = 0.8
	x = _clamp_player_x(x + direction * 28)
	shake = 6
	hit_stop = 0.06
	_sparks(x, player_y - 60, RED)
	_tone(80, 0.10, 0.17)
	if hp <= 0:
		_begin_death(direction, attacker)

func _begin_death(direction: float, attacker: Dictionary) -> void:
	state = "dying"
	player_fallen = true
	death_elapsed = 0.0
	death_facing = -direction if direction != 0 else facing
	death_attacker = attacker
	death_attack_left = maxf(0, attacker.timer) if attacker.get("mode") == "strike" else 0.0
	if not death_attacker.is_empty():
		death_attacker.combo_pending = false
		death_attacker.struck = true
	moving = false
	attack_time = 0.0
	dodge_time = 0.0
	invincible = 0.0
	ext.heavy_time = 0.0
	ext.heavy_pending = false
	ext.guard_timer = 0.0
	# No checkpoint, score or progress writes: this remains a failed attempt.

func _update_death(dt: float) -> void:
	death_elapsed += dt
	clock += dt
	var attacker_end = 0.0
	if not death_attacker.is_empty():
		var view: Node2D = death_attacker.view
		var recovery = "finish_recover" if view.sprite.sprite_frames.has_animation("finish_recover") else "recover"
		attacker_end = death_attack_left + view.animation_length(recovery)
		# Hold the impact positions while the spear follows through; do not run over the fallen player.
		if death_elapsed < death_attack_left:
			death_attacker.mode = "strike"
			death_attacker.timer = death_attack_left - death_elapsed
		else:
			death_attacker.mode = "recover"
			death_attacker.settling = true
			death_attacker.recover_age = death_elapsed - death_attack_left
			death_attacker.timer = maxf(0, attacker_end - death_elapsed)
	if death_elapsed >= maxf(level.player.animation_length("fall"), attacker_end) + FINISH_HOLD:
		particles.clear()
		floaters.clear()
		shake = 0.0
		state = "dead"

func _win() -> void:
	if phase == 7 or state != "play":
		return
	for enemy in enemies:
		if enemy.boss:
			defeated_boss = enemy.duplicate()
			defeated_boss.hp = 0
			defeated_boss.facing = -facing
			break
	phase = 7
	state = "finishing"
	moving = false
	finish_elapsed = 0.0
	var finish_heavy = ext.heavy_time > 0
	finish_attack_left = ext.heavy_time if finish_heavy else attack_time
	ext.guard_timer = 0.0
	dodge_time = 0.0
	invincible = 0.0
	enemies.clear()
	score = 600 + int(240.0 * hp / 6.0) + int(160.0 * clampf(1.0 - maxf(0, combat_seconds - 180) / 360.0, 0, 1))
	best = maxi(best, score)
	_first_clear_pending = not progress.is_cleared("dongling")
	cleared = true
	progress.mark_cleared("dongling", score)
	_save()

func _update_finish(dt: float) -> void:
	finish_elapsed += dt
	clock += dt
	attack_time = maxf(0, attack_time - dt)
	ext.heavy_time = maxf(0, ext.heavy_time - dt)
	var recovery_end: float = finish_attack_left + level.player.animation_length("finish_recover")
	var fall_end: float = level.boss.animation_length("fall")
	if finish_elapsed >= maxf(recovery_end, fall_end) + FINISH_HOLD:
		attack_time = 0.0
		ext.heavy_time = 0.0
		particles.clear()
		floaters.clear()
		shake = 0.0
		_begin_dialogue(story.ending, "victory")

func _save() -> void:
	progress.save_preferences(muted, reduced_motion, best)
	if is_instance_valid(journey) and journey.visible: journey.present()

func _banner(text: String) -> void:
	message = text
	message_time = 5

func _sparks(px: float, py: float, color: Color) -> void:
	for i in 12:
		particles.append({"pos": Vector2(px, py), "vel": Vector2(randf_range(-130, 130), randf_range(-170, -20)), "life": randf_range(0.2, 0.5), "color": color})

func _tone(frequency: float, seconds: float, volume: float) -> void:
	if muted or tone_player == null:
		return
	var frames = int(seconds * 22050)
	var samples = PackedByteArray()
	samples.resize(frames * 2)
	for i in frames:
		var amplitude = sin(TAU * frequency * i / 22050.0) * volume * (1.0 - float(i) / frames)
		samples.encode_s16(i * 2, int(amplitude * 32767))
	var sound = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	sound.data = samples
	tone_player.stream = sound
	tone_player.play()


func _spawn_wave(wave: int, enter_from_right: bool = false) -> void:
	var offset_x = 0.0
	var spawns: Array = level.wave_spawns(wave)
	if enter_from_right and not spawns.is_empty():
		var entrance_x = maxf(camera_x + VIEWPORT_WIDTH + 80, x + 300)
		offset_x = maxf(0, entrance_x - float(spawns[0].origin.x))
	for spawn in spawns:
		_spawn(spawn.origin + Vector2(offset_x, 0), spawn.view)

func _sync_scene() -> void:
	journey.visible = state == "map"
	journey.set_suspended(state != "map" or not window_active or not utility_panel.is_empty())
	journey.set_muted(muted)
	prologue.reduced_motion = reduced_motion
	prologue.set_suspended(state != "prologue")
	prologue.set_muted(muted)
	if tone_player.playing and (muted or state in ["menu", "dead", "dialogue", "victory"]):
		tone_player.stop()
	tone_player.stream_paused = state not in ["play", "finishing", "dying"]
	level.present(self)
	ui.present(self)
