extends Node2D
## Longitudinal section. Geometry and hit areas are in drawing coordinates.
## The deck 03 tags address the same fittings as the local room.
const Refit = preload("res://scripts/derelict/refit.gd")
const Plant = preload("res://scripts/derelict/plant.gd")
const Room = preload("res://scripts/derelict/room.gd")
const BG := Color("071422")
const DEEP := Color("081828")
const SKIN := Color("12354b")
const RIB := Color("295370")
const LINE := Color("447997")
const CY := Color("8dc5da")
const HI := Color("d0e7e9")
const ICE := Color("55e4d4")
const GOLD := Color("ffbe6b")
const HOT := Color("fc7655")
const HULL_PATH := "res://assets/derelict/morrow.svg"
const LEVEL := [277,346,435,530,608]
const TITLES := ["Command","Habitation","Engineering","Services","Cargo"]
# Remote stations and local machinery share the same inspection cursor.
const ZONES := {
	"radio":[Rect2(623,245,122,62),0,"Comms"],
	"chart":[Rect2(747,245,110,62),0,"Navigation"],
	"bridge":[Rect2(899,245,170,62),0,"Bridge"],
	"aux":[Rect2(405,312,185,66),1,"Auxiliary bank"],
	"berth":[Rect2(592,312,264,66),1,"Crew quarters"],
	"air":[Rect2(900,312,270,66),1,"Life support"],
	"drive":[Rect2(116,380,257,109),2,"Main drive"],
	"desk":[Rect2(375,389,84,88),2,"Trial desk"],
	"bench":[Rect2(462,389,89,88),2,"Workshop"],
	"valve":[Rect2(552,389,61,88),2,"Valve"],
	"pot":[Rect2(614,389,52,88),2,"Housing"],
	"pump":[Rect2(667,389,84,88),2,"Pump"],
	"cooler":[Rect2(752,389,96,88),2,"Exchanger"],
	"board":[Rect2(901,389,97,88),2,"Breakers"],
	"spare":[Rect2(1001,389,119,88),2,"Salvage"],
	"lock":[Rect2(1122,389,168,88),2,"Airlock"],
	"radiator":[Rect2(345,495,282,68),3,"Radiator fins"],
	"return":[Rect2(629,495,226,68),3,"Coolant header"],
	"water":[Rect2(901,495,257,68),3,"Water stores"],
	"hold":[Rect2(535,572,321,68),4,"Freight hold"],
	"winch":[Rect2(900,572,134,68),4,"Mooring winch"]
}
var hull: Texture2D
var plant: Plant
var room: Room
var font := SystemFont.new()
var overlay := "general"
var editing := false
var cutting := false
var carry := -1
var pointer := Vector2.ZERO
var selected := ""
var hover := ""
var clock := 0.0
var reveal := false
var level := -1
var pan := Vector2.ZERO
var magnification := 1.0


func _ready() -> void:
	font.font_names = PackedStringArray(["Consolas","DejaVu Sans Mono","Courier New"])
	# Keep fine hull lines sharp when focusing a deck. Source checkout works
	# before the editor has imported the SVG.
	if FileAccess.file_exists(HULL_PATH):
		var drawing := Image.new()
		var err := drawing.load_svg_from_buffer(FileAccess.get_file_as_bytes(HULL_PATH),2.0)
		if err == OK:
			hull = ImageTexture.create_from_image(drawing)
	else:
		hull = load(HULL_PATH)


func reset_view() -> void:
	pan = Vector2.ZERO
	magnification = 1.0
	level = -1


func zoom_at(point: Vector2, amount: float) -> void:
	var old := magnification
	magnification = clampf(old*amount,1.0,3.8)
	pan += (point-Vector2(720,459))*(1/old-1/magnification)
	level = -1


func frame_deck(index: int) -> void:
	if level == index:
		reset_view()
		return
	level = index
	magnification = [2.35,1.57,1.18,1.5,2.18][index]
	pan = Vector2([844,785,708,758,790][index]-720,LEVEL[index]-459)


func update_view(delta: float) -> void:
	clock += delta
	var limit := Vector2(710,372)*(1-1/magnification)
	pan = pan.clamp(-limit,limit)
	var origin := Vector2(720,459)
	var f := 1-exp(-14*delta)
	scale = scale.lerp(Vector2.ONE*magnification,f)
	position = position.lerp(origin-(origin+pan)*magnification,f)
	queue_redraw()


func station(p: Vector2) -> String:
	for id in ZONES:
		if ZONES[id][0].has_point(p):
			return id
	return ""


func anchor(id: String) -> Vector2:
	return ZONES[id][0].get_center()


func _r(x: float,y: float,w: float,h: float,c: Color,edge := Color.TRANSPARENT) -> void:
	var rect := Rect2(x,y,w,h)
	if c.a > 0:
		draw_rect(rect,c)
	if edge.a > 0:
		draw_rect(rect,edge,false,1)


func _l(x: float,y: float,x2: float,y2: float,c := LINE,w := 1.0) -> void:
	draw_line(Vector2(x,y),Vector2(x2,y2),c,w,true)


func _p(coords: Array,c := SKIN,edge := CY,width := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in range(0,coords.size(),2):
		pts.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(pts,c)
	pts.append(pts[0])
	draw_polyline(pts,edge,width,true)


func _circle(x: float,y: float,r: float,c: Color,fill := false,w := 1.0) -> void:
	draw_circle(Vector2(x,y),r,c,fill,-1.0 if fill else w,true)


func _text(x: float,y: float,s: String,size := 13,c := CY) -> void:
	var density := ceili(scale.x)
	draw_set_transform(Vector2(x,y),0.0,Vector2.ONE/density)
	draw_string(font,Vector2.ZERO,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size*density,c)
	draw_set_transform(Vector2.ZERO)


func _slots(x: int,y: int,n: int,dx: int,w: int,h: int,c := LINE) -> void:
	for i in n:
		_r(x+i*dx,y,w,h,c)


func _draw() -> void:
	_r(-500,-500,2440,1900,BG)
	for x in range(0,1441,24):
		_l(x,0,x,900,Color(LINE,0.16 if x%120==0 else 0.065))
	for y in range(3,900,24):
		_l(0,y,1440,y,Color(LINE,0.16 if y%120==3 else 0.065))
	for i in 5:
		var y: int = LEVEL[i]
		draw_dashed_line(Vector2(0,y),Vector2(1440,y),Color(LINE,0.32),1,6)
	if hull:
		draw_texture_rect(hull,Rect2(0,0,1440,900),false)
	_text(465,314,"MR–38",14,HI)
	_dimensions()
	_interior()
	_fitout()
	_systems()
	_captions()
	_operator()
	if editing:
		_edit_marks()


func _dimensions() -> void:
	_l(111,733,1401,733,RIB)
	for x in [111,1401]:
		_l(x,720,x,745,LINE)
		_l(x-5,738,x+5,728,CY)
	for x in range(150,1399,40):
		_l(x,731,x,735,RIB)
	_r(659,718,195,30,BG)
	_text(676,738,"68.4 m    /    L.O.A.",14,CY)


func _seat(x: int,y: int) -> void:
	_l(x,y,x,y-13,CY,2)
	_l(x-7,y,x+5,y,LINE,2)
	_l(x-6,y-13,x+6,y-13,CY,3)
	_l(x-6,y-13,x-10,y-28,CY,3)


func _console(x: int,y: int,width: int,lit: bool) -> void:
	_p([x,y,x,y-31,x+width-9,y-31,x+width,y-19,x+width,y],SKIN,LINE)
	_r(x+4,y-27,width-15,11,DEEP,CY)
	_slots(x+7,y-24,mini(6,(width-16)/6),6,3,5,ICE if lit else RIB)
	_r(x+4,y-10,width-10,4,RIB)
	_r(x+width-12,y-12,5,4,GOLD)


func _tank(x: int,y: int,w: int,h: int,c: Color) -> void:
	var rect := Rect2(x,y,w,h)
	var shell := StyleBoxFlat.new()
	shell.bg_color = SKIN
	shell.border_color = c
	shell.set_border_width_all(1)
	shell.set_corner_radius_all(9)
	draw_style_box(shell,rect)
	for j in [y+8,y+h-9]:
		_l(x,j,x+w,j,c)
	_l(x+4,y+6,x+4,y+h-6,c)
	_r(x+w/2.0-5,y-3,10,4,c)


func _interior() -> void:
	var p := plant
	# Antenna relay room, chart projector and watch stations
	for i in 4:
		var x := 635+i*26
		_r(x,267,22,36,SKIN,LINE)
		for j in 4:
			_r(x+3,270+j*6,16,3,RIB)
			_r(x+3,270+j*6,3,2,ICE if (i+j)%3 else CY)
	_console(769,304,64,true)
	for i in 3:
		draw_arc(Vector2(797,275),9+7*i,PI,TAU,24,LINE,1,true)
	_l(797,276,797+19*cos(clock*0.76),276-absf(19*sin(clock*0.76)),ICE,1.6)
	for x in [926,974,1023]:
		_seat(x,304)
		_console(x+9,304,31,true)
	for x in [960,979,998,1017]:
		var y := 249 + maxi(0, x-974)/3
		_p([x,y,x+12,y+4,x+16,y+11,x+4,y+7],CY,CY)
	# Bus cells, sleeping berths, air handling
	for i in 6:
		var x := 435+i*24
		_tank(x,342,19,33,LINE)
		_r(x+7,353,5,12,ICE if p.main_bus else RIB)
	_l(445,338,570,338,LINE,2)
	for x in [923,945,967,989]:
		_tank(x,333,18,43,CY)
		_l(x+9,330,x+9,323,LINE)
	_l(932,323,1030,323,CY)
	for x in [1048,1096,1144]:
		_circle(x,354,21,LINE)
		for i in 6:
			var angle := TAU*i/6+clock*0.36
			_l(x,354,x+cos(angle)*16,354+sin(angle)*16,LINE,4)
		_circle(x,354,6,CY)
	# Engine deck
	_drive()
	_seat(393,480)
	_console(406,480,44,true)
	_r(468,452,74,5,CY)
	for x in [471,526]:
		_r(x,457,11,23,SKIN,LINE)
	_r(472,441,22,10,RIB,GOLD)
	_r(480,438,8,3,GOLD)
	_l(535,450,535,426,CY)
	_l(535,426,515,426,CY)
	_l(508,429,523,429,GOLD,3)
	# Wheel, brass service pot, pump and cooler
	_circle(582,447,18,GOLD)
	_circle(582,447,5,GOLD)
	for i in 6:
		var a := TAU*i/6+p.valve*0.37
		_l(582,447,582+cos(a)*17,447+sin(a)*17,GOLD)
	_tank(625,429,30,38,GOLD)
	_r(622,419 if p.lid else 427,36,4,GOLD)
	if p.basket:
		_slots(632,441,4,5,2,15,LINE)
	_r(677,461,67,6,RIB,LINE)
	_r(694,430,47,30,SKIN,CY)
	_slots(717,432,5,4,2,25,LINE)
	_circle(696,444,20,DEEP,true)
	_circle(696,444,20,CY)
	for i in 4:
		var a := TAU*i/4 + room.impeller
		_l(696,444,696+cos(a)*15,444+sin(a)*15,ICE if p.rpm else LINE,3)
	_circle(696,444,4,CY,true)
	_r(761,420,78,50,SKIN,CY)
	_slots(764,423,15,5,2,43,LINE)
	_circle(801,445,22,DEEP,true)
	_circle(801,445,22,CY)
	for i in 7:
		var a := room.rotor+i*TAU/7
		_l(801,445,801+cos(a)*17,445+sin(a)*17,LINE,5)
	_circle(801,445,4,HI,true)
	_r(914,420,67,56,SKIN,CY)
	for i in 3:
		var x := 921+i*19
		_r(x,426,14,40,DEEP,LINE)
		_r(x+3,430 if p.feeds[i] else 457,8,6,ICE if p.supplied(i) else GOLD)
	_r(1013,469,90,5,SKIN,LINE)
	if not p.layout.installed():
		_r(1019,435,81,30,RIB,LINE)
		_r(1013,447,90,5,CY)
		_slots(1031,430,8,8,4,41,LINE)
	# Forward docking lock
	_r(1138,415,127,61,SKIN,LINE)
	_circle(1203,445,27,CY)
	_circle(1203,445,22,LINE)
	for i in 6:
		var angle := TAU*i/6
		_l(1203,445,1203+cos(angle)*22,445+sin(angle)*22,LINE)
	_r(1150,428,11,34,RIB,CY)
	_r(1244,428,11,34,RIB,CY)
	# Heat rejection array and port-side tank gallery
	for i in 3:
		var x := 377+i*81
		_r(x,523,73,30,SKIN,LINE)
		_slots(x+4,526,11,6,2,24,ICE if p.radiator else LINE)
		if p.radiator:
			_l(x+2,562,x-10,611,CY,2)
			for j in 8:
				_l(x+10+j*8,562,x-2+j*8,608,ICE)
			_l(x-10,610,x+60,610,CY,2)
	for x in [648,696,744,792]:
		_tank(x,520,40,39,CY)
		_r(x+9,533,23,14,Color(ICE,0.23))
	for x in [935,983]:
		_circle(x,614,21,GOLD)
		_circle(x,614,14,LINE)
		_circle(x,614,6,GOLD)
	_l(935,593,983,593,GOLD)
	_l(935,635,983,635,GOLD)
	if not plant.off_dock:
		_l(1004,614,1070,614,GOLD,2)
		_l(1070,614,1114,674,GOLD,2)
		_r(1108,670,13,8,SKIN,GOLD)


func title(id: String) -> String:
	if id in Refit.BAYS:
		return plant.layout.title(id)
	if id=="spare" and plant.layout.installed():
		return "Empty rack"
	if id=="spare" and editing:
		return "48 V motor"
	return ZONES[id][2]


func _fitting(i: int, pos: Vector2) -> void:
	var x := int(pos.x)
	var y := int(pos.y)
	match Refit.KIND[i]:
		"bunk":
			for top in [y-35,y-11]:
				_r(x,top,62,11,SKIN,LINE)
				_r(x+4,top-3,15,5,CY)
				_l(x+23,top+3,x+54,top+3,LINE,2)
				_l(x+60,top-10,x+60,top+9,LINE)
			_l(x,y-43,x+62,y-43,ICE if plant.cabin_lights else RIB,2)
		"tank":
			_tank(x,y-37,57,37,LINE)
			_l(x+13,y-19,x+43,y-19,CY)
		"cargo":
			var h := 34 if i in [0,3,5] else 40
			_r(x,y-h,43,h,SKIN,LINE)
			_l(x+3,y-h+3,x+40,y-3,LINE)
			_l(x+40,y-h+3,x+3,y-3,LINE)
			_r(x+5,y-h+5,14,4,CY)
		"generator":
			var live := not plant.main_bus
			var tint := ICE if live else GOLD
			_r(x,y-5,93,5,RIB,tint)
			_r(x+4,y-35,33,30,SKIN,tint)
			_r(x+7,y-40,26,6,RIB,tint)
			_slots(x+8,y-30,4,7,3,18,tint)
			_r(x+37,y-26,53,18,SKIN,CY)
			_slots(x+64,y-29,5,5,2,24,CY)
			_circle(x+49,y-21,17,DEEP,true)
			_circle(x+49,y-21,17,tint)
			for j in 5:
				var a := TAU*j/5+(clock*5.0 if live else 0.0)
				_l(x+49,y-21,x+49+cos(a)*12,y-21+sin(a)*12,tint,3)
			_circle(x+49,y-21,3,HI,true)


func _fitout() -> void:
	var layout := plant.layout
	for i in layout.positions.size():
		var pos: Vector2 = layout.positions[i]
		if pos!=Vector2.ZERO:
			_fitting(i,pos)
	# A cut goes through the structural drawing. The lead is separate and can be rerouted.
	for p in layout.cuts:
		_r(p.x-12,p.y-3,24,10,DEEP)
		for side in [-1,1]:
			_r(p.x+side*12-1,p.y-3,3,11,GOLD)
			_l(p.x+side*9,p.y-3,p.x+side*6,p.y+7,GOLD)
	if layout.installed() and (overlay!="coolant" or editing):
		var origin: Vector2 = layout.positions[Refit.GEN]+Vector2(47,-38)
		var cut := layout.feed_opening()
		var path: Array
		if cut==Vector2.ZERO:
			path = [origin.x,origin.y,877,origin.y,877,408,914,408,914,420]
		else:
			var lead_y := cut.y-8 if cut.y>400 else cut.y+8
			var trunk := 896 if layout.room_for(Refit.GEN)=="water" else 846
			path = [origin.x,origin.y,cut.x,origin.y,cut.x,lead_y,trunk,lead_y,trunk,408,914,408,914,420]
		_run(path,GOLD,not plant.main_bus,36)
		if plant.main_bus:
			for j in range(2,path.size(),2):
				draw_dashed_line(Vector2(path[j-2],path[j-1]),Vector2(path[j],path[j+1]),GOLD,1.6,5)
		_circle(origin.x,origin.y,3,GOLD,true)


func _edit_marks() -> void:
	var layout := plant.layout
	if not cutting and not layout.installed():
		_rim("spare",GOLD if carry==Refit.GEN or station(pointer)=="spare" else CY,0.09)
	for bay in Refit.BAYS:
		var span: Rect2 = Refit.BAYS[bay]
		if cutting:
			var y: int = Refit.PLATES[bay]
			_r(span.position.x,y-7,span.size.x,16,Color(GOLD,0.15))
			draw_dashed_line(Vector2(span.position.x,y+2),Vector2(span.end.x,y+2),GOLD,2,6)
		else:
			var tint := ICE if span.has_point(pointer) else CY
			draw_rect(span,Color(tint,0.08))
			draw_rect(span,tint,false,1.4)
	if cutting:
		var cut := layout.plate_at(pointer)
		if cut!=Vector2.ZERO:
			_r(cut.x-12,cut.y-6,24,17,Color(ICE,0.32),ICE)
		return
	var over := layout.item_at(pointer)
	if carry>=0 or over>=0:
		var item := carry if carry>=0 else over
		if layout.positions[item]!=Vector2.ZERO:
			var source := layout.footprint(item,layout.positions[item]).grow(2)
			draw_rect(source,Color(GOLD,0.17))
			draw_rect(source,GOLD,false,1.8)
	if carry>=0 and layout.bay_at(pointer):
		var pos := layout.placement(carry,pointer)
		if pos!=Vector2.ZERO:
			_fitting(carry,pos)
			draw_rect(layout.footprint(carry,pos),Color(ICE,0.3))
			draw_rect(layout.footprint(carry,pos),ICE,false,1.8)
		else:
			draw_rect(Refit.BAYS[layout.bay_at(pointer)],Color(HOT,0.23))


func _drive() -> void:
	var t := plant.load
	var c := ICE if t > 0.01 else CY
	if room.thermal:
		c = ICE.lerp(HOT,clampf((plant.temp-21)/60.0,0,1))
	_p([114,378,211,401,239,401,239,468,211,468,114,490],SKIN,CY,2)
	_p([125,397,217,416,217,453,125,472],DEEP,LINE)
	for j in range(-3,4):
		_l(117,434+j*15,221,434+j*9,LINE)
		if t>0.01:
			_l(110,434+j*12,108-t*(80+8*sin(clock*22+j)),434+j*6,Color(c,t*0.7),2)
	_r(222,409,141,53,SKIN,CY)
	_r(134,427,250,14,Color(c,0.18),LINE)
	_l(120,434,370,434,c,3)
	for i in 7:
		var x := 215+i*21
		_r(x,397,12,73,RIB,c)
		_l(x+4,401,x+4,466,CY,2)
		_r(x-2,405,16,6,SKIN,CY)
		_r(x-2,455,16,6,SKIN,CY)
		if t>0:
			_r(x+1,423,10,22,Color(c,0.44+sin(clock*11+i)*0.37))
	_r(355,417,16,34,RIB,CY)
	_r(107,371,10,126,RIB,HI)
	_slots(146,379,7,10,6,6,LINE)
	_slots(146,483,7,10,6,6,LINE)

func _run(points: Array, hue: Color, active: bool, rate: float) -> void:
	var path := PackedVector2Array()
	for i in range(0,points.size(),2):
		path.append(Vector2(points[i],points[i+1]))
	draw_polyline(path,DEEP,6)
	draw_polyline(path,hue if active else RIB,2,true)
	if not active:
		return
	var start := 0.0
	for i in range(1,path.size()):
		var length := path[i].distance_to(path[i-1])
		var cursor := fposmod(clock*rate-start,30.0)
		while cursor<length:
			draw_circle(path[i-1].lerp(path[i],cursor/length),1.9,HI)
			cursor += 30
		start += length


func _systems() -> void:
	if overlay != "power":
		var color := ICE if overlay=="coolant" else Color(ICE,0.52)
		var live := plant.flow() > 0.05
		var speed := 10+plant.flow()*4
		_run([677,447,655,447],color,live,speed)
		_run([625,447,600,447],color,live,speed)
		_run([564,447,557,447,557,408,364,408,364,417],color,live,speed)
		_run([345,470,345,482,661,482,661,512,814,512,814,470],color,live,speed)
		_run([761,445,741,445],color,live,speed)
		_run([363,483,363,515,627,515,627,546,657,546],color,live and plant.radiator,speed)
	if overlay != "coolant":
		var color := GOLD if overlay=="power" else Color(GOLD,0.54)
		_run([574,355,582,355,582,374,946,374,946,421],color,plant.main_bus,40)
		for i in 3:
			var x: int = [304,704,800][i]
			var y: int = [397,428,420][i]
			var k := 382+i*5
			_run([927+19*i,420,927+19*i,k,x,k,x,y],color,plant.supplied(i),30)
	if room.thermal:
		for id in ["drive","pump","cooler","return"]:
			var ratio := (plant.temp-21)/77 if id=="drive" else (plant.return_temp-21)/38
			if id=="pump":
				ratio = plant.rpm*0.3
			_rim(id,ICE.lerp(HOT,clampf(ratio,0,1)),0.27)
	if level >= 0:
		for id in ZONES:
			if ZONES[id][1] != level:
				draw_rect(ZONES[id][0],Color(BG,0.52))


func _rim(id: String, color: Color, strength: float) -> void:
	var area: Rect2 = ZONES[id][0]
	draw_rect(area,Color(color,strength))
	draw_rect(area,color,false,1.2)


func _captions() -> void:
	for id in ZONES:
		var box: Rect2 = ZONES[id][0]
		var hot: bool = id==hover or id==room.target
		var pick: bool = id==selected
		if hot or pick:
			_rim(id,GOLD if hot else ICE,0.13)
		var caption := title(id).to_upper()
		var h := 12 if box.size.x < 80 else 14
		var on_deck: bool = level==ZONES[id][1]
		if level >= 0 and not (hot or pick or on_deck or reveal):
			continue
		var changed_room: bool = id in Refit.BAYS and title(id)!=ZONES[id][2]
		var refit_part: bool = editing and (id=="spare" or id in Refit.BAYS)
		if not (reveal or hot or pick or on_deck or refit_part or changed_room) and id in ["radio","air","chart","water","spare","berth","return"]:
			continue
		var width := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x
		var x := box.get_center().x-width/2
		var y := box.position.y+17
		if id=="bridge":
			x = 903
			y = 266
		if id=="drive":
			y = 367
		if id=="aux":
			y = 330
			x = 482
		if id=="winch":
			y = 586
		if id=="hold":
			y = 590
		if id=="radiator":
			y = 511
		if id=="desk" or id=="bench":
			y = 428
		if id=="valve" or id=="pot":
			h = 12
			y = 418
		_r(x-3,y-13,width+6,16,Color(DEEP,0.93))
		_text(x,y,caption,h,GOLD if hot else (ICE if pick else HI))
	if plant.probe:
		var p := anchor(plant.probe)
		_circle(p.x,p.y,13,DEEP,true)
		_circle(p.x,p.y,12,ICE)
		var a := PI+PI*plant.drop(plant.probe)/2.8
		_l(p.x,p.y,p.x+9*cos(a),p.y+9*sin(a),ICE,2)


func _row_position(x: float, anchors: Array) -> float:
	for i in range(1,anchors.size()):
		if x <= anchors[i][0]:
			return remap(x,anchors[i-1][0],anchors[i][0],anchors[i-1][1],anchors[i][1])
	return anchors.back()[1]


func _operator() -> void:
	# The room has two rows of equipment projected onto one deck in section.
	var p := room.person.position
	var back := _row_position(p.x,[[0,160],[136,244.5],[285,582.5],[314,640],[355,709],[397,800],[451,949.5],[480,990]])
	var front := _row_position(p.x,[[0,377],[83,417],[249,506.5],[413,1060.5],[480,1110]])
	var x := lerpf(back,front,smoothstep(136,186,p.y))
	var y := 469
	_circle(x,y,12,Color(GOLD,0.13),true)
	_circle(x,y,9+sin(clock*4),GOLD)
	_circle(x,y,4,GOLD,true)
