extends RefCounted
## One transform in plan and one deck offset apply to the whole assembly.
## No intermediate state with just one endpoint moved reaches the solver.
const Ship = preload("res://scripts/yard/ship.gd")
const Hull = Ship.Hull


static func reactor(s: Ship,ids: Array) -> Array:
	# Follow reactor ports in both directions through headers and splices.
	# Power and cooling links do not pull in the rest of the ship.
	var result := ids.duplicate()
	var i := 0
	while i<result.size():
		var id: int = result[i]
		var to: int = s.parts[id].reactor
		if to and to not in result:
			result.append(to)
		for other in s.parts:
			if s.parts[other].reactor==id and other not in result:
				result.append(other)
		i += 1
	return result


static func counts(s: Ship,ids: Array) -> Vector2i:
	var result := Vector2i.ZERO
	for id in s.parts:
		for port in Ship.PORTS:
			var to: int = s.parts[id][port]
			if not to:
				continue
			if id in ids and to in ids:
				result.x += 1
			elif id in ids or to in ids:
				result.y += 1
	return result


static func bounds(s: Ship,ids: Array,row := -1) -> Rect2:
	var area := Rect2()
	for id in ids:
		if row<0 or s.parts[id].row==row:
			area = area.merge(s.footprint(id)) if area.has_area() else s.footprint(id)
	return area


static func plan_transform(s: Ship,ids: Array,turns: int,offset: Vector2) -> Transform2D:
	# A single pivot for all decks. Cardinal axes keep quarter turns exact
	# even with fractional centres and pins on the very edge of a casing.
	var axis: Vector2 = Hull.FORWARD[posmod(turns,4)]
	var result := Transform2D(axis,Vector2(-axis.y,axis.x),offset)
	if turns:
		var pivot := bounds(s,ids).get_center()
		result.origin += pivot-result.basis_xform(pivot)
	return result


static func _anchors(s: Ship,ids: Array) -> Array:
	var points := []
	for id in ids:
		var p: Dictionary = s.parts[id]
		points.append(Vector3(p.x,p.row,p.z))
		for port in p.guides:
			if p[port] in ids:
				var bends: Dictionary = p.guides[port].bends
				for row in bends:
					for pt in bends[row]:
						points.append(Vector3(pt.x,row,pt.y))
	return points


static func deck_offset(s: Ship,ids: Array,step: int) -> Vector2:
	# The one-deck buttons prefer the same station. If the hull tapers,
	# find the smallest whole-group nudge that keeps centres and pins aboard.
	# Equipment, walls and trays are deliberately ignored at this stage.
	var points := _anchors(s,ids)
	var lo := -INF
	var hi := INF
	for pt in points:
		var d := int(pt.y)+step
		if pt.y>=5 or d<0 or d>=5:
			return Vector2.INF
		lo = maxf(lo,Hull.SPANS[d][0][0]-pt.x)
		hi = minf(hi,Hull.SPANS[d][1][1]-pt.x)
	var best := Vector2.INF
	var cost := INF
	for i in range(ceili(maxf(absf(lo),absf(hi)))+1):
		if i*i>=cost:
			break
		for dx in ([0] if i==0 else [-i,i]):
			if dx<lo or dx>hi:
				continue
			var top := -INF
			var bottom := INF
			for pt in points:
				var beam := Hull.half_beam(int(pt.y)+step,pt.x+dx)
				top = maxf(top,ceilf(-beam-pt.z))
				bottom = minf(bottom,floorf(beam-pt.z))
				if top>bottom:
					break
			if top>bottom:
				continue
			var at := Vector2(dx,clampf(0,top,bottom))
			if at.length_squared()<cost:
				best = at
				cost = at.length_squared()
	return best


static func _guide(s: Ship,old: Dictionary,step: int,placement: Transform2D) -> Dictionary:
	var next := {"bends":{},"crossings":{}}
	if old.get("diagonal",false):
		next.diagonal = true
	if old.has("ceilings"):
		next.ceilings = old.ceilings.map(func(row): return row+step)
	for d in old.bends:
		next.bends[d+step] = old.bends[d].map(func(pt): return placement*pt)
	for d in old.crossings:
		var gate: Vector3 = old.crossings[d]
		if gate==Ship.shaft(d):
			next.crossings[d+step] = Ship.shaft(d+step)
		elif step==0:
			next.crossings[d] = gate
		else:
			# Plates belong to the hull. Reuse a matching opening or let
			# the ordinary router pick a legal one on the new boundary.
			var at := placement*Vector2(gate.x,gate.z)
			var moved := Vector3(at.x,Hull.PLATES[d+step],at.y)
			if moved in s.cuts:
				next.crossings[d+step] = moved
	return next


static func _same_path(old: Dictionary,now: Dictionary,step: int,placement: Transform2D) -> bool:
	if not old or not now or old.plans.size()!=now.plans.size():
		return false
	for row in old.plans:
		var path: PackedVector2Array = now.plans.get(row+step,PackedVector2Array())
		if path.size()!=old.plans[row].size():
			return false
		for i in path.size():
			if not path[i].is_equal_approx(placement*old.plans[row][i]):
				return false
	return true


# If the automatic router would replace a usable shape, remember its
# intermediate turns as ordinary editable pins. A fixed shaft or a new
# crossing can change the ends of a leg, in which case let that leg adapt.
static func _carry_turns(s: Ship,copy: Ship,internal: Array,step: int,placement: Transform2D) -> int:
	var router := Ship.Router.new(copy.parts,copy.walls)
	var pinned := 0
	for pair in internal:
		var id: int = pair[0]
		var port: String = pair[1]
		var old: Dictionary = s.routes[id].get(port,{})
		var now: Dictionary = copy.routes[id].get(port,{})
		if not old or not now or old.get("blocked",false) or now.get("blocked",false):
			continue
		for d in old.plans:
			var row: int = d+step
			var path: PackedVector2Array = placement*old.plans[d]
			var new_path: PackedVector2Array = now.plans.get(row,PackedVector2Array())
			if not new_path:
				continue
			if path==new_path or not path[0].is_equal_approx(new_path[0]) or not path[-1].is_equal_approx(new_path[-1]):
				continue
			# Rotating fractional half-widths can round either side of
			# the new casing margin. Use the freshly computed endpoints.
			path[0] = new_path[0]
			path[-1] = new_path[-1]
			var clear := true
			for i in range(1,path.size()):
				if not router.free_at(row,path[i]) or not router._clear(row,path[i-1],path[i]):
					clear = false
					break
			if not clear:
				# A real obstruction along a moved line gets the same
				# detour review as placing a machine over an existing run.
				var span := {"owner":id,"port":port,"to":old.to,"row":row,
					"path":path,"length":old.length,"eff":old.eff}
				if Ship.Layout.valid_spans(copy.parts,[span]) and not copy.displaced.any(func(a): return a.owner==id and a.port==port and a.row==row):
					copy.displaced.append(span)
					copy.links_dirty = true
			elif path.size()>2:
				var guide: Dictionary = copy.parts[id].guides.get_or_add(port,{"bends":{},"crossings":{}})
				var bends := Array(path.slice(1,path.size()-1))
				# A manual pin exactly on a port is absent from the interior.
				# Preserve every deliberate pin, including duplicate points.
				var cursor := 0
				for pt in guide.bends.get(row,[]):
					var index := bends.find(pt,cursor)
					if index<0:
						bends.insert(cursor,pt)
						index = cursor
					cursor = index+1
				guide.bends[row] = bends
				pinned += 1
				copy.links_dirty = true
	return pinned


static func propose(s: Ship,ids: Array,step: int,offset: Vector2,keep_turns := true,turns := 0) -> Dictionary:
	if ids.is_empty() or not offset.is_finite():
		return {"problem":"The group does not fit on those decks. Shift-click parts to adjust the selection."}
	var placement := plan_transform(s,ids,turns,offset)
	var outside := -1
	var beams := {}
	for pt in _anchors(s,ids):
		var d := int(pt.y)+step
		var at := placement*Vector2(pt.x,pt.z)
		if pt.y>=5 and (step or at.y):
			return {"problem":"Hull clamps must stay on their centreline rails. Shift-click to leave them out."}
		if pt.y<5 and (d<0 or d>=5):
			return {"problem":"The group extends past the first or last deck."}
		if turns and d<5:
			var span: Vector2 = beams.get(d,Vector2(at.y,at.y))
			beams[d] = Vector2(minf(span.x,at.y),maxf(span.y,at.y))
		if outside<0 and not Ship.Layout.on_ship(d,at.x,at.y):
			outside = d
	if outside>=0:
		# Distinguish an impossible angle from a turn the player could
		# still place by sliding the group away from a tapered hull edge.
		for d in beams:
			var width: float = beams[d].y-beams[d].x
			var room: float = 2*Hull.HALF_BEAM[d]
			if width>room:
				return {"problem":"Centres and pinned bends span %.1f m after this turn. D%02d is only %.1f m across." % [width*Hull.METRES,d+1,room*Hull.METRES],"too_wide":true}
		if turns and outside<5:
			return {"problem":"A centre or pinned bend would leave D%02d. Move the group inward to turn it here." % (outside+1)}
		return {"problem":"Keep all selected centres and pinned bends inside the hull."}
	var copy: Ship = s.edit_copy()
	for id in ids:
		var p: Dictionary = copy.parts[id]
		var at := placement*Vector2(p.x,p.z)
		p.row += step
		p.x = at.x
		p.z = at.y
		p.turns = posmod(p.turns+turns,4)
	# Preserve outstanding detour decisions on internal cables. Runs
	# with a single moving end are recomputed from their new sockets.
	copy.displaced = []
	for old in s.displaced:
		if old.owner not in ids and old.to not in ids:
			copy.displaced.append(old.duplicate(true))
		elif old.owner in ids and old.to in ids:
			var span: Dictionary = old.duplicate(true)
			span.row += step
			span.path = placement*span.path
			if Ship.Layout.valid_spans(copy.parts,[span]):
				copy.displaced.append(span)
	var stationary := {}
	var internal := []
	var released := 0
	for id in copy.parts:
		var p: Dictionary = copy.parts[id]
		for port in Ship.PORTS:
			var to: int = p[port]
			if not to:
				continue
			if id not in ids and to not in ids:
				if s.routes[id].has(port):
					stationary.get_or_add(id,{})[port] = s.routes[id][port]
				continue
			if id in ids and to in ids:
				internal.append([id,port])
				if p.guides.has(port):
					var guide: Dictionary = p.guides[port]
					p.guides[port] = _guide(copy,guide,step,placement)
					released += guide.crossings.size()-p.guides[port].crossings.size()
			if p.guides.has(port):
				copy._trim_route(id,port)
	for id in ids:
		Ship.Layout.cover(copy,stationary,id)
	copy.solve()
	var pinned := _carry_turns(s,copy,internal,step,placement) if keep_turns else 0
	if copy.links_dirty:
		copy.solve()
	var adjusted := 0
	for pair in internal:
		if not _same_path(s.routes[pair[0]].get(pair[1],{}),copy.routes[pair[0]].get(pair[1],{}),step,placement):
			adjusted += 1
	return {"model":copy,"adjusted":adjusted,"pinned":pinned,"released":released,"problem":""}
