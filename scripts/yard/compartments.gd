extends RefCounted
## Transverse pressure boundaries. X is along the ship. The hatch and
## sealed transits are actual gaps in the router's obstruction map.
const Hull = preload("res://ships/morrow_yard.gd")
const HALF := 3.0
const DOOR := 10.0
const SEAL := 3.0
const PITCH := 56.0
const PARTITION_KG := 150.0
const TRANSIT_KG := 20.0


static func stock() -> Array:
	return [
		{"row":0,"x":750,"door":44,"seals":[0],"fixed":true},
		{"row":1,"x":575,"door":-52,"seals":[0,44],"fixed":true},
		{"row":2,"x":431,"door":0,"seals":[-41,97],"fixed":true},
		{"row":3,"x":926,"door":-50,"seals":[4],"fixed":true},
		{"row":4,"x":925,"door":0,"seals":[-42],"fixed":true}
	]


static func face(w: Dictionary) -> Rect2:
	return Rect2(w.x-HALF,-160,2*HALF,320)


static func blocks_hardware(walls: Array,row: int,area: Rect2) -> bool:
	for w in walls:
		if row==w.row and face(w).grow(2).intersects(area):
			return true
	return false


static func transit_problem(w: Dictionary,z: float,allow_overlap := false) -> String:
	if not is_finite(z) or absf(z)>Hull.half_beam(w.row,w.x)-10:
		return "Keep the transit inside the hull."
	if int(z) in w.seals:
		return "A transit is already fitted here."
	if allow_overlap:
		return ""
	if absf(w.door-z)<DOOR+SEAL+5:
		return "Leave clearance around the hatch."
	for other in w.seals:
		if absf(z-other)<SEAL*2+4:
			return "Too close to another transit."
	return ""


static func mount_problem(row: int,x: float,z: float) -> String:
	if row<0 or row>=5 or not is_finite(x) or not is_finite(z) or x<=Hull.SPANS[row][0][0] or x>=Hull.SPANS[row][1][1]:
		return "Choose a position inside the deck."
	if absf(z)>Hull.half_beam(row,x)-DOOR-5:
		return "Move the hatch inboard."
	return ""


static func shifted(w: Dictionary,x: int,z: int) -> Dictionary:
	var moved := {"row":w.row,"x":x,"door":z,"seals":[],"fixed":false}
	for seal in w.seals:
		moved.seals.append(seal+z-w.door)
	return moved


static func spacing(walls: Array,row: int,x: float) -> String:
	if x<Hull.SPANS[row][0][0]+PITCH or x>Hull.SPANS[row][1][1]-PITCH:
		return "Leave 3 m at deck ends"
	if absf(x-Hull.LIFT)<32:
		return "Lift clearance"
	for other in walls:
		if other.row==row and absf(x-other.x)<PITCH:
			return "Leave 3 m between walls"
	return ""


static func problem(s,walls: Array,row: int,x: float,z: float,holes: Array,check_bends := true) -> String:
	var reason := mount_problem(row,x,z)
	if reason:
		return reason
	reason = spacing(walls,row,x)
	if reason:
		return reason
	var wall := face({"x":x}).grow(2)
	for id in s.parts:
		var p: Dictionary = s.parts[id]
		if p.row==row and wall.intersects(s.footprint(id)):
			return "%s %02d is in the way." % [Hull.KIT[p.kind].title,id]
		if not check_bends:
			continue
		for guide in p.guides.values():
			for bend in guide.bends.get(row,[]):
				if absf(bend.x-x)<HALF and absf(bend.y-z)>DOOR:
					return "Move the fixed bend on %s %02d first." % [Hull.KIT[p.kind].title,id]
	for h in holes:
		if s.touches(h,row) and absf(h.x-x)<HALF+s.HATCH_HALF:
			return "Leave room for the deck crossing."
	return ""


static func valid(s,items: Variant,holes: Array,unfinished := false) -> bool:
	if not items is Array:
		return false
	var checked := []
	for w in items:
		if not w is Dictionary or not w.get("row") is int or not w.get("fixed") is bool or not w.get("seals") is Array:
			return false
		if not w.get("x") is int or not w.get("door") is int:
			return false
		if mount_problem(w.row,w.x,w.door):
			return false
		if not unfinished and problem(s,checked,w.row,w.x,w.door,holes,false):
			return false
		var copy: Dictionary = w.duplicate()
		copy.seals = []
		for z in w.seals:
			if not z is int or transit_problem(copy,z,unfinished):
				return false
			copy.seals.append(z)
		checked.append(w)
	return true


static func segments(w: Dictionary) -> Array:
	var gaps := [Vector2(w.door-DOOR,w.door+DOOR)]
	for z in w.seals:
		gaps.append(Vector2(z-SEAL,z+SEAL))
	gaps.sort()
	gaps.append(Vector2(160,160))
	var boxes := []
	var last := -160.0
	for gap in gaps:
		if gap.x>last:
			boxes.append(Rect2(w.x-HALF,last,2*HALF,gap.x-last))
		last = maxf(last,gap.y)
	return boxes


static func crossings(routes: Dictionary,w: Dictionary) -> Array:
	# Even a cable with no power physically blocks the hatch. A bend
	# on the centre plane can split a crossing into two short segments.
	var result := []
	for id in routes:
		for port in routes[id]:
			var run: Dictionary = routes[id][port]
			var path: PackedVector2Array = run.plans.get(w.row,PackedVector2Array())
			if path.is_empty():
				continue
			# The short, unsupported leads can themselves pass through a
			# hatch. Keep the crossing index relative to the editable plan.
			var decks: Array = run.plans.keys()
			var first := 0 if run.has("path") and decks[0]==w.row and run.path[0].x!=path[0].x else 1
			var last := path.size()-1
			if run.has("path") and decks[-1]==w.row and run.path[-1].x!=path[-1].x:
				last += 1
			for i in range(first,last+1):
				var a := path[i-1] if i else Vector2(run.path[0].x,run.path[0].z)
				var b := path[i] if i<path.size() else Vector2(run.path[-1].x,run.path[-1].z)
				if a.x==b.x or minf(a.x,b.x)>w.x or maxf(a.x,b.x)<w.x:
					continue
				# Count entry once, even if the route runs along the centre
				# plane for a few units before leaving the opening.
				if a.x!=w.x or i==first:
					var z := lerpf(a.y,b.y,(w.x-a.x)/(b.x-a.x))
					result.append({"id":id,"port":port,"z":z,"index":i,"door":absf(z-w.door)<=DOOR})
	return result


static func held_by(s,id: int,port: String) -> int:
	if not s.peer(id,port):
		return 0
	var count := 0
	var run: Dictionary = s.routes[id][port]
	for w in s.walls:
		if run.plans.has(w.row):
			for line in crossings({id:{port:run}},w):
				if line.door:
					count += 1
					break
	for hole in run.crossings.values():
		if hole in s.hatches and hole not in s.collars:
			count += 1
	return count


static func inherited(s) -> Array:
	# A v8 refit may already occupy the stock framing stations. Find
	# clear frames and preserve crossings where the old lines actually run.
	var walls := []
	for template in stock():
		for step in 1200:
			var x: int = template.x+ceili(step*0.5)*(1 if step%2==0 else -1)
			if problem(s,walls,template.row,x,0,s.cuts):
				continue
			var w := {"row":template.row,"x":x,"fixed":true,"door":template.door,"seals":[]}
			var lines := crossings(s.routes,w)
			if w.row==2:
				for entry in lines:
					if s.Sockets.family(entry.port)=="feed":
						w.door = roundi(entry.z)
						break
			if problem(s,walls,w.row,w.x,w.door,s.cuts):
				continue
			for line in lines:
				var z := roundi(line.z)
				if not transit_problem(w,z):
					w.seals.append(z)
			for z in template.seals+[0,44,-44]:
				if w.seals:
					break
				if not transit_problem(w,z):
					w.seals.append(z)
			walls.append(w)
			break
	return walls


static func bays(walls: Array,row: int) -> Array:
	var edges := [Hull.SPANS[row][0][0],Hull.SPANS[row][1][1]]
	for w in walls:
		if w.row==row and w.x not in edges:
			edges.append(w.x)
	edges.sort()
	var result := []
	for i in range(edges.size()-1):
		result.append({"key":Vector2i(row,i),"left":edges[i],"right":edges[i+1]})
	return result


static func room(walls: Array,row: int,x: float) -> Vector2i:
	var idx := 0
	for w in walls:
		if w.row==row and x>=w.x:
			idx += 1
	return Vector2i(row,idx)


static func name_of(key: Vector2i) -> String:
	return "D%02d-%s" % [key.x+1,String.chr(65+key.y)]


static func tray_in_door(trays: Array,w: Dictionary) -> bool:
	# A bracket left across the hatch still fouls the door after rewiring.
	for t in trays:
		if t.row!=w.row or w.x<minf(t.a.x,t.b.x) or w.x>maxf(t.a.x,t.b.x):
			continue
		var at: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(w.x,w.door),t.a,t.b) if t.a.x==t.b.x else t.a.lerp(t.b,inverse_lerp(t.a.x,t.b.x,w.x))
		if absf(at.y-w.door)<=DOOR:
			return true
	return false


static func test(s,bench,row: int,x: float) -> Dictionary:
	# The factory penetrations and lift have permanent pressure seals.
	# A field-cut deck hatch works like a wall hatch until fitted out.
	var origin := room(s.walls,row,x)
	var open := []
	for w in s.walls:
		if tray_in_door(s.laid_trays,w) or crossings(s.routes,w).any(func(line): return line.door):
			open.append([room(s.walls,w.row,w.x-1),room(s.walls,w.row,w.x+1)])
	for hole in s.hatches:
		if hole not in s.collars and s.space.passage(hole).members:
			var d := Hull.PLATES.find(int(hole.y))
			open.append([room(s.walls,d,hole.x),room(s.walls,d+1,hole.x)])
	var lost := [origin]
	var i := 0
	while i<lost.size():
		for edge in open:
			if lost[i] in edge:
				var next = edge[1] if lost[i]==edge[0] else edge[0]
				if next not in lost:
					lost.append(next)
		i += 1

	# A dry run suppresses exposed cabin machinery, not whole networks.
	# Passive fittings, intact pipes, wiring and exterior gear survive.
	var disabled := []
	var exposed := 0
	var stranded := []
	for id in bench.parts:
		var p: Dictionary = bench.parts[id]
		if p.row>=5:
			continue
		var key := room(s.walls,p.row,p.x)
		if key in lost:
			if p.kind=="bunk":
				exposed += roundi(2*p.dial)
			elif p.kind not in Hull.PASSIVE and p.kind!="cargo":
				if bench.active(id):
					disabled.append(id)
				p.on = false
		else:
			# Crew can reopen safe hatches on their way from the sealed lift.
			var lift := room(s.walls,p.row,Hull.LIFT)
			for n in range(mini(lift.y,key.y),maxi(lift.y,key.y)+1):
				if Vector2i(p.row,n) in lost:
					stranded.append(id)
					break
	bench.solve()
	var pumps := 0
	var online := 0
	var starved := []
	for id in bench.parts:
		if id not in disabled and s.parts[id].kw>0 and not bench.parts[id].kw and s.parts[id].feed:
			starved.append(id)
		if bench.parts[id].kind=="pump":
			pumps += 1
			if bench.parts[id].kw>0:
				online += 1
	return {"origin":origin,"lost":lost,"disabled":disabled,"starved":starved,"stranded":stranded,"exposed":exposed,
		"open":open.size(),"pumps":pumps,"online":online,"breathing":bench.breathing,
		"thrust":bench.thrust,"power":bench.capacity,"draw":bench.draw}


static func via(s,w: Dictionary,line: Dictionary,z: int) -> bool:
	# Use the existing ordered bend editor. Replace just the pin on this
	# crossing, leaving every other bend, tray level and deck choice alone.
	var run: Dictionary = s.routes[line.id][line.port]
	var guide: Dictionary = s.parts[line.id].guides.get(line.port,{"bends":{},"crossings":{}}).duplicate(true)
	var points: Array = guide.bends.get(w.row,[])
	var path: PackedVector2Array = run.plans[w.row]
	var index := 0
	for i in line.index:
		if index<points.size() and path[i]==points[index]:
			index += 1
	if index<points.size() and points[index].x==w.x:
		# The grid may arrive at the edge of the gap and then bend to
		# its centre. Replace the old pin even if these coordinates differ.
		var point: Vector2 = points[index]
		if (line.door and absf(point.y-w.door)<=DOOR) or (not line.door and absf(point.y-line.z)<=SEAL*2):
			points.remove_at(index)
	points.insert(index,Vector2(w.x,z))
	guide.bends[w.row] = points
	if not s.route(line.id,line.port,run.to,guide):
		return false
	s.solve()
	return s.peer(line.id,line.port)==run.to and s.routes[line.id][line.port].plans[w.row].has(Vector2(w.x,z))
