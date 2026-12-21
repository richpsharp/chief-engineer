extends RefCounted
## Geometry checks for an unfinished refit. A conflict is derived from the
## current layout, never a flag the player can dismiss to enable simulation.
const Hull = preload("res://ships/morrow_yard.gd")
const Sockets = preload("res://scripts/yard/sockets.gd")
const Rooms = preload("res://scripts/yard/compartments.gd")
const Router = preload("res://scripts/yard/deck_router.gd")


static func label(s,id: int) -> String:
	return "%s %02d" % [Hull.KIT[s.parts[id].kind].title,id]


static func contact(s,kind: String,row: int,x: float,z: float,id: int,turns := 0) -> bool:
	var p: Dictionary = s.parts[id]
	if p.row==row:
		return Hull.footprint(kind,x,z,turns).grow(4).intersects(s.footprint(id))
	return Hull.bounds(kind,row,x,turns).grow(2).intersects(s.rect(id)) and absf(p.z-z)<(Hull.deck_size(p.kind,p.turns).y+Hull.deck_size(kind,turns).y)*0.5+4


static func on_ship(row: int,x: float,z: float) -> bool:
	if row<5:
		return Router.inside(row,Vector2(x,z))
	if row<Hull.SPANS.size() and z==0:
		for span in Hull.SPANS[row]:
			if x>=span[0] and x<=span[1]:
				return true
	return false


static func issue(row: int,at: Vector2,why: String,id := 0) -> Dictionary:
	return {"row":row,"at":at,"why":why,"id":id,"other":0,"owner":0,"port":"","wall":-1,"hole":Vector3.ZERO}


static func valid_tray(t: Variant) -> bool:
	return t is Dictionary and t.get("row") is int and t.get("level") is int and t.level in [0,1] \
		and t.get("a") is Vector2 and t.get("b") is Vector2 and Router.inside(t.row,t.a) and Router.inside(t.row,t.b) \
		and t.a.distance_to(t.b)*Hull.METRES>=0.1


static func tray_issue(router: Router,t: Dictionary) -> Dictionary:
	for id in router.decks[t.row]:
		var area: Rect2 = router.decks[t.row][id]
		var at := Router.interior(area.grow(-0.001),t.a,t.b)
		if not at.is_finite():
			continue
		if id>0:
			return issue(t.row,at,"Tray under equipment",id)
		var hit := issue(t.row,at,"Tray through wall")
		hit.wall = area.get_center().x
		return hit
	return {}


static func structure(s) -> Array:
	var result := []
	var seen := []
	for id in s.parts:
		var p: Dictionary = s.parts[id]
		var at := Vector2(p.x,p.z)
		if not Hull.supported(p.kind,p.row,p.x,p.turns) or absf(p.z)>Hull.transverse_limit(p.kind,p.row,p.x,p.turns):
			var lift: bool = p.row<5 and absf(p.x-Hull.LIFT)<24+Hull.deck_size(p.kind,p.turns).x/2
			result.append(issue(p.row,at,"Lift clearance" if lift else "Outside mounting area",id))
		for other in seen:
			if contact(s,p.kind,p.row,p.x,p.z,other,p.turns):
				var pair := issue(p.row,at,"Equipment overlap",id)
				pair.other = other
				result.append(pair)
		seen.append(id)
		for w in s.walls:
			if w.row==p.row and Rooms.face(w).grow(2).intersects(s.footprint(id)):
				var hit := issue(p.row,at,"Fixed bulkhead" if w.fixed else "Partition clearance",id)
				hit.wall = w.x
				result.append(hit)
		for h in s.hatches:
			if s.touches(h,p.row) and s.hatch_rect(h).intersects(s.footprint(id)):
				var hatch := issue(p.row,at,"Deck hatch blocked",id)
				hatch.hole = h
				result.append(hatch)
	for h in s.hatches:
		var why: String = s.hatch_clearance(h)
		if why:
			var row := Hull.PLATES.find(int(h.y))
			var hit := issue(row,Vector2(h.x,h.z),"Hatch clearance")
			hit.hole = h
			hit.hint = why
			result.append(hit)
	for wi in s.walls.size():
		var w: Dictionary = s.walls[wi]
		var earlier := {"x":w.x,"row":w.row,"door":w.door,"seals":[]}
		for i in w.seals.size():
			var z: int = w.seals[i]
			if Rooms.transit_problem(earlier,z):
				var hit := issue(w.row,Vector2(w.x,z),"Transit clearance")
				hit.wall = w.x
				hit.transit = i
				hit.frame = wi
				result.append(hit)
			earlier.seals.append(z)
		if not w.fixed:
			var others: Array = s.walls.duplicate()
			others.erase(w)
			var problem := Rooms.spacing(others,w.row,w.x)
			if problem:
				var hit := issue(w.row,Vector2(w.x,w.door),problem)
				hit.wall = w.x
				result.append(hit)
		for h in s.cuts:
			if s.touches(h,w.row) and absf(h.x-w.x)<Rooms.HALF+s.HATCH_HALF:
				var hit := issue(w.row,Vector2(h.x,h.z),"Opening crosses wall")
				hit.wall = w.x
				hit.hole = h
				result.append(hit)
	if s.laid_trays:
		var router := Router.new(s.parts,s.walls)
		for i in s.laid_trays.size():
			var conflict := tray_issue(router,s.laid_trays[i])
			if conflict:
				conflict.tray = i
				result.append(conflict)
	return result


static func blocked(s,router: Router,owner: int,port: String) -> Dictionary:
	var p: Dictionary = s.parts[owner]
	var to: int = p[port]
	var guide: Dictionary = p.guides.get(port,{"bends":{},"crossings":{}})
	var result := issue(s.service_deck(owner),Vector2(p.x,p.z),"No clear route",owner)
	result.owner = owner
	result.other = to
	result.port = port
	var checks := []
	for row in guide.bends:
		for pt in guide.bends[row]:
			checks.append([row,pt,"Bend blocked"])
	for idx in guide.crossings:
		var gate: Vector3 = guide.crossings[idx]
		for row in [idx,idx+1]:
			for dx in [0,s._offset(owner,port)]:
				checks.append([row,Vector2(gate.x+dx,gate.z),"Passage blocked"])
	for id in [owner,to]:
		if s.parts[id].row>=5:
			continue
		var key: String = s.Sockets.route_pair(p,port)[1] if id==owner else p.ends[port]
		var pt: Vector3 = s.Sockets.point(s.parts[id],key)
		var row: int = s.parts[id].row
		checks.append([row,router.terminal(row,id,Vector2(pt.x,pt.z)),"Port blocked"])
	for check in checks:
		var row: int = check[0]
		var pt: Vector2 = check[1]
		if router.free_at(row,pt):
			continue
		result.row = row
		result.at = pt
		result.why = check[2]
		for id in router.decks[row]:
			if id>0 and Router.blocks(router.decks[row][id],pt):
				result.id = id
				result.other = 0
				break
		for w in s.walls:
			if w.row==row and absf(w.x-pt.x)<Rooms.HALF:
				result.wall = w.x
		break
	return result


# Preserve the old plan of a displaced run until the engineer agrees to
# the detour. Moving the obstacle again compares against that same run.
static func covered_span(path: PackedVector2Array,area: Rect2) -> Dictionary:
	var inner := area.grow(-0.01)
	for i in range(1,path.size()):
		var pt := Router.interior(inner,path[i-1],path[i])
		if pt.is_finite():
			return {"at":pt,"a":path[i-1],"b":path[i]}
	return {}


static func cover(s,routes: Dictionary,id: int,w := {}) -> void:
	var row: int = s.parts[id].row if id else w.row
	if row>=5:
		return
	var areas := [s.footprint(id).grow(Router.CLEARANCE)] if id else Rooms.segments(w)
	for owner in routes:
		for port in routes[owner]:
			var run: Dictionary = routes[owner][port]
			if id==owner or id==run.to or s.parts[owner][port]!=run.to or run.get("blocked",false) or not run.plans.has(row):
				continue
			if s.displaced.any(func(prior): return prior.owner==owner and prior.port==port and prior.row==row):
				continue
			for area in areas:
				if covered_span(run.plans[row],area):
					s.displaced.append({"owner":owner,"port":port,"to":run.to,"row":row,
						"path":run.plans[row],"length":run.length,"eff":run.eff})
					break


static func valid_spans(parts: Dictionary,spans: Variant) -> bool:
	if not spans is Array:
		return false
	for item in spans:
		if not item is Dictionary or item.get("port") not in Sockets.PORTS:
			return false
		for key in ["owner","to"]:
			if not item.get(key) is int or not parts.has(item[key]):
				return false
		if not item.get("row") is int or parts[item.owner][item.port]!=item.to or not item.get("path") is PackedVector2Array:
			return false
		for key in ["length","eff"]:
			if not item.get(key) is float or not is_finite(item[key]):
				return false
		for pt in item.path:
			if not Router.inside(item.row,pt):
				return false
	return true


static func review_spans(s,router: Router) -> void:
	var kept := []
	var reported := {}
	for item in s.displaced:
		if not s.parts.has(item.owner) or s.parts[item.owner][item.port]!=item.to:
			continue
		for obstacle in router.decks[item.row]:
			var area: Rect2 = router.decks[item.row][obstacle]
			var span := covered_span(item.path,area)
			if not span:
				continue
			kept.append(item)
			var run: Dictionary = s.routes[item.owner].get(item.port,{})
			var key := [item.owner,item.port]
			if not run or run.get("blocked",false) or reported.has(key):
				break
			reported[key] = true
			var hit := issue(item.row,span.at,"Line needs detour",maxi(0,obstacle))
			if obstacle<0:
				hit.wall = roundi(area.get_center().x)
			hit.owner = item.owner
			hit.port = item.port
			hit.span = span
			hit.old_length = item.length
			hit.old_eff = item.eff
			s.conflicts.append(hit)
			break
	s.displaced = kept
