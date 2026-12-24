extends Node

const Combat := preload("res://scenes/combat.gd")
const Kart := preload("res://scenes/player.gd")


func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var combat := main.get_node("Combat") as Combat
	combat.set_physics_process(false)
	GameState.set_physics_process(false)
	GameState.phase = GameState.Phase.ACTIVE
	GameState.round_id = 1
	GameState.ticks = 9000
	GameState.roster = {1:{"slot":0,"paint":0,"name":"Nova","left":false,"kos":0,"deaths":0}}
	GameState.changed.emit()
	var kart := main._make_player(Vector3i(1,0,0)) as Kart
	main.players.add_child(kart)
	kart.set_physics_process(false)
	kart._reset_life(1,Vector3(48,0.01,46),0)
	await get_tree().physics_frame
	var preview := OS.get_cmdline_user_args().has("preview")
	if preview:
		await _capture("side-road")
	kart._reset_life(1,Vector3(-17,0.01,31),0)
	combat._grant(kart,70)
	var size := get_viewport().get_visible_rect().size
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = size*Vector2(.68,.42)
	combat._unhandled_input(click)
	var motion := InputEventMouseMotion.new()
	motion.position = click.position + size.y*Vector2(-.085,.17)
	combat._unhandled_input(motion)
	await get_tree().physics_frame
	combat._update_aim()
	assert(combat.requests.is_empty() and combat.instruments.path.size()>3)
	var expected: Vector3 = combat.instruments.path[-1]
	assert(expected.x > kart.position.x)
	if preview:
		await _capture("cannon-aim")
	click.pressed = false
	click.position = motion.position
	combat._unhandled_input(click)
	assert(combat.requests.size()==1)
	combat._physics_process(1.0/60)
	assert(kart.charges==1 and combat.shots.size()==1)
	var shot: Dictionary = combat.shots.values()[0]
	for i in 150:
		if shot.bounces > 0:
			break
		combat._advance()
	assert(shot.bounces==1)
	assert(shot.mesh.position.distance_to(expected)<0.04)
	print("PASS drag, release, first bounce error ",shot.mesh.position.distance_to(expected))
	combat._grant(kart,0)
	click.pressed = true
	combat._unhandled_input(click)
	var cancel := InputEventMouseButton.new()
	cancel.button_index = MOUSE_BUTTON_RIGHT
	cancel.pressed = true
	combat._unhandled_input(cancel)
	click.pressed = false
	combat._unhandled_input(click)
	assert(combat.drag_token==0 and combat.requests.is_empty())
	combat._request(1,kart.life,kart.ammo,20,Vector2(3,1))
	assert(combat.requests.is_empty())
	combat.fire()
	assert(combat.requests.size()==1)
	print("PASS rocket cancellation, invalid aim rejection and quick fire")
	await GameAudio.shutdown()
	get_tree().quit()


func _capture(label: String) -> void:
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/"+label+".png")
