extends Control

const Yard := preload("res://scenes/switchyard.gd")
const INK := Color("07101de6")
const LIME := Color("baff03")
const CYAN := Color("60eaff")
const LIGHT := Color("eefaff")
const ALERT := Color("ff775a")
var plate_style := StyleBoxFlat.new()
var aiming := false
var target_hit := false
var path := PackedVector3Array()
var anchor := Vector2.ZERO
var pointer := Vector2.ZERO
var pull := Vector2.ZERO
var kart: CharacterBody3D
var weapon := ""
var ko_text := ""
var hit_marker := 0.0
var hit_is_ko := false
var damage_flash := 0.0
var damage_angle := 0.0
var standings: Array = []
var radar_karts: Array = []
var radar_crates: Array = []
var radar_mines: Array = []
var expanded := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _plate(pos: Vector2, width: float, height: float, tint: Color = INK, rim: Color = Color("70849b")) -> void:
	var box := plate_style
	box.bg_color = tint
	box.set_corner_radius_all(10)
	box.set_border_width_all(2)
	box.border_color = rim
	box.shadow_size = 4
	box.shadow_color = Color("03081755")
	draw_style_box(box,Rect2(pos,Vector2(width,height)))


func _meter(at: Vector2, width: float, height: float, tint: Color) -> void:
	if width <= 0:
		return
	draw_colored_polygon([at+Vector2(4,0),at+Vector2(width+4,0),at+Vector2(width,height),at+Vector2(0,height)],tint)


func _text(at: Vector2, value: String, pixels: int, color: Color = LIGHT, width: float = -1) -> void:
	var font := ThemeDB.fallback_font
	if width > 0 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > width:
		var short := value
		while not short.is_empty() and font.get_string_size(short+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > width:
			short = short.left(-1)
		value = short+"…"
	draw_string(font,at,value,HORIZONTAL_ALIGNMENT_LEFT,width,pixels,color)


func _draw() -> void:
	if not is_instance_valid(kart):
		return
	_draw_aim()
	var left := Vector2(30,size.y-111)
	var right := Vector2(size.x-350,left.y)
	_plate(left,278,83)
	var ramming: bool = kart.shield.visible and kart.turbo_until >= 0 and GameState.ticks > kart.turbo_until
	var accent := CYAN if kart.ammo or ramming else Color("ffbc14")
	_plate(right,320,83,INK,accent)
	var hp: int = kart.hp
	var health := ALERT if hp <= 40 else LIME
	# Non-flashing low-HP edge vignette for peripheral awareness without strobe discomfort.
	if hp > 0 and hp <= 30:
		var edge := Color(1.0, 0.35, 0.22, 0.22)
		var border := 16.0
		draw_rect(Rect2(0, 0, size.x, border), edge)
		draw_rect(Rect2(0, size.y - border, size.x, border), edge)
		draw_rect(Rect2(0, 0, border, size.y), edge)
		draw_rect(Rect2(size.x - border, 0, border, size.y), edge)
	# Center-screen hit-marker diamond on confirmed hit/KO.
	var center_pt := size * 0.5
	if hit_marker > 0.0:
		var a := clampf(hit_marker / 0.2, 0.0, 1.0)
		var hm_color := ALERT if hit_is_ko else LIME
		hm_color.a = a
		var r := 18.0 if hit_is_ko else 12.0
		var gap := 6.0
		for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			draw_line(center_pt + d * gap, center_pt + d * r, hm_color, 3.0, true)
	# Directional incoming-damage arc pointing toward the attacker.
	if damage_flash > 0.0 and hp > 0:
		var da := clampf(damage_flash / 0.38, 0.0, 1.0)
		var arc_color := Color(1.0, 0.42, 0.25, da * 0.85)
		var base_ang := damage_angle - PI * 0.5
		draw_arc(center_pt, 78.0, base_ang - 0.55, base_ang + 0.55, 18, arc_color, 6.0, true)
	_text(left+Vector2(18,31),"HULL   %03d" % hp,18,health)
	_text(left+Vector2(151,31),"%03d KM/H" % roundi(absf(kart.speed)*3.6),18)
	for i in 10:
		_meter(left+Vector2(18+i*24,45),21,17,Color("334a60"))
		_meter(left+Vector2(18+i*24,45),21*clampf((hp-i*10)/10.0,0,1),17,health)
	var center := Vector2(size.x*0.5-117,size.y-98)
	_plate(center,234,66)
	var boosting: bool = kart.boost > 0 or (kart.turbo_until >= 0 and GameState.ticks > kart.turbo_until)
	var title := "BOOST" if boosting else ("RELEASE" if kart.charge == 45 else "SHIFT    /    DRIFT")
	draw_string(ThemeDB.fallback_font,center+Vector2(0,27),title,HORIZONTAL_ALIGNMENT_CENTER,234,16,CYAN)
	for i in 9:
		_meter(center+Vector2(17+i*22,39),18,11,CYAN if boosting or kart.charge >= (i+1)*5 else Color("385063"))
	_text(right+Vector2(76,32),weapon,19,LIME if kart.ammo else LIGHT)
	var hint := "SPACE   /   FIRE"
	if kart.weapon in [0,3]:
		hint = "RELEASE   /   FIRE" if aiming else "DRAG   /   SPACE"
	_text(right+Vector2(76,61),hint if kart.ammo else ("RAM INTO RIVALS" if ramming else "DRIVE THROUGH GOLD"),14,accent)
	var p := right+Vector2(38,41)
	var color := Color("ffca59")
	if not kart.ammo and not ramming:
		draw_rect(Rect2(p-Vector2(17,17),Vector2(34,34)),color,false,4)
		_text(p+Vector2(-8,8),"»",25,color)
	else:
		match 4 if not kart.ammo else kart.weapon:
			0:
				draw_colored_polygon([p+Vector2(18,-19),p+Vector2(10,8),p+Vector2(-17,19),p+Vector2(-7,-6)],ALERT)
				draw_circle(p+Vector2(5,-4),5,LIGHT)
			1:
				for offset in [-12,0,12]:
					draw_line(p+Vector2(offset-6,16),p+Vector2(offset+6,-16),CYAN,6,true)
			2:
				draw_arc(p,16,0,TAU,32,color,5,true)
				draw_circle(p,8,ALERT)
			3:
				draw_circle(p,17,color)
				draw_circle(p+Vector2(-5,-5),6,LIGHT)
			4:
				draw_colored_polygon([p+Vector2(-18,-14),p+Vector2(0,-21),p+Vector2(18,-14),p+Vector2(15,5),p+Vector2(0,21),p+Vector2(-15,5)],CYAN)
	if hp <= 0:
		if not ko_text.is_empty():
			draw_string(ThemeDB.fallback_font,Vector2(0,size.y*0.42),ko_text,HORIZONTAL_ALIGNMENT_CENTER,size.x,26,ALERT)
		var msg := "RESPAWN IN %d" % maxi(1,ceili((GameState.ticks-kart.revive_at)/60.0))
		draw_string(ThemeDB.fallback_font,Vector2(0,size.y-136),msg,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,CYAN)
	elif kart.shield.visible:
		var is_turbo: bool = kart.turbo_until >= 0 and GameState.ticks > kart.turbo_until
		var rem: float = maxf(0.0, (GameState.ticks - (kart.turbo_until if is_turbo else kart.shield_until)) / 60.0)
		var badge := "◆ TURBO SHIELD  %.1fs" % rem if is_turbo else "○ SPAWN IMMUNE  %.1fs" % rem
		var tint := CYAN if is_turbo else Color("ffd264")
		var banner_width := 260.0
		var edge := Vector2((size.x-banner_width)*0.5,size.y-151)
		_plate(edge,banner_width,37,INK,tint)
		draw_string(ThemeDB.fallback_font,edge+Vector2(0,25),badge,HORIZONTAL_ALIGNMENT_CENTER,banner_width,18,tint)
	var origin := Vector2(30,65)
	if expanded:
		var total_h := 64 + standings.size() * 44
		origin = Vector2(size.x * 0.5 - 270, maxf(72.0, size.y * 0.5 - total_h * 0.5))
		_plate(origin,540,total_h)
		_text(origin+Vector2(18,32),"DRIVER                                          KO         DEATHS",18,LIME)
		var rank := 1
		for i in standings.size():
			var row: Dictionary = standings[i]
			if i > 0:
				var prev: Dictionary = standings[i - 1]
				if prev.kos != row.kos or prev.deaths != row.deaths:
					rank = i + 1
			var base := origin+Vector2(0,46+i*44)
			var shape: String = GameState.SLOT_SHAPES[clampi(row.slot, 0, GameState.SLOT_SHAPES.size() - 1)]
			draw_rect(Rect2(base,Vector2(5,32)),GameState.PAINT[clampi(row.paint, 0, GameState.PAINT.size() - 1)])
			_text(base+Vector2(14,23),"#%d%s %s P%d  %s" % [rank, " ★" if rank == 1 and row.kos > 0 else "", shape, row.slot+1, row.name],16,LIGHT,320)
			_text(base+Vector2(362,23),str(row.kos),16,LIME)
			_text(base+Vector2(470,23),str(row.deaths),16)
	else:
		# Compact HUD: show top 3 plus the local driver row if outside top 3 (no duplicates).
		var shown: Array = []
		var local_slot: int = GameState.roster[kart.driver_id].slot if GameState.roster.has(kart.driver_id) else -1
		var saw_local := false
		for i in mini(3, standings.size()):
			var row: Dictionary = standings[i]
			shown.append({"rank": i + 1, "row": row})
			if row.slot == local_slot:
				saw_local = true
		if not saw_local and local_slot >= 0:
			for i in range(3, standings.size()):
				var row: Dictionary = standings[i]
				if row.slot == local_slot:
					shown.append({"rank": i + 1, "row": row})
					break
		for i in shown.size():
			var entry: Dictionary = shown[i]
			var row: Dictionary = entry.row
			var base := origin+Vector2(0,i*35)
			var shape: String = GameState.SLOT_SHAPES[clampi(row.slot, 0, GameState.SLOT_SHAPES.size() - 1)]
			var team: Color = GameState.PAINT[row.paint]
			_plate(base,270,32,INK,team)
			draw_rect(Rect2(base,Vector2(5,32)),GameState.PAINT[clampi(row.paint, 0, GameState.PAINT.size() - 1)])
			_text(base+Vector2(14,23),"%d %s %s" % [entry.rank, shape, row.name],16,LIGHT,190)
			_text(base+Vector2(209,23),"%d KO" % row.kos,16,team)
	# Compact corner minimap above the bottom-left hull panel (Dock Six: 137.6 x 120 m).
	if not expanded and not radar_karts.is_empty():
		var map_size := Vector2(128, 115)
		var map_pos := Vector2(30, left.y - map_size.y - 12)
		_plate(map_pos, map_size.x, map_size.y, Color("081626d8"))
		var map_center := map_pos + map_size * 0.5
		var outline := PackedVector2Array()
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			var inset := Vector2(8,0) if corner.x != corner.y else Vector2(0,8)
			outline.append(map_center+corner*(map_size*0.5-Vector2(8,8)-inset))
			outline.append(map_center+corner*(map_size*0.5-Vector2(16,16)+inset))
		outline.append(outline[0])
		draw_polyline(outline,Color("879bb1"),1.5,true)
		var sx := (map_size.x - 16.0) / (2*Yard.HALF_X)
		var sz := (map_size.y - 16.0) / (2*Yard.HALF_Z)
		for side: int in [-1,1]:
			var road := map_center + Vector2(side*Yard.EXPRESS_X*sx,0)
			draw_rect(Rect2(road-Vector2(6*sx,38*sz),Vector2(12*sx,76*sz)),Color("405369"))
		for pad: Vector3 in Yard.PADS:
			var arrow := map_center+Vector2(pad.x*sx,pad.z*sz)
			var tip := Yard.pad_direction(pad).z*4
			draw_colored_polygon([arrow+Vector2(-2,0),arrow+Vector2(2,0),arrow+Vector2(0,tip)],CYAN)
		# Raised central deck (16 x 16 m)
		draw_rect(Rect2(map_center - Vector2(8.0 * sx, 8.0 * sz), Vector2(16.0 * sx, 16.0 * sz)), Color("36526d"))
		# Ready crates
		for c_pos: Vector3 in radar_crates:
			var cp := map_center + Vector2(c_pos.x * sx, c_pos.z * sz)
			draw_rect(Rect2(cp - Vector2(2, 2), Vector2(4, 4)), Color("ffd264"))
		# Armed mines
		for m_pos: Vector3 in radar_mines:
			var mp := map_center + Vector2(m_pos.x * sx, m_pos.z * sz)
			draw_circle(mp, 3.2, Color("ff3b4d"))
		# Live karts
		for k_info: Dictionary in radar_karts:
			var kp := map_center + Vector2(k_info.pos.x * sx, k_info.pos.z * sz)
			if k_info.local:
				draw_circle(kp, 4.5, LIGHT)
				var tip := kp + Vector2(-sin(k_info.yaw), -cos(k_info.yaw)) * 8.0
				draw_line(kp, tip, LIME, 2.5, true)
			else:
				draw_circle(kp, 3.5, k_info.color)

func _draw_aim() -> void:
	if path.is_empty() or kart.hp <= 0 or not kart.ammo or expanded:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var tint := ALERT if target_hit else (Color("ffce53") if path.size()>1 else CYAN)
	var inverse := get_global_transform_with_canvas().affine_inverse()
	for i in path.size():
		if camera.is_position_behind(path[i]):
			continue
		var p := inverse*camera.unproject_position(path[i])
		if i < path.size()-1:
			if i > 0:
				draw_circle(p,4,INK,true,-1,true)
				draw_circle(p,2.6,tint,true,-1,true)
			continue
		var radius := 15.0 if target_hit else 12.0
		draw_arc(p,radius,0,TAU,36,INK,5,true)
		draw_arc(p,radius,0,TAU,36,tint,2.4,true)
		for dir: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(p+dir*(radius-4),p+dir*(radius+6),tint,2,true)
		draw_circle(p,2.5,LIGHT)
	if aiming:
		var start := inverse*anchor
		draw_line(start,inverse*pointer,Color("ffffffaa"),2,true)
		draw_circle(inverse*pointer,5,tint)
		draw_circle(start,6,tint,false,2,true)
		var bar := Vector2(size.x/2-126,size.y-170)
		_plate(bar,252,52,INK,tint)
		var hint := "POWER  %d%%" % roundi(pull.y*100) if kart.weapon == 3 and pull.y > 0 else "PULL BACK TO AIM"
		_text(bar+Vector2(12,23),hint,15,tint)
		_text(bar+Vector2(154,23),"RMB cancel",14)
		draw_rect(Rect2(bar+Vector2(12,33),Vector2(228,7)),Color("35495c"))
		draw_rect(Rect2(bar+Vector2(12,33),Vector2(228*pull.y,7)),tint)
