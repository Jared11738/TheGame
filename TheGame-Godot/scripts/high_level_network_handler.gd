extends Node

## Emitted right after this machine starts hosting, so the spawner can
## create the host's own player (the host plays too, on Side A).
signal server_started

const IP_ADDRESS: String="localhost"
const PORT: int=42069


var peer: ENetMultiplayerPeer

func start_server() -> void:
	peer = ENetMultiplayerPeer.new()
	peer.create_server(PORT)
	multiplayer.multiplayer_peer=peer
	server_started.emit()

func start_client() -> void:
	peer = ENetMultiplayerPeer.new()
	peer.create_client(IP_ADDRESS, PORT)
	multiplayer.multiplayer_peer=peer

