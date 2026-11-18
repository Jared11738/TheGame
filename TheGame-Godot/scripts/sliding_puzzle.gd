class_name SlidingPuzzle
extends Control
## Sliding puzzle for Godot 4.x
## Usage: add a Control node to your puzzle scene, attach this script,
## and connect to the `solved` signal to reward the player.

signal solved
signal moved(move_count: int)

@export var grid_size: int = 3            ## 3 = 8-puzzle, 4 = 15-puzzle
@export var tile_pixels: int = 96
@export var tile_gap: int = 4
@export var shuffle_moves: int = 200      ## more = more scrambled
@export var tile_color: Color = Color(0.25, 0.45, 0.75)
@export var tile_font_size: int = 32
@export var show_numbers: bool = true
@export_group("Images")
@export var puzzle_image: Texture2D       ## one picture, sliced across all tiles (classic picture puzzle)
@export var tile_texture: Texture2D       ## OR: this same image used as the background of every tile

var tiles: Array[int] = []                # 0 is the empty slot
var buttons: Array[Button] = []
var grid: GridContainer
var move_count: int = 0
var is_solved: bool = false


func _ready() -> void:
	_build_ui()
	new_game()


func _build_ui() -> void:
	grid = GridContainer.new()
	grid.columns = grid_size
	grid.add_theme_constant_override("h_separation", tile_gap)
	grid.add_theme_constant_override("v_separation", tile_gap)
	add_child(grid)

	for i in grid_size * grid_size:
		var b := Button.new()
		b.custom_minimum_size = Vector2(tile_pixels, tile_pixels)
		b.add_theme_font_size_override("font_size", tile_font_size)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_on_tile_pressed.bind(i))
		grid.add_child(b)
		buttons.append(b)

	var total := tile_pixels * grid_size + tile_gap * (grid_size - 1)
	custom_minimum_size = Vector2(total, total)
	size = custom_minimum_size


func new_game() -> void:
	# Start solved, then scramble with random legal moves,
	# which guarantees the puzzle is always solvable.
	tiles.clear()
	for i in range(1, grid_size * grid_size):
		tiles.append(i)
	tiles.append(0)

	var last_empty := -1
	for n in shuffle_moves:
		var empty := tiles.find(0)
		var options := _neighbors(empty)
		options.erase(last_empty)  # avoid immediately undoing the last move
		var pick: int = options.pick_random()
		_swap(empty, pick)
		last_empty = empty

	# Make sure we never start already solved
	if _check_solved():
		new_game()
		return

	move_count = 0
	is_solved = false
	_refresh()


func _on_tile_pressed(index: int) -> void:
	if is_solved:
		return
	var empty := tiles.find(0)
	if index in _neighbors(empty):
		_swap(index, empty)
		move_count += 1
		moved.emit(move_count)
		_refresh()
		if _check_solved():
			is_solved = true
			solved.emit()


func _neighbors(index: int) -> Array[int]:
	var result: Array[int] = []
	var x := index % grid_size
	var y := index / grid_size
	if x > 0: result.append(index - 1)
	if x < grid_size - 1: result.append(index + 1)
	if y > 0: result.append(index - grid_size)
	if y < grid_size - 1: result.append(index + grid_size)
	return result


func _swap(a: int, b: int) -> void:
	var tmp := tiles[a]
	tiles[a] = tiles[b]
	tiles[b] = tmp


func _check_solved() -> bool:
	for i in tiles.size() - 1:
		if tiles[i] != i + 1:
			return false
	return tiles[tiles.size() - 1] == 0


func _refresh() -> void:
	for i in tiles.size():
		var b := buttons[i]
		var value := tiles[i]
		if value == 0:
			b.text = ""
			b.modulate = Color(1, 1, 1, 0)   # invisible empty slot
			b.disabled = true
		else:
			b.text = str(value) if show_numbers else ""
			b.modulate = Color.WHITE
			b.disabled = false
			var sb: StyleBox = _make_tile_style(value)
			b.add_theme_stylebox_override("normal", sb)
			b.add_theme_stylebox_override("hover", sb)
			b.add_theme_stylebox_override("pressed", sb)
			b.add_theme_stylebox_override("disabled", sb)


func _make_tile_style(value: int) -> StyleBox:
	if puzzle_image:
		# Cut out the slice of the picture this tile belongs to.
		var sbt := StyleBoxTexture.new()
		sbt.texture = puzzle_image
		var piece := puzzle_image.get_size() / grid_size
		var home := value - 1   # position this tile has when the puzzle is solved
		sbt.region_rect = Rect2(Vector2(home % grid_size, home / grid_size) * piece, piece)
		return sbt
	if tile_texture:
		var sbt2 := StyleBoxTexture.new()
		sbt2.texture = tile_texture
		return sbt2
	var sb := StyleBoxFlat.new()
	sb.bg_color = tile_color
	sb.set_corner_radius_all(8)
	return sb


# Optional: arrow keys / WASD slide a tile into the empty slot.
func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or is_solved or not event.is_pressed():
		return
	var empty := tiles.find(0)
	var ex := empty % grid_size
	var ey := empty / grid_size
	var target := -1
	# Pressing a direction moves the tile on the opposite side of the gap.
	if event.is_action("ui_left") and ex < grid_size - 1: target = empty + 1
	elif event.is_action("ui_right") and ex > 0: target = empty - 1
	elif event.is_action("ui_up") and ey < grid_size - 1: target = empty + grid_size
	elif event.is_action("ui_down") and ey > 0: target = empty - grid_size
	if target != -1:
		_on_tile_pressed(target)
		get_viewport().set_input_as_handled()
