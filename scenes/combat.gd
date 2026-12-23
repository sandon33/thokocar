extends Node3D

const Kart := preload("res://scenes/player.gd")
const Rocket := preload("res://assets/models/rocket.obj")
const Yard := preload("res://scenes/switchyard.gd")
const Phase = GameState.Phase
var crates: Array[Node3D] = []
var centers := PackedVector3Array()
var cooldowns := PackedInt32Array()
var shots: Dictionary = {}
var requests: Dictionary = {}
var serial := 0
var round_id := -1
var feed: Array[Dictionary] = []
var effects: Array[Node3D] = []
var dirty := false
var hud := CanvasLayer.new()
var status := Label.new()
var notices := Label.new()
var standings := Label.new()
@onready var players: Node3D = $"../Players"


func _ready() -> void:
	process_physics_priority = 10
	GameState.changed.connect(_phase)
	GameState.departed.connect(_departed)
	for point in get_tree().get_nodes_in_group("Crates"):
		if $"../Switchyard".is_ancestor_of(point):
			_crate(point.position)
	add_child(hud)
	hud.layer = 0
	for label: Label in [status, notices, standings]:
		hud.add_child(label)
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_color_override("font_outline_color", Color("102337"))
		label.add_theme_font_size_override("font_size", 18)
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	status.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	status.position -= Vector2(24,64)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	notices.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	notices.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	notices.position += Vector2(-24,22)
	notices.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	standings.position = Vector2(24,60)
	_phase()


func _crate(at: Vector3) -> void:
	var box := Node3D.new()
	add_child(box)
	box.position = at + Vector3.UP
	crates.append(box)
	centers.append(box.position)
	for i in 3:
		var part := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.2,1.2,1.2) if i == 0 else Vector3(1.24,0.12,1.24)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("ffbd24") if i == 0 else Color("19283e")
		mesh.material = mat
		part.mesh = mesh
		part.position.y = [0,0.46,-0.46][i]
		box.add_child(part)
	for side in 4:
		var symbol := Label3D.new()
		symbol.text = "»"
		symbol.pixel_size = 0.018
		symbol.font_size = 58
		symbol.rotation.y = side * PI / 2
		symbol.position = symbol.basis.z * 0.61
		box.add_child(symbol)


func _phase() -> void:
	hud.visible = GameState.phase == Phase.ACTIVE
	visible = hud.visible or GameState.phase == Phase.COUNTDOWN
	if visible and round_id == GameState.round_id:
		return
	round_id = GameState.round_id if visible else -1
	cooldowns.resize(crates.size())
	cooldowns.fill(-1)
	for crate in crates:
		crate.show()
	for shot: Dictionary in shots.values():
		shot.mesh.queue_free()
	for effect in effects:
		if is_instance_valid(effect):
			effect.queue_free()
	effects.clear()
	shots.clear()
	requests.clear()
	feed.clear()
	serial = 0
	dirty = false


func _departed(id: int) -> void:
	requests.erase(id)
	for key: int in shots.keys():
		if shots[key].owner == id:
			_end.rpc(round_id, key, Vector3.ZERO, false)


func _kart(id: int) -> Kart:
	if not GameState.roster.has(id) or GameState.roster[id].left:
		return null
	return players.get_node_or_null(str(GameState.roster[id].slot)) as Kart


func _unhandled_input(event: InputEvent) -> void:
	if GameState.phase != Phase.ACTIVE or get_parent().confirming:
		return
	var key: bool = event is InputEventKey and event.keycode == KEY_SPACE and not event.echo
	var mouse: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if (key or mouse) and event.is_pressed():
		fire()


func fire() -> void:
	var id := multiplayer.get_unique_id()
	var kart := _kart(id)
	if not kart or not kart.ammo or kart.hp <= 0:
		return
	if multiplayer.is_server():
		_request(id, kart.life, kart.ammo)
	else:
		request_fire.rpc_id(1, round_id, kart.life, kart.ammo)


@rpc("any_peer", "reliable", "call_remote", 3)
func request_fire(number: int, life: int, token: int) -> void:
	if multiplayer.is_server() and number == round_id:
		_request(multiplayer.get_remote_sender_id(), life, token)


func _request(id: int, life: int, token: int) -> void:
	var kart := _kart(id)
	if GameState.phase == Phase.ACTIVE and kart and kart.hp > 0 and kart.life == life and token > 0 and kart.ammo == token:
		requests[id] = token


func _physics_process(_delta: float) -> void:
	if GameState.phase != Phase.ACTIVE or GameState.round_id != round_id:
		return
	if multiplayer.is_server():
		for kart: Kart in players.get_children():
			if kart.hp <= 0 and GameState.ticks <= kart.revive_at:
				_revive(kart)
			elif kart.hp > 0 and kart.position.y < -5:
				_kill(kart, kart.driver_id)
		_collect()
		for id: int in requests:
			var kart := _kart(id)
			if kart and kart.hp > 0 and kart.ammo == requests[id]:
				_launch(kart)
		requests.clear()
	_advance()
	if dirty and multiplayer.is_server():
		var rows := {}
		for kart: Kart in players.get_children():
			if not kart.is_queued_for_deletion():
				var row: Dictionary = GameState.roster[kart.driver_id]
				rows[kart.driver_id] = [kart.hp,kart.ammo,kart.revive_at,kart.shield_until,row.kos,row.deaths]
		if multiplayer.get_peers().size():
			_sync.rpc(round_id, rows, cooldowns)
		dirty = false


func _collect() -> void:
	for i in crates.size():
		if cooldowns[i] != -1:
			if GameState.ticks > cooldowns[i]:
				continue
			cooldowns[i] = -1
			crates[i].show()
			dirty = true
		var winner: Kart = null
		var best := 1.6 * 1.6
		for kart: Kart in players.get_children():
			if kart.ammo or kart.hp <= 0 or kart.is_queued_for_deletion():
				continue
			var dist := (kart.position+Vector3.UP).distance_squared_to(centers[i])
			if dist < best or (winner and dist == best and int(str(kart.name)) < int(str(winner.name))):
				best = dist
				winner = kart
		if winner:
			serial += 1
			winner.ammo = serial
			cooldowns[i] = maxi(0,GameState.ticks - 480)
			crates[i].hide()
			dirty = true


@rpc("authority", "reliable")
func _sync(number: int, rows: Dictionary, pads: PackedInt32Array) -> void:
	if number != round_id or GameState.phase != Phase.ACTIVE:
		return
	cooldowns = pads
	for i in crates.size():
		crates[i].visible = cooldowns[i] == -1
	for id: int in rows:
		var kart := _kart(id)
		if kart:
			var row: Array = rows[id]
			kart.hp = row[0]
			kart.ammo = row[1]
			kart.revive_at = row[2]
			kart.shield_until = row[3]
			GameState.roster[id].kos = row[4]
			GameState.roster[id].deaths = row[5]
			kart.model.visible = kart.hp > 0
			kart.collision_layer = 2 if kart.hp > 0 else 0


func _ray(a: Vector3, b: Vector3, mask: int, exclude: Array[RID] = []) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,mask,exclude))


func _launch(kart: Kart) -> void:
	var origin := kart.position + Vector3.UP
	var forward := -kart.basis.z
	var direction := forward
	var nearest := 95.0
	for other: Kart in players.get_children():
		if other == kart or other.hp <= 0:
			continue
		var offset := other.position - kart.position
		if offset.length() < nearest and offset.normalized().dot(forward) >= cos(deg_to_rad(6)) and _ray(origin,origin+offset,1).is_empty():
			nearest = offset.length()
			direction = offset.normalized()
	var token := kart.ammo
	kart.ammo = 0
	kart.shield_until = -1
	dirty = true
	_spawn.rpc(round_id, token, kart.driver_id, origin, direction)


@rpc("authority", "call_local", "reliable")
func _spawn(number: int, token: int, id: int, origin: Vector3, direction: Vector3) -> void:
	if number != round_id or shots.has(token):
		return
	var mesh := MeshInstance3D.new()
	mesh.mesh = Rocket
	add_child(mesh)
	mesh.position = origin
	mesh.look_at(origin + direction)
	shots[token] = {"owner": id, "mesh": mesh, "step": direction * (38.0/60), "age": 0}


func _advance() -> void:
	var hits := {}
	for token: int in shots.keys():
		var shot: Dictionary = shots[token]
		var point: Vector3 = shot.mesh.position
		var next: Vector3 = point + shot.step
		shot.age += 1
		if multiplayer.is_server():
			var exclude: Array[RID] = []
			var shooter := _kart(shot.owner)
			if shooter and shot.age <= 3:
				exclude.append(shooter.get_rid())
			var hit := _ray(point,next,3,exclude)
			if hit or shot.age >= 150:
				var blast: Vector3 = hit.position + hit.normal*0.025 if hit else next
				_blast(blast, shot.owner, hits)
				_end.rpc(round_id,token,blast,true)
				continue
		shot.mesh.position = next
	for id: int in hits:
		var kart := _kart(id)
		if kart:
			kart.hp = maxi(0,kart.hp - 60 * hits[id].size())
			dirty = true
			if kart.hp == 0:
				var killer: int = hits[id][0]
				for attacker: int in hits[id]:
					if hits[id].count(attacker) > hits[id].count(killer):
						killer = attacker
				_kill(kart,killer)


func _blast(point: Vector3, attacker: int, hits: Dictionary) -> void:
	for target: Kart in players.get_children():
		if target.hp <= 0 or target.is_queued_for_deletion() or (target.shield_until >= 0 and GameState.ticks > target.shield_until):
			continue
		var center := target.position + Vector3.UP
		if center.distance_to(point) > 4 or _ray(point,center,1):
			continue
		if not hits.has(target.driver_id):
			hits[target.driver_id] = []
		hits[target.driver_id].append(attacker)
		target.velocity += (center-point).normalized()*12


@rpc("authority", "call_local", "reliable")
func _end(number: int, token: int, point: Vector3, explode: bool) -> void:
	if number != round_id or not shots.has(token):
		return
	shots[token].mesh.queue_free()
	shots.erase(token)
	if explode:
		var ball := MeshInstance3D.new()
		ball.mesh = SphereMesh.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("ff9838")
		ball.material_override = mat
		add_child(ball)
		ball.position = point
		effects.append(ball)
		var tween := ball.create_tween()
		tween.tween_property(ball,"scale",Vector3.ONE*5,0.12)
		tween.tween_property(ball,"scale",Vector3.ZERO,0.22)
		tween.tween_callback(effects.erase.bind(ball))
		tween.tween_callback(ball.queue_free)


func _kill(kart: Kart, attacker: int) -> void:
	var id := kart.driver_id
	GameState.roster[id].deaths += 1
	var text: String = GameState.roster[id].name + " crashed"
	if attacker != id:
		GameState.roster[attacker].kos += 1
		text = "%s  KO  %s" % [GameState.roster[attacker].name,GameState.roster[id].name]
	kart.hp = 0
	kart.ammo = 0
	kart.charge = 0
	kart.boost = 0
	kart.model.hide()
	kart.collision_layer = 0
	kart.revive_at = GameState.ticks - 180
	_notice.rpc(round_id,text)
	dirty = true


@rpc("authority","call_local","reliable")
func _notice(number: int, text: String) -> void:
	if number == round_id:
		feed.append({"text":text, "expires":GameState.ticks-240})
		if feed.size() > 3:
			feed.pop_front()


func _revive(kart: Kart) -> void:
	var best := 3.0
	var spawn := Vector3.ZERO
	for point: Vector3 in Yard.SPAWNS:
		var distance := INF
		for other: Kart in players.get_children():
			if other.hp > 0:
				distance = minf(distance,point.distance_to(other.position))
		if distance > best:
			best = distance
			spawn = point
	if spawn == Vector3.ZERO:
		return
	kart.respawn(spawn + Vector3.UP*0.02)
	kart.hp = 100
	kart.revive_at = -1
	kart.shield_until = maxi(0, GameState.ticks-120)
	kart.model.show()
	kart.collision_layer = 2
	dirty = true


func _process(delta: float) -> void:
	if not visible:
		return
	for i in crates.size():
		var crate := crates[i]
		crate.rotate_y(delta*PI/2)
		crate.position.y = centers[i].y + 0.15*sin(GameState.ticks*0.05)
	var kart := _kart(multiplayer.get_unique_id())
	if not kart:
		return
	var weapon := "ROCKET   [SPACE]" if kart.ammo else "FIND A CRATE"
	status.text = "%d HP    /    %s" % [kart.hp, weapon]
	if kart.shield.visible:
		status.text = "SHIELD    /    " + status.text
	if kart.hp <= 0:
		status.text = "RESPAWN IN %d" % maxi(1,ceili((GameState.ticks-kart.revive_at)/60.0))
	while feed and GameState.ticks <= feed[0].expires:
		feed.pop_front()
	notices.text = "\n".join(feed.map(func(line: Dictionary) -> String: return line.text))
	var lines := PackedStringArray()
	for row: Dictionary in GameState.roster.values():
		if not row.left:
			lines.append("%d KO   %s" % [row.kos,row.name])
	standings.text = "\n".join(lines)
