extends CharacterBody3D


func _ready() -> void:
	var local := is_multiplayer_authority()
	$Camera3D.current = local
	set_physics_process(local)


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity.x = direction.x * 5.0
	velocity.z = direction.y * 5.0
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
