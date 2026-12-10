extends Camera2D
## Frames the room that YOUR player is in and slides to the next room when they
## walk through a door. It only follows the player controlled on this machine,
## so each player sees their own room and never the other player's track.
## It keeps some empty space around the room: the distant view shows through there.

## How much of the world to keep in view around the centre of the room (world px).
@export var view_size: Vector2 = Vector2(2100.0, 1180.0)
## Higher = the camera catches up with a room change faster.
@export var follow_speed: float = 5.0

var _placed: bool = false


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var view := get_viewport_rect().size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var z := minf(view.x / view_size.x, view.y / view_size.y)
	zoom = Vector2(z, z)


func _process(delta: float) -> void:
	var player := _local_player()
	if player == null:
		return
	var goal := _room_center_near(player.global_position)
	if not _placed:
		global_position = goal   # first frame: no slide from the middle of nowhere
		_placed = true
	else:
		global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))


func _local_player() -> Node2D:
	for p in get_tree().get_nodes_in_group("player"):
		if p.is_multiplayer_authority():
			return p as Node2D
	return null


## Centre of the closest room, so the camera switches rooms halfway down the corridor.
func _room_center_near(point: Vector2) -> Vector2:
	var best := point
	var best_dist := INF
	for room in get_tree().get_nodes_in_group("rooms"):
		var d := (room as Node2D).global_position.distance_to(point)
		if d < best_dist:
			best_dist = d
			best = (room as Node2D).global_position
	return best
