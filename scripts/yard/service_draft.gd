extends RefCounted
## A draft owns its proposed bends and crossings. The live ship is never
## drilled, rewired or advanced until the player installs the complete run.
const Ship = preload("res://scripts/yard/ship.gd")
const TrayPreference = preload("res://scripts/yard/tray_preference.gd")
const Hull = Ship.Hull
const PlacementGrid = preload("res://scripts/yard/placement_grid.gd")
var original: Ship
var model: Ship
var origin: int
var port: String
var target: int
var first: int
var last: int
var boundary := -1
var guide: Dictionary
var history := []
var cutting := false
var adding_node := false
var node_press := Vector2.INF
var candidate := Vector3.ZERO
var problem := ""
var held := -1
var held_deck := -1
var before_drag := {}
var dragged := false
var slide := {}
var picked_span := -1
# A gap lives only in the deck editor. The ship always has two connected ports.
var gap := {}
const SNAP_PIXELS := 9.0
var snapping := true
var grid_step := 0.0
var snapped_to := {}
var router: Ship.Router
var obstruction := ""
var supports: TrayPreference
var preferred := {}
var no_match := false


func _init(s: Ship,id: int,service: String,deck: int) -> void:
	original = s
	router = Ship.Router.new(s.parts,s.walls)
	origin = id
	port = service
	target = s.peer(id,port)
	first = mini(s.service_deck(id),s.service_deck(target))
	last = maxi(s.service_deck(id),s.service_deck(target))
	guide = s.parts[id].guides.get(port,{"bends":{},"crossings":{}}).duplicate(true)
	if first!=last:
		boundary = clampi(deck,first,last-1)
	_refresh()


func level(deck: int) -> int:
	return int(deck in guide.get("ceilings",[]))


func change_level(deck: int,ceiling: bool) -> void:
	if not on_deck(deck) or level(deck)==int(ceiling):
		return
	stop_cut()
	history.append(guide.duplicate(true))
	if ceiling:
		guide.get_or_add("ceilings",[]).append(deck)
	else:
		guide.ceilings.erase(deck)
		if not guide.ceilings:
			guide.erase("ceilings")
	_refresh()


func toggle_diagonal() -> void:
	if held>=0 or slide:
		return
	stop_cut()
	history.append(guide.duplicate(true))
	if guide.get("diagonal",false):
		guide.erase("diagonal")
	else:
		guide.diagonal = true
	_refresh()


func available(rail: Dictionary,deck: int) -> bool:
	return rail.level==level(deck) and (rail.id!=origin or rail.port!=port)


func _snap_radius(scale: float) -> float:
	return minf(SNAP_PIXELS/scale,grid_step*0.5) if grid_step else SNAP_PIXELS/scale


func snap_point(deck: int,at: Vector2,scale: float,record := true) -> Vector2:
	var result := at.snappedf(grid_step) if grid_step else at
	var closest := {}
	if snapping:
		var limit := _snap_radius(scale)
		for rail in original.space.rails[deck]:
			if not available(rail,deck):
				continue
			var near := Geometry2D.get_closest_point_to_segment(at,rail.a,rail.b)
			var dist := at.distance_to(near)
			if dist<limit:
				limit = dist
				result = PlacementGrid.along_segment(near,rail.a,rail.b,grid_step)
				closest = rail
	if record:
		snapped_to = closest
	return result


func _snap_span(deck: int,a: Vector2,b: Vector2,side: Vector2,scale: float) -> float:
	snapped_to = {}
	var shift := 0.0
	var limit := _snap_radius(scale)
	var along := Ship.ServiceSpace.direction(a,b)
	for rail in original.space.rails[deck]:
		if not Ship.ServiceSpace.parallel(rail.along,along) or not available(rail,deck):
			continue
		# Only a parallel rail with real overlap can share supports.
		if minf(a.dot(rail.along),b.dot(rail.along))>=rail.hi or maxf(a.dot(rail.along),b.dot(rail.along))<=rail.lo:
			continue
		var diff := side.dot(rail.a-a)
		if absf(diff)<limit:
			limit = absf(diff)
			shift = diff
			snapped_to = rail
	return shift


func _refresh() -> void:
	no_match = false
	# Rebuild from the live snapshot so switching from a proposed cut to a
	# shaft doesn't leave an accidental hole, even on a multi-deck run.
	var copy: Ship = original.edit_copy()
	var layout := guide.duplicate(true)
	if candidate!=Vector3.ZERO and not problem:
		layout.crossings[boundary] = candidate
	for h in layout.crossings.values():
		if h.x!=Hull.LIFT and h not in copy.cuts:
			if not copy.cut(Vector2(h.x,h.y),h.z):
				problem = "No clearance for this hatch."
				return
	if copy.route(origin,port,target,layout):
		copy.solve()
		if copy.peer(origin,port)==target:
			model = copy
			supports = TrayPreference.new(model,origin,port)
			return
	problem = "No clear route. Move the bend or choose another passage."


func run() -> Dictionary:
	return model.routes[origin][port]


func old_run() -> Dictionary:
	return original.routes[origin][port]


func on_deck(deck: int) -> bool:
	return deck>=first and deck<=last


func choose_deck(deck: int) -> void:
	if first!=last and on_deck(deck) and deck not in [boundary,boundary+1]:
		boundary = clampi(deck,first,last-1)
	stop_cut()


func stop_cut() -> void:
	picked_span = -1
	gap = {}
	adding_node = false
	snapped_to = {}
	obstruction = ""
	var had_preview := candidate!=Vector3.ZERO
	cutting = false
	candidate = Vector3.ZERO
	problem = ""
	if had_preview:
		_refresh()


func try_cut(at: Vector3) -> void:
	if at==candidate:
		return
	candidate = at
	problem = ""
	if at!=Vector3.ZERO and at not in original.cuts:
		problem = original.cut_problem(at,true)
	_refresh()


func crossing(at: Vector3) -> void:
	if at==Vector3.ZERO or problem or boundary<0 or at.y!=Hull.PLATES[boundary]:
		return
	history.append(guide.duplicate(true))
	guide.crossings[boundary] = at
	candidate = Vector3.ZERO
	stop_cut()
	_refresh()


func through_shaft() -> void:
	if boundary>=0:
		stop_cut()
		crossing(Ship.shaft(boundary))


# Index of the straight section under the pointer, in physical plan coordinates.
func span_at(deck: int,at: Vector2,radius: float) -> int:
	if cutting or gap or not on_deck(deck) or bend_at(deck,at,radius)>=0:
		return -1
	var path: PackedVector2Array = run().plans[deck]
	var nearest := -1
	var best := radius
	for i in range(path.size()-1):
		var d := at.distance_to(Geometry2D.get_closest_point_to_segment(at,path[i],path[i+1]))
		if d<best:
			nearest = i
			best = d
	if adding_node and nearest>=0 and bend_at(deck,node_position(deck,nearest,at),radius)>=0:
		return -1
	return nearest


func press_span(deck: int,index: int,at: Vector2) -> void:
	obstruction = ""
	snapped_to = {}
	before_drag = guide.duplicate(true)
	held_deck = deck
	dragged = false
	var path: PackedVector2Array = run().plans[deck]
	var side := Ship.ServiceSpace.normal(Ship.ServiceSpace.direction(path[index],path[index+1]))
	slide = {"path":path,"index":index,"side":side,"start":at,"offset":0.0,"gates":run().crossings}


func drag_span(deck: int,at: Vector2,scale: float) -> void:
	if slide.is_empty() or held_deck!=deck:
		return
	if at.distance_to(slide.start)*scale>=3:
		dragged = true
		picked_span = -1
	var side: Vector2 = slide.side
	var offset := side.dot(at-slide.start)
	if not grid_step:
		offset = roundf(offset)
	if absf(offset)*scale<3:
		offset = 0
	# Always work from the path at mouse-down. Slide just this edge and
	# extend its neighbours, adding elbows at fixed machine ports or risers.
	var path: PackedVector2Array = slide.path
	var index: int = slide.index
	snapped_to = {}
	obstruction = ""
	if offset:
		if snapping:
			offset += _snap_span(deck,path[index]+side*offset,path[index+1]+side*offset,side,scale)
		if grid_step and not snapped_to:
			# Move parallel to the original span through the nearest dot at
			# the grab point. Its ends still follow the adjoining elbows.
			var grip := Geometry2D.get_closest_point_to_segment(slide.start,path[index],path[index+1])
			offset = side.dot((grip+side*offset).snappedf(grid_step)-path[index])
		if absf(offset)<Ship.ServiceSpace.EPS:
			offset = 0.0
	var a := path[index]+side*offset
	var b := path[index+1]+side*offset
	if not Ship.tray_contains(deck,a) or not Ship.tray_contains(deck,b):
		obstruction = "Keep both bends inside the deck. Release to cancel this move."
		snapped_to = {}
		return
	if offset==slide.offset:
		return
	guide = before_drag.duplicate(true)
	slide.offset = offset
	if offset:
		var points: Array = []
		for i in path.size():
			if i==0 or i==path.size()-1 or i<index or i>index+1:
				points.append(path[i])
			if i==index:
				points.append_array([a,b])
		_set_path(deck,points,slide.gates)
	_refresh()


# Preserve the actual turns (including automatic ones) either side of the
# edit. Otherwise the solver can also move a remote elbow or change shafts.
func _set_path(deck: int,points: Array,gates: Dictionary) -> void:
	var bends := []
	for i in range(1,points.size()-1):
		if points[i]!=points[i-1] and points[i]!=points[-1]:
			bends.append(points[i])
	if bends.is_empty():
		guide.bends.erase(deck)
	else:
		guide.bends[deck] = bends
	for gate in [deck-1,deck]:
		if gates.has(gate):
			guide.crossings[gate] = gates[gate]


func release_span() -> void:
	if slide.is_empty():
		return
	if obstruction:
		guide = before_drag
		_refresh()
		obstruction = "Move cancelled. Keep bends inside the hull."
	elif slide.offset:
		history.append(before_drag)
	elif not dragged:
		picked_span = -1 if slide.index==picked_span else slide.index
	slide = {}


func lift_span() -> void:
	if picked_span<0 or slide or held>=0 or gap:
		return
	var path: PackedVector2Array = run().plans[held_deck]
	gap = {"a":path[picked_span],"b":path[picked_span+1],"pins":[],"aim":Vector2.INF,
		"path":PackedVector2Array(),"blocked":false}
	obstruction = ""
	snapped_to = {}


func aim_gap(at: Vector2,scale: float) -> void:
	snapped_to = {}
	gap.aim = Vector2.INF
	if at.is_finite():
		var aim: Vector2 = gap.b if at.distance_to(gap.b)*scale<14 else snap_point(held_deck,at,scale)
		if Ship.tray_contains(held_deck,aim):
			gap.aim = aim
	var points: Array = [gap.a]+gap.pins
	if gap.aim.is_finite() and not gap.aim.is_equal_approx(points[-1]):
		points.append(gap.aim)
	if points.size()==1:
		gap.path = PackedVector2Array()
		gap.blocked = false
		return
	router.cache.clear()
	var leg := router.section(held_deck,gap.a,points[-1],points.slice(1,-1),guide.get("diagonal",false))
	gap.blocked = not leg
	gap.path = PackedVector2Array(points) if not leg else leg.path


func pin_gap() -> void:
	if not gap.aim.is_finite():
		return
	if gap.aim.is_equal_approx(gap.b):
		join_gap()
	elif not gap.aim.is_equal_approx(gap.pins.back() if gap.pins else gap.a):
		gap.pins.append(gap.aim)


func join_gap(straighten := false) -> void:
	if not gap:
		return
	if not straighten and not gap.pins:
		stop_cut()
		return
	var path := Array(run().plans[held_deck])
	var left := maxi(0,picked_span-int(straighten))
	var right := mini(path.size()-1,picked_span+1+int(straighten))
	var points: Array = path.slice(0,left+1)+gap.pins+path.slice(right)
	var previous := guide.duplicate(true)
	_set_path(held_deck,points,run().crossings)
	stop_cut()
	_refresh()
	if problem or (straighten and Array(run().plans[held_deck])==path):
		guide = previous
		var why := problem
		problem = ""
		_refresh()
		obstruction = why if why else "No shortcut here. Select the section and draw a new path between its ends."
	elif previous!=guide:
		history.append(previous)


func bend_at(deck: int,at: Vector2,radius := 13.0) -> int:
	var bends: Array = guide.bends.get(deck,[])
	for i in bends.size():
		if at.distance_to(bends[i])<radius:
			return i
	return -1


func node_position(deck: int,span: int,at: Vector2) -> Vector2:
	var path: PackedVector2Array = run().plans[deck]
	var point := Geometry2D.get_closest_point_to_segment(at,path[span],path[span+1])
	return PlacementGrid.along_segment(point,path[span],path[span+1],grid_step)


func press_bend(deck: int,at: Vector2,radius := 13.0,scale := 1.0,span := -1) -> void:
	if not on_deck(deck):
		return
	var point := node_position(deck,span,at) if span>=0 else at
	if not Ship.tray_contains(deck,point):
		return
	obstruction = ""
	snapped_to = {}
	node_press = Vector2.INF
	picked_span = -1
	held = bend_at(deck,at,radius) if span<0 else -1
	before_drag = guide.duplicate(true)
	held_deck = deck
	dragged = false
	if held>=0:
		return
	if span<0:
		point = snap_point(deck,at,scale)
		if not Ship.tray_contains(deck,point):
			obstruction = "Keep the bend inside the deck."
			return
	var bends: Array = guide.bends.get_or_add(deck,[])
	if span>=0:
		# The drawn path also includes automatic corners. Only count
		# player pins passed on the way to the clicked section.
		var path: PackedVector2Array = run().plans[deck]
		held = 0
		for i in range(span+1):
			if held<bends.size() and path[i].is_equal_approx(bends[held]):
				held += 1
		adding_node = false
		node_press = at if grid_step else at.round()
	else:
		held = bends.size()
	bends.insert(held,point)
	dragged = true
	_refresh()


func drag_bend(deck: int,at: Vector2,scale := 1.0) -> void:
	if held<0 or deck!=held_deck:
		return
	# A click pins the exact point on the line, even next to another
	# tray. Only snap or round it after the player starts dragging.
	if node_press.is_finite():
		if node_press.distance_to(at)*scale<3:
			return
		node_press = Vector2.INF
	obstruction = ""
	var point := snap_point(deck,at,scale)
	if not Ship.tray_contains(deck,point):
		obstruction = "Keep the bend inside the deck. Release to cancel this move."
		snapped_to = {}
		return
	var old: Vector2 = guide.bends[deck][held]
	if not dragged and old.distance_to(at)*scale<3:
		return
	# A deliberate drag back to the same grid point is still a drag.
	dragged = true
	if old==point:
		return
	guide.bends[deck][held] = point
	_refresh()


func release_bend() -> void:
	if held<0:
		return
	if obstruction:
		held = -1
		guide = before_drag
		_refresh()
		obstruction = "Move cancelled. Keep bends inside the hull."
		return
	if not dragged:
		guide.bends[held_deck].remove_at(held)
		if guide.bends[held_deck].is_empty():
			guide.bends.erase(held_deck)
	if before_drag!=guide:
		history.append(before_drag)
	held = -1
	_refresh()


func prefer_existing() -> void:
	if held>=0 or slide:
		return
	stop_cut()
	if guide==preferred and history:
		back()
		return
	var candidate := TrayPreference.suggest(model,origin,port)
	no_match = not candidate
	if candidate:
		history.append(guide.duplicate(true))
		model = candidate
		guide = model.parts[origin].guides[port].duplicate(true)
		preferred = guide.duplicate(true)
		supports = TrayPreference.new(model,origin,port)


func shortest() -> void:
	stop_cut()
	history.append(guide.duplicate(true))
	guide = {"bends":{},"crossings":{}}
	if history[-1].get("diagonal",false):
		guide.diagonal = true
	_refresh()


func back() -> void:
	if gap:
		if gap.pins:
			gap.pins.pop_back()
		else:
			stop_cut()
		return
	stop_cut()
	if held>=0 or slide:
		slide = {}
		guide = before_drag
		held = -1
		_refresh()
		return
	if not history.is_empty():
		guide = history.pop_back()
		_refresh()
