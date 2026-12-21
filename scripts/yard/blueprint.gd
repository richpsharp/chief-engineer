extends "res://scripts/yard/drawing.gd"
## Longitudinal section. Machinery shares the plan's fore-aft scale.
const HULL := "res://assets/derelict/morrow.svg"
var skin: Texture2D


func _ready() -> void:
	super()
	if FileAccess.file_exists(HULL):
		var picture := Image.new()
		if picture.load_svg_from_buffer(FileAccess.get_file_as_bytes(HULL),2.0)==OK:
			skin = ImageTexture.create_from_image(picture)
	else:
		skin = load(HULL)


func _draw() -> void:
	var s: Ship = yard.preview if yard.preview else yard.ship
	var focus: int = yard.focus_part(s)
	box(-16,0,1456,900,BG)
	for x in range(0,1440,24):
		line(x,130,x,764,Color(STEEL,0.12 if x%120==0 else 0.04))
	for y in range(138,765,24):
		line(0,y,1440,y,Color(STEEL,0.12 if (y-138)%120==0 else 0.04))
	for i in 5:
		var y: int = Hull.DECK_Y[i]
		draw_dashed_line(Vector2(22,y),Vector2(1416,y),Color(STEEL,0.26),1,5)
	if skin:
		draw_texture_rect(skin,Rect2(0,0,1440,900),false)
	for span in Hull.SPANS[yard.viewed_deck()]:
		var y: float = Hull.DECK_Y[yard.viewed_deck()]
		box(span[0],y-27,span[1]-span[0],54,Color(LIVE,0.085))
		line(span[0],y+26,span[1],y+26,LIVE,2.1)
	if yard.layer=="rooms" and yard.room_report:
		for d in 5:
			for bay in Ship.Rooms.bays(s.walls,d):
				var lost: bool = bay.key in yard.room_report.lost
				var tint := HOT if lost else LIVE
				box(bay.left,Hull.DECK_Y[d]-26,bay.right-bay.left,52,Color(tint,0.26 if lost else 0.06))
				line(bay.left,Hull.DECK_Y[d]+26,bay.right,Hull.DECK_Y[d]+26,tint,3.0)
	for w in s.walls:
		var bold: bool = yard.layer=="rooms"
		var ink := ICE if w.fixed else VIOLET
		var y: float = Hull.DECK_Y[w.row]
		if bold and Ship.Rooms.crossings(s.routes,w).any(func(l):return l.door):
			ink = HOT
		box(w.x-3,y-26,6,52,DARK,Color(ink,1.0 if bold else 0.45))
		if bold:
			line(w.x-7,y-26,w.x+7,y-26,ink,3)
			line(w.x-7,y+26,w.x+7,y+26,ink,3)
	_rails(s)
	for id in s.parts:
		if s.parts[id].kind in Ship.ENGINES:
			_plume(s,id)
	_route_shadows(s)
	if yard.layer!="reactor":
		_routes(s,focus)
	var captions := []
	var counts := {}
	var visible: Array = yard.side_units(s,counts)
	for id in s.parts:
		if id not in visible:
			line(s.rect(id).position.x,s.position(id).y+28,s.rect(id).end.x,s.position(id).y+28,GOLD,3)
	for id in visible:
		_machine(s,id,focus,captions)
	# Keep reactor lines visible where they pass under unrelated machinery.
	if yard.layer=="reactor":
		_routes(s,focus)
	for entry in captions:
		_caption(entry)
	for id in counts:
		if yard.layer=="heat":
			continue
		var at := s.rect(id).end-Vector2(6,24)
		draw_set_transform(at,0,Vector2.ONE/yard.SIDE_SCALE)
		box(-8,-7,16,14,GOLD,DARK)
		mark(0,4,str(counts[id]),DARK,12,true)
		draw_set_transform(Vector2.ZERO)
	var trace: Dictionary = yard.traced_line()
	if trace:
		# A projected bundle can hide both the run and its deck changes.
		# While the pointer is on a list entry, trace only that connection.
		box(-16,150,1456,620,Color(DARK,0.42))
		var run: Dictionary = s.routes[trace.id][trace.port]
		var tint := service_color(trace.port)
		if run.line.size()>1:
			draw_polyline(run.line,DARK,10,true)
			draw_polyline(run.line,tint,5,true)
		for end in [0,-1]:
			var pt: Vector2 = run.line[end]
			circle(pt.x,pt.y,10,DARK,true)
			circle(pt.x,pt.y,8,tint,false,3)
	else:
		_cut_marks(s)
	var anchor: Vector2 = yard.mount if yard.mount!=Vector2.ZERO else yard.pointer
	if not yard.tool and yard.side_rect.has_point(anchor) and not yard.hover:
		var where: Vector2 = yard.side_coords(anchor)
		var span: Rect2 = s.free_span(where)
		if span.has_area():
			draw_rect(span,Color(LIVE,0.075))
			draw_rect(span,Color(LIVE,0.64),false,1.1)
			var mx := clampf(where.x,span.position.x+12,span.end.x-12)
			var my := span.get_center().y
			line(mx-7,my,mx+7,my,LIVE,2)
			line(mx,my-7,mx,my+7,LIVE,2)
	if yard.layer=="trim" or (yard.preview and s.parts[focus].kind in Ship.ENGINES):
		_balance(s)
	if not yard.draft and not trace:
		if yard.link_key and not yard.occupied and not yard.preview and yard.side_rect.has_point(yard.pointer):
			draw_dashed_line(s.socket(yard.selected,yard.link_key),yard.side_coords(yard.pointer),socket_color(yard.link_key),2.0,7.0)
		for id in visible:
			for key in Sockets.ports(s.parts[id]):
				if yard.socket_visible(id,key):
					port_mark(s,id,key,s.socket(id,key),false)
	service_marker(s)
	if yard.moving() and not yard.dest.is_empty() and not yard.preview:
		var r := Hull.bounds(yard.tool,yard.dest.row,yard.dest.x,yard.dest.turns)
		draw_rect(r,Color(HOT,0.25))
		draw_rect(r,HOT,false,1.8)
		line(r.position.x,r.position.y,r.end.x,r.end.y,HOT,2)
		line(r.end.x,r.position.y,r.position.x,r.end.y,HOT,2)


func _rails(s: Ship) -> void:
	var grid = yard.active_grid()
	for row in 5:
		for span in Hull.SPANS[row]:
			var y: int = Hull.DECK_Y[row]+26
			line(span[0],y,span[1],y,Color(STEEL,0.45))
			for x in range(span[0]+3,span[1]-3,13):
				line(x,y-3,x,y,Color(STEEL,0.5))
			if yard.moving():
				box(span[0],y-52,span[1]-span[0],53,Color(LIVE,0.055))
				line(span[0],y,span[1],y,LIVE,1.7)
	if yard.moving():
		for row in [5,6]:
			for span in Hull.SPANS[row]:
				var pts := PackedVector2Array()
				for x in range(span[0],span[1],5):
					pts.append(Vector2(x,Hull.skin(row,x)+(-6 if row==5 else 6)))
				draw_polyline(pts,LIVE,2,true)
		if not yard.preview and yard.layer!="trim":
			mark(79,218,"EXTERIOR CLAMPS",LIVE,14)
			mark(80,239,"Above or below the hull",ICE,13)
	if grid:
		for pt in grid.profile:
			var at := Hull.center(grid.row,pt.x,grid.kind,grid.turns)
			circle(at.x,at.y+26,4,DARK,true)
			circle(at.x,at.y+26,2.5,LIVE,true)
	for p in s.cuts:
		box(p.x-10,p.y-3,20,10,DARK)
		for side in [-1,1]:
			box(p.x+side*10-1,p.y-3,3,10,GOLD)


func _cut_marks(s: Ship) -> void:
	var draft = yard.draft
	if yard.layer=="trays" and not yard.tool:
		var selected: Dictionary = yard.inspected_section()
		for area in s.space.gates.values():
			var h: Vector3 = area.gate
			var tint := space_color(area)
			circle(h.x,h.y,11,DARK,true)
			circle(h.x,h.y,10,tint,false,2.6)
			circle(h.x,h.y,4,tint,true)
			if selected.get("gate")==h:
				circle(h.x,h.y,16,PALE,false,2.2)
			if area.used>=area.limit or selected.get("gate")==h:
				draw_set_transform(Vector2(h.x+44,h.y),0,Vector2.ONE/yard.SIDE_SCALE)
				space_tag(Vector2.ZERO,area)
				draw_set_transform(Vector2.ZERO)
	if draft and draft.boundary>=0:
		for idx in range(draft.first,draft.last):
			var tint := GOLD if idx==draft.boundary else STEEL
			var y: float = Hull.PLATES[idx]
			for h in s.cuts:
				if h.y==y:
					circle(h.x,y,12,tint,false,2)
			circle(Hull.LIFT,y,12,tint,false,2)
			var active: Vector3 = draft.run().crossings[idx]
			circle(active.x,y,8,space_color(s.space.passage(active)),true)
			circle(active.x,y,4,DARK,true)
	if yard.tool!="cut" and not (draft and draft.cutting):
		return
	for i in 4:
		if draft and i!=draft.boundary:
			continue
		for j in 2:
			var a := maxi(Hull.SPANS[i][j][0],Hull.SPANS[i+1][j][0])+12
			var b := mini(Hull.SPANS[i][j][1],Hull.SPANS[i+1][j][1])-12
			var y: int = Hull.PLATES[i]
			box(a,y-7,b-a,14,Color(GOLD,0.15))
			draw_dashed_line(Vector2(a,y),Vector2(b,y),GOLD,2,7)
			if yard.grid_snap:
				for x in PlacementGrid.ticks(a,b):
					circle(x,y,4,DARK,true)
					circle(x,y,2.5,ICE,true)
	for cut in s.cuts:
		circle(cut.x,cut.y,11,GOLD,false,1.6)
	var p: Vector3 = draft.candidate if draft else yard.opening(yard.pointer)
	if p!=Vector3.ZERO:
		var c := HOT if yard.ship.cut_problem(p) and p not in yard.ship.cuts else LIVE
		box(p.x-19,p.y-10,38,20,Color(c,0.35),c)


func _routes(s: Ship,focus: int) -> void:
	for id in s.routes:
		for port in s.routes[id]:
			var run: Dictionary = s.routes[id][port]
			var branch: bool = Sockets.family(port)=="reactor"
			var related: bool = focus and (focus==id or focus==run.to)
			if yard.draft:
				if id!=yard.draft.origin or port!=yard.draft.port:
					continue
			elif yard.line_hover:
				related = yard.line_hover.id==id and yard.line_hover.port==port
			elif yard.occupied:
				related = id==yard.occupied.id and port==yard.occupied.port
			elif yard.on_socket():
				related = port_focus(id,run)
			if yard.layer=="trim" or (yard.layer!="ship" and yard.layer!=Sockets.family(port)):
				continue
			var p: Dictionary = s.parts[id]
			var tint := route_color(s,id,port)
			var alpha := 1.0 if related else (0.16 if focus else (0.45 if yard.layer=="ship" else 0.85))
			if branch and yard.layer=="reactor" and not related:
				alpha = 0.18 if yard.on_socket() or yard.occupied else (0.55 if focus else 0.95)
			var path: PackedVector2Array = run.line
			if path.size()<2:
				continue
			if yard.draft and yard.draft.gap:
				for i in range(1,path.size()):
					draw_dashed_line(path[i-1],path[i],Color(ICE,0.6),2.0,6)
				continue
			if branch or yard.draft:
				draw_polyline(path,Color(DARK,alpha),5.0,true)
			var width := 4.0 if yard.draft else (2.8 if related else (2.1 if branch else 1.4))
			if service_stroke(s,id,port,path,Color(tint,alpha),width) and flowing(p,port) and alpha>0.2:
				var travel := 0.0
				var speed := 32.0 if run.from_socket.ends_with("_out") else -32.0
				for i in range(1,path.size()):
					var length := path[i].distance_to(path[i-1])
					var pos := fposmod(yard.phase*speed-travel,37)
					while pos<length:
						draw_circle(path[i-1].lerp(path[i],pos/length),1.85,Color(PALE,alpha))
						pos += 37.0
					travel += length


func _plume(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var pos := s.position(id)
	var x := pos.x
	var y := pos.y
	if p.turns%2:
		return # Transverse exhaust is drawn in the deck plan.
	var d := 1 if p.turns==2 else -1
	var nozzle: float = x+d*KIT[p.kind].width*0.5
	if p.row<5:
		var exit_x: float = Hull.SPANS[p.row][1][1] if p.turns==2 else Hull.SPANS[p.row][0][0]
		if p.row==2 and p.turns==0:
			exit_x = 111
			poly([111,385,216,411,239,411,239,469,216,469,111,491],PLATE,ICE)
			for i in range(-3,4):
				line(113,y+i*14,228,y+i*6,STEEL,1.5)
			box(105,378,9,118,RIB,ICE)
		line(nozzle,y,exit_x,y,DARK,10)
		line(nozzle,y,exit_x,y,STEEL,6)
		line(nozzle,y,exit_x,y,LIVE if p.output else RIB,3)
		nozzle = exit_x
	if absf(p.output)<0.01:
		return
	var scale_v := 2.8 if p.kind=="drive" else 1.1
	for i in range(-3,4):
		var distance := minf(p.clearance,16+60*p.util+7*sin(yard.phase*15+i*5))
		line(nozzle,y+i*3.0*scale_v,nozzle+d*distance,y+i*1.2*scale_v,Color(LIVE,0.85-0.16*absf(i)),2.5)


func _machine(s: Ship,id: int,focus: int,captions: Array) -> void:
	var p: Dictionary = s.parts[id]
	var pt := s.position(id)
	var area := s.rect(id)
	var x := pt.x
	var y := pt.y
	var active := s.active(id)
	var highlight: bool = focus==id or yard.selected==id or yard.ghost==id
	if yard.draft:
		highlight = id==yard.draft.origin or id==yard.draft.target
	var target: bool = not yard.connection(id).is_empty()
	var alert: bool = p.trip or p.temp>82 or (p.want>0 and p.kw<p.want*0.94)
	var color := LIVE if active else STEEL
	if p.kind in Ship.REACTOR:
		color = reactor_color(p.kind) if active else STEEL
		if p.kind=="chamber" and p.start_left:
			color = GOLD
		elif p.kind=="chamber" and p.on and not p.limit:
			alert = true
	if alert:
		color = HOT
	elif p.health<1 or p.service>0:
		color = GOLD
	if p.row>=5:
		var base := Hull.skin(p.row,x)
		for side in [-1,1]:
			var post: float = x+side*minf(20,area.size.x*0.32)
			line(post,y,post,base,RIB,6)
			line(post-6,base,post+6,base,ICE,2)
		var foot := minf(25,area.size.x*0.5)
		line(x-foot,base,x+foot,base,STEEL,3)
	if highlight or target:
		var edge := GOLD if yard.hover==id and not yard.ghost else LIVE
		draw_rect(area.grow(3),Color(edge,0.11))
		draw_rect(area.grow(3),edge,false,1.6)
	if yard.layer=="loop" and KIT[p.kind].has("heat"):
		draw_rect(area,Color(LIVE.lerp(HOT,clampf((p.temp-21)/73,0,1)),0.21))
	# This view keeps the installed height. A turned unit presents its end.
	if p.kind in Ship.ENGINES and p.turns%2:
		draw_rect(area,PLATE)
		draw_rect(area,STEEL,false,1.5)
		for side in [-1,1]:
			var cx: float = x+area.size.x*side*0.24
			var radius := area.size.x*0.19
			circle(cx,y,radius,DARK,true)
			circle(cx,y,radius,ICE,false,1.5)
			circle(cx,y,radius*0.62,Color(color,0.3+0.7*p.util),p.turns==3,2)
	else:
		var scale_x: float = area.size.x/KIT[p.kind].width
		draw_set_transform(pt,0.0,Vector2(-scale_x if p.turns>=2 else scale_x,1))
		_symbol(p,color)
	draw_set_transform(Vector2.ZERO)
	if not active and p.kind not in ["bunk","cargo"] and not (p.kind=="chamber" and p.start_left):
		draw_rect(area,Color(DARK,0.54))
		if not p.trip:
			line(x-6,y,x+6,y,STEEL,2)
	if yard.layer=="heat":
		heat_mark(p,area,yard.SIDE_SCALE,highlight)
		return
	var text := ""
	if yard.names or highlight or target:
		text = "%s %02d" % [KIT[p.kind].title.to_upper(),id]
	elif (p.kind in Ship.REACTOR or p.kind in ["drive","aux","pump","jet","fins","helm","air"]) and yard.layer in ["ship","reactor"]:
		text = KIT[p.kind].title.to_upper()
	if p.kind in Hull.PASSIVE:
		text = "TAP %02d" % id if highlight or yard.names or target else ""
	elif Ship.controller(p.kind):
		text = "%s %02d" % [{"junction":"PWR","manifold":"MAN","header":"MAN","fuel_tap":"FUEL","field_tap":"FIELD","plasma_tap":"PLASMA"}[p.kind],id]
	elif yard.layer=="fuel" and (p.kind=="tank" or p.kind in Ship.FUEL_USERS):
		text = fuel_label(s,id)
	elif yard.layer=="feed" and (KIT[p.kind].has("kw") or p.kind=="pickup"):
		text = "%.1f kW" % p.kw
	elif yard.layer=="reactor" and p.kind in Ship.REACTOR:
		text = KIT[p.kind].title.to_upper()
		if p.kind=="chamber" or yard.names or (highlight and p.kind=="pickup"):
			text += " %02d" % id
	elif yard.layer=="loop":
		if KIT[p.kind].has("heat"):
			text = "%.0f °C" % p.temp
		elif p.kind in ["pump","fins"]:
			text = "%.1f kW" % p.cool
	elif yard.layer=="trim":
		text = ("%+.1f kN" % p.output) if p.kind in Ship.ENGINES else ("%.1f t" % s.part_mass(id))
	if p.kind in Ship.ENGINES and p.turns%2:
		text = "STARBOARD" if p.turns==1 else "PORT"
	if p.service>0:
		text = "FIX %.0fs" % ceilf(p.service)
	elif p.trip:
		text = "TRIP"
	elif p.kind=="chamber" and p.start_left:
		text = "START %.1fs" % p.start_left
	elif p.kind=="chamber" and not p.on:
		text = "COLD"
	elif p.kind=="pickup" and p.ignition and yard.layer in ["ship","reactor"]:
		text = "IGNITION"
		color = GOLD
	elif p.kind in Ship.ENGINES and p.clearance<80:
		text = "BLOCKED"
		color = HOT
		alert = true
	elif not active and p.kind not in ["bunk","cargo"]:
		text = "OFF"
	elif p.health<1 and yard.layer in ["ship","reactor"]:
		text = "WORN  %d%%" % roundi(p.health*100)
	if text:
		var ty := y-21 if p.row!=6 else minf(y+31,756)
		for key in Sockets.ports(p):
			if yard.socket_visible(id,key):
				var side := s.socket(id,key).y-y
				if p.row!=6 and side<0:
					ty = y-40
				elif p.row==6 and side>0:
					ty = minf(y+56,756)
		var ink := color if highlight or alert or p.health<1 or p.trip or p.kind in Ship.REACTOR else PALE
		captions.append({"x":x,"y":ty,"width":area.size.x,"text":text,"ink":ink})


func _caption(entry: Dictionary) -> void:
	var sz := 12
	while sz>10 and font.get_string_size(entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>entry.width*yard.SIDE_SCALE.x:
		sz -= 1
	var w := font.get_string_size(entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	draw_set_transform(Vector2(entry.x,entry.y),0,Vector2.ONE/yard.SIDE_SCALE)
	box(-w/2-2,-sz,w+4,sz+1,Color(DARK,0.96))
	mark(0,0,entry.text,entry.ink,sz,true)
	draw_set_transform(Vector2.ZERO)


func _balance(s: Ship) -> void:
	var pos := s.cg
	draw_dashed_line(Vector2(94,pos.y),Vector2(1390,pos.y),GOLD,1.3,7)
	circle(pos.x,pos.y,11,DARK,true)
	circle(pos.x,pos.y,11,GOLD,false,1.8)
	line(pos.x-16,pos.y,pos.x+16,pos.y,GOLD,1.5)
	line(pos.x,pos.y-16,pos.x,pos.y+16,GOLD,1.5)
