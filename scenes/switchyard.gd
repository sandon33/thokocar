extends Node3D

const INK := Color("24334c")
const SUN := Color("ffae35")
const ICE := Color("46f6ff")
const WHITE := Color("fff7dc")
const CORAL := Color("e66f59")
const CYAN_DOOR := Color("2ea4be")
# Twice the previous 96 x 86 m footprint.
const HALF_X := 68.8
const HALF_Z := 60.0
const EXPRESS_X := 48.0
const EXPRESS_Y := 3.6
const PADS := [
	Vector3(-51, EXPRESS_Y, 0), Vector3(-45, EXPRESS_Y, 0),
	Vector3(45, EXPRESS_Y, 0), Vector3(51, EXPRESS_Y, 0),
]


static func pad_direction(pad: Vector3) -> Vector3:
	return Vector3.FORWARD if absf(pad.x) > EXPRESS_X else Vector3.BACK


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
	Vector3(-48, EXPRESS_Y, 14), Vector3(48, EXPRESS_Y, -14),
	Vector3(-48, EXPRESS_Y, -14), Vector3(48, EXPRESS_Y, 14),
	Vector3(0, 0, 46), Vector3(0, 0, -46),
]
const COVER_STACKS := [
	Vector3(-34,0,-13), Vector3(-34,0,13),
	Vector3(34,0,-13), Vector3(34,0,13),
	Vector3(-23,0,-40), Vector3(23,0,-40),
	Vector3(-23,0,40), Vector3(23,0,40),
]
var fence := ShaderMaterial.new()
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
	fence.shader = preload("res://scenes/fence.gdshader")
	var world := WorldEnvironment.new()
	world.name = "Rooftop"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://scenes/sunset.gdshader")
	sky.set_shader_parameter("panorama",preload("res://assets/qwantani_sunset_puresky_2k.hdr"))
	env.sky.sky_material = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.tonemap_exposure = 0.82
	env.glow_enabled = not Preferences.low
	env.glow_intensity = 0.38
	env.ssao_enabled = not Preferences.low
	env.ssao_radius = 1.1
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8ebff")
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_light_color = Color("f5c5bb")
	env.fog_density = 0.00085
	env.fog_sky_affect = 0.0
	world.environment = env
	add_child(world)
	# Asphalt roadbed.
	var road := _box(Vector3(0, -0.2, 0), Vector3(HALF_X * 2.0, 0.4, HALF_Z * 2.0), Color("52617a"), true)
	var pavement := ShaderMaterial.new()
	pavement.shader = preload("res://scenes/pavement.gdshader")
	pavement.set_shader_parameter("bounds",Vector2(HALF_X,HALF_Z))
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
	for x: float in [-EXPRESS_X, EXPRESS_X]:
		_side_road(x)
	# Perimeter bumper walls (rounded corners for smooth sliding).
	_box(Vector3(0, 1.75, -HALF_Z), Vector3(2*HALF_X-12, 3.5, 1), INK, true, 0)
	_box(Vector3(0, 1.75, HALF_Z), Vector3(2*HALF_X-12, 3.5, 1), INK, true, 0)
	_box(Vector3(-HALF_X, 1.75, 0), Vector3(2*HALF_Z-12, 3.5, 1), INK, true, PI / 2.0)
	_box(Vector3(HALF_X, 1.75, 0), Vector3(2*HALF_Z-12, 3.5, 1), INK, true, PI / 2.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var corner_pos := Vector3(sx * (HALF_X-3), 1.75, sz * (HALF_Z-3))
			var corner_yaw := atan2(sx, sz)
			_box(corner_pos, Vector3(8.8, 3.5, 1), INK, true, corner_yaw)
	# Hazard stripes along north/south walls.
	for sz in [-1.0, 1.0]:
		for x in range(-60, 61, 4):
			_box(Vector3(x, 0.012, sz * 48.0), Vector3(2, 0.02, 0.14), WHITE)
	# Two staggered rings leave a break in the skyline towards the sun.
	var facade := ShaderMaterial.new()
	facade.shader = preload("res://scenes/towers.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 613
	for i in 4:
		var yaw := i * PI / 2.0
		var forward := Vector3.BACK.rotated(Vector3.UP, yaw)
		var right := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		for layer in 2:
			var dist := HALF_X + 16.0 + layer * 42.0
			for j in range(-6,7):
				var block := forward * (dist+rng.randf_range(-4,5)) + right * j * dist/6.5
				var height := rng.randf_range(2,13) + layer*rng.randf_range(4,19)
				if layer == 0 and abs(j) == 3:
					height += 7.0
				if block.normalized().dot(Vector3(0.93,0,0.37)) > 0.975:
					height *= 0.3
				var width := rng.randf_range(6,9) + layer*4
				var tower := _box(block + Vector3.UP*(height*0.5-4),Vector3(width,height+8,width),INK)
				tower.material_override = facade
				tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if layer == 0:
					_box(block+Vector3.UP*height,Vector3(width+0.2,0.32,width+0.2),INK)
					_box(block+Vector3.UP*(height+0.6),Vector3(width*0.55,1.2,3),Color("545667"))
					if j % 3 == 0:
						_box(block+Vector3.UP*(height+2),Vector3(0.13,4,0.13),INK)
					if j % 2 == 0 and height > 6.0:
						var roof := block + Vector3.UP * height
						var cap := _box(roof+Vector3.UP*1.6,Vector3(width*.72,3.2,width*.7),INK)
						cap.material_override = facade
						_box(roof+Vector3.UP*3.3,Vector3(width*.76,.24,width*.74),INK)
						for side: int in [-1,1]:
							_box(roof+right*side*width*.22+Vector3.UP*3.9,Vector3(.85,1.2,.85),Color("545d69"))
					if i == 3 and abs(j) <= 4:
						var front := block-forward*(width*.5+.38)
						for level in range(2,int(height),4):
							_box(front+Vector3.UP*level,Vector3(3,.2,1.1),INK,false,yaw)
							_box(front+Vector3.UP*(level+.55),Vector3(3,.1,.12),INK,false,yaw)
							_box(front+right+Vector3.UP*(level+.25),Vector3(.12,.55,.12),INK)
	# Keep freight clear of the central deck and ramp entrances.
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
	boost_mat.emission_enabled = true
	boost_mat.emission = Color("29bfff")
	boost_mat.emission_energy_multiplier = 2.1
	boost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for pad: Vector3 in PADS:
		_box(pad + Vector3.UP * 0.02, Vector3(4, 0.03, 6), INK)
		for z in [-2, 0, 2]:
			for side in [-1, 1]:
				var chevron := _box(pad + Vector3(side * 0.8, 0.05, z), Vector3(1.95, 0.04, 0.6), ICE, false, side * pad_direction(pad).z * 0.55)
				chevron.material_override = boost_mat
	# Markers for crates and starts.
	for point: Vector3 in CRATE_POINTS:
		_marker(point, "Crates")
	for point: Vector3 in SPAWNS:
		_marker(point, "Starts")
	# Crane silhouette on the north skyline with animated suspended cargo trolley.
	for x in [-18, 18]:
		_box(Vector3(x, 8, -HALF_Z-5), Vector3(1.7, 16, 2), SUN)
	for y: float in [15.0,17.0]:
		_box(Vector3(0,y,-HALF_Z-5),Vector3(51,0.26,1.5),SUN)
	for i in 24:
		var beam := _box(Vector3((i-11.5)*2.1,16,-HALF_Z-5),Vector3(0.22,2.9,0.55),SUN)
		beam.rotation.z = 0.81 if i%2 else -0.81
	crane_trolley.position = Vector3(6, 0, -HALF_Z-5)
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
	_box(Vector3(0, 4.4, -HALF_Z), Vector3(16, 2.8, 0.6), INK)
	_sign("DOCK SIX", Vector3(0, 4.4, -HALF_Z+0.37), 0, 0.019)
	for x in [-8, 8]:
		_box(Vector3(x, 4.4, -HALF_Z), Vector3(0.4, 2.8, 0.64), SUN)
	# Striped water tower beyond the south wall + blinking aviation beacon.
	for x in [-3, 3]:
		for z in [HALF_Z+4, HALF_Z+10]:
			_box(Vector3(x, 6, z), Vector3(0.6, 12, 0.6), INK)
	# Brace the tank on all four sides, clear of the arena collision walls.
	var tower_base := Vector3(0,0,HALF_Z+7)
	for side in 4:
		var yaw := side*PI/2.0
		var outward := Vector3.BACK.rotated(Vector3.UP,yaw)
		for level in 2:
			var mid := tower_base + outward*3 + Vector3.UP*(3+6*level)
			var brace := _box(mid,Vector3(.24,8.48,.24),INK,false,yaw)
			brace.rotate_object_local(Vector3.FORWARD,PI/4 if level == 0 else -PI/4)
		_box(tower_base+outward*3+Vector3.UP*6,Vector3(6.2,.28,.28),INK,false,yaw)
	# Raised service catwalk and handrail.
	for i in 16:
		var angle := i*TAU/16
		var radial := Vector3.BACK.rotated(Vector3.UP,angle)
		_box(tower_base+radial*5.3+Vector3.UP*11.45,Vector3(2.2,.2,1.1),INK,false,angle)
		_box(tower_base+radial*5.75+Vector3.UP*12.4,Vector3(2.32,.09,.09),SUN,false,angle)
		_box(tower_base+radial*5.75+Vector3.UP*11.95,Vector3(.09,.95,.09),SUN)
	for i in 5:
		var tank := CylinderMesh.new()
		tank.top_radius = 5.0
		tank.bottom_radius = 5.0
		tank.height = 1.2
		tank.material = materials[WHITE if i % 2 else INK]
		var band := MeshInstance3D.new()
		band.mesh = tank
		band.position = Vector3(0, 12 + i * 1.2, HALF_Z+7)
		add_child(band)
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.bottom_radius = 5.2
	cone.top_radius = .46
	cone.height = 1.2
	cone.material = materials[INK]
	roof.mesh = cone
	roof.position = tower_base+Vector3.UP*18
	add_child(roof)
	var beacon := MeshInstance3D.new()
	var b_sphere := SphereMesh.new()
	b_sphere.radius = 0.55
	b_sphere.height = 1.1
	tower_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tower_beacon_mat.albedo_color = Color("ff3b3b")
	b_sphere.material = tower_beacon_mat
	beacon.mesh = b_sphere
	beacon.position = Vector3(0, 18.8, HALF_Z+7)
	add_child(beacon)
	for x in [-18, 18]:
		for h in range(4, 15, 3):
			_box(Vector3(x, h, -HALF_Z-5), Vector3(1.78, 0.6, 2.08), WHITE)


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
	if solid and size.y == 3.5 and size.z == 1:
		visual.material_override = fence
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



# Each two-lane road has a level 44 m crest and a 16 m approach at either end.
func _lane_arrows(center: Vector3, slope: float) -> void:
	var normal := Vector3.UP.rotated(Vector3.RIGHT,slope)
	for lane: float in [-3,3]:
		var direction := pad_direction(center+Vector3.RIGHT*lane)
		for arm: float in [-1,1]:
			var stripe := _box(center+Vector3.RIGHT*(lane+arm*0.7)+normal*0.032,
				Vector3(1.78,0.025,0.32),ICE,false,0,slope)
			stripe.rotate_object_local(Vector3.UP,arm*direction.z*0.56)


func _side_road(x: float) -> void:
	var crest := Vector3(x,EXPRESS_Y,0)
	_box(crest-Vector3.UP*EXPRESS_Y/2,Vector3(12,EXPRESS_Y,44),Color("394861"),true)
	for i in range(-20,21,4):
		_box(crest+Vector3(0,0.014,i),Vector3(0.16,0.02,2.2),WHITE)
	for z: float in [-18,18]:
		_lane_arrows(crest+Vector3.BACK*z,0)
	for edge: float in [-5.65,5.65]:
		_box(crest+Vector3(edge,0.018,0),Vector3(0.24,0.03,44),SUN)
		_box(crest+Vector3(edge*1.064,-0.52,0),Vector3(0.05,0.28,44),ICE)
	for end: float in [-1,1]:
		var slope := end*atan(EXPRESS_Y/16.0)
		var normal := Vector3.UP.rotated(Vector3.RIGHT,slope)
		var center := Vector3(x,EXPRESS_Y/2,end*30)
		var length := Vector2(16,EXPRESS_Y).length()
		for along: float in [-4.0,0.0,4.0]:
			_lane_arrows(center+Vector3.BACK.rotated(Vector3.RIGHT,slope)*along,slope)
		# Fill the underside so karts cannot enter the wedge from the side.
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for dx: float in [-6,6]:
			points.append(Vector3(dx,0,0))
			points.append(Vector3(dx,EXPRESS_Y,0))
			points.append(Vector3(dx,0,end*16))
		shape.points = points
		collider.shape = shape
		body.position = Vector3(x,0,end*22)
		body.add_child(collider)
		add_child(body)
		_box(center-normal*0.12,Vector3(12,0.24,length),Color("515f70"),false,0,slope)
		for dx: float in [-5.65,0,5.65]:
			_box(center+Vector3.RIGHT*dx+normal*0.02,Vector3(0.23,0.026,length),SUN if dx != 0 else WHITE,false,0,slope)
		for side: float in [-1,1]:
			var face := MeshInstance3D.new()
			var triangle := ImmediateMesh.new()
			triangle.surface_begin(Mesh.PRIMITIVE_TRIANGLES,materials[Color("394861")])
			for index in ([0,1,2] if side*end < 0 else [0,2,1]):
				triangle.surface_add_vertex(points[index+(3 if side > 0 else 0)])
			triangle.surface_end()
			face.mesh = triangle
			face.position = body.position
			add_child(face)
