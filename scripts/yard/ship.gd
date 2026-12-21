extends RefCounted
## A small ship with a live, editable manifest. There are no special-case
## station IDs. The same rules run on a stripped hull and on a saved refit.
const Hull = preload("res://ships/morrow_yard.gd")
const ServiceSpace = preload("res://scripts/yard/service_space.gd")
const KIT = Hull.KIT
const AMBIENT := 21.0
const TRIP := 100.0
const COLD := 58.0
const IGNITION_KW := 2.0 # Plus the control loads of the installed reactor.
const CONTROL_KW := {"chamber":0.20,"injector":0.10,"field":0.40,"pickup":0.15}
const START_SECONDS := 4.0
const SOURCES := ["pickup","aux"]
const MODULES := ["injector","field","pickup"]
const REACTOR := ["chamber","injector","field","pickup"]
const Sockets = preload("res://scripts/yard/sockets.gd")
const SERVICES = Sockets.SERVICES
const PORTS = Sockets.PORTS
const FUEL_USERS := ["aux","injector"]
const ENGINES := ["drive","jet"]
const STEP := 0.1
const GYRO_AUTHORITY := 9.0 # kN·m from the first healthy gyro at full power.
const PUMP_KW := 38.0
const FIN_KW := 37.0
const INTERNAL_FIN_KW := 14.0
const PAYLOAD_T := 4.6 # Full pod net load, plus 0.4 tonnes of container.
const Router = preload("res://scripts/yard/deck_router.gd")
const Distribution = preload("res://scripts/yard/distribution.gd")
const PowerGrid = preload("res://scripts/yard/power_grid.gd")
const Rooms = preload("res://scripts/yard/compartments.gd")
const Layout = preload("res://scripts/yard/layout.gd")
const VERSION := 17
# The yard can hold an incomplete installation. Ordinary simulation and
# import still require valid mounts and real routes.
var editing := false
var conflicts := []
var displaced := []
var walls := []
var laid_trays := [] # Permanent brackets remain even when the last line is removed.
var collars := []
const GUARD_TEMP := 90.0
const BRANCHES = Sockets.BRANCHES
const FITTING_EFF := 0.98
var import_note := ""
const HATCH_HALF := 19.0 # 2.01 m square service access on both decks
var parts := {}
var cuts := []
var hatches := [] # New field cuts need access. Original flush penetrations are already built in.
var next_id := 1
var order := 0.5
var ranked_feeds := []
var _power_order := -1.0
var air := 100.0
var time := 0.0
var thrust := 0.0
var torque := 0.0
var yaw := 0.0
var roll := 0.0
var lateral_thrust := 0.0
var cg_z := 0.0
var control := 0.0
var gyro_kw := 0.0
var gyro_units := 0.0 # Full-power equivalents after supply and condition.
var balance := 1.0
var mass := 0.0
var cg := Vector2.ZERO
var capacity := 0.0
var reactor_capacity := 0.0
var reactor_load := 0.0
var controls_kw := 0.0
var generator_load := 0.0
var fuel_used_kg := 0.0
var fuel_kg := 0.0
var first_dry := 0
var hours_to_dry := INF
var demand := 0.0
var draw := 0.0
var loss := 0.0
var crew := 0
var breathing := 0.0
var freight := 0.0
var hottest := 0
var warning := ""
var clock_left := 0.0
var routes := {} # part ID -> {port -> {to, line, length, efficiency}}
var space := ServiceSpace.new({})
var managed := {} # Services with at least one explicit sharing policy.
var links_dirty := true


func _init(stock := true) -> void:
	if stock:
		walls = Rooms.stock()
		for m in Hull.MANIFEST:
			var id := add(m[0],m[1],m[2],m[3],m[4],m[5])
			# Morrow arrives under power. Replacement chambers arrive cold.
			if m[0]=="chamber":
				parts[id].on = true
		for id in Hull.TURNED:
			rotate_part(id,2)
		for setting in Hull.SETTINGS:
			adjust(setting[0],setting[1])
		for link in Hull.CONNECTIONS:
			pin(link[0],link[1],link[2],link[3] if link.size()>3 else "",link.size()>4 and link[4])
		cuts = Hull.OPENINGS.duplicate()
		for rail in Hull.FLOOR_TRAYS:
			laid_trays.append({"row":rail[0],"level":0,"a":Vector2(rail[1],rail[2]),"b":Vector2(rail[3],rail[4])})
		solve()


func edit_copy():
	var copy = get_script().new(false)
	copy.editing = true
	copy.restore(snapshot(),false)
	return copy


func accept_detour(owner: int,port: String) -> void:
	displaced = displaced.filter(func(item): return item.owner!=owner or item.port!=port)
	links_dirty = true


func release_spans(id: int) -> void:
	displaced = displaced.filter(func(item): return item.owner!=id and item.to!=id)
	links_dirty = true


func fits(kind: String, row: int, x: float, skip := 0, z := 0.0, check_hatches := true, turns := -1) -> bool:
	if turns<0:
		turns = parts[skip].turns if skip else 0
	if not Hull.supported(kind,row,x,turns) or absf(z)>Hull.transverse_limit(kind,row,x,turns):
		return false
	if check_hatches and row<5 and (Rooms.blocks_hardware(walls,row,Hull.footprint(kind,x,z,turns)) or covers_route(kind,row,x,z,skip,turns)):
		return false
	if check_hatches and hatch_at(kind,row,x,z,turns)!=Vector3.ZERO:
		return false
	for id in parts:
		if id==skip:
			continue
		if Layout.contact(self,kind,row,x,z,id,turns):
			return false
	return true


func covers_route(kind: String,row: int,x: float,z: float,skip := 0,turns := 0) -> bool:
	if row>=5:
		return false
	var box := Hull.footprint(kind,x,z,turns).grow(Router.CLEARANCE)
	for t in laid_trays:
		if t.row==row and Router.interior(box,t.a,t.b).is_finite():
			return true
	for id in parts:
		for port in parts[id].guides:
			var guide: Dictionary = parts[id].guides[port]
			var to: int = parts[id][port]
			var first := row if id==skip else service_deck(id)
			var last := row if to==skip else service_deck(to)
			for pt in guide.bends.get(row,[]):
				if Router.blocks(box,pt):
					return true
			for idx in guide.crossings:
				if idx<mini(first,last) or idx>=maxi(first,last):
					continue
				var h: Vector3 = guide.crossings[idx]
				if touches(h,row) and (Router.blocks(box,Vector2(h.x,h.z)) or Router.blocks(box,Vector2(h.x+_offset(id,port),h.z))):
					return true
	return false


func add(kind: String, row: int, x: float, setting := 1.0, health := 1.0, z := 0.0, turns := 0) -> int:
	if kind=="tank" and not (setting>=0 and setting<=1):
		return 0
	if turns<0 or turns>3 or kind not in KIT or (kind in Hull.PASSIVE and setting!=1.0):
		return 0
	if not (Layout.on_ship(row,x,z) if editing else fits(kind,row,x,0,z,true,turns)):
		return 0
	var id := next_id
	next_id += 1
	parts[id] = {"kind":kind,"row":row,"x":x,"z":z,"dial":setting,"health":health,
		"on":true,"trip":false,"temp":AMBIENT,"turns":turns,"service":0.0,"guides":{},"ends":{}}
	for port in PORTS:
		parts[id][port] = 0
	if kind=="chamber":
		parts[id].on = false
		parts[id].start_left = 0.0
	if controller(kind):
		parts[id].panel = new_panel(parts[id].kind)
	links_dirty = true
	return id


# Fit a new unit with the same settings. Start with empty sockets and
# fresh hardware, including a cold chamber and no latched protection.
func add_copy(source: int,row: int,x: float,z: float,turns: int) -> int:
	var original: Dictionary = parts[source]
	var id := add(original.kind,row,x,original.dial,1.0,z,turns)
	if id and controller(original.kind):
		var panel: Dictionary = original.panel.duplicate(true)
		# Manual shutoffs are settings. A guard trip names an old load.
		for jack in panel.closed.keys():
			if panel.closed[jack]:
				panel.closed.erase(jack)
		parts[id].panel = panel
	return id


func move(id: int, row: int, x: float, z := INF) -> bool:
	if not parts.has(id):
		return false
	if z==INF:
		z = parts[id].z if row<5 else 0.0
	if not (Layout.on_ship(row,x,z) if editing else fits(parts[id].kind,row,x,id,z)):
		return false
	if row!=parts[id].row or x!=parts[id].x or z!=parts[id].z:
		release_spans(id)
	parts[id].row = row
	parts[id].x = x
	parts[id].z = z
	for origin in parts:
		for port in parts[origin].guides.keys():
			if origin==id or parts[origin][port]==id:
				_trim_route(origin,port)
	links_dirty = true
	return true


func remove(id: int) -> void:
	parts.erase(id)
	for p in parts.values():
		for port in PORTS:
			if p[port]==id:
				p[port] = 0
				p.ends.erase(port)
				p.guides.erase(port)
	links_dirty = true


static func tray_overlap(t: Dictionary,trays: Array) -> bool:
	var axis := ServiceSpace.direction(t.a,t.b)
	for rail in trays:
		if rail.row!=t.row or rail.level!=t.level:
			continue
		if absf(axis.cross(rail.a-t.a))>ServiceSpace.EPS or absf(axis.cross(rail.b-t.a))>ServiceSpace.EPS:
			continue
		var start := maxf(minf(t.a.dot(axis),t.b.dot(axis)),minf(rail.a.dot(axis),rail.b.dot(axis)))
		var end := minf(maxf(t.a.dot(axis),t.b.dot(axis)),maxf(rail.a.dot(axis),rail.b.dot(axis)))
		if end-start>ServiceSpace.EPS:
			return true
	return false


func lay_tray(t: Dictionary) -> bool:
	if not Layout.valid_tray(t) or tray_overlap(t,laid_trays):
		return false
	if not editing and Layout.tray_issue(Router.new(parts,walls),t):
		return false
	laid_trays.append(t.duplicate())
	links_dirty = true
	return true


func remove_tray(index: int) -> void:
	laid_trays.remove_at(index)
	links_dirty = true


func isolation_test(row: int,x: float) -> Dictionary:
	if links_dirty:
		solve()
	if conflicts:
		return {}
	var bench = get_script().new(false)
	if not bench.restore(snapshot(),false):
		return {}
	return Rooms.test(self,bench,row,x)


func add_partition(row: int,x: int,z: int) -> bool:
	if Rooms.mount_problem(row,x,z) or (not editing and Rooms.problem(self,walls,row,x,z,cuts)):
		return false
	var w := {"row":row,"x":x,"door":z,"seals":[],"fixed":false}
	walls.append(w)
	links_dirty = true
	return true


func move_partition(w: Dictionary,x: int,z: int) -> bool:
	if w not in walls or w.fixed:
		return false
	var moved := Rooms.shifted(w,x,z)
	var frames := walls.duplicate()
	frames[walls.find(w)] = moved
	if not Rooms.valid(self,frames,cuts,editing):
		return false
	# Follow pins at the hatch and transit centres. Leave the rest of the
	# run in world coordinates, just as when moving a machine.
	for id in parts:
		for port in parts[id].guides:
			var points: Array = parts[id].guides[port].bends.get(w.row,[])
			for i in points.size():
				var pt: Vector2 = points[i]
				if pt.x==w.x and (pt.y==w.door or (pt.y==roundf(pt.y) and int(pt.y) in w.seals)):
					points[i] += Vector2(x-w.x,z-w.door)
					accept_detour(id,port)
	walls = frames
	links_dirty = true
	return true


func remove_partition(w: Dictionary) -> bool:
	if w not in walls or w.fixed:
		return false
	walls.erase(w)
	links_dirty = true
	return true


func fit_transit(w: Dictionary,z: int) -> bool:
	if w not in walls or Rooms.transit_problem(w,z,editing):
		return false
	w.seals.append(z)
	links_dirty = true
	return true


func isolation_hardware() -> void:
	for w in walls:
		var kg: float = Rooms.TRANSIT_KG*w.seals.size()
		if not w.fixed:
			kg += Rooms.PARTITION_KG
		mass += kg/1000.0
		cg += Vector2(w.x,Hull.DECK_Y[w.row])*kg/1000.0
		for z in w.seals:
			cg_z += z*Rooms.TRANSIT_KG/1000.0
	for h in collars:
		mass += Rooms.TRANSIT_KG/1000.0
		cg += Vector2(h.x,h.y)*Rooms.TRANSIT_KG/1000.0
		cg_z += h.z*Rooms.TRANSIT_KG/1000.0


func plate(point: Vector2,z := 0.0) -> Vector3:
	var side := Hull.plate_at(point)
	if side==Vector2.ZERO or absf(roundf(z))>Hull.opening_limit(Hull.PLATES.find(int(side.y)),side.x):
		return Vector3.ZERO
	var at := Vector3(side.x,side.y,roundf(z))
	for old in cuts:
		if at.distance_to(old)<(13 if editing else 26):
			return old
	return at


func cut(point: Vector2,z := 0.0) -> bool:
	var at := plate(point,z)
	if cut_problem(at,editing):
		return false
	if at in cuts:
		cuts.erase(at)
		hatches.erase(at)
		collars.erase(at)
	else:
		cuts.append(at)
		hatches.append(at)
	links_dirty = true
	return true


static func hatch_rect(at: Vector3) -> Rect2:
	return Rect2(Vector2(at.x,at.z),Vector2.ZERO).grow(HATCH_HALF)


static func touches(at: Vector3,row: int) -> bool:
	var boundary := Hull.PLATES.find(int(at.y))
	return row==boundary or row==boundary+1


static func shaft(boundary: int) -> Vector3:
	return Vector3(Hull.LIFT,Hull.PLATES[boundary],0)


func hatch_at(kind: String,row: int,x: float,z: float,turns := 0) -> Vector3:
	for h in hatches:
		if touches(h,row) and hatch_rect(h).intersects(Hull.footprint(kind,x,z,turns)):
			return h
	return Vector3.ZERO


func access_at(row: int,at: Vector2) -> Vector3:
	for h in hatches:
		if touches(h,row) and hatch_rect(h).has_point(at):
			return h
	return Vector3.ZERO


func cut_problem(at: Vector3,allow_overlap := false) -> String:
	if at==Vector3.ZERO:
		return "Choose a deck plate shared by both decks."
	if at in cuts:
		for id in parts:
			for port in parts[id].guides:
				if at in parts[id].guides[port].crossings.values():
					return "%s %02d uses this opening. Reroute its %s line before sealing." % [KIT[parts[id].kind].title,id,port_name(port)]
		return ""
	if allow_overlap:
		return ""
	var area := hatch_rect(at)
	for w in walls:
		if touches(at,w.row) and absf(at.x-w.x)<HATCH_HALF+Rooms.HALF:
			return "Keep the hatch clear of the pressure wall on D%02d." % (w.row+1)
	for id in parts:
		var p: Dictionary = parts[id]
		if touches(at,p.row) and area.intersects(footprint(id)):
			return "%s %02d occupies the hatch space on D%02d." % [KIT[p.kind].title,id,p.row+1]
	return hatch_clearance(at)


func hatch_clearance(at: Vector3) -> String:
	var area := hatch_rect(at)
	var boundary := Hull.PLATES.find(int(at.y))
	for row in [boundary,boundary+1]:
		for x in [area.position.x,area.end.x]:
			if x<Hull.SPANS[row][0][0] or x>Hull.SPANS[row][1][1] or (x>853 and x<901) or absf(at.z)+HATCH_HALF>Hull.half_beam(row,x):
				return "The hatch must clear the lift and the hull on both decks."
	for h in cuts:
		if h!=at and h.y==at.y and hatch_rect(h).intersects(area):
			return "Too close to an existing opening. Reuse it or move farther away."
	return ""


static func port_name(port: String) -> String:
	return {"feed":"power","loop":"coolant","reactor":"reactor","fuel":"H₂"}[Sockets.family(port)]


func position(id: int) -> Vector2:
	var p: Dictionary = parts[id]
	return Hull.center(p.row,p.x,p.kind,p.turns)


func rect(id: int) -> Rect2:
	var p: Dictionary = parts[id]
	return Hull.bounds(p.kind,p.row,p.x,p.turns)


func footprint(id: int) -> Rect2:
	var p: Dictionary = parts[id]
	return Hull.footprint(p.kind,p.x,p.z,p.turns)


func plan_hit(row: int,at: Vector2) -> int:
	for id in parts:
		if parts[id].row==row and footprint(id).grow(2).has_point(at):
			return id
	return 0


func hit(point: Vector2) -> int:
	for id in parts:
		if rect(id).grow(2).has_point(point):
			return id
	return 0


func free_span(point: Vector2) -> Rect2:
	# The same packing clearance used by fits(), exposed on the drawing.
	for row in Hull.DECK_Y.size():
		var y: int = Hull.DECK_Y[row]
		if absf(y-point.y)>27:
			continue
		for span in Hull.SPANS[row]:
			if point.x<span[0] or point.x>span[1]:
				continue
			var left: float = span[0]
			var right: float = span[1]
			for w in walls:
				if w.row==row:
					if w.x<point.x:
						left = maxf(left,w.x+Rooms.HALF+2)
					else:
						right = minf(right,w.x-Rooms.HALF-2)
			for h in hatches:
				if not touches(h,row) or absf(h.z)>HATCH_HALF+26:
					continue
				if h.x<point.x:
					left = maxf(left,h.x+HATCH_HALF)
				else:
					right = minf(right,h.x-HATCH_HALF)
			for p in parts.values():
				if p.row!=row:
					continue
				var size := Hull.deck_size(p.kind,p.turns)
				if absf(p.z)>size.y*0.5+26:
					continue
				var half := size.x*0.5+4
				if p.x<point.x:
					left = maxf(left,p.x+half)
				else:
					right = minf(right,p.x-half)
			if right-left>=KIT.splice.width and point.x>=left and point.x<=right:
				return Rect2(left,y-24,right-left,48)
	return Rect2()


func nearest_space(kind: String, pointer: Vector2, skip := 0, turns := 0) -> Dictionary:
	# The pointer chooses a physical deck or hull face. A small snap helps
	# align with adjacent equipment without relocating a part across a room.
	var pick := {}
	var best := INF
	var half := Hull.deck_size(kind,turns).x*0.5
	for row in Hull.SPANS.size():
		for span in Hull.SPANS[row]:
			if span[1]-span[0]<half*2:
				continue
			var x := clampf(roundf(pointer.x),span[0]+half,span[1]-half)
			var pos := Hull.center(row,x,kind,turns)
			var dy := absf(pointer.y-pos.y)
			if dy>(59 if row>=5 else 42) or absf(pointer.x-x)>half+(25 if editing and row<5 else 12):
				continue
			var distance := dy if editing and row<5 and Router.inside(row,Vector2(pointer.x,0)) else pos.distance_to(pointer)
			if distance<best:
				pick = {"row":row,"x":x,"ok":false}
				best = distance
	if pick.is_empty():
		return pick
	if editing:
		# Aim at the picked deck, even over the lift or another machine.
		var x := roundf(pointer.x)
		if Layout.on_ship(pick.row,x,0):
			pick.x = x
		var beam := Hull.half_beam(pick.row,pick.x) if pick.row<5 else 0.0
		pick.z = clampf(parts[skip].z,-floorf(beam),floorf(beam)) if skip else 0.0
		pick.ok = true
		return pick
	var xs := [pick.x]
	for w in walls:
		if w.row==pick.row:
			xs.append(w.x+signf(pick.x-w.x)*(half+Rooms.HALF+2))
	for id in parts:
		var part: Dictionary = parts[id]
		if part.row!=pick.row or id==skip:
			continue
		var gap := half+Hull.deck_size(part.kind,part.turns).x*0.5+4.0
		xs.append(part.x-gap)
		xs.append(part.x+gap)
	var limit := 31.0
	var start_x: float = pick.x
	for x in xs:
		var offset := absf(x-start_x)
		var beam := maxf(0,Hull.transverse_limit(kind,pick.row,x,turns))
		var z := clampf(parts[skip].z,-beam,beam) if skip else 0.0
		if offset<limit and fits(kind,pick.row,x,skip,z,true,turns):
			limit = offset
			pick.x = x
			pick.z = z
			pick.ok = true
	return pick


func plan_space(kind: String,row: int,at: Vector2,skip := 0,turns := 0) -> Dictionary:
	if row<0 or row>=5 or at.x<Hull.SPANS[row][0][0]-6 or at.x>Hull.SPANS[row][1][1]+6 or absf(at.y)>Hull.half_beam(row,at.x)+6:
		return {}
	# Only nudge a drop near an edge. Never switch decks or cross the lift.
	var pos := at.round()
	if editing and Router.inside(row,pos):
		return {"row":row,"x":pos.x,"z":pos.y,"ok":true}
	var size := Hull.deck_size(kind,turns)
	var half := size.x*0.5
	for span in Hull.SPANS[row]:
		if pos.x>=span[0]-6 and pos.x<=span[1]+6 and span[1]-span[0]>=2*half:
			pos.x = clampf(pos.x,span[0]+half,span[1]-half)
	var beam := maxf(0,Hull.transverse_limit(kind,row,pos.x,turns))
	pos.y = clampf(pos.y,-beam,beam)
	if absf(pos.y)<5:
		pos.y = 0
	var candidates := [pos]
	for w in walls:
		if w.row==row:
			candidates.append(Vector2(w.x+signf(pos.x-w.x)*(half+Rooms.HALF+2),pos.y))
	for other in parts:
		if other==skip or parts[other].row!=row:
			continue
		var gap := (footprint(other).size+size)*0.5+Vector2(4,4)
		for sign_d in [-1,1]:
			candidates.append(Vector2(parts[other].x+sign_d*gap.x,pos.y))
			candidates.append(Vector2(pos.x,parts[other].z+sign_d*gap.y))
	var pick := {"row":row,"x":pos.x,"z":pos.y,"ok":false}
	var limit := 15.0
	for pt in candidates:
		var offset := pos.distance_to(pt)
		if offset<limit and fits(kind,row,pt.x,skip,pt.y,true,turns):
			pick = {"row":row,"x":pt.x,"z":pt.y,"ok":true}
			limit = offset
	return pick


func active(id: int) -> bool:
	var p: Dictionary = parts[id]
	if not p.on or p.trip or p.service>0 or p.dial<=0:
		return false
	return p.kind not in FUEL_USERS or fuel_source(id)!=0


func fuel_source(id: int) -> int:
	var run: Dictionary = routes.get(id,{}).get("fuel",{})
	if not run or run.get("blocked",false) or run.to!=parts[id].fuel:
		return 0
	return run.to if active(run.to) else 0


func fuel_limit(id: int) -> float:
	# The feed pump has 15% pressure headroom. Pressure losses reduce
	# maximum flow, never the amount of H₂ that reaches the consumer.
	return minf(1.0,1.15*reach(id,"fuel")) if fuel_source(id) else 0.0


const COOLANT_ROLES := {"manifold":"header","header":"manifold","return_cross":"sink_cross","sink_cross":"return_cross"}


# A group of loose fittings has no pump side yet. A machine at either
# end fixes the whole group's role until the last machine is disconnected.
func _loose_coolant(id: int) -> Array:
	var group := []
	var pending := [id]
	while pending:
		var next: int = pending.pop_back()
		if next in group:
			continue
		if parts[next].kind not in COOLANT_ROLES:
			return []
		group.append(next)
		for key in Sockets.ports(parts[next]):
			var line := attached(next,key)
			if line:
				pending.append(parts[next][line.port] if line.id==next else line.id)
	return group


func _coolant_change(id: int,other: int) -> Array:
	var group := _loose_coolant(other)
	return group if group else _loose_coolant(id)


func _coolant_match(id: int,other: int,port: String,wanted: String,offered: String) -> bool:
	return Sockets.family(port)=="loop" and offered in ["hot_in","radiator_in"] and wanted!=offered and not _coolant_change(id,other).is_empty()


func _change_coolant_role(group: Array) -> void:
	for box in group:
		if parts[box].kind=="manifold":
			parts[box].panel.erase("split")
			parts[box].panel.erase("outlet_weights")
		parts[box].kind = COOLANT_ROLES[parts[box].kind]
	for p in parts.values():
		for slot in p.ends:
			if p[slot] in group:
				p.ends[slot] = p.ends[slot].left(2)+Sockets.mate(BRANCHES[parts[p[slot]].kind])


func accepts(id: int,port: String,other: int) -> bool:
	if not parts.has(id) or not parts.has(other) or id==other:
		return false
	var pair := Sockets.route_pair(parts[id],port)
	if pair:
		for key in Sockets.ports(parts[other]):
			if Sockets.base(key)==pair[2] or _coolant_match(id,other,port,pair[2],Sockets.base(key)):
				return true
	return false


# Include reserved ports even when a blockage makes the run impossible.
func attached(id: int,key: String) -> Dictionary:
	if not parts.has(id):
		return {}
	var port := Sockets.input_port(parts[id],key)
	if not port:
		return {}
	if parts[id][port] and key in Sockets.ports(parts[id]) and Sockets.route_pair(parts[id],port)[1]==key:
		return {"id":id,"port":port}
	if port!=Sockets.family(port):
		return {}
	for origin in parts:
		for slot in Sockets.SLOTS[port]:
			if parts[origin][slot]==id and parts[origin].ends[slot]==key:
				return {"id":origin,"port":slot}
	return {}


func branch_count(id: int) -> int:
	var n := 0
	for key in Sockets.ports(parts[id]):
		if Sockets.base(key)!=key and (parts[id].kind not in BRANCHES or not Sockets.owns_line(parts[id],key[0])) and attached(id,key):
			n += 1
	return n


func _cycle(id: int,port: String,to: int) -> bool:
	# Ignition is a separate load. A pickup never passes input power to
	# its output, even when both are connected to the same panel.
	if port=="feed" and parts[id].kind=="pickup":
		return false
	var seen := {}
	var pending := [to]
	while pending:
		var next: int = pending.pop_back()
		if next==id:
			return true
		if not next or seen.has(next) or parts[next].kind not in BRANCHES:
			continue
		seen[next] = true
		for slot in Sockets.SLOTS[Sockets.family(port)]:
			pending.append(parts[next][slot])
	return false


func _jack(id: int,port: String,to: int,key: String) -> String:
	if not accepts(id,port,to) or _cycle(id,port,to):
		return ""
	var pair := Sockets.route_pair(parts[id],port)
	if not key and parts[id][port]==to:
		key = parts[id].ends[port]
	for candidate in Sockets.ports(parts[to]):
		if key and key!=candidate:
			continue
		if Sockets.base(candidate)!=pair[2] and not _coolant_match(id,to,port,pair[2],Sockets.base(candidate)):
			continue
		var used := attached(to,candidate)
		if not used or (used.id==id and used.port==port):
			return candidate
	return ""


func connection(a: int,b: int,port: String,first := "",last := "") -> Dictionary:
	# Let either end start the drag. Never steal a line on a body drop.
	for id in [a,b]:
		var other := b if id==a else a
		var start := first if id==a else last
		var end := last if id==a else first
		var slot := Sockets.input_port(parts[id],start) if start else Sockets.family(port)
		if not start and controller(parts[id].kind):
			var candidates := Sockets.trunks(parts[id]).filter(func(key): return not parts[id][key])
			if candidates.size()!=1:
				continue
			slot = candidates[0]
		if Sockets.family(slot)!=Sockets.family(port):
			continue
		if not accepts(id,slot,other) or parts[id][slot]:
			continue
		var pair := Sockets.route_pair(parts[id],slot)
		if start and start!=pair[1]:
			continue
		if not end and parts[other].kind=="tank" and not branch_count(other):
			continue
		if not end and parts[other].kind in BRANCHES:
			var free := 0
			for key in Sockets.ports(parts[other]):
				if Sockets.base(key)==pair[2] and not attached(other,key):
					free += 1
			if free>1:
				continue # A body drop cannot choose between two free sockets.
		var jack := _jack(id,slot,other,end)
		if jack:
			return {"id":id,"to":other,"port":slot,"from_key":pair[1],"to_key":jack}
	return {}


func chamber(id: int) -> int:
	if not parts.has(id):
		return 0
	var slot := "reactor"
	var origin: Dictionary = parts[id]
	if controller(origin.kind) and Sockets.service(BRANCHES[origin.kind])=="reactor":
		slot = Sockets.trunk_for(origin,"")
	while id and (parts[id].kind in MODULES or parts[id].kind in BRANCHES):
		if not slot:
			return 0
		var p: Dictionary = parts[id]
		id = p[slot]
		if id and parts[id].kind in BRANCHES:
			slot = Sockets.trunk_for(parts[id],p.ends[slot][0])
	return id if id and parts[id].kind=="chamber" else 0


func can_link(a: int,b: int) -> bool:
	for id in [a,b]:
		var to: int = b if id==a else a
		if accepts(id,"reactor",to) and not parts[id].reactor and _jack(id,"reactor",to,""):
			return true
	return false


func link(a: int,b: int) -> bool:
	if not can_link(a,b):
		return false
	return pin(a,"reactor",b) if accepts(a,"reactor",b) and not parts[a].reactor else pin(b,"reactor",a)


func pin(id: int,port: String,other: int,key := "",diagonal := false) -> bool:
	if not parts.has(id) or port not in PORTS:
		return false
	var jack := _jack(id,port,other,key) if other else ""
	if other and not jack:
		return false
	var p: Dictionary = parts[id]
	if other and Sockets.family(port)=="loop" and Sockets.base(jack)!=Sockets.route_pair(p,port)[2]:
		var group := _coolant_change(id,other)
		_change_coolant_role(group)
		if other in group:
			jack = jack.left(2)+Sockets.mate(BRANCHES[parts[other].kind])
	if p[port]!=other:
		accept_detour(id,port)
		p.guides.erase(port)
		if other and diagonal:
			p.guides[port] = {"bends":{},"crossings":{},"diagonal":true}
	p[port] = other
	if other:
		p.ends[port] = jack
	else:
		p.ends.erase(port)
	links_dirty = true
	return true


static func controller(kind: String) -> bool:
	return kind in BRANCHES and kind not in Hull.PASSIVE


static func new_panel(kind := "junction") -> Dictionary:
	# Closed jacks retain the ID of the hot load. Zero is a manual cut.
	var service := Sockets.service(BRANCHES[kind])
	var panel := {"limits":{"a":100,"b":100,"c":100,"d":100},"closed":{},"guard":false,"trunks":{service:"d"}}
	if kind=="junction":
		panel.mix = {"feed":100}
	else:
		panel.via = {}
	return panel


static func fitting_eff(kind: String,jack: String) -> float:
	# Local transfer only. Runs on both sides still pay for their own
	# length, bends around hardware, bridges and congestion.
	if controller(kind):
		return FITTING_EFF
	if kind in ["splice","field_splice"]:
		return 1.0
	return 0.97 if jack.begins_with("b") else 0.90


static func counterpart(kind: String) -> String:
	return Hull.PASSIVE[kind] if kind in Hull.PASSIVE else Hull.PASSIVE.find_key(kind)


func swap_fitting(id: int) -> bool:
	if not parts.has(id) or parts[id].kind not in BRANCHES:
		return false
	var p: Dictionary = parts[id]
	if not Sockets.standard(p):
		return false
	var kind := counterpart(p.kind)
	if not editing and not fits(kind,p.row,p.x,id,p.z):
		return false
	# A larger enclosure may clear the mounts but block a different line.
	# Commit only if every previously routable connection still fits.
	if links_dirty:
		solve()
	var before := routes.duplicate()
	if editing:
		release_spans(id)
	var old := p.duplicate()
	p.kind = kind
	if controller(kind):
		p.panel = new_panel(p.kind)
	else:
		p.erase("panel")
		p.on = true
	links_dirty = true
	if editing:
		Layout.cover(self,before,id)
		solve()
		return true
	solve()
	for owner in before:
		for service in before[owner]:
			if not peer(owner,service):
				parts[id] = old
				links_dirty = true
				solve()
				return false
	return true


func branch_kind(id: int,port: String) -> String:
	if port=="fuel":
		return ""
	var kind: String = BRANCHES.find_key(Sockets.base(Sockets.route_pair(parts[id],port)[1]))
	return Hull.PASSIVE.get(kind,kind)


func split(id: int,port: String,box: int,original := {}) -> bool:
	# Insert a loose fitting. Keep each waypoint on the side where it
	# belongs, including the level of the tray shared by the two new legs.
	if not parts.has(box) or not parts.has(id) or port not in PORTS or not parts[id][port]:
		return false
	var p: Dictionary = parts[id]
	var tap: Dictionary = parts[box]
	var trunk := Sockets.family(port)
	if BRANCHES.get(tap.kind)!=Sockets.base(Sockets.route_pair(p,port)[1]) or tap[trunk] or id==box or _cycle(box,trunk,p[port]) or not Sockets.standard(tap):
		return false
	for key in Sockets.ports(tap):
		if attached(box,key):
			return false
	var to: int = p[port]
	var end: String = p.ends[port]
	var guide: Dictionary = p.guides.get(port,{})
	var jack := "b_"+Sockets.mate(BRANCHES[tap.kind])
	pin(id,port,0)
	pin(box,trunk,to,end)
	pin(id,port,box,jack)
	if guide:
		p.guides[port] = guide
		tap.guides[trunk] = guide.duplicate(true)
		var row := service_deck(box)
		if guide.bends.has(row):
			# Both legs visit the fitting's deck. Divide the original ordered
			# bends at the span closest to the player's mounting point.
			var old: Dictionary = original if original else routes.get(id,{}).get(port,{})
			var path: PackedVector2Array = old.get("plans",{}).get(row,PackedVector2Array())
			var points: Array = guide.bends[row]
			var cut := 0
			var at := Vector2(tap.x,tap.z)
			var nearest := INF
			var visited := 0
			for i in range(1,path.size()):
				while visited<points.size() and points[visited]==path[i-1]:
					visited += 1
				var dist := at.distance_to(Geometry2D.get_closest_point_to_segment(at,path[i-1],path[i]))
				if dist<nearest:
					nearest = dist
					cut = visited
			guide.bends.erase(row)
			tap.guides[trunk].bends.erase(row)
			if cut:
				guide.bends[row] = points.slice(0,cut)
			if cut<points.size():
				tap.guides[trunk].bends[row] = points.slice(cut)
		_trim_route(id,port)
		_trim_route(box,trunk)
	return true


func service_deck(id: int) -> int:
	return Hull.inner_row(parts[id].row,parts[id].x)


static func tray_contains(row: int,pt: Vector2) -> bool:
	return Router.inside(row,pt)


func _valid_route(id: int,port: String,to: int,guide: Variant,openings: Array) -> bool:
	if not accepts(id,port,to) or not guide is Dictionary or not guide.get("bends") is Dictionary or not guide.get("crossings") is Dictionary:
		return false
	var first := mini(service_deck(id),service_deck(to))
	var last := maxi(service_deck(id),service_deck(to))
	if not guide.get("diagonal",false) is bool or not guide.get("ceilings",[]) is Array:
		return false
	for deck in guide.get("ceilings",[]):
		if not deck is int or deck<first or deck>last:
			return false
	for row in guide.bends:
		if not row is int or row<first or row>last or not guide.bends[row] is Array:
			return false
		for pt in guide.bends[row]:
			if not pt is Vector2 or not tray_contains(row,pt):
				return false
	for idx in guide.crossings:
		if not idx is int or idx<first or idx>=last:
			return false
		var at = guide.crossings[idx]
		if not at is Vector3 or at.y!=Hull.PLATES[idx] or (at!=shaft(idx) and at not in openings):
			return false
	return true


func _clear_guide(id: int,port: String,guide: Dictionary,router: Router,legacy := false) -> bool:
	# Only older saves may have bends or flush penetrations under hardware.
	for deck in guide.bends.keys():
		var points: Array = guide.bends[deck]
		for i in range(points.size()-1,-1,-1):
			if not router.free_at(deck,points[i]):
				if not legacy:
					return false
				points.remove_at(i)
		if points.is_empty() and legacy:
			guide.bends.erase(deck)
	for idx in guide.crossings.keys():
		if not router.passage_clear(idx,guide.crossings[idx],_offset(id,port)):
			if not legacy:
				return false
			guide.crossings.erase(idx)
	return true


func route(id: int,port: String,to: int,guide: Dictionary) -> bool:
	if not _valid_route(id,port,to,guide,cuts) or (not editing and not _clear_guide(id,port,guide,Router.new(parts,walls))):
		return false
	if not pin(id,port,to):
		return false
	accept_detour(id,port)
	if not _has_pins(guide) and not guide.get("diagonal",false):
		parts[id].guides.erase(port)
	else:
		parts[id].guides[port] = guide.duplicate(true)
	return true


static func _has_pins(guide: Dictionary) -> bool:
	return not (guide.bends.is_empty() and guide.crossings.is_empty() and not guide.get("ceilings",[]))


func _trim_route(id: int,port: String) -> void:
	# Keep fixed points on decks still traversed after an endpoint moves.
	var to: int = parts[id][port]
	var first := mini(service_deck(id),service_deck(to))
	var last := maxi(service_deck(id),service_deck(to))
	var guide: Dictionary = parts[id].guides[port]
	for row in guide.bends.keys():
		if row<first or row>last:
			guide.bends.erase(row)
	for idx in guide.crossings.keys():
		if idx<first or idx>=last:
			guide.crossings.erase(idx)
	if guide.has("ceilings"):
		guide.ceilings = guide.ceilings.filter(func(row): return row>=first and row<=last)
	if not _has_pins(guide) and not guide.get("diagonal",false):
		parts[id].guides.erase(port)


func rotate_part(id: int,steps := 1) -> bool:
	if not parts.has(id):
		return false
	var p: Dictionary = parts[id]
	var turns := posmod(p.turns+steps,4)
	if turns==p.turns:
		return false
	if not editing and not fits(p.kind,p.row,p.x,id,p.z,true,turns):
		return false
	p.turns = turns
	release_spans(id)
	if editing and steps%2:
		Layout.cover(self,routes,id)
	return true


# A reversed jack supplies or receives a whole group. A starter reserves
# its own pulse and a closed branch is out of the rotation.
func branch_order(id: int,jack: String) -> Array:
	var p: Dictionary = parts[id]
	var trunk := Sockets.trunk_for(p,jack)
	var order_list := []
	for key in p.panel.get("priority",Distribution.JACKS):
		if Sockets.owns_line(p,key) or key in p.panel.closed:
			continue
		if Sockets.trunk_for(p,key)!=trunk and not Sockets.divided(p,jack) and not Sockets.divided(p,key):
			continue
		var line := attached(id,Sockets.branch_key(p,key))
		if line and not (p.kind=="junction" and parts[line.id].kind=="pickup"):
			order_list.append(key)
	return order_list


# One physical jack changes at a time. Other cables keep their own slot
# and manually placed bends even if the original D connection disappears.
static func _reverse_port(p: Dictionary,jack: String) -> void:
	var panel: Dictionary = p.panel
	var power: bool = p.kind=="junction"
	var current = panel.trunks.find_key(jack)
	if current:
		panel.trunks.erase(current)
		if power:
			var amount: int = panel.mix[current]
			panel.mix.erase(current)
			if panel.mix:
				var recipient = panel.mix.find_key(panel.mix.values().max())
				panel.mix[recipient] += amount
		else:
			for key in panel.via.keys():
				if panel.via[key]==current:
					panel.via.erase(key)
	else:
		var service := Sockets.service(BRANCHES[p.kind])
		for slot in Sockets.SLOTS[service]:
			if (slot==service)!=(jack=="d") or panel.trunks.has(slot):
				continue
			panel.trunks[slot] = jack
			if power:
				panel.mix[slot] = 0 if panel.mix else 100
			else:
				panel.via.erase(jack)
			break
	if p.kind=="manifold":
		if panel.has("split"):
			panel.split.erase(jack)
			if not panel.split or panel.trunks.size()<2:
				panel.erase("split")
		if panel.has("outlet_weights"):
			panel.outlet_weights.erase(jack)
			if not panel.outlet_weights or panel.trunks.size()<2:
				panel.erase("outlet_weights")
	panel.closed.erase(jack)
	panel.limits[jack] = 100


# Supply preference is independent of the order in which loads are served.
func source_order(id: int) -> Array:
	var p: Dictionary = parts[id]
	var result := []
	for jack in p.panel.get("source_order",Sockets.JACKS):
		if Sockets.owns_line(p,jack):
			result.append(jack)
	return result


static func _promote(panel: Dictionary,setting: String,jack: String,order_list: Array) -> bool:
	if jack not in order_list or order_list.size()<2:
		return false
	var order_all: Array = panel.get(setting,Sockets.JACKS).duplicate()
	order_all.erase(jack)
	if order_list[0]==jack:
		order_all.append(jack)
	else:
		order_all.push_front(jack)
	panel[setting] = order_all
	return true


func adjust(id: int, action: String) -> bool:
	if not parts.has(id):
		return false
	var p: Dictionary = parts[id]
	if action in ["turn","flip"]:
		return rotate_part(id,2 if action=="flip" else 1)
	if p.kind in Hull.PASSIVE:
		return false
	if action.begins_with("mode_") or action.begins_with("rank_") or action.begins_with("weight_"):
		if not controller(p.kind):
			return false
		var jack := action.right(1)
		if action.begins_with("mode_"):
			var mode := action.trim_prefix("mode_")
			if mode not in ["limits","priority","shares"] or mode==p.panel.get("allocation","limits"):
				return false
			p.panel.allocation = mode
		elif jack not in Distribution.JACKS or jack not in branch_order(id,jack):
			return false
		elif action.begins_with("rank_"):
			if not _promote(p.panel,"priority",jack,branch_order(id,jack)):
				return false
		else:
			var weights: Dictionary = p.panel.get_or_add("weights",{})
			weights[jack] = weights.get(jack,1)%9+1
		links_dirty = true
		return true
	match action:
		"input_a","input_b","input_c","input_d":
			if not controller(p.kind):
				return false
			var jack := action.right(1)
			if attached(id,Sockets.branch_key(p,jack)):
				return false
			_reverse_port(p,jack)
		"split_a","split_b","split_c","split_d":
			var jack := action.right(1)
			if p.kind!="manifold" or p.panel.trunks.size()<2 or Sockets.owns_line(p,jack):
				return false
			if Sockets.divided(p,jack):
				p.panel.split.erase(jack)
				if not p.panel.split:
					p.panel.erase("split")
			else:
				p.panel.get_or_add("split",[]).append(jack)
		"outlet_a","outlet_b","outlet_c","outlet_d":
			var jack := action.right(1)
			if p.kind!="manifold" or not p.panel.has("split") or not Sockets.owns_line(p,jack):
				return false
			var weights: Dictionary = p.panel.get_or_add("outlet_weights",{})
			weights[jack] = weights.get(jack,1)%9+1
		"divert_a","divert_b","divert_c","divert_d":
			var jack := action.right(1)
			if not controller(p.kind) or p.kind=="junction" or p.panel.trunks.size()<2 or Sockets.owns_line(p,jack):
				return false
			if Sockets.divided(p,jack):
				return adjust(id,"split_"+jack)
			p.panel.erase("source_priority")
			var slots := Sockets.trunks(p)
			var index := slots.find(Sockets.trunk_for(p,jack))
			var next: String = slots[(index+1)%slots.size()]
			if next==p.panel.trunks.keys()[0]:
				p.panel.via.erase(jack)
			else:
				p.panel.via[jack] = next
		"source_priority","source_manual","source_a","source_b","source_c","source_d":
			if p.kind not in ["junction","plasma_tap"]:
				return false
			if action=="source_manual":
				p.panel.erase("source_priority")
			else:
				if action!="source_priority" and not _promote(p.panel,"source_order",action.right(1),source_order(id)):
					return false
				p.panel.source_priority = true
		"share_up","share_down","prefer_main","prefer_extra","share_half","more_a","more_b","more_c","more_d","less_a","less_b","less_c","less_d","prefer_a","prefer_b","prefer_c","prefer_d":
			if p.kind!="junction" or not PowerGrid.adjust_mix(p,action):
				return false
		"guard":
			if p.kind!="junction":
				return false
			p.panel.guard = not p.panel.guard
		"limit_a","limit_b","limit_c","limit_d","isolate_a","isolate_b","isolate_c","isolate_d":
			if not controller(p.kind):
				return false
			var jack := action.right(1)
			if action.begins_with("limit"):
				if Sockets.owns_line(p,jack):
					return false
				var setting: int = p.panel.limits[jack]
				p.panel.limits[jack] = 100 if setting==25 else setting-25
			elif jack in p.panel.closed:
				p.panel.closed.erase(jack)
			else:
				p.panel.closed[jack] = 0
		"toggle":
			if p.service>0:
				return false
			if p.trip:
				if p.temp>COLD:
					return false
				p.trip = false
				p.on = p.kind!="chamber"
			elif p.kind=="chamber":
				if p.on or p.start_left>0:
					p.on = false
					p.start_left = 0.0
				else:
					if links_dirty:
						solve()
					if start_blocker(id):
						return false
					p.start_left = START_SECONDS
			else:
				p.on = not p.on
		"fill","empty":
			if p.kind!="tank":
				return false
			p.dial = 1.0 if action=="fill" else 0.0
		"up","down":
			var step := 0.5 if p.kind=="bunk" else 0.1
			p.dial = clampf(snappedf(p.dial+(step if action=="up" else -step),step),0,1)
		"service":
			if p.service>0 or p.health>=1.0:
				return false
			p.service = 8.0
		_: return false
	links_dirty = true
	return true


func socket(id: int,key: String) -> Vector2:
	return Sockets.elevation(parts[id],key)


func port_at_hull(id: int,key: String) -> bool:
	var p: Dictionary = parts[id]
	var tip := Sockets.point(p,key)
	return p.row<5 and not Router.inside(p.row,Vector2(tip.x,tip.z))


func _offset(id: int,port: String) -> int:
	port = Sockets.family(port)
	if port=="fuel":
		return 6
	if port=="reactor":
		return KIT[parts[id].kind].offset
	return -3 if Sockets.family(port)=="feed" else 3


func _run(a: int,b: int,port: String,router: Router) -> Dictionary:
	var pa: Dictionary = parts[a]
	var pb: Dictionary = parts[b]
	var ra := service_deck(a)
	var rb := service_deck(b)
	var offset := _offset(a,port)
	var pair := Sockets.route_pair(pa,port)
	var start := Sockets.point(pa,pair[1])
	var end_key: String = pa.ends.get(port,pair[2])
	var finish := Sockets.point(pb,end_key)
	var family := Sockets.family(port)
	var drop: float = KIT[pa.kind].drop if family=="reactor" else (0.019 if family=="loop" else 0.005)
	var entry := router.terminal(ra,a,Vector2(start.x,start.z))
	var end := router.terminal(rb,b,Vector2(finish.x,finish.z))
	var guide: Dictionary = pa.guides.get(port,{"bends":{},"crossings":{}})
	var ceilings: Array = guide.get("ceilings",[])
	var diagonal: bool = guide.get("diagonal",false)
	# Compare openings using the actual detour on each deck. The vertical
	# distance depends on the chosen levels, but not on the gate location.
	var paths := [{"at":entry,"cost":0.0,"via":{},"plans":{}}]
	var step := signi(rb-ra)
	var row := ra
	while true:
		var idx := mini(row,row+step)
		var gates := []
		if row==rb:
			gates = [Vector3(end.x,0,end.y)]
		elif guide.crossings.has(idx):
			gates = [guide.crossings[idx]]
		else:
			gates.append(shaft(idx))
			for h in cuts:
				if h.y==Hull.PLATES[idx]:
					gates.append(h)
		var candidates := []
		for gate in gates:
			if row!=rb and not router.passage_clear(idx,gate,offset):
				continue
			var dest := Vector2(gate.x+(offset if row!=rb else 0),gate.z)
			var best := {}
			for opt in paths:
				var leg := router.section(row,opt.at,dest,guide.bends.get(row,[]),diagonal)
				if not leg:
					continue
				var cost: float = opt.cost+leg.cost
				if not best or cost<best.cost:
					best = {"at":dest,"cost":cost,"via":opt.via.duplicate(),"plans":opt.plans.duplicate()}
					best.plans[row] = leg.path
					if row!=rb:
						best.via[idx] = gate
			if best:
				candidates.append(best)
		if not candidates:
			return {}
		paths = candidates
		if row==rb:
			break
		row += step
	# The two socket tips are the actual endpoints. Exterior mounts may
	# need an additional leg over the skin to reach the nearest clear deck.
	var plans: Dictionary = paths[0].plans
	var path := PackedVector3Array([start])
	if pa.row>=5:
		path.append(Vector3(entry.x,start.y,start.z))
		path.append(Vector3(entry.x,start.y,entry.y))
	elif not router.drawing_only:
		path.append(Vector3(start.x,ServiceSpace.height(ra,ra in ceilings)+offset,start.z))
	for deck in plans:
		var y := ServiceSpace.height(deck,deck in ceilings)+offset
		for pt in plans[deck]:
			path.append(Vector3(pt.x,y,pt.y))
	if pb.row>=5:
		path.append(Vector3(end.x,finish.y,end.y))
		path.append(Vector3(end.x,finish.y,finish.z))
	elif not router.drawing_only:
		path.append(Vector3(finish.x,ServiceSpace.height(rb,rb in ceilings)+offset,finish.z))
	path.append(finish)
	var side := PackedVector2Array()
	var axes := Vector3.ZERO
	var metres := 0.0
	for i in path.size():
		if i:
			var delta := path[i]-path[i-1]
			axes += delta.abs()
			metres += delta.length()*Hull.METRES
		var pt := Vector2(path[i].x,path[i].y)
		if i==0:
			pt = Sockets.elevation(pa,pair[1])
		elif i==path.size()-1:
			pt = Sockets.elevation(pb,end_key)
		if side.is_empty() or pt!=side[-1]:
			side.append(pt)
	axes *= Hull.METRES
	return {"to":b,"from_socket":pair[1],"to_socket":end_key,"line":side,"path":path,"plans":plans,"axes":axes,"length":metres,"drop":drop,"eff":1.0/(1.0+metres*drop),
		"crossings":paths[0].via,"ceilings":ceilings.duplicate(),"manual":_has_pins(guide),"diagonal":diagonal}


func _reactors() -> void:
	# Each module has one manual link. Parallel branches add their delivered
	# ratings. All three stages must support the same burn in a chamber.
	reactor_capacity = 0.0
	for id in parts:
		var p: Dictionary = parts[id]
		if p.kind=="chamber":
			p.control_loads = {"injector":0.0,"field":0.0,"pickup":0.0,"chamber":CONTROL_KW.chamber}
			p.stages = {"injector":0.0,"field":0.0,"pickup":0.0,
				"chamber":KIT.chamber.rating*p.dial*p.health if not p.trip and p.service<=0 else 0.0}
	for id in parts:
		var p: Dictionary = parts[id]
		if p.kind not in MODULES:
			continue
		p.delivered = 0.0
		var vessel := endpoint(id,"reactor")
		if vessel and active(id):
			var setting: float = p.dial*p.health
			if p.kind=="injector":
				setting = minf(setting,fuel_limit(id))
			p.delivered = KIT[p.kind].rating*setting*reach(id,"reactor")*routes[id].reactor.regulation
			parts[vessel].stages[p.kind] += p.delivered
			if p.delivered>0:
				parts[vessel].control_loads[p.kind] += CONTROL_KW[p.kind]
	for p in parts.values():
		if p.kind=="chamber":
			var potential: float = p.stages.values().min()
			p.bottleneck = p.stages.find_key(potential)
			p.controls = 0.0
			for kw in p.control_loads.values():
				p.controls += kw
			p.start_need = IGNITION_KW+p.controls
			p.burn_limit = potential if p.on and potential>p.controls else 0.0
			reactor_capacity += p.burn_limit


func supplying(id: int) -> bool:
	var p: Dictionary = parts[id]
	if p.kind=="pickup":
		return p.delivered>0 and parts[endpoint(id,"reactor")].burn_limit>0
	if p.kind in BRANCHES:
		if not active(id):
			return false
		for slot in Sockets.trunks(p):
			var source := endpoint(id,slot)
			if source and not Sockets.closed(p,slot) and supplying(source):
				return true
		return false
	return active(id)


# Plasma from different chambers stays separate. In priority mode all
# pickups follow the first running chamber, with a cold path for ignition.
func _plasma_inlet(id: int) -> String:
	var p: Dictionary = parts[id]
	if p.has("selected_inlet"):
		return p.selected_inlet
	var fallback := ""
	for jack in source_order(id):
		var slot: String = p.panel.trunks.find_key(jack)
		if Sockets.closed(p,slot):
			continue
		var run: Dictionary = routes[id].get(slot,{})
		while run:
			var next: Dictionary = parts[run.to]
			if next.kind=="chamber":
				if active(run.to):
					p.selected_inlet = slot
					return slot
				if not fallback:
					fallback = slot
				break
			var outlet: String = run.to_socket[0]
			if not active(run.to) or outlet in next.get("panel",{}).get("closed",{}):
				break
			var via := _plasma_inlet(run.to) if next.get("panel",{}).get("source_priority",false) else Sockets.trunk_for(next,outlet)
			if Sockets.closed(next,via):
				break
			run = routes[run.to].get(via,{})
	p.selected_inlet = fallback
	return fallback


# Only connected, open returns take a share. A stopped pump still owns
# its assignment until the engineer isolates the outlet.
func outlet_weights(id: int) -> Dictionary:
	var p: Dictionary = parts[id]
	var weights: Dictionary = p.panel.get("outlet_weights",{})
	var open := {}
	for slot in Sockets.trunks(p):
		if endpoint(id,slot):
			open[slot] = weights.get(p.panel.trunks[slot],1)
	return open


# Follow each hot return to its pump(s). The wiring is acyclic. Cache the
# downstream paths on their physical run and keep a distinct request per
# path, even when two branches later rejoin at the same pump.
func _connect_return(id: int,port: String) -> void:
	var run: Dictionary = routes[id].get(port,{})
	if not run or run.has("returns"):
		return
	run.returns = []
	run.legs = []
	run.boxes = []
	run.source = 0
	run.transfer = 0.0
	run.regulation = 0.0
	if Sockets.closed(parts[id],port):
		return
	var next: int = run.to
	var box: Dictionary = parts[next]
	if box.kind=="pump":
		run.source = next
		run.regulation = 1.0
		run.transfer = run.eff
		run.returns.append({"pump":next,"weight":1.0,"transfer":run.eff,"legs":[]})
		return
	var jack: String = run.to_socket[0]
	var panel: Dictionary = box.get("panel",{})
	if not active(next) or jack in panel.get("closed",{}):
		return
	var outputs := {}
	if Sockets.divided(box,jack):
		for slot in Sockets.trunks(box):
			_connect_return(next,slot)
		outputs = outlet_weights(next)
	else:
		var via := Sockets.trunk_for(box,jack)
		_connect_return(next,via)
		if endpoint(next,via):
			outputs[via] = 1
	var total := 0.0
	for weight in outputs.values():
		total += weight
	var limit: float = panel.get("limits",{}).get(jack,100)/100.0
	for slot in outputs:
		var tail: Dictionary = routes[next][slot]
		var fraction: float = limit*outputs[slot]/total*tail.regulation
		run.regulation += fraction
		var leg := {"box":next,"port":slot,"jack":jack}
		for path in tail.returns:
			var transfer: float = run.eff*fitting_eff(box.kind,jack)*path.transfer
			run.returns.append({"pump":path.pump,"weight":fraction*path.weight,
				"transfer":transfer,"legs":[leg]+path.legs})
	for path in run.returns:
		path.weight /= run.regulation
		run.transfer += path.transfer*path.weight
		if not run.source:
			run.source = path.pump
			run.legs = path.legs
		for leg in path.legs:
			if leg.box not in run.boxes:
				run.boxes.append(leg.box)


func return_paths(id: int) -> Array:
	return routes[id].get("loop",{}).get("returns",[])


func _connect() -> void:
	conflicts = Layout.structure(self) if editing else []
	var sketch: Router
	var router := Router.new(parts,walls)
	router.prepare(parts,cuts)
	routes.clear()
	managed.clear()
	ranked_feeds.clear()
	for id in parts:
		routes[id] = {}
		var p: Dictionary = parts[id]
		if p.kind=="plasma_tap":
			p.erase("selected_inlet")
		if p.kind=="junction" and p.panel.get("source_priority",false) and p.panel.trunks.size()>1:
			ranked_feeds.append(id)
			managed.feed = true
		if controller(p.kind) and p.panel.get("allocation","limits")!="limits":
			managed[Sockets.service(BRANCHES[p.kind])] = true
		if p.kind in ENGINES:
			p.clearance = _clearance(id)
		for port in PORTS:
			if p[port]:
				var run := _run(id,p[port],port,router)
				if editing and not run:
					conflicts.append(Layout.blocked(self,router,id,port))
					# Retain the handles on a blocked cable so it can be
					# edited from either end. Never run a ship on this path.
					if not sketch:
						sketch = Router.new({})
						sketch.drawing_only = true
					run = _run(id,p[port],port,sketch)
					if run:
						run.blocked = true
				if run:
					routes[id][port] = run
	if displaced:
		Layout.review_spans(self,router)
	# A shared trunk occupies space once. Apply the resulting bridge and
	# crowding losses before multiplying the legs of each complete path.
	space = ServiceSpace.new(routes,laid_trays)
	for id in routes:
		if parts[id].kind=="plasma_tap" and parts[id].panel.get("source_priority",false):
			_plasma_inlet(id)
	for id in routes:
		for port in routes[id]:
			var run: Dictionary = routes[id][port]
			if Sockets.base(run.from_socket)=="hot_out":
				_connect_return(id,port)
				continue
			run.transfer = run.eff
			run.boxes = []
			# Regulation scales the requested service. Counting it as a
			# transmission loss would increase draw on a throttled circuit.
			run.regulation = 1.0
			if port in PowerGrid.INPUTS:
				continue
			run.legs = []
			var leg: Dictionary = run
			var next: int = run.to
			if Sockets.closed(parts[id],port):
				run.regulation = 0.0
				run.source = 0
				run.transfer = 0.0
				continue
			while parts[next].kind in BRANCHES:
				var box: Dictionary = parts[next]
				var jack: String = leg.to_socket[0]
				if controller(box.kind):
					run.regulation *= 0.0 if jack in box.panel.closed else box.panel.limits[jack]/100.0
				var via := Sockets.trunk_for(box,jack)
				if Sockets.closed(box,via):
					run.regulation = 0.0
				if not run.regulation or not active(next) or not peer(next,via):
					next = 0
					run.transfer = 0.0
					break
				run.boxes.append(next)
				run.legs.append({"box":next,"port":via,"jack":jack})
				run.transfer *= fitting_eff(box.kind,jack)
				leg = routes[next][via]
				run.transfer *= leg.eff
				next = leg.to
			run.source = next
	_reactors()
	PowerGrid.new(self).connect_grid()
	_power_order = order
	links_dirty = false


func endpoint(id: int,port: String) -> int:
	return routes[id][port].source if routes[id].has(port) else 0


func reach(id: int,port: String) -> float:
	return routes[id][port].transfer if routes[id].has(port) else 0.0


func peer(id: int, port: String) -> int:
	return routes[id][port].to if routes[id].has(port) else 0


func _clearance(id: int) -> float:
	# A four-metre free plume beyond a hull clamp. Check the fixed shell
	# and other clamps in the direction the nozzle actually points.
	var p: Dictionary = parts[id]
	var distance := 80.0
	# Exterior mounts sit on a centreline rail. A transverse jet vents
	# across the beam, clear of the other clamps on that rail.
	if p.row<5 or p.turns%2:
		return distance
	var dir := 1.0 if p.turns==2 else -1.0
	var start := position(id)+Vector2(dir*KIT[p.kind].width*0.5,0)
	for other in parts:
		if other==id or parts[other].row!=p.row:
			continue
		var box := rect(other).grow(4)
		if start.y>=box.position.y and start.y<=box.end.y:
			var gap := (box.position.x-start.x if dir>0 else start.x-box.end.x)
			if gap>=0:
				distance = minf(distance,gap)
	for step in range(0,80,2):
		var x := start.x+dir*step
		if x<160 or x>1350:
			break
		var height := Hull.skin(p.row,x)
		if (p.row==5 and start.y+6>height) or (p.row==6 and start.y-6<height):
			return minf(distance,step)
	return distance


func exhaust(id: int) -> float:
	# A nozzle at the aft lip or on a free clamp vents directly. A drive
	# farther inboard needs a longer exhaust trunk, in either direction.
	var p: Dictionary = parts[id]
	if p.row>=5:
		return 0.25+0.75*p.clearance/80.0
	var distance: float
	if p.turns%2:
		distance = Hull.half_beam(p.row,p.x)+(p.z if p.turns==1 else -p.z)
	else:
		distance = p.x-Hull.SPANS[p.row][0][0] if p.turns==0 else Hull.SPANS[p.row][1][1]-p.x
	var duct := maxf(0,distance-KIT[p.kind].width/2.0-6)
	return 1.0/(1+duct*0.00135)


func solve() -> void:
	if links_dirty:
		_connect()
	elif ranked_feeds and order!=_power_order:
		PowerGrid.new(self).connect_grid()
		_power_order = order
	_power()
	_heat()
	_motion()


func start_power_problem(tap: int) -> String:
	var p: Dictionary = parts[tap]
	if not p.feed:
		return "Connect power to pickup %02d for ignition." % tap
	var line: Dictionary = p.start_line
	if not line or not line.paths:
		var upstream: Dictionary = parts[p.feed]
		if upstream.kind=="junction":
			var jack: String = p.ends.feed[0]
			if jack in upstream.panel.closed:
				return "Panel %02d · Reopen output %s" % [p.feed,jack.to_upper()]
			if not active(p.feed):
				return "Panel %02d is offline" % p.feed
		return "Check the power feed to pickup %02d" % tap
	if not line.live:
		var id: int = line.paths[0].source
		if parts[id].kind=="pickup":
			return "Pickup %02d needs independent power to start." % tap
		if not fuel_source(id):
			return "Generator %02d needs a filled H₂ tank." % id
		return "Generator %02d offline. Check panel inputs." % id
	if line.regulation<1:
		for path in line.paths:
			for leg in path.legs:
				var panel: Dictionary = parts[leg.box]
				if panel.kind=="junction" and panel.panel.limits[leg.jack]<100:
					return "Panel %02d · Raise %s from %d%% to 100%%" % [leg.box,leg.jack.to_upper(),panel.panel.limits[leg.jack]]
		return "Check panel limits feeding pickup %02d" % tap
	return ""


func start_blocker(id: int) -> String:
	var p: Dictionary = parts[id]
	if p.trip:
		return "Thermal cutout. Cool below 58 °C and reset the chamber."
	if p.service>0:
		return "Wait for the overhaul to finish."
	if not p.stages[p.bottleneck]:
		if p.bottleneck=="injector":
			return "No fuel at the chamber. Connect a filled H₂ tank to an injector and link its outlet to the chamber."
		return "Check the %s. All four reactor stages need capacity." % KIT[p.bottleneck].title.to_lower()
	if p.stages[p.bottleneck]<=p.controls:
		return "The core needs more than %.2f kW just to sustain its controls. Raise the limiting stage." % p.controls
	if not p.starter:
		return "Connect a power panel or generator to the power input of a pickup on this chamber."
	var problem := start_power_problem(p.starter)
	if problem:
		return problem
	if p.start_kw+0.000001<p.start_need:
		return "Only %.2f of %.2f kW at pickup %02d. Raise supply, shed an essential load or shorten the run." % [p.start_kw,p.start_need,p.starter]
	return ""


func _starters() -> void:
	# Reserve active starts first, once per chamber. Later starts see the
	# reduced headroom even when their cables share a source upstream.
	var taps := {}
	for id in parts:
		var tap: Dictionary = parts[id]
		if tap.kind=="pickup" and tap.delivered and tap.feed:
			taps.get_or_add(endpoint(id,"reactor"),[]).append(id)
	for starting in [true,false]:
		for core in taps:
			var p: Dictionary = parts[core]
			if (p.start_left>0)!=starting:
				continue
			for id in taps[core]:
				var tap: Dictionary = parts[id]
				tap.start_available = PowerGrid.start_capacity(self,id)
				if not p.starter or tap.start_available>p.start_kw:
					p.starter = id
					p.start_kw = tap.start_available
			if not starting or start_blocker(core):
				continue
			var pickup: Dictionary = parts[p.starter]
			pickup.ignition = p.start_need
			controls_kw += p.controls
			for path in pickup.start_line.paths:
				PowerGrid.deliver(self,path,p.start_need*path.weight,true)


func fuel_kg_per_hour() -> float:
	# Meter the output of actual sources, including cable losses and ignition.
	# Pickups and panels only pass this power along.
	return reactor_load*KIT.chamber.kg_per_kwh+generator_load*KIT.aux.kg_per_kwh


# Compare a full drive order with the live one using identical priorities.
static func power_fraction(source: Dictionary,engine: bool,full := false) -> float:
	var available: float = source.limit
	if source.kind=="chamber":
		available -= source.controls
	var total: float = source.get("full_essential",source.essential) if full else source.essential
	if engine:
		available = maxf(0,available-total)
		total = source.full_motors if full else source.motors
	elif source.ignition:
		# Ignition already drew its full pulse. Share only what remains.
		available = maxf(0,available-source.ignition)
		total -= source.ignition
	return minf(1.0,available/maxf(total,0.0001))


func generator_capacity(id: int) -> float:
	var p: Dictionary = parts[id]
	return KIT.aux.kw*minf(p.health*p.dial,fuel_limit(id)) if active(id) else 0.0


func _power() -> void:
	capacity = reactor_capacity
	reactor_load = 0
	controls_kw = 0.0
	generator_load = 0
	demand = 0
	draw = 0
	loss = 0
	for id in parts:
		var p: Dictionary = parts[id]
		p.output = 0.0
		if p.kind in BRANCHES:
			p.through = {}
		p.want = 0.0
		p.kw = 0.0
		p.full_kw = 0.0
		p.util = 0.0
		p.limit = 0.0
		p.essential = 0.0
		p.motors = 0.0
		p.full_motors = 0.0
		if ranked_feeds and (p.kind in SOURCES or p.kind=="chamber"):
			p.full_essential = 0.0
		else:
			p.erase("full_essential")
		p.bus = 0
		p.ignition = 0.0
		if p.kind in ["junction","splice"]:
			p.requested_kw = 0.0
		if p.kind=="junction":
			p.intake = {}
			for slot in PowerGrid.INPUTS:
				p.intake[slot] = 0.0
		if p.kind=="tank" or p.kind in FUEL_USERS:
			p.kg_h = 0.0
		if p.kind=="chamber":
			p.limit = p.burn_limit
			# Keep the local servos and protection alive before exporting
			# power. Cold starts pay these loads through the starter instead.
			if p.limit:
				p.kw = p.controls
				controls_kw += p.controls
				draw += p.controls
				demand += p.controls
			p.starter = 0
			p.start_kw = 0.0
		elif p.kind=="pickup":
			p.start_available = 0.0
			var vessel := endpoint(id,"reactor")
			if p.delivered>0 and parts[vessel].burn_limit>0:
				p.bus = vessel
		elif p.kind=="aux":
			if active(id):
				p.bus = id
				p.limit = generator_capacity(id)
				capacity += p.limit
	for id in parts:
		var p: Dictionary = parts[id]
		if p.kind in SOURCES or not KIT[p.kind].has("kw") or not active(id):
			continue
		PowerGrid.request(self,id)
	# Existing essentials first, then ignition, then propulsion.
	_starters()
	PowerGrid.allocate(self)
	if "feed" in managed:
		PowerGrid.allocate(self,true)
	var dispatch := Distribution.new()
	for id in parts:
		var p: Dictionary = parts[id]
		if p.kind in MODULES and p.delivered>0:
			var vessel: Dictionary = parts[endpoint(id,"reactor")]
			p.output = vessel.kw*p.delivered/vessel.stages[p.kind]
			if "reactor" in managed:
				dispatch.add(parts,routes[id].reactor.legs,p,"output",p.delivered)
	dispatch.apply()
	for id in parts:
		var p: Dictionary = parts[id]
		if p.kind=="aux":
			generator_load += p.kw
			p.util = p.kw/KIT[p.kind].kw
		elif p.kind=="chamber":
			reactor_load += p.kw
			p.util = p.kw/KIT.chamber.rating
		elif p.kind=="junction" and p.panel.get("source_priority",false) and p.kw:
			# An ignition pulse may bring another feed out of standby.
			p.active_inputs = p.intake.keys().filter(func(slot): return p.intake[slot]>0)
			p.mixing = p.active_inputs.size()>1
		elif p.kind in MODULES and p.delivered>0:
			_meter_boxes(routes[id].reactor,"output",p.output)
			p.util = p.output/(KIT[p.kind].rating*reach(id,"reactor"))
		if p.kind in FUEL_USERS:
			var tank := fuel_source(id)
			if tank:
				# Charge each tank for its injector’s actual share of the burn.
				p.kg_h = p.kw*KIT.aux.kg_per_kwh if p.kind=="aux" else p.output*KIT.chamber.kg_per_kwh
				parts[tank].kg_h += p.kg_h
	_fuel_state()


func _fuel_state() -> void:
	fuel_kg = 0.0
	hours_to_dry = INF
	first_dry = 0
	for id in parts:
		var tank: Dictionary = parts[id]
		if tank.kind!="tank":
			continue
		var kg: float = tank.dial*KIT.tank.kg
		fuel_kg += kg
		if tank.kg_h>0 and kg/tank.kg_h<hours_to_dry:
			first_dry = id
			hours_to_dry = kg/tank.kg_h


# Hold the present thrust and flow rates fixed. A dry tank changes the
# network, so no extrapolation beyond that first interruption is valid.
func burn_preview(fraction: float) -> Dictionary:
	var hours := hours_to_dry*clampf(fraction,0,1) if first_dry else 0.0
	var used := 0.0
	var moment := Vector3.ZERO
	for id in parts:
		var p: Dictionary = parts[id]
		if p.kind=="tank" and p.kg_h>0:
			var tonnes := minf(p.dial*KIT.tank.kg,p.kg_h*hours)/1000.0
			var arm := cg-position(id)
			moment += Vector3(arm.x,arm.y,cg_z-p.z)*tonnes
			used += tonnes
	var shift := moment*(Hull.METRES/(mass-used))
	var axial := thrust/balance
	var load := Vector3(torque-axial*shift.y,yaw-axial*shift.z+lateral_thrust*shift.x,roll-lateral_thrust*shift.y)
	return {"hours":hours,"mass":mass-used,"shift":shift,"kg":maxf(0,fuel_kg-used*1000),
		"balance":_trim_factor(control-load.length())}


func _burn_fuel() -> void:
	for id in parts:
		var tank: Dictionary = parts[id]
		if tank.kind!="tank" or tank.kg_h<=0:
			continue
		var kg: float = tank.dial*KIT.tank.kg
		var amount := minf(kg,tank.kg_h*STEP/3600.0)
		fuel_used_kg += amount
		tank.dial = (kg-amount)/KIT.tank.kg
		if not tank.dial:
			links_dirty = true
			warning = "H₂ tank %02d empty. Check its lines in Fuel." % id


func _meter_boxes(run: Dictionary,metric: String,kw: float) -> void:
	for leg in run.legs:
		var box: Dictionary = parts[leg.box]
		box[metric] += kw
		box.through[leg.port] = box.through.get(leg.port,0.0)+kw


static func through_flow(p: Dictionary,port: String) -> float:
	if Sockets.family(port)=="feed":
		if p.kind=="junction":
			return p.intake[port]
		return p.ignition if p.kind=="pickup" else p.kw
	if port=="fuel":
		return p.kg_h
	if p.kind in BRANCHES:
		return p.through.get(port,0.0)
	return p.output if port=="reactor" else p.cool


func _heat() -> void:
	hottest = 0
	for id in parts:
		var p: Dictionary = parts[id]
		p.cool = 0.0
		p.heat = 0.0
		p.need = 0.0
		p.flow = 0.0
		p.rate = 0.0
		if p.kind=="fins" and active(id):
			p.limit = (FIN_KW if p.row>=5 else INTERNAL_FIN_KW)*p.dial*p.health
		if KIT[p.kind].has("heat"):
			p.heat = KIT[p.kind].heat*pow(p.util,1.22)
			if p.kind in ENGINES:
				p.heat *= 2.0-exhaust(id)
			p.need = maxf(p.temp-AMBIENT,0.0)*0.62
			if not hottest or p.temp>parts[hottest].temp:
				hottest = id
	for id in parts:
		var p: Dictionary = parts[id]
		var to := endpoint(id,"loop")
		if not to or p.kind in BRANCHES:
			continue
		if p.kind=="pump":
			p.limit = PUMP_KW*p.util*reach(id,"loop")*routes[id].loop.regulation
		else:
			p.need *= routes[id].loop.regulation
			for path in return_paths(id):
				path.ask = p.need*path.weight
				parts[path.pump].need += path.ask
	for id in parts:
		var p: Dictionary = parts[id]
		var sink := endpoint(id,"loop")
		if p.kind=="pump" and sink:
			parts[sink].need += minf(p.limit,p.need)
	var sinks := Distribution.new()
	for id in parts:
		var p: Dictionary = parts[id]
		if p.kind=="pump":
			var sink := endpoint(id,"loop")
			if sink:
				var cooler: Dictionary = parts[sink]
				var request := minf(p.limit,p.need)
				p.flow = request*minf(1, cooler.limit/maxf(0.001,cooler.need))
				if "loop" in managed:
					sinks.add(parts,routes[id].loop.legs,p,"flow",request)
	sinks.apply()
	var returns := Distribution.new()
	for id in parts:
		if not KIT[parts[id].kind].has("heat"):
			continue
		for path in return_paths(id):
			var pump: Dictionary = parts[path.pump]
			path.grant = path.ask*minf(1,pump.flow/maxf(0.001,pump.need))
			if "loop" in managed:
				returns.add(parts,path.legs,path,"grant",path.ask)
	returns.apply()
	for id in parts:
		var p: Dictionary = parts[id]
		if not KIT[p.kind].has("heat"):
			continue
		for path in return_paths(id):
			path.removed = path.grant*path.transfer
			p.cool += path.removed
			parts[path.pump].cool += path.removed
			_meter_boxes(path,"cool",path.removed)
			var sink := endpoint(path.pump,"loop")
			if sink:
				parts[sink].cool += path.removed
				_meter_boxes(routes[path.pump].loop,"cool",path.removed)
		var passive: float = (p.temp-AMBIENT)*(0.087 if p.row>=5 else 0.026)
		p.rate = (p.heat-p.cool-passive)/(3.8 if p.kind in ["chamber","drive"] else 2.0)


func part_mass(id: int) -> float:
	var p: Dictionary = parts[id]
	if p.kind=="tank":
		return KIT.tank.mass+KIT.tank.kg*p.dial/1000.0
	return 0.4+PAYLOAD_T*p.dial if p.kind=="cargo" else KIT[p.kind].mass


# All gyros share a steering limit. Pool effective power before applying
# diminishing returns so splitting a load or changing fit order has no benefit.
# Full units add 9, 4.5, 2.25 ... kN·m. A partial unit buys its fraction.
static func gyro_authority(units: float) -> float:
	var whole := floorf(units)
	var scale := pow(0.5,whole)
	return GYRO_AUTHORITY*(2.0*(1.0-scale)+(units-whole)*scale)


func next_gyro_gain() -> float:
	return gyro_authority(gyro_units+1.0)-control


func steering_demand() -> float:
	return Vector3(torque,yaw,roll).length()


func steering_margin() -> float:
	return control-steering_demand()


static func _trim_factor(margin: float) -> float:
	return 1.0/(1.0+maxf(0,-margin)/45.0)


func _motion() -> void:
	mass = 37.0
	cg = Vector2(760,436)*mass
	mass += space.kg/1000.0
	cg += Vector2(space.moment.x,space.moment.y)/1000.0
	cg_z = space.moment.z/1000.0
	isolation_hardware()
	crew = 0
	freight = 0
	breathing = 0
	gyro_kw = 0.0
	gyro_units = 0.0
	for id in parts:
		var p: Dictionary = parts[id]
		var t := part_mass(id)
		match p.kind:
			"cargo": freight += p.dial
			"bunk": crew += roundi(p.dial*2)
			"air":
				p.output = p.util*6.0
				breathing += p.output
			"helm":
				gyro_kw += p.kw
				gyro_units += p.util
		mass += t
		cg += position(id)*t
		cg_z += p.z*t
	cg /= mass
	cg_z /= mass
	control = gyro_authority(gyro_units)
	thrust = 0.0
	lateral_thrust = 0.0
	torque = 0.0
	yaw = 0.0
	roll = 0.0
	for id in parts:
		var p: Dictionary = parts[id]
		if p.kind=="helm" and gyro_units>0:
			p.output = control*p.util/gyro_units
		elif p.kind in ENGINES:
			var axis: Vector2 = Hull.FORWARD[p.turns]
			var force: float = KIT[p.kind].kn*p.util*exhaust(id)
			p.output = axis.x*force
			p.lateral = axis.y*force
			thrust += p.output
			lateral_thrust += p.lateral
			var arm := (position(id)-cg)*Hull.METRES
			torque += p.output*arm.y
			yaw += p.output*(p.z-cg_z)*Hull.METRES-p.lateral*arm.x
			roll += p.lateral*arm.y
	# Only axial thrust contributes to passage time. All three moments
	# compete for the same gyro authority.
	balance = _trim_factor(steering_margin())
	thrust *= balance


func _protect(load_id: int) -> void:
	# Each live path opens at its nearest armed guard. Shared downstream
	# guards cut the branch once, even with two sources.
	var p_load: Dictionary = parts[load_id]
	var line: Dictionary = p_load.start_line if p_load.kind=="pickup" and p_load.ignition else routes[load_id].feed
	for path in line.paths:
		for leg in path.legs:
			var p: Dictionary = parts[leg.box]
			if p.kind!="junction" or not p.panel.guard:
				continue
			var jack: String = leg.jack
			if jack not in p.panel.closed:
				p.panel.closed[jack] = load_id
				links_dirty = true
				warning = "Power panel %02d cut %s at %.0f °C. Check %s %02d and reopen the branch when safe." % [leg.box,jack.to_upper(),GUARD_TEMP,KIT[parts[load_id].kind].title,load_id]
			break


func _advance_chamber(id: int,p: Dictionary) -> void:
	if p.start_left>0:
		var reason := start_blocker(id)
		if reason:
			p.start_left = 0.0
			warning = "Start aborted. "+reason
		else:
			p.start_left = maxf(0.0,p.start_left-STEP)
			if p.start_left<0.001:
				p.start_left = 0.0
				p.on = true
				links_dirty = true
				warning = "Chamber %02d online. Power panels returned to their target shares." % id
	elif p.on and not p.burn_limit:
		p.on = false
		links_dirty = true
		if not p.trip:
			warning = "Chamber %02d stopped. Check %s before restarting." % [id,KIT[p.bottleneck].title.to_lower()]


func advance(delta: float) -> void:
	if editing:
		if links_dirty:
			solve()
		if conflicts:
			return
	clock_left += delta
	var used_before := fuel_used_kg
	while clock_left+0.000001>=STEP:
		clock_left = maxf(0.0,clock_left-STEP)
		time += STEP
		solve()
		_burn_fuel()
		if links_dirty:
			# A tank emptied on this tick. Cut supply before latching a
			# start or shutdown, even if we pause and refill immediately.
			solve()
		air = clampf(air+(breathing-crew)*STEP*0.4,0,100)
		for id in parts:
			var p: Dictionary = parts[id]
			if p.kind=="chamber":
				_advance_chamber(id,p)
			p.temp = maxf(AMBIENT,p.temp+STEP*p.rate)
			if p.temp>=GUARD_TEMP and p.feed and routes[id].has("feed") and ((p.kw>0 and p.want>0) or (p.kind=="pickup" and p.ignition)):
				_protect(id)
			if p.temp>=TRIP and not p.trip:
				p.trip = true
				if p.kind=="chamber":
					p.on = false
					p.start_left = 0.0
				links_dirty = true
				warning = "%s %02d tripped on heat. Reset below 58 °C." % [KIT[p.kind].title,id]
			if p.service>0:
				p.service = maxf(0,p.service-STEP)
				if p.service<0.001:
					p.health = 1.0
					p.service = 0.0
					links_dirty = true
					warning = "%s %02d overhauled." % [KIT[p.kind].title,id]
	if links_dirty:
		solve()
	elif used_before!=fuel_used_kg:
		_fuel_state()
		_motion()


func snapshot() -> Dictionary:
	if editing and links_dirty:
		solve()
	var saved := {}
	for id in parts:
		var p: Dictionary = parts[id]
		var values := {}
		for k in ["kind","row","x","z","dial","health","on","trip","temp","turns","feed","loop","reactor","fuel","service"]:
			values[k] = p[k]
		for port in Sockets.EXTRA:
			if p[port]:
				values[port] = p[port]
		values.guides = p.guides.duplicate(true)
		values.ends = p.ends.duplicate()
		if p.kind=="chamber" and p.start_left>0:
			values.start_left = p.start_left
		if controller(p.kind):
			values.panel = p.panel.duplicate(true)
		saved[id] = values
	var data := {"version":VERSION,"walls":walls.duplicate(true),"collars":collars.duplicate(),"parts":saved,"cuts":cuts.duplicate(),"hatches":hatches.duplicate(),"next_id":next_id,
		"order":order,"air":air,"time":time,"clock_left":clock_left,"fuel_used_kg":fuel_used_kg}
	if laid_trays:
		data.laid_trays = laid_trays.duplicate(true)
	if conflicts:
		# Only the displaced steel requires history. Recompute every
		# conflict (including coverage of fixed bends) on load.
		data.layout_draft = displaced.duplicate(true)
	return data


func restore(data: Dictionary,compute := true) -> bool:
	if data.get("version") not in [2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,VERSION] or not data.get("parts") is Dictionary or not data.get("cuts") is Array:
		return false
	var unfinished: bool = data.version>=10 and data.has("layout_draft")
	var meter = data.get("fuel_used_kg",0.0)
	if typeof(meter) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(meter) or meter<0:
		return false
	if not data.get("laid_trays",[]) is Array:
		return false
	var steel := []
	for t in data.get("laid_trays",[]):
		if not Layout.valid_tray(t) or tray_overlap(t,steel):
			return false
		steel.append(t.duplicate())
	var original := parts
	parts = {}
	for id in data.parts:
		var p = data.parts[id]
		if data.version<14 and p is Dictionary and not p.has("fuel"):
			p = p.duplicate()
			p.fuel = 0
		if data.version<11 and p is Dictionary:
			if not p.get("reverse") is bool:
				parts = original
				return false
			p = p.duplicate()
			p.turns = 2 if p.reverse else 0
			p.erase("reverse")
			if data.version==2:
				p.z = 0.0
		if not _valid(id,p) or not (Layout.on_ship(p.row,p.x,p.z) if unfinished else fits(p.kind,p.row,p.x,0,p.z,false,p.turns)):
			parts = original
			return false
		parts[id] = p.duplicate(true)
		for slot in Sockets.EXTRA:
			parts[id][slot] = p.get(slot,0)
			if not parts[id][slot] is int:
				parts = original
				return false
		if p.kind=="chamber":
			parts[id].start_left = p.get("start_left",0.0)
		if controller(p.kind):
			if data.version<8:
				parts[id].panel = new_panel(parts[id].kind)
			elif not _load_panel(parts[id],data.version):
				parts = original
				return false
		elif p.kind in Hull.PASSIVE and (data.version<8 or not p.on or p.trip or p.service or p.dial!=1):
			parts = original
			return false
		if data.version<4:
			parts[id].guides = {}
		if not parts[id].get("guides") is Dictionary:
			parts = original
			return false
	for id in parts:
		for port in PORTS:
			if parts[id][port] and not accepts(id,port,parts[id][port]):
				parts = original
				return false
	var legacy: bool = data.version<7
	if legacy:
		for p in parts.values():
			if p.kind in BRANCHES or p.fuel:
				parts = original
				return false
	elif not _check_ports(data.version<15):
		parts = original
		return false
	var openings := []
	for point in data.cuts:
		if data.version==2 and point is Vector2:
			point = Vector3(point.x,point.y,0)
		if not point is Vector3 or not point.is_finite() or point==Vector3.ZERO:
			parts = original
			return false
		var side := Vector2(point.x,point.y)
		if side==Vector2.ZERO or side!=Hull.plate_at(side) or absf(point.z)>Hull.opening_limit(Hull.PLATES.find(int(point.y)),point.x):
			parts = original
			return false
		openings.append(point)
	if unfinished and not Layout.valid_spans(parts,data.layout_draft):
		parts = original
		return false
	var reserved = data.get("hatches") if data.version>=4 else []
	if not reserved is Array:
		parts = original
		return false
	for h in reserved:
		if not h is Vector3 or h not in openings:
			parts = original
			return false
		for id in parts:
			if not unfinished and touches(h,parts[id].row) and hatch_rect(h).intersects(footprint(id)):
				parts = original
				return false
	var frames = data.get("walls") if data.version>=9 else []
	var sleeves = data.get("collars") if data.version>=9 else []
	if not Rooms.valid(self,frames,openings,unfinished) or not sleeves is Array:
		parts = original
		return false
	for h in sleeves:
		if h not in reserved or sleeves.count(h)>1:
			parts = original
			return false
	# Validate older hand-placed pins against the clearance they were
	# installed with. Solving in the yard flags newly blocked trays for
	# review rather than rejecting the save or throwing away a bend.
	var router := Router.new(parts,frames,Sockets.LIP if data.version<12 else Router.CLEARANCE)
	if not unfinished:
		for tray in steel:
			if Layout.tray_issue(router,tray):
				parts = original
				return false
	for id in parts:
		for port in parts[id].guides.keys():
			if not port is String or port not in PORTS or not _valid_route(id,port,parts[id][port],parts[id].guides[port],openings):
				parts = original
				return false
			if not unfinished and not _clear_guide(id,port,parts[id].guides[port],router,data.version<5):
				parts = original
				return false
			if data.version<5:
				_trim_route(id,port)
	for k in ["order","air","time","clock_left","next_id"]:
		if typeof(data.get(k)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(data[k]):
			parts = original
			return false
	editing = editing or unfinished
	displaced = data.get("layout_draft",[]).duplicate(true)
	laid_trays = steel
	conflicts = []
	cuts = openings
	hatches = reserved.duplicate()
	walls = frames.duplicate(true)
	collars = sleeves.duplicate()
	next_id = maxi(1,int(data.next_id))
	for id in parts:
		next_id = maxi(next_id,id+1)
	order = clampf(data.order,0,1)
	air = clampf(data.air,0,100)
	time = maxf(data.time,0.0)
	fuel_used_kg = meter
	clock_left = clampf(data.clock_left,0,STEP)
	links_dirty = true
	import_note = ""
	if legacy:
		_import_ports()
	elif data.version<15:
		_import_starters()
	if data.version<9:
		solve()
		var inherited := Rooms.inherited(self)
		# Only introduce a boundary if every existing run still has a path.
		for wall in inherited:
			var old := routes.duplicate()
			walls.append(wall)
			links_dirty = true
			solve()
			var blocked := false
			for id in old:
				for port in old[id]:
					if not peer(id,port):
						blocked = true
			if blocked:
				walls.pop_back()
				links_dirty = true
				solve()
		if not import_note:
			import_note = "Refit paused. %d bulkheads installed in clear spaces. Inspect the hatches in Rooms (7)." % walls.size()
	if compute:
		# Older refits can have valid pins inside the wider tray margin.
		# Preserve these as an editable, saveable draft even on a fresh ship.
		var review: bool = data.version<12 and not editing
		if review:
			editing = true
			links_dirty = true
		solve()
		if review and not conflicts:
			editing = false
	return true


# Old generators had a second jack. Keep both cables when possible.
func _import_starters() -> void:
	var loose := 0
	var count := 0
	for id in parts.keys():
		var tap: Dictionary = parts[id]
		if tap.ends.get("feed")!="reserve_out":
			continue
		count += 1
		var gen: int = tap.feed
		var line := attached(gen,"power_out")
		if not line:
			tap.ends.feed = "power_out"
			continue
		# Keep both hand-routed cables on their original decks. A passive
		# splice has no loss and leaves a third jack free for a standby feed.
		var box := _import_mount("splice",gen,"power_out")
		if not box:
			pin(id,"feed",0)
			loose += 1
			continue
		parts[line.id][line.port] = box
		parts[line.id].ends[line.port] = "b_power_out"
		tap.feed = box
		tap.ends.feed = "c_power_out"
		pin(box,"feed",gen,"power_out")
		accept_detour(id,"feed")
		accept_detour(line.id,line.port)
	if count:
		import_note = "Generators now have one output. Check ignition in Power. Use two-input panels for backup."
		if loose:
			import_note = "No room for a splice. %d ignition cable(s) disconnected. Reconnect in Power and check backup panels." % loose


func _check_ports(old_starters := false) -> bool:
	var used := {}
	for id in parts:
		var p: Dictionary = parts[id]
		if not p.get("ends") is Dictionary:
			return false
		for key in p.ends:
			if not key is String or key not in PORTS or not p[key]:
				return false
		for port in PORTS:
			if not p[port]:
				continue
			var jack = p.ends.get(port)
			if not jack is String:
				return false
			if old_starters and jack=="reserve_out":
				if port!="feed" or p.kind!="pickup" or parts[p.feed].kind!="aux":
					return false
			elif jack not in Sockets.ports(parts[p[port]]) or Sockets.base(jack)!=Sockets.route_pair(p,port)[2] or _cycle(id,port,p[port]):
				return false
			var identity := [p[port],jack]
			if used.has(identity):
				return false
			used[identity] = true
	return true


func _import_ports() -> void:
	# Reconstruct unpinned v2–6 services once, before adding new obstacles.
	# The current solver never chooses or moves an endpoint for the player.
	var router := Router.new(parts,walls)
	router.prepare(parts,cuts)
	for p in parts.values():
		p.ends = {}
		for port in PORTS:
			if p[port]:
				p.ends[port] = Sockets.route_pair(p,port)[2]
	_connect()
	var groups := {}
	for id in parts:
		var p: Dictionary = parts[id]
		for port in PORTS:
			var pair := Sockets.route_pair(p,port)
			if not pair:
				continue
			if not p[port] and port not in ["reactor","fuel"] and p.kind!="pickup":
				var best := INF
				for target in parts:
					if not accepts(id,port,target):
						continue
					var run := _run(id,target,port,router)
					if run:
						var cost: float = run.length+(0 if supplying(target) else 10000)
						if cost<best:
							best = cost
							p[port] = target
							p.ends[port] = pair[2]
			if p[port]:
				groups.get_or_add([p[port],port,pair[2]],[]).append(id)
	var first := next_id
	var loose := 0
	for group in groups:
		var ids: Array = groups[group]
		var to: int = group[0]
		var port: String = group[1]
		var jack: String = group[2]
		while ids.size()>1:
			var box := _import_mount(branch_kind(ids[0],port),to,jack)
			if not box:
				while ids.size()>1:
					pin(ids.pop_back(),port,0)
					loose += 1
				break
			parts[box][port] = to
			parts[box].ends[port] = jack
			for prefix in ["a_","b_","c_"]:
				if not ids:
					break
				jack = prefix+group[2]
				if prefix=="c_" and ids.size()>1:
					break # Leave C for another trunk.
				var id: int = ids.pop_front()
				parts[id][port] = box
				parts[id].ends[port] = jack
			to = box
	import_note = "Imported refit paused. Fitted %d branches. Check the new routes and loads." % (next_id-first)
	if loose:
		import_note = "Imported refit paused. No room for all branches. %d lines left disconnected." % loose
	links_dirty = true


func _import_mount(kind: String,to: int,jack: String) -> int:
	# Stay on the same service deck to preserve all guided deck crossings.
	var row := service_deck(to)
	var at := Sockets.point(parts[to],jack)
	var site := Vector2.INF
	var best := INF
	for span in Hull.SPANS[row]:
		for x in range(span[0]+28,span[1]-26,16):
			for z in range(-96,97,16):
				var dist := absf(x-at.x)+absf(z-at.z)
				if dist>=best or absf(z)+25>Hull.half_beam(row,x):
					continue
				if fits(kind,row,x,0,z):
					var area := Hull.footprint(kind,x,z).grow(ServiceSpace.WIDTH)
					if walls.any(func(w): return w.row==row and area.intersects(Rooms.face(w))):
						continue
					if parts.values().any(func(p): return p.row==row and area.intersects(Hull.footprint(p.kind,p.x,p.z,p.turns))):
						continue
					best = dist
					site = Vector2(x,z)
	if not site.is_finite():
		return 0
	var id := add(kind,row,site.x,1.0,1.0,site.y)
	parts[id].turns = 2 if site.x>at.x else 0
	return id


# Convert the old single alternate in memory. Its named route keeps the
# same endpoint, so pinned bends, cuts and draft conflicts stay attached.
static func _load_panel(p: Dictionary,version: int) -> bool:
	if not p.get("panel") is Dictionary:
		return false
	var panel: Dictionary = p.panel
	var power: bool = p.kind=="junction"
	if version<16 and (panel.has("inlet") or panel.has("share")):
		if not power or panel.get("inlet") not in Distribution.JACKS or not panel.get("share") is int or panel.share<0 or panel.share>100:
			return false
		panel.trunks = {"supply":panel.inlet}
		panel.mix = {"feed":panel.share,"supply":100-panel.share}
		panel.erase("inlet")
		panel.erase("share")
	if version<16 and (panel.has("reverse") or panel.has("divert")):
		if power or panel.get("reverse") not in Distribution.JACKS or not panel.get("divert") is Array:
			return false
		var slot: String = "relay" if Sockets.service(BRANCHES[p.kind])=="reactor" else "bypass"
		panel.trunks = {slot:panel.reverse}
		panel.via = {}
		for jack in panel.divert:
			if jack not in Distribution.JACKS or panel.via.has(jack):
				return false
			panel.via[jack] = slot
		panel.erase("reverse")
		panel.erase("divert")
	if version<17:
		# Preserve the old fixed socket as D in the same position.
		var main := Sockets.service(BRANCHES[p.kind])
		if not panel.get("trunks",{}) is Dictionary or not panel.get("limits") is Dictionary:
			return false
		var owners := {main:"d"}
		owners.merge(panel.get("trunks",{}))
		panel.trunks = owners
		panel.limits.d = 100
		if panel.has("priority") and panel.priority is Array and panel.priority.size()==3:
			panel.priority.append("d")
		if power and not panel.has("mix"):
			panel.mix = {"feed":100}
		elif not power and not panel.has("via"):
			panel.via = {}
	return _valid_panel(p.kind,panel)


static func _valid_panel(kind: String,panel: Dictionary) -> bool:
	if not panel.get("guard") is bool or (panel.guard and kind!="junction") or not Distribution.valid(panel):
		return false
	if panel.has("reverse") or panel.has("divert") or panel.has("inlet") or panel.has("share"):
		return false
	var service := Sockets.service(BRANCHES[kind])
	if not panel.get("trunks") is Dictionary:
		return false
	var seen := []
	for slot in panel.trunks:
		var jack = panel.trunks[slot]
		if slot not in Sockets.SLOTS[service] or jack not in Sockets.JACKS or jack in seen or (slot==service)!=(jack=="d"):
			return false
		seen.append(jack)
	if panel.has("split") or panel.has("outlet_weights"):
		if kind!="manifold" or seen.size()<2:
			return false
		var split = panel.get("split",[])
		var weights = panel.get("outlet_weights",{})
		if not split is Array or (panel.has("split") and not split) or not weights is Dictionary:
			return false
		for jack in split:
			if jack not in Sockets.JACKS or jack in seen or split.count(jack)>1:
				return false
		for jack in weights:
			if jack not in seen or not weights[jack] is int or weights[jack]<1 or weights[jack]>9:
				return false
	if panel.has("source_priority") or panel.has("source_order"):
		if kind not in ["junction","plasma_tap"] or not panel.get("source_priority",false) is bool:
			return false
		var order_list = panel.get("source_order",Sockets.JACKS)
		if not order_list is Array or order_list.size()!=4:
			return false
		for jack in Sockets.JACKS:
			if jack not in order_list:
				return false
	if kind=="junction":
		if panel.has("via") or not panel.get("mix") is Dictionary or panel.mix.size()!=seen.size():
			return false
		var total := 0
		for slot in panel.trunks:
			var amount = panel.mix.get(slot)
			if not amount is int or amount<0 or amount>100 or amount%10:
				return false
			total += amount
		if seen and total!=100:
			return false
	else:
		if panel.has("mix") or not panel.get("via") is Dictionary:
			return false
		for jack in panel.via:
			if jack not in Sockets.JACKS or jack in seen or panel.via[jack] not in panel.trunks:
				return false
	if not panel.get("limits") is Dictionary or panel.limits.size()!=4 or not panel.get("closed") is Dictionary:
		return false
	for jack in Sockets.JACKS:
		if panel.limits.get(jack) not in [25,50,75,100]:
			return false
	for jack in panel.closed:
		var cause = panel.closed[jack]
		if jack not in Sockets.JACKS or not cause is int or cause<0 or (cause and kind!="junction"):
			return false
	return true


func _valid(id: Variant, p: Variant) -> bool:
	if not id is int or id<=0 or not p is Dictionary or not p.get("kind") is String or not KIT.has(p.kind):
		return false
	for key in ["row","feed","loop","reactor","fuel"]:
		if not p.get(key) is int:
			return false
	if not p.get("turns") is int or p.turns<0 or p.turns>3:
		return false
	for key in ["on","trip"]:
		if not p.get(key) is bool:
			return false
	if p.has("start_left"):
		if p.kind!="chamber" or p.on or p.trip or typeof(p.start_left) not in [TYPE_FLOAT,TYPE_INT]:
			return false
		if not is_finite(p.start_left) or p.start_left<0 or p.start_left>START_SECONDS:
			return false
	for key in ["x","z","dial","health","temp","service"]:
		if typeof(p.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(p[key]):
			return false
	return p.dial>=0 and p.dial<=1 and p.health>=0 and p.health<=1 and p.temp>=AMBIENT and p.service>=0
