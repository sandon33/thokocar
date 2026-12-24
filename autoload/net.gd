extends Node

signal closed(reason: String)

const PORT: int = 7654
const MAX_PLAYERS: int = 6
# Expanded arena, directional pads and aimed fire.
const PROTOCOL: int = 8
var host_port: int = PORT
var join_port: int = PORT
var peer: ENetMultiplayerPeer
var deadline: int = 0
var pending: Dictionary[int, int] = {}


func _ready() -> void:
	multiplayer.connection_failed.connect(close.bind("Connection failed. Check the IP or room capacity."))
	multiplayer.server_disconnected.connect(close.bind("Host disconnected."))
	multiplayer.peer_connected.connect(_track)
	multiplayer.peer_disconnected.connect(_forget)


func _track(id: int) -> void:
	if multiplayer.is_server():
		pending[id] = Time.get_ticks_msec() + 10000


func _forget(id: int) -> void:
	pending.erase(id)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if deadline and now >= deadline:
		close("Join timed out. The room may be full or unreachable.")
	for id: int in pending.keys():
		if now >= pending[id]:
			pending.erase(id)
			peer.disconnect_peer(id)


func host_game() -> Error:
	if peer:
		return ERR_ALREADY_IN_USE
	var server := ENetMultiplayerPeer.new()
	var result := server.create_server(host_port, MAX_PLAYERS - 1)
	if result == OK:
		peer = server
		multiplayer.multiplayer_peer = peer
	return result


func join_game(ip: String) -> Error:
	if peer:
		return ERR_ALREADY_IN_USE
	var address := ip.strip_edges()
	if not address.is_valid_ip_address():
		return ERR_INVALID_PARAMETER
	var client := ENetMultiplayerPeer.new()
	var result := client.create_client(address, join_port)
	if result == OK:
		peer = client
		deadline = Time.get_ticks_msec() + 10000
		multiplayer.multiplayer_peer = peer
	return result


func close(reason: String = "") -> void:
	if not peer:
		return
	if peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		for id in multiplayer.get_peers():
			if multiplayer.is_server() or id == 1:
				peer.disconnect_peer(id)
		peer.host.flush()
	deadline = 0
	pending.clear()
	peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer = null
	closed.emit(reason)
