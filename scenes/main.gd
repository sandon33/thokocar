extends Node3D

const PLAYER: PackedScene = preload("res://scenes/player.tscn")
const Phase = GameState.Phase
const LIME := Color("c6ff08")
const INK := Color("0a1424")

@onready var spawner: MultiplayerSpawner = $MultiplayerSpawner
@onready var players: Node3D = $Players
@onready var overlay: CanvasLayer = $Overlay
var dimmer := ColorRect.new()
var screen := CenterContainer.new()
var panel := VBoxContainer.new()
var clock := Label.new()
var banner := Label.new()
var address := "127.0.0.1"
var editing := false
var confirming := false
var previous := Phase.MENU
var options := false
var garage := preload("res://scenes/garage.gd").new()
var host_ip_label := Label.new()


func _ready() -> void:
	spawner.spawn_function = _make_player
	GameState.changed.connect(_refresh)
	Net.public_ip_changed.connect(_set_public_ip)
	GameState.prepare.connect(_prepare)
	GameState.departed.connect(_remove_player)
	overlay.add_child(garage)
	overlay.add_child(dimmer)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color("030915a8")
	overlay.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.anchor_left = 0.54
	screen.offset_top = 54
	var card := PanelContainer.new()
	var surround := _style(INK, 28)
	surround.border_color = Color("526983")
	surround.shadow_size = 16
	surround.shadow_color = Color("01061488")
	surround.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", surround)
	screen.add_child(card)
	card.add_child(panel)
	panel.custom_minimum_size.x = 464
	panel.add_theme_constant_override("separation", 11)
	for label: Label in [clock, banner]:
		overlay.add_child(label)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 30 if label == clock else 64)
		label.add_theme_constant_override("outline_size", 7)
		label.add_theme_color_override("font_outline_color", INK)
	clock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	clock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	clock.position.y = 20
	clock.custom_minimum_size.x = 170
	clock.add_theme_font_override("font",garage.logo)
	clock.draw.connect(func() -> void:
		for side: int in [-1,1]:
			for i in 8:
				var row := floori(i/4.0)
				var x := clock.size.x*0.5+side*(108+i%4*16-row*8)
				clock.draw_rect(Rect2(x-8,10+row*16,16,16), Color("e4f6ffdd") if (row+i)%2 else Color("0a162abb"))
	)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	clock.add_theme_stylebox_override("normal",_style(Color("081a2ced"),10))
	_refresh()


func _style(color: Color, padding: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_border_width_all(1)
	style.border_color = color.lightened(0.24)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(padding)
	return style


func _label(value: String, size: int = 16, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	panel.add_child(label)
	return label


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	return row


func _button(parent: Control, caption: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",18 if primary else 16)
	var focus := _style(Color.TRANSPARENT,0)
	focus.set_border_width_all(3)
	focus.border_color = Color("68eaff")
	button.add_theme_stylebox_override("focus",focus)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		button.add_theme_font_override("font",garage.logo)
	var base := LIME if primary else Color("203147")
	button.add_theme_stylebox_override("normal", _style(base))
	button.add_theme_stylebox_override("hover", _style(base.lightened(0.2)))
	button.add_theme_stylebox_override("pressed", _style(base.darkened(0.15)))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, INK if primary else Color.WHITE)
	parent.add_child(button)
	button.pressed.connect(GameAudio.cue.bind("click",-16.0))
	button.pressed.connect(action)
	return button


func _profile() -> void:
	_label("DRIVER NAME",14,Color("c9d7ed"))
	var field := LineEdit.new()
	field.text = GameState.driver_name
	field.placeholder_text = "Driver name"
	field.max_length = 16
	field.custom_minimum_size.y = 44
	field.text_changed.connect(func(value: String) -> void: GameState.driver_name = value)
	panel.add_child(field)
	_field_style(field)
	_label("KART PAINT",14,Color("c9d7ed"))
	var colors := GridContainer.new()
	colors.columns = 3
	colors.add_theme_constant_override("h_separation", 8)
	colors.add_theme_constant_override("v_separation", 8)
	panel.add_child(colors)
	for i in GameState.PAINT.size():
		var label_text := "%s %s" % [GameState.SLOT_SHAPES[i], GameState.PAINT_NAMES[i]]
		var button := _button(colors, label_text, _paint.bind(i, colors))
		button.add_theme_color_override("font_color", GameState.PAINT[i])
	_paint(GameState.paint, colors)


func _paint(index: int, colors: GridContainer) -> void:
	GameState.paint = clampi(index, 0, GameState.PAINT.size() - 1)
	for button: Button in colors.get_children():
		button.text = button.text.trim_prefix("✓ ")
		if button.get_index() == GameState.paint:
			button.text = "✓ " + button.text
		var tone := Color(["e93842","0061cd","bc7a00","008469","8534c6","d52380"][button.get_index()])
		for state: String in ["normal","hover","pressed"]:
			var style := _style(tone.lightened(0.1) if state == "hover" else (tone.darkened(0.22) if state == "pressed" else tone))
			style.border_width_top = 2
			style.shadow_size = 3
			style.shadow_offset.y = 2
			style.shadow_color = Color("010815aa")
			if button.get_index() == GameState.paint:
				style.set_border_width_all(3)
				style.border_color = LIME
			button.add_theme_stylebox_override(state,style)
		button.add_theme_color_override("font_color",Color.WHITE)


func _field_style(field: LineEdit) -> void:
	var style := _style(Color("060e1a"),12)
	style.border_color = Color("607797")
	style.border_width_left = 3
	field.add_theme_stylebox_override("normal",style)
	var active := style.duplicate() as StyleBoxFlat
	active.border_color = LIME
	field.add_theme_stylebox_override("focus",active)
	field.add_theme_color_override("font_placeholder_color",Color("85a7bf"))
	field.add_theme_color_override("caret_color",LIME)
	field.add_theme_font_size_override("font_size",17)


func _menu() -> void:
	_profile()
	var host := _button(panel, "Host room", _host_room, true)
	host.custom_minimum_size.y = 56
	host.add_theme_font_size_override("font_size",26)
	host_ip_label.text = "HOST IP  %s  ·  UDP %d" % [Net.public_ip, Net.PORT]
	host_ip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host_ip_label.add_theme_font_size_override("font_size",14)
	host_ip_label.add_theme_color_override("font_color",Color("b9d7ed"))
	panel.add_child(host_ip_label)
	_label("JOIN BY IP",14,Color("c9d7ed"))
	var row := _row()
	var ip := LineEdit.new()
	ip.text = address
	ip.placeholder_text = "Host IP"
	ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip.size_flags_stretch_ratio = 2
	ip.text_changed.connect(func(value: String) -> void: address = value)
	ip.text_submitted.connect(func(value: String) -> void: GameState.connect_room(false, value))
	row.add_child(ip)
	_field_style(ip)
	_button(row, "Join room", _join,true)
	_button(panel,"Settings",_settings)


func _host_room() -> void:
	GameState.connect_room(true, "")
	GameState.message = "Share %s:%d with your friend" % [Net.public_ip, Net.PORT]


func _set_public_ip(ip: String) -> void:
	if is_instance_valid(host_ip_label):
		host_ip_label.text = "HOST IP  %s  ·  UDP %d" % [ip, Net.PORT]


func _join() -> void:
	GameState.connect_room(false, address)


func _room() -> void:
	var final := GameState.phase == Phase.RESULTS
	var table := GameState.results if final else GameState.roster
	var header := "Round %d   /   Results" % GameState.round_id if final else "Ready room   /   %d of %d" % [table.size(), Net.MAX_PLAYERS]
	_label(header, 22)
	if multiplayer.is_server():
		var share := _label("Share IP  %s:%d" % [Net.public_ip, Net.PORT], 15, Color("b9d7ed"))
		share.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var order: Array = table.keys()
	order.sort_custom(func(a: int, b: int) -> bool:
		var x: Dictionary = table[a]
		var y: Dictionary = table[b]
		if final:
			if x.left != y.left:
				return not x.left
			if x.kos != y.kos:
				return x.kos > y.kos
			if x.deaths != y.deaths:
				return x.deaths < y.deaths
		return x.slot < y.slot)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(460, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	panel.add_child(scroll)
	var rank := 1
	var row_count := order.size() if final else Net.MAX_PLAYERS
	var vote_count := 0
	var active_count := 0
	for index in row_count:
		var slot: int = table[order[index]].slot if final else index
		if final and index > 0:
			var prev: Dictionary = table[order[index-1]]
			var next: Dictionary = table[order[index]]
			if prev.kos != next.kos or prev.deaths != next.deaths:
				rank = index + 1
		var shape: String = GameState.SLOT_SHAPES[clampi(slot, 0, GameState.SLOT_SHAPES.size() - 1)]
		var line := Label.new()
		line.text = "%s %02d   Open slot" % [shape, slot + 1]
		line.add_theme_font_size_override("font_size", 16)
		line.add_theme_color_override("font_color", Color("83a0b7"))
		line.add_theme_stylebox_override("normal",_style(Color("091727"), 8))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(line)
		for id: int in table:
			var row: Dictionary = table[id]
			if row.slot != slot:
				continue
			var detail := "Host" if id == 1 else ("Ready" if row.ready else "Waiting")
			if not final and id != 1 and multiplayer.is_server() and Net.peer:
				var enet_peer := Net.peer.get_peer(id)
				if enet_peer:
					var rtt := int(enet_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
					if rtt > 0:
						detail += " · %d ms" % rtt
			if final:
				var gone: bool = row.left or (GameState.roster.has(id) and GameState.roster[id].left)
				if not gone and id != 1:
					active_count += 1
					if GameState.roster.has(id) and GameState.roster[id].ready:
						vote_count += 1
				detail = "%d KO · %d D" % [row.kos, row.deaths]
				if gone:
					detail += " · Left"
				elif id != 1 and GameState.roster.has(id) and GameState.roster[id].ready:
					detail += " · Voted"
				var badge := "—" if row.left else ("WIN" if rank == 1 else "#%d" % rank)
				line.text = "%s  %s P%d  %s\n       %s" % [badge, shape, slot + 1, row.name, detail]
			else:
				line.text = "%s %02d   %s%s   /   %s" % [shape, slot + 1, row.name, " (you)" if id == multiplayer.get_unique_id() else "", detail]
			line.add_theme_color_override("font_color", GameState.PAINT[clampi(row.paint, 0, GameState.PAINT.size() - 1)])
	# Keep scroll area compact while letting 6 long names scroll cleanly at high UI scale.
	var max_h := mini(row_count * 44, int(maxf(200.0, get_viewport().get_visible_rect().size.y - 290.0)))
	scroll.custom_minimum_size.y = max_h
	if final and active_count > 0:
		_label("Rematch votes: %d / %d" % [vote_count, active_count], 15, Color("8ad7fa"))
	var actions := _row()
	if multiplayer.is_server():
		var wait := GameState.waiting()
		_button(actions, "Rematch" if final else "Start match", GameState.start, true).disabled = not wait.is_empty()
		if wait:
			_label(wait, 15, Color("8ad7fa")).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if final:
			_button(actions, "Back to lobby", GameState.lobby)
	else:
		var has_voted: bool = GameState.roster[multiplayer.get_unique_id()].ready
		_button(actions, "Withdraw" if has_voted else ("Vote rematch" if final else "Ready"), GameState.vote.rpc_id.bind(1, GameState.round_id, GameState.phase, not has_voted), true)
	if not final:
		_button(actions, "Edit profile", _edit)
	_button(actions, "Leave", _leave)


func _edit() -> void:
	editing = true
	_refresh()


func _save() -> void:
	editing = false
	GameState.edit_profile()
	_refresh()


func _leave() -> void:
	if multiplayer.is_server():
		confirming = true
		_refresh()
	else:
		Net.close()


func _resume() -> void:
	confirming = false
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if options and event.is_action_pressed("ui_cancel"):
		_close_settings()
		return
	if event.is_action_pressed("ui_cancel") and GameState.phase in [Phase.COUNTDOWN, Phase.ACTIVE, Phase.LOADING]:
		if confirming:
			_resume()
		else:
			confirming = true
			_refresh()


func _refresh() -> void:
	var phase := GameState.phase
	if previous != phase:
		options = false
		editing = false
		confirming = false
		if phase == Phase.COUNTDOWN and multiplayer.is_server():
			for id: int in GameState.roster:
				var row: Dictionary = GameState.roster[id]
				spawner.spawn(Vector3i(id, row.slot, row.paint))
		if phase in [Phase.MENU, Phase.RESULTS, Phase.LOBBY]:
			for player in players.get_children():
				if phase == Phase.MENU or multiplayer.is_server():
					player.queue_free()
	previous = phase
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	screen.visible = confirming or phase not in [Phase.ACTIVE, Phase.COUNTDOWN]
	dimmer.visible = confirming and phase in [Phase.ACTIVE,Phase.COUNTDOWN]
	garage.visible = screen.visible and not dimmer.visible
	screen.anchor_left = 0.0 if dimmer.visible else 0.54
	clock.visible = not screen.visible
	banner.visible = clock.visible
	if not screen.visible:
		return
	garage.section = "GARAGE"
	if options:
		garage.section = "SETTINGS"
	elif confirming:
		garage.section = "LEAVE"
	elif not editing:
		match phase:
			Phase.LOBBY:
				garage.section = "LOBBY"
			Phase.RESULTS:
				garage.section = "RESULTS"
			Phase.CONNECTING, Phase.LOADING:
				garage.section = "LOADING"
	_focus_first.call_deferred()
	if options:
		_options_panel()
		return
	if confirming:
		_label("Match continues" if dimmer.visible else "Pit stop",30,LIME)
		_label("Close the room for everyone?" if multiplayer.is_server() else "Leave this match?")
		_button(panel, "Stay", _resume, true)
		_button(panel,"Settings",_settings)
		_button(panel, "Leave", Net.close)
		return
	match phase:
		Phase.MENU:
			var heading := _label("Driver garage",32)
			heading.add_theme_font_override("font",garage.logo)
			heading.draw.connect(func() -> void:
				for i in 2:
					var x := heading.size.x-42+i*22
					heading.draw_line(Vector2(x,4),Vector2(x-23,40),LIME,13,true)
			)
			_menu()
		Phase.CONNECTING:
			_label("Connecting to " + address)
			_button(panel, "Cancel", Net.close)
		Phase.LOBBY, Phase.RESULTS:
			if editing:
				_profile()
				_button(panel, "Save profile", _save, true)
			else:
				_room()
		Phase.LOADING:
			_label("Waiting for the arena…")
			_button(panel, "Leave", _leave)
	if GameState.message:
		_label(GameState.message, 15, Color("ffb88e")).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _focus_first() -> void:
	if not screen.visible:
		return
	for item: Control in panel.find_children("*","Control",true,false):
		if item.focus_mode == Control.FOCUS_ALL and not (item is Button and item.disabled):
			item.grab_focus()
			return


func _settings() -> void:
	options = true
	_refresh()


func _close_settings() -> void:
	options = false
	Preferences.save()
	_refresh()


func _options_panel() -> void:
	_label("Settings",30,LIME)
	_label("Master volume")
	var volume := HSlider.new()
	volume.value = Preferences.volume * 100
	volume.value_changed.connect(func(value: float) -> void:
		Preferences.volume = value / 100
		Preferences.apply())
	panel.add_child(volume)
	for channel in ["music","effects"]:
		_label(channel.capitalize())
		var slider := HSlider.new()
		slider.value = Preferences.get(channel)*100
		slider.value_changed.connect(func(value: float) -> void:
			Preferences.set(channel,value/100)
			Preferences.apply())
		panel.add_child(slider)
	var motion := CheckButton.new()
	motion.text = "Reduce motion"
	motion.button_pressed = Preferences.reduced
	motion.toggled.connect(func(value: bool) -> void: Preferences.reduced = value)
	panel.add_child(motion)
	var quality := CheckButton.new()
	quality.text = "Low graphics"
	quality.button_pressed = Preferences.low
	quality.toggled.connect(func(value: bool) -> void:
		Preferences.low = value
		Preferences.apply())
	panel.add_child(quality)
	_label("WASD / arrows     Drive\nShift / right click     Drift\nSpace / click     Quick fire\nDrag back and release     Cannon / rocket\nTab     Standings        Esc     Menu",17,Color("aad4e6"))
	_button(panel,"Done",_close_settings,true)


func _apply_antialiasing() -> void:
	var quality := Viewport.MSAA_DISABLED if Preferences.low else Viewport.MSAA_4X
	if get_viewport().msaa_3d != quality:
		get_viewport().msaa_3d = quality


func _process(_delta: float) -> void:
	$DirectionalLight3D.shadow_enabled = not Preferences.low
	var env: Environment = $Switchyard/Rooftop.environment
	if env.glow_enabled == Preferences.low:
		env.glow_enabled = not Preferences.low
		env.ssao_enabled = not Preferences.low
	_apply_antialiasing()
	if not clock.visible:
		return
	var seconds := ceili(GameState.ticks / 60.0)
	var countdown := GameState.phase == Phase.COUNTDOWN
	clock.text = "03:00" if countdown else "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	banner.text = str(maxi(1, seconds)) if countdown else ("GO!" if GameState.ticks > 10740 else "")


func _prepare(number: int, arena: String) -> void:
	await get_tree().physics_frame
	if arena == GameState.ARENA and $Switchyard.is_inside_tree() and GameState.phase == Phase.LOADING:
		GameState.arena_ready(number)


func _make_player(data: Vector3i) -> Node:
	var player := PLAYER.instantiate() as CharacterBody3D
	var slot := clampi(data.y, 0, $Switchyard.SPAWNS.size() - 1)
	player.name = str(slot)
	player.position = $Switchyard.SPAWNS[slot] + Vector3.UP * 0.02
	player.rotation.y = $Switchyard.spawn_yaw(slot)
	player.set("driver_id", data.x)
	player.set("paint", GameState.PAINT[clampi(data.z, 0, GameState.PAINT.size() - 1)])
	return player


func _remove_player(id: int) -> void:
	for player in players.get_children():
		if player.get("driver_id") == id:
			player.queue_free()
