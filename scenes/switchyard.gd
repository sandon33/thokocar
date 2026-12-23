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
	world.environment = env
	add_child(world)
	_box(Vector3(0,-0.2,0), Vector3(64,0.4,64), Color("52617a"), true)
	for i in range(-7,8):
		_box(Vector3(i*4,0.002,0), Vector3(0.026,0.003,64), Color("75859b"))
		_box(Vector3(0,0.002,i*4), Vector3(64,0.003,0.026), Color("75859b"))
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
		for side in [-1,1]:
			_box(ramp + right*side*3.72 + normal*0.01, Vector3(0.25,0.02,8.1), WHITE, false, yaw, slope)
		_box(forward*32 + Vector3.UP*1.75, Vector3(52,3.5,1), INK, true, yaw)
		_box(corner*29 + Vector3.UP*1.75, Vector3(8.6,3.5,1), INK, true, yaw+PI/4)
		_box(corner*28.6 + Vector3.UP*1.5, Vector3(8.4,0.4,0.2), SUN, false, yaw+PI/4)
		for x in range(-24,25,4):
			_box(forward*31.46 + right*x + Vector3.UP*1.65, Vector3(3.9,0.54,0.1), WHITE if x%8 else SUN, false, yaw)
			_box(forward*22 + right*x + Vector3.UP*0.012, Vector3(2,0.02,0.14), WHITE, false, yaw)
			var h := 5.0 + posmod(x*5+i*7,12)
			_box(forward*48 + right*x*1.8 + Vector3.UP*h/2, Vector3(7,h,7), Color("839bb3"), false, yaw)
		var cover := corner*13
		_box(cover + Vector3.UP*1.5, Vector3(4,3,4), Color("176376"), true)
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


func _box(point: Vector3, size: Vector3, color: Color, solid: bool = false, yaw: float = 0, pitch: float = 0) -> void:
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
