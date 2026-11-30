@tool
extends Control
## Shared authored layout; chapters configure only their title and health capacity.
@export var chapter_title: String = "东岭关":
	set(value):
		chapter_title = value
		if is_node_ready(): $Title.text = value
@export var show_health_bar: bool = true:
	set(value):
		show_health_bar = value
		if is_node_ready(): _configure_health()
@export_range(1, 20, 1) var health_capacity: int = 6:
	set(value):
		health_capacity = maxi(1, value)
		if is_node_ready(): _configure_health()

func _ready() -> void:
	$Title.text = chapter_title
	_configure_health()

func _configure_health() -> void:
	for path in ["Rule", "Under", "Trail", "HP"]:
		get_node("Health/" + path).visible = show_health_bar
	if not show_health_bar:
		$Health/RestGain.hide()
		$Health/LowHealth.hide()
	for path in ["Under", "Trail", "HP"]:
		var bar: TextureProgressBar = get_node("Health/" + path)
		bar.max_value = health_capacity
		bar.value = health_capacity
