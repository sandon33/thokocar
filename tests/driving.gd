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
	for i in 400:
		await get_tree().physics_frame
		height = maxf(height,kart.position.y)
		boosted = boosted or kart.boost > 0
	print("Deck ",height," boost ",boosted," wall ",kart.position)
	var yard := main.get_node("Switchyard")
	var passed: bool = kart.wheels.size() == 4 and height > 1.75 and absf(kart.position.z + yard.HALF_Z - 1.5) < 0.1
	Input.action_release("ui_up")
	kart.set_physics_process(false)
	for pad: Vector3 in yard.PADS:
		for direction: int in [1,-1]:
			var travel: Vector3 = yard.pad_direction(pad)*direction
			kart._reset_life(0, Vector3(pad.x,0.01,-travel.z*42), PI if travel.z > 0 else 0.0)
			var boosted_on_road := false
			var climbed := false
			for tick in 480:
				await get_tree().physics_frame
				kart._step(Vector3(0,1,0))
				climbed = climbed or kart.position.y > 3.5
				boosted_on_road = boosted_on_road or kart.boost > 0
				if kart.position.z * travel.z > 41:
					break
			assert(climbed and kart.position.z*travel.z > 41 and kart.position.y < 0.1)
			assert(boosted_on_road == (direction == 1))
	print("PASS all four boost lanes and ramps both directions")
	# Measure the full-lock U-turn on flat pavement away from the ramp entries.
	kart._reset_life(0,Vector3(10,0.01,34),0)
	kart.speed = kart.TOP_SPEED
	kart.velocity = Vector3.FORWARD*kart.speed
	for tick in 90:
		await get_tree().physics_frame
		kart._step(Vector3(1,1,0))
		if kart.basis.z.z < -0.999:
			break
	var radius := absf(kart.position.x-10.0)*0.5
	assert(kart.basis.z.z < -0.999 and radius < 7.5 and radius > 6.5)
	print("PASS full-lock turn radius ",radius)
	kart._reset_life(0,Vector3(-16,0.01,28),0)
	kart.speed = 15.5
	kart.velocity = Vector3(0,0,-15.5)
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
		get_tree().quit(1)
		return
	# Opening pickup parity: all 6 Dock Six spawns reach their opening crate within 0.2 s.

	var times: Array[float] = []
	for slot in yard.SPAWNS.size():
		kart.position = yard.SPAWNS[slot] + Vector3.UP * 0.02
		kart.rotation.y = yard.spawn_yaw(slot)
		kart.velocity = Vector3.ZERO
		kart.speed = 0.0
		kart.charge = 0
		kart.boost = 0
		kart.on_pad = false
		var target_crate: Vector3 = yard.SPAWN_TARGETS[slot]
		var hit_tick := -1
		for tick in 180:
			kart._step(Vector3(0, 1, 0))
			if kart.position.distance_to(target_crate) <= 1.6:
				hit_tick = tick + 1
				break
		if hit_tick < 0:
			push_error("Slot %d did not reach opening crate" % slot)
			await GameAudio.shutdown()
			get_tree().quit(1)
			return
		times.append(hit_tick / 60.0)
	var spread: float = float(times.max()) - float(times.min())
	print("Opening crate times (s) ", times, " spread ", spread)
	passed = passed and spread <= 0.2
	if not passed:
		push_error("Opening pickup parity exceeded 0.2 s")
	await GameAudio.shutdown()
	get_tree().quit(0 if passed else 1)
