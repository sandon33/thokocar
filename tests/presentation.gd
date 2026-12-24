extends Node

# Run as a scene in a debug build. No networking or changes to saved preferences.
func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	# Verify intermediate orientations as well as the return to the start.
	var garage = main.garage
	var reduced := Preferences.reduced
	Preferences.reduced = false
	var initial: Basis = garage.vehicle.basis
	for quarter in range(1,5):
		garage._process(3.0)
		assert(garage.vehicle.basis.is_equal_approx(initial.rotated(Vector3.UP,quarter*PI/2)))
	Preferences.reduced = true
	garage._process(1.0)
	assert(garage.vehicle.basis.is_equal_approx(initial))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2.ZERO
	garage._input(click)
	var motion := InputEventMouseMotion.new()
	motion.position = garage.stage.get_global_rect().get_center()
	motion.relative = Vector2(garage.stage.size.x/4,0)
	garage._input(motion)
	garage._process(0)
	assert(garage.vehicle.basis.is_equal_approx(initial))
	click.position = motion.position
	garage._input(click)
	garage._input(motion)
	garage._process(0)
	assert(garage.vehicle.basis.is_equal_approx(initial.rotated(Vector3.UP,PI/2)))
	click.pressed = false
	garage._input(click)
	Preferences.reduced = reduced
	print("PASS garage rotation and reduced motion")
	var reached := false
	for i in 18:
		var node := get_viewport().gui_get_focus_owner()
		if node is Button and node.text.contains("Blue"):
			await _key(KEY_ENTER)
			assert(GameState.paint == 1)
		if node is Button and node.text == "Settings":
			reached = true
			await _key(KEY_ENTER)
			break
		await _key(KEY_TAB)
	assert(reached and main.options)
	await get_tree().process_frame
	var controls: Array[Node] = main.panel.find_children("*","CheckButton",true,false)
	assert(controls.size() == 2)
	for control in controls:
		control.button_pressed = true
	assert(Preferences.low and Preferences.reduced)
	await get_tree().process_frame
	assert(not main.get_node("DirectionalLight3D").shadow_enabled)
	await _check(main,"settings")
	main.options = false
	GameState.phase = GameState.Phase.LOBBY
	for i in Net.MAX_PLAYERS:
		GameState.roster[i+1] = {"slot":i,"name":"WWWWWWWWWWWWWWWW","left":false,"paint":i,"ready":true,"kos":10,"deaths":12}
	GameState.changed.emit()
	await _check(main,"room")
	assert(garage.section == "LOBBY")
	GameState.phase = GameState.Phase.RESULTS
	GameState.round_id = 1
	GameState.results = GameState.roster.duplicate(true)
	GameState.changed.emit()
	await _check(main,"results")
	assert(garage.section == "RESULTS")
	GameState.phase = GameState.Phase.ACTIVE
	main._refresh()
	main.confirming = true
	main._refresh()
	assert(main.dimmer.visible and not garage.visible)
	print("PASS keyboard, paint, settings, room and results ", get_viewport().size)
	await GameAudio.shutdown()
	get_tree().quit()


func _check(main: Node, title: String) -> void:
	for i in 4:
		await get_tree().process_frame
	var bounds: Rect2 = main.panel.get_global_rect()
	assert(get_viewport().get_visible_rect().encloses(bounds))
	if OS.get_cmdline_user_args().has("preview"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://.godot/"+title+".png")


func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		get_viewport().push_input(event)
		await get_tree().process_frame
