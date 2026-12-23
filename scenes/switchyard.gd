extends Node3D

const INK := Color("24334c")
const SUN := Color("ffae35")
const ICE := Color("46f6ff")
const WHITE := Color("fff7dc")
const CORAL := Color("e66f59")
const CYAN_DOOR := Color("2ea4be")
# Dock Six: 80 x 72 m freight terminal (X: -40..+40, Z: -36..+36).
const HALF_X := 40.0
const HALF_Z := 36.0
const PADS := [
	Vector3(-32, 0, -10),
	Vector3(-32, 0, 10),
	Vector3(32, 0, -10),
	Vector3(32, 0, 10),
]
# Six starts paired oppositely so 2 and 4 players stay symmetric.
const SPAWNS := [
	Vector3(-30, 0, -24), # Slot 1: Coral · circle
	Vector3(30, 0, 24),   # Slot 2: Blue · diamond
	Vector3(0, 0, -28),   # Slot 3: Gold · triangle
	Vector3(0, 0, 28),    # Slot 4: Mint · square
	Vector3(30, 0, -24),  # Slot 5: Violet · star
	Vector3(-30, 0, 24),  # Slot 6: Pink · cross
]
# Each start faces its opening crate 10 m ahead.
const SPAWN_TARGETS := [
	Vector3(-20, 0, -24),
	Vector3(20, 0, 24),
	Vector3(0, 0, -18),
	Vector3(0, 0, 18),
	Vector3(20, 0, -24),
	Vector3(-20, 0, 24),
]
const CRATE_POINTS := [
	Vector3(0, 1.8, 0),
	Vector3(-20, 0, -24),
	Vector3(20, 0, 24),
	Vector3(0, 0, -18),
	Vector3(0, 0, 18),
	Vector3(20, 0, -24),
	Vector3(-20, 0, 24),
	Vector3(-18, 0, 0),
	Vector3(18, 0, 0),
]
const COVER_STACKS := [
	Vector3(-20, 0, -10),
	Vector3(-20, 0, 10),
	Vector3(20, 0, -10),
	Vector3(20, 0, 10),
]
var materials := {}
var crane_trolley := Node3D.new()
var tower_beacon_mat := StandardMaterial3D.new()
var anim_time := 0.0


static func spawn_yaw(slot: int) -> float:
	var idx := clampi(slot, 0, SPAWNS.size() - 1)
	var offset: Vector3 = SPAWN_TARGETS[idx] - SPAWNS[idx]
	return atan2(-offset.x, -offset.z)


static func facing_yaw(point: Vector3) -> float:
	for i in SPAWNS.size():
		if point.distance_squared_to(SPAWNS[i]) < 0.25:
			return spawn_yaw(i)
	return atan2(point.x, point.z)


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
	env.fog_density = 0.0026
	world.environment = env
	add_child(world)
	# 80 x 72 m asphalt roadbed.
	var road := _box(Vector3(0, -0.2, 0), Vector3(HALF_X * 2.0, 0.4, HALF_Z * 2.0), Color("52617a"), true)
	var pavement := ShaderMaterial.new()
	pavement.shader = preload("res://scenes/pavement.gdshader")
	road.material_override = pavement
	# Central loading bridge (16 x 16 m at +1.8 m).
	_box(Vector3(0, 0.9, 0), Vector3(16, 1.8, 16), Color("d78044"), true)
	# Four 8 m wide ramps along cardinal axes (radius 8 to 16 m).
	for i in 4:
		var yaw := i * PI / 2.0
		var forward := Vector3.BACK.rotated(Vector3.UP, yaw)
		var right := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		var slope := atan(1.8 / 8.0)
		var ramp := forward * 12.0 + Vector3.UP * 0.9
		var normal := Vector3.UP.rotated(Vector3.RIGHT, slope).rotated(Vector3.UP, yaw)
		_box(ramp - normal * 0.2, Vector3(8, 0.4, 8.2), Color("f6a64a"), true, yaw, slope)
		for line: float in [-2.0, 0.0, 2.0]:
			var mid := ramp + forward * line - Vector3.UP * line * 0.225
			for side in [-1, 1]:
				var stripe := _box(mid + right * side * 1.25 + normal * 0.015, Vector3(2.68, 0.025, 0.32), WHITE, false, yaw, slope)
				stripe.rotate_object_local(Vector3.UP, -side * 0.32)
		for side in [-1, 1]:
			_box(ramp + right * side * 3.72 + normal * 0.01, Vector3(0.25, 0.02, 8.1), WHITE, false, yaw, slope)
	# Perimeter bumper walls (rounded corners for smooth sliding).
	_box(Vector3(0, 1.75, -HALF_Z), Vector3(68, 3.5, 1), INK, true, 0)
	_box(Vector3(0, 1.75, HALF_Z), Vector3(68, 3.5, 1), INK, true, 0)
	_box(Vector3(-HALF_X, 1.75, 0), Vector3(60, 3.5, 1), INK, true, PI / 2.0)
	_box(Vector3(HALF_X, 1.75, 0), Vector3(60, 3.5, 1), INK, true, PI / 2.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var corner_pos := Vector3(sx * 37.0, 1.75, sz * 33.0)
			var corner_yaw := atan2(sx, sz)
			_box(corner_pos, Vector3(8.8, 3.5, 1), INK, true, corner_yaw)
			_box(corner_pos - Vector3(sx, 0, sz) * 0.38 - Vector3.UP * 0.25, Vector3(8.4, 0.4, 0.2), SUN, false, corner_yaw)
	# Hazard stripes along north/south walls.
	for sz in [-1.0, 1.0]:
		for x in range(-32, 33, 4):
			_box(Vector3(x, 1.65, sz * (HALF_Z - 0.54)), Vector3(3.9, 0.54, 0.1), WHITE if x % 8 else SUN)
			_box(Vector3(x, 0.012, sz * 24.0), Vector3(2, 0.02, 0.14), WHITE)
	# Hazard stripes along east/west walls.
	for sx in [-1.0, 1.0]:
		for z in range(-28, 29, 4):
			_box(Vector3(sx * (HALF_X - 0.54), 1.65, z), Vector3(0.1, 0.54, 3.9), WHITE if z % 8 else SUN)
	# Distant skyline blocks outside the playfield.
	for i in 4:
		var yaw := i * PI / 2.0
		var forward := Vector3.BACK.rotated(Vector3.UP, yaw)
		var right := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		var dist := 56.0 if i % 2 == 0 else 58.0
		for x in range(-32, 33, 8):
			var h := 5.0 + posmod(x * 5 + i * 7, 12)
			var block := forward * dist + right * x * 1.4
			_box(block + Vector3.UP * h / 2, Vector3(7, h, 7), [Color("7b9bb8"), Color("5f829f"), Color("adbdcd")][posmod(x + i, 3)], false, yaw)
			_box(block + Vector3.UP * h, Vector3(7.15, 0.5, 7.15), INK, false, yaw)
			_box(block - forward * 3.53 + Vector3.UP * (h - 1.25), Vector3(5.8, 0.75, 0.1), Color("354e67"), false, yaw)
	# Staggered freight container stacks at (+/-20, +/-10).
	for i in COVER_STACKS.size():
		var cover: Vector3 = COVER_STACKS[i]
		var east := cover.x > 0
		_box(cover + Vector3.UP * 1.5, Vector3(4, 3, 4), Color("176376"), true)
		var freight := MeshInstance3D.new()
		freight.mesh = preload("res://assets/models/freight.obj")
		freight.position = cover
		add_child(freight)
		var door_color := CYAN_DOOR if east else CORAL
		_box(cover + Vector3(0, 1.5, 2.04 if cover.z > 0 else -2.04), Vector3(3.4, 2.2, 0.08), door_color)
		for face in 4:
			var angle := face * PI / 2
			_sign("%s / 0%d" % ["E" if east else "W", i + 1], cover + Vector3.UP * 1.52 + Vector3.BACK.rotated(Vector3.UP, angle) * 2.18, angle, 0.005)
		for h in [0.22, 2.75]:
			_box(cover + Vector3.UP * h, Vector3(4.04, 0.33, 4.04), SUN)
	# Short opening-fire dividers blocking direct corner-to-corner shots (smooth box collider + GLB visual).
	var barrier_scene := preload("res://assets/models/barrier.glb")
	for divider: Vector3 in [Vector3(-7, 0, -24), Vector3(7, 0, 24)]:
		var visual := barrier_scene.instantiate() as Node3D
		visual.position = divider
		add_child(visual)
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.4, 2.2, 4.0)
		collision.shape = shape
		body.position = divider + Vector3.UP * 1.1
		body.add_child(collision)
		add_child(body)
	# Hidden upper ceiling barrier prevents rare blast launches from escaping above the walls.
	var ceiling := StaticBody3D.new()
	var ceil_shape := CollisionShape3D.new()
	var ceil_box := BoxShape3D.new()
	ceil_box.size = Vector3(HALF_X * 2.0 + 4.0, 1.0, HALF_Z * 2.0 + 4.0)
	ceil_shape.shape = ceil_box
	ceiling.position = Vector3(0, 12.5, 0)
	ceiling.add_child(ceil_shape)
	add_child(ceiling)
	# Four tangential boost strips in the east/west outer lanes (aligned along Z).
	var boost_mat := StandardMaterial3D.new()
	boost_mat.albedo_color = ICE
	boost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for pad: Vector3 in PADS:
		_box(pad + Vector3.UP * 0.02, Vector3(4, 0.03, 6), INK)
		for z in [-2, 0, 2]:
			for side in [-1, 1]:
				var chevron := _box(pad + Vector3(side * 0.8, 0.05, z), Vector3(1.95, 0.04, 0.6), ICE, false, side * 0.55)
				chevron.material_override = boost_mat
	# Markers for crates and starts.
	for point: Vector3 in CRATE_POINTS:
		_marker(point, "Crates")
	for point: Vector3 in SPAWNS:
		_marker(point, "Starts")
	# Crane silhouette on the north skyline with animated suspended cargo trolley.
	for x in [-18, 18]:
		_box(Vector3(x, 8, -41), Vector3(1.7, 16, 2), SUN)
	_box(Vector3(0, 16, -41), Vector3(51, 2, 2), SUN)
	crane_trolley.position = Vector3(6, 0, -41)
	add_child(crane_trolley)
	var cable := _box(Vector3(0, 12, 0), Vector3(0.2, 7, 0.2), INK)
	cable.reparent(crane_trolley, false)
	cable.position = Vector3(0, 12, 0)
	var cargo := _box(Vector3(0, 8, 0), Vector3(8, 3, 3), Color("eb6345"))
	cargo.reparent(crane_trolley, false)
	cargo.position = Vector3(0, 8, 0)
	var crane_sign := _sign("THOKOCAR", Vector3(0, 8, 1.55), 0, 0.014)
	crane_sign.reparent(crane_trolley, false)
	crane_sign.position = Vector3(0, 8, 1.55)
	_box(Vector3(0, 4.4, -36), Vector3(16, 2.8, 0.6), INK)
	_sign("DOCK SIX  /  SY", Vector3(0, 4.4, -35.63), 0, 0.019)
	for x in [-8, 8]:
		_box(Vector3(x, 4.4, -36), Vector3(0.4, 2.8, 0.64), SUN)
	# Striped water tower beyond the south wall + blinking aviation beacon.
	for x in [-3, 3]:
		for z in [40, 46]:
			_box(Vector3(x, 6, z), Vector3(0.6, 12, 0.6), INK)
	for i in 5:
		var tank := CylinderMesh.new()
		tank.top_radius = 5.0
		tank.bottom_radius = 5.0
		tank.height = 1.2
		tank.material = materials[WHITE if i % 2 else INK]
		var band := MeshInstance3D.new()
		band.mesh = tank
		band.position = Vector3(0, 12 + i * 1.2, 43)
		add_child(band)
	var beacon := MeshInstance3D.new()
	var b_sphere := SphereMesh.new()
	b_sphere.radius = 0.55
	b_sphere.height = 1.1
	tower_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tower_beacon_mat.albedo_color = Color("ff3b3b")
	b_sphere.material = tower_beacon_mat
	beacon.mesh = b_sphere
	beacon.position = Vector3(0, 18.8, 43)
	add_child(beacon)
	for i in 9:
		_box(Vector3(-20 + 5 * i, 16, -39.95), Vector3(2.5, 1.5, 0.15), INK)
	for x in [-18, 18]:
		for h in range(4, 15, 3):
			_box(Vector3(x, h, -41), Vector3(1.78, 0.6, 2.08), WHITE)


func _process(delta: float) -> void:
	if Preferences.low or Preferences.reduced:
		tower_beacon_mat.albedo_color = Color("ff3b3b")
		return
	anim_time += delta
	# Gentle cargo slide across the north gantry.
	crane_trolley.position.x = sin(anim_time * 0.22) * 11.0
	var pulse := 0.5 + 0.5 * sin(anim_time * 3.5)
	tower_beacon_mat.albedo_color = Color("6b1d24").lerp(Color("ff3b3b"), pulse)


func _marker(point: Vector3, group: String) -> void:
	var marker := Marker3D.new()
	add_child(marker)
	marker.position = point
	marker.add_to_group(group)


func _sign(title: String, point: Vector3, yaw: float, scale_px: float) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.position = point
	label.rotation.y = yaw
	label.font_size = 84
	label.pixel_size = scale_px
	label.outline_size = 4
	label.modulate = WHITE
	add_child(label)
	return label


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
	visual.rotation = Vector3(pitch, yaw, 0)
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
