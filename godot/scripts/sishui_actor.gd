extends Node2D
## Authored frames and clock-driven transitions; never advances in _process.
@export var frames: Array[AtlasTexture] = []
@export var walk_frames: Array[AtlasTexture] = []
@export var initial_pose = 0
@export var walk_sequence: Array[int] = []
@export_range(0.0, 0.2) var transition_seconds = 0.12
@export var planted_stops = false
@export var story_frames: Array[AtlasTexture] = []
@export var initial_story_pose = -1
var pose_index = -1
var walk_index = -1
var clip = ""
var base_scale = Vector2.ONE
var last_clip = ""
var blend_since = -1.0
var frame_before: Dictionary = {}

func _ready() -> void:
	base_scale = $Sprite.scale.abs()
	if initial_story_pose >= 0: story_pose(initial_story_pose)
	else: pose(initial_pose)

func story_pose(index: int, mirrored = false) -> void:
	if story_frames.is_empty(): return
	pose_index = -1
	walk_index = -1
	clip = "story-%d-%s" % [index, str(mirrored)]
	_apply(story_frames[clampi(index, 0, story_frames.size() - 1)], mirrored)

func begin_frame() -> void:
	frame_before = {"texture": $Sprite.texture, "offset": $Sprite.offset, "scale": $Sprite.scale}

func pose(index: int) -> void:
	if frames.is_empty(): return
	pose_index = clampi(index, 0, frames.size() - 1)
	walk_index = -1
	clip = "pose-%d" % pose_index
	_apply(frames[pose_index], false)

func walk(distance: float, stride: float, mirrored = false, backwards = false) -> void:
	if walk_frames.is_empty(): return
	var cycle = distance / maxf(stride, 1.0)
	if backwards: cycle = -cycle
	var count = walk_sequence.size() if not walk_sequence.is_empty() else walk_frames.size()
	var index = posmod(int(floor(cycle * count)), count)
	walk_index = walk_sequence[index] if not walk_sequence.is_empty() else index
	pose_index = -1
	clip = "walk-left" if mirrored else "walk-right"
	_apply(walk_frames[walk_index], mirrored)

func _apply(frame: AtlasTexture, mirrored: bool) -> void:
	$Sprite.texture = frame
	var gain: float = frame.get_meta("pose_scale", 1.0)
	var body_scale: Vector2 = frame.get_meta("body_scale", Vector2.ONE)
	$Sprite.scale = base_scale * gain * body_scale * Vector2(-1 if mirrored else 1, 1)
	var pivot: Vector2 = frame.get_meta("pivot", Vector2.ZERO)
	$Sprite.offset = -pivot
	for pair in [["Hand", "hand"], ["OffHand", "off_hand"], ["BladeTip", "blade_tip"], ["Eye", "eye"]]:
		get_node(pair[0]).position = (Vector2(frame.get_meta(pair[1], pivot)) - pivot) * $Sprite.scale

func finish_frame(now: float) -> void:
	if now < blend_since:
		last_clip = ""
		blend_since = -1.0
	if clip != last_clip and not last_clip.is_empty() and not frame_before.is_empty():
		$Previous.texture = frame_before.texture
		$Previous.offset = frame_before.offset
		$Previous.scale = frame_before.scale
		blend_since = now
		# Planting or changing direction is a clean silhouette, without ghost legs.
		if planted_stops and last_clip.begins_with("walk"):
			blend_since = -1.0
	last_clip = clip
	var amount = clampf((now - blend_since) / maxf(transition_seconds, 0.001), 0.0, 1.0) if blend_since >= 0 else 1.0
	$Previous.visible = amount < 1.0
	$Previous.modulate.a = 1.0 - amount
	$Sprite.modulate.a = amount

func anchor(name: String) -> Vector2:
	return get_node(name).global_position

func frame_anchor(index: int, key: String) -> Vector2:
	var frame = frames[index]
	var pivot: Vector2 = frame.get_meta("pivot", Vector2.ZERO)
	return to_global((Vector2(frame.get_meta(key, pivot)) - pivot) * base_scale)
