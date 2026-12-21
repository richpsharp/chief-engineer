extends Node2D
const Plant = preload("res://scripts/derelict/plant.gd")
const Engineer = preload("res://scripts/derelict/mechanic.gd")
const ROOT := "res://assets/derelict/"
const SIZE := Vector2(480,258)
const INK := Color("0b1421")
const AMBER := Color("ffbd64")
const ICE := Color("70f5d6")
# Hit area, standing point, inspection focus and name in native pixels.
const SITES := {
	"desk":[Rect2(1,188,127,70),Vector2(83,186),Vector2(66,213),"Trial desk"],
	"drive":[Rect2(0,22,247,102),Vector2(136,136),Vector2(128,65),"Haldane Mk IV"],
	"valve":[Rect2(270,73,33,34),Vector2(285,135),Vector2(290,88),"Jacket valve"],
	"pot":[Rect2(303,75,26,42),Vector2(314,135),Vector2(314,98),"Brass housing"],
	"pump":[Rect2(330,74,81,45),Vector2(355,135),Vector2(351,91),"Circulation pump"],
	"cooler":[Rect2(336,9,87,65),Vector2(397,135),Vector2(380,39),"Heat exchanger"],
	"board":[Rect2(427,15,51,106),Vector2(451,135),Vector2(451,41),"Breaker cabinet"],
	"bench":[Rect2(174,197,140,61),Vector2(249,190),Vector2(252,215),"Workbench"],
	"spare":[Rect2(365,188,111,70),Vector2(413,189),Vector2(421,213),"Salvage cradle"]
}
var plant: Plant
var person := Engineer.new()
var lighting := ShaderMaterial.new()
var hover := ""
var selected := ""
var target := ""
var thermal := false
var clock := 0.0
var rotor := 0.0
var impeller := 0.0
var wheel := 0.0
var canvas := Node2D.new()
var sprites := {}
var mounts := {}


func _ready() -> void:
	mounts = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"layers.json"))
	for id in mounts.keys()+["engineer","industrial"]:
		var path: String = ROOT+id+".png"
		if FileAccess.file_exists(path):
			# Play from a clean checkout without an editor import first.
			var image := Image.new()
			image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
			sprites[id] = ImageTexture.create_from_image(image)
		else:
			sprites[id] = load(path)
	var pixels := SubViewport.new()
	pixels.size = Vector2i(SIZE)
	pixels.disable_3d = true
	pixels.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(pixels)
	canvas.texture_filter = TEXTURE_FILTER_NEAREST
	canvas.draw.connect(_paint)
	pixels.add_child(canvas)
	var plate := Sprite2D.new()
	plate.centered = false
	plate.texture = pixels.get_texture()
	plate.texture_filter = TEXTURE_FILTER_NEAREST
	lighting.shader = preload("res://scripts/derelict/room.gdshader")
	plate.material = lighting
	add_child(plate)
	add_child(person)


func site_at(point: Vector2) -> String:
	for key in SITES:
		if SITES[key][0].has_point(point):
			return key
	return ""


func aim(site: String) -> Vector2:
	return SITES[site][2]


func walk(point: Vector2) -> void:
	target = ""
	selected = ""
	person.walk_to(point)


func visit(site: String) -> void:
	selected = ""
	target = site
	person.walk_to(SITES[site][1])


func move(delta: float, steer: Vector2) -> void:
	if steer != Vector2.ZERO:
		selected = ""
		target = ""
		person.destination = person.position
	person.advance(delta*0.71,steer)
	if target and person.position.distance_to(person.destination) < 0.1:
		selected = target
		target = ""
		person.facing = person.position.direction_to(aim(selected))


func refresh(delta: float) -> void:
	clock += delta
	rotor = fmod(rotor+delta*plant.fan*4.4,TAU)
	impeller = fmod(impeller+delta*plant.rpm*7.0,TAU)
	wheel = move_toward(wheel,2-plant.valve,delta*2.3)
	lighting.set_shader_parameter("clock",clock)
	lighting.set_shader_parameter("power",plant.load)
	lighting.set_shader_parameter("heat",(plant.temp-Plant.AMBIENT)/78.0)
	lighting.set_shader_parameter("water",(plant.return_temp-Plant.AMBIENT)/38.0)
	lighting.set_shader_parameter("pump",plant.rpm)
	lighting.set_shader_parameter("boots",person.position)
	lighting.set_shader_parameter("thermal",thermal)
	lighting.set_shader_parameter("flying",plant.off_dock)
	canvas.queue_redraw()


func _layer(id: String, shift := Vector2.ZERO) -> void:
	var m: Array = mounts[id]
	canvas.draw_texture_rect(sprites[id],Rect2(Vector2(m[0],m[1])+shift,Vector2(m[2],m[3])),false)


func _tile(x: int,y: int,u: int,v: int,shade := Color.WHITE) -> void:
	canvas.draw_texture_rect_region(sprites.industrial,Rect2(x,y,18,18),Rect2(18*u,18*v,18,18),shade)


func _rect(x: int,y: int,w: int,h: int,c: Color) -> void:
	canvas.draw_rect(Rect2(x,y,w,h),c)


func _paint() -> void:
	_layer("deck")
	# Selected Kenney CC0 atlas cells are tinted at draw time.
	var steel := Color("8aa4ad")
	for i in 4:
		_tile(252+i*18,0,5,0,Color("b67765"))
	for x in [0,245,413]:
		for y in [14,32,50,68,86]:
			_tile(x,y,4 if x == 413 else 5,3,steel)
	for i in 5:
		_tile(327+i*18,100,13 if i%2 else 14,6,steel)
	for i in 3:
		_tile(333+i*18,192,12,6,steel)
	_tile(291,58,8,2,Color("f1c988"))
	_tile(431,114,9,2)
	_tile(449,114,10,2)
	_layer("pipework")
	_layer("drive",Vector2(0,-1) if plant.load > 0.6 and sin(clock*38)>0.87 else Vector2.ZERO)
	for key in ["cooler","valve","pot","pump","board","desk","bench","spare"]:
		if key=="spare" and plant.layout.installed():
			continue
		_layer(key)
	_mechanisms()
	_engineer()
	for id in [target,selected,hover]:
		if not id:
			continue
		var p := aim(id)
		var color := ICE if id == selected else AMBER
		for x in [-1,1]:
			for y in [-1,1]:
				_rect(p.x+10*x,p.y+10*y-(3 if y>0 else 0),1,4,color)
				_rect(p.x+10*x-(3 if x>0 else 0),p.y+10*y,4,1,color)


func _mechanisms() -> void:
	var hub := Vector2(379,41)
	for i in 7:
		var blade := PackedVector2Array()
		for p in [Vector2(3,-1),Vector2(21,-10),Vector2(26,-3),Vector2(22,3),Vector2(16,4),Vector2(4,3)]:
			blade.append((hub+p.rotated(rotor+i*TAU/7)).round())
		canvas.draw_colored_polygon(blade,Color("607580"))
	canvas.draw_circle(hub,6,INK)
	canvas.draw_circle(hub,4,Color("8b9383"))
	for y in range(-24,25,5):
		var x := floori(sqrt(27*27-y*y))
		_rect(379-x,41+y,2*x,1,INK)
	for i in 3:
		_rect(438+i*10,37 if plant.feeds[i] else 48,6,4,Color("cec4a1"))
		_rect(439+i*10,28,4,2,ICE if plant.supplied(i) else INK)
	var needle := Vector2.from_angle(PI/2+wheel*PI/2)*10
	_rect(289+needle.x,87+needle.y,3,3,AMBER)
	if plant.lid:
		_rect(305,85,18,5,INK)
		if plant.basket:
			_rect(308,87,12,2,Color("885238") if plant.dirty else Color("d6decc"))
		_rect(320,113,13,3,AMBER)
	if not plant.basket:
		for i in 6:
			_rect(222+i*2,210,1,11,Color("563a2d") if plant.dirty else Color("cfdee0"))
	if plant.motor:
		_rect(361,79,25,25,Color("d46e31",0.72))
		if not plant.layout.installed():
			_rect(401,200,40,32,Color("1d6567",0.74))
	if plant.supplied(1):
		_rect(371,75,4,2,ICE)
	var phase := Vector2.from_angle(impeller)
	canvas.draw_line(Vector2(349,91),Vector2(349,91)+phase*5,ICE,1)
	if plant.chatter()>0.28 and sin(clock*18)>0.4:
		_rect(359,68,1,4,AMBER)
		_rect(362,69,1,3,AMBER)
	for x in [39,168]:
		_rect(x,39,2,42,Color(ICE,plant.load*0.87))
	for i in 24:
		_rect(21+i,215+roundi(6*plant.load*sin(clock*9+i*0.68)),1,1,ICE)
	_rect(97,226-plant.order*5,14,3,Color("ed7e40"))
	if plant.trip:
		_rect(74,213,4,4,Color("ff7646"))
	if plant.probe:
		var g := aim(plant.probe)+Vector2(10,5)
		canvas.draw_circle(g,7,INK)
		canvas.draw_circle(g,5,Color("e8d8a9"))
		var direction := Vector2.from_angle(-2.9+minf(1,plant.drop(plant.probe)/2.8)*2.7)
		canvas.draw_line(g,g+direction*5,Color("913825"),1)


func _engineer() -> void:
	var p := person.position.round()
	canvas.draw_ellipse(p,11,3,Color(INK,0.66))
	var flip := -1.0 if person.facing.x < -0.2 else 1.0
	canvas.draw_set_transform(p,0,Vector2(flip,1))
	canvas.draw_texture_rect_region(sprites.engineer,Rect2(-11,-34,24,36),Rect2(person.pose()*24,0,24,36))
	if person.busy:
		for i in 3:
			_rect(11+int(clock*36+i*2)%6,-10-int(clock*29+i*4)%7,1,1,AMBER)
	canvas.draw_set_transform(Vector2.ZERO)

