extends SceneTree
## Run against the actual exported PCK, not the editor's source scene cache.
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
	var scene = load("res://scenes/levels/luoyang_chapter.tscn")
	var game = scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.muted = true
	check(game.get_node("Camera") is Camera2D and root.get_camera_2d() == game.get_node("Camera") and game.get_node("Camera").position == Vector2(480, 270), "exported chapter owns its camera instead of inheriting the first chapter's road offset")
	check(game.overlay.theme.resource_path.ends_with("wuxia-game.tres") and game.buttons[0].theme_type_variation == &"WuxiaPrimary", "exported chapter uses the shared menu theme and primary brush")
	check(game.title.text == "洛阳关" and not game.get_node("UI/Overlay/Panel/Motion").visible and game.get_node("UI/Culture/Card").theme_type_variation == &"WuxiaPaper", "exported entry, settings and culture retain the unified interface")
	check(game.get_node("UI/Header").scene_file_path == "res://scenes/ui/chapter_header.tscn" and game.get_node("UI/Header/Title").get_theme_font_size("font_size") == 30 and game.get_node("UI/Header/Help").text == "操作" and not game.get_node("UI/Progress").visible, "exported chapter retains the common header, three actions and title size without a horizontal rule")
	var header = game.get_node("UI/Header")
	var ink_aligned: bool = header.get_node("TitleInk").get_rect().has_point(header.get_node("Title").get_rect().get_center())
	for action in ["Help", "Mute", "Pause"]:
		ink_aligned = ink_aligned and header.get_node("UtilityInk").get_rect().has_point(header.get_node(action).get_rect().get_center())
	check(ink_aligned, "export keeps the authored ink offsets behind the title and all three actions")
	var anchors_ok = true
	for path in ["World/Rider", "World/MengTan", "World/Archer", "Cutscene/Hero", "Cutscene/MengTan", "Cutscene/HanFu", "Cutscene/HeroTurn", "Cutscene/HeroBinding", "Cutscene/Procession"]:
		var actor = game.get_node(path)
		for i in actor.frames.size():
			var frame = actor.frames[i]
			anchors_ok = anchors_ok and frame.has_meta("ground_pivot")
			actor.pose(i)
			anchors_ok = anchors_ok and actor.get_node("Body/Sprite").offset == -Vector2(frame.get_meta("ground_pivot", Vector2.ZERO))
	check(anchors_ok, "exported actor frames retain every ground anchor and sprite offset")
	var gallop = game.get_node("Hooves").stream
	check(gallop is AudioStreamMP3 and gallop.loop and gallop.resource_path.ends_with("harse-gallop-loop2.mp3") and game.get_node("Hooves").playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "exported hoof channel uses the user-supplied full gallop loop with explicit stream playback")
	var sword = game.get_node("Effects").stream
	check(sword is AudioStreamWAV and sword.resource_path.ends_with("qubodup-whoosh.wav") and sword.loop_mode == AudioStreamWAV.LOOP_DISABLED and is_equal_approx(sword.get_length(), 18794.0 / 44100.0) and game.art.sounds.slash == sword and game.get_node("Effects").playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "exported sword cue uses the complete non-looping user recording and explicit stream playback")
	game.model._begin_play("chase")
	game.model.step(0.3)
	game._sync_world()
	check(not game.get_node("UI/Keys").visible and game.get_node("UI/Header/Health/HP").max_value == 4, "exported chase clears the hint while retaining four-hit HUD rules")
	check(game.rider.position == game.road.project(game.model.lane, 0.0), "exported rider follows the authored player ground line")
	check(game.get_node("World/MengTan").is_visible_in_tree() and game.get_node("World/MengTan/Name").visible and not game.get_node("World/Gate").visible, "exported chase keeps a visible target with the gate behind the camera")
	game.model.step(0.5)
	game._sync_world()
	check(game.model.pursuer.lane < 1.0 and game.get_node("World/MengTan").position.is_equal_approx(game.road.project(game.model.pursuer.lane, game.model.gap)), "exported target follows the moving shared-road lane")
	var s = game.rider.get_node("Body/Sprite")
	check(s.offset.y < -250 and s.scale.y < 1.0, "exported rear rider stays above its hoof anchor")
	game.model._begin_play("chase")
	game.model.next_spawn = INF
	game.model.gap = game.model.CATCH_GAP
	game.model.step(0.02)
	game._sync_world()
	var burst_gap: float = game.model.gap
	check(game.model.phase == "chase" and game.model.breakaways == 1 and game.get_node("UI/Warning").text.contains("加速"), "exported wrong-lane approach accelerates away with visible feedback")
	game.model.step(0.5)
	check(game.model.gap > burst_gap and not game.model.meng_defeated, "exported breakaway opens distance continuously instead of awarding a remote kill")
	game.model.request_lane(1)
	game.model.step(5.0)
	check(game.model.phase == "chase" and game.model.gap > game.model.CLOSE_APPROACH, "exported wrong-lane miss creates a substantial recovery rather than a five-second reset")
	for i in 1000:
		if game.model.phase != "chase": break
		if game.model.lane_time >= game.model.LANE_SECONDS: game.model.request_lane(signi(game.model.pursuer.target_lane - game.model.target_lane))
		game.model.step(0.02)
	check(game.model.phase == "meng_strike" and game.model.meng_defeated, "exported target remains catchable by continuing the same-lane pursuit")
	game.model._story("intro")
	game._sync_world()
	check(game.get_node("Cutscene/Hero").position == game.get_node("Cutscene/HeroRest").position and game.get_node("Cutscene/Hero/Body/Sprite").offset.y < -250, "exported side-view hero remains above the story panel")
	check(game.story_panel.theme_type_variation == &"WuxiaHUD" and game.story_panel.position == Vector2(40, 352) and game.get_node("UI/Story/Advance").theme_type_variation == &"WuxiaPrimary", "exported story card uses first-chapter layout and gold-brush action")
	game.model._story("ambush")
	game.model.phase_clock = 4.4
	game._sync_world()
	check(game.get_node("Cutscene/HeroTurn").pose_index == 6 and game.get_node("Cutscene/HeroTurn").visible, "exported ambush selects the injured returning mounted pose")
	game.model.phase_clock = 1.4
	game._sync_world()
	check(game.get_node("Cutscene/HeroTurn").pose_index == 2 and game.get_node("Cutscene/Gate").visible, "exported pivot retains frontal angle and the gate on the return side")
	game.model.lane = -1.0
	game.model.phase_clock = 6.6
	game._sync_world()
	check(game.rider.position == game.road.project(0.0, 0.0) and game.get_node("World/Gate").visible and game.story_panel.modulate.a == 0.0, "exported return aligns the next center-lane start and clears the story panel")
	game.model._begin_play("chase")
	game.model.elapsed = game.model.CHASE_LIMIT - 8.0
	game._sync_world()
	check(game.get_node("ForkLandscape").visible and game.get_node("ForkLandscape").modulate.a == 1.0, "exported junction is fully visible for the final eight seconds")
	game.model._fail("孟坦逃脱")
	game.model.phase_clock = 2.2
	game._sync_world()
	check(game.get_node("World/MengTan").visible and game.get_node("World/MengTan").position.x > game.get_node("ForkBend").position.x and game.get_node("ForkLandscape/Foliage").visible, "exported escape uses the right fork and foreground foliage")
	game.model._story("ending")
	game.model.phase_clock = 1.8
	game._sync_world()
	var near_gate: Sprite2D = game.get_node("Cutscene/BindingGate")
	check(near_gate.visible and near_gate.texture == game.get_node("Cutscene/Gate").texture and is_equal_approx(near_gate.position.y + near_gate.get_rect().end.y * near_gate.scale.y, game.get_node("Cutscene/BindingGround").position.y) and game.get_node("Cutscene/HeroBinding").position == game.get_node("Cutscene/BindingGround").position, "exported bandaging gate and rider share an architectural ground baseline")
	check(game.get_node("Cutscene/HeroBinding").pose_index == 3 and game.get_node("Cutscene/HeroBinding").visible, "exported ending contains the drawn cloth-tightening pose")
	game.model.phase_clock = 7.0
	game._sync_world()
	check(game.get_node("Cutscene/Procession").visible and game.get_node("Cutscene/HeroBinding").pose_index in [6, 7] and game.get_node("Cutscene/DepartureGate").visible and game.get_node("Cutscene/DepartureGate").scale == near_gate.scale, "exported departure retains the large gate and wheeled caravan following the bound rider")
	check(game.get_node("Cutscene/Procession").frames[0].atlas.resource_path.ends_with("carriage-walk-v2.png") and not ResourceLoader.exists("res://assets/luoyang-art/carriage-walk.png"), "exported caravan uses the first-chapter identity revision and excludes the rejected candidate")
	game.model._begin_play("sprint")
	game.model.step(3.2)
	game._sync_world()
	var arrow = game.model.hazards[0]
	check(game.get_node("UI/WarningBacking") is TextureRect and game.get_node("UI/Warning").get_theme_font_size("font_size") == 17 and game.get_node("UI/Warning").position.y > game.get_node("UI/Stage").position.y + 35, "exported feedback uses the small first-chapter message and ink instead of an oversized rectangle")
	var prop_z = -10000
	for group in ["Flags", "Verge", "Grit"]:
		for prop in game.get_node("Road/" + group).get_children(): prop_z = maxi(prop_z, game.get_node("Road").z_index + prop.z_index)
	check(prop_z < game.get_node("World/Gate").z_index and not game.get_node("ForkLandscape/Foliage").z_as_relative, "exported gate occludes road props while escape foliage retains its independent foreground layer")
	var target = game.hazard_nodes[arrow.id].get_node("Target")
	check(arrow.phase == "locked" and arrow.lock_seconds == 0.75 and target.get_node("Locked").visible and target.get_node("ReleaseBar").visible, "exported opening shot retains the longer lock and authored shape/countdown")
	arrow.phase = "flying"
	arrow.distance = 8.0
	arrow.age = 3.5
	game._sync_world()
	var projectile = game.hazard_nodes[arrow.id]
	check(projectile.get_node("Flight/Sprite").texture.atlas.resource_path.ends_with("war-arrow-incoming.png") and projectile.get_node("Flight").visible and projectile.get_node("Wake/Trail").points.size() == 4 and not projectile.get_node("Shaft").visible, "exported projectile uses the generated arrow and perspective wake instead of the old line")
	game.reduced_motion = true
	game._sync_world()
	check(projectile.get_node("Flight").visible and not projectile.get_node("Wake").visible and not projectile.get_node("Flight/Ghost").visible and projectile.get_node("Target/Locked").visible, "exported reduced-motion setting retains real arrow and warning without decorative motion")
	var previous_distance: float = arrow.distance
	game.model.step(0.04)
	check(previous_distance - arrow.distance > 3.7 and projectile.z_index > game.get_node("World/Gate").z_index, "exported arrows really fly faster and remain in front of the gate")
	game.reduced_motion = false
	game.model._begin_play("chase")
	for lane in [-1, 0, 1]:
		game.model._add_hazard("barricade", lane)
		game.model.hazards[-1].distance = -17.8
		game.model.hazards[-1].resolved = true
	game._sync_world()
	var offscreen = true
	for h in game.model.hazards:
		var sprite: Sprite2D = game.hazard_nodes[h.id].get_node("Sprite")
		offscreen = offscreen and not (sprite.global_transform * sprite.get_rect()).intersects(Rect2(0, 0, 960, 540))
	check(offscreen, "exported foreground barricades leave the entire viewport before retirement")
	game.queue_free()
	await process_frame
	print("LUOYANG EXPORTED PACK CHECKS: %d; failures: %d" % [checks, failures])
	quit(1 if failures else 0)
