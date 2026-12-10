class_name PuzzleRoom
extends Node2D
## One room on a player's track. The node sits at the CENTER of the room.
## The camera uses these to frame the room the player is in, and the distant
## view uses them to draw the other player's track as a tiny far-away building.

## Which track this room belongs to: 0 = Track A (the host), 1 = Track B (the joiner).
@export var side: int = 0
## Inside size of the room in world pixels (walls not included).
@export var size: Vector2 = Vector2(1400.0, 800.0)


func _ready() -> void:
	add_to_group("rooms")


func get_rect() -> Rect2:
	return Rect2(global_position - size * 0.5, size)
