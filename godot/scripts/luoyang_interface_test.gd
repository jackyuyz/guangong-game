extends SceneTree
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
	var game = load("res://scenes/levels/luoyang_chapter.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	await process_frame
	check(game.overlay.get_theme().resource_path.ends_with("wuxia-game.tres") and game.title.get_theme_font("font").resource_path.ends_with("wuxia-display-font.tres"), "chapter uses the shared silk, body font and display font")
	check(game.buttons[0].theme_type_variation == &"WuxiaPrimary" and not game.title.text.contains("原型"), "entry uses the shared primary brush and chapter title")
	check(not game.get_node("UI/Overlay/Panel/Motion").visible and not game.get_node("UI/Overlay/Panel/Prototype").visible, "prototype labels and native switch are retired")
	var first_hud = load("res://scenes/ui/combat_hud.tscn").instantiate()
	root.add_child(first_hud)
	first_hud.hide()
	await process_frame
	for pair in [["Help", "Help"], ["Mute", "Mute"], ["Pause", "Pause"]]:
		var button: Button = game.get_node("UI/Header/" + pair[0])
		var reference: Button = first_hud.get_node("Header/"+pair[1])
		check(button.get_rect() == reference.get_rect() and button.get_theme_font("font") == reference.get_theme_font("font") and button.get_theme_font_size("font_size") == reference.get_theme_font_size("font_size") and button.get_theme_stylebox("normal") is StyleBoxEmpty and button.get_theme_stylebox("pressed") == reference.get_theme_stylebox("pressed"), pair[0] + " matches the first chapter's position, calligraphy and transparent brush button")
		check(game.get_node("Interface").hover_styles.has(button) and button.get_meta("action") == reference.get_meta("action") and button.focus_mode == Control.FOCUS_NONE, pair[0] + " reuses brush feedback and preserves native mouse actions without stealing lane input")
	check(game.get_node("UI/Header/UtilityRule2").get_rect() == first_hud.get_node("Header/UtilityRule2").get_rect() and not game.get_node("UI/Header").visible, "matching brush divider stays hidden with the entry HUD")
	check(game.get_node("UI/Header/UtilityInk").texture == first_hud.get_node("Header/TitleInk").texture and game.get_node("UI/Header/UtilityInk").mouse_filter == Control.MOUSE_FILTER_IGNORE and not game.get_node("UI/Header").visible, "existing title ink supports contrast without covering button input or appearing on entry")
	var header_title: Label = game.get_node("UI/Header/Title")
	var reference_title: Label = first_hud.get_node("Header/Title")
	check(game.get_node("UI/Header").scene_file_path == "res://scenes/ui/chapter_header.tscn" and header_title.get_rect() == reference_title.get_rect() and header_title.get_theme_font_size("font_size") == reference_title.get_theme_font_size("font_size") and header_title.get_theme_font("font") == reference_title.get_theme_font("font"), "both chapters share the authored header and identical title typography and geometry")
	check(game.get_node("UI/Header/Health").get_rect() == first_hud.get_node("Header/Health").get_rect() and game.get_node("UI/Header/Health/Ink").get_rect() == first_hud.get_node("Header/Health/Ink").get_rect() and not game.get_node("UI/Header").has_node("Extensions"), "shared portrait and health layout does not invent a second-chapter charged skill")
	check(not game.get_node("UI/Progress").visible and game.get_node("UI/Stage").position.y > reference_title.get_rect().end.y + 20 and game.get_node("UI/StageInk").position.y >= 70 and game.get_node("UI/StageInk").get_rect().has_point(game.get_node("UI/Stage").get_rect().get_center()), "chapter-only pursuit status and its ink sit below the common title without a full-width rule")
	first_hud.free()
	game.overlay_guard = 0.0
	game._open_settings()
	check(game.settings_open and game.get_node("UI/Overlay/Settings").visible and not game.get_node("UI/Overlay/Panel").visible, "settings replaces the menu under one shade")
	check(game.get_viewport().gui_get_focus_owner() == game.get_node("UI/Overlay/Settings/Sound/Off"), "settings focuses the current sound choice")
	game.overlay_guard = 0.0
	var changes: Array = []
	game.preferences_changed.connect(func(a, b): changes.append([a, b]))
	game._set_motion(true)
	game._set_motion(true)
	game._set_sound(true)
	check(changes.size() == 1 and game.reduced_motion, "grouped preferences are idempotent")
	game._show_help(true)
	check(game.help_open and not game.settings_open and not game.get_node("UI/Overlay/Settings").visible, "guide replaces settings without a second modal")
	game.overlay_guard = 0.0
	game._close_help()
	check(game.settings_open and game.get_viewport().gui_get_focus_owner() == game.get_node("UI/Overlay/Settings/Help"), "guide returns to its settings focus")
	game.overlay_guard = 0.0
	game._close_settings()
	check(game.model.state == "ready" and game.overlay.visible, "entry settings cannot start a chapter")
	game.begin_chapter()
	game.model._begin_play("tutorial")
	game._sync_world()
	check(game.get_node("UI/Keys").visible and not game.get_node("UI/Footer").visible, "tutorial displays one brief lane hint")
	game.model._begin_play("chase")
	game._sync_world()
	game.overlay_guard = 0.0
	var help_frozen = [game.model.elapsed, game.model.phase_clock, game.model.lane]
	game.get_node("UI/Header/Help").pressed.emit()
	game._process(1.0)
	check(game.help_open and game.help_from_header and game.overlay.visible and game.model.state == "paused", "header operation button opens the chapter-specific guide and pauses gameplay")
	var lane_key = InputEventKey.new()
	lane_key.physical_keycode = KEY_A
	lane_key.pressed = true
	game._input(lane_key)
	game.get_node("UI/Header/Help").pressed.emit()
	check([game.model.elapsed, game.model.phase_clock, game.model.lane] == help_frozen, "guide freezes pursuit and lane input, including repeated header clicks")
	game.overlay_guard = 0.0
	game._close_help()
	check(not game.help_open and game.model.state == "paused" and game.buttons[0].has_focus(), "closing header help returns to an explicit focused resume step")
	game.overlay_guard = 0.0
	game._toggle_pause()
	check(game.model.state == "running", "resuming header help returns to the same chase")
	game.model._story("intro")
	game.model.phase_clock = 2.0
	game._sync_world()
	game.overlay_guard = 0.0
	var guide_key = InputEventKey.new()
	guide_key.physical_keycode = KEY_F1
	guide_key.pressed = true
	game._input(guide_key)
	game._process(0.5)
	check(game.help_open and game.model.state == "paused" and game.model.resume_kind == "story" and game.model.phase_clock == 2.0, "F1 opens the same guide while freezing the exact cinematic frame")
	game.overlay_guard = 0.0
	game._close_help()
	game.overlay_guard = 0.0
	game._toggle_pause()
	check(game.model.state == "story" and game.model.phase_clock == 2.0, "guide close and resume preserve cinematic continuity")
	game.model._begin_play("chase")
	game._sync_world()
	game.get_node("UI/Header/Mute").pressed.emit()
	check(not game.muted and game.get_node("UI/Header/Mute").text == "静音" and game.get_node("UI/Header").visible, "sound click unmutes once and uses the first chapter's action label")
	game.get_node("UI/Header/Mute").pressed.emit()
	check(game.muted and game.get_node("UI/Header/Mute").text == "开声", "sound click mutes once and offers the matching unmute action")
	check(not game.get_node("UI/Keys").visible and not game.get_node("UI/Footer").visible, "chase retires the persistent keyboard strip")
	game.model._begin_play("sprint")
	game.model.step(2.0)
	game._sync_world()
	check(game.get_node("UI/Keys").visible, "first arrow briefly explains locked-route dodging")
	game.model.elapsed = 5.6
	game._sync_world()
	check(not game.get_node("UI/Keys").visible, "later arrows leave the road clear of help text")
	game.model.hp = 1
	game._sync_world()
	check(game.get_node("UI/Header/Health/HP").value == 1 and game.get_node("UI/Header/Health/HP").max_value == 4 and game.get_node("UI/Header/Health/LowHealth").visible, "first-chapter HP brush displays four-hit rules and low health")
	game.overlay_guard = 0.0
	game.get_node("UI/Header/Pause").pressed.emit()
	check(game.model.state == "paused" and not game.get_node("Interface").allowed(game.get_node("UI/Header/Pause")), "native HUD pause opens one modal and blocks covered controls")
	var frozen = [game.model.elapsed, game.model.phase_clock, game.model.lane]
	game.overlay_guard = 0.0
	game._open_settings()
	game._process(1.0)
	check([game.model.elapsed, game.model.phase_clock, game.model.lane] == frozen, "settings keeps gameplay and arrow timers paused")
	game.overlay_guard = 0.0
	game._close_settings()
	check(game.model.state == "paused" and game.overlay.visible, "closing settings preserves an explicit resume step")
	game.overlay_guard = 0.0
	game._confirm_exit()
	game._sync_interface()
	check(game.buttons[1].has_focus() and game.buttons[1].theme_type_variation == &"WuxiaPrimary" and game.buttons[0].theme_type_variation == &"WuxiaDanger", "exit confirmation focuses the safe brush action")
	game._cycle_focus(1)
	check(game.buttons[0].has_focus(), "exit focus loops inside the two choices")
	game._cancel_exit()
	game.model.victory_locked = true
	game.model._story("ending")
	game.model._next_story()
	game._sync_world()
	check(game.get_node("UI/Culture").visible and not game.story_panel.visible, "culture uses the shared paper reading panel")
	game._process(0.0)
	game.overlay_guard = 0.15
	game._process(0.3)
	check(not game.get_node("UI/Culture/Card/Advance").disabled, "static culture button unlocks after transition guard")
	game.model.seconds = 66.0
	game._advance_story()
	check(game.model.state == "complete" and game.get_node("UI/Overlay/Panel/Seal").visible and not game.result_details, "result shows the first-chapter clear stamp with collapsed stats")
	game.overlay_guard = 0.0
	game._overlay_action(1)
	check(game.result_details and game.description.text.contains("66.0") and game.model.state == "complete", "expanding stats cannot restart the chapter")
	game.save_notice = "本次进度未能保存"
	game._sync_world()
	check(game.get_node("UI/SaveNotice").text == game.save_notice and game.get_node("UI/Footer").visible and not game.get_node("UI/Keys").visible, "save failure remains visible outside collapsed stats")
	game.overlay_guard = 0.0
	game._open_settings()
	game.overlay_guard = 0.0
	game.get_node("UI/Overlay/Settings/Close").pressed.emit()
	check(game.model.state == "complete" and game.get_node("UI/Overlay/Panel").is_visible_in_tree() and game.buttons[0].is_visible_in_tree(), "result settings returns to visible completion actions")
	for phase in ["chase", "sprint", "escape"]:
		game.begin_chapter()
		game.model._begin_play("chase")
		if phase == "sprint":
			game.model.hp = 3
			game.model._begin_play("sprint")
		if phase == "escape": game.model._fail("孟坦逃脱")
		else:
			game.model.hp = 1
			game.model._hit("arrow" if phase == "sprint" else "barricade")
		game.model.step(5.0)
		game._process(0.0)
		check(game.model.state == "failed" and game.buttons[0].is_visible_in_tree(), phase + " failure shows retry before opening settings")
		game.overlay_guard = 0.0
		game.get_node("UI/Overlay/Panel/SettingsAction").pressed.emit()
		game.overlay_guard = 0.0
		game.get_node("UI/Overlay/Settings/Close").pressed.emit()
		check(game.model.state == "failed" and game.overlay.visible and game.get_node("UI/Overlay/Panel").is_visible_in_tree() and game.buttons[0].is_visible_in_tree() and game.buttons[2].is_visible_in_tree(), phase + " settings Done restores visible retry and return actions")
		game.overlay_guard = 0.0
		game._open_settings()
		game.overlay_guard = 0.0
		game.get_node("UI/Overlay/Settings/Help").pressed.emit()
		game.overlay_guard = 0.0
		game._close_help()
		game.overlay_guard = 0.0
		var close_key = InputEventKey.new()
		close_key.physical_keycode = KEY_ESCAPE
		close_key.pressed = true
		game._input(close_key)
		check(not game.settings_open and not game.help_open and game.buttons[0].is_visible_in_tree() and game.get_viewport().gui_get_focus_owner() == game.get_node("UI/Overlay/Panel/SettingsAction"), phase + " nested guide and Escape return to a visible focused failure menu")
		game.embedded = true
		var returns: Array = []
		var on_return = func(): returns.append(true)
		game.return_requested.connect(on_return)
		game.overlay_guard = 0.0
		game._overlay_action(2)
		check(returns.size() == 1, phase + " restored return action reaches the host")
		game.return_requested.disconnect(on_return)
		game.overlay_guard = 0.0
		game._overlay_action(0)
		check(game.model.state == "running" and not game.overlay.visible and game.model.hp == (3 if phase == "sprint" else 4), phase + " restored retry preserves the correct checkpoint health")
	var font = load("res://assets/ui/wuxia-reading-font.ttf")
	var text = FileAccess.get_file_as_string("res://scripts/luoyang_chapter.gd") + FileAccess.get_file_as_string("res://scenes/levels/luoyang_chapter.tscn") + FileAccess.get_file_as_string("res://scripts/luoyang_story.gd") + FileAccess.get_file_as_string("res://scripts/luoyang_finale.gd")
	var missing = ""
	for i in text.length():
		var code = text.unicode_at(i)
		if code >= 0x4e00 and code <= 0x9fff and not font.has_char(code) and text[i] not in missing: missing += text[i]
	check(missing.is_empty(), "shared reading font covers all chapter text: " + missing)
	game.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	print("LUOYANG INTERFACE CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
