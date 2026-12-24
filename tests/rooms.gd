extends Node

# Launch two debug processes with tests/rooms.tscn -- host or -- guest.
const Phase = GameState.Phase
var main: Node
var host := false
var finished := 0
var played := 0
var started := 0
var moved := false
var count := 2
var crossed := false
var landed := false
var errors: Array[float] = []
var frame := 0
var voted := -1
var battle := false
var contact := false
var closest := INF
var full := false
var saw_damage := false
var saw_ko := false
var saw_shield := false
var fired := 0
var fifth: ENetMultiplayerPeer
var probe_ticks := 0
var deck := [35,0,60,0,0,0]
var saw_blaster := false
var saw_mine := false


func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	host = OS.get_cmdline_user_args().has("host")
	contact = OS.get_cmdline_user_args().has("contact")
	battle = OS.get_cmdline_user_args().has("battle")
	full = OS.get_cmdline_user_args().has("full")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("host_port="):
			Net.host_port = arg.get_slice("=",1).to_int()
		if arg.begins_with("port="):
			Net.join_port = arg.get_slice("=",1).to_int()
		if arg == "four":
			count = 4
		if arg == "six":
			count = 6
	multiplayer.peer_connected.connect(func(id: int) -> void: print("Connected ", id))
	GameState.changed.connect(func() -> void: print(Time.get_ticks_msec(), " phase ", GameState.phase))
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	if battle and host:
		main.get_node("Combat").roll = func() -> int: return deck.pop_front() if count >= 4 and deck else 0
	started = Time.get_ticks_msec()
	GameState.driver_name = "Host" if host else "Guest"
	if not host and Net.join_port == Net.PORT:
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
	if Time.get_ticks_msec() - started > (245000 if full else 60000):
		push_error("Timeout in phase %d: %s" % [GameState.phase, GameState.message])
		get_tree().quit(3)
		return
	match GameState.phase:
		Phase.COUNTDOWN:
			if contact:
				if main.players.get_child_count() == 2:
					for slot in 2:
						var car := main.players.get_node(str(slot)) as CharacterBody3D
						car.position = Vector3(0,0.01,36-slot*14)
						car.rotation.y = PI*slot
				if host:
					GameState.ticks = mini(GameState.ticks,60)
				return
			if battle:
				if main.players.get_child_count() == count:
					main.players.get_node("0").position = Vector3(11,0.02,24)
					main.players.get_node("1").position = Vector3(20,0.02,24)
					main.players.get_node("1").rotation.y = PI/2
					if count >= 4:
						main.players.get_node("2").position = Vector3(-20,0.02,-24)
						main.players.get_node("3").position = Vector3(-20,0.02,24)
					if count >= 6:
						main.players.get_node("4").position = Vector3(30,0.02,-24)
						main.players.get_node("5").position = Vector3(-30,0.02,24)
				return
			if main.players.get_child_count() == count:
				var runner := main.players.get_node("1") as CharacterBody3D
				runner.position = Vector3(0,0.02,21)
				runner.rotation.y = 0
			if host:
				GameState.ticks = mini(GameState.ticks, 60)
		Phase.LOBBY:
			if GameState.roster.size() != count:
				return
			if host and GameState.waiting().is_empty():
				if count == Net.MAX_PLAYERS and probe_ticks < 120:
					if fifth == null:
						fifth = ENetMultiplayerPeer.new()
						assert(fifth.create_client("127.0.0.1",Net.host_port) == OK)
					if fifth.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
						fifth.poll()
					assert(fifth.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED)
					probe_ticks += 1
					if probe_ticks == 120:
						fifth.close()
						print("PASS extra peer denied during full lobby")
					return
				_click("Start match")
			elif not host and voted < 0:
				voted = 0
				_click("Ready")
		Phase.ACTIVE:
			if contact:
				_contact()
				return
			if battle:
				_battle()
				return
			if played < GameState.round_id:
				assert(main.players.get_child_count() == count)
				played += 1
				moved = false
				crossed = false
				landed = false
				frame = 0
				var owned := 0
				for kart in main.players.get_children():
					if kart.local:
						owned += 1
						assert(kart.driver_id == multiplayer.get_unique_id() and kart.camera.current)
						kart.prediction_error.connect(_record)
				assert(owned == 1)
				Input.action_press("ui_up")
				print("Active ", played)
				if host:
					GameState.ticks = 300
			var guest := main.players.get_node("1") as CharacterBody3D
			frame += 1
			if not guest.local:
				if frame in [32, 113]:
					Input.action_press("ui_right")
				if frame in [73, 161]:
					Input.action_release("ui_right")
					Input.action_press("ui_left")
				if frame in [100, 204]:
					Input.action_release("ui_left")
			if guest.position.y > 1.7 and absf(guest.position.z) < 8:
				crossed = true
			if crossed and guest.position.y < 0.12 and guest.position.z < -16 and not landed:
				landed = true
				print("Landing ", guest.position)
			if guest.position.z < -28 and (host or guest.newest > 0):
				moved = true
			if frame == 245 and host:
				guest.respawn(Vector3(12,0.02,22))
				guest._enqueue(guest.driver_id, 0, 500, PackedVector3Array([Vector3.ONE,Vector3.ONE,Vector3.ONE,Vector3.ONE]))
				assert(guest.queue.is_empty() and guest._next_command() == Vector3.ZERO)
			if frame == 225:
				Input.action_release("ui_up")
			if frame == 285:
				assert(guest.life == 1 and guest.position.distance_to(Vector3(12,0,22)) < 0.2)
		Phase.RESULTS:
			if finished != played:
				if battle:
					var scores: Dictionary = GameState.results
					var guest_id: int = scores.keys().filter(func(id: int) -> bool: return scores[id].slot == 1)[0]
					var expected := 1 if played == 1 else 0
					moved = saw_damage and saw_ko and saw_shield and scores[1].deaths == expected and scores[guest_id].kos == expected and main.get_node("Combat").shots.is_empty()
					if count >= 4:
						moved = moved and saw_blaster and saw_mine
					landed = moved
					print("Battle ",played," validated ", moved, " KOs ", scores[guest_id].kos)
				if not moved or not landed:
					push_error("Guest movement or snapshot missing")
					get_tree().quit(4)
					return
				Input.action_release("ui_up")
				Input.action_release("ui_down")
				assert(GameState.results.size() == count)
				finished = played
				print("Finished ", finished)
			if host and GameState.waiting().is_empty():
				if finished == 1:
					_click("Rematch")
				else:
					_click("Leave")
					_click("Leave")
			elif not host and voted != played:
				voted = played
				_click("Vote rematch")
		Phase.MENU:
			if finished == 2 and main.players.get_child_count() == 0:
				if not errors.is_empty():
					errors.sort()
					print("Correction p95 m ", errors[ceili(errors.size()*0.95)-1], " samples ", errors.size())
				print("PASS two rounds, rematch and clean exit")
				get_tree().quit()


func _record(meters: float) -> void:
	errors.append(meters)


func _battle() -> void:
	var target: Node = main.players.get_node("0")
	var driver: Node = main.players.get_node("1")
	if played != GameState.round_id:
		played = GameState.round_id
		print("Battle start ",played," ticks ",GameState.ticks)
		if host and (not full or played == 2):
			GameState.ticks = 870 if played == 1 else 90
	if played == 2:
		return
	if count >= 4:
		var gunner: Node = main.players.get_node("2")
		if gunner.weapon == 1 and gunner.charges == 5:
			saw_blaster = true
		for shot: Dictionary in main.get_node("Combat").shots.values():
			if shot.kind == 2:
				saw_mine = true
	var local: Node = main.players.get_node(str(GameState.roster[multiplayer.get_unique_id()].slot))
	if not host and not saw_ko and local.ammo and local.ammo != fired:
		fired = local.ammo
		print("Firing weapon ",local.weapon)
		main.get_node("Combat").fire()
		main.get_node("Combat").fire()
	if target.hp == 40 and not saw_damage:
		saw_damage = true
		print("First hit ", GameState.ticks)
	if target.hp == 0 and not saw_ko:
		saw_ko = true
		print("KO ", GameState.ticks)
	if saw_ko and target.hp == 100 and target.shield.visible and not saw_shield:
		saw_shield = true
		print("Shielded respawn ",GameState.ticks)
	if saw_ko:
		fired = driver.ammo



func _contact() -> void:
	if played != GameState.round_id:
		played = GameState.round_id
		frame = 0
		closest = INF
		moved = false
		landed = false
		if host:
			GameState.ticks = 220
		Input.action_press("ui_up")
	frame += 1
	var a := main.players.get_node("0") as CharacterBody3D
	var b := main.players.get_node("1") as CharacterBody3D
	var gap := minf(a.position.z - b.position.z,a.get_node("Model").global_position.z - b.get_node("Model").global_position.z)
	closest = minf(closest,gap)
	if frame == 140:
		print("Contact ",played," minimum ",closest," settled ",gap)
		moved = closest >= 1.995 and absf(gap-2.01) < 0.12 and a.hp == 100 and b.hp == 100
		Input.action_release("ui_up")
		Input.action_press("ui_down")
	if frame == 195:
		landed = gap > 5.0
