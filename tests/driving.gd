extends Node

func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	GameState.phase = GameState.Phase.ACTIVE
	GameState.ticks = 10000
	main._refresh()
	var kart: CharacterBody3D = main._make_player(Vector3i(1,0,0))
	main.players.add_child(kart)
	kart.position = Vector3(0,0.02,21)
	kart.rotation.y = 0
	await get_tree().physics_frame
	print("Wheels ", kart.wheels.size(), " paint ", kart.get_node("Model/Chassis").material_override)
	if OS.get_cmdline_user_args().has("preview"):
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/yard.png")
	Input.action_press("ui_up")
	var height := 0.0
	var boosted := false
	for i in 240:
		await get_tree().physics_frame
		height = maxf(height,kart.position.y)
		boosted = boosted or kart.boost > 0
	print("Deck ",height," boost ",boosted," wall ",kart.position)
	var passed: bool = kart.wheels.size() == 4 and height > 1.75 and kart.position.z > -36 and kart.position.z < -32
	# Verify Dock Six outer-lane boost pad triggers boost.
	kart.position = Vector3(-32, 0.02, 10)
	kart.rotation.y = 0
	kart.on_pad = false
	kart.boost = 0
	kart._step(Vector3(0, 1, 0))
	boosted = kart.boost > 0
	print("Boost pad ", boosted)
	passed = passed and boosted
	Input.action_release("ui_up")
	kart.position = Vector3(-16,0.01,28)
	kart.rotation.y = 0
	kart.speed = 16
	kart.velocity = Vector3(0,0,-16)
	kart.set_physics_process(false)
	for i in 47:
		await get_tree().physics_frame
		kart._step(Vector3(1,1,1))
	print("Drift charge ", kart.charge)
	passed = passed and kart.charge == 45
	kart._step(Vector3(0,1,0))
	passed = passed and kart.boost == 39 and kart.charge == 0
	if not passed:
		push_error("Driving test failed")
	await GameAudio.shutdown()
	get_tree().quit(0 if passed else 1)
