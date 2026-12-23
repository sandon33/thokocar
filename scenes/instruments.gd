extends Control

const INK := Color("0b1a2ef5")
const LIME := Color("c5f34c")
const CYAN := Color("60eaff")
const LIGHT := Color("eefaff")
const ALERT := Color("ff775a")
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


func _plate(pos: Vector2, width: float, height: float, tint: Color = INK) -> void:
	var x := pos.x
	var y := pos.y
	draw_colored_polygon([pos,Vector2(x+width,y),Vector2(x+width,y+height-10),Vector2(x+width-10,y+height),Vector2(x,y+height)],tint)


func _text(at: Vector2, value: String, pixels: int, color: Color = LIGHT, width: float = -1) -> void:
	draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,width,pixels,color)


func _draw() -> void:
	if not is_instance_valid(kart):
		return
	var left := Vector2(30,size.y-111)
	var right := Vector2(size.x-350,left.y)
	_plate(left,278,83)
	_plate(right,320,83)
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
		draw_rect(Rect2(left+Vector2(18+i*24,45),Vector2(21,17)),Color("334a60"))
		draw_rect(Rect2(left+Vector2(18+i*24,45),Vector2(21*clampf((hp-i*10)/10.0,0,1),17)),health)
	var center := Vector2(size.x*0.5-117,size.y-98)
	_plate(center,234,66)
	var boosting: bool = kart.boost > 0 or (kart.turbo_until >= 0 and GameState.ticks > kart.turbo_until)
	var title := "BOOST" if boosting else ("RELEASE" if kart.charge == 45 else "SHIFT    /    DRIFT")
	draw_string(ThemeDB.fallback_font,center+Vector2(0,27),title,HORIZONTAL_ALIGNMENT_CENTER,234,16,CYAN)
	for i in 9:
		draw_rect(Rect2(center+Vector2(19+i*22,39),Vector2(18,9)),CYAN if boosting or kart.charge >= (i+1)*5 else Color("385063"))
	_text(right+Vector2(76,32),weapon,19,LIME if kart.ammo else LIGHT)
	_text(right+Vector2(76,61),"SPACE   /   FIRE" if kart.ammo else ("RAM INTO RIVALS" if kart.shield.visible and kart.turbo_until >= 0 and GameState.ticks > kart.turbo_until else "DRIVE THROUGH GOLD"),14,CYAN)
	var p := right+Vector2(38,41)
	var color := Color("ffca59")
	if not kart.ammo and not kart.shield.visible:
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
		draw_string(ThemeDB.fallback_font,Vector2(0,size.y-136),badge,HORIZONTAL_ALIGNMENT_CENTER,size.x,22,tint)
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
			_plate(base,270,32)
			draw_rect(Rect2(base,Vector2(5,32)),GameState.PAINT[clampi(row.paint, 0, GameState.PAINT.size() - 1)])
			_text(base+Vector2(14,23),"%d %s %s" % [entry.rank, shape, row.name],16,LIGHT,190)
			_text(base+Vector2(209,23),"%d KO" % row.kos,16,LIME)
	# Compact corner minimap above the bottom-left hull panel (Dock Six: 80 x 72 m).
	if not expanded and not radar_karts.is_empty():
		var map_size := Vector2(128, 115)
		var map_pos := Vector2(30, left.y - map_size.y - 12)
		_plate(map_pos, map_size.x, map_size.y, Color("081626d8"))
		var map_center := map_pos + map_size * 0.5
		var sx := (map_size.x - 16.0) / 80.0
		var sz := (map_size.y - 16.0) / 72.0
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
