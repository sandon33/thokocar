extends CharacterBody3D

var driver_id: int
var direction := Vector2.ZERO
var last_input := 0


func _ready() -> void:
	$Camera3D.current = driver_id == multiplayer.get_unique_id()


func _physics_process(delta: float) -> void:
	if GameState.phase != GameState.Phase.ACTIVE:
		return
	if driver_id == multiplayer.get_unique_id():
		var input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if multiplayer.is_server():
			direction = input
		elif Engine.get_physics_frames() % 2 == 0:
			GameState.drive.rpc_id(1, GameState.round_id, input)
	if not multiplayer.is_server():
		return
	if driver_id != 1 and Time.get_ticks_msec() - last_input > 150:
		direction = Vector2.ZERO
	velocity.x = direction.x * 5.0
	velocity.z = direction.y * 5.0
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	position.x = clampf(position.x, -29.0, 29.0)
	position.z = clampf(position.z, -29.0, 29.0)
