extends RefCounted

static var radial: GradientTexture2D


static func lacquer(tint: Color) -> Color:
	return Color.from_hsv(tint.h,minf(0.95,tint.s*1.56),tint.v*0.96)


static func _make_texture() -> void:
	radial = GradientTexture2D.new()
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5,0.5)
	radial.fill_to = Vector2(1,0.5)
	radial.gradient = Gradient.new()
	radial.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.55),Color(1,1,1,0)])
	radial.gradient.offsets = PackedFloat32Array([0,0.4,1])


static func puff(diameter: float, luminous: bool) -> QuadMesh:
	if radial == null:
		_make_texture()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = radial
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	if luminous:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*diameter
	quad.material = mat
	return quad



static func trim(model: Node3D) -> StandardMaterial3D:
	var light := StandardMaterial3D.new()
	light.albedo_color = Color("5faeff")
	light.emission_enabled = true
	light.emission = Color("4abfff")
	light.emission_energy_multiplier = 1.7
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("121521")
	rubber.roughness = 0.48
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("465773")
	metal.roughness = 0.32
	metal.metallic = 0.46
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var mat := part.get_active_material(0)
		if not mat:
			continue
		match mat.resource_name:
			"Light":
				part.material_override = light
			"Rubber":
				part.material_override = rubber
			"Steel":
				part.material_override = metal
	return light
