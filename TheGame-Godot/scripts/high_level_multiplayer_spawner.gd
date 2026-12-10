extends MultiplayerSpawner

@export var network_player: PackedScene
## The host is a player too (Side A). Turn off for a dedicated server that only
## relays; note the two-sided world assumes the host plays.
@export var host_plays: bool = true
## Extra peers beyond this many are disconnected.
@export var max_players: int = 2

func _ready() -> void:
	multiplayer.peer_connected.connect(spawn_player)
	multiplayer.peer_disconnected.connect(despawn_player)
	HighLevelNetworkHandler.server_started.connect(_on_server_started)


func _on_server_started() -> void:
	if host_plays:
		spawn_player(1)


func spawn_player(id: int)->void:
	if !multiplayer.is_server(): return

	var container := get_node(spawn_path)
	if container.has_node(str(id)): return

	if id != 1 and _player_count(container) >= max_players:
		HighLevelNetworkHandler.peer.disconnect_peer(id)
		return

	var player: Node=network_player.instantiate()
	player.name=str(id)

	container.call_deferred("add_child", player)


func despawn_player(id: int) -> void:
	if !multiplayer.is_server(): return
	var player := get_node(spawn_path).get_node_or_null(str(id))
	if player != null:
		player.queue_free()


func _player_count(container: Node) -> int:
	var count := 0
	for child in container.get_children():
		if child.is_in_group("player"):
			count += 1
	return count
