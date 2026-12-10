extends Node2D
## The two-sided world: Side A (the host) on the left and Side B (the joiner) on
## the right, with a gap and a glass window between them. Each player is stuck
## on their own side, can see the other across the gap, and only has the puzzle
## stations that were placed on their side.
##
## Rooms, spawn points (Marker2D in groups "side_spawn_0" / "side_spawn_1") and
## stations all live in world.tscn, so you can move and restyle them in the editor.
## Players are placed on their side by round_fella.gd.

## Colour shown outside the rooms (and in the gap between them).
@export var void_color: Color = Color(0.03, 0.04, 0.08)


func _ready() -> void:
	RenderingServer.set_default_clear_color(void_color)
