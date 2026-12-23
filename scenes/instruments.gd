extends Control

const INK := Color("0b1a2ef5")
const LIME := Color("c5f34c")
const CYAN := Color("60eaff")
const LIGHT := Color("eefaff")
const ALERT := Color("ff775a")
var kart: CharacterBody3D
var weapon := ""
var standings: Array = []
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
	if hp <= 0 or kart.shield.visible:
		var msg := "SHIELD ACTIVE" if hp else "RESPAWN IN %d" % maxi(1,ceili((GameState.ticks-kart.revive_at)/60.0))
		draw_string(ThemeDB.fallback_font,Vector2(0,size.y-130),msg,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,CYAN)
	var origin := Vector2(30,65)
	if expanded:
		origin = size * 0.5 - Vector2(270,126)
		_plate(origin,540,64+standings.size()*46)
		_text(origin+Vector2(18,32),"DRIVER                                          KO         DEATHS",18,LIME)
	for i in standings.size():
		var row: Dictionary = standings[i]
		var base := origin+Vector2(0,46+i*46 if expanded else i*35)
		if not expanded:
			_plate(base,260,32)
		draw_rect(Rect2(base,Vector2(5,32)),GameState.PAINT[row.paint])
		_text(base+Vector2(14,23),"%d   %s" % [row.slot+1,row.name],16,LIGHT,320 if expanded else 181)
		_text(base+Vector2(362 if expanded else 201,23),str(row.kos) if expanded else "%d KO" % row.kos,16,LIME)
		if expanded:
			_text(base+Vector2(470,23),str(row.deaths),16)
