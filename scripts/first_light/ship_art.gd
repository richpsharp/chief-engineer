extends Node2D
## Top-down cutaway in ship coordinates. The reactor is recessed under a
## service grating, so the engineer can cross any bay layout.
const Core = preload("res://scripts/first_light/reactor.gd")
const TILE := 48
const BAY := Rect2(-192, -120, 384, 240)
const FLOOR := Rect2(-398, -120, 796, 240)
const INK := Color("08141f")
const STEEL := Color("476176")
const ICE := Color("b4cccf")
const MINT := Color("59f6cd")
const GOLD := Color("ffbc64")
const RED := Color("ff625b")
const BLUE := Color("5bcafa")
const LILAC := Color("b69cff")
const PALETTE := [ICE, MINT, GOLD, BLUE, LILAC, Color("ffdc62"), Color("ff9455"), Color("5ce3ff"), Color("ff976c")]
var core: Core
var engineer := preload("res://scripts/first_light/engineer.gd").new()
var preview: Core
var invalid := false
var moving_from := Core.NONE
var carried := Core.HAND
var clock := 0.0
var travel := 0.0
var hover := Vector2i(-1, -1)
var tool := Core.HAND
var stars := []


static func socket(point: Vector2) -> Vector2i:
	return Vector2i(((point - BAY.position) / TILE).floor())


static func center(p: Vector2i) -> Vector2:
	return BAY.position + (Vector2(p) + Vector2(0.5, 0.5)) * TILE


func _ready() -> void:
	add_child(engineer)
	var rng := RandomNumberGenerator.new()
	rng.seed = 494
	for i in 700:
		stars.append(Vector3(rng.randf_range(-850, 850), rng.randf_range(-520, 520), rng.randf_range(0.3, 1.8)))


func plate(points: Array, color: Color, border := INK, width := 2.0) -> void:
	var shape := PackedVector2Array()
	for i in range(0, points.size(), 2):
		shape.append(Vector2(points[i], points[i + 1]))
	draw_colored_polygon(shape, color)
	shape.append(shape[0])
	draw_polyline(shape, border, width, true)


func box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


func glow(p: Vector2, size: float, color: Color) -> void:
	for i in range(1, 6):
		draw_circle(p, size * i / 5.0, Color(color, 0.13 / i))
	draw_circle(p, size * 0.12, color)


func _draw() -> void:
	var live := core.passed or (core.running and core.output > 0)
	for s in stars:
		var x := wrapf(s.x - travel * s.z, -850, 850)
		draw_line(Vector2(x, s.y), Vector2(x + (6 if core.passed else 1) * s.z, s.y),
				Color(0.61, 0.79, 0.96, s.z * 0.42), s.z, true)
	# Mirrored wings, engine bells and armored bow.
	for side in [1, -1]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, side))
		_wing(_wing_power(live), side)
	draw_set_transform(Vector2.ZERO)
	_deck(live)
	_reactor(live)
	_highlight()
	if carried:
		var pos := engineer.position + Vector2(0,-51)
		draw_set_transform(pos,0,Vector2.ONE*0.55)
		icon(self,Vector2.ZERO,carried,false,0)
		draw_set_transform(Vector2.ZERO)


func _wing_power(live: bool) -> bool:
	return live


func _wing(live: bool, side: int) -> void:
	plate([-450,-2, 619,-2, 619,26, 560,90, 359,178, 182,183, 80,229,
			-187,243, -267,302, -468,302, -410,165, -456,131], Color("263c50"), STEEL, 4)
	plate([-386,135, 270,134, 30,224, -222,236, -327,272], Color("526c7d"))
	plate([-156,161, 145,161, 18,210, -163,220], INK)
	for i in 16:
		var x := -149 + i * 15
		draw_line(Vector2(x, 168), Vector2(x - 9, minf(211, 207 - x * 0.36)), STEEL, 7, true)
	plate([195,135, 405,104, 412,-2, 604,-2, 604,24, 546,79, 345,161, 186,166], Color("8fa9b5"))
	plate([426,3, 571,3, 538,44, 429,93], INK)
	for i in 4:
		var x := 439 + i * 29
		draw_line(Vector2(x, 10), Vector2(x, 78 - i * 13), MINT if live else Color("325471"), 21)
	plate([393,120, 467,85, 489,100, 412,134], GOLD)
	plate([-454,83, -420,101, -235,161, -288,219, -446,203], STEEL)
	# External twin drive pods with recessed fins and hot exhaust.
	if live:
		var strength := clampf(core.output / 24.0, 0, 1)
		var tip := -555 - (113 + sin(clock * 28 + side) * 8) * strength
		plate([-544,216, tip,246, -544,276], Color(BLUE, 0.25), Color(BLUE, 0.12))
		plate([-549,228, (tip - 550) / 2,246, -549,264], Color(MINT, 0.85), BLUE)
		glow(Vector2(-550,246), 72, BLUE)
	plate([-556,208, -466,217, -466,275, -556,284], Color("253948"))
	for i in 5:
		box(-552 + 9*i, 214 + i, 4, 64 - 2*i, STEEL)
	box(-557,216,5,60, MINT if live else STEEL)
	plate([-509,200, -453,182, -209,182, -123,223, -123,270, -218,310, -453,310,
			-509,292], Color("7895a5"), INK, 4)
	plate([-403,187, -240,187, -180,216, -198,291, -414,300], ICE)
	plate([-206,198, -131,228, -131,265, -211,299, -181,250], Color("3a5161"))
	plate([-498,209, -416,193, -433,297, -498,284], Color("2c414e"))
	for i in 6:
		box(-487, 217 + i*10, 43, 5, BLUE if live else STEEL)
	box(-385, 188, 17, 110, Color("d87938"))
	box(-361, 188, 6, 109, Color("d87938"))
	plate([-326,213, -249,213, -207,239, -207,255, -249,278, -326,278], STEEL)
	draw_circle(Vector2(-278,246), 27, INK)
	for i in 8:
		var angle: float = i * TAU / 8.0 + clock * (3 if live else 0.1)
		draw_arc(Vector2(-278,246), 18, angle, angle + 0.5, 8, STEEL, 10, true)
	draw_circle(Vector2(-278,246), 9, MINT if live else ICE)
	glow(Vector2(-436,306), 24, RED if side > 0 else MINT)
	# Stern and side rails.
	plate([-506,-2, -410,-2, -410,122, -475,122, -506,82], STEEL)
	for i in 7:
		box(-493, 5 + i*13, 63, 8, INK)
	plate([-428,115, 410,115, 378,150, -391,150], Color("829bad"))
	for i in 12:
		box(-375 + i*65, 125, 53, 14, Color("354957"))
		box(-370 + i*65, 129, 43, 4, MINT if live else STEEL)


func _deck(live: bool) -> void:
	box(-420,-125,840,250, INK)
	draw_rect(FLOOR, Color("1b3041"))
	for i in 17:
		draw_line(Vector2(-384 + i*48,-120), Vector2(-384 + i*48,120), INK, 1)
	for i in 6:
		box(-398, -120 + i*48, 796, 1, INK)
	for side in [-1, 1]:
		for i in 11:
			box(side*294 + i*16 - 87,-1,8,2,Color(ICE,0.35))
		for dir in [-1, 1]:
			var p := Vector2(side*303, dir*90)
			draw_rect(Rect2(p - Vector2(85,25), Vector2(170,50)), INK)
			for i in 4:
				var x := p.x - 78 + i*40
				box(x,p.y-20,35,40,STEEL)
				box(x+3,p.y-16,29,21,Color("112737"))
				for j in 3:
					box(x+7,p.y-12+j*5,16+j*2,2,MINT if live else ICE)
				box(x+4,p.y+10,6,4,GOLD)
	for x in [-405,405]:
		box(x-6,-115,12,230,STEEL)
		box(x-4,-27,8,54, MINT if live else GOLD)
	draw_string(ThemeDB.fallback_font, Vector2(-377,45), "F I N C H   /   0 7", 0,-1,14,Color(ICE,0.65))


func _reactor(live: bool) -> void:
	draw_rect(Rect2(center(core.bounds.position)-Vector2.ONE*TILE/2,Vector2(core.bounds.size)*TILE).grow(4), INK)
	var links := preview if preview != null else core
	for x in range(core.bounds.position.x,core.bounds.end.x):
		for y in Core.SIZE.y:
			var tile := Vector2i(x, y)
			var p := center(tile)
			var slot := Rect2(p - Vector2(23,23),Vector2(46,46))
			draw_rect(slot,_socket_color(tile))
			draw_circle(p, 3, STEEL)
			if tool == Core.VENT and y in [0, Core.SIZE.y-1] and not core.at(tile):
				draw_rect(slot.grow(-2), Color(LILAC,0.6),false,1)
			if links.at(tile):
				var hot := clampf((core.temperature(tile)-45)/55.0,0,1)
				draw_rect(slot, Color("102433").lerp(Color("ac3c2c"),hot))
				for d in Core.SIDES:
					var other: Vector2i = tile+d
					var tint := Color.TRANSPARENT
					if links.groups.has(tile) and links.groups.has(other):
						tint = BLUE.lerp(RED,hot)
					elif (links.active(tile) == Core.CELL and links.active(other) == Core.COIL) or (links.active(tile) == Core.COIL and links.active(other) == Core.CELL):
						tint = GOLD
					if tint.a > 0:
						var length := 24
						draw_line(p,p+Vector2(d)*length,INK,10)
						draw_line(p,p+Vector2(d)*length,tint,5)
						if live:
							draw_circle(p+Vector2(d)*fmod(clock*32,length),2,Color.WHITE)
				icon(self, p, links.at(tile), live, clock)
				if core.damage.has(tile):
					draw_polyline(PackedVector2Array([p+Vector2(-8,-20),p+Vector2(3,-6),
							p+Vector2(-6,4),p+Vector2(11,19)]), RED, 5, true)
					draw_rect(slot, RED, false, 2)
					glow(p+Vector2(13,-14),21+sin(clock*7)*7,RED)
				if hot > 0:
					draw_rect(slot,Color(RED,hot),false,3)
			if tile == moving_from:
				icon(self,p,core.at(tile),false,0)
				draw_rect(slot,Color(INK,0.73))
				draw_rect(slot,GOLD,false,1)


func _socket_color(_tile: Vector2i) -> Color:
	return Color("233746")


static func icon(canvas: CanvasItem, p: Vector2, kind: int, live: bool, time: float) -> void:
	var color: Color = PALETTE[kind]
	match kind:
		Core.CELL:
			canvas.draw_circle(p,19,INK)
			canvas.draw_arc(p,16,0,TAU,40,color,2,true)
			for i in 6:
				var a := i*PI/3 + (time if live else 0.0)
				canvas.draw_arc(p,11,a,a+0.72,9,color,5,true)
			canvas.draw_circle(p,6,Color.WHITE if live else color)
		Core.COIL:
			canvas.draw_rect(Rect2(p-Vector2(17,14),Vector2(34,28)),INK)
			for i in 5:
				canvas.draw_line(p+Vector2(-13+i*6,-12),p+Vector2(-11+i*6,12),color,4,true)
			canvas.draw_line(p+Vector2(-16,-6),p+Vector2(15,-6),Color.WHITE,1)
		Core.PIPE:
			canvas.draw_circle(p,11,INK)
			canvas.draw_circle(p,8,color)
			canvas.draw_circle(p,4,STEEL)
		Core.VENT:
			canvas.draw_rect(Rect2(p-Vector2(19,17),Vector2(38,34)),INK)
			for i in 6:
				canvas.draw_line(p+Vector2(-15+i*6,-13),p+Vector2(-15+i*6,13),color,3)
			canvas.draw_line(p+Vector2(-18,0),p+Vector2(18,0),ICE,4)
		Core.CABLE:
			canvas.draw_rect(Rect2(p-Vector2(10,10),Vector2(20,20)),INK)
			canvas.draw_rect(Rect2(p-Vector2(8,8),Vector2(16,16)),color,false,3)
			canvas.draw_circle(p,3,color)
		Core.INVERTER:
			canvas.draw_rect(Rect2(p-Vector2(17,17),Vector2(34,34)),INK)
			canvas.draw_rect(Rect2(p-Vector2(15,15),Vector2(30,30)),color,false,2)
			canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(3,-12),p+Vector2(-9,2),p+Vector2(-1,2),
					p+Vector2(-4,12),p+Vector2(9,-3),p+Vector2(1,-3)]),color)
		Core.RING:
			canvas.draw_rect(Rect2(p-Vector2(20,11),Vector2(40,22)),INK)
			canvas.draw_line(p-Vector2(20,0),p+Vector2(20,0),color if live else STEEL,7)
			for i in [-1,1]:
				canvas.draw_rect(Rect2(p+Vector2(8*i-4,-18),Vector2(8,36)),color)
				canvas.draw_rect(Rect2(p+Vector2(8*i-2,-12),Vector2(4,24)),INK)
			if live:
				canvas.draw_circle(p+Vector2(16-fmod(time*40,32),0),3,Color.WHITE)
		Core.BELL:
			canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(-19,-18),p+Vector2(9,-8),
					p+Vector2(9,8),p+Vector2(-19,18)]),color)
			canvas.draw_line(p+Vector2(-15,-13),p+Vector2(-15,13),INK,5)
			canvas.draw_rect(Rect2(p+Vector2(10,-11),Vector2(9,22)),ICE)
		Core.HAND:
			canvas.draw_line(p+Vector2(-10,10),p+Vector2(6,-6),color,6,true)
			canvas.draw_arc(p+Vector2(6,-6),7,0,PI*1.5,20,color,4,true)


func _highlight() -> void:
	if not core.bounds.has_point(hover):
		return
	var shown := preview if preview != null else core
	var kind := shown.active(hover)
	for tile in shown.parts:
		if tile == hover:
			continue
		var neighbor := Vector2i(tile - hover).length_squared() == 1
		var color := Color.TRANSPARENT
		if shown.groups.has(hover) and is_same(shown.groups[hover],shown.groups.get(tile)):
			color = BLUE
		if neighbor and ((kind == Core.CELL and shown.active(tile) == Core.COIL) or (kind == Core.COIL and shown.active(tile) == Core.CELL)):
			color = GOLD
		if color.a:
			draw_rect(Rect2(center(tile)-Vector2(21,21),Vector2(42,42)),Color(color,0.7),false,1.4)
	draw_rect(Rect2(center(hover)-Vector2(23,23),Vector2(46,46)), RED if invalid else Color.WHITE,false,2)
