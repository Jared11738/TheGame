extends Camera2D
## A fixed camera that always shows the whole stage: both sides and the gap
## between them. It re-fits when the window is resized, so both players can
## always see each other across the gap.

## The part of the world that must stay in view (world pixels).
@export var stage_rect: Rect2 = Rect2(-1150.0, -560.0, 2300.0, 1120.0)


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var view_size := get_viewport_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return
	var z := minf(view_size.x / stage_rect.size.x, view_size.y / stage_rect.size.y)
	zoom = Vector2(z, z)
	global_position = stage_rect.get_center()
