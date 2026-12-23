extends Node

const PORT: int = 7654
const MAX_PLAYERS: int = 4


func host_game() -> Error:
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(PORT, MAX_PLAYERS - 1)
	if result == OK:
		multiplayer.multiplayer_peer = peer
	return result


func join_game(ip: String) -> Error:
	var address := ip.strip_edges()
	if not address.is_valid_ip_address():
		return ERR_INVALID_PARAMETER
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(address, PORT)
	if result == OK:
		multiplayer.multiplayer_peer = peer
	return result
