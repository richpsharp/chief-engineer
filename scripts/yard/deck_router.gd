extends RefCounted
## Fixed sockets and shared obstructions for square and direct tray runs.
const Hull = preload("res://ships/morrow_yard.gd")
const Sockets = preload("res://scripts/yard/sockets.gd")
const Space = preload("res://scripts/yard/service_space.gd")
const CLEARANCE := Space.WIDTH*0.5
var decks := [{},{},{},{},{}]
var cache := {}
var stops := [[],[],[],[],[]]
var grids := {}
var corners := {}
var wall_stops := [[],[],[],[],[]]
# Only the fallback drawing of an already blocked route can extend
# beyond a deck edge to show the real sockets of an invalid draft.
var drawing_only := false


const Rooms = preload("res://scripts/yard/compartments.gd")


func _init(parts: Dictionary,walls := [],clearance := CLEARANCE) -> void:
	var key := -1
	for w in walls:
		for area in Rooms.segments(w):
			decks[w.row][key] = area
			wall_stops[w.row].append(area.get_center())
			key -= 1
		for z in w.seals+[w.door]:
			wall_stops[w.row].append(Vector2(w.x,z))
	for id in parts:
		var p: Dictionary = parts[id]
		if p.row<5:
			decks[p.row][id] = Hull.footprint(p.kind,p.x,p.z,p.turns).grow(clearance)


static func inside(row: int,p: Vector2) -> bool:
	return row>=0 and row<5 and p.is_finite() and p.x>=Hull.SPANS[row][0][0] and p.x<=Hull.SPANS[row][1][1] and absf(p.y)<=Hull.half_beam(row,p.x)


static func blocks(box: Rect2,pt: Vector2) -> bool:
	return pt.x>box.position.x and pt.x<box.end.x and pt.y>box.position.y and pt.y<box.end.y


func free_at(row: int,p: Vector2) -> bool:
	if drawing_only:
		return p.is_finite()
	if not inside(row,p):
		return false
	for box in decks[row].values():
		if blocks(box,p):
			return false
	return true


func passage_clear(idx: int,gate: Vector3,offset: int) -> bool:
	for deck in [idx,idx+1]:
		if not free_at(deck,Vector2(gate.x,gate.z)) or not free_at(deck,Vector2(gate.x+offset,gate.z)):
			return false
	return true


func terminal(row: int,id: int,p: Vector2) -> Vector2:
	if drawing_only:
		return p
	if decks[row].has(id):
		# A short straight lead runs from the real socket out to the
		# first full-width support. It cannot turn inside the casing margin.
		var area: Rect2 = decks[row][id]
		var tip := p
		var delta := p-area.get_center()
		if absf(delta.x)>absf(delta.y):
			p.x = area.position.x if delta.x<0 else area.end.x
		else:
			p.y = area.position.y if delta.y<0 else area.end.y
		# The lead can be longer than the thickness of a bulkhead.
		# Report a blocked point even if the support would be clear beyond it.
		for key in decks[row]:
			if key<0:
				var hit := interior(decks[row][key],tip,p)
				if hit.is_finite():
					return hit
		return p
	# Exterior brackets can overhang the internal span. Run the lead
	# along the skin to the closest accessible position at this station.
	p.x = clampf(p.x,Hull.SPANS[row][0][0],Hull.SPANS[row][1][1])
	if free_at(row,p):
		return p
	var best := Vector2.INF
	for box in decks[row].values():
		for z in [box.position.y,box.end.y]:
			var candidate := Vector2(p.x,z)
			if absf(z)<absf(best.y) and free_at(row,candidate):
				best = candidate
	return best


# Clip a segment against the open interior of a box. Following its rim
# is allowed. The midpoint of the clipped interval also locates a conflict
# when a diagonal clips just one corner of a long machine or a thin wall.
static func interior(box: Rect2,a: Vector2,b: Vector2) -> Vector2:
	if maxf(a.x,b.x)<=box.position.x or minf(a.x,b.x)>=box.end.x or maxf(a.y,b.y)<=box.position.y or minf(a.y,b.y)>=box.end.y:
		return Vector2.INF
	var lo := 0.0
	var hi := 1.0
	for axis in 2:
		var delta := b[axis]-a[axis]
		if delta==0:
			continue
		var start := (box.position[axis]-a[axis])/delta
		var stop := (box.end[axis]-a[axis])/delta
		lo = maxf(lo,minf(start,stop))
		hi = minf(hi,maxf(start,stop))
		if lo>=hi:
			return Vector2.INF
	return a.lerp(b,(lo+hi)*0.5)


func _clear(row: int,a: Vector2,b: Vector2) -> bool:
	for box in decks[row].values():
		if interior(box,a,b).is_finite():
			return false
	return true


# On a convex deck, the shortest free path between pins only bends at
# visible obstruction corners. Temporary endpoints never change other runs.
func _vertex(row: int,graph: AStar2D,at: Vector2) -> int:
	var id := graph.get_available_point_id()
	graph.add_point(id,at)
	for other in graph.get_point_ids():
		if id!=other and _clear(row,at,graph.get_point_position(other)):
			graph.connect_points(id,other)
	return id


func _direct(row: int,a: Vector2,b: Vector2) -> PackedVector2Array:
	if a==b:
		return PackedVector2Array([a])
	if _clear(row,a,b):
		return PackedVector2Array([a,b])
	var key := [row,a,b,true]
	if cache.has(key):
		return cache[key]
	if not corners.has(row):
		var base := AStar2D.new()
		var points := {}
		for box: Rect2 in decks[row].values():
			for i in 4:
				var pt := Vector2(box.end.x if i&1 else box.position.x,box.end.y if i&2 else box.position.y)
				if not points.has(pt) and free_at(row,pt):
					points[pt] = _vertex(row,base,pt)
		corners[row] = {"graph":base,"ids":points}
	var graph: AStar2D = corners[row].graph
	var ids: Dictionary = corners[row].ids
	var start: int = ids[a] if ids.has(a) else _vertex(row,graph,a)
	var end: int = ids[b] if ids.has(b) else _vertex(row,graph,b)
	var path := graph.get_point_path(start,end)
	if not ids.has(a):
		graph.remove_point(start)
	if not ids.has(b):
		graph.remove_point(end)
	cache[key] = path
	return path


func prepare(parts: Dictionary,cuts: Array) -> void:
	# Collect all possible endpoints up front. Only build the grid on
	# decks where both simple elbows actually fail.
	for id in parts:
		var p: Dictionary = parts[id]
		var row := Hull.inner_row(p.row,p.x)
		# Include cabinet centres as blocked grid cells, even for
		# unpowered freight with no sockets.
		stops[row].append(Vector2(p.x,p.z))
		for key in Sockets.ports(p):
			var socket := Sockets.point(p,key)
			var at := terminal(row,id,Vector2(socket.x,socket.z))
			if at.is_finite():
				stops[row].append(at)
	for row in 5:
		for dx in [-3,3,Hull.KIT.injector.offset,Hull.KIT.field.offset,Hull.KIT.pickup.offset]:
			stops[row].append(Vector2(Hull.LIFT+dx,0))
			for h in cuts:
				var idx := Hull.PLATES.find(int(h.y))
				if row==idx or row==idx+1:
					stops[row].append(Vector2(h.x+dx,h.z))


func _build_grid(row: int,extra: Array,with_walls: bool) -> Dictionary:
	var boxes := []
	for id in decks[row]:
		if with_walls or id>0:
			boxes.append(decks[row][id])
	if with_walls:
		extra += wall_stops[row]
	# Compress each axis to endpoints and the edges of obstructions. A
	# centre coordinate inside every box prevents an edge spanning a box
	# even if there are no other stops between its two faces.
	var xs := {}
	var zs := {}
	for p in stops[row]+extra:
		xs[p.x] = 0
		zs[p.y] = 0
	for box: Rect2 in boxes:
		for p in [box.position,box.end]:
			xs[p.x] = 0
			zs[p.y] = 0
	var xx := xs.keys()
	var zz := zs.keys()
	xx.sort()
	zz.sort()
	var width := xx.size()
	for i in width:
		xs[xx[i]] = i
	for i in zz.size():
		zs[zz[i]] = i
	var blocked := PackedByteArray()
	blocked.resize(width*zz.size())
	for box: Rect2 in boxes:
		for j in range(zs[box.position.y]+1,zs[box.end.y]):
			for i in range(xs[box.position.x]+1,xs[box.end.x]):
				blocked[j*width+i] = 1
	var graph := AStar2D.new()
	var ids := {}
	for j in zz.size():
		for i in width:
			var idx := j*width+i
			if blocked[idx]:
				continue
			var p := Vector2(xx[i],zz[j])
			if not inside(row,p):
				continue
			graph.add_point(idx,p)
			ids[p] = idx
			if i>0 and graph.has_point(idx-1):
				graph.connect_points(idx-1,idx)
			if j>0 and graph.has_point(idx-width):
				graph.connect_points(idx-width,idx)
	return {"graph":graph,"ids":ids}


func _detour(row: int,a: Vector2,b: Vector2,with_walls := false) -> PackedVector2Array:
	# Keep a player's arbitrary waypoints out of everyone else's grid.
	# Otherwise a new bend can change which equal-length path wins a tie.
	var key := [row,with_walls]
	var extra := []
	for p in [a,b]:
		if p not in stops[row]:
			extra.append(p)
			key.append(p)
	if not grids.has(key):
		grids[key] = _build_grid(row,extra,with_walls)
	var graph: AStar2D = grids[key].graph
	var ids: Dictionary = grids[key].ids
	if not ids.has(a) or not ids.has(b):
		return PackedVector2Array()
	var result := PackedVector2Array()
	for p in graph.get_point_path(ids[a],ids[b]):
		if result.size()>1 and (result[-2].x==p.x or result[-2].y==p.y):
			result.remove_at(result.size()-1)
		result.append(p)
	# Keep an existing equal-length route when a new wall elsewhere
	# changes the tie breaks in the compressed grid.
	if not with_walls and wall_stops[row]:
		for i in range(1,result.size()):
			if not _clear(row,result[i-1],result[i]):
				return _detour(row,a,b,true)
	return result


func _leg(row: int,a: Vector2,b: Vector2,turn: Vector2) -> PackedVector2Array:
	if a==b:
		return PackedVector2Array([a])
	if a.x==b.x or a.y==b.y:
		if _clear(row,a,b):
			return PackedVector2Array([a,b])
	else:
		for elbow in [turn,Vector2(b.x,a.y) if turn.x==a.x else Vector2(a.x,b.y)]:
			if free_at(row,elbow) and _clear(row,a,elbow) and _clear(row,elbow,b):
				return PackedVector2Array([a,elbow,b])
	var key := [row,a,b]
	if not cache.has(key):
		cache[key] = _detour(row,a,b)
	return cache[key]


func section(row: int,start: Vector2,stop: Vector2,bends: Array,diagonal := false) -> Dictionary:
	if not start.is_finite() or not stop.is_finite():
		return {}
	if not free_at(row,start) or not free_at(row,stop):
		return {}
	var points := bends+[stop]
	var path := PackedVector2Array([start])
	var cost := 0.0
	for i in points.size():
		var a := path[-1]
		var b: Vector2 = points[i]
		if i<bends.size() and not free_at(row,b):
			return {}
		var turn := Vector2(a.x,b.y) if absf(a.y)>absf(b.y) else Vector2(b.x,a.y)
		if path.size()>1:
			turn = Vector2(b.x,a.y) if path[-2].x==a.x else Vector2(a.x,b.y)
		elif i+1<points.size():
			if points[i+1].x==b.x:
				turn = Vector2(a.x,b.y)
			elif points[i+1].y==b.y:
				turn = Vector2(b.x,a.y)
		var leg := _direct(row,a,b) if diagonal else _leg(row,a,b,turn)
		if leg.is_empty():
			return {}
		for j in range(1,leg.size()):
			cost += leg[j-1].distance_to(leg[j])
			path.append(leg[j])
	return {"path":path,"cost":cost}
