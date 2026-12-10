class_name PuzzleTrigger
extends Area2D
## A puzzle station. Walk in, press "interact", and the puzzle opens as an overlay.
## Press "ui_cancel" (Esc) to close it. Solving it emits `puzzle_completed`.
##
## Multiplayer: only the player controlled on THIS machine counts, so the other
## player walking near a station never opens it for you. While a puzzle is open
## your player stands still but the world keeps running, so you still see the
## other player move.

signal puzzle_completed

@export var puzzle_scene: PackedScene     ## e.g. sliding_puzzle.tscn (Control root with sliding_puzzle.gd)
@export var puzzle_id: String = ""      ## "ring", "pipe", "maze" or "stick": hooks the puzzle into the lying game (game_state.gd)
@export var prompt_label: Label           ## optional "Press E" label that shows while the player is inside
@export var one_time_only: bool = true    ## lock the trigger after it's solved
@export var pause_world: bool = false     ## true = freeze the whole game while the puzzle is open (old behaviour)

var player_inside: bool = false
var completed: bool = false
var layer: CanvasLayer
var local_player: Node          ## the local player currently inside the area
var locked_player: Node         ## the player frozen by the open puzzle


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if prompt_label:
		prompt_label.visible = false


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.is_multiplayer_authority():
		player_inside = true
		local_player = body
		_update_prompt()


func _on_body_exited(body: Node) -> void:
	if body == local_player:
		player_inside = false
		local_player = null
		_update_prompt()


func _update_prompt() -> void:
	if prompt_label:
		prompt_label.visible = player_inside and not completed and layer == null


func _unhandled_input(event: InputEvent) -> void:

	if layer == null:
		if player_inside and not (completed and one_time_only) and event.is_action_pressed("interact"):
			_open_puzzle()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_close_puzzle()
		get_viewport().set_input_as_handled()


func _open_puzzle() -> void:
	if puzzle_scene == null:
		push_warning("PuzzleTrigger has no puzzle_scene assigned.")
		return

	# Overlay: dimmed background + centered puzzle, drawn above the game.
	layer = CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS   # keeps working even if the game is paused
	layer.layer = 10

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)

	var puzzle := puzzle_scene.instantiate()
	if puzzle_id != "":
		GameState.attach_puzzle(puzzle_id, puzzle)
	center.add_child(puzzle)
	if puzzle.has_signal("solved"):
		puzzle.solved.connect(_on_puzzle_solved)

	add_child(layer)

	# Freeze only this machine's player (arrow keys / WASD are also used inside puzzles).
	locked_player = local_player
	if locked_player != null and "input_locked" in locked_player:
		locked_player.input_locked = true
	if pause_world:
		get_tree().paused = true
	_update_prompt()


func _close_puzzle() -> void:
	if layer:
		layer.queue_free()
		layer = null
	if locked_player != null and is_instance_valid(locked_player) and "input_locked" in locked_player:
		locked_player.input_locked = false
	locked_player = null
	if pause_world:
		get_tree().paused = false
	_update_prompt()


func _on_puzzle_solved() -> void:
	completed = true
	puzzle_completed.emit()
	# Brief pause so the player sees the finished board, then close.
	await get_tree().create_timer(1.0, true).timeout   # true = keeps ticking while paused
	_close_puzzle()
