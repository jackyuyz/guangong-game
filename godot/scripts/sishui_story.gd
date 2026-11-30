extends Node2D
## Authored arrival/farewell actors and markers; every frame samples session time.
const Session = preload("res://scripts/sishui_model.gd")

func _root() -> Node: return get_parent()

func render(m: RefCounted) -> void:
	var outside: bool = m.phase in ["intro", "arrival", "departure", "result"]
	visible = outside
	_root().get_node("Room").visible = not outside
	_root().get_node("World").visible = not outside
	var fade = 0.0
	if m.phase == "arrival": fade = smoothstep(Session.ARRIVAL_DOOR_SECONDS, Session.ARRIVAL_SECONDS, m.clock)
	elif m.phase == "entering": fade = 1.0 - smoothstep(0.0, 0.30, m.clock)
	elif m.phase == "farewell": fade = smoothstep(4.7, Session.FAREWELL_SECONDS, m.clock)
	elif m.phase == "departure": fade = 1.0 - smoothstep(0.0, 0.30, m.clock)
	_root().get_node("UI/Root/Transition").color.a = fade
	if not outside: return
	var camera: Camera2D = _root().get_node("Camera")
	camera.position = Vector2(480, 270)
	camera.zoom = Vector2.ONE
	camera.force_update_scroll()
	for actor in [$Hero, $BianXi, $Monk]: actor.begin_frame()
	$Hero.visible = m.phase != "result"
	$Carriage.visible = m.phase != "result"
	$BianXi.visible = m.phase in ["intro", "arrival"]
	$BianXi.position = $HostPlace.position
	$BianXi.story_pose(0 if m.clock < 1.5 else 1)
	$Monk.position = $MonkPlace.position
	$Monk.story_pose(4 if m.phase in ["intro", "arrival"] else 7, true)
	$Hero.position = $HeroStart.position
	$Hero.story_pose(0)
	$Carriage.position = $CartStart.position
	var cart_distance = 0.0
	if m.phase == "arrival":
		var amount = smoothstep(0.0, Session.ARRIVAL_PARK_SECONDS, m.clock)
		$Carriage.position = $CartStart.position.lerp($CartPark.position, amount)
		cart_distance = $CartStart.position.distance_to($Carriage.position)
		if m.clock < Session.ARRIVAL_PARK_SECONDS:
			_move($Hero, [$HeroStart.position, $EscortStart.position], m.clock, Session.ARRIVAL_PARK_SECONDS, 260.0)
		elif m.clock < Session.ARRIVAL_APPROACH_START:
			$Hero.position = $EscortStart.position
			$Hero.story_pose(0)
		else:
			_move($Hero, [$EscortStart.position, $DoorApproach.position, $Door.position], m.clock - Session.ARRIVAL_APPROACH_START, Session.ARRIVAL_DOOR_SECONDS - Session.ARRIVAL_APPROACH_START, 225.0)
			if m.clock >= Session.ARRIVAL_DOOR_SECONDS: $Hero.story_pose(0)
	elif m.phase == "departure":
		$Carriage.position = $CartPark.position
		if m.clock < 1.5:
			_move($Hero, [$Door.position, $DoorApproach.position, $EscortStart.position], m.clock - 0.15, 1.35, 225.0)
		else:
			var amount = smoothstep(1.5, Session.DEPARTURE_SECONDS, m.clock)
			$Carriage.position = $CartPark.position.lerp($CartExit.position, amount)
			cart_distance = $CartPark.position.distance_to($Carriage.position)
			_move($Hero, [$EscortStart.position, $EscortExit.position], m.clock - 1.5, Session.DEPARTURE_SECONDS - 1.5, 250.0)
		$Monk.story_pose(6 if m.clock < 0.8 else 7, true)
	$Carriage.pose(int(cart_distance / 20.0) % 4)
	$Blade.visible = $Hero.visible
	$Blade.position = to_local($Hero.anchor("OffHand"))
	$Blade.scale.x = absf($Blade.scale.x) * (-1.0 if $Hero/Sprite.scale.x < 0 else 1.0)
	for actor in [$Hero, $BianXi, $Monk]: actor.finish_frame(m.elapsed)

func apply_interior(m: RefCounted) -> void:
	var w = _root().get_node("World")
	var t: float = m.clock
	var hero = w.get_node("Hero")
	var monk = w.get_node("Monk")
	var carried = w.get_node("CarriedBlade")
	var leaning = w.get_node("LeaningBlade")
	if m.phase == "entering":
		_move(hero, [w.get_node("RoomEntrance").position, w.get_node("SeatApproach").position, w.homes.Hero], t - 0.3, 1.5, 225.0)
		if t >= 1.8:
			hero.story_pose(0 if t < 1.95 else 1 if t < 2.2 else 2)
		if t >= 2.75: hero.pose(0)
		w.get_node("BianXi").story_pose(3)
		if t >= 2.65: w.get_node("BianXi").pose(0)
		monk.story_pose(4)
		_move(w.get_node("Server"), [w.get_node("ServerServe").position, w.homes.Server], t - 1.0, 1.4, 160.0)
		if t >= 2.4: w.get_node("Server").pose(4)
		carried.visible = t < 2.5
		leaning.visible = t >= 2.5
		carried.position = w.to_local(hero.anchor("OffHand"))
		if t >= 2.2 and t < 2.5:
			var rest = leaning.position - carried.get_rect().get_center() * carried.scale
			carried.position = carried.position.lerp(rest, smoothstep(2.2, 2.5, t))
	elif m.phase == "seated":
		hero.pose(0)
		leaning.visible = true
		carried.visible = false
	else:
		w.get_node("BianXi").pose(7)
		hero.z_index = 9
		monk.z_index = 2 if monk.position.y < 425.0 else 9
		if t < 1.25:
			_move(hero, [w.get_node("HeroFight").position, w.get_node("HeroFarewell").position], t - 0.2, 1.05, 225.0)
		else:
			hero.position = w.get_node("HeroFarewell").position
			hero.story_pose(0 if t < 1.55 else 4 if t < 1.85 else 5 if t < 2.25 else 6 if t < 2.85 else 5 if t < 3.2 else 7)
		_move(monk, [w.get_node("MonkReveal").position, w.get_node("HeroExit").position, w.get_node("MonkFarewell").position], t - 0.1, 1.3, 225.0)
		monk.z_index = 2 if monk.position.y < 425.0 else 9
		if t >= 1.4: monk.story_pose(4 if t < 1.9 else 5 if t < 2.6 else 6 if t < 3.2 else 7, true)
		leaning.position = w.get_node("FarewellBladeRest").position
		leaning.visible = t >= 1.25 and t < 3.25
		carried.visible = not leaning.visible
		carried.z_index = 9
		carried.position = w.to_local(hero.anchor("OffHand"))
		if t >= 3.25 and t < 3.45:
			var rest = leaning.position - carried.get_rect().get_center() * carried.scale
			carried.position = rest.lerp(carried.position, smoothstep(3.25, 3.45, t))
		if t >= 3.45:
			_move(hero, [w.get_node("HeroFarewell").position, w.get_node("RoomExit").position], t - 3.45, 1.3, 260.0)
			carried.position = w.to_local(hero.anchor("OffHand"))
		for guard in [w.get_node("Curtain/Guard1"), w.get_node("Curtain/Guard2")]: guard.visible = false
	carried.scale.x = absf(carried.scale.x) * (-1.0 if hero.get_node("Sprite").scale.x < 0 else 1.0)

func _move(actor: Node2D, points: Array, t: float, duration: float, stride: float) -> void:
	_root().get_node("World")._move(actor, points, t, duration, stride, true)

func hooves_moving(m: RefCounted) -> bool:
	return (m.phase == "arrival" and m.clock < Session.ARRIVAL_PARK_SECONDS) or (m.phase == "departure" and m.clock > 1.5)
