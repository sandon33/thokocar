extends CharacterBody3D

const Finish := preload("res://scenes/finish.gd")
const Yard := preload("res://scenes/switchyard.gd")
const TOP_SPEED := 15.5
const BOOST_SPEED := 22.0
const STEP := 1.0 / 60
var driver_id: int
var hp := 100
var ammo := 0
var weapon := 0
var charges := 0
var next_fire := 0
var turbo_until := -1
var revive_at := -1
var shield_until := -1
var shield := MeshInstance3D.new()
var paint: Color
var local: bool
var speed := 0.0
var charge := 0
var boost := 0
var on_pad := false
var steer := 0.0
var wheels: Array[Node3D] = []
var sequence := 0
var life := 0
var predicted: Dictionary[int, Vector3] = {}
signal prediction_error(meters: float)
var ack := 0
var queue: Dictionary[int, Vector3] = {}
var history: Dictionary[int, Vector3] = {}
var last_command := Vector3.ZERO
var missed := 0
var newest := -1
var samples: Array[Dictionary] = []
var playhead := 0.0
var correction := Vector3.ZERO
var correction_m := 0.0
var snap_count := 0
var shake := 0.0
var bumper_cooldown := 0.0
var drift_ready_played := false
var round_number: int
var pending_state := PackedVector3Array()
var pending_ack := 0
var diagnostics: Label
var smoke: Array[CPUParticles3D] = []
var jets: Array[CPUParticles3D] = []
var jet_light: StandardMaterial3D
var brake_mat := StandardMaterial3D.new()
var braking := false

@onready var model: Node3D = $Model
@onready var chase: SpringArm3D = $Chase
@onready var camera: Camera3D = $Chase/Camera3D


func _ready() -> void:
	jet_light = Finish.trim(model)
	round_number = GameState.round_id
	for side in [-1,1]:
		smoke.append(_plume(Vector3(side*0.82,0.17,1.0),false))
		jets.append(_plume(Vector3(side*0.36,0.55,1.35),true))
	# Rear brake lights brighten when braking or reversing.
	brake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brake_mat.albedo_color = Color("551318")
	for side in [-1, 1]:
		var tail := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.32, 0.11, 0.06)
		bar.material = brake_mat
		tail.mesh = bar
		tail.position = Vector3(side * 0.62, 0.56, 1.06)
		model.add_child(tail)
	var bubble := SphereMesh.new()
	bubble.radius = 1.65
	bubble.height = 3.3
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://scenes/shield.gdshader")
	bubble.material = glass
	shield.mesh = bubble
	shield.position.y = 0.9
	shield.visible = false
	add_child(shield)
	local = driver_id == multiplayer.get_unique_id()
	camera.current = local
	if local:
		var hud := CanvasLayer.new()
		add_child(hud)
		hud.layer = 0
		diagnostics = Label.new()
		hud.add_child(diagnostics)
		diagnostics.position = Vector2(24,24)
		diagnostics.visible = false
	if not local:
		chase.set_physics_process(false)
	chase.top_level = true
	chase.global_position = position + Vector3.UP * 1.5
	chase.rotation = Vector3(-0.23, rotation.y, 0)
	GameState.input_received.connect(_enqueue)
	GameState.snapshot_received.connect(_snapshot)
	var material := StandardMaterial3D.new()
	material.albedo_color = Finish.lacquer(paint)
	material.roughness = 0.23
	material.clearcoat_enabled = true
	material.clearcoat = 0.68
	material.clearcoat_roughness = 0.17
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.name in ["FrontL", "FrontR", "RearL", "RearR"]:
			wheels.append(part)
		var surface := part.get_active_material(0)
		if surface and surface.resource_name == "Paint":
			part.material_override = material


func _plume(point: Vector3, jet: bool) -> CPUParticles3D:
	var plume := CPUParticles3D.new()
	plume.emitting = false
	plume.amount = 20 if jet else 12
	plume.lifetime = 0.17 if jet else 0.68
	plume.direction = Vector3.BACK
	plume.spread = 8 if jet else 25
	plume.gravity = Vector3.ZERO if jet else Vector3.UP*2.5
	plume.initial_velocity_min = 5.0 if jet else 0.4
	plume.initial_velocity_max = 8.0 if jet else 1.2
	plume.mesh = Finish.puff(0.48 if jet else 1.18,jet)
	plume.scale_amount_curve = Curve.new()
	plume.scale_amount_curve.add_point(Vector2(0,1 if jet else 0.34))
	plume.scale_amount_curve.add_point(Vector2(1,0.06 if jet else 1.45))
	plume.color_ramp = Gradient.new()
	plume.color_ramp.colors = PackedColorArray([Color("9cffff") if jet else Color("dbe4ec88"),Color("32dcff00") if jet else Color("e5eaf200")])
	plume.position = point
	plume.local_coords = jet
	model.add_child(plume)
	return plume


func _unhandled_key_input(event: InputEvent) -> void:
	if local and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		diagnostics.visible = not diagnostics.visible


func _is_confirming() -> bool:
	var parent := get_parent()
	var root := parent.get_parent() if parent else null
	return root != null and bool(root.get("confirming"))


func add_shake(amount: float) -> void:
	if local and not Preferences.reduced:
		shake = minf(1.0, shake + amount)


func _input_sample() -> Vector3:
	if _is_confirming():
		return Vector3.ZERO
	var left := Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A)
	var right := Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D)
	var gas := Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W)
	var brake := Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S)
	var drift := Input.is_key_pressed(KEY_SHIFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	return Vector3(int(right)-int(left), int(gas)-int(brake), int(drift))


func _physics_process(delta: float) -> void:
	if GameState.phase != GameState.Phase.ACTIVE or GameState.round_id != round_number:
		return
	shield.visible = hp > 0 and shield_until < GameState.ticks and shield_until >= 0
	if shield.visible:
		var is_turbo: bool = turbo_until >= 0 and GameState.ticks > turbo_until
		(shield.mesh.material as ShaderMaterial).set_shader_parameter("tint",Color("35e5ff") if is_turbo else Color("ffc951"))
	if hp <= 0:
		return
	bumper_cooldown = maxf(0.0,bumper_cooldown-delta)
	if multiplayer.is_server():
		_step(_input_sample() if local else _next_command())
		var tick := Engine.get_physics_frames()
		if tick % 3 == 0:
			GameState.snapshot.rpc(round_number, driver_id, life, tick, ack, _state())
	elif local:
		_reconcile()
		sequence += 1
		var command := _input_sample()
		history[sequence] = command
		history.erase(sequence - 120)
		if sequence % 2 == 0:
			var batch := PackedVector3Array()
			for i in range(sequence - 3, sequence + 1):
				batch.append(history.get(i, Vector3.ZERO))
			GameState.drive.rpc_id(1, round_number, life, sequence, batch)
		_step(command)
		predicted[sequence] = position
		predicted.erase(sequence - 120)
	else:
		_interpolate()
	_visuals(delta)


func _enqueue(id: int, generation: int, number: int, batch: PackedVector3Array) -> void:
	if hp <= 0 or id != driver_id or generation != life or number <= ack or number > 12000:
		return
	if number > ack + 12:
		queue.clear()
		ack = number - 4
	for i in 4:
		var key := number - 3 + i
		if key > ack and not queue.has(key):
			queue[key] = batch[i]


func _next_command() -> Vector3:
	if queue.has(ack + 1):
		ack += 1
		last_command = queue[ack]
		queue.erase(ack)
		missed = 0
	else:
		missed += 1
		if missed > 2 and not queue.is_empty():
			ack = int(queue.keys().min()) - 1
		if missed > 9:
			last_command = Vector3.ZERO
	return last_command


func _step(command: Vector3, replay: bool = false) -> void:
	steer = command.x
	braking = command.y < 0.0
	boost = maxi(0, boost - 1)
	var grounded := is_on_floor()
	var drifting := grounded and command.z > 0 and speed > 8 and absf(steer) >= 0.5
	if drifting:
		charge = mini(45, charge + 1)
		if local and charge == 45 and not drift_ready_played:
			drift_ready_played = true
			GameAudio.cue("drift_ready", -11.0)
	else:
		if charge == 45 and grounded and command.z == 0:
			boost = maxi(boost, 39)
		charge = 0
		drift_ready_played = false
	var touching := false
	for center: Vector3 in Yard.PADS:
		var offset := (position - center).abs()
		if offset.y < 0.55 and offset.x <= 2.0 and offset.z <= 3.0:
			touching = true
			var arrow := Yard.pad_direction(center)
			if not on_pad and velocity.dot(arrow) > 1.0 and (-basis.z).dot(arrow) > 0.5 and command.y >= 0:
				boost = 72
	on_pad = touching
	var target := command.y * (TOP_SPEED if command.y > 0 else 8.0)
	var rate := 7.0 if command.y == 0 else (28.0 if command.y * speed < 0 else 13.0)
	if (boost > 0 or GameState.ticks > turbo_until and turbo_until >= 0) and command.y >= 0:
		target = BOOST_SPEED
		rate = 48
	speed = move_toward(speed, target, rate*STEP)
	var yaw := lerpf(155,125,clampf((absf(speed)-6)/(TOP_SPEED-6),0,1)) * minf(absf(speed)/5,1)
	# Allow steering away from a blocked bumper while accelerating.
	if absf(speed) < 1.0 and command.y != 0:
		yaw = maxf(yaw, 65.0)
	rotation.y -= deg_to_rad(yaw)*steer*signf(speed)*STEP*(1.35 if drifting else 1.0)*(1.0 if grounded else 0.24)
	var flat := Vector3(velocity.x,0,velocity.z)
	flat = flat.lerp(-basis.z * speed, 0.12 if drifting else 0.55)
	# Jolt can query the previous tick's pose for a moving peer. Limit
	# closing travel against the latest pose before the body sweep.
	var neighbors := get_parent().get_children()
	var contacts := 0
	var impact_speed := 0.0
	for other: CharacterBody3D in neighbors:
		if other == self or other.collision_layer == 0 or other.is_queued_for_deletion():
			continue
		var gap := position - other.position
		if gap.length_squared() > 9.0 or absf(gap.y) > 1.5:
			continue
		contacts += 1
		gap.y = 0
		var normal := gap.normalized()
		var closing := -flat.dot(normal)
		var limit := maxf(0.0, gap.length() - 2.01) / STEP
		if closing > limit:
			impact_speed = maxf(impact_speed,closing)
			flat += normal * (closing - limit)
			speed = flat.dot(-basis.z)
			charge = 0
	# Sliding along a second bumper may reintroduce motion into the first.
	# Scale the final travel without redirecting it into another kart.
	if contacts > 1:
		var travel := 1.0
		for other: CharacterBody3D in neighbors:
			if other == self or other.collision_layer == 0 or other.is_queued_for_deletion():
				continue
			var gap := position - other.position
			if absf(gap.y) > 1.5:
				continue
			gap.y = 0
			var approach := -flat.dot(gap.normalized()) * STEP
			if approach > 0:
				travel = minf(travel,maxf(0,gap.length()-2.01)/approach)
		flat *= travel
		speed *= travel
	velocity = flat + Vector3.UP * (minf(0,velocity.y) - 18*STEP if grounded else velocity.y - 18*STEP)
	var approach_velocity := velocity
	move_and_slide()
	if is_on_wall():
		impact_speed = maxf(impact_speed,-approach_velocity.dot(get_wall_normal()))
	if local and not replay and impact_speed > 6.0 and bumper_cooldown <= 0:
		# One short local cue, never repeated by snapshot reconciliation.
		bumper_cooldown = 0.4
		var strength := clampf(impact_speed/BOOST_SPEED,0,1)
		GameAudio.cue("bumper",lerpf(-19,-9,strength))
		add_shake(0.32*strength)
	if is_on_wall():
		speed = velocity.dot(-basis.z)
		charge = 0


func respawn(point: Vector3, yaw: float = INF) -> void:
	if multiplayer.is_server():
		var facing := Yard.facing_yaw(point) if is_inf(yaw) else yaw
		_reset_life(life + 1, point, facing)


func _reset_life(generation: int, point: Vector3, yaw: float) -> void:
	life = generation
	position = point
	rotation.y = yaw
	velocity = Vector3.ZERO
	speed = 0
	charge = 0
	boost = 0
	steer = 0
	on_pad = false
	queue.clear()
	history.clear()
	predicted.clear()
	samples.clear()
	pending_state.clear()
	sequence = 0
	ack = 0
	missed = 0
	last_command = Vector3.ZERO
	correction = Vector3.ZERO
	correction_m = 0
	shake = 0.0
	bumper_cooldown = 0.0
	drift_ready_played = false
	model.transform = Transform3D.IDENTITY
	chase.rotation.y = yaw
	chase.global_position = point + Vector3.UP * 1.5


# Keep the pose, velocity and motor timers together for replay.
func _state() -> PackedVector3Array:
	return PackedVector3Array([position, velocity, Vector3(rotation.y,speed,steer), Vector3(charge,boost,int(on_pad))])


func _snapshot(id: int, generation: int, tick: int, confirmed: int, state: PackedVector3Array) -> void:
	if id != driver_id or generation < life or tick <= newest or round_number != GameState.round_id:
		return
	if generation > life:
		_reset_life(generation, state[0], state[2].x)
		playhead = tick - 6
	newest = tick
	if local:
		pending_state = state
		pending_ack = confirmed
	else:
		samples.append({"tick": tick, "state": state})
		if samples.size() > 12:
			samples.pop_front()
		if playhead < tick - 15:
			playhead = tick - 6


func _reconcile() -> void:
	if pending_state.is_empty():
		return
	var old := position
	if predicted.has(pending_ack):
		prediction_error.emit(predicted[pending_ack].distance_to(pending_state[0]))
	position = pending_state[0]
	velocity = pending_state[1]
	rotation.y = pending_state[2].x
	speed = pending_state[2].y
	charge = int(pending_state[3].x)
	boost = int(pending_state[3].y)
	on_pad = pending_state[3].z > 0
	pending_state.clear()
	for key: int in history.keys():
		if key <= pending_ack:
			history.erase(key)
			predicted.erase(key)
	if sequence - pending_ack <= 120:
		for key: int in history:
			_step(history[key],true)
			predicted[key] = position
	else:
		history.clear()
		correction = Vector3.ZERO
	correction_m = old.distance_to(position)
	if correction_m > 2:
		snap_count += 1
		correction = Vector3.ZERO
	else:
		correction += old - position


func _interpolate() -> void:
	if samples.is_empty():
		return
	playhead = minf(playhead + 1, newest + 6)
	while samples.size() > 1 and samples[1].tick <= playhead:
		samples.pop_front()
	var a: PackedVector3Array = samples[0].state
	var b: PackedVector3Array = samples[-1].state
	var elapsed: float = playhead - samples[0].tick
	if samples.size() > 1:
		b = samples[1].state
		var t := clampf(elapsed / float(samples[1].tick - samples[0].tick),0,1)
		position = a[0].lerp(b[0],t)
		rotation.y = lerp_angle(a[2].x,b[2].x,t)
	else:
		position = a[0] + a[1]*clampf(elapsed,0,6)*STEP
		rotation.y = a[2].x
	speed = a[2].y
	steer = a[2].z
	charge = int(a[3].x)
	boost = int(a[3].y)


# Remote samples are delayed relative to the predicted local body. Clip
# interpolation at its bumper without touching the server or sample history.
func _limit_remote_contact() -> void:
	for peer: CharacterBody3D in get_parent().get_children():
		if peer == self or peer.hp <= 0 or peer.local == local:
			continue
		var driver: CharacterBody3D = self if local else peer
		var remote: CharacterBody3D = peer if local else self
		var gap := remote.position-driver.position
		if gap.length_squared() >= 16.0 or absf(gap.y) >= 2.0:
			continue
		var horizontal := Vector3(gap.x,0,gap.z)
		var normal := horizontal.normalized() if horizontal.length_squared() > 0.0001 else -driver.basis.z
		var clearance := horizontal.length()-sqrt(4.0-gap.y*gap.y)
		if clearance < 0:
			remote.position -= normal*clearance
		var offset: Vector3 = driver.correction
		var excess := offset.dot(normal) - maxf(0,clearance)
		if excess > 0:
			driver.correction = offset - normal*excess
			driver.model.position = driver.basis.inverse()*driver.correction


func _visuals(delta: float) -> void:
	if not multiplayer.is_server() and hp > 0:
		_limit_remote_contact()
	var boosting := boost > 0 or (turbo_until >= 0 and GameState.ticks > turbo_until)
	jet_light.emission_energy_multiplier = 5.0 if boosting else 1.65
	for plume in jets:
		plume.emitting = boosting and not Preferences.reduced
	for plume in smoke:
		plume.emitting = (charge > 0 or (braking and absf(speed)>8.0 and is_on_floor())) and not Preferences.low and not Preferences.reduced
	brake_mat.albedo_color = Color("ff2e3d") if braking else Color("551318")
	correction = correction.lerp(Vector3.ZERO, 1-exp(-delta*14))
	model.position = basis.inverse()*correction
	model.rotation.z = lerp_angle(model.rotation.z, steer*speed*0.004,1-exp(-delta*13.4))
	if is_on_floor():
		model.rotation.x = lerp_angle(model.rotation.x, asin(clampf(get_floor_normal().dot(basis.z),-1,1)),0.25)
	for wheel in wheels:
		wheel.rotation.x -= speed*delta/0.37
		if wheel.name.begins_with("Front"):
			wheel.rotation.y = -steer*0.48
	if local:
		if diagnostics.visible:
			diagnostics.text = "%d FPS   /   correction %.2f m   /   snaps %d   /   pending %d" % [Engine.get_frames_per_second(), correction_m, snap_count, history.size()]
		chase.global_position = model.global_position + Vector3.UP * 1.5
		chase.rotation.y = lerp_angle(chase.rotation.y,rotation.y,1-exp(-delta*12))
		shake = maxf(0.0, shake - delta * 2.8)
		if shake > 0.0 and not Preferences.reduced:
			var jitter := shake * shake * 0.22
			camera.h_offset = sin(Time.get_ticks_msec() * 0.07) * jitter
			camera.v_offset = cos(Time.get_ticks_msec() * 0.09) * jitter
		else:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
		camera.fov = lerpf(camera.fov,76 if boosting and not Preferences.reduced else 68,1-exp(-delta*7.67))
