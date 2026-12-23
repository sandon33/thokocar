extends Node3D

const INK := Color("24334c")
const SUN := Color("ffae35")
const ICE := Color("46f6ff")
const WHITE := Color("fff7dc")
const PADS := [Vector3(0,0,26), Vector3(0,0,-26), Vector3(26,0,0), Vector3(-26,0,0)]
const SPAWNS := [Vector3(-24,0,24), Vector3(24,0,-24), Vector3(-24,0,-24), Vector3(24,0,24)]
var materials := {}


func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("368bea")
	sky.sky_horizon_color = Color("ffe7c3")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8ebff")
	env.ambient_light_energy = 0.64
	env.fog_enabled = true
	env.fog_light_color = Color("a9c9e7")
	env.fog_density = 0.003
	world.environment = env
	add_child(world)
	var road := _box(Vector3(0,-0.2,0), Vector3(64,0.4,64), Color("52617a"), true)
	var pavement := ShaderMaterial.new()
	pavement.shader = preload("res://scenes/pavement.gdshader")
	road.material_override = pavement
	_box(Vector3(0,0.9,0), Vector3(16,1.8,16), Color("d78044"), true)
	_marker(Vector3(0,1.8,0), "Crates")
	for i in 4:
		var yaw := i * PI / 2.0
		var forward := Vector3.BACK.rotated(Vector3.UP, yaw)
		var right := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		var corner := forward + right
		var slope := atan(1.8 / 8.0)
		var ramp := forward * 12 + Vector3.UP * 0.9
		var normal := Vector3.UP.rotated(Vector3.RIGHT, slope).rotated(Vector3.UP, yaw)
		_box(ramp - normal * 0.2, Vector3(8,0.4,8.2), Color("f6a64a"), true, yaw, slope)
		for line: float in [-2.0,0.0,2.0]:
			var mid := ramp + forward * line - Vector3.UP * line * 0.225
			for side in [-1,1]:
				var stripe := _box(mid + right*side*1.25 + normal*0.015, Vector3(2.68,0.025,0.32), WHITE, false, yaw,slope)
				stripe.rotate_object_local(Vector3.UP,-side*0.32)
		for side in [-1,1]:
			_box(ramp + right*side*3.72 + normal*0.01, Vector3(0.25,0.02,8.1), WHITE, false, yaw, slope)
		_box(forward*32 + Vector3.UP*1.75, Vector3(52,3.5,1), INK, true, yaw)
		_box(corner*29 + Vector3.UP*1.75, Vector3(8.6,3.5,1), INK, true, yaw+PI/4)
		_box(corner*28.6 + Vector3.UP*1.5, Vector3(8.4,0.4,0.2), SUN, false, yaw+PI/4)
		for x in range(-24,25,4):
			_box(forward*31.46 + right*x + Vector3.UP*1.65, Vector3(3.9,0.54,0.1), WHITE if x%8 else SUN, false, yaw)
			_box(forward*22 + right*x + Vector3.UP*0.012, Vector3(2,0.02,0.14), WHITE, false, yaw)
			var h := 5.0 + posmod(x*5+i*7,12)
			var block := forward*48 + right*x*1.8
			_box(block + Vector3.UP*h/2, Vector3(7,h,7), [Color("7b9bb8"),Color("5f829f"),Color("adbdcd")][posmod(x+i,3)], false, yaw)
			_box(block + Vector3.UP*h,Vector3(7.15,0.5,7.15),INK,false,yaw)
			_box(block-forward*3.53+Vector3.UP*(h-1.25),Vector3(5.8,0.75,0.1),Color("354e67"),false,yaw)
			if x%8 == 0:
				_box(block+Vector3.UP*(h+0.68),Vector3(3,1.25,3),Color("627786"),false,yaw)
		var cover := corner*13
		_box(cover + Vector3.UP*1.5, Vector3(4,3,4), Color("176376"), true)
		var freight := MeshInstance3D.new()
		freight.mesh = preload("res://assets/models/freight.obj")
		freight.position = cover
		add_child(freight)
		for face in 4:
			var angle := face*PI/2
			_sign("SY  /  0%d" % (i+1),cover+Vector3.UP*1.52+Vector3.BACK.rotated(Vector3.UP,angle)*2.18,angle,0.005)
		for h in [0.22,2.75]:
			_box(cover + Vector3.UP*h, Vector3(4.04,0.33,4.04), SUN)
		var pad := forward*26
		_box(pad + Vector3.UP*0.02, Vector3(6,0.03,4), INK, false, yaw)
		for x in [-2,0,2]:
			for side in [-1,1]:
				_box(pad + right*x + forward*side*0.8 + Vector3.UP*0.05, Vector3(0.6,0.04,1.95), ICE, false, yaw-side*0.55)
		_marker(forward*18, "Crates")
		_marker(forward*24 + right*15, "Crates")
		_marker(SPAWNS[i], "Starts")
	# Crane silhouette on the north skyline.
	for x in [-18,18]:
		_box(Vector3(x,8,-37), Vector3(1.7,16,2), SUN)
	_box(Vector3(0,16,-37), Vector3(51,2,2), SUN)
	_box(Vector3(6,12,-37), Vector3(0.2,7,0.2), INK)
	_box(Vector3(6,8,-37), Vector3(8,3,3), Color("eb6345"))
	_sign("THOKOCAR",Vector3(6,8,-35.45),0,0.014)
	_box(Vector3(0,4.4,-32),Vector3(16,2.8,0.6),INK)
	_sign("S W I T C H Y A R D",Vector3(0,4.4,-31.63),0,0.019)
	for x in [-8,8]:
		_box(Vector3(x,4.4,-32),Vector3(0.4,2.8,0.64),SUN)
	# The striped water tower distinguishes the south lane from the crane.
	for x in [-3,3]:
		for z in [36,42]:
			_box(Vector3(x,6,z), Vector3(0.6,12,0.6), INK)
	for i in 5:
		var tank := CylinderMesh.new()
		tank.top_radius = 5.0
		tank.bottom_radius = 5.0
		tank.height = 1.2
		tank.material = materials[WHITE if i%2 else INK]
		var band := MeshInstance3D.new()
		band.mesh = tank
		band.position = Vector3(0,12+i*1.2,39)
		add_child(band)
	for i in 9:
		_box(Vector3(-20+5*i,16,-35.95), Vector3(2.5,1.5,0.15), INK)
	for x in [-18,18]:
		for h in range(4,15,3):
			_box(Vector3(x,h,-37), Vector3(1.78,0.6,2.08), WHITE)


func _marker(point: Vector3, group: String) -> void:
	var marker := Marker3D.new()
	add_child(marker)
	marker.position = point
	marker.add_to_group(group)


func _sign(title: String, point: Vector3, yaw: float, scale_px: float) -> void:
	var label := Label3D.new()
	label.text = title
	label.position = point
	label.rotation.y = yaw
	label.font_size = 84
	label.pixel_size = scale_px
	label.outline_size = 4
	label.modulate = WHITE
	add_child(label)


func _box(point: Vector3, size: Vector3, color: Color, solid: bool = false, yaw: float = 0, pitch: float = 0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		materials[color] = mat
	mesh.material = materials[color]
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = point
	visual.rotation = Vector3(pitch,yaw,0)
	add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.transform = visual.transform
		body.add_child(collision)
		add_child(body)
	return visual
