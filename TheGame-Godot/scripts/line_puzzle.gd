class_name LinePuzzle
extends Control
## Multi-solution line puzzle for Godot 4.x (3x3 grid, 8 tiles + 1 empty slot).
## Each tile is a small line drawing. Lines meet at the midpoints of tile edges,
## so tiles join up when placed next to each other.
##
## The puzzle is solved when the board matches ANY entry in SOLUTIONS below.
## A solution only lists the positions it cares about. Every position it leaves
## out is "don't care", which is how some lines end up unused in a given solution.
##
## Same interface as the earlier sliding puzzle, so puzzle_trigger.gd works unchanged.

signal solved
signal solution_matched(solution_name: String)   ## which picture the player made
signal moved(move_count: int)

const GRID := 3

# --- Tile kinds -------------------------------------------------------------
# Tiles with the same kind look identical, so they are interchangeable.
# (Having duplicates, here two H and two V, also guarantees that every layout
# is reachable by sliding. Keep at least one duplicate pair.)
const EMPTY := 0
const H := 1     # horizontal line   W-E
const V := 2     # vertical line     N-S
const ES := 3    # corner            E-S
const SW := 4    # corner            S-W
const NE := 5    # corner            N-E
const WN := 6    # corner            W-N

# Connection points on a tile, in 0..1 coordinates.
const P_N := Vector2(0.5, 0.0)
const P_E := Vector2(1.0, 0.5)
const P_S := Vector2(0.5, 1.0)
const P_W := Vector2(0.0, 0.5)
const P_C := Vector2(0.5, 0.5)

# Each kind is a list of polylines. Add your own kinds here (T-pieces,
# diagonals, dots...) and use them in SOLUTIONS.
const SHAPES := {
	H: [[P_W, P_E]],
	V: [[P_N, P_S]],
	ES: [[P_E, P_C, P_S]],
	SW: [[P_S, P_C, P_W]],
	NE: [[P_N, P_C, P_E]],
	WN: [[P_W, P_C, P_N]],
}

# Board positions:   0 1 2
#                    3 4 5
#                    6 7 8
# SOLUTIONS[0] is also the layout the shuffle starts from.
const SOLUTIONS := [
	# Big square frame, uses all 8 tiles, empty slot in the middle.
	{"name": "frame", "cells": {0: ES, 1: H, 2: SW, 3: V, 5: V, 6: NE, 7: H, 8: WN}},
	# Small square in any of the 4 quadrants. Only the 4 corner tiles matter;
	# the straight tiles are unused lines and can be anywhere.
	{"name": "window_top_left", "cells": {0: ES, 1: SW, 3: NE, 4: WN}},
	{"name": "window_top_right", "cells": {1: ES, 2: SW, 4: NE, 5: WN}},
	{"name": "window_bottom_left", "cells": {3: ES, 4: SW, 6: NE, 7: WN}},
	{"name": "window_bottom_right", "cells": {4: ES, 5: SW, 7: NE, 8: WN}},
]

@export var tile_pixels: int = 110
@export var shuffle_moves: int = 200
@export var line_color: Color = Color(0.95, 0.85, 0.35)
@export var line_width: float = 6.0
@export var tile_color: Color = Color(0.12, 0.14, 0.2)
@export var empty_color: Color = Color(0.05, 0.06, 0.09)
@export var grid_line_color: Color = Color(1, 1, 1, 0.08)

var tiles: Array[int] = []        # kind at each board position
var buttons: Array[Button] = []
var views: Array[LineTile] = []
var move_count: int = 0
var is_solved: bool = false


## Draws one tile's lines.
class LineTile extends Control:
	var kind: int = 0
	var line_color: Color
	var line_width: float
	var grid_color: Color

	func set_kind(k: int) -> void:
		kind = k
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), grid_color, false, 1.0)
		if not LinePuzzle.SHAPES.has(kind):
			return
		for line in LinePuzzle.SHAPES[kind]:
			var pts := PackedVector2Array()
			for p in line:
				pts.append(p * size)
			draw_polyline(pts, line_color, line_width, true)


func _ready() -> void:
	_build_ui()
	new_game()


func _build_ui() -> void:
	var grid := GridContainer.new()
	grid.columns = GRID
	grid.add_theme_constant_override("h_separation", 0)   # no gaps, so lines connect
	grid.add_theme_constant_override("v_separation", 0)
	add_child(grid)

	var tile_style := StyleBoxFlat.new()
	tile_style.bg_color = tile_color
	var empty_style := StyleBoxFlat.new()
	empty_style.bg_color = empty_color

	for i in GRID * GRID:
		var b := Button.new()
		b.custom_minimum_size = Vector2(tile_pixels, tile_pixels)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", tile_style)
		b.add_theme_stylebox_override("hover", tile_style)
		b.add_theme_stylebox_override("pressed", tile_style)
		b.add_theme_stylebox_override("disabled", empty_style)   # the empty slot
		b.pressed.connect(_on_tile_pressed.bind(i))
		grid.add_child(b)

		var v := LineTile.new()
		v.line_color = line_color
		v.line_width = line_width
		v.grid_color = grid_line_color
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)

		buttons.append(b)
		views.append(v)

	custom_minimum_size = Vector2(tile_pixels * GRID, tile_pixels * GRID)
	size = custom_minimum_size


func new_game() -> void:
	# Start from the first solution, then scramble with random legal moves.
	tiles.clear()
	tiles.resize(GRID * GRID)
	tiles.fill(EMPTY)
	var start: Dictionary = SOLUTIONS[0]["cells"]
	for pos in start:
		tiles[pos] = start[pos]

	var last_empty := -1
	for n in shuffle_moves:
		var empty := tiles.find(EMPTY)
		var options := _neighbors(empty)
		options.erase(last_empty)
		var pick: int = options.pick_random()
		_swap(empty, pick)
		last_empty = empty

	# Never start on a board that already matches any solution.
	if _find_match() != "":
		new_game()
		return

	move_count = 0
	is_solved = false
	_refresh()


func _on_tile_pressed(index: int) -> void:
	if is_solved:
		return
	var empty := tiles.find(EMPTY)
	if index in _neighbors(empty):
		_swap(index, empty)
		move_count += 1
		moved.emit(move_count)
		_refresh()
		var match_name := _find_match()
		if match_name != "":
			is_solved = true
			solution_matched.emit(match_name)
			solved.emit()


## Returns the name of the first solution the board matches, or "" if none.
func _find_match() -> String:
	for s in SOLUTIONS:
		var ok := true
		for pos in s["cells"]:
			if tiles[pos] != s["cells"][pos]:
				ok = false
				break
		if ok:
			return s["name"]
	return ""


func _neighbors(index: int) -> Array[int]:
	var result: Array[int] = []
	var x := index % GRID
	var y := index / GRID
	if x > 0: result.append(index - 1)
	if x < GRID - 1: result.append(index + 1)
	if y > 0: result.append(index - GRID)
	if y < GRID - 1: result.append(index + GRID)
	return result


func _swap(a: int, b: int) -> void:
	var tmp := tiles[a]
	tiles[a] = tiles[b]
	tiles[b] = tmp


func _refresh() -> void:
	for i in tiles.size():
		views[i].set_kind(tiles[i])
		buttons[i].disabled = (tiles[i] == EMPTY)


# Arrow keys slide a tile into the empty slot.
func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or is_solved or not event.is_pressed():
		return
	var empty := tiles.find(EMPTY)
	var ex := empty % GRID
	var ey := empty / GRID
	var target := -1
	if event.is_action("ui_left") and ex < GRID - 1: target = empty + 1
	elif event.is_action("ui_right") and ex > 0: target = empty - 1
	elif event.is_action("ui_up") and ey < GRID - 1: target = empty + GRID
	elif event.is_action("ui_down") and ey > 0: target = empty - GRID
	if target != -1:
		_on_tile_pressed(target)
		get_viewport().set_input_as_handled()
