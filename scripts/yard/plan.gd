extends "res://scripts/yard/drawing.gd"
## The split view shares its longitudinal scale with the elevation.
## The heavy hull line is the actual limit used by the fitter.

func _draw() -> void:
	var s: Ship = yard.preview if yard.preview else yard.ship
	var deck: int = yard.viewed_deck()
	var focus: int = yard.focus_part(s)
	var view: Rect2 = yard.plan_rect
	box(0,view.position.y-1,view.size.x+1,view.size.y+2,BG)
	line(0,view.position.y,1092,view.position.y,STEEL,1.5)
	var unit: float = yard.plan_scale/Hull.METRES
	var origin: Vector2 = yard.plan_origin
	for i in ceili(view.size.x/unit)+1:
		var x: float = fposmod(origin.x,unit)+i*unit
		line(x,view.position.y,x,764,Color(STEEL,0.10))
	for i in ceili(view.size.y/unit)+1:
		var y: float = view.position.y+fposmod(origin.y-view.position.y,unit)+i*unit
		line(0,y,1092,y,Color(STEEL,0.10))
	_outline(s,deck)
	if yard.route_step and yard.routing_grid() and not yard.draft:
		_route_grid(deck)
	for id in s.parts:
		var p: Dictionary = s.parts[id]
		if p.row==deck and p.kind in Ship.ENGINES and p.turns%2:
			_side_exhaust(p)
	if yard.layer=="rooms":
		_pressure(s,deck)
	_wall_steel(s,deck)
	if not yard.draft and (yard.layer in ["rooms","ship","trays"] or yard.layer in Ship.PORTS or yard.moving() or yard.tool in Ship.PORTS):
		_installed_trays(s,deck)
	if not yard.draft and yard.layer!="trays":
		_route_shadows(s,deck)
		_routes_on_deck(s,deck,focus)
	if not yard.expanded() and not yard.draft and not yard.selection and focus and s.parts[focus].row==deck:
		var at: Vector2 = yard.plan_screen(s.footprint(focus).get_center())
		var upper: Vector2 = yard.side_screen(s.position(focus))
		draw_dashed_line(upper+Vector2(0,21),at,Color(GOLD,0.56),1.2,5.0)
		line(at.x-4,507,at.x+4,507,GOLD,3)
	var front: int = (yard.ghost if yard.ghost else yard.selected) if s.conflicts else 0
	for id in s.parts:
		if s.parts[id].row==deck and id!=front:
			_fitting(s,id,focus)
	if front and s.parts[front].row==deck:
		_fitting(s,front,focus)
	var trace: Dictionary = yard.traced_line()
	if trace or yard.draft:
		draw_rect(view,Color(DARK,0.68 if yard.draft else 0.5))
		if yard.route_step and yard.routing_grid():
			_route_grid(deck)
		var origin_id: int = yard.draft.origin if yard.draft else trace.id
		var peer_id: int = yard.draft.target if yard.draft else s.peer(trace.id,trace.port)
		for part in [origin_id,peer_id]:
			if s.parts[part].row==deck:
				_fitting(s,part,part)
	if (yard.draft and (yard.show_others or not yard.expanded())) or (yard.layer=="trays" and yard.tool in ["","lay_tray"] and not trace):
		_tray_map(s,deck)
	elif yard.draft:
		_route_shadows(s,deck)
		if yard.draft.snapping and not yard.draft.cutting:
			_snap_rails(deck)
	if yard.draft and yard.draft.snapped_to:
		var rail: Dictionary = yard.draft.snapped_to
		draw_line(yard.plan_screen(rail.a),yard.plan_screen(rail.b),Color(LIVE,0.52),11,true)
	if yard.draft and not yard.draft.gap:
		_old_path(deck)
	if yard.layer=="trim" or (yard.moving() and yard.preview and s.parts[focus].kind in Ship.ENGINES):
		var at: Vector2 = yard.plan_screen(Vector2(s.cg.x,s.cg_z))
		draw_dashed_line(Vector2(146,at.y),Vector2(1048,at.y),GOLD,1.4,7)
		circle(at.x,at.y,10,DARK,true)
		circle(at.x,at.y,10,GOLD,false,1.8)
		line(at.x,at.y-14,at.x,at.y+14,GOLD,2)
		line(at.x-14,at.y,at.x+14,at.y,GOLD,2)
	if not trace:
		_openings(s,deck)
		if yard.draft or (yard.layer=="trays" and not yard.tool):
			_capacity_marks(s,deck)
	if yard.draft or trace:
		_routes_on_deck(s,deck,focus)
	if yard.tool=="lay_tray":
		_lay_tray_preview()
	if yard.draft or (not trace and yard.tool in ["","lay_tray"]):
		_bridges(s,deck)
	_wall_marks(s,deck)
	if yard.selecting():
		_selection(s,deck)
	_conflicts(s,deck)
	if yard.draft and yard.draft.gap:
		_gap_handles()
	elif yard.draft:
		_route_handles(deck)
		_slide_handles(deck)
	if yard.tool in Ship.PORTS and not yard.occupied:
		_link_sketch(deck)
	if not yard.draft and not trace:
		for id in s.parts:
			if s.parts[id].row==deck:
				for key in Sockets.ports(s.parts[id]):
					if yard.socket_visible(id,key):
						port_mark(s,id,key,yard.plan_socket(s,id,key),true)
	service_marker(s,deck)
	if yard.moving() and not yard.preview and yard.plan_rect.has_point(yard.pointer) and not yard.dest.is_empty():
		var r := _rect(Hull.footprint(yard.tool,yard.dest.x,yard.dest.z,yard.dest.turns))
		draw_rect(r,Color(HOT,0.2))
		draw_rect(r,HOT,false,1.5)
		draw_line(r.position,r.end,HOT,2)
		draw_line(Vector2(r.position.x,r.end.y),Vector2(r.end.x,r.position.y),HOT,2)
	var anchor: Vector2 = yard.mount if yard.mount!=Vector2.ZERO else yard.pointer
	if not yard.tool and yard.plan_rect.has_point(anchor) and (yard.mount!=Vector2.ZERO or yard.open_span.has_area()):
		circle(anchor.x,anchor.y,8,LIVE)
		line(anchor.x-12,anchor.y,anchor.x+12,anchor.y,LIVE,1.5)
		line(anchor.x,anchor.y-12,anchor.x,anchor.y+12,LIVE,1.5)

	if yard.expanded():
		var metres := 2 if yard.plan_scale>1.7 else 5
		var ruler: float = metres*yard.plan_scale/Hull.METRES
		box(14,717,ruler+64,34,Color(DARK,0.91))
		line(24,734,24+ruler,734,ICE,2)
		for i in metres+1:
			var x: float = 24+ruler*i/metres
			line(x,729,x,739,ICE,1.5)
		mark(34+ruler,739,"%d m" % metres,ICE,14)
		box(587,718,491,32,Color(DARK,0.9))
		mark(601,739,"Wheel zoom   /   Ctrl+scroll decks   /   WASD or Ctrl+drag pan",ICE,13)


func _route_grid(deck: int) -> void:
	var step: float = yard.route_step
	var fine := step==PlacementGrid.FINE
	var radius := clampf(yard.plan_scale,1.35,2.4)
	var left := ceili(Hull.SPANS[deck][0][0]/step)
	var right := floori(Hull.SPANS[deck][1][1]/step)
	for i in range(left,right+1):
		var x := i*step
		var half := floori(Hull.half_beam(deck,x)/step)
		for j in range(-half,half+1):
			var dot: Vector2 = yard.plan_screen(Vector2(x,j*step))
			if yard.plan_rect.has_point(dot):
				var minor := fine and (i%2!=0 or j%2!=0)
				draw_circle(dot,radius*0.7 if minor else radius,Color(ICE,0.32 if minor else 0.57),true,-1,true)


func _placement_grid(s: Ship,grid,outline: PackedVector2Array) -> void:
	var radius := clampf(yard.plan_scale,1.45,2.6)
	for pt in grid.points:
		var at: Vector2 = yard.plan_screen(pt)
		if yard.plan_rect.has_point(at):
			draw_circle(at,radius,Color(LIVE,0.58) if pt.y else LIVE,true,-1,true)
	for pt: Vector2 in grid.mirrors:
		var at: Vector2 = yard.plan_screen(pt)
		var diamond := PackedVector2Array([at+Vector2.UP*7,at+Vector2.RIGHT*7,at+Vector2.DOWN*7,at+Vector2.LEFT*7,at+Vector2.UP*7])
		draw_colored_polygon(diamond,DARK)
		draw_polyline(diamond,GOLD,1.6,true)
		draw_circle(at,2,GOLD)
	if not yard.preview or not yard.ghost:
		return
	var area := _rect(s.footprint(yard.ghost))
	var mate: int = yard.dest.get("mirror",0)
	var ink := GOLD if mate else LIVE
	var gap := area.grow(grid.GAP*yard.plan_scale)
	var corners := PackedVector2Array([gap.position,Vector2(gap.end.x,gap.position.y),gap.end,Vector2(gap.position.x,gap.end.y)])
	for band in Geometry2D.intersect_polygons(outline,corners):
		draw_colored_polygon(band,Color(ink,0.11))
		band.append(band[0])
		draw_polyline(band,Color(ink,0.6),1.0,true)
	if mate:
		var other := _rect(s.footprint(mate))
		draw_dashed_line(area.get_center(),other.get_center(),GOLD,1.6,4)
		draw_rect(other.grow(3),GOLD,false,1.5)


func _selection_edge(area: Rect2,ink: Color) -> void:
	draw_rect(area,Color(ink,0.08))
	draw_rect(area,DARK,false,3.6)
	draw_rect(area,ink,false,1.6)
	for sx in [-1,1]:
		for sy in [-1,1]:
			var pt := area.get_center()+Vector2(sx,sy)*area.size/2
			draw_line(pt,pt-Vector2(sx*6,0),ink,3)
			draw_line(pt,pt-Vector2(0,sy*6),ink,3)


func _selection(s: Ship,deck: int) -> void:
	var bad: bool = yard.group_offer.get("problem","")!=""
	var step: int = yard.group_offer.get("step",0)
	var delta: Vector2 = yard.group_offer.get("offset",Vector2.ZERO)
	var failed: bool = bad and delta.is_finite() and yard.group_offer.quick in ["","group_turn"]
	var placement := Transform2D.IDENTITY
	if failed:
		placement = yard.Assembly.plan_transform(s,yard.selection,yard.group_offer.turns,delta)
	var over: String = yard.button_at(yard.pointer)
	var visible_here := false
	for id in yard.selection:
		var row: int = s.parts[id].row
		var ink := GOLD if over=="group_drop_%d" % id else LIVE
		if row==deck:
			visible_here = true
			_selection_edge(_rect(s.footprint(id)).grow(3),ink)
		if not yard.expanded():
			var r := s.rect(id)
			_selection_edge(Rect2(yard.side_screen(r.position),r.size*yard.SIDE_SCALE).grow(2),ink)
		if failed and row+step==deck:
			var ghost := _rect(placement*s.footprint(id)).intersection(yard.plan_rect)
			if ghost.has_area():
				_selection_edge(ghost,HOT)
	if visible_here and not yard.marquee:
		# Show the common plan pivot, including selected parts on other decks.
		var pivot: Vector2 = yard.plan_screen(yard.Assembly.bounds(s,yard.selection).get_center())
		if yard.plan_rect.grow(-10).has_point(pivot):
			circle(pivot.x,pivot.y,7,DARK,true)
			circle(pivot.x,pivot.y,6,GOLD,false,1.6)
			for dir in [Vector2.RIGHT,Vector2.DOWN]:
				draw_line(pivot-dir*10,pivot+dir*10,DARK,3)
				draw_line(pivot-dir*10,pivot+dir*10,GOLD,1.5)
	if yard.marquee and yard.marquee.active:
		var r: Rect2 = yard.select_box()
		draw_rect(r,Color(LIVE,0.10))
		draw_rect(r,LIVE,false,1.5)
		var edge: Rect2 = yard.plan_rect if yard.marquee.plan else yard.side_rect
		var loc := Vector2(clampf(r.end.x-100,8,edge.end.x-109),clampf(r.end.y+6,edge.position.y+4,edge.end.y-29))
		box(loc.x,loc.y,100,24,LIVE,DARK)
		mark(loc.x+50,loc.y+17,"%d selected" % yard.selection.size(),DARK,13,true)


func _warning_rect(r: Rect2,active: bool,badges: Array) -> void:
	var ink := HOT if not active else Color("ff9976")
	draw_rect(r,Color(HOT,0.16 if active else 0.09))
	draw_rect(r.grow(1.0),DARK,false,3.5)
	draw_rect(r.grow(1.0),ink,false,2.1 if active else 1.35)
	# Diagonal stripes carry the warning even when temperature and
	# service colours are also red. Keep the equipment legible underneath.
	var pitch := 12.0 if r.size.x<160 else 18.0
	var x := 0.0
	while x<r.size.x+r.size.y:
		var a := r.position+Vector2(maxf(x-r.size.y,0.0),minf(x,r.size.y))
		var b := r.position+Vector2(minf(x,r.size.x),maxf(x-r.size.x,0.0))
		draw_line(a,b,Color(ink,0.40 if active else 0.21),1.2,true)
		x += pitch
	var loc := Vector2(r.end.x-3,r.position.y+3)
	for pos: Vector2 in badges:
		if pos.distance_to(loc)<18:
			return
	badges.append(loc)
	circle(loc.x,loc.y,9,DARK,true)
	circle(loc.x,loc.y,7,ink,true)
	mark(loc.x,loc.y+5,"!",DARK,14,true)


func _conflicts(s: Ship,d: int) -> void:
	if not s.conflicts:
		return
	var highlighted := {}
	var index := clampi(yard.issue_index,0,s.conflicts.size()-1)
	var item: Dictionary = s.conflicts[index]
	for entry in s.conflicts:
		for id in [entry.id,entry.other]:
			if id and not highlighted.has(id):
				highlighted[id] = false
		if yard.preview and yard.ghost and yard.ghost in [entry.id,entry.other,entry.owner]:
			item = entry
	if yard.draft:
		for entry in s.conflicts:
			if entry.owner==yard.draft.origin and entry.port==yard.draft.port:
				item = entry
				break
	for id in [item.id,item.other]:
		if id:
			highlighted[id] = true
	var side: bool = not yard.expanded()
	var badges := []
	for id in highlighted:
		if side:
			var r := s.rect(id)
			_warning_rect(Rect2(yard.side_screen(r.position),r.size*yard.SIDE_SCALE),highlighted[id],badges)
		if s.parts[id].row==d:
			_warning_rect(_rect(s.footprint(id)),highlighted[id],badges)
	for entry in s.conflicts:
		if entry.wall>=0:
			var width := Ship.Rooms.HALF*2
			if side:
				var pos: Vector2 = yard.side_screen(Vector2(entry.wall,Hull.DECK_Y[entry.row]))
				box(pos.x-2,pos.y-16,4,32,HOT)
			if entry.row==d:
				var edge := Hull.half_beam(d,entry.wall)
				var r := _rect(Rect2(entry.wall-width/2,-edge,width,edge*2))
				draw_rect(r,Color(HOT,0.41))
				draw_rect(r,HOT,false,1.2)
		if entry.hole!=Vector3.ZERO and Ship.touches(entry.hole,d):
			draw_rect(_rect(Ship.hatch_rect(entry.hole)),HOT,false,2.5)
	if item.row!=d:
		return
	if item.has("tray"):
		var t: Dictionary = s.laid_trays[item.tray]
		if yard.layer=="trays" and t.level!=yard.tray_level:
			return
		_ladder(yard.plan_screen(t.a),yard.plan_screen(t.b),HOT)
		draw_circle(yard.plan_screen(item.at),7,HOT,false,2.5,true)
	if item.has("transit"):
		var p: Vector2 = yard.plan_screen(item.at)
		circle(p.x,p.y,14,HOT,false,2.3)
	if item.owner:
		var run: Dictionary = s.routes[item.owner].get(item.port,{})
		if run and run.plans.has(d):
			var path := PackedVector2Array()
			for pt in run.plans[d]:
				path.append(yard.plan_screen(pt))
			if path.size()>1:
				draw_polyline(path,DARK,6.5,true)
				draw_polyline(path,LIVE if item.has("span") else HOT,3.0,true)
		if item.has("span"):
			var a: Vector2 = yard.plan_screen(item.span.a)
			var b: Vector2 = yard.plan_screen(item.span.b)
			draw_line(a,b,DARK,5.0)
			draw_dashed_line(a,b,HOT,2.7,7)
		else:
			var pt: Vector2 = yard.plan_screen(item.at)
			circle(pt.x,pt.y,8,DARK,true)
			circle(pt.x,pt.y,7,HOT,false,2.3)
			mark(pt.x,pt.y+4,"×",HOT,14,true)


func _rect(r: Rect2) -> Rect2:
	return Rect2(yard.plan_screen(r.position),r.size*yard.plan_scale)


func _outline(s: Ship,deck: int) -> void:
	var stern: float = Hull.SPANS[deck][0][0]
	var bow: float = Hull.SPANS[deck][1][1]
	var half: float = Hull.HALF_BEAM[deck]
	var a := stern+(half-46)/0.64
	var b := bow-(half-46)/0.45
	var outline := PackedVector2Array()
	for x in [stern,a,b,bow]:
		outline.append(yard.plan_screen(Vector2(x,-Hull.half_beam(deck,x))))
	for x in [bow,b,a,stern]:
		outline.append(yard.plan_screen(Vector2(x,Hull.half_beam(deck,x))))
	outline.append(outline[0])
	draw_polyline(outline,Color("284e64"),13,true)
	draw_colored_polygon(outline,Color("0d2635") if not yard.moving() else Color("103b43"))
	var grid = yard.active_grid()
	var snapping: bool = grid!=null and grid.row==deck
	if snapping:
		_placement_grid(s,grid,outline)
	elif (yard.route_step and yard.routing_grid()) or (yard.grid_snap and (yard.tool=="cut" or (yard.draft and yard.draft.cutting))):
		snapping = true
	draw_polyline(outline,LIVE if yard.moving() else ICE,1.6,true)
	for x in range(int(stern)+10,int(bow),20):
		var h := Hull.half_beam(deck,x)
		var port: Vector2 = yard.plan_screen(Vector2(x,-h))
		var stbd: Vector2 = yard.plan_screen(Vector2(x,h))
		if not snapping:
			draw_line(port,stbd,Color(STEEL,0.13),1)
		line(port.x,port.y-3,port.x,port.y+4,STEEL,1.6)
		line(port.x,stbd.y-4,port.x,stbd.y+3,STEEL,1.6)
	for z in range(-120,121,20):
		if not snapping and absf(z)<half:
			var d := maxf(0,absf(z)-46)
			draw_line(yard.plan_screen(Vector2(stern+d/0.64,z)),yard.plan_screen(Vector2(bow-d/0.45,z)),Color(STEEL,0.13))
	var corridor := _rect(Rect2(853,-half,48,half*2))
	draw_rect(corridor,Color("163748"),true)
	for x in [corridor.position.x,corridor.end.x]:
		line(x,corridor.position.y,x,corridor.end.y,STEEL,1.4)
	for y in range(int(corridor.position.y)+5,int(corridor.end.y),7):
		line(corridor.position.x+4,y,corridor.end.x-4,y,RIB)
	var lift := corridor.get_center()
	box(lift.x-16,lift.y-23,32,46,DARK,ICE)
	for side in [-1,1]:
		line(lift.x-5,lift.y+10*side,lift.x,lift.y+15*side,ICE,1.5)
		line(lift.x,lift.y+15*side,lift.x+5,lift.y+10*side,ICE,1.5)
	mark(lift.x,lift.y+4,"LIFT",PALE,11,true)
	var mid: float = yard.plan_origin.y
	if yard.expanded():
		draw_dashed_line(Vector2(0,mid),Vector2(1092,mid),Color(ICE,0.45),1,6)
		return
	draw_dashed_line(Vector2(142,mid),Vector2(1047,mid),Color(ICE,0.45),1,6)
	mark(22,534,"DECK %02d" % (deck+1),LIVE,18)
	mark(112,534,"PLAN",STEEL,14)
	mark(176,534,"WASD or Ctrl+drag to pan   /   Ctrl+scroll decks",ICE,13)
	mark(22,574,"PORT",ICE,13)
	mark(22,649,"AFT",STEEL,13)
	mark(1049,649,"FWD",STEEL,13)
	mark(22,716,"STARBOARD",ICE,13)
	var ruler: float = 5*yard.plan_scale/Hull.METRES
	line(22,741,22+ruler,741,STEEL,2)
	for i in 6:
		line(22+ruler*i/5,736,22+ruler*i/5,744,ICE)
	mark(32+ruler,745,"5 m",ICE,13)


func _pressure(s: Ship,d: int) -> void:
	var test: Dictionary = yard.room_report
	var scale_at: float = yard.plan_scale
	var half: float = Hull.HALF_BEAM[d]
	var a: float = Hull.SPANS[d][0][0]+(half-46)/0.64
	var b: float = Hull.SPANS[d][1][1]-(half-46)/0.45
	for bay in Ship.Rooms.bays(s.walls,d):
		var lost: bool = test and bay.key in test.lost
		var hit: bool = test and bay.key==test.origin
		var ink := HOT if lost else (LIVE if test else ICE)
		var polyline := PackedVector2Array()
		for x in [bay.left,a,b,bay.right]:
			if x>=bay.left and x<=bay.right:
				polyline.append(yard.plan_screen(Vector2(x,-Hull.half_beam(d,x))))
		for x in [bay.right,b,a,bay.left]:
			if x>=bay.left and x<=bay.right:
				polyline.append(yard.plan_screen(Vector2(x,Hull.half_beam(d,x))))
		var paint := Color("f0553b") if lost else LIVE
		draw_colored_polygon(polyline,Color(paint,0.24 if lost else (0.09 if test else 0.02)))
		if lost:
			draw_polyline(polyline,Color(HOT,0.8),2.0,true)
		var place: Vector2 = yard.room_label(d,bay)
		var name: String = Ship.Rooms.name_of(bay.key)
		var status := "BREACH" if hit else ("VENTED" if lost else "AIR HELD")
		if test and (bay.right-bay.left)*scale_at>120:
			name += "  "+status
		elif (bay.right-bay.left)*scale_at<64:
			name = name.right(1)
		var width := font.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+17
		box(place.x-width/2,place.y-11,width,22,DARK,ink)
		mark(place.x,place.y+5,name,ink,13,true)


func _wall_steel(s: Ship,d: int) -> void:
	var study: bool = yard.layer=="rooms" or yard.draft!=null
	for w in s.walls:
		if w.row!=d:
			continue
		var chosen: bool = yard.layer=="rooms" and w.x==yard.wall_x
		var ink := ICE if w.fixed else VIOLET
		if not study:
			ink = Color(ink,0.56)
		var width := maxf(4,2*Ship.Rooms.HALF*yard.plan_scale)
		var x: float = yard.plan_screen(Vector2(w.x,0)).x
		var half := Hull.half_beam(d,w.x)
		for area in Ship.Rooms.segments(w):
			var low: float = yard.plan_screen(Vector2(w.x,maxf(-half,area.position.y))).y
			var high: float = yard.plan_screen(Vector2(w.x,minf(half,area.end.y))).y
			if chosen:
				box(x-width/2-3,low,width+6,high-low,Color(ICE,0.17))
			box(x-width/2,low,width,high-low,DARK,ink)
			if study:
				for y in range(roundi(low+3),roundi(high-2),9):
					line(x-width/2,y+2,x+width/2,y-2,ink,1.1)
		if not study:
			continue
		var jams := Ship.Rooms.tray_in_door(s.laid_trays,w) or Ship.Rooms.crossings(s.routes,w).any(func(l): return l.door)
		var hatch: Vector2 = yard.plan_screen(Vector2(w.x,w.door))
		var tint := HOT if jams else LIVE
		var reach: float = Ship.Rooms.DOOR*yard.plan_scale
		for sign_y in [-1,1]:
			var y: float = hatch.y+sign_y*reach
			line(x-width/2-4,y,x+width/2+4,y,tint,3)
		if not jams and yard.room_report:
			line(x,hatch.y-reach,x,hatch.y+reach,LIVE,5)
		else:
			draw_dashed_line(hatch-Vector2(0,reach),hatch+Vector2(0,reach),tint,1.5,3.0)


func _wall_marks(s: Ship,d: int) -> void:
	var study: bool = yard.layer=="rooms"
	for w in s.walls:
		if w.row!=d:
			continue
		var lines := Ship.Rooms.crossings(s.routes,w)
		var blocked := Ship.Rooms.tray_in_door(s.laid_trays,w) or lines.any(func(l): return l.door)
		var h: Vector2 = yard.plan_screen(Vector2(w.x,w.door))
		if study and yard.room_tool=="transit" and yard.grid_snap:
			var edge := Hull.half_beam(d,w.x)-10
			for z in PlacementGrid.ticks(-edge,edge):
				var dot: Vector2 = yard.plan_screen(Vector2(w.x,z))
				circle(dot.x,dot.y,3.5,DARK,true)
				circle(dot.x,dot.y,2.0,LIVE,true)
		var ink := HOT if blocked else LIVE
		var chosen: bool = study and yard.wall_x==w.x
		if study or yard.draft or yard.tool=="lay_tray":
			var badge := 9.0 if chosen else 7.0
			circle(h.x,h.y,badge+1,DARK,true)
			circle(h.x,h.y,badge,ink,false,2.0)
			if blocked:
				mark(h.x,h.y+5,"!",HOT,14,true)
			else:
				line(h.x-4,h.y,h.x-1,h.y+3,LIVE,2)
				line(h.x-1,h.y+3,h.x+4,h.y-4,LIVE,2)
			for i in w.seals.size():
				var pos: Vector2 = yard.plan_screen(Vector2(w.x,w.seals[i]))
				var r := 9 if chosen else 6
				var hot: bool = chosen and yard.button_at(yard.pointer)=="room_via_%d" % i
				box(pos.x-r,pos.y-r,r*2,r*2,DARK,GOLD if hot else ICE)
				if chosen:
					mark(pos.x,pos.y+5,str(i+1),GOLD if hot else ICE,13,true)
				else:
					circle(pos.x,pos.y,2,ICE,true)
		elif blocked and not yard.draft and yard.layer=="ship":
			circle(h.x,h.y,4,HOT,false,1.4)
	if not study:
		return
	for hole in s.hatches:
		if not Ship.touches(hole,d):
			continue
		var pos: Vector2 = yard.plan_screen(Vector2(hole.x,hole.z))
		var jammed: bool = hole not in s.collars and not s.space.passage(hole).members.is_empty()
		var tint := HOT if jammed else LIVE
		draw_rect(_rect(Ship.hatch_rect(hole)),tint,false,2)
		box(pos.x-10,pos.y-10,20,20,DARK,tint)
		mark(pos.x,pos.y+5,"!" if jammed else ("S" if hole in s.collars else "H"),tint,13,true)
	if not yard.plan_rect.has_point(yard.pointer) or yard.hand:
		return
	var pt: Vector2 = yard.plan_coords(yard.pointer).round()
	if yard.room_tool in ["partition","move"]:
		if not Ship.Router.inside(d,pt):
			return
		var c := HOT if yard.partition_problem(pt,true) or yard.room_problem(yard.pointer) else VIOLET
		var edge := Hull.half_beam(d,pt.x)
		var a: Vector2 = yard.plan_screen(Vector2(pt.x,-edge))
		var b: Vector2 = yard.plan_screen(Vector2(pt.x,edge))
		draw_line(a,b,Color(c,0.24),12.0)
		draw_dashed_line(a,b,c,2.4,7)
		circle(a.x,yard.pointer.y,10,DARK,true)
		circle(a.x,yard.pointer.y,10,c,false,2.5)
		if yard.room_tool=="move":
			var old: Dictionary = yard.room_wall()
			if old:
				for z in old.seals:
					var y: float = yard.plan_screen(Vector2(pt.x,z+pt.y-old.door)).y
					box(a.x-6,y-6,12,12,DARK,c)
	elif yard.room_tool=="transit":
		var w: Dictionary = yard.wall_under(yard.pointer)
		var hole := s.access_at(d,pt)
		if hole!=Vector3.ZERO:
			draw_rect(_rect(Ship.hatch_rect(hole)),PALE,false,2)
		elif w:
			var z: int = yard.transit_z(yard.pointer)
			var p: Vector2 = yard.plan_screen(Vector2(w.x,z))
			var ink := HOT if Ship.Rooms.transit_problem(w,z) else LIVE
			if yard.grid_snap:
				draw_dashed_line(p-Vector2(49,0),p+Vector2(49,0),ink,1.5,5)
			box(p.x-9,p.y-9,18,18,DARK,ink)
			circle(p.x,p.y,2,ink,true)
	elif yard.room_tool=="test" and Ship.Router.inside(d,pt) and not yard.wall_under(yard.pointer):
		var p: Vector2 = yard.pointer
		circle(p.x,p.y,9,HOT,false,1.6)
		line(p.x-13,p.y,p.x+13,p.y,HOT,1.5)
		line(p.x,p.y-13,p.x,p.y+13,HOT,1.5)


func _ladder(a: Vector2,b: Vector2,ink: Color) -> void:
	var width: float = Ship.ServiceSpace.WIDTH*yard.plan_scale
	var edge := (b-a).normalized().orthogonal()*width*0.5
	draw_line(a,b,Color(ink,ink.a*0.15),width,true)
	for signum in [-1,1]:
		draw_line(a+edge*signum,b+edge*signum,ink,1.55,true)
	var steps := maxi(1,roundi(a.distance_to(b)/maxf(9.0,width*0.72)))
	for j in steps+1:
		var at := a.lerp(b,float(j)/steps)
		draw_line(at-edge,at+edge,Color(ink,ink.a*0.75),1.35,true)


func _automatic_trays(s: Ship,deck: int) -> void:
	# The permanent ladders already show every built section. Draw only
	# the additional supports, including short leads into those ladders.
	var width: float = Ship.ServiceSpace.WIDTH*yard.plan_scale
	for span in s.space.bundles[deck]:
		if span.level!=yard.tray_level or span.built:
			continue
		var a: Vector2 = yard.plan_screen(span.a)
		var b: Vector2 = yard.plan_screen(span.b)
		var edge := (b-a).normalized().orthogonal()*width*0.5
		var selected: bool = yard.selected_mount==span
		draw_line(a,b,Color(GOLD,0.32) if selected else Color(LIVE,0.13),width,true)
		for side in [-1,1]:
			var offset: Vector2 = edge*side
			draw_dashed_line(a+offset,b+offset,Color(LIVE,0.88),1.6,5,true,true)
		for end in [a,b]:
			draw_line(end-edge,end+edge,Color(LIVE,0.46),1.4,true)
			if selected:
				draw_circle(end,5,DARK)
				draw_circle(end,5,GOLD,false,2.0,true)


func _installed_trays(s: Ship,deck: int) -> void:
	var inspect: bool = yard.layer=="trays"
	if inspect:
		_automatic_trays(s,deck)
	var ends := {}
	for i in s.laid_trays.size():
		var t: Dictionary = s.laid_trays[i]
		if t.row!=deck or (inspect and t.level!=yard.tray_level):
			continue
		var a: Vector2 = yard.plan_screen(t.a)
		var b: Vector2 = yard.plan_screen(t.b)
		var selected: bool = inspect and i==yard.selected_tray
		var tint := LIVE if selected else Color(ICE,0.68 if inspect else 0.25)
		if s.conflicts.any(func(item): return item.get("tray",-1)==i):
			tint = HOT
		_ladder(a,b,tint)
		# Join the outside rails at a bend without suggesting that
		# the services on either side have been spliced together.
		for end: Vector2 in [a,b]:
			var axis := (b-a).normalized() if end==a else (a-b).normalized()
			var key := [end,t.level]
			if ends.has(key):
				var first: Vector2 = ends[key]
				var turn := first.cross(axis)
				if absf(turn)>0.001:
					var side: float = signf(turn)*Ship.Router.CLEARANCE*yard.plan_scale
					var u := end+first.orthogonal()*side
					var v := end-axis.orthogonal()*side
					draw_colored_polygon(PackedVector2Array([end,u,v]),Color(tint,tint.a*0.15))
					draw_line(u,v,tint,1.55,true)
			else:
				ends[key] = axis
		if selected:
			for end in [a,b]:
				draw_circle(end,5,DARK)
				draw_circle(end,5,tint,false,2.0,true)


func _lay_tray_preview() -> void:
	var aim: Vector2 = yard.tray_aim
	var anchor: Vector2 = yard.tray_anchor
	var offer: Dictionary = yard.tray_offer
	var tint := LIVE
	if offer.get("overlap",false) or offer.get("issue",{}):
		tint = HOT
	elif offer.get("held",false) or offer.get("bridges",0)>0:
		tint = GOLD
	if anchor.is_finite():
		var from: Vector2 = yard.plan_screen(anchor)
		if offer:
			_ladder(from,yard.plan_screen(aim),tint)
		draw_circle(from,6,DARK)
		draw_circle(from,5,tint,false,2.0,true)
	if aim.is_finite():
		var tip: Vector2 = yard.plan_screen(aim)
		draw_circle(tip,7,DARK)
		draw_circle(tip,7,tint,false,1.8,true)
		draw_line(tip-Vector2(11,0),tip+Vector2(11,0),tint,1.4,true)
		draw_line(tip-Vector2(0,11),tip+Vector2(0,11),tint,1.4,true)


func _link_sketch(deck: int) -> void:
	var ink := service_color(yard.tool)
	if not yard.preview:
		if yard.snap_trays:
			_snap_rails(deck)
		if yard.link_blocked:
			ink = HOT
		for i in range(1,yard.link_path.size()):
			var a: Vector2 = yard.plan_screen(yard.link_path[i-1])
			var b: Vector2 = yard.plan_screen(yard.link_path[i])
			if a.distance_to(b)>0.1:
				draw_line(a,b,DARK,5.0,true)
				draw_dashed_line(a,b,ink,2.4,6.0,true,true)
		if yard.link_aim.is_finite():
			var tip: Vector2 = yard.plan_screen(yard.link_aim)
			draw_circle(tip,6,DARK)
			draw_circle(tip,6,ink,false,2.0,true)
	for i in yard.link_nodes.size():
		var node: Dictionary = yard.link_nodes[i]
		if node.row==deck:
			var at: Vector2 = yard.plan_screen(node.at)
			draw_circle(at,10,DARK)
			draw_circle(at,9,ink,false,1.8,true)
			mark(at.x,at.y+4,str(i+1),PALE,12,true)


func _snap_rails(deck: int) -> void:
	# Dashes mark the supports a bend can snap to above the static lines.
	var draft = yard.draft
	for rail in yard.ship.space.rails[deck]:
		if draft and not draft.available(rail,deck):
			continue
		if not draft and rail.level!=int(deck in yard.link_ceilings):
			continue
		var a: Vector2 = yard.plan_screen(rail.a)
		var b: Vector2 = yard.plan_screen(rail.b)
		if not rail.port:
			_ladder(a,b,Color(ICE,0.48))
			continue
		draw_dashed_line(a,b,Color(ICE,0.52),1.5,6.0)


func _bridges(s: Ship,deck: int) -> void:
	for bridge in yard.tray_offer.get("arches",s.space.bridges[deck]):
		if not yard.shows_crossing(bridge):
			continue
		var p: Vector2 = yard.plan_screen(bridge.at)
		var radius := clampf(yard.plan_scale*2,6,10)
		draw_circle(p,radius+2,DARK)
		var under: Vector2 = bridge.lower*(radius+2)
		var angle: float = bridge.upper.angle()
		draw_line(p-under,p+under,ICE,1.7,true)
		draw_arc(p,radius,PI+angle,TAU+angle,16,DARK,5,true)
		draw_arc(p,radius,PI+angle,TAU+angle,16,GOLD,2.8,true)
		if p.distance_to(yard.pointer)<13:
			draw_arc(p,radius+5,0,TAU,24,GOLD,1.5,true)


# A schematic offset has no physical length. Keep one continuous stroke
# per service, with adjacent channels for lines on the same brackets.
var strand_key := []
var strands := []
var by_line := {}


func _lay_out_strands(s: Ship,deck: int,level: int) -> void:
	if strand_key==[s.space,deck,level]:
		return
	strand_key = [s.space,deck,level]
	strands = []
	var tracks := {}
	by_line = {}
	for rail in s.space.rails[deck]:
		if (level>=0 and rail.level!=level) or not rail.port:
			continue
		var service := [rail.id,rail.port]
		var path: PackedVector2Array = s.routes[rail.id][rail.port].plans[deck]
		if not by_line.has(service):
			var shifts := PackedVector2Array()
			shifts.resize(path.size())
			by_line[service] = {"id":rail.id,"path":path,"offsets":shifts,"port":rail.port,"lanes":1}
			strands.append(by_line[service])
		var i: int = rail.end
		var side := Ship.ServiceSpace.normal(rail.along)
		# Prefer the side the pipe turns toward at a shared elbow.
		var turn := 0.0
		if i>1:
			turn += signf(side.dot(path[i-2]-rail.a))
		if i+1<path.size():
			turn += signf(side.dot(path[i+1]-rail.b))
		var rank: int = -rail.id if rail.along.x==0 and turn<0 else rail.id
		tracks.get_or_add([rail.along,rail.across],[]).append({"lo":rail.lo,"hi":rail.hi,
			"turn":turn,"rank":rank,"strand":by_line[service],"end":i,"side":side})
	for segments in tracks.values():
		segments.sort_custom(func(a,b): return a.lo<b.lo)
		var start := 0
		while start<segments.size():
			var end := start+1
			var right: float = segments[start].hi
			while end<segments.size() and segments[end].lo<right:
				right = maxf(right,segments[end].hi)
				end += 1
			if end>start+1:
				_space_strands(segments.slice(start,end))
			start = end


func _space_strands(group: Array) -> void:
	group.sort_custom(func(a,b): return a.rank<b.rank if a.turn==b.turn else a.turn<b.turn)
	var slots := []
	for seg in group:
		var slot := 0
		for occupied in slots:
			var conflict := false
			for other in occupied:
				if not is_same(seg.strand,other.strand) and (seg.turn!=other.turn or (seg.hi>other.lo and seg.lo<other.hi)):
					conflict = true
					break
			if not conflict:
				break
			slot += 1
		if slot==slots.size():
			slots.append([])
		slots[slot].append(seg)
	if slots.size()<2:
		return
	for slot in slots.size():
		var offset := (slot-(slots.size()-1)*0.5)*minf(1.0,4.0/(slots.size()-1))
		for seg in slots[slot]:
			seg.strand.lanes = maxi(seg.strand.lanes,slots.size())
			for i in [seg.end-1,seg.end]:
				var prior: Vector2 = seg.strand.offsets[i]
				seg.strand.offsets[i] = prior+seg.side*(offset-prior.dot(seg.side))


# A visual offset never enters the solver. Hit testing and every deck
# overlay use the same screen path, including the short leads back to ports.
func strand_path(s: Ship,deck: int,id: int,port: String,level := -1) -> PackedVector2Array:
	_lay_out_strands(s,deck,level)
	var points: PackedVector2Array = s.routes[id][port].plans[deck]
	var strand: Dictionary = by_line.get([id,port],{})
	var path := PackedVector2Array()
	var spacing := _strand_spacing()
	for i in points.size():
		var at: Vector2 = yard.plan_screen(points[i])
		var offset := Vector2.ZERO
		if strand:
			offset = strand.offsets[i]*spacing
		if i==0 and offset:
			path.append(at)
		path.append(at+offset)
		if i==points.size()-1 and offset:
			path.append(at)
	return path


func _strand_spacing() -> float:
	return clampf(yard.plan_scale*3.2,5.0,8.0)


func _strand_width(id: int,port: String,normal: float) -> float:
	var lanes: int = by_line.get([id,port],{}).get("lanes",1)
	if lanes<2:
		return normal
	var spacing := _strand_spacing()*minf(1.0,4.0/(lanes-1))
	return clampf(spacing*0.52,0.9,3.3)


func _draw_strands(s: Ship,deck: int,level: int) -> void:
	_lay_out_strands(s,deck,level)
	for strand in strands:
		if yard.draft and strand.id==yard.draft.origin and strand.port==yard.draft.port:
			continue
		var path := strand_path(s,deck,strand.id,strand.port,level)
		if path.size()<2:
			continue
		var ink := route_color(s,strand.id,strand.port)
		var width := _strand_width(strand.id,strand.port,2.5)
		draw_polyline(path,DARK,width+1.6,true)
		draw_polyline(path,Color(ink,0.45 if yard.draft else 1.0),width,true)


func _count_tags(s: Ship,deck: int,level: int) -> void:
	var occupied := []
	for node in s.space.branches[deck]:
		if node.level==level:
			occupied.append(Rect2(yard.plan_screen(node.at),Vector2.ZERO).grow(7))
	for bridge in s.space.bridges[deck]:
		if bridge.level==level:
			occupied.append(Rect2(yard.plan_screen(bridge.at),Vector2.ZERO).grow(12))
	for gate in s.space.gates.values():
		if deck in [gate.deck,gate.deck+1]:
			occupied.append(Rect2(yard.plan_screen(Vector2(gate.gate.x,gate.gate.z)),Vector2.ZERO).grow(14))
			occupied.append(Rect2(yard.gate_tag(gate.gate,deck,true)-Vector2(18,10),Vector2(36,20)))
	var chosen: Dictionary = yard.inspected_section()
	if chosen.has("a"):
		occupied.append(Rect2(yard.tray_tag(chosen)-Vector2(40,11),Vector2(80,22)))
	for area in s.space.bundles[deck]:
		if area.level!=level or area.members.size()<2:
			continue
		var a: Vector2 = yard.plan_screen(area.a)
		var b: Vector2 = yard.plan_screen(area.b)
		var view: Rect2 = yard.plan_rect
		var delta := b-a
		var lo := 0.0
		var hi := 1.0
		for axis in 2:
			if delta[axis]!=0:
				var t0 := (view.position[axis]-a[axis])/delta[axis]
				var t1 := (view.end[axis]-a[axis])/delta[axis]
				lo = maxf(lo,minf(t0,t1))
				hi = minf(hi,maxf(t0,t1))
		b = a+delta*hi
		a += delta*lo
		if lo>=hi or a.distance_to(b)<32:
			continue
		for ratio in [0.5,0.34,0.66,0.22,0.78]:
			var pos := a.lerp(b,ratio)
			var rect := Rect2(pos-Vector2(15,10),Vector2(30,20))
			if not yard.plan_rect.encloses(rect) or occupied.any(func(other): return rect.grow(3).intersects(other)):
				continue
			occupied.append(rect)
			var tint := PALE
			box(rect.position.x,rect.position.y,30,20,DARK,tint)
			mark(pos.x,pos.y+4,"×%d" % area.members.size(),tint,13,true)
			break


func _tray_map(s: Ship,deck: int) -> void:
	var level: int = yard.draft.level(deck) if yard.draft else yard.tray_level
	var chosen: Dictionary = {} if yard.draft else yard.inspected_section()
	var over: Dictionary = {} if yard.draft else yard.section_at(yard.pointer)
	var split: bool = yard.draft!=null or yard.show_strands
	var width: float = Ship.ServiceSpace.WIDTH*yard.plan_scale
	for id in s.routes:
		for port in s.routes[id]:
			if yard.draft and id==yard.draft.origin and port==yard.draft.port:
				continue
			var run: Dictionary = s.routes[id][port]
			if run.plans.has(deck) and int(deck in run.ceilings)==level:
				_socket_leads(s,id,run,deck,service_color(Sockets.service(run.from_socket)))
	for area in s.space.trays[deck]:
		if area.level!=level:
			continue
		var a: Vector2 = yard.plan_screen(area.a)
		var b: Vector2 = yard.plan_screen(area.b)
		var tint := space_color(area)
		var full: bool = area.used>area.limit or (area.used==area.limit and (area.members.size()>1 or area==chosen))
		var focus: bool = area==chosen or area==over
		if focus or full:
			var jacket := tint if full else ICE
			draw_line(a,b,Color(jacket,0.20 if focus else 0.13),width,true)
			if not full and not yard.draft:
				continue # Preserve the solid and dashed rail patterns under focus.
			var offset := (b-a).normalized().orthogonal()*(width/2)
			for signum in [-1,1]:
				var u: Vector2 = a+offset*signum
				var v: Vector2 = b+offset*signum
				draw_dashed_line(u,v,Color(jacket,0.90 if full else 0.50),1.3,4)
	if split:
		_draw_strands(s,deck,level)
		return
	for area in s.space.bundles[deck]:
		if area.level!=level or not area.members:
			continue
		var a: Vector2 = yard.plan_screen(area.a)
		var b: Vector2 = yard.plan_screen(area.b)
		# A broad casing with one stripe per service type. The badges
		# count independent lines, not the number of slots they consume.
		var ports := []
		for member in area.members:
			var family := Sockets.family(member.port)
			if family not in ports:
				ports.append(family)
		ports.sort()
		var normal := (b-a).normalized().orthogonal()
		var alpha := 0.42 if yard.draft else 1.0
		var thick := 3.0 if area.members.size()==1 else 5.0
		draw_line(a,b,Color(DARK,alpha),thick+4.0,true)
		for i in ports.size():
			var shift := normal*((float(i)+0.5)/ports.size()-0.5)*thick
			draw_line(a+shift,b+shift,Color(service_color(ports[i]),alpha),thick/ports.size(),true)
	if not yard.draft:
		_count_tags(s,deck,level)


func _capacity_marks(s: Ship,deck: int) -> void:
	var draft = yard.draft
	var chosen: Dictionary = s.space.busiest(deck,draft.level(deck)) if draft else yard.inspected_section()
	if chosen.has("a") and (not draft or (chosen.used>chosen.limit and yard.show_others)):
		var centre: Vector2 = yard.plan_screen((chosen.a+chosen.b)*0.5)
		var label_pos: Vector2 = yard.tray_tag(chosen)
		var ink := space_color(chosen) if chosen.used>=chosen.limit else ICE
		var offset := (label_pos-centre).normalized()*minf(17,Ship.ServiceSpace.WIDTH*yard.plan_scale/2)
		draw_line(centre+offset,label_pos,ink,1.4,true)
		box(label_pos.x-39,label_pos.y-11,78,22,ink,ink)
		mark(label_pos.x,label_pos.y+4,"%d/%d slots" % [chosen.used,chosen.limit],DARK,13,true)
	if chosen.has("at") and not draft:
		var node: Vector2 = yard.plan_screen(chosen.at)
		for x in [-1,1]:
			for y in [-1,1]:
				var corner := node+Vector2(x,y)*19
				draw_line(corner,corner-Vector2(x,0)*7,PALE,1.7)
				draw_line(corner,corner-Vector2(0,y)*7,PALE,1.7)
	if draft and draft.boundary<0:
		return
	# In the editor compare the candidate shaft and every opening on
	# this plate, including empty ones.
	var plates: Array = s.space.gates.keys()
	if draft:
		plates = [Ship.shaft(draft.boundary)]
		for h in s.cuts:
			if h.y==Hull.PLATES[draft.boundary]:
				plates.append(h)
	for h in plates:
		var area := s.space.passage(h)
		if deck not in [area.deck,area.deck+1]:
			continue
		var centre: Vector2 = yard.plan_screen(Vector2(h.x,h.z))
		var chosen_gate: bool = draft.run().crossings[draft.boundary]==h if draft else chosen.get("gate")==h
		var tint := space_color(area)
		if draft and not draft.router.passage_clear(area.deck,h,s._offset(draft.origin,draft.port)):
			draw_line(centre-Vector2(7,7),centre+Vector2(7,7),HOT,3,true)
			draw_line(centre-Vector2(7,-7),centre+Vector2(7,-7),HOT,3,true)
			continue
		circle(centre.x,centre.y,12,tint,false,2.5 if chosen_gate else 1.4)
		var side := 1 if area.deck==deck else -1
		var tag: Vector2 = yard.gate_tag(h,deck,true)
		draw_line(centre+Vector2(10,side*7),tag,tint,1.5,true)
		space_tag(tag,area,chosen_gate)


func _socket_leads(s: Ship,id: int,run: Dictionary,deck: int,tint: Color,mark_tips := false) -> void:
	for end in [0,-1]:
		var part: int = id if end==0 else run.to
		if s.parts[part].row!=deck:
			continue
		var tip: Vector2 = yard.plan_socket(s,part,run.from_socket if end==0 else run.to_socket)
		var rail: Vector2 = yard.plan_screen(run.plans[deck][end])
		draw_line(tip,rail,tint,2.3,true)
		if mark_tips:
			draw_circle(tip,5,DARK)
			draw_circle(tip,5,tint,false,1.8,true)


func _tray_band(s: Ship,deck: int,id: int,port: String,path: PackedVector2Array,tint: Color) -> void:
	if path.size()<2:
		return
	var run: Dictionary = s.routes[id][port]
	var width: float = Ship.ServiceSpace.WIDTH*yard.plan_scale
	var band := HOT if run.get("blocked",false) else tint
	var shapes := Geometry2D.offset_polyline(path,width*0.5,Geometry2D.JOIN_ROUND,Geometry2D.END_BUTT)
	for outline in shapes:
		# A path can loop around equipment. Leave the interior of a loop open.
		if shapes.size()==1 and outline.size()>=3:
			draw_colored_polygon(outline,Color(band,0.15))
		outline.append(outline[0])
		draw_polyline(outline,Color(band,0.55),1.3,true)
	if run.get("blocked",false):
		return
	# Colour only the exact stretch sharing brackets, even when the
	# neighbouring cable has been hidden to isolate this one.
	for span in s.space.bundles[deck]:
		if span.level!=int(deck in run.ceilings) or (not span.built and span.members.size()<2):
			continue
		for m in span.members:
			if m.id==id and m.port==port:
				draw_line(yard.plan_screen(span.a),yard.plan_screen(span.b),Color(LIVE,0.32),width,true)
				break


func _routes_on_deck(s: Ship,deck: int,focus: int) -> void:
	var trace: Dictionary = yard.traced_line()
	for id in s.routes:
		for port in s.routes[id]:
			if trace:
				if trace.id!=id or trace.port!=port:
					continue
			elif yard.selection:
				if id not in yard.selection and s.routes[id][port].to not in yard.selection:
					continue
			elif yard.layer not in ["rooms","ship",Sockets.family(port)]:
				continue
			var run: Dictionary = s.routes[id][port]
			if not run.plans.has(deck):
				continue
			var related: bool = focus==id or focus==run.to or not trace.is_empty()
			if yard.draft:
				if id!=yard.draft.origin or port!=yard.draft.port:
					continue
			elif yard.layer=="rooms" and yard.wall_lines:
				var entry: Dictionary = yard.wall_lines[yard.wall_index]
				related = entry.id==id and entry.port==port
			elif yard.line_hover:
				related = yard.line_hover.id==id and yard.line_hover.port==port
			elif yard.occupied:
				related = id==yard.occupied.id and port==yard.occupied.port
			elif yard.on_socket():
				related = port_focus(id,run)
			var alpha := 1.0 if related or not focus else 0.34
			if yard.layer=="rooms":
				alpha = 1.0 if related else 0.22
			if yard.layer=="ship" and not related:
				alpha *= 0.65
			if yard.selection:
				related = id in yard.selection and run.to in yard.selection
				alpha = 1.0 if related else 0.38
			var p: Dictionary = s.parts[id]
			var tint := route_color(s,id,port)
			var separate: bool = not yard.draft and not trace
			var path := PackedVector2Array()
			if separate:
				path = strand_path(s,deck,id,port)
			else:
				for pt in run.plans[deck]:
					path.append(yard.plan_screen(pt))
			if yard.draft and yard.draft.gap:
				_socket_leads(s,id,run,deck,tint,true)
				var cut: int = yard.draft.picked_span+1
				for piece in [path.slice(0,cut),path.slice(cut)]:
					if piece.size()>1:
						draw_polyline(piece,DARK,9.0,true)
						draw_polyline(piece,tint,5.0,true)
				continue
			if yard.draft or (yard.preview and yard.tool==port and id==yard.ghost):
				_tray_band(s,deck,id,port,path,tint)
			_socket_leads(s,id,run,deck,Color(tint,alpha),yard.draft!=null or not trace.is_empty())
			if path.size()>1:
				var width := _strand_width(id,port,3.0 if related else 1.8) if separate else 5.0
				draw_polyline(path,Color(DARK,alpha),width+1.7 if separate else 9.0,true)
				if service_stroke(s,id,port,path,Color(tint,alpha),width) and flowing(p,port):
					var speed := 26 if run.from_socket.ends_with("_out") else -26
					var d := fposmod(yard.phase*speed,28)
					for i in range(1,path.size()):
						var length := path[i-1].distance_to(path[i])
						while d<length:
							draw_circle(path[i-1].lerp(path[i],d/length),1.7,Color(PALE,alpha))
							d += 28
						d -= length
			for end in [0,-1]:
				var unit: Dictionary = s.parts[id if end==0 else run.to]
				if unit.row!=deck and related and not yard.draft:
					var pos := path[end]
					circle(pos.x,pos.y,5,DARK,true)
					circle(pos.x,pos.y,5,tint,false,1.6)
					mark(pos.x+8,pos.y-6,"D%02d" % (unit.row+1) if unit.row<5 else "HULL",tint,12)


func _side_exhaust(p: Dictionary) -> void:
	var d := -1.0 if p.turns==1 else 1.0
	var nozzle: Vector2 = yard.plan_screen(Vector2(p.x,p.z+d*KIT[p.kind].width*0.5))
	var vent: Vector2 = yard.plan_screen(Vector2(p.x,d*Hull.half_beam(p.row,p.x)))
	draw_line(nozzle,vent,DARK,7)
	draw_line(nozzle,vent,STEEL,4)
	if not p.lateral:
		return
	draw_line(nozzle,vent,LIVE,2)
	for i in range(-2,3):
		var length: float = minf(32,8+24*p.util+3*sin(yard.phase*15+i*5))
		draw_line(vent+Vector2(i*3,0),vent+Vector2(i,d*length),Color(LIVE,0.85-0.25*absf(i)),2,true)


func _fitting(s: Ship,id: int,focus: int) -> void:
	var p: Dictionary = s.parts[id]
	var area := _rect(s.footprint(id))
	var at := area.get_center()
	var lit: bool = id==focus or id==yard.selected
	if yard.draft:
		lit = id==yard.draft.origin or id==yard.draft.target
	var target: bool = not yard.connection(id).is_empty()
	var c := reactor_color(p.kind) if p.kind in Ship.REACTOR else LIVE
	if p.health<1 or p.service>0:
		c = GOLD
	if not s.active(id):
		c = STEEL
	if p.kind=="chamber" and p.start_left:
		c = GOLD
	if p.trip or p.temp>82 or p.kw+0.01<p.want or (p.kind=="chamber" and p.on and not p.limit):
		c = HOT
	var edge := (GOLD if id==yard.hover else LIVE) if lit or target else STEEL
	var fill := Color("193d49") if lit else DARK
	if yard.layer=="loop" and KIT[p.kind].has("heat"):
		fill = fill.lerp(LIVE.lerp(HOT,clampf((p.temp-21)/73,0,1)),0.32)
	if p.kind not in Hull.PASSIVE:
		draw_rect(area,fill)
		draw_rect(area,edge,false,2 if lit or target else 1)
		for side in [-1,1]:
			var x: float = at.x+(area.size.x/2-3)*side
			line(x,area.position.y+2,x,area.position.y+6,edge,2)
			line(x,area.end.y-2,x,area.end.y-6,edge,2)
	elif lit or target:
		draw_rect(area.grow(2),edge,false,1.4)
	draw_set_transform(at,p.turns*PI/2,Vector2.ONE*yard.plan_scale)
	_top(p,c)
	draw_set_transform(Vector2.ZERO)
	if yard.layer=="heat":
		heat_mark(p,area,Vector2.ONE,lit)
		return
	if yard.layer=="rooms" and yard.room_report:
		var r: Dictionary = yard.room_report
		if id in r.disabled or id in r.stranded or id in r.starved:
			var off: bool = id in r.disabled or id in r.starved
			var color := HOT if id in r.disabled else GOLD
			draw_rect(area,Color(DARK,0.53 if off else 0.11))
			draw_rect(area,color,false,1.7)
			var icon := area.position+Vector2(6,6)
			circle(icon.x,icon.y,7,DARK,true)
			mark(icon.x,icon.y+4,"×" if id in r.disabled else ("P" if id in r.starved else "!"),color,14,true)
	var fuel_reading: bool = yard.layer=="fuel" and (p.kind=="tank" or p.kind in Ship.FUEL_USERS)
	if (lit and not yard.group_offer) or target or yard.names or p.trip or fuel_reading:
		var text := "%s %02d" % [KIT[p.kind].title.to_upper(),id]
		if fuel_reading:
			text = "%02d   %s" % [id,fuel_label(s,id)]
		if p.trip:
			text = "TRIP"
		elif p.kind=="chamber" and p.start_left:
			text = "START %.1fs" % p.start_left
		var size := 15 if yard.expanded() and lit else 12
		var w := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var y := area.position.y-6
		for key in Sockets.ports(p):
			if yard.socket_visible(id,key) and Sockets.facing(p,key).z<0:
				y -= 14*clampf(yard.plan_scale*0.66,1,1.55)
		if yard.draft and lit:
			# Keep the caption on the side opposite the pipe it identifies.
			var path: PackedVector2Array = yard.draft.run().plans[p.row]
			if path.size()>1:
				var next := path[1] if id==yard.draft.origin else path[-2]
				if next.y<p.z and area.end.y+size+10<yard.plan_rect.end.y:
					y = area.end.y+size+5
		elif lit or fuel_reading:
			# Keep selected and fuel readouts clear of neighbouring cases.
			var above := Rect2(at.x-w/2-4,y-size,w+8,size+4)
			var below := Rect2(above.position.x,area.end.y+20,above.size.x,above.size.y)
			var covered := false
			var room: bool = yard.plan_rect.encloses(below)
			for other in s.parts:
				if other==id or s.parts[other].row!=p.row:
					continue
				var neighbour := _rect(s.footprint(other)).grow(6)
				covered = covered or above.intersects(neighbour)
				room = room and not below.intersects(neighbour)
			if covered and room:
				y = below.position.y+size
		box(at.x-w/2-4,y-size,w+8,size+4,DARK)
		mark(at.x,y,text,edge if lit else PALE,size,true)


func _top(p: Dictionary,c: Color) -> void:
	# Draw the plan inside the footprint used for collision checks.
	match p.kind:
		"drive","jet":
			var r: float = KIT[p.kind].width*0.5-4
			var h: float = Hull.DEPTH[p.kind]*0.5-5
			for side in [-1,1]:
				var v: float = side*h*0.5
				poly([-r,v-h*0.42,-r+15,v-h*0.22,-r+15,v+h*0.22,-r,v+h*0.42],RIB,ICE)
				box(-r+15,v-h*0.23,2*r-22,h*0.46,PLATE,STEEL)
				line(-r+10,v,r-6,v,Color(c,0.35+0.65*p.util),4)
			for i in (7 if p.kind=="drive" else 3):
				var x: float = -r+18+i*(15 if p.kind=="drive" else 9)
				box(x,-h*0.84,5,h*1.68,RIB,ICE)
				line(x+2,-4,x+2,4,c,2)
			box(r-7,-h*0.9,6,h*1.8,PLATE,ICE)
		"chamber":
			box(-36,-13,72,26,RIB,ICE)
			circle(0,0,27,DARK,true)
			circle(0,0,26,ICE,false,2)
			circle(0,0,19,STEEL,false,2)
			for i in 12:
				var a: float = i*TAU/12
				line(16*cos(a),16*sin(a),23*cos(a),23*sin(a),c,2)
			if p.util:
				circle(0,0,13,Color(GOLD,0.25),true)
				circle(0,0,6+p.util*6+sin(yard.phase*4),GOLD,true)
				circle(0,0,4,PALE,true)
		"pump":
			box(-34,-6,68,12,RIB,ICE)
			box(-2,-17,33,34,PLATE,ICE)
			for x in range(5,30,5):
				line(x,-13,x,13,STEEL,2)
			_rotor(-13,0,18,p.util,c)
		"injector":
			box(-24,-15,48,30,PLATE,STEEL)
			for x in [-16,0,16]:
				circle(x,0,7,DARK,true)
				circle(x,0,7,ICE,false,1.5)
				circle(x,0,2+4*p.util,c,true)
				line(x,7,x,14,c,2)
		"bunk":
			for side in [-1,1]:
				var y: float = side*10
				box(-29,y-7,58,14,PLATE,STEEL)
				box(-26,y-5,9,10,ICE)
				if p.dial*2>(0 if side<0 else 1):
					box(-14,y-5,36,10,Color(c,0.58))
		"cargo":
			box(-22,-19,44,38,PLATE,STEEL)
			for x in [-13,13]:
				box(x-2,-19,4,38,ICE)
			box(-7,-12,14,6,GOLD)
			box(-7,11,14*p.dial,3,c)
		_:
			draw_set_transform(Vector2.ZERO)
			var at: Vector2 = yard.plan_screen(Vector2(p.x,p.z))
			draw_set_transform(at,p.turns*PI/2,Vector2.ONE*yard.plan_scale*0.875)
			_symbol(p,c)


func _gap_handles() -> void:
	var gap: Dictionary = yard.draft.gap
	var ink := HOT if gap.blocked else LIVE
	for i in range(1,gap.path.size()):
		var a: Vector2 = yard.plan_screen(gap.path[i-1])
		var b: Vector2 = yard.plan_screen(gap.path[i])
		draw_line(a,b,DARK,6.0,true)
		draw_dashed_line(a,b,ink,3.0,7.0,true,true)
	for i in gap.pins.size():
		var at: Vector2 = yard.plan_screen(gap.pins[i])
		circle(at.x,at.y,10,DARK,true)
		circle(at.x,at.y,9,ink,false,1.6)
		mark(at.x,at.y+4,str(i+1),PALE,12,true)
	if gap.aim.is_finite():
		var aim: Vector2 = yard.plan_screen(gap.aim)
		circle(aim.x,aim.y,6,ink,false,2)
	for end in ["A","B"]:
		var pos: Vector2 = yard.plan_screen(gap.a if end=="A" else gap.b)
		var tint := GOLD if end=="B" else LIVE
		circle(pos.x,pos.y,14,DARK,true)
		circle(pos.x,pos.y,12,tint,false,2)
		mark(pos.x,pos.y+5,end,tint,14,true)
		if end=="B" and gap.aim==gap.b:
			circle(pos.x,pos.y,17,tint,false,2)


func _slide_handles(deck: int) -> void:
	var draft = yard.draft
	if draft.cutting or yard.hand or yard.pan_from.is_finite() or draft.held>=0:
		return
	var path: PackedVector2Array = draft.run().plans[deck]
	var active: int = yard.span_under_mouse()
	if draft.slide:
		path = draft.slide.path
		active = draft.slide.index
	for i in range(path.size()-1):
		if draft.slide and i!=active:
			continue
		var a: Vector2 = yard.plan_screen(path[i])
		var b: Vector2 = yard.plan_screen(path[i+1])
		if i==draft.picked_span and not draft.slide:
			draw_line(a,b,Color(HOT,0.42),16.0,true)
			draw_line(a,b,HOT,5.0,true)
			for pt in [a,b]:
				circle(pt.x,pt.y,12,HOT,false,2)
			var grip := (a+b)*0.5
			circle(grip.x,grip.y,13,DARK,true)
			circle(grip.x,grip.y,12,HOT,false,2)
			for signum in [-1,1]:
				var bar := Vector2(5,5*signum)
				draw_line(grip-bar,grip+bar,HOT,2.0,true)
			continue
		if a.distance_to(b)<43 and i!=active:
			continue
		var along := (b-a).normalized()
		var normal := along.orthogonal()
		var centre := (a+b)*0.5
		if draft.slide:
			centre += draft.slide.side*draft.slide.offset*yard.plan_scale
		var tint := GOLD if i==active else PALE
		if i==active and not draft.slide:
			draw_line(a,b,Color(GOLD,0.35),11.0,true)
		if draft.adding_node:
			if i==active:
				centre = yard.plan_screen(draft.node_position(deck,i,yard.plan_coords(yard.pointer)))
			circle(centre.x,centre.y,11,DARK,true)
			circle(centre.x,centre.y,10,tint,false,1.8)
			line(centre.x-6,centre.y,centre.x+6,centre.y,tint,2)
			line(centre.x,centre.y-6,centre.x,centre.y+6,tint,2)
			continue
		circle(centre.x,centre.y,13,DARK,true)
		circle(centre.x,centre.y,12,tint,false,1.8)
		for signum in [-1,1]:
			var tip: Vector2 = centre+normal*signum*8
			draw_line(centre,tip,tint,1.7,true)
			for edge in [-1,1]:
				draw_line(tip,tip-normal*signum*4+along*edge*4,tint,1.7,true)


func _old_path(deck: int) -> void:
	var draft = yard.draft
	var path: PackedVector2Array = draft.slide.path if draft.slide else draft.old_run().plans[deck]
	for i in range(1,path.size()):
		draw_dashed_line(yard.plan_screen(path[i-1]),yard.plan_screen(path[i]),Color(ICE,0.6),2,6)


func _route_handles(deck: int) -> void:
	var draft = yard.draft
	if not draft.on_deck(deck):
		return
	if draft.boundary>=0:
		var chosen: Vector3 = draft.run().crossings[draft.boundary]
		var lift: Vector2 = yard.plan_screen(Vector2(Hull.LIFT,0))
		box(lift.x-17,lift.y-24,34,48,Color(GOLD,0.08),GOLD)
		var active: Vector2 = yard.plan_screen(Vector2(chosen.x,chosen.z))
		circle(active.x,active.y,12,LIVE,false,2.2)
		if chosen.x==Hull.LIFT:
			mark(lift.x,lift.y-32,"VIA SHAFT",LIVE,12,true)
	for i in draft.guide.bends.get(deck,[]).size():
		var pt: Vector2 = yard.plan_screen(draft.guide.bends[deck][i])
		var tint := GOLD if pt.distance_to(yard.pointer)<10 else PALE
		circle(pt.x,pt.y,9,DARK,true)
		circle(pt.x,pt.y,9,tint,false,1.6)
		mark(pt.x,pt.y+4,str(i+1),tint,12,true)
	if not draft.cutting and not draft.adding_node and not draft.slide and not yard.hand and draft.held<0 and yard.span_under_mouse()<0 and yard.plan_rect.has_point(yard.pointer):
		var p: Vector2 = yard.pointer
		var at: Vector2 = yard.plan_coords(p)
		if not Ship.tray_contains(deck,at) or draft.bend_at(deck,at,yard.handle_radius())>=0:
			return
		if draft.grid_step:
			at = draft.snap_point(deck,at,yard.plan_scale,false)
			p = yard.plan_screen(at)
		if not draft.router.free_at(deck,at):
			draw_line(p-Vector2(5,5),p+Vector2(5,5),HOT,2.0,true)
			draw_line(p-Vector2(5,-5),p+Vector2(5,-5),HOT,2.0,true)
		else:
			line(p.x-6,p.y,p.x+6,p.y,PALE,1.6)
			line(p.x,p.y-6,p.x,p.y+6,PALE,1.6)


func _openings(s: Ship,deck: int) -> void:
	var draft = yard.draft
	var editing: bool = yard.tool=="cut" or (draft and draft.cutting)
	var floor_index: int = draft.boundary if draft else mini(deck,3)
	if editing:
		for i in 2:
			var a := maxi(Hull.SPANS[floor_index][i][0],Hull.SPANS[floor_index+1][i][0])+12
			var b := mini(Hull.SPANS[floor_index][i][1],Hull.SPANS[floor_index+1][i][1])-12
			var pts := PackedVector2Array()
			for side in [-1,1]:
				for step in 33:
					var x := lerpf(a,b,step/32.0) if side==-1 else lerpf(b,a,step/32.0)
					pts.append(yard.plan_screen(Vector2(x,side*Hull.opening_limit(floor_index,x))))
			pts.append(pts[0])
			draw_colored_polygon(pts,Color(GOLD,0.09))
			draw_polyline(pts,GOLD,1.3,true)
			if yard.grid_snap:
				var radius := clampf(yard.plan_scale,1.45,2.6)
				for x in PlacementGrid.ticks(a,b):
					var edge := Hull.opening_limit(floor_index,x)
					for z in PlacementGrid.ticks(-edge,edge):
						var dot: Vector2 = yard.plan_screen(Vector2(x,z))
						if yard.plan_rect.has_point(dot):
							draw_circle(dot,radius,Color(ICE,0.56),true,-1,true)
		# Ghost the opposite deck's equipment, which is easy to miss in plan.
		for id in s.parts:
			var row: int = s.parts[id].row
			if row in [floor_index,floor_index+1] and row!=deck:
				var rect := _rect(s.footprint(id))
				draw_rect(rect,Color(HOT,0.13))
				draw_rect(rect,Color(HOT,0.68),false,1.2)
				mark(rect.get_center().x,rect.get_center().y+4,"D%02d" % (row+1),HOT,11,true)
	for hole in s.cuts:
		var idx := Hull.PLATES.find(int(hole.y))
		if deck not in [idx,idx+1]:
			continue
		if hole in s.hatches:
			var area := _rect(Ship.hatch_rect(hole))
			draw_rect(area,Color(GOLD,0.17))
			draw_rect(area,GOLD,false,1.5)
			for x in [area.position.x,area.end.x-4]:
				for y in [area.position.y,area.end.y-4]:
					box(x,y,4,4,GOLD)
		if (editing or draft) and idx!=floor_index:
			continue
		var p: Vector2 = yard.plan_screen(Vector2(hole.x,hole.z))
		var side := 1 if idx==deck else -1
		circle(p.x,p.y,7,DARK,true)
		circle(p.x,p.y,6,GOLD,false,1.5)
		if draft and idx==floor_index:
			circle(p.x,p.y,11,GOLD,false,1.5)
		line(p.x-3,p.y-side,p.x,p.y+2*side,GOLD,1.6)
		line(p.x,p.y+2*side,p.x+3,p.y-side,GOLD,1.6)
	if editing:
		var h: Vector3 = draft.candidate if draft else yard.opening(yard.pointer)
		if h!=Vector3.ZERO and deck in [Hull.PLATES.find(int(h.y)),Hull.PLATES.find(int(h.y))+1]:
			var p: Vector2 = yard.plan_screen(Vector2(h.x,h.z))
			var tint := HOT if (draft and draft.problem) or (yard.ship.cut_problem(h) and (not draft or h not in yard.ship.cuts)) else LIVE
			draw_rect(_rect(Ship.hatch_rect(h)),Color(tint,0.25))
			draw_rect(_rect(Ship.hatch_rect(h)),tint,false,2)
			circle(p.x,p.y,10,tint,false,2)
