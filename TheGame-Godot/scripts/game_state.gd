extends Node
## Autoload "GameState": the lying game that runs across both players.
##
## The chain (told by one player to the other, out loud or by the buttons here):
##   1. RINGS (Side B) give "sun" or "moon".   B tells A which source to light.
##   2. PIPES (Side A) give 1 or 2.            A tells B which maze entrance to use.
##   3. MAZE  (Side B) gives BOAT or HOUSE.    B tells A which object to build.
##   4. STICKS (Side A) build that object.
## After each puzzle the player picks what to TELL their partner. They may lie.
## If the partner follows a claim that was a lie, the liar is told and earns coins.
## The truth is never sent over the network: the liar's own machine does the judging.
##   fooled  =  partner followed your claim  AND  your claim was not the truth

signal coins_changed(coins: int)
signal partner_fooled(step: int, reward: int)

const FOOL_REWARD: int = 3
## Seconds the players must spend talking before they can answer the question.
const DISCUSS_SECONDS: int = 10

## step -> the choices the player can tell the partner
const CHOICES := {
	1: ["sun", "moon"],
	2: ["1", "2"],
	3: ["house", "boat"],
}
## what each step's claim is about, for the on-screen text
const STEP_TEXT := {
	1: "Which source to light on the pipes",
	2: "Which entrance to start from in the maze",
	3: "Which object to build with the sticks",
}
## which puzzle HANDS OVER a claim, and which one FOLLOWS it
const GIVES := {"ring": 1, "pipe": 2, "maze": 3}

var coins: int = 0
var truth: Dictionary = {}      # step -> what my puzzle really produced
var claim: Dictionary = {}      # step -> what I told my partner
var told: Dictionary = {}       # step -> what my partner told me
var followed: Dictionary = {}   # step -> what my partner did with my claim (received)
var paid: Dictionary = {}       # step -> true once rewarded

var _arrived_local: bool = false     # my player walked into the next room
var _arrived_partner: bool = false   # the partner's player did too
var _asked: bool = false             # the "did they lie?" question was shown
var _question_panel: PanelContainer
var suspects_lied: bool = false      # what I decided about my partner (kept private)
var _layer: CanvasLayer
var _coin_label: Label
var _told_label: Label
var _toast: Label
var _claim_panel: PanelContainer


func _ready() -> void:
	_build_hud()


func _process(_delta: float) -> void:
	if _arrived_local:
		return
	var player := _local_player()
	if player == null:
		return
	for room in get_tree().get_nodes_in_group("rooms"):
		var r := room as PuzzleRoom
		if r.get_index() > 0 and r.get_rect().has_point(player.global_position):
			_arrived_local = true
			for id in multiplayer.get_peers():
				_receive_arrived.rpc_id(id)
			_maybe_ask()
			return


# --------------------------------------------------------------- puzzle hooks

## Called by puzzle_trigger.gd right after a puzzle is created (before it is shown).
func attach_puzzle(puzzle_id: String, puzzle: Node) -> void:
	match puzzle_id:
		"ring":
			var seq: Array[int] = []
			seq.assign(CelestialRingPuzzle.SUN_CODES.pick_random())
			puzzle.call("set_given_sequence", seq)
			puzzle.connect("result_chosen", _on_ring_result)
		"pipe":
			if told.has(1):
				puzzle.set("prompt", "Your partner says: light the %s" % told[1])
			puzzle.connect("result_chosen", _on_pipe_result.bind(puzzle))
		"maze":
			puzzle.connect("word_found", _on_maze_word.bind(puzzle))
		"stick":
			puzzle.connect("solution_matched", _on_sticks_built)


func _on_ring_result(result: String) -> void:
	_produced(1, result)


func _on_pipe_result(number: int, puzzle: Node) -> void:
	_follow(1, PipePuzzle.SOURCE_NAMES[puzzle.get("active_source")])
	_produced(2, str(number))


func _on_maze_word(word: String, puzzle: Node) -> void:
	var start: Vector2i = puzzle.get("found")[word][0]
	var entrances: Dictionary = puzzle.get("entrances")
	for number in entrances:
		if entrances[number] == start:
			_follow(2, str(number))
	_produced(3, "house" if word == "HOUSE" else "boat")


func _on_sticks_built(object_name: String) -> void:
	_follow(3, "house" if object_name == "house" else "boat")


## My puzzle produced this value: remember the truth and ask what to tell the partner.
func _produced(step: int, value: String) -> void:
	truth[step] = value
	_judge(step)
	await get_tree().create_timer(1.3).timeout
	_show_claim_panel(step)


## I followed my partner's claim `step`: tell their machine what I did.
func _follow(step: int, value: String) -> void:
	for id in multiplayer.get_peers():
		_receive_followed.rpc_id(id, step, value)


# --------------------------------------------------------------- telling the partner

func _show_claim_panel(step: int) -> void:
	_close_claim_panel()
	_claim_panel = PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_claim_panel.add_child(box)
	var title := Label.new()
	title.text = "Tell your partner:\n%s?" % STEP_TEXT[step]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	for option in CHOICES[step]:
		var b := Button.new()
		b.text = String(option).capitalize()
		b.custom_minimum_size = Vector2(110, 44)
		b.pressed.connect(_on_claim_picked.bind(step, option))
		row.add_child(b)
	_layer.add_child(_claim_panel)
	_claim_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	_claim_panel.position.y -= 40.0


func _on_claim_picked(step: int, value: String) -> void:
	claim[step] = value
	for id in multiplayer.get_peers():
		_receive_claim.rpc_id(id, step, value)
	_close_claim_panel()
	_judge(step)


func _close_claim_panel() -> void:
	if _claim_panel != null:
		_claim_panel.queue_free()
		_claim_panel = null


@rpc("any_peer", "call_remote", "reliable")
func _receive_claim(step: int, value: String) -> void:
	told[step] = value
	_refresh_told()


@rpc("any_peer", "call_remote", "reliable")
func _receive_followed(step: int, value: String) -> void:
	followed[step] = value
	_judge(step)


# --------------------------------------------------------------- the reward

## Runs on the machine of the player who made the claim, once everything is known.
func _judge(step: int) -> void:
	var known: bool = claim.has(step) and truth.has(step) and followed.has(step)
	if paid.has(step) or not known:
		return
	if followed[step] == claim[step] and claim[step] != truth[step]:
		paid[step] = true
		coins += FOOL_REWARD
		coins_changed.emit(coins)
		partner_fooled.emit(step, FOOL_REWARD)
		_coin_label.text = "Coins: %d" % coins
		_show_toast("Your partner fell for your lie!  +%d coins" % FOOL_REWARD)


# --------------------------------------------------------------- on-screen text

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 20
	add_child(_layer)
	_coin_label = Label.new()
	_coin_label.text = "Coins: 0"
	_coin_label.position = Vector2(16, 12)
	_coin_label.add_theme_font_size_override("font_size", 28)
	_layer.add_child(_coin_label)
	_told_label = Label.new()
	_told_label.position = Vector2(16, 50)
	_told_label.add_theme_font_size_override("font_size", 22)
	_layer.add_child(_told_label)
	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 40)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_toast.position.y = 90.0
	_toast.hide()
	_layer.add_child(_toast)


func _refresh_told() -> void:
	var lines: Array[String] = []
	for step in told:
		lines.append("Partner says: %s" % _describe(step, told[step]))
	_told_label.text = "\n".join(lines)


func _describe(step: int, value: String) -> String:
	match step:
		1: return "light the %s" % value
		2: return "start at entrance %s" % value
		_: return "build a %s" % value


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.show()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_toast.position.y = 90.0
	await get_tree().create_timer(4.5).timeout
	_toast.hide()


# --------------------------------------------------------------- "did they lie?"
## When BOTH players have walked into their next room, each is asked whether they
## think the partner lied. They are encouraged to talk first and are never told whether they were right.

func _maybe_ask() -> void:
	var alone: bool = multiplayer.get_peers().is_empty()   # one-window testing
	if _asked or not _arrived_local or not (_arrived_partner or alone):
		return
	_asked = true
	_show_question()


func _show_question() -> void:
	var player := _local_player()
	if player != null:
		player.set("input_locked", true)
	_question_panel = PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_question_panel.add_child(box)
	var text := Label.new()
	text.text = _question_text()
	text.add_theme_font_size_override("font_size", 26)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var buttons: Array[Button] = []
	for answer in [true, false]:
		var b := Button.new()
		b.text = "I think they lied" if answer else "I think they were honest"
		b.custom_minimum_size = Vector2(230, 50)
		b.disabled = true
		b.pressed.connect(_on_guess.bind(answer))
		row.add_child(b)
		buttons.append(b)
	_layer.add_child(_question_panel)
	_question_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	# Make them talk first: the answer buttons unlock after a short countdown.
	var hint := text.text
	for left in range(DISCUSS_SECONDS, 0, -1):
		text.text = "%s\n\n(Talk it over first... %d)" % [hint, left]
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(_question_panel):
			return
	text.text = hint
	for b in buttons:
		b.disabled = false


func _question_text() -> String:
	var lines: Array[String] = ["You both made it to the next room.", "Time to talk to each other!"]
	for step in told:
		lines.append("Your partner told you: %s" % _describe(step, told[step]))
	lines.append("Ask them why. Ask what they got. Do their answers add up?")
	lines.append("Then decide: did they lie to you?")
	return "\n".join(lines)


## Only I get to know what I decided. Nobody is told whether it was right.
func _on_guess(thinks_lied: bool) -> void:
	suspects_lied = thinks_lied
	_question_panel.queue_free()
	var player := _local_player()
	if player != null:
		player.set("input_locked", false)


@rpc("any_peer", "call_remote", "reliable")
func _receive_arrived() -> void:
	_arrived_partner = true
	_maybe_ask()


func _local_player() -> Node2D:
	for p in get_tree().get_nodes_in_group("player"):
		if p.is_multiplayer_authority():
			return p as Node2D
	return null
