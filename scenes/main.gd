extends Node3D

const PLAYER: PackedScene = preload("res://scenes/player.tscn")

@onready var spawner: MultiplayerSpawner = $MultiplayerSpawner
@onready var players: Node3D = $Players
@onready var menu: Control = $Overlay/Menu
@onready var address: LineEdit = $Overlay/Menu/Row/IP
@onready var status: Label = $Overlay/Status


func _ready() -> void:
	spawner.spawn_function = _make_player
	$Overlay/Menu/Row/Host.pressed.connect(_host)
	$Overlay/Menu/Row/Join.pressed.connect(_join)
	multiplayer.peer_connected.connect(_add_player)
	multiplayer.peer_disconnected.connect(_remove_player)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_reset.bind("Connection failed. Check the IP and try again."))
	multiplayer.server_disconnected.connect(_reset.bind("Host disconnected."))


func _host() -> void:
	var result := Net.host_game()
	if result != OK:
		status.text = "Could not host: " + error_string(result)
		return
	menu.hide()
	status.text = "Hosting on UDP %d   •   Arrow keys to move" % Net.PORT
	_add_player(multiplayer.get_unique_id())


func _join() -> void:
	var result := Net.join_game(address.text)
	if result != OK:
		status.text = "Could not join: " + error_string(result)
		return
	menu.hide()
	status.text = "Connecting…"


func _connected() -> void:
	status.text = "Connected   •   Arrow keys to move"


func _reset(message: String) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for player in players.get_children():
		player.queue_free()
	status.text = message
	menu.show()


func _add_player(id: int) -> void:
	if not multiplayer.is_server():
		return
	for slot in range(Net.MAX_PLAYERS):
		if not players.has_node(str(slot)):
			spawner.spawn(Vector2i(id, slot))
			return


func _make_player(data: Vector2i) -> Node:
	var player := PLAYER.instantiate() as CharacterBody3D
	player.name = str(data.y)
	player.position = Vector3((data.y - 1.5) * 2.0, 1.05, 0)
	player.set_multiplayer_authority(data.x)
	return player


func _remove_player(id: int) -> void:
	if multiplayer.is_server():
		for player in players.get_children():
			if player.get_multiplayer_authority() == id:
				player.queue_free()
