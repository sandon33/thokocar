extends Control

const KART := preload("res://assets/models/kart.glb")
const LIME := Color("c5f34c")
var vehicle: Node3D
var paint := StandardMaterial3D.new()
var view := SubViewport.new()
var stage := SubViewportContainer.new()
var logo := FontVariation.new()
var elapsed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	logo.base_font = ThemeDB.fallback_font
	logo.variation_embolden = 1.45
	logo.variation_transform = Transform2D(Vector2(1,0.19),Vector2(0,1),Vector2.ZERO)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.add_child(view)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	stage.stretch = true
	stage.set_anchors_preset(PRESET_TOP_LEFT)
	vehicle = KART.instantiate()
	view.add_child(vehicle)
	paint.roughness = 0.29
	for part: MeshInstance3D in vehicle.find_children("*","MeshInstance3D",true,false):
		var mat := part.get_active_material(0)
		if mat and mat.resource_name == "Paint":
			part.material_override = paint
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.position = Vector3(-4.8,2.95,-6.1)
	camera.look_at(Vector3(0,0.87,0))
	camera.fov = 24
	for i in 3:
		var light := DirectionalLight3D.new()
		view.add_child(light)
		light.rotation = [Vector3(-0.88,2.6,0),Vector3(-0.32,-0.55,0),Vector3(-0.24,-2.1,0)][i]
		light.light_energy = [1.35,1.7,0.6][i]
		light.light_color = [Color("fff2dd"),Color("80eaff"),Color("becfff")][i]
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var width := minf(size.x*0.53,size.y*1.25)
	stage.size = Vector2(width,width*0.64)
	stage.position = Vector2(size.x*0.282,size.y*0.55) - stage.size*0.5
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	paint.albedo_color = GameState.PAINT[GameState.paint]
	view.msaa_3d = Viewport.MSAA_DISABLED if Preferences.low else Viewport.MSAA_4X
	if not Preferences.reduced:
		elapsed += delta
	vehicle.rotation.y = 0.10*sin(elapsed*0.85)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cx := w*0.282
	var span := stage.size.x
	draw_rect(Rect2(Vector2.ZERO,size),Color("091324"))
	for i in 96:
		var y := h*i/96.0
		var tint := Color("0b2038").lerp(Color("196079"),sin(i*PI/96))
		draw_colored_polygon([Vector2(0,y), Vector2(w*0.66-y*0.25,y), Vector2(w*0.66-(y+h/96)*0.25,y+h/96+1), Vector2(0,y+h/96+1)],tint)
	for i in 3:
		var x := w*0.59 - 64*i
		draw_colored_polygon([Vector2(x,0),Vector2(x+42,0),Vector2(x+42-h*0.55,h),Vector2(x-h*0.55,h)],Color(0.2,0.8,0.95,0.08))
	var ground := stage.position.y + stage.size.y*0.81
	draw_set_transform(Vector2(cx,ground),0,Vector2(1,0.21))
	draw_circle(Vector2.ZERO,span*0.45,Color("0d243b"))
	draw_arc(Vector2.ZERO,span*0.44,0,TAU,120,Color("4cbed2"),5,true)
	draw_arc(Vector2.ZERO,span*0.44,0.45,1.43,32,LIME,14,true)
	for i in 18:
		draw_circle(Vector2.ZERO,span*(0.35-i*0.009),Color(0,0,0,0.065))
	draw_set_transform(Vector2.ZERO)
	var font_size := int(minf(span*0.137,h*0.125))
	var title_width := logo.get_string_size("THOKOCAR",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var at := Vector2(cx-title_width/2,h*0.215)
	draw_string(logo,at+Vector2(0,6),"THOKOCAR",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("081527"))
	draw_string(logo,at,"THOKO",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("fff9e9"))
	at.x += logo.get_string_size("THOKO",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	draw_string(logo,at,"CAR",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,LIME)
	draw_string(ThemeDB.fallback_font,Vector2(cx-span/2,h*0.28),"S W I T C H Y A R D     /     K A R T   B A T T L E",HORIZONTAL_ALIGNMENT_CENTER,span,14,Color("aeeef4"))
	draw_string(logo,Vector2(cx-span/2,h*0.925),"2–6 DRIVERS     /     3 MINUTES     /     5 WEAPONS",HORIZONTAL_ALIGNMENT_CENTER,span,16,Color("d4edf6"))
