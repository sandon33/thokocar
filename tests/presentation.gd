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
	GameState.phase = GameState.Phase.RESULTS
	GameState.round_id = 1
	GameState.results = GameState.roster.duplicate(true)
	GameState.changed.emit()
	await _check(main,"results")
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
