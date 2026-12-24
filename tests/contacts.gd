extends Node

const Combat := preload("res://scenes/combat.gd")
const Kart := preload("res://scenes/player.gd")
const Yard := preload("res://scenes/switchyard.gd")
var drivers: Array[Kart] = []
var arena: Node
var failed := false


func _ready() -> void:
	if not OS.is_debug_build():
		get_tree().quit(1)
		return
	arena = preload("res://scenes/main.tscn").instantiate()
	add_child(arena)
	GameState.set_physics_process(false)
	GameState.phase = GameState.Phase.ACTIVE
	GameState.ticks = 9000
	arena._refresh()
	arena.get_node("Combat").set_physics_process(false)
	for i in 6:
		var kart: Kart = arena._make_player(Vector3i(i+1,i,i))
		arena.players.add_child(kart)
		kart.set_physics_process(false)
		drivers.append(kart)
	await get_tree().physics_frame
	for scenario in ["rear", "side", "ramp", "pin", "pileup"]:
		await _contact(scenario)
	if OS.get_cmdline_user_args().has("levels"):
		await _levels()
	if OS.get_cmdline_user_args().has("profile"):
		await _profile()
	await GameAudio.shutdown()
	get_tree().quit(1 if failed else 0)


func _place(i: int, at: Vector3, yaw: float, moving: bool) -> void:
	var kart := drivers[i]
	kart._reset_life(kart.life+1,at+Vector3.UP*0.01,yaw)
	if moving:
		kart.boost = 72
		kart.speed = Kart.BOOST_SPEED
		kart.velocity = -kart.basis.z*kart.speed


func _contact(scenario: String) -> void:
	var count := 6 if scenario == "pileup" else 2
	for i in 6:
		_place(i,Yard.SPAWNS[i],0,false)
	_place(0,Vector3(0,0,35),0,true)
	_place(1,Vector3(0,0,30),0,false)
	match scenario:
		"side":
			_place(0,Vector3(-5,0,30.9),-PI/2,true)
		"ramp":
			_place(0,Vector3(0,0,18),0,true)
			_place(1,Vector3(0,0.94,12),PI,false)
		"pin":
			_place(0,Vector3(0,0,Yard.HALF_Z-8),PI,true)
			_place(1,Vector3(0,0,Yard.HALF_Z-1.51),0,false)
		"pileup":
			for i in count:
				var yaw := i*TAU/count
				_place(i,Vector3(0,0,31)+Vector3.BACK.rotated(Vector3.UP,yaw)*6,yaw,true)
	var nearest := INF
	for tick in 48:
		await get_tree().physics_frame
		for i in count:
			drivers[i]._step(Vector3(0,1,0) if i == 0 or count == 6 else Vector3.ZERO)
		for i in count:
			var p := drivers[i].position
			if absf(p.z) > Yard.HALF_Z-1.45 or p.y > 2.2 or p.y < -0.1:
				failed = true
				push_error("%s escaped at %s" % [scenario,p])
				return
			for j in i:
				nearest = minf(nearest,p.distance_to(drivers[j].position))
	if nearest < 1.995 or nearest > 2.12:
		push_error("%s unexpected contact distance %.3f" % [scenario,nearest])
		failed = true
	else:
		print("PASS ",scenario," nearest ",nearest)


func _profile() -> void:
	Preferences.low = OS.get_cmdline_user_args().has("low")
	Preferences.apply()
	print("Render size ",get_viewport().size," low ",Preferences.low)
	var combat := arena.get_node("Combat") as Combat
	var frames: Array[float] = []
	combat._phase()
	assert(combat.visible and combat.hud.visible)
	for i in 6:
		GameState.roster[i+1] = {"slot":i,"name":"Driver %d" % (i+1),"paint":i,"kos":0,"deaths":0,"left":false}
		_place(i,Vector3((i%3-1)*4,0,26-i*1.6),0,false)
	drivers[0].chase.rotation.y = 0
	drivers[0].camera.current = true
	# Benchmark after the first particles and shaders have warmed up.
	var last := Time.get_ticks_usec()
	for frame in 300:
		if frame % 30 == 0:
			for i in 4:
				combat._burst(Vector3(i*4-6,1,14))
		for kart in drivers:
			kart.boost = 20
			kart._visuals(1.0/60)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if frame >= 60:
			frames.append((now-last)/1000.0)
		last = now
	frames.sort()
	print("Render stress p50/p95 ms ",frames[120]," / ",frames[227])



func _levels() -> void:
	if not GameAudio.enabled:
		push_error("Audio device required")
		failed = true
		return
	var bus := AudioServer.get_bus_index("Effects")
	var peak := -100.0
	var recording := AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus,recording)
	recording.set_recording_active(true)
	var camera := get_viewport().get_camera_3d()
	for tick in 120:
		await get_tree().physics_frame
		GameAudio.drive(17,tick > 50,1,100,tick > 75,1.0/60)
		if tick == 95:
			GameAudio.cue("bumper",-10)
		if tick == 30:
			for i in 6:
				GameAudio.cue("boom",-2,camera.global_position+Vector3(i-3,0,-4))
		peak = maxf(peak,maxf(AudioServer.get_bus_peak_volume_left_db(bus,0),AudioServer.get_bus_peak_volume_right_db(bus,0)))
	recording.set_recording_active(false)
	var mix := recording.get_recording()
	if mix:
		mix.save_to_wav("res://.godot/v3-effects.wav")
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	print("Effects peak dB ",peak)
	if peak > 0 or peak < -60:
		failed = true
	Preferences.effects = 0
	Preferences.apply()
	assert(AudioServer.is_bus_mute(bus))
	GameAudio.drive(0,false,0,0,false,1.0/60)
	assert(not GameAudio.motor.playing and not GameAudio.tires.playing)
	print("PASS Effects mute and KO loop stop")
