class_name PipePuzzle
extends Control
## Two-source pipe puzzle for Godot 4.x.
##
## The player is TOLD (by your game: an NPC line, a note, another puzzle) which
## source to light. They click that source (sun or moon), then rotate pipes until
## the water reaches an outlet. The outlet it reaches shows a 1 or a 2, and that
## number is the puzzle's result.
##
## The routes cross, so the sun always ends at outlet 2 and the moon at outlet 1,
## whatever the player does with the pipes. Lighting the wrong source gives the
## other number, so the choice matters.
##
## Controls:  click a source = light it (switches if you click the other one)
##            left-click a pipe = rotate clockwise, right-click = counter-clockwise
##
## Signals:   result_chosen(number)  the outlet reached, 1 or 2
##            solved                 same moment, so puzzle_trigger.gd works unchanged
##
## Optional:  set `prompt` before the puzzle is added to the scene to show an
##            instruction at the top, e.g. "Follow the moon".

signal solved
signal result_chosen(number: int)
signal source_changed(source_name: String)

const SOURCE_NAMES := ["sun", "moon"]
const SOURCE_ROWS := [1, 5]       # row of each source on the left edge
const OUTLET_ROWS := [1, 5]       # row of each outlet on the right edge
const OUTLET_NUMBERS := [1, 2]    # number shown at each outlet

## Piece types:  S straight   C corner   X overpass (two pipes crossing, no mixing)
##               #  solid block (no pipe)
const LAYOUT := [
	"SCSSSCS",
	"SSSCCCS",
	"CSCSCSC",
	"CSSXSCS",
	"SSSSCSC",
	"CCCCSSS",
	"CCSSSCC",
]

# Directions: 0 = north, 1 = east, 2 = south, 3 = west
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

@export var prompt: String = ""
@export var cell_px: int = 64
@export var side_px: int = 80
@export var top_px: int = 56
@export var bottom_px: int = 56
@export var pipe_width: float = 12.0
@export_group("Colors")
@export var background_color: Color = Color(0.08, 0.09, 0.13)
@export var tile_color: Color = Color(0.14, 0.16, 0.23)
@export var block_color: Color = Color(0.06, 0.07, 0.10)
@export var pipe_color: Color = Color(0.45, 0.50, 0.62)
@export var water_color: Color = Color(0.35, 0.80, 0.98)
@export var text_color: Color = Color(0.92, 0.93, 0.97)
@export var sun_color: Color = Color(0.98, 0.82, 0.30)
@export var moon_color: Color = Color(0.82, 0.86, 0.98)
@export var good_color: Color = Color(0.45, 0.85, 0.55)

var cols: int = 0
var rows: int = 0
var kinds: Array[String] = []
var rots: Array[int] = []
var active_source: int = -1       # -1 = none lit yet
var flow_cells: Dictionary = {}   # Vector3i(x, y, axis) -> true. axis: 0 vertical, 1 horizontal
var result: int = 0               # 0 until water reaches an outlet
var is_solved: bool = false


func _ready() -> void:
	rows = LAYOUT.size()
	cols = LAYOUT[0].length()
	custom_minimum_size = Vector2(side_px * 2 + cols * cell_px, top_px + rows * cell_px + bottom_px)
	size = custom_minimum_size
	new_game()


func new_game() -> void:
	kinds.clear()
	for row in LAYOUT:
		for ch in row:
			kinds.append(ch)
	rots.resize(kinds.size())
	# Random turns, but never start with either source already connected.
	for attempt in 200:
		for i in rots.size():
			rots[i] = randi_range(0, 3)
		if _flow(0)["outlet"] == 0 and _flow(1)["outlet"] == 0:
			break
	active_source = -1
	flow_cells = {}
	result = 0
	is_solved = false
	queue_redraw()


# ---------------------------------------------------------------- pipes and water

func _openings(kind: String, rot: int) -> Array[int]:
	var base: Array[int] = []
	match kind:
		"S": base = [1, 3]
		"C": base = [0, 1]
		"X": base = [0, 1, 2, 3]
	var out: Array[int] = []
	for d in base:
		out.append((d + rot) % 4)
	return out


## Follow the water from one source. Returns {"filled": Dictionary, "outlet": int}.
func _flow(source: int) -> Dictionary:
	var filled := {}
	var outlet := 0
	var pos := Vector2i(0, SOURCE_ROWS[source])
	var heading := 1   # the source pushes water east
	for step in cols * rows * 2 + 4:
		if pos.x < 0 or pos.y < 0 or pos.x >= cols or pos.y >= rows:
			break
		var i := pos.y * cols + pos.x
		var kind := kinds[i]
		var opens := _openings(kind, rots[i])
		var enter := (heading + 2) % 4   # the side of this tile the water comes in through
		if not opens.has(enter):
			break                         # no pipe opening here: water stops
		var key := Vector3i(pos.x, pos.y, heading % 2) if kind == "X" else Vector3i(pos.x, pos.y, 0)
		if filled.has(key):
			break
		filled[key] = true
		if kind != "X":                   # corners and straights send water out the other side
			for d in opens:
				if d != enter:
					heading = d
		var next :Vector2i = pos + DIRS[heading]
		if next.x >= cols and heading == 1:
			var idx := OUTLET_ROWS.find(pos.y)
			if idx != -1:
				outlet = OUTLET_NUMBERS[idx]
			break
		pos = next
	return {"filled": filled, "outlet": outlet}


func _recompute() -> void:
	flow_cells = {}
	if active_source == -1:
		return
	var f := _flow(active_source)
	flow_cells = f["filled"]
	if f["outlet"] != 0:
		result = f["outlet"]
		is_solved = true
		queue_redraw()
		result_chosen.emit(result)
		solved.emit()


# ---------------------------------------------------------------- input

func _source_center(i: int) -> Vector2:
	return Vector2(side_px * 0.5 - 4, top_px + (SOURCE_ROWS[i] + 0.5) * cell_px)


func _outlet_center(i: int) -> Vector2:
	return Vector2(side_px + cols * cell_px + side_px * 0.5 + 4, top_px + (OUTLET_ROWS[i] + 0.5) * cell_px)


func _gui_input(event: InputEvent) -> void:
	if is_solved:
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
		return

	for i in SOURCE_NAMES.size():
		if mb.position.distance_to(_source_center(i)) <= 28.0:
			if active_source != i:
				active_source = i
				source_changed.emit(SOURCE_NAMES[i])
				_recompute()
				queue_redraw()
			return

	var cell := Vector2i(((mb.position - Vector2(side_px, top_px)) / float(cell_px)).floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= cols or cell.y >= rows:
		return
	var idx := cell.y * cols + cell.x
	if kinds[idx] == "S" or kinds[idx] == "C":
		var turn := 1 if mb.button_index == MOUSE_BUTTON_LEFT else 3
		rots[idx] = (rots[idx] + turn) % 4
		_recompute()
		queue_redraw()


# ---------------------------------------------------------------- drawing

func _tile_rect(x: int, y: int) -> Rect2:
	return Rect2(Vector2(side_px + x * cell_px, top_px + y * cell_px), Vector2(cell_px, cell_px))


func _text(pos: Vector2, text: String, font_size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, align, width, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background_color)

	if prompt != "":
		_text(Vector2(0, 34), prompt, 22, text_color, HORIZONTAL_ALIGNMENT_CENTER, size.x)

	for y in rows:
		for x in cols:
			_draw_tile(x, y)

	for i in SOURCE_NAMES.size():
		_draw_source(i)
		_draw_outlet(i)

	var status := "Click a source to start the water."
	if is_solved:
		status = "The water reached outlet %d!" % result
	elif active_source != -1:
		status = "The %s is lit. Click pipes to rotate them." % SOURCE_NAMES[active_source]
	_text(Vector2(0, size.y - 20), status, 18, good_color if is_solved else text_color,
			HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw_tile(x: int, y: int) -> void:
	var r := _tile_rect(x, y)
	var i := y * cols + x
	var kind := kinds[i]
	draw_rect(r.grow(-2), block_color if kind == "#" else tile_color)
	if kind == "#":
		return
	var c := r.get_center()
	var opens := _openings(kind, rots[i])

	if kind == "X":
		_draw_arms(c, [0, 2], Vector3i(x, y, 0) in flow_cells)
		# the horizontal pipe goes over the top, with a dark edge so it reads as a bridge
		draw_line(c - Vector2(cell_px * 0.5, 0), c + Vector2(cell_px * 0.5, 0), tile_color, pipe_width + 8.0)
		_draw_arms(c, [1, 3], Vector3i(x, y, 1) in flow_cells)
	else:
		_draw_arms(c, opens, Vector3i(x, y, 0) in flow_cells)


func _draw_arms(center: Vector2, dirs: Array, wet: bool) -> void:
	var col := water_color if wet else pipe_color
	for d in dirs:
		draw_line(center, center + Vector2(DIRS[d]) * cell_px * 0.5, col, pipe_width)
	draw_circle(center, pipe_width * 0.5, col)


func _draw_source(i: int) -> void:
	var c := _source_center(i)
	var lit := (active_source == i)
	# short pipe from the source into the first tile
	var first := Vector3i(0, SOURCE_ROWS[i], 0)
	var wet := lit and first in flow_cells
	draw_line(c, Vector2(side_px, c.y), water_color if wet else pipe_color, pipe_width)
	if lit:
		draw_arc(c, 27.0, 0.0, TAU, 32, good_color, 3.0, true)

	if i == 0:   # sun: a disc with rays
		draw_circle(c, 11.0, sun_color)
		for k in 8:
			var dir := Vector2.from_angle(k * TAU / 8.0)
			draw_line(c + dir * 15.0, c + dir * 21.0, sun_color, 3.0)
	else:        # moon: a crescent made from two discs
		draw_circle(c, 16.0, moon_color)
		draw_circle(c + Vector2(7, -5), 14.0, background_color)
	_text(Vector2(c.x - 30, c.y + 44), SOURCE_NAMES[i], 14, text_color, HORIZONTAL_ALIGNMENT_CENTER, 60)


func _draw_outlet(i: int) -> void:
	var c := _outlet_center(i)
	var lit : bool = is_solved and result == OUTLET_NUMBERS[i]
	draw_line(Vector2(side_px + cols * cell_px, c.y), c, water_color if lit else pipe_color, pipe_width)
	draw_circle(c, 22.0, good_color if lit else tile_color)
	draw_arc(c, 22.0, 0.0, TAU, 32, good_color if lit else pipe_color, 3.0, true)
	_text(Vector2(c.x - 20, c.y + 9), str(OUTLET_NUMBERS[i]), 26,
			background_color if lit else text_color, HORIZONTAL_ALIGNMENT_CENTER, 40)
