extends Node

var current_scene="game"
var transition_scene=false
var printc=false

var player_exit_posx=0
var player_exit_posy=0
var player_start_posx=0
var player_start_posy=0

func finish_change_scene():
	if transition_scene==true:
		transition_scene=false
