extends Node

const scene_game = preload("res://scenes/game.tscn")
const scene_roomleft = preload("res://scenes/room_left.tscn")
const scene_roombottom = preload("res://scenes/room_bottom.tscn")
const scene_roomright = preload("res://scenes/room_right.tscn")

signal on_trigger_player_spawn

var spawn_door_tag

func go_to_level(level_tag, destination_tag):
	var scene_to_load
	match level_tag:
		"game":
			scene_to_load = scene_game
		"room_left":
			scene_to_load=scene_roomleft
		"room_bottom":
			scene_to_load=scene_roombottom
		"room_right":
			scene_to_load=scene_roomright
			
	if scene_to_load != null:
		spawn_door_tag = destination_tag
		get_tree().change_scene_to_packed(scene_to_load)

func trigger_player_spawn(position: Vector2, direction: String):
	on_trigger_player_spawn.emit(position,direction)
