extends Node

# Launch two debug processes with tests/rooms.tscn -- host or -- guest.
const Phase = GameState.Phase
var main: Node
var host := false
var finished := 0
var played := 0
var started := 0


func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	host = OS.get_cmdline_user_args().has("host")
	multiplayer.peer_connected.connect(func(id: int) -> void: print("Connected ", id))
	GameState.changed.connect(func() -> void: print(Time.get_ticks_msec(), " phase ", GameState.phase))
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	started = Time.get_ticks_msec()
	GameState.driver_name = "Host" if host else "Guest"
	if not host:
		_click("Join room")
		_click("Cancel")
		assert(GameState.phase == Phase.MENU and Net.peer == null)
	_click("Host room" if host else "Join room")


func _click(caption: String) -> void:
	for node in main.panel.find_children("*", "Button", true, false):
		if node.text == caption and not node.disabled:
			node.pressed.emit()
			return
	push_error("Missing action " + caption)
	get_tree().quit(2)


func _physics_process(_delta: float) -> void:
	if Time.get_ticks_msec() - started > 60000:
		push_error("Timeout in phase %d: %s" % [GameState.phase, GameState.message])
		get_tree().quit(3)
		return
	match GameState.phase:
		Phase.COUNTDOWN:
			if host:
				GameState.ticks = mini(GameState.ticks, 30)
		Phase.LOBBY:
			if GameState.roster.size() != 2:
				return
			if host and GameState.waiting().is_empty():
				_click("Start match")
			elif not host and not GameState.roster[multiplayer.get_unique_id()].ready:
				_click("Ready")
		Phase.ACTIVE:
			if played < GameState.round_id:
				assert(main.players.get_child_count() == 2)
				played += 1
				if not host:
					Input.action_press("ui_up")
				print("Active ", played)
				if host:
					GameState.ticks = 60
		Phase.RESULTS:
			if finished != played:
				Input.action_release("ui_up")
				assert(GameState.results.size() == 2)
				finished = played
				print("Finished ", finished)
			if host and GameState.waiting().is_empty():
				if finished == 1:
					_click("Rematch")
				else:
					_click("Leave")
					_click("Leave")
			elif not host and not GameState.roster[multiplayer.get_unique_id()].ready:
				_click("Vote rematch")
		Phase.MENU:
			if finished == 2 and main.players.get_child_count() == 0:
				print("PASS two rounds, rematch and clean exit")
				get_tree().quit()
