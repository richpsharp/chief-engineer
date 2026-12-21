extends "res://scripts/first_light/ship_art.gd"
const Drive = preload("res://scripts/first_thrust/drive.gd")
const COPPER := Color("ffad69")
const WIRE := Color("ffdf6a")
var route := []


func _ready() -> void:
	super._ready()
	engineer.bay_side = 380
	engineer.position = Vector2(23,64)
	engineer.stop()


func _wing_power(_live: bool) -> bool:
	# The auxiliary pods stay parked. Only fitted stern bells fire.
	return false


func _deck(live: bool) -> void:
	box(-410,-127,820,254,INK)
	var drive: Drive = core
	for p in drive.bells:
		var y := center(p).y
		box(-503,y-16,119,32,INK)
		box(-502,y-10,118,20,STEEL)
		for x in range(-495,-383,14):
			box(x,y-13,6,26,ICE)
		if live:
			box(-503,y-5,119,10,BLUE)
			var tip: float = -510-(70+24*drive.bells[p]+7*sin(clock*29))*drive.throttle
			plate([-503,y-15,tip,y,-503,y+15],Color(BLUE,0.5),Color(BLUE,0.7))
			plate([-503,y-8,(tip-503)*0.5,y,-503,y+8],MINT,Color.WHITE,1)
			glow(Vector2(-500,y),40,BLUE)
	_sign(-384,288,"01    DRIVE",COPPER)
	_sign(-96,96,"LINK",WIRE)
	_sign(0,384,"02    REACTOR",MINT)


func _sign(x: int, width: int, title: String, color: Color) -> void:
	box(x+1,-153,width-2,30,INK)
	box(x+1,-126,width-2,3,color)
	draw_string(ThemeDB.fallback_font,Vector2(x,-132),title,HORIZONTAL_ALIGNMENT_CENTER,width,15,color)


func _socket_color(tile: Vector2i) -> Color:
	if tile.x <= Drive.ENGINE_END:
		return Color("483434") if tile.x == Drive.STERN else Color("352e31")
	return Color("16383c") if tile.x >= Drive.REACTOR_START else Color("373932")


func _reactor(live: bool) -> void:
	super._reactor(live)
	var model: Drive = preview if preview else core
	for p in model.parts:
		var at := center(p)
		var kind := model.at(p)
		if kind == Core.CABLE:
			var color := WIRE if model.powered.has(p) else STEEL
			for d in Core.SIDES:
				var next: Vector2i = p+d
				if model.at(next) not in [Core.CABLE,Core.INVERTER,Core.COIL]:
					continue
				var length := 26 if model.at(next) == Core.CABLE else 34
				draw_line(at,at+Vector2(d)*length,INK,10)
				draw_line(at,at+Vector2(d)*length,color,5)
				if live and model.powered.has(p):
					draw_circle(at+Vector2(d)*fmod(clock*31,length),2,Color.WHITE)
			icon(self,at,kind,false,clock)
		if kind in [Core.COIL,Core.CABLE,Core.INVERTER]:
			draw_circle(at+Vector2(16,-16),4,INK)
			draw_circle(at+Vector2(16,-16),3,WIRE if model.powered.has(p) else STEEL)
		if kind == Core.RING:
			icon(self,at,kind,live and model.firing.has(p),clock)
			for d in Core.SIDES:
				if model.at(p+d) == Core.INVERTER:
					draw_line(at+Vector2(d)*14,at+Vector2(d)*32,COPPER,4)
		if model.firing.has(p) or model.bells.has(p):
			draw_line(at+Vector2(-14,20),at+Vector2(14,20),MINT,2)
	for p in route:
		draw_rect(Rect2(center(p)-Vector2(22,22),Vector2(44,44)),RED if invalid else WIRE,false,2)
		if not preview and not core.at(p):
			draw_circle(center(p),7,WIRE)
