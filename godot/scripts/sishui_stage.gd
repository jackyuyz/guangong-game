extends Node2D
## Model time drives curves, gait frames, pose blends, props and camera together.
const Session = preload("res://scripts/sishui_model.gd")
var homes: Dictionary = {}
var routes: Dictionary = {}
var throw_position = Vector2.ZERO
var camera_key = ""
var camera_from = Vector2(480, 270)
var camera_zoom_from = Vector2.ONE
var camera_since = 0.0
var walking = false

func _ready() -> void:
	for name in ["Hero", "BianXi", "Monk", "Server", "Cup"]:
		homes[name] = get_node(name).position
	homes.left = $Curtain/Left.position
	homes.right = $Curtain/Right.position
	homes.cup_scale = $Cup/Sprite.scale
	homes.carried_scale = $CarriedBlade.scale

func render(m: RefCounted) -> void:
	walking = false
	var p: String = m.phase
	var t: float = m.clock
	var revealed: bool = m.revealed()
	for name in ["Hero", "BianXi", "Monk", "Server"]:
		get_node(name).begin_frame()
		get_node(name).position = homes[name]
		get_node(name).modulate = Color.WHITE
	$Hero.z_index = 8
	$Monk.z_index = 2
	$CarriedBlade.z_index = 7
	$LeaningBlade.position = $BladeRest.position
	$Hero.pose(0)
	$BianXi.pose(0)
	$Monk.pose(0)
	$Server.pose(4)
	var carrying: bool = p in ["expose", "reveal"] or (p == "control" and t > 0.25) or (p == "ready" and t < Session.FIGHT_ARRIVAL + 0.08)
	$LeaningBlade.visible = not carrying and p not in ["ready", "throw", "victory", "result"] and not revealed
	$CarriedBlade.visible = carrying
	var opening = 0.0
	var cup_amount = 0.0
	if p == "search":
		if m.hint_target() == "monk": $Monk.pose(1)
		elif m.hint_target() == "server": $Server.pose(6)
		elif m.hint_target() == "cup": $BianXi.pose(1)
	elif p == "inspect":
		$Hero.pose(1)
		match m.inspected:
			"cup":
				$BianXi.pose(1 if t < 0.7 or t > 1.65 else 2)
				$Server.pose(6 if t > 0.8 else 4)
				cup_amount = smoothstep(0.55, 1.0, t) * (1.0 - smoothstep(1.55, 2.0, t))
			"server": $Server.pose(5 if t > 0.65 else 4)
			"monk":
				$Monk.pose(1 if t > 0.35 else 0)
				if t > 1.0: opening = sin(minf(t - 1.0, 0.65) * PI / 0.65) * 0.025
	elif p in ["toast_ready", "toast"]:
		$BianXi.pose(1 if p == "toast_ready" else 2)
		$Server.pose(6)
		cup_amount = smoothstep(0.0, 0.45, t) if p == "toast" else 0.0
	elif p == "control":
		$BianXi.pose(2 if t < Session.APPROACH_END else 3)
		$Server.pose(6)
		if t < Session.APPROACH_START:
			$Hero.pose(1 if t < 0.14 else 2)
		else:
			$Hero.z_index = 5
			$CarriedBlade.z_index = 5
			_move($Hero, [homes.Hero, $HeroPassage.position, $HeroControl.position], t - Session.APPROACH_START, Session.APPROACH_END - Session.APPROACH_START, 260.0, true)
			if t >= Session.APPROACH_END:
				$Hero.pose(4)
				_join_wrists()
		cup_amount = 1.0 - smoothstep(Session.APPROACH_END - 0.22, Session.APPROACH_END + 0.14, t)
	elif p in ["expose", "reveal"]:
		$Hero.z_index = 5
		$CarriedBlade.z_index = 5
		$Hero.pose(4)
		$BianXi.pose(3)
		_join_wrists()
		$Server.pose(7)
		if p == "reveal":
			_move($Monk, [homes.Monk, $MonkPassage.position, $MonkReveal.position], t, Session.MONK_ARRIVAL, 250.0, true)
			if t >= Session.MONK_ARRIVAL: $Monk.pose(2 if t < Session.CURTAIN_PULL else 3)
			_move($Server, [homes.Server, $ServerAway.position], t, 1.0, 60.0, false, true)
			if t >= 1.0: $Server.pose(7)
			opening = smoothstep(Session.CURTAIN_PULL, Session.REVEAL_SECONDS, t)
	elif revealed:
		opening = 1.0
		$Hero.position = $HeroFight.position
		$Hero.pose(5)
		$BianXi.position = $BianFight.position
		$BianXi.pose(4)
		if p == "ready":
			_move($Hero, [$HeroControl.position, $HeroExit.position, $HeroFight.position], t, Session.FIGHT_ARRIVAL, 260.0, true)
			$Hero.z_index = 5 if $Hero.position.y < $HeroExit.position.y else 8
			$CarriedBlade.z_index = $Hero.z_index
			if t >= Session.FIGHT_ARRIVAL: $Hero.pose(5)
			if t < 0.25:
				$BianXi.position = homes.BianXi
				$BianXi.pose(4)
			else:
				_move($BianXi, [homes.BianXi, $BianFight.position], t - 0.25, 1.1, 64.0, false)
				if t >= 1.35: $BianXi.pose(4)
		$Monk.pose(3)
		$Monk.position = $MonkReveal.position
		$Server.pose(7)
		$Server.position = $ServerAway.position
		if p == "throw":
			$BianXi.pose(4 if t < Session.HAMMER_RELEASE else 5)
			if m.attempted: $Hero.pose(6)
		elif p == "victory":
			$Hero.pose(6 if t < 0.55 else 7 if t < 1.3 else 5)
			$BianXi.pose(6 if t < 1.3 else 7)
		elif p == "result": $BianXi.pose(7)
	$Cup.position = homes.Cup.lerp(to_local($BianXi.frame_anchor(2, "hand") + Vector2(-1, -5)), cup_amount)
	$Cup/Sprite.scale = homes.cup_scale
	$CarriedBlade.scale = homes.carried_scale * Vector2(-1 if $Hero/Sprite.scale.x < 0 else 1, 1)
	var hand: Vector2 = to_local($Hero.anchor("OffHand"))
	if p == "control" and t < Session.APPROACH_START:
		var pickup: Vector2 = $LeaningBlade.position - $CarriedBlade.get_rect().get_center() * $CarriedBlade.scale
		$CarriedBlade.position = pickup.lerp(hand, smoothstep(0.25, Session.APPROACH_START, t))
		$CarriedBlade.rotation = lerpf($LeaningBlade.rotation, 0.0, smoothstep(0.25, Session.APPROACH_START, t))
	else:
		$CarriedBlade.position = hand
		$CarriedBlade.rotation = 0.0
	$CarriedBlade.modulate.a = 1.0 - smoothstep(Session.FIGHT_ARRIVAL, Session.FIGHT_ARRIVAL + 0.08, t) if p == "ready" else 1.0
	$Curtain/Left.position = homes.left - Vector2(9, 0) * opening
	$Curtain/Right.position = homes.right + Vector2(9, 0) * opening
	$Curtain/Left.scale.x = lerpf(1.0, 0.30, opening)
	$Curtain/Right.scale.x = lerpf(1.0, 0.30, opening)
	for name in ["Guard1", "Guard2"]:
		get_node("Curtain/" + name).visible = opening > 0.35
		get_node("Curtain/" + name).modulate.a = 1.0 if p != "victory" else clampf(1.3 - t * 0.35, 0.0, 1.0)
	_sync_hammer(m)
	if p in ["entering", "seated", "farewell"]:
		get_parent().get_node("Courtyard").apply_interior(m)
	for name in ["Hero", "BianXi", "Monk", "Server"]: get_node(name).finish_frame(m.elapsed)
	_sync_camera(m)

func _move(actor: Node2D, points: Array, t: float, duration: float, stride: float, face_path: bool, backwards = false) -> void:
	var key = str(points)
	if not routes.has(key):
		var curve = Curve2D.new()
		curve.bake_interval = 4.0
		for i in points.size():
			var tangent = Vector2.ZERO
			if i > 0 and i + 1 < points.size(): tangent = (points[i + 1] - points[i - 1]) * 0.14
			curve.add_point(points[i], -tangent, tangent)
		routes[key] = curve
	var route: Curve2D = routes[key]
	var length = route.get_baked_length()
	if t > 0.0 and t < duration and length > 0.0: walking = true
	var distance = length * smoothstep(0.0, duration, t)
	actor.position = route.sample_baked(distance, true)
	var tangent = route.sample_baked(minf(length, distance + 2), true) - route.sample_baked(maxf(0, distance - 2), true)
	# Half cycles allow a deliberate final step on either planted foot.
	var cycles = maxf(0.5, roundf(length / stride * 2.0) / 2.0)
	actor.walk(distance, length / cycles, face_path and tangent.x < 0, backwards)

func _join_wrists() -> void:
	$Hero.global_position += $BianXi.anchor("Hand") - $Hero.anchor("Hand")

func _sync_hammer(m: RefCounted) -> void:
	var p: String = m.phase
	var t: float = m.clock
	var launch: Vector2 = to_local($BianXi.anchor("Hand"))
	var contact: Vector2 = to_local($Hero.frame_anchor(6, "blade_tip"))
	$HammerFrom.position = launch
	$HammerContact.position = contact
	$Spark.position = contact
	$Hammer.visible = (p == "ready" and t >= Session.CHAIN_DRAW) or p == "throw" or (p == "victory" and t < 0.65)
	$Chain.visible = (p == "ready" and t >= Session.CHAIN_DRAW) or p == "throw"
	$Spark.visible = p == "victory" and t >= Session.CONTACT_TIME and t < 0.32
	$Spark.scale = Vector2.ONE * (0.5 + t * 2.0)
	$Hammer.position = launch
	if p == "throw":
		var flight = clampf((t - Session.HAMMER_RELEASE) / (Session.BLOCK_END - Session.HAMMER_RELEASE), 0, 1)
		$Hammer.position = launch.lerp(contact, flight) + Vector2(0, -sin(PI * flight) * 24.0)
		throw_position = $Hammer.position
	elif p == "victory":
		if t < Session.CONTACT_TIME: $Hammer.position = throw_position.lerp(contact, t / Session.CONTACT_TIME)
		else: $Hammer.position = contact.lerp($HammerAway.position, minf((t - Session.CONTACT_TIME) / 0.55, 1.0))
	$Hammer/Sprite.self_modulate = Color(1.35, 1.2, 0.85) if p == "throw" and t >= Session.BLOCK_START else Color.WHITE
	$Hammer.rotation = t * 2.0 if p in ["throw", "victory"] else 0.0
	$Chain.points = PackedVector2Array([launch, $Hammer.position])

func _sync_camera(m: RefCounted) -> void:
	var camera: Camera2D = get_parent().get_node("Camera")
	var focus = Vector2(480, 270)
	var zoom = 1.0
	if m.phase == "inspect":
		if m.inspected == "cup":
			focus = $CupFocus.position
			zoom = 1.35
		elif m.inspected == "server":
			focus = $ServerFocus.position
			zoom = 1.48
		else:
			focus = $MonkFocus.position
			zoom = 1.13
	elif m.phase in ["control", "expose", "reveal"]:
		focus = $CounterFocus.position
		zoom = 1.13
	var key: String = m.phase + m.inspected
	if key != camera_key or m.elapsed < camera_since:
		camera_key = key
		camera_from = camera.position
		camera_zoom_from = camera.zoom
		camera_since = m.elapsed
	var amount = smoothstep(0.0, 0.32, m.elapsed - camera_since)
	camera.position = camera_from.lerp(focus, amount)
	camera.zoom = camera_zoom_from.lerp(Vector2.ONE * zoom, amount)
	camera.force_update_scroll()
