extends Node2D
## The world: two separate tracks of rooms, far apart.
##   Track A (the host) and Track B (the joiner). Each player starts alone in the
##   first room of their own track, solves that room's puzzle to open the door,
##   and walks on to the next room and the next puzzle.
## You cannot reach the other track. You can only see a tiny far-away copy of it
## (distant_view.gd) with the other player walking around in it.
##
## Rooms, doors, spawn points (Marker2D in groups "side_spawn_0" / "side_spawn_1")
## and puzzle stations all live in world.tscn, so you can move and restyle them in
## the editor. Players are placed in their track by round_fella.gd.

## Emitted on THIS machine when the local player solves the last puzzle on their track.
signal track_finished(side: int)

## Colour of the empty space around the rooms (before the sky is drawn over it).
@export var void_color: Color = Color(0.03, 0.04, 0.08)


func _ready() -> void:
	RenderingServer.set_default_clear_color(void_color)
	for side in 2:
		for station in get_tree().get_nodes_in_group("final_station_%d" % side):
			(station as PuzzleTrigger).puzzle_completed.connect(track_finished.emit.bind(side))
