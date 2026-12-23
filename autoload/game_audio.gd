extends Node

const RATE := 22050
var music: AudioStreamPlayer
var motor: AudioStreamPlayer
var voices: Array[AudioStreamPlayer] = []
var samples := {}
var enabled := false
var cursor := 0
var previous := -1
var second := 0
var last_boost := false
var inventory := 0
var health := 100


func _ready() -> void:
	enabled = AudioServer.get_driver_name() != "Dummy"
	if not enabled:
		set_process(false)
		return
	for bus in ["Music","Effects"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	Preferences.apply()
	music = AudioStreamPlayer.new()
	motor = AudioStreamPlayer.new()
	add_child(music)
	music.bus = "Music"
	music.stream = preload("res://assets/audio/switchyard.ogg")
	music.stream.loop = true
	music.volume_db = -15
	music.play()
	add_child(motor)
	motor.bus = "Effects"
	motor.stream = _synth(1.0,56,56,0.0,true)
	for i in 12:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voice.bus = "Effects"
		voices.append(voice)
	samples = {
		"click":_synth(0.07,950,520), "count":_synth(0.18,493,493),
		"go":_synth(0.36,988,1230), "pickup":_synth(0.22,620,1570),
		"boost":_synth(0.48,140,720,0.28), "rocket":_synth(0.36,340,65,0.45),
		"bolt":_synth(0.14,1380,185), "mine":_synth(0.17,230,95,0.23),
		"cannon":_synth(0.32,156,39,0.33), "boom":_synth(0.63,110,28,0.64),
		"hit":_synth(0.15,185,68,0.55), "bounce":_synth(0.18,390,640,0.23),
		"hit_tick":_synth(0.06,1600,1180), "drift_ready":_synth(0.16,740,1240)}
	GameState.changed.connect(_phase)
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and enabled:
		await shutdown()
		get_tree().quit()


func shutdown() -> void:
	if not enabled:
		return
	enabled = false
	set_process(false)
	GameState.changed.disconnect(_phase)
	for player in get_children():
		player.stop()
		player.stream = null
	for sound in get_tree().get_nodes_in_group("SpatialCues"):
		sound.stop()
	# The audio thread retires playback handles on its next mixing blocks.
	var until := Time.get_ticks_msec() + 180
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


# Generate short cues once. A separate RNG keeps sound independent of crate rolls.
func _synth(seconds: float, start: float, finish: float, noise: float = 0, loop: bool = false) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(start)
	var size := int(seconds*RATE)
	var pcm := PackedByteArray()
	pcm.resize(size*2)
	var hiss := 0.0
	for i in size:
		var t := float(i)/RATE
		var f := float(i)/size
		var angle := TAU*t*lerpf(start,finish,f*0.5)
		var value := sin(angle)
		if loop:
			value = (0.58*sin(angle) + 0.25*sin(angle*2) + 0.17*sin(angle*5))*(0.8+0.2*sin(TAU*8*t))
		else:
			hiss = lerpf(hiss,rng.randf_range(-1,1),0.42)
			value = lerpf(value,hiss,noise)*minf(1,t*180)*pow(1-f,2)
		pcm.encode_s16(i*2,roundi(value*27500))
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = pcm
	if loop:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = size
	return wave


func cue(key: String, gain: float = -10.0, point: Vector3 = Vector3.INF) -> void:
	if not enabled:
		return
	var pan_gain := 0.0
	if point.is_finite():
		var camera := get_viewport().get_camera_3d()
		if camera:
			pan_gain = -minf(camera.global_position.distance_to(point)*0.55,32)
	var voice := voices[cursor]
	cursor = (cursor+1)%voices.size()
	voice.stream = samples[key]
	voice.volume_db = gain + pan_gain
	voice.play()


func _phase() -> void:
	if previous == GameState.phase:
		return
	previous = GameState.phase
	music.volume_db = -11 if GameState.phase == GameState.Phase.ACTIVE else -15
	if GameState.phase == GameState.Phase.ACTIVE:
		cue("go")
		motor.play()
	else:
		motor.stop()
		second = 0
		last_boost = false
		inventory = 0
		health = 100


func _process(_delta: float) -> void:
	if GameState.phase == GameState.Phase.COUNTDOWN:
		var now := ceili(GameState.ticks/60.0)
		if now != second and now > 0:
			second = now
			cue("count")


func drive(speed: float, boosting: bool, ammo: int, hp: int) -> void:
	if not enabled:
		return
	var rpm := clampf(absf(speed)/31,0,1)
	motor.pitch_scale = lerpf(0.75,1.85,rpm)
	motor.volume_db = lerpf(-23,-13,rpm) if hp > 0 else -80.0
	if boosting and not last_boost:
		cue("boost")
	if ammo and inventory != ammo:
		cue("pickup")
	if hp < health:
		cue("hit",-5)
	last_boost = boosting
	inventory = ammo
	health = hp
