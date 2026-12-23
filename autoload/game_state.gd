extends Node

signal changed
signal prepare(round_number: int, arena: String)
signal departed(id: int)
signal input_received(id: int, life: int, sequence: int, commands: PackedVector3Array)
signal snapshot_received(id: int, life: int, tick: int, ack: int, state: PackedVector3Array)

enum Phase { MENU, CONNECTING, LOBBY, LOADING, COUNTDOWN, ACTIVE, RESULTS }
const ARENA := "switchyard"
const PAINT := [
	Color("ff7265"), # Coral · circle
	Color("57afff"), # Blue · diamond
	Color("ffd264"), # Gold · triangle
	Color("60edbf"), # Mint · square
	Color("b57cff"), # Violet · star
	Color("ff7cc8"), # Pink · cross
]
const PAINT_NAMES := ["Coral", "Blue", "Gold", "Mint", "Violet", "Pink"]
const SLOT_SHAPES := ["●", "◆", "▲", "■", "★", "✚"]
var phase := Phase.MENU
var roster: Dictionary = {}
var results: Dictionary = {}
var round_id := 0
var ticks := 0
var message := ""
var driver_name := ""
var paint := 0
var _loaded: Dictionary = {}


func _ready() -> void:
	Net.closed.connect(_reset)
	multiplayer.connected_to_server.connect(_introduce)
	multiplayer.peer_disconnected.connect(_remove)


func _reset(reason: String) -> void:
	phase = Phase.MENU
	round_id = 0
	ticks = 0
	roster.clear()
	results.clear()
	_loaded.clear()
	message = reason
	changed.emit()


func connect_room(host: bool, ip: String) -> void:
	var error := Net.host_game() if host else Net.join_game(ip)
	if error != OK:
		message = "Enter a valid IP address." if error == ERR_INVALID_PARAMETER else error_string(error)
		if host:
			message = "Cannot host on UDP 7654. " + message
		changed.emit()
		return
	message = ""
	if host:
		phase = Phase.LOBBY
		_register(1, driver_name, paint)
	else:
		phase = Phase.CONNECTING
		changed.emit()


func _introduce() -> void:
	register.rpc_id(1, Net.PROTOCOL, driver_name, paint)


@rpc("any_peer", "reliable")
func register(version: int, nickname: String, color: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not Net.pending.has(id):
		return
	if version != Net.PROTOCOL or phase != Phase.LOBBY or roster.size() >= Net.MAX_PLAYERS:
		var reason := "Different game version." if version != Net.PROTOCOL else ("Round in progress." if phase != Phase.LOBBY else "Room is full.")
		reject.rpc_id(id, reason)
		return
	Net.pending.erase(id)
	if not _register(id, nickname, color):
		reject.rpc_id(id, "Room is full.")


@rpc("authority", "reliable")
func reject(reason: String) -> void:
	Net.close(reason)


func _register(id: int, nickname: String, color: int) -> bool:
	var slot := -1
	for index in range(Net.MAX_PLAYERS):
		if roster.values().all(func(row: Dictionary) -> bool: return row.slot != index):
			slot = index
			break
	if slot < 0:
		return false
	roster[id] = {"slot": slot, "ready": id == 1, "left": false, "kos": 0, "deaths": 0}
	_profile(id, nickname, color)
	return true


func _profile(id: int, nickname: String, color: int) -> void:
	var row: Dictionary = roster[id]
	var clean := nickname.left(64).strip_edges().left(16)
	for i in clean.length():
		if clean.unicode_at(i) < 32 or clean.unicode_at(i) == 127:
			clean = ""
			break
	row.name = clean if clean else "Driver %d" % (row.slot + 1)
	row.paint = clampi(color, 0, PAINT.size() - 1)
	row.ready = id == 1
	_publish()


func edit_profile() -> void:
	if multiplayer.is_server():
		_profile(1, driver_name, paint)
	else:
		update_profile.rpc_id(1, driver_name, paint)


@rpc("any_peer", "reliable")
func update_profile(nickname: String, color: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and phase == Phase.LOBBY and roster.has(id):
		_profile(id, nickname, color)


@rpc("any_peer", "reliable")
func vote(number: int, expected: int, value: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or number != round_id or expected != phase:
		return
	if phase in [Phase.LOBBY, Phase.RESULTS] and roster.has(id) and not roster[id].left:
		if roster[id].ready != value:
			roster[id].ready = value
			_publish()


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func drive(number: int, life: int, sequence: int, commands: PackedVector3Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or phase != Phase.ACTIVE or number != round_id:
		return
	if not roster.has(id) or roster[id].left or commands.size() != 4:
		return
	for command in commands:
		if not command.is_finite() or absf(command.x) > 1 or absf(command.y) > 1 or command.z < 0 or command.z > 1:
			return
	input_received.emit(id, life, sequence, commands)


@rpc("authority", "call_remote", "unreliable", 2)
func snapshot(number: int, id: int, life: int, tick: int, ack: int, state: PackedVector3Array) -> void:
	if phase == Phase.ACTIVE and number == round_id:
		snapshot_received.emit(id, life, tick, ack, state)


func waiting() -> String:
	var count := 0
	var missing: Array[String] = []
	for row: Dictionary in roster.values():
		if not row.left:
			count += 1
			if not row.ready:
				missing.append(row.name)
	if not missing.is_empty():
		return "Waiting for %s" % ", ".join(missing)
	return "Invite another driver to start." if count < 2 else ""


func start() -> void:
	if not multiplayer.is_server() or phase not in [Phase.LOBBY, Phase.RESULTS] or waiting() or Net.pending:
		return
	Net.peer.refuse_new_connections = true
	round_id += 1
	results.clear()
	_loaded.clear()
	_clean_rows()
	message = ""
	_transition(Phase.LOADING, 900)


func _clean_rows() -> void:
	for id: int in roster.keys():
		if roster[id].left:
			roster.erase(id)
		else:
			roster[id].ready = id == 1
			roster[id].kos = 0
			roster[id].deaths = 0


func lobby(reason: String = "") -> void:
	if not multiplayer.is_server() or not Net.peer:
		return
	Net.peer.refuse_new_connections = false
	results.clear()
	_clean_rows()
	message = reason
	_transition(Phase.LOBBY, 0)


func arena_ready(number: int) -> void:
	if multiplayer.is_server():
		_ack(1, number)
	else:
		loaded.rpc_id(1, number)


@rpc("any_peer", "reliable")
func loaded(number: int) -> void:
	if multiplayer.is_server():
		_ack(multiplayer.get_remote_sender_id(), number)


func _ack(id: int, number: int) -> void:
	if phase != Phase.LOADING or number != round_id or not roster.has(id):
		return
	_loaded[id] = true
	if _loaded.size() == roster.size():
		_transition(Phase.COUNTDOWN, 180)


func _remove(id: int) -> void:
	if not multiplayer.is_server() or not roster.has(id):
		return
	departed.emit(id)
	roster[id].left = true
	if phase in [Phase.LOADING, Phase.COUNTDOWN]:
		lobby("A driver left before the start.")
	elif phase == Phase.ACTIVE and waiting_count() < 2:
		lobby("Round cancelled. Too few drivers.")
	else:
		if phase == Phase.LOBBY:
			roster.erase(id)
		_publish()


func waiting_count() -> int:
	return roster.values().filter(func(row: Dictionary) -> bool: return not row.left).size()


func _physics_process(_delta: float) -> void:
	if ticks <= 0:
		return
	ticks -= 1
	if not multiplayer.is_server():
		return
	if ticks > 0:
		if ticks % 60 == 0:
			sync_time.rpc(round_id, phase, ticks)
		return
	match phase:
		Phase.LOADING:
			lobby("Loading timed out. Try again.")
		Phase.COUNTDOWN:
			_transition(Phase.ACTIVE, 10800)
		Phase.ACTIVE:
			results = roster.duplicate(true)
			_transition(Phase.RESULTS, 0)


@rpc("authority", "unreliable_ordered")
func sync_time(number: int, state: int, remaining: int) -> void:
	if number == round_id and phase == state:
		ticks = remaining


func _transition(next: Phase, duration: int) -> void:
	phase = next
	ticks = duration
	_publish()


func _publish() -> void:
	if multiplayer.get_peers().size():
		receive.rpc(phase, round_id, ticks, roster, results, message, ARENA)
	changed.emit()
	if phase == Phase.LOADING:
		prepare.emit(round_id, ARENA)


@rpc("authority", "reliable")
func receive(state: Phase, number: int, remaining: int, rows: Dictionary, table: Dictionary, note: String, arena: String) -> void:
	if not rows.has(multiplayer.get_unique_id()) or number < round_id:
		return
	Net.deadline = 0
	phase = state
	round_id = number
	ticks = remaining
	roster = rows
	results = table
	message = note
	changed.emit()
	if phase == Phase.LOADING:
		prepare.emit(number, arena)
