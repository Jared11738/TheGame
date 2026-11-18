class_name WordMaze
extends Control
## Word maze puzzle for Godot 4.x.
## Every tile in the maze holds a letter. Pick an entrance and walk through the
## maze; the letters you step on are spelled out below it. Walk to an exit tile
## to "submit" the word. Different entrances lead to different words, and some
## turns lead to dead ends or exits with the wrong word.
##
## Controls:  click an entrance (or press its number key) to start a path
##            arrow keys / WASD, or click a neighboring tile = step
##            Backspace, or step back onto the previous tile = undo a step
##            click a tile already on your path = rewind to it
##
## Same signals as the other puzzles, so puzzle_trigger.gd works unchanged.

signal solved
signal word_found(word: String)

## Spelling any ONE of these and reaching its exit solves the puzzle.
## The player is not told what they are.
const TARGET_WORDS := ["BOAT", "HOUSE"]

## The maze, one string per row.
##   #        wall
##   A-Z      a tile with that letter
##   .        a tile with no letter
##   1-9      an entrance (start tile, no letter; press that number key to pick it)
##   *        an exit (reaching it submits the spelled word)
## Keep the letters of decoy tiles away from your target words' letters if you
## don't want extra valid routes.
##
## Both words cross at the shared O in the middle: BOAT runs left to right through
## it and HOUSE runs top to bottom, so the turn made there decides the word.
const MAZE := [
	"#########",
	"###2#####",
	"###H#WG##",
	"#1BOAT*##",
	"##LUN####",
	"##RSD####",
	"###E#####",
	"###*#####",
]

const FLOOR := 0
const ENTRANCE := 1
const EXIT := 2

@export var cell_px: int = 52
@export var footer_px: int = 120
@export_group("Colors")
@export var background_color: Color = Color(0.08, 0.09, 0.13)
@export var floor_color: Color = Color(0.16, 0.18, 0.26)
@export var entrance_color: Color = Color(0.20, 0.38, 0.30)
@export var exit_color: Color = Color(0.40, 0.30, 0.18)
@export var letter_color: Color = Color(0.92, 0.93, 0.97)
@export var path_color: Color = Color(0.95, 0.85, 0.35)
@export var found_color: Color = Color(0.45, 0.85, 0.55)
@export var wrong_color: Color = Color(0.95, 0.45, 0.40)

var cells: Dictionary = {}        # Vector2i -> {"letter": String, "kind": int}
var entrances: Dictionary = {}    # number -> Vector2i
var cols: int = 0
var rows: int = 0
var path: Array[Vector2i] = []    # current path, starting on an entrance
var found: Dictionary = {}       # word -> Array[Vector2i] (kept drawn)
var message: String = ""
var message_good: bool = false
var is_solved: bool = false


func _ready() -> void:
	_parse_maze()
	custom_minimum_size = Vector2(cols * cell_px, rows * cell_px + footer_px)
	size = custom_minimum_size
	new_game()


func new_game() -> void:
	path.clear()
	found.clear()
	message = ""
	is_solved = false
	queue_redraw()


func _parse_maze() -> void:
	cells.clear()
	entrances.clear()
	rows = MAZE.size()
	cols = 0
	for y in rows:
		var line: String = MAZE[y]
		cols = maxi(cols, line.length())
		for x in line.length():
			var ch := line[x]
			var pos := Vector2i(x, y)
			if ch == "#" or ch == " ":
				continue
			elif ch == "*":
				cells[pos] = {"letter": "", "kind": EXIT}
			elif ch.is_valid_int():
				cells[pos] = {"letter": "", "kind": ENTRANCE, "id": int(ch)}
				entrances[int(ch)] = pos
			elif ch == ".":
				cells[pos] = {"letter": "", "kind": FLOOR}
			else:
				cells[pos] = {"letter": ch.to_upper(), "kind": FLOOR}


# ---------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if is_solved:
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var cell := Vector2i((mb.position / float(cell_px)).floor())
		if not cells.has(cell):
			return
		if cells[cell]["kind"] == ENTRANCE:
			_start_from(cell)
		elif path.has(cell):
			path.resize(path.find(cell) + 1)   # rewind to the clicked tile
			message = ""
			queue_redraw()
		elif not path.is_empty():
			var d := cell - path[path.size() - 1]
			if absi(d.x) + absi(d.y) == 1:
				_step_to(cell)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or is_solved or not visible:
		return
	var handled := true
	match k.keycode:
		KEY_UP, KEY_W: _step_to_dir(Vector2i.UP)
		KEY_DOWN, KEY_S: _step_to_dir(Vector2i.DOWN)
		KEY_LEFT, KEY_A: _step_to_dir(Vector2i.LEFT)
		KEY_RIGHT, KEY_D: _step_to_dir(Vector2i.RIGHT)
		KEY_BACKSPACE: _undo()
		_:
			handled = false
			if k.keycode >= KEY_1 and k.keycode <= KEY_9:
				var id: int = k.keycode - KEY_0
				if entrances.has(id):
					_start_from(entrances[id])
					handled = true
	if handled:
		get_viewport().set_input_as_handled()


func _start_from(pos: Vector2i) -> void:
	path.clear()
	path.append(pos)
	message = ""
	queue_redraw()


func _undo() -> void:
	if path.size() > 1:
		path.pop_back()
	else:
		path.clear()
	message = ""
	queue_redraw()


func _step_to_dir(dir: Vector2i) -> void:
	if not path.is_empty():
		_step_to(path[path.size() - 1] + dir)


func _step_to(next: Vector2i) -> void:
	if path.is_empty() or not cells.has(next):
		return
	if path.size() >= 2 and next == path[path.size() - 2]:
		path.pop_back()   # stepping back undoes the last step
		message = ""
	elif not path.has(next) and cells[next]["kind"] != ENTRANCE:
		path.append(next)
		message = ""
		if cells[next]["kind"] == EXIT:
			_finish_path()
	queue_redraw()


# ---------------------------------------------------------------- solving

func _spelled() -> String:
	var s := ""
	for c in path:
		s += cells[c]["letter"]
	return s


## Called when the path reaches an exit.
func _finish_path() -> void:
	var word := _spelled()
	if TARGET_WORDS.has(word):
		found[word] = path.duplicate()   # stays drawn
		path.clear()
		message = "%s!" % word
		message_good = true
		is_solved = true
		word_found.emit(word)
		solved.emit()
	else:
		message = "\"%s\" doesn't work." % word
		message_good = false
		path.pop_back()   # bounce back off the exit so the player can try another turn


# ---------------------------------------------------------------- drawing

func _cell_rect(p: Vector2i) -> Rect2:
	return Rect2(Vector2(p) * cell_px, Vector2(cell_px, cell_px))


func _center(p: Vector2i) -> Vector2:
	return (Vector2(p) + Vector2(0.5, 0.5)) * cell_px


func _text(pos: Vector2, text: String, font_size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, align, width, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background_color)

	# Tiles
	for pos in cells:
		var p: Vector2i = pos
		var info: Dictionary = cells[p]
		var r := _cell_rect(p).grow(-3)
		var fill := floor_color
		if info["kind"] == ENTRANCE:
			fill = entrance_color
		elif info["kind"] == EXIT:
			fill = exit_color
		draw_rect(r, fill)

		if info["kind"] == FLOOR:
			_text(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 9), info["letter"], 26,
					letter_color, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		elif info["kind"] == ENTRANCE:
			_text(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 7), str(info["id"]), 20,
					found_color, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		else:
			draw_arc(_center(p), 12.0, 0.0, TAU, 24, path_color, 3.0, true)

	# Paths already found stay drawn
	for word in found:
		_draw_path(found[word], Color(found_color, 0.6), 8.0)

	# The path being drawn now
	if not path.is_empty():
		_draw_path(path, path_color, 6.0)
		draw_circle(_center(path[path.size() - 1]), 8.0, path_color)

	# Footer
	var y0 := float(rows * cell_px)
	var spelled := _spelled()
	if spelled == "" and is_solved:
		spelled = found.keys()[0]   # keep showing the winning word
	var shown := " ".join(spelled.split("")) if spelled != "" else "-"
	_text(Vector2(10, y0 + 28), "Spelling:  " + shown, 22, path_color)

	if message != "":
		_text(Vector2(10, y0 + 58), message, 20, found_color if message_good else wrong_color)
	_text(Vector2(10, y0 + 90), "Click an entrance (or press its number) to start.", 14, Color(letter_color, 0.5))
	_text(Vector2(10, y0 + 108), "Arrows / WASD move, Backspace undoes a step.", 14, Color(letter_color, 0.5))


func _draw_path(tiles: Array, color: Color, width: float) -> void:
	if tiles.size() < 2:
		return
	var pts := PackedVector2Array()
	for t in tiles:
		pts.append(_center(t))
	draw_polyline(pts, color, width, true)
