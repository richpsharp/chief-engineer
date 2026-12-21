extends Node2D
## Symbols and drafting tools shared by the two projections.
const Ship = preload("res://scripts/yard/ship.gd")
const ServiceStatus = preload("res://scripts/yard/service_status.gd")
const Hull = Ship.Hull
const PlacementGrid = preload("res://scripts/yard/placement_grid.gd")
const Sockets = Ship.Sockets
const KIT = Hull.KIT
const BG := Color("071522")
const DARK := Color("081828")
const PLATE := Color("133447")
const RIB := Color("2a5269")
const STEEL := Color("588ba5")
const ICE := Color("a8d5e5")
const LIVE := Color("64ead4")
const GOLD := Color("ffc16c")
const HOT := Color("ff8264")
const PALE := Color("d4e9ee")
const VIOLET := Color("c1a9ff")
const HYDROGEN := Color("ff98c4")
var yard
var font := SystemFont.new()


func _ready() -> void:
	font.font_names = PackedStringArray(["Consolas","DejaVu Sans Mono","Courier New"])


func line(x:float,y:float,u:float,v:float,c:Color,w:=1.0) -> void:
	draw_line(Vector2(x,y),Vector2(u,v),c,w,true)


func box(x:float,y:float,w:float,h:float,c:Color,edge:=Color.TRANSPARENT) -> void:
	var rect := Rect2(x,y,w,h)
	if c.a:
		draw_rect(rect,c)
	if edge.a:
		draw_rect(rect,edge,false,1)


func circle(x:float,y:float,r:float,c:Color,fill:=false,w:=1.0) -> void:
	draw_circle(Vector2(x,y),r,c,fill,-1.0 if fill else w,true)


func poly(coords:Array,fill:Color,edge:Color) -> void:
	var path := PackedVector2Array()
	for i in range(0,coords.size(),2):
		path.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(path,fill)
	path.append(path[0])
	draw_polyline(path,edge,1.35,true)


func mark(x:float,y:float,s:String,c:=ICE,sz:=13,centered:=false) -> void:
	var w := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	if centered:
		x -= w/2
	draw_string(font,Vector2(roundf(x),roundf(y)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)


func heat_color(p: Dictionary) -> Color:
	if p.trip or p.temp>=Ship.GUARD_TEMP:
		return HOT
	if p.temp>=yard.WARM_TEMP:
		return GOLD
	return Color("74beee").lerp(LIVE,clampf((p.temp-Ship.AMBIENT)/(yard.WARM_TEMP-Ship.AMBIENT),0,1))


# Both views share a fixed-size badge. The arrow shows the live slope,
# independent of temperature, so a cooling cutout still reads as tripped.
func heat_mark(p: Dictionary,area: Rect2,scale: Vector2,highlight: bool) -> void:
	if not Ship.KIT[p.kind].has("heat"):
		draw_rect(area,Color(DARK,0.58 if not highlight else 0.12))
		return
	var tint := heat_color(p)
	draw_rect(area,Color(tint,0.32))
	draw_rect(area,tint,false,2.5)
	if highlight:
		draw_rect(area.grow(3),PALE,false,1.8)
	draw_set_transform(area.get_center(),0,Vector2.ONE/scale)
	var w := 46 if p.trip else 40
	box(-w*0.5,-10,w,20,DARK,tint)
	if p.trip:
		mark(0,4,"TRIP",tint,13,true)
	else:
		mark(-5,4,"%d°" % floori(p.temp),tint,13,true)
		if absf(p.rate)<0.005:
			line(8,0,15,0,tint,2)
		else:
			var y := -5 if p.rate>0 else 5
			line(11,-y,11,y,tint,1.8)
			line(7,0,11,y,tint,1.8)
			line(15,0,11,y,tint,1.8)
	draw_set_transform(Vector2.ZERO)


func reactor_color(kind: String) -> Color:
	match kind:
		"injector": return GOLD
		"field": return VIOLET
		"pickup": return LIVE
	return PALE


func socket_color(key: String) -> Color:
	match Sockets.base(key):
		"fuel_in","fuel_out": return Color("ff9761")
		"plasma_in","plasma_out": return Color("76c9ff")
	return service_color(Sockets.service(key))


# Only a physical conflict paints a run red. Keep the service colour
# and break the stroke for an intact route awaiting service.
func service_stroke(s: Ship,id: int,port: String,path: PackedVector2Array,ink: Color,width: float) -> bool:
	var stop := ServiceStatus.trace(s,id,port)
	if stop:
		if ServiceStatus.blocks_leg(stop,id,port):
			draw_polyline(path,Color(HOT,ink.a),width,true)
		else:
			for i in range(1,path.size()):
				draw_dashed_line(path[i-1],path[i],ink,width,8,true,true)
		return false
	draw_polyline(path,ink,width,true)
	return true


func route_color(s: Ship,id: int,port: String) -> Color:
	var run: Dictionary = s.routes[id][port]
	return HOT if run.get("blocked",false) else socket_color(run.from_socket)


func service_marker(s: Ship,deck := -1) -> void:
	var pick: Dictionary = yard.line_hover if yard.line_hover else yard.occupied
	if yard.draft:
		pick = {"id":yard.draft.origin,"port":yard.draft.port}
	elif not pick and yard.on_socket() and not yard.tool:
		pick = s.attached(yard.hover,yard.hover_key)
	elif not pick and yard.layer in ["loop","reactor"] and not yard.tool and yard.selected and not yard.selecting():
		pick = {"id":yard.selected,"port":yard.layer}
	if not pick or not s.parts.has(pick.id):
		return
	var stop := ServiceStatus.trace(s,pick.id,pick.port)
	if not stop or stop.blocked or (deck>=0 and stop.row!=deck):
		return
	if stop.state in ["cold","starting"]:
		var centre: Vector2 = yard.plan_screen(s.footprint(stop.id).get_center()) if deck>=0 else s.position(stop.id)
		var caption := "COLD" if stop.state=="cold" else "%.1fs" % s.parts[stop.id].start_left
		var tint := ICE if stop.state=="cold" else GOLD
		box(centre.x-23,centre.y-10,46,20,DARK,tint)
		mark(centre.x,centre.y+5,caption,tint,14,true)
		return
	var at: Vector2 = yard.plan_socket(s,stop.id,stop.key) if deck>=0 else s.socket(stop.id,stop.key)
	if yard.draft or not yard.socket_visible(stop.id,stop.key):
		port_mark(s,stop.id,stop.key,at,deck>=0)
	var radius := 15.0 if deck>=0 else 14.0
	circle(at.x,at.y,radius,DARK,false,5)
	circle(at.x,at.y,radius,GOLD,false,2)
	var badge := at+Vector2(12,-12)
	circle(badge.x,badge.y,10,DARK,true)
	circle(badge.x,badge.y,8,GOLD,true)
	mark(badge.x,badge.y+5,"!",DARK,14,true)


func flowing(p: Dictionary,port: String) -> bool:
	return Ship.through_flow(p,port)>0.001


func port_focus(id: int,run: Dictionary) -> bool:
	return (id==yard.hover and run.from_socket==yard.hover_key) or (run.to==yard.hover and run.to_socket==yard.hover_key)


func port_mark(s: Ship,id: int,key: String,at: Vector2,plan: bool) -> void:
	var v := Sockets.facing(s.parts[id],key)
	var dir := Vector2(v.x,v.z if plan or not v.y else v.y).normalized()
	if key.ends_with("_in"):
		dir = -dir
	var hover: bool = id==yard.hover and key==yard.hover_key
	var source: bool = id==yard.selected and key==yard.link_key
	var p: Dictionary = s.parts[id]
	var trunk: bool = p.kind in Hull.PASSIVE and Ship.BRANCHES[p.kind]==key
	var isolated: bool = Ship.controller(p.kind) and Sockets.letter(key) in p.panel.closed
	var used := not s.attached(id,key).is_empty()
	var target: bool = not yard.connection(id,key).is_empty()
	var lit: bool = hover or source or target
	var blocked := s.port_at_hull(id,key)
	var tint := HOT if blocked or isolated else socket_color(key)
	if yard.tool in Ship.PORTS and not yard.occupied and not source and not target:
		tint = HOT if hover else STEEL
	var radius := (8.5 if lit else 6.5) if plan else (10.5 if lit else 8.0)
	if plan:
		radius *= clampf(yard.plan_scale*0.66,1,1.55)
	if p.kind in Ship.BRANCHES:
		var zoom: float = yard.plan_scale if plan else 1.0
		radius = minf(radius,Hull.deck_size(p.kind,p.turns).x*zoom*(0.30 if lit else 0.235))
	if trunk:
		box(at.x-radius-1.5,at.y-radius-1.5,radius*2+3,radius*2+3,BG)
		box(at.x-radius,at.y-radius,radius*2,radius*2,tint if used and not blocked else BG,tint)
	else:
		circle(at.x,at.y,radius+1.7,BG,true)
		circle(at.x,at.y,radius,tint,used and not blocked,2.0)
	if plan and yard.plan_scale>=1.65 and (Ship.controller(p.kind) or Sockets.base(key)!=key):
		var label_at := at+Vector2(v.x,v.z).orthogonal()*(radius+10)
		box(label_at.x-6,label_at.y-8,12,16,BG)
		mark(label_at.x,label_at.y+5,Sockets.letter(key).to_upper(),tint,13,true)
	if lit:
		circle(at.x,at.y,radius+3.3,PALE if hover or source else tint,false,1.45)
	if isolated:
		var bar := dir.orthogonal()*(radius*0.7)
		draw_line(at-bar,at+bar,BG if used else HOT,2.6,true)
		return
	if blocked:
		var d := Vector2.ONE*radius*0.45
		draw_line(at-d,at+d,tint,2,true)
		draw_line(at-d.orthogonal(),at+d.orthogonal(),tint,2,true)
		return
	var step := dir*radius*0.63
	var fin := step.orthogonal()*0.86
	draw_colored_polygon(PackedVector2Array([at+step,at-step*0.62+fin,at-step*0.62-fin]),DARK if used else tint)


func fuel_label(s: Ship,id: int) -> String:
	var p: Dictionary = s.parts[id]
	if p.kind=="tank":
		return "%.0f kg" % (KIT.tank.kg*p.dial) if p.on else "ISOLATED"
	return "%.2f kg/h" % p.kg_h if s.fuel_source(id) else "NO H₂"


func service_color(port: String) -> Color:
	if port=="fuel":
		return HYDROGEN
	return GOLD if Sockets.family(port)=="feed" else (LIVE if Sockets.family(port)=="loop" else VIOLET)


func _route_shadows(s: Ship,deck := -1) -> void:
	# Draw behind the live services. A solid, muted stroke keeps a bundle
	# of overlapping lines as quiet as a single line on the same brackets.
	if yard.layer not in Ship.PORTS or yard.selection:
		return
	for id in s.routes:
		for port in s.routes[id]:
			if yard.draft:
				if id==yard.draft.origin and port==yard.draft.port:
					continue
			elif Sockets.family(port)==yard.layer:
				continue
			var run: Dictionary = s.routes[id][port]
			var path := PackedVector2Array()
			if deck<0:
				path = run.line
			else:
				if not run.plans.has(deck) or (yard.draft and int(deck in run.ceilings)!=yard.draft.level(deck)):
					continue
				if s.parts[id].row==deck:
					path.append(yard.plan_socket(s,id,run.from_socket))
				path.append_array(yard.plan.strand_path(s,deck,id,port,yard.draft.level(deck) if yard.draft else -1))
				if s.parts[run.to].row==deck:
					path.append(yard.plan_socket(s,run.to,run.to_socket))
			if path.size()>1:
				draw_polyline(path,Color(DARK,0.65),4.0,true)
				draw_polyline(path,Color("476779"),2.0 if deck<0 else 1.8,true)


func space_color(area: Dictionary) -> Color:
	if area.used>area.limit:
		return HOT
	return GOLD if area.used==area.limit else LIVE


func space_tag(at: Vector2,area: Dictionary,bright := false) -> void:
	var tint := space_color(area)
	var text := "%d/%d" % [area.used,area.limit]
	var half := 6+text.length()*4
	box(at.x-half,at.y-10,half*2,20,tint if bright else DARK,tint)
	mark(at.x,at.y+5,text,DARK if bright else tint,14,true)


func _symbol(p: Dictionary,c: Color) -> void:
	if p.kind in Ship.BRANCHES:
		var tint := socket_color(Ship.BRANCHES[p.kind]) if p.on else STEEL
		if p.kind in Hull.PASSIVE:
			# No enclosure. A broad spine connects B to the square trunk.
			line(-8,0,8,0,STEEL,7)
			line(0,-8,0,8,STEEL,6)
			line(0,-8,0,8,tint,2)
			line(-8,0,8,0,tint,3)
			circle(0,0,4,DARK,true)
			line(-3,0,3,0,tint,2.5)
			return
		box(-15,-14,30,28,PLATE,ICE)
		for y in [-11,11]:
			for x in [-12,12]:
				circle(x,y,1.2,ICE,true)
		line(-16,0,16,0,tint,3)
		line(0,-15,0,15,tint,3)
		box(-9,-9,18,18,DARK,STEEL)
		for i in 4:
			var jack: String = Sockets.JACKS[i]
			var y := i*4-6
			box(-6,y-1,12,2,RIB)
			if jack in p.panel.closed:
				box(-6,y-1,3,2,HOT)
			else:
				box(-6,y-1,12*p.panel.limits[jack]/100.0,2,tint)
		if p.panel.guard:
			circle(11,-9,2,LIVE,true)
		return
	match p.kind:
		"chamber":
			box(-39,-10,78,26,RIB,ICE)
			for x in [-35,24]:
				box(x,-15,11,36,PLATE,STEEL)
				for j in 5:
					line(x+2,-11+j*6,x+9,-11+j*6,ICE)
			circle(0,1,21,DARK,true)
			circle(0,1,21,ICE,false,1.8)
			circle(0,1,16,STEEL)
			var plasma := GOLD.lerp(HOT,p.util)
			for j in 12:
				var a: float = TAU*j/12+yard.phase*p.util
				line(cos(a)*11,1+sin(a)*11,cos(a)*15,1+sin(a)*15,plasma if p.util else STEEL,2.5)
			if p.util:
				circle(0,1,9+4*p.util,Color(plasma,0.28),true)
				circle(0,1,4+4*p.util+sin(yard.phase*6),plasma,true)
				circle(0,1,2+2*p.util,PALE,true)
		"injector":
			box(-28,11,56,7,RIB,ICE)
			for x in [-18,0,18]:
				box(x-3,-18,6,6,STEEL,ICE)
				poly([x-7,-10,x-4,-14,x+4,-14,x+7,-10,x+7,6,x+3,11,x-3,11,x-7,6],PLATE,ICE)
				box(x-4,6-16*p.util,8,2+16*p.util,c)
				line(x-7,-4,x+7,-4,STEEL,1.5)
			line(-18,-17,18,-17,ICE,1.5)
		"field":
			box(-30,15,60,6,RIB,STEEL)
			for side in [-1,1]:
				var x: int = side*18
				box(x-9,-14,18,29,PLATE,ICE)
				for j in 5:
					box(x-11,-11+5*j,22,3,c)
			for j in 3:
				var rad: float = 6+fposmod(j*4+yard.phase*p.util*7,12)
				draw_arc(Vector2.ZERO,rad,-2.28,-0.86,16,Color(c,0.32+p.util*0.68),1.6,true)
				draw_arc(Vector2.ZERO,rad,0.86,2.28,16,Color(c,0.32+p.util*0.68),1.6,true)
		"pickup":
			box(-29,13,58,7,RIB,STEEL)
			box(-28,-9,56,18,PLATE,ICE)
			line(-27,0,27,0,Color(c,0.25+0.75*p.util),5)
			for j in 6:
				var x := -22+8*j
				box(x,-15,5,30,RIB,ICE)
				box(x+1,-12,3,24,Color(c,0.25+0.75*p.util))
				line(x,-15,x+4,-15,c,2)
		"tank":
			var tint := HYDROGEN if p.on else STEEL
			for end in [-23,23]:
				circle(end,0,16,PLATE,true)
				circle(end,0,16,ICE,false,1.5)
			box(-23,-16,46,32,PLATE)
			for y in [-16,16]:
				line(-23,y,23,y,ICE,1.5)
				line(0,y,0,y*1.38,tint,4)
			for end in [-24,24]:
				box(end-2,-17,4,35,RIB,STEEL)
				line(end-9,0,end+9,0,STEEL,2)
			box(-21,-9,42,18,DARK)
			for j in 10:
				box(-19+j*4,-6,3,12,tint if p.dial*10>j else RIB)
		"aux":
			box(-39,17,78,5,RIB,STEEL)
			for i in 4:
				var start := -37+i*19
				box(start,-11,15,27,PLATE,ICE)
				box(start+4,-15,7,4,STEEL)
				box(start+4,10-18*p.util,7,2+18*p.util,c)
			line(-31,-17,26,-17,STEEL,2)
		"drive","jet":
			var big: bool = p.kind=="drive"
			var half := 72 if big else 33
			poly([-half,-14,-half+16,-7,-half+16,13,-half,20],RIB,ICE)
			box(-half+15,-8,2*half-21,23,PLATE,STEEL)
			box(-half+6,1,half*2-10,5,Color(c,0.4+0.6*p.util))
			for i in (7 if big else 3):
				var x := -half+19+i*(15 if big else 10)
				box(x,-15,7,36,RIB,ICE)
				box(x,-5,7,16,Color(c,p.util))
				line(x+1,-11,x+6,-11,ICE)
			box(half-8,-10,7,27,PLATE,ICE)
		"pump":
			box(-37,17,74,5,RIB,STEEL)
			box(-8,-10,43,27,PLATE,ICE)
			for x in range(9,34,5):
				line(x,-8,x,15,STEEL,2)
			_rotor(-14,2,18,p.util,c)
		"fins":
			box(-53,-14,106,35,PLATE,STEEL)
			for j in 19:
				var x := -49+5.4*j
				line(x,-11,x,18,Color(c,0.32+0.68*minf(1,p.cool/12)),2)
			for x in [-28,28]:
				_rotor(x,3,13,minf(1,p.cool/10),ICE)
		"helm":
			box(-35,13,70,9,PLATE,ICE)
			circle(0,0,16,STEEL,false,2)
			circle(0,0,10,ICE)
			for i in 2:
				var a: float = yard.phase*p.util+i*PI
				line(0,0,cos(a)*25,sin(a)*12,c,2.8)
			for i in 5:
				box(-28+i*8,16,4,3,c)
		"air":
			for i in 3:
				var x := -40+i*14
				box(x,-9,10,30,PLATE,ICE)
				box(x+3,-13,4,4,STEEL)
				box(x+3,16-19*p.util,4,2+19*p.util,c)
			_rotor(21,3,17,p.util,c)
		"bunk":
			for i in 2:
				var y := -7+20*i
				box(-32,y,64,8,PLATE,STEEL)
				line(-29,y-3,-16,y-3,ICE,4)
				line(-13,y-2,23,y-2,c if p.dial*2>i else RIB,3)
			line(31,-15,31,21,STEEL,2)
			line(-32,-15,32,-15,STEEL,1.5)
		"cargo":
			box(-25,-16,50,38,PLATE,STEEL)
			line(-22,-13,22,19,STEEL,2)
			line(-22,19,22,-13,STEEL,2)
			box(-19,-12,11,4,GOLD)
			box(-22,18,44*p.dial,2,ICE)


func _rotor(x:float,y:float,r:float,speed:float,c:Color) -> void:
	circle(x,y,r,DARK,true)
	circle(x,y,r,ICE,false,1.5)
	for i in 5:
		var a: float = i*TAU/5+yard.phase*speed*3
		line(x,y,x+(r-3)*cos(a),y+(r-3)*sin(a),c,3.3)
	circle(x,y,4,STEEL,true)
