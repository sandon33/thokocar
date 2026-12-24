extends Control

const Finish := preload("res://scenes/finish.gd")
const KART := preload("res://assets/models/kart.glb")
const LIME := Color("c2ff00")
var vehicle: Node3D
var paint := StandardMaterial3D.new()
var view := SubViewport.new()
var stage := SubViewportContainer.new()
var logo := FontVariation.new()
var section := "GARAGE":
	set(value):
		section = value
		queue_redraw()
var dragging := false
var resume_delay := 0.0
var elapsed := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	logo.base_font = ThemeDB.fallback_font
	logo.variation_embolden = 1.34
	logo.spacing_glyph = 1
	logo.variation_transform = Transform2D(Vector2(1,0.22),Vector2(0,1),Vector2.ZERO)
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
	Finish.trim(vehicle)
	var contact := Finish.puff(1.0,false)
	var shade := contact.material as StandardMaterial3D
	shade.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	shade.albedo_color = Color("01040ad9")
	contact.size = Vector2(1.2,1.35)
	for x: float in [-0.83,0.83]:
		for z: float in [-0.82,0.82]:
			var shadow := MeshInstance3D.new()
			shadow.mesh = contact
			shadow.rotation.x = -PI/2
			shadow.position = Vector3(x,0,z)
			vehicle.add_child(shadow)
	paint.roughness = 0.24
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.7
	paint.clearcoat_roughness = 0.19
	var studio := Environment.new()
	studio.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.ambient_light_color = Color("b5cdef")
	studio.ambient_light_energy = 0.27
	studio.background_mode = Environment.BG_COLOR
	studio.sky = Sky.new()
	studio.sky.sky_material = ProceduralSkyMaterial.new()
	studio.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	view.find_world_3d().environment = studio
	for part: MeshInstance3D in vehicle.find_children("*","MeshInstance3D",true,false):
		var mat := part.get_active_material(0)
		if mat and mat.resource_name == "Paint":
			part.material_override = paint
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.position = Vector3(-4.8,2.95,-6.1)
	camera.look_at(Vector3(0,0.87,0))
	camera.fov = 22
	for i in 3:
		var light := DirectionalLight3D.new()
		view.add_child(light)
		light.rotation = [Vector3(-0.88,2.6,0),Vector3(-0.32,-0.55,0),Vector3(-0.24,-2.1,0)][i]
		light.light_energy = [1.15,1.4,0.45][i]
		light.light_color = [Color("fff2dd"),Color("80eaff"),Color("becfff")][i]
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var width := minf(size.x*0.53,size.y*0.96)
	stage.size = Vector2(width,width*0.64)
	stage.position = Vector2(size.x*0.282,size.y*0.55) - stage.size*0.5
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	paint.albedo_color = Finish.lacquer(GameState.PAINT[GameState.paint])
	var quality := Viewport.MSAA_DISABLED if Preferences.low else Viewport.MSAA_4X
	if view.msaa_3d != quality:
		view.msaa_3d = quality
	resume_delay = maxf(0, resume_delay-delta)
	if not Preferences.reduced and not dragging and resume_delay == 0:
		elapsed = fposmod(elapsed+delta,12.0)
	vehicle.rotation.y = fposmod(elapsed * TAU / 12.0, TAU)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
		dragging = false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		dragging = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if dragging and not event.pressed:
			resume_delay = 2.0
		dragging = event.pressed and stage.get_global_rect().has_point(event.position)
	if dragging and event is InputEventMouseMotion:
		elapsed = fposmod(elapsed + event.relative.x * 12.0 / stage.size.x,12.0)


func _slash(x: float, y: float, width: float, height: float, skew: float, color: Color) -> void:
	draw_colored_polygon([Vector2(x,y),Vector2(x+width,y),Vector2(x+width-skew,y+height),Vector2(x-skew,y+height)],color)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cx := w*0.282
	var span := stage.size.x
	var ground := stage.position.y + stage.size.y*0.865
	draw_rect(Rect2(Vector2.ZERO,size),Color("060e19"))
	for i in 144:
		var tint := Color("07111e").lerp(Color("243e57"),sin(i*PI/144))
		_slash(0,h*i/144,w,h/144+1,0,tint)
	for i in 5:
		_slash(w*(0.22+i*0.21),0,w*0.12,h,h*0.62,Color("01091545"))
	_slash(w*0.21,0,64,ground,h*0.43,Color("a2fa0026"))
	_slash(w*0.6,0,16,h,h*0.62,Color("adff0044"))
	for row in 8:
		var t := row/8.0
		var y := lerpf(ground-62,h,t*t)
		var depth := lerpf(ground-62,h,pow(t+0.125,2))-y
		var pitch := 38+12*row
		for col in range(-ceili(cx/pitch),ceili((w-cx)/pitch)):
			if (row+col)%2 == 0:
				draw_colored_polygon([
					Vector2(cx+col*pitch,y),Vector2(cx+(col+1)*pitch,y),
					Vector2(cx+(col+1)*(pitch+12),y+depth),Vector2(cx+col*(pitch+12),y+depth)
				],Color("50739836"))
	draw_set_transform(Vector2(cx,ground),0,Vector2(1,0.22))
	for i in 3:
		draw_circle(Vector2(0,80-i*32),span*(0.455-0.012*i),[Color("040912"),Color("334761"),Color("101c30")][i],true,-1,true)
	draw_arc(Vector2.ZERO,span*0.41,0,TAU,144,Color("597597"),3,true)
	for i in 10:
		draw_arc(Vector2.ZERO,span*0.396,i*TAU/10,i*TAU/10+0.43,32,LIME,14,true)
	for i in 24:
		draw_circle(Vector2.ZERO,span*(0.36-i*0.009),Color(0,0,0,0.055))
	draw_set_transform(Vector2.ZERO)
	var font_size := int(minf(span*0.135,h*0.124))
	var title_width := logo.get_string_size("THOKOCAR",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var at := Vector2(cx-title_width/2+36,h*0.23)
	for i in 9:
		var row := floori(i/3.0)
		if i%2 == 0:
			_slash(at.x-78+i%3*19-row*7,at.y-54+row*18,19,18,7,LIME if i%3 == 2 else Color("99b4cc"))
	draw_string(logo,at+Vector2(0,6),"THOKOCAR",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("030a14"))
	draw_string(logo,at,"THOKO",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size)
	at.x += logo.get_string_size("THOKO",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	draw_string(logo,at,"CAR",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,LIME)
	draw_string(logo,Vector2(cx-span/2,h*0.282),"D O C K   S I X     /     K A R T   B A T T L E",HORIZONTAL_ALIGNMENT_CENTER,span,16,Color("e1edf8"))
	for i in 3:
		var x := cx+span*(i-1.5)*0.31
		_slash(x,h*0.9,span*0.29,42,20,Color("080f1fee"))
		_slash(x,h*0.9,6,42,20,LIME)
		draw_string(logo,Vector2(x-6,h*0.9+27),["2–6  DRIVERS","3  MINUTES","5  WEAPONS"][i],HORIZONTAL_ALIGNMENT_CENTER,span*0.29,16)
	draw_rect(Rect2(0,0,w,54),Color("07101df5"))
	_slash(24,10,6,34,12,LIME)
	draw_string(logo,Vector2(42,36),"THOKOCAR",HORIZONTAL_ALIGNMENT_LEFT,-1,25)
	_slash(234,9,136,36,14,LIME)
	draw_string(logo,Vector2(226,34),section,HORIZONTAL_ALIGNMENT_CENTER,136,17,Color("07101d"))
	draw_string(logo,Vector2(w-345,34),"DRAG KART TO ROTATE",HORIZONTAL_ALIGNMENT_RIGHT,310,15,Color("c5d7ed"))
