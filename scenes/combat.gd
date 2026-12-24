extends Node3D

const Finish := preload("res://scenes/finish.gd")

const Kart := preload("res://scenes/player.gd")
const Rocket := preload("res://assets/models/rocket.glb")
const Yard := preload("res://scenes/switchyard.gd")
const Mine := preload("res://assets/models/mine.glb")
const Cannon := preload("res://assets/models/cannon.glb")
const Bolt := preload("res://assets/models/blaster_bolt.glb")
const CrateModel := preload("res://assets/models/charge_crate.glb")
enum Weapon { ROCKET, BLASTER, MINE, CANNON, TURBO }
const NAMES := ["ROCKET", "BLASTER", "MINE", "CANNON", "TURBO SHIELD"]
const CANNON_GRAVITY_STEP := 18.0 / 60.0
const CHARGES := [1,6,1,2,1]
var roll := func() -> int: return randi_range(0,99)
var pointer := Vector2.ZERO
var drag_token := 0
var anchor := Vector2.ZERO
var pull := Vector2.ZERO
var held_token := 0
var repeat_at := 0
var press := 0
var accepted := {}
var contacts := {}
var ram_until := {}
var warning_tone: AudioStreamWAV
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
var last_ko_text := ""
var hit_marker := 0.0
var hit_is_ko := false
var damage_flash := 0.0
var damage_angle := 0.0
var dirty := false
var hud := CanvasLayer.new()
var instruments := preload("res://scenes/instruments.gd").new()
var notices := Label.new()
@onready var players: Node3D = $"../Players"


func _ready() -> void:
	warning_tone = _make_tone()
	process_physics_priority = 10
	GameState.changed.connect(_phase)
	GameState.departed.connect(_departed)
	for point in get_tree().get_nodes_in_group("Crates"):
		if $"../Switchyard".is_ancestor_of(point):
			_crate(point.position)
	add_child(hud)
	hud.layer = 0
	hud.add_child(instruments)
	for label: Label in [notices]:
		hud.add_child(label)
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_color_override("font_outline_color", Color("102337"))
		label.add_theme_font_size_override("font_size", 18)
	notices.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	notices.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	notices.position += Vector2(-24,22)
	notices.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_phase()


func _crate(at: Vector3) -> void:
	var box := Node3D.new()
	add_child(box)
	box.position = at + Vector3.UP
	crates.append(box)
	centers.append(box.position)
	var visual := CrateModel.instantiate() as Node3D
	box.add_child(visual)
	for side in 4:
		var symbol := Label3D.new()
		symbol.text = "»"
		symbol.pixel_size = 0.018
		symbol.font_size = 58
		symbol.rotation.y = side * PI / 2
		symbol.position = symbol.basis.z * 0.62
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
	last_ko_text = ""
	hit_marker = 0.0
	hit_is_ko = false
	damage_flash = 0.0
	serial = 0
	accepted.clear()
	contacts.clear()
	ram_until.clear()
	held_token = 0
	drag_token = 0
	instruments.path.clear()
	press = 0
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


func _is_confirming() -> bool:
	var root := get_parent()
	return root != null and bool(root.get("confirming"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		drag_token = 0
		held_token = 0


func _pull_at(pointer: Vector2) -> Vector2:
	var drag := (pointer-anchor) / (get_viewport().get_visible_rect().size.y*0.27)
	if drag.length() < 0.04:
		return Vector2.ZERO
	return Vector2(clampf(-drag.x,-1,1),minf(drag.length(),1))


func _unhandled_input(event: InputEvent) -> void:
	if GameState.phase != Phase.ACTIVE or _is_confirming():
		drag_token = 0
		return
	var key: bool = event is InputEventKey and event.keycode == KEY_SPACE and not event.echo
	var mouse: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if drag_token:
		if event is InputEventMouseMotion:
			pointer = event.position
			pull = _pull_at(pointer)
		elif mouse and not event.is_pressed():
			var owner_kart := _kart(multiplayer.get_unique_id())
			if owner_kart and owner_kart.ammo == drag_token:
				fire(_pull_at(event.position))
			drag_token = 0
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			drag_token = 0
		return
	if mouse and event.is_pressed():
		var shooter := _kart(multiplayer.get_unique_id())
		if shooter and shooter.hp > 0 and shooter.ammo and shooter.weapon in [Weapon.CANNON,Weapon.ROCKET]:
			anchor = event.position
			pointer = anchor
			pull = Vector2.ZERO
			drag_token = shooter.ammo
			held_token = 0
			return
	if key or mouse:
		held_token = 0
		if event.is_pressed():
			fire()
			var kart := _kart(multiplayer.get_unique_id())
			if kart and kart.weapon == Weapon.BLASTER:
				held_token = kart.ammo
				repeat_at = GameState.ticks - 9


func fire(aim: Vector2 = Vector2.ZERO) -> void:
	var id := multiplayer.get_unique_id()
	var kart := _kart(id)
	if not kart or not kart.ammo or kart.hp <= 0:
		return
	press += 1
	if multiplayer.is_server():
		_request(id, kart.life, kart.ammo, press, aim)
	else:
		request_fire.rpc_id(1, round_id, kart.life, kart.ammo, press, aim)


@rpc("any_peer", "reliable", "call_remote", 3)
func request_fire(number: int, life: int, token: int, sequence: int, aim: Vector2) -> void:
	if multiplayer.is_server() and number == round_id:
		_request(multiplayer.get_remote_sender_id(), life, token, sequence, aim)


func _request(id: int, life: int, token: int, sequence: int = 1, aim: Vector2 = Vector2.ZERO) -> void:
	if not aim.is_finite() or absf(aim.x) > 1 or aim.y < 0 or aim.y > 1 or absf(aim.x) > aim.y + 0.001:
		return
	var kart := _kart(id)
	if sequence <= accepted.get(id,0):
		return
	accepted[id] = sequence
	if GameState.phase == Phase.ACTIVE and kart and kart.hp > 0 and kart.life == life and token > 0 and kart.ammo == token and GameState.ticks <= kart.next_fire:
		requests[id] = {"token":token,"aim":aim}


func _physics_process(_delta: float) -> void:
	if GameState.phase != Phase.ACTIVE or GameState.round_id != round_id:
		return
	_update_aim()
	if held_token:
		var local := _kart(multiplayer.get_unique_id())
		if not local or local.ammo != held_token or _is_confirming() or not (Input.is_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			held_token = 0
		elif GameState.ticks <= repeat_at:
			fire()
			repeat_at = GameState.ticks - 9
	if multiplayer.is_server():
		# Reserve simultaneous respawns in slot order so two karts never share a pad.
		var due: Array[Kart] = []
		for kart: Kart in players.get_children():
			if kart.hp <= 0 and GameState.ticks <= kart.revive_at:
				due.append(kart)
			elif kart.hp > 0 and kart.position.y < -5:
				_kill(kart, kart.driver_id)
		due.sort_custom(func(a: Kart, b: Kart) -> bool: return int(str(a.name)) < int(str(b.name)))
		var reserved: Array[int] = []
		for kart in due:
			var pad := _revive(kart, reserved)
			if pad >= 0:
				reserved.append(pad)
		_collect()
		for id: int in requests:
			var kart := _kart(id)
			if kart and kart.hp > 0 and kart.ammo == requests[id].token:
				_launch(kart,requests[id].aim)
		requests.clear()
	_advance()
	if dirty and multiplayer.is_server():
		var rows := {}
		for kart: Kart in players.get_children():
			if not kart.is_queued_for_deletion():
				var row: Dictionary = GameState.roster[kart.driver_id]
				rows[kart.driver_id] = [kart.hp,kart.ammo,kart.revive_at,kart.shield_until,row.kos,row.deaths,kart.weapon,kart.charges,kart.turbo_until]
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
			if _turbo(kart) or kart.ammo or kart.hp <= 0 or kart.is_queued_for_deletion():
				continue
			var dist := (kart.position+Vector3.UP).distance_squared_to(centers[i])
			if dist < best or (winner and dist == best and int(str(kart.name)) < int(str(winner.name))):
				best = dist
				winner = kart
		if winner:
			_grant(winner, roll.call())
			cooldowns[i] = maxi(0,GameState.ticks - 480)
			crates[i].hide()
			dirty = true


func _grant(kart: Kart, value: int) -> void:
	serial += 1
	kart.ammo = serial
	kart.weapon = Weapon.ROCKET if value < 30 else (Weapon.BLASTER if value < 55 else (Weapon.MINE if value < 70 else (Weapon.CANNON if value < 90 else Weapon.TURBO)))
	kart.charges = CHARGES[kart.weapon]
	kart.next_fire = GameState.ticks
	dirty = true


func _turbo(kart: Kart) -> bool:
	return kart.turbo_until >= 0 and GameState.ticks > kart.turbo_until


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
			kart.weapon = row[6]
			kart.charges = row[7]
			kart.turbo_until = row[8]
			GameState.roster[id].kos = row[4]
			GameState.roster[id].deaths = row[5]
			kart.model.visible = kart.hp > 0
			kart.collision_layer = 2 if kart.hp > 0 else 0


func _ray(a: Vector3, b: Vector3, mask: int, exclude: Array[RID] = []) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,mask,exclude))


func _shot_velocity(kart: Kart, aim: Vector2) -> Vector3:
	var origin := kart.position + Vector3.UP
	var forward := -kart.basis.z
	var velocity := forward * 38
	match kart.weapon:
		Weapon.CANNON:
			var pitch := 18.0 if aim == Vector2.ZERO else lerpf(12,32,aim.y)
			var power := 26.0 if aim == Vector2.ZERO else lerpf(16,33,aim.y)
			return forward.rotated(kart.basis.x,deg_to_rad(pitch)).rotated(Vector3.UP,-aim.x*0.72)*power
		Weapon.ROCKET:
			if aim != Vector2.ZERO:
				return forward.rotated(kart.basis.x,aim.y*0.12).rotated(Vector3.UP,-aim.x*0.72)*38
			var nearest := 95.0
			for other: Kart in players.get_children():
				if other == kart or other.hp <= 0:
					continue
				var offset := other.position - kart.position
				if offset.length() < nearest and offset.normalized().dot(forward) >= cos(deg_to_rad(6)) and _ray(origin,origin+offset,1).is_empty():
					nearest = offset.length()
					velocity = offset.normalized()*38
		Weapon.BLASTER:
			velocity = forward * 65
	return velocity


func _launch(kart: Kart, aim: Vector2 = Vector2.ZERO) -> void:
	if kart.charges <= 0 or GameState.ticks > kart.next_fire:
		return
	var origin := kart.position + Vector3.UP
	var forward := -kart.basis.z
	var velocity := _shot_velocity(kart,aim)
	match kart.weapon:
		Weapon.BLASTER:
			kart.next_fire = GameState.ticks - 9
		Weapon.MINE:
			var rear := origin - forward * 2.25
			var floor_hit := _ray(rear,rear-Vector3.UP*1.6,1)
			if not floor_hit or floor_hit.normal.y < 0.9 or _ray(origin,rear,3,[kart.get_rid()]):
				return
			origin = floor_hit.position + Vector3.UP*0.03
			if not _mine_clear(origin):
				return
			velocity = Vector3.ZERO
		Weapon.CANNON:
			kart.next_fire = GameState.ticks - 30
		Weapon.TURBO:
			kart.turbo_until = maxi(0,GameState.ticks-240)
	kart.charges -= 1
	if not kart.charges:
		kart.ammo = 0
	kart.shield_until = kart.turbo_until if _turbo(kart) else -1
	dirty = true
	if kart.weapon != Weapon.TURBO:
		serial += 1
		_spawn.rpc(round_id,serial,kart.driver_id,origin,velocity,kart.weapon)


func _mine_clear(point: Vector3) -> bool:
	for pad: Vector3 in Yard.SPAWNS:
		if point.distance_to(pad) < 4:
			return false
	for shot: Dictionary in shots.values():
		if shot.kind == Weapon.MINE and shot.mesh.position.distance_to(point) < 1.3:
			return false
	for kart: Kart in players.get_children():
		if kart.hp > 0 and point.distance_to(kart.position) < 1.7:
			return false
	for axis in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var start := point + Vector3.UP*0.3
		if _ray(start,start+axis*0.6,1):
			return false
	return true


@rpc("authority","call_local","reliable")
func _spawn(number: int, token: int, id: int, origin: Vector3, velocity: Vector3, kind: int) -> void:
	if number != round_id or shots.has(token):
		return
	var mesh := Node3D.new()
	add_child(mesh)
	mesh.position = origin
	GameAudio.cue(["rocket","bolt","mine","cannon"][kind],-6,origin)
	match kind:
		Weapon.MINE:
			var mine_vis := Mine.instantiate() as Node3D
			mesh.add_child(mine_vis)
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.76
			torus.outer_radius = 0.9
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color("ffcf38")
			torus.material = mat
			ring.mesh = torus
			ring.position.y = 0.12
			mesh.add_child(ring)
			# Exact 2.6 m trigger radius indicator on the floor for readable danger zone.
			var zone := MeshInstance3D.new()
			var outer := TorusMesh.new()
			outer.inner_radius = 2.52
			outer.outer_radius = 2.62
			var zmat := StandardMaterial3D.new()
			zmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			zmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			zmat.albedo_color = Color(1.0, 0.25, 0.35, 0.38)
			outer.material = zmat
			zone.mesh = outer
			zone.position.y = 0.04
			zone.visible = false
			mesh.add_child(zone)
		Weapon.CANNON:
			var cannon_vis := Cannon.instantiate() as Node3D
			mesh.add_child(cannon_vis)
		Weapon.BLASTER:
			var bolt_vis := Bolt.instantiate() as Node3D
			mesh.add_child(bolt_vis)
			var streak := MeshInstance3D.new()
			var core := BoxMesh.new()
			core.size = Vector3(0.055,0.055,1.25)
			var cyan := StandardMaterial3D.new()
			cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cyan.albedo_color = Color("59faff")
			core.material = cyan
			streak.mesh = core
			streak.position.z = 0.62
			mesh.add_child(streak)
			mesh.look_at(origin + velocity)
		_:
			var rocket_vis := Rocket.instantiate() as Node3D
			mesh.add_child(rocket_vis)
			mesh.look_at(origin + velocity)
			var trail := CPUParticles3D.new()
			trail.amount = 15 if Preferences.low else 30
			trail.lifetime = 0.09 if Preferences.reduced else 0.19
			trail.gravity = Vector3.ZERO
			trail.position.z = 0.48
			var spark := Finish.puff(0.75,true)
			trail.color_ramp = Gradient.new()
			trail.color_ramp.colors = PackedColorArray([Color("fff38a"),Color("ff672000")])
			trail.mesh = spark
			mesh.add_child(trail)
	shots[token] = {"owner":id,"mesh":mesh,"velocity":velocity,"age":0,"kind":kind,"bounces":0}
	if kind != Weapon.MINE:
		_muzzle_flash(origin, kind)
		if id == multiplayer.get_unique_id():
			var shooter := _kart(id)
			if shooter:
				shooter.add_shake(0.16 if kind in [Weapon.ROCKET, Weapon.CANNON] else 0.06)


func _muzzle_flash(point: Vector3, kind: int) -> void:
	if effects.size() > (2 if Preferences.low else 6):
		return
	var flash := MeshInstance3D.new()
	var sphere := Finish.puff(1.3 if kind == Weapon.BLASTER else 2.0,true)
	var mat := sphere.material as StandardMaterial3D
	mat.albedo_color = Color("66fffc") if kind == Weapon.BLASTER else Color("ffe88a")
	sphere.material = mat
	flash.mesh = sphere
	flash.position = point
	add_child(flash)
	effects.append(flash)
	var tween := flash.create_tween().set_parallel()
	tween.tween_property(flash, "scale", Vector3.ONE * 1.9, 0.11)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.11)
	tween.chain().tween_callback(effects.erase.bind(flash))
	tween.chain().tween_callback(flash.queue_free)


func _bounce_sparks(point: Vector3, plasma: bool = false) -> void:
	if effects.size() > (2 if Preferences.low else 6):
		return
	var cluster := Node3D.new()
	cluster.position = point
	add_child(cluster)
	effects.append(cluster)
	var tween := cluster.create_tween().set_parallel()
	var count := 4 if Preferences.low or Preferences.reduced else 7
	for i in count:
		var spark := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 0.12, 0.28)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("fff2a6") if i % 2 == 0 else Color("ffae35")
		if plasma:
			mat.albedo_color = Color("65faff") if i % 2 else Color("dbffff")
		box.material = mat
		spark.mesh = box
		var ang := i * TAU / count
		var dir := Vector3(cos(ang), 0.35 + 0.15 * (i % 3), sin(ang)).normalized()
		cluster.add_child(spark)
		spark.look_at_from_position(point,point+dir)
		tween.tween_property(spark, "position", dir * (1.1 if Preferences.reduced else 1.9), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "scale", Vector3.ZERO, 0.22)
	tween.chain().tween_callback(effects.erase.bind(cluster))
	tween.chain().tween_callback(cluster.queue_free)


func _make_tone() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(4410)
	for i in 2205:
		data.encode_s16(i*2, int(16000*sin(TAU*880*i/22050.0)*sin(PI*i/2205.0)))
	wave.data = data
	return wave


func _beep(mesh: Node3D) -> void:
	if AudioServer.get_driver_name() == "Dummy":
		return
	var sound := AudioStreamPlayer3D.new()
	sound.stream = warning_tone
	sound.bus = "Effects"
	sound.unit_size = 6
	sound.max_distance = 24
	add_child(sound)
	sound.add_to_group("SpatialCues")
	sound.position = mesh.position
	sound.finished.connect(sound.queue_free)
	sound.play()


func _mine_tick(token: int, shot: Dictionary, hits: Dictionary) -> void:
	if shot.age == 30:
		_beep(shot.mesh)
	if shot.age < 48:
		return
	# In _spawn(MINE), child 0 = mine_vis, child 1 = inner beacon ring, child 2 = 2.6 m outer radius ring.
	var ring: MeshInstance3D = shot.mesh.get_child(1)
	if shot.age == 48:
		ring.mesh.material.albedo_color = Color("ff2244")
		if shot.mesh.get_child_count() > 2:
			shot.mesh.get_child(2).visible = true
	ring.visible = true if Preferences.reduced else (shot.age % 18 < 12)
	if shot.age % 60 == 48:
		_beep(shot.mesh)
	if not multiplayer.is_server():
		return
	var point: Vector3 = shot.mesh.position + Vector3.UP*0.6
	if shot.age >= 900:
		_end.rpc(round_id,token,point,false)
		return
	for kart: Kart in players.get_children():
		if kart.hp > 0 and point.distance_to(kart.position+Vector3.UP) <= 2.6 and not _ray(point,kart.position+Vector3.UP,1):
			_blast(point,shot.owner,hits,100,2.6)
			_end.rpc(round_id,token,point,true)
			return


@rpc("authority","call_local","reliable")
func _bounce(number: int, token: int, point: Vector3, velocity: Vector3) -> void:
	if number == round_id and shots.has(token):
		GameAudio.cue("bounce",-9,point)
		_bounce_sparks(point)
		shots[token].mesh.position = point
		shots[token].velocity = velocity
		shots[token].bounces += 1


# Return the center of the projectile at the first collision.
func _trace(point: Vector3, next: Vector3, cannon: bool, exclude: Array[RID]) -> Dictionary:
	var hit := _ray(point,next,3,exclude)
	if cannon:
		var radius := Vector3.UP*0.45
		var lower := _ray(point-radius,next-radius,3,exclude)
		if lower:
			lower.position += radius
			if not hit or point.distance_squared_to(lower.position) < point.distance_squared_to(hit.position):
				return lower
	return hit


func _update_aim() -> void:
	var kart := _kart(multiplayer.get_unique_id())
	instruments.path.clear()
	instruments.aiming = false
	if not kart or kart.hp <= 0 or not kart.ammo or _is_confirming() or kart.weapon not in [Weapon.CANNON,Weapon.ROCKET,Weapon.BLASTER]:
		drag_token = 0
		return
	if drag_token != kart.ammo:
		drag_token = 0
	instruments.aiming = drag_token != 0
	instruments.pull = pull
	instruments.anchor = anchor
	instruments.pointer = pointer
	var velocity := _shot_velocity(kart,pull if drag_token else Vector2.ZERO)
	var p := kart.position+Vector3.UP
	var exclude: Array[RID] = [kart.get_rid()]
	var cannon := kart.weapon == Weapon.CANNON
	instruments.target_hit = false
	# Straight shots need one ray. Sample the ball at the simulation's 60 Hz step.
	for i in (150 if cannon else 1):
		if cannon:
			velocity.y -= CANNON_GRAVITY_STEP
		var next := p + velocity*(1.0/60 if cannon else (1.0 if kart.weapon == Weapon.BLASTER else 2.5))
		var hit := _trace(p,next,cannon,exclude)
		if hit:
			instruments.target_hit = hit.collider is Kart
			p = hit.position + hit.normal*0.025
			break
		p = next
		if cannon and i%4 == 0:
			instruments.path.append(p)
	instruments.path.append(p)


func _advance() -> void:
	var hits := {}
	if multiplayer.is_server():
		_rams(hits)
	for token: int in shots.keys():
		var shot: Dictionary = shots[token]
		shot.age += 1
		if shot.kind == Weapon.MINE:
			_mine_tick(token,shot,hits)
			continue
		var cannon: bool = shot.kind == Weapon.CANNON
		if cannon:
			shot.velocity.y -= CANNON_GRAVITY_STEP
			# Spin cannonball smoothly along travel for lively ricochet motion.
			if not Preferences.reduced:
				shot.mesh.rotate_x(0.18)
				shot.mesh.rotate_z(0.09)
		var point: Vector3 = shot.mesh.position
		var next: Vector3 = point + shot.velocity/60.0
		if multiplayer.is_server():
			var exclude: Array[RID] = []
			var shooter := _kart(shot.owner)
			if shooter and not shot.bounces:
				exclude.append(shooter.get_rid())
			var hit := _trace(point,next,cannon,exclude)
			var limit := 300 if cannon else (60 if shot.kind == Weapon.BLASTER else 150)
			if hit or shot.age >= limit:
				var impact: Vector3 = hit.position + hit.normal*0.025 if hit else next
				if shot.kind == Weapon.ROCKET:
					_blast(impact,shot.owner,hits)
				elif hit and hit.collider is Kart:
					_damage(hit.collider,shot.owner,55 if cannon else 20,hits)
				elif cannon and hit and shot.bounces < 3 and shot.age < limit:
					_bounce.rpc(round_id,token,impact,shot.velocity.bounce(hit.normal)*0.86)
					continue
				_end.rpc(round_id,token,impact,shot.kind == Weapon.ROCKET,not hit.is_empty())
				continue
		shot.mesh.position = next
	for id: int in hits:
		var kart := _kart(id)
		if not kart:
			continue
		var total := 0
		var killer := -1
		var highest := 0
		for attacker: int in hits[id]:
			var amount: int = hits[id][attacker]
			total += amount
			if amount > highest:
				highest = amount
				killer = attacker
		kart.hp = maxi(0,kart.hp-total)
		dirty = true
		var killed := kart.hp == 0
		if killer != -1 and killer != id:
			_send_hit_confirm(killer, killed)
		if killer != -1 and killer != id:
			var attacker_kart := _kart(killer)
			var source_pos := attacker_kart.position if attacker_kart else kart.position
			_send_damage_cue(id, source_pos)
		if killed:
			_kill(kart,killer)


func _send_hit_confirm(attacker_id: int, killed: bool) -> void:
	if attacker_id == multiplayer.get_unique_id():
		_apply_hit_confirm(round_id, killed)
	elif multiplayer.get_peers().has(attacker_id):
		_hit_confirm.rpc_id(attacker_id, round_id, killed)


@rpc("authority", "call_remote", "unreliable")
func _hit_confirm(number: int, killed: bool) -> void:
	if number == round_id:
		_apply_hit_confirm(number, killed)


func _apply_hit_confirm(number: int, killed: bool) -> void:
	if number != round_id:
		return
	hit_marker = 0.28 if killed else 0.16
	hit_is_ko = killed
	GameAudio.cue("hit_tick", -7.0 if killed else -12.0)


func _send_damage_cue(victim_id: int, source_pos: Vector3) -> void:
	if victim_id == multiplayer.get_unique_id():
		_apply_damage_cue(round_id, source_pos)
	elif multiplayer.get_peers().has(victim_id):
		_damage_cue.rpc_id(victim_id, round_id, source_pos)


@rpc("authority", "call_remote", "unreliable")
func _damage_cue(number: int, source_pos: Vector3) -> void:
	if number == round_id:
		_apply_damage_cue(number, source_pos)


func _apply_damage_cue(number: int, source_pos: Vector3) -> void:
	if number != round_id:
		return
	var local_kart := _kart(multiplayer.get_unique_id())
	if local_kart:
		var local_dir := local_kart.basis.inverse() * (source_pos - local_kart.position)
		damage_angle = atan2(local_dir.x, -local_dir.z)
		local_kart.add_shake(0.55)
	damage_flash = 0.38


func _rams(hits: Dictionary) -> void:
	var current := {}
	for driver: Kart in players.get_children():
		if not _turbo(driver) or driver.is_queued_for_deletion():
			continue
		for target: Kart in players.get_children():
			if driver == target or target.hp <= 0 or driver.position.distance_to(target.position) > 2.12:
				continue
			var pair := Vector2i(driver.driver_id,target.driver_id)
			current[pair] = true
			if not contacts.has(pair) and GameState.ticks <= ram_until.get(pair,10800):
				_damage(target,driver.driver_id,50,hits)
				ram_until[pair] = GameState.ticks-60
	contacts = current


func _damage(target: Kart, attacker: int, amount: int, hits: Dictionary) -> bool:
	if target.hp <= 0 or target.is_queued_for_deletion() or (target.shield_until >= 0 and GameState.ticks > target.shield_until):
		return false
	if not hits.has(target.driver_id):
		hits[target.driver_id] = {}
	var damage: Dictionary = hits[target.driver_id]
	damage[attacker] = damage.get(attacker,0)+amount
	return true


func _blast(point: Vector3, attacker: int, hits: Dictionary, amount: int = 60, radius: float = 4) -> void:
	for target: Kart in players.get_children():
		var center := target.position + Vector3.UP
		if center.distance_to(point) <= radius and not _ray(point,center,1) and _damage(target,attacker,amount,hits):
			target.velocity += (center-point).normalized()*12


@rpc("authority", "call_local", "reliable")
func _end(number: int, token: int, point: Vector3, explode: bool, impact: bool = false) -> void:
	if number != round_id or not shots.has(token):
		return
	var kind: int = shots[token].kind
	shots[token].mesh.queue_free()
	shots.erase(token)
	if explode:
		GameAudio.cue("boom",-2,point)
		_burst(point,kind == Weapon.MINE)
	elif impact:
		_bounce_sparks(point,kind == Weapon.BLASTER)


func _burst(point: Vector3, mine: bool = false) -> void:
	var burst := Node3D.new()
	add_child(burst)
	burst.position = point
	effects.append(burst)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.94
	torus.outer_radius = 1.0
	ring.mesh = torus
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ff5942") if mine else Color("ffdf76")
	ring.material_override = glow
	burst.add_child(ring)
	var tween := burst.create_tween().set_parallel()
	var radius := 2.6 if mine else 4.0
	tween.tween_property(ring,"scale",Vector3(radius,0.1,radius),0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var max_bursts := 2 if Preferences.low else 4
	burst.add_to_group("ImpactBursts")
	var full_burst := get_tree().get_node_count_in_group("ImpactBursts") <= max_bursts
	if full_burst and not Preferences.reduced:
		var embers := CPUParticles3D.new()
		embers.amount = 12 if Preferences.low else 36
		embers.lifetime = 0.4
		embers.one_shot = true
		embers.explosiveness = 1
		embers.direction = Vector3.UP
		embers.spread = 95
		embers.initial_velocity_min = 5
		embers.initial_velocity_max = 14
		embers.gravity = Vector3.DOWN*18
		embers.mesh = Finish.puff(0.27,true)
		embers.color_ramp = Gradient.new()
		embers.color_ramp.colors = PackedColorArray([Color("fff9bc"),Color("ff7d16"),Color("ed340000")])
		burst.add_child(embers)
		if not Preferences.low:
			var light := OmniLight3D.new()
			light.light_color = Color("ff8c34")
			light.omni_range = 8
			light.light_energy = 7
			burst.add_child(light)
			tween.tween_property(light,"light_energy",0.0,0.36)
	var count := (4 if Preferences.low or Preferences.reduced else 13) if full_burst else 1
	for i in count:
		var puff := MeshInstance3D.new()
		var shape := Finish.puff(2.35,i%3 != 0)
		puff.mesh = shape
		var mat := shape.material as StandardMaterial3D
		mat.albedo_color = Color("ffb33b") if i%2 else Color("fff2ad")
		burst.add_child(puff)
		var offset := Vector3(cos(i*2.4),0.12 if mine else 0.25+0.25*(i%4),sin(i*2.4))
		var reach := 0.8 if Preferences.reduced else 1.4+i%3*0.55
		tween.tween_property(puff,"position",offset*reach,0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(puff,"scale",Vector3.ONE*1.8,0.1)
		tween.tween_property(puff,"scale",Vector3.ZERO,0.29).set_delay(0.1)
		tween.tween_property(mat,"albedo_color",Color("ff400000") if i%3 else Color("34273900"),0.29).set_delay(0.10)
	tween.chain().tween_callback(effects.erase.bind(burst))
	tween.chain().tween_callback(burst.queue_free)


func _kill(kart: Kart, attacker: int) -> void:
	var id := kart.driver_id
	GameState.roster[id].deaths += 1
	var text: String = GameState.roster[id].name + " crashed"
	if attacker != id:
		GameState.roster[attacker].kos += 1
		text = "%s  KO  %s" % [GameState.roster[attacker].name,GameState.roster[id].name]
	kart.hp = 0
	kart.ammo = 0
	kart.charges = 0
	kart.turbo_until = -1
	kart.charge = 0
	kart.boost = 0
	kart.model.hide()
	kart.collision_layer = 0
	kart.revive_at = GameState.ticks - 180
	_notice.rpc(round_id,text)
	if id == multiplayer.get_unique_id():
		last_ko_text = text
	elif multiplayer.get_peers().has(id):
		_ko_banner.rpc_id(id, round_id, text)
	dirty = true


@rpc("authority", "call_remote", "reliable")
func _ko_banner(number: int, text: String) -> void:
	if number == round_id:
		last_ko_text = text


@rpc("authority","call_local","reliable")
func _notice(number: int, text: String) -> void:
	if number == round_id:
		feed.append({"text":text, "expires":GameState.ticks-240})
		if feed.size() > 3:
			feed.pop_front()


func _revive(kart: Kart, reserved: Array[int] = []) -> int:
	var best_idx := -1
	var best_hidden := false
	var best_dist := -1.0
	for i in Yard.SPAWNS.size():
		if reserved.has(i):
			continue
		var point: Vector3 = Yard.SPAWNS[i]
		var safe := true
		for shot: Dictionary in shots.values():
			if shot.kind == Weapon.MINE and shot.mesh.position.distance_to(point) < 4.0:
				safe = false
				break
		if not safe:
			continue
		var distance := INF
		var hidden := true
		for other: Kart in players.get_children():
			if other == kart or other.hp <= 0:
				continue
			var d := point.distance_to(other.position)
			if d < 4.0:
				safe = false
				break
			distance = minf(distance, d)
			if hidden and _ray(point + Vector3.UP, other.position + Vector3.UP, 1).is_empty():
				hidden = false
		if not safe:
			continue
		# Prefer out-of-sight pads first, then maximize nearest-enemy distance, then lowest pad ID.
		var better := best_idx < 0
		if not better:
			if hidden != best_hidden:
				better = hidden
			elif distance > best_dist:
				better = true
		if better:
			best_idx = i
			best_hidden = hidden
			best_dist = distance
	if best_idx < 0:
		return -1
	var spawn: Vector3 = Yard.SPAWNS[best_idx]
	kart.respawn(spawn + Vector3.UP * 0.02, Yard.spawn_yaw(best_idx))
	kart.hp = 100
	kart.revive_at = -1
	kart.shield_until = maxi(0, GameState.ticks - 120)
	kart.model.show()
	kart.collision_layer = 2
	dirty = true
	return best_idx


func _process(delta: float) -> void:
	if not visible:
		return
	for i in crates.size():
		var crate := crates[i]
		if not Preferences.reduced:
			crate.rotate_y(delta*PI/2)
		crate.position.y = centers[i].y + (0.0 if Preferences.reduced else 0.15*sin(GameState.ticks*0.05))
	var kart := _kart(multiplayer.get_unique_id())
	if not kart:
		return
	var weapon := "%s ×%d" % [NAMES[kart.weapon],kart.charges] if kart.ammo else "FIND A CRATE"
	var slipping := kart.is_on_floor() and (kart.charge > 0 or (kart.braking and kart.speed > 8))
	GameAudio.drive(kart.speed,kart.boost > 0 or _turbo(kart),kart.ammo,kart.hp,slipping,delta)
	if _turbo(kart):
		weapon = "RAM   %.1f s" % ((GameState.ticks-kart.turbo_until)/60.0)
	hit_marker = maxf(0.0, hit_marker - delta)
	damage_flash = maxf(0.0, damage_flash - delta)
	instruments.kart = kart
	instruments.weapon = weapon
	instruments.ko_text = last_ko_text if kart.hp <= 0 else ""
	instruments.hit_marker = hit_marker
	instruments.hit_is_ko = hit_is_ko
	instruments.damage_flash = damage_flash
	instruments.damage_angle = damage_angle
	instruments.expanded = Input.is_key_pressed(KEY_TAB) and not _is_confirming()
	# Populate compact corner minimap data (read-only world positions).
	var rk: Array = []
	for other: Kart in players.get_children():
		if other.hp > 0:
			rk.append({"pos": other.position, "yaw": other.rotation.y, "color": other.paint, "local": other == kart})
	var rc: Array = []
	for i in crates.size():
		if crates[i].visible:
			rc.append(centers[i])
	var rm: Array = []
	for shot: Dictionary in shots.values():
		if shot.kind == Weapon.MINE and shot.age >= 48:
			rm.append(shot.mesh.position)
	instruments.radar_karts = rk
	instruments.radar_crates = rc
	instruments.radar_mines = rm
	instruments.queue_redraw()
	while feed and GameState.ticks <= feed[0].expires:
		feed.pop_front()
	notices.text = "\n".join(feed.map(func(line: Dictionary) -> String: return line.text))
	instruments.standings = GameState.roster.values().filter(func(row: Dictionary) -> bool: return not row.left)
	instruments.standings.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.kos > b.kos if a.kos != b.kos else a.deaths < b.deaths)
