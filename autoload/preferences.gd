extends Node

const FILE := "user://thokocar.cfg"
var reduced := false
var low := false
var volume := 0.7
var music := 0.55
var effects := 0.85


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(FILE) == OK:
		reduced = config.get_value("display","reduced",false)
		low = config.get_value("display","low",false)
		volume = config.get_value("sound","volume",0.7)
		music = config.get_value("sound","music",0.55)
		effects = config.get_value("sound","effects",0.85)
	apply()


func apply() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(volume,0.001)))
	AudioServer.set_bus_mute(0,volume == 0)
	for bus in ["Music","Effects"]:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			var gain := music if bus == "Music" else effects
			AudioServer.set_bus_volume_db(index,linear_to_db(maxf(gain,0.001)))
			AudioServer.set_bus_mute(index,gain == 0)


func save() -> void:
	var config := ConfigFile.new()
	config.set_value("display","reduced",reduced)
	config.set_value("display","low",low)
	config.set_value("sound","volume",volume)
	config.set_value("sound","music",music)
	config.set_value("sound","effects",effects)
	config.save(FILE)
	apply()
