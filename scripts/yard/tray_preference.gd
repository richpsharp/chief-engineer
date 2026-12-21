extends RefCounted
## Offer ordinary editable pins along installed supports. Compute only on
## request so moving another cable tomorrow cannot move this one today.
const Ship = preload("res://scripts/yard/ship.gd")
const Space = Ship.ServiceSpace
const MAX_DETOUR := 0.20
const SAVING := 0.35 # Discount only metres actually on existing brackets.
const MIN_GAIN := 0.5 / Ship.Hull.METRES
var router: Ship.Router
var shared := 0.0
var total := 0.0
var proposal := {}


# Both the port drag and the route editor compare the solved alternative
# with the same starting layout. Keep the shorter path on a tie.
static func suggest(s: Ship,id: int,port: String) -> Ship:
	var before = new(s,id,port,true)
	if not before.proposal:
		return null
	var candidate: Ship = s.edit_copy()
	if not candidate.route(id,port,s.parts[id][port],before.proposal):
		return null
	candidate.solve()
	var run: Dictionary = candidate.routes[id].get(port,{})
	if not run or run.get("blocked",false) or run.length>s.routes[id][port].length*(1.0+MAX_DETOUR):
		return null
	if candidate.space.kg>=s.space.kg-0.01 or candidate.space.bridge_count>s.space.bridge_count:
		return null
	# A short approach can crowd a neighbouring tray or a shaft even if
	# the suggested shared span has free slots. Check every affected run.
	for owner in s.routes:
		for service in s.routes[owner]:
			if candidate.routes[owner][service].excess>s.routes[owner][service].excess+Space.EPS:
				return null
	if new(candidate,id,port).shared<=before.shared:
		return null
	return candidate


func _init(s: Ship,id: int,port: String,plan := false) -> void:
	var run: Dictionary = s.routes[id].get(port,{})
	if not run or run.get("blocked",false):
		return
	var guide: Dictionary = s.parts[id].guides.get(port,{"bends":{},"crossings":{}}).duplicate(true)
	var changed := false
	if plan:
		router = Ship.Router.new(s.parts,s.walls)
		router.prepare(s.parts,s.cuts)
	for row in run.plans:
		var path: PackedVector2Array = run.plans[row]
		var level := int(row in run.ceilings)
		var tracks := _tracks(s,row,level,id,port,plan)
		shared += _overlap(path,tracks)*Ship.Hull.METRES
		for i in range(1,path.size()):
			total += path[i-1].distance_to(path[i])*Ship.Hull.METRES
		if not plan or not tracks or path.size()<2:
			continue
		# Keep every hand-placed anchor in its original order. The two
		# service heights never share brackets, even at identical XY.
		var pins := []
		var current: Array = guide.bends.get(row,[])
		var a := path[0]
		for k in current.size()+1:
			var b: Vector2 = current[k] if k<current.size() else path[-1]
			pins.append_array(_join(row,a,b,run.diagonal,tracks,run.slots))
			if k<current.size():
				pins.append(current[k])
			a = b
		if pins.size()>current.size():
			guide.bends[row] = pins
			changed = true
	if changed:
		proposal = guide


# Exact bundles are disjoint intervals, unlike the overlapping clearance
# groups. Ignore this line's own supports and any invalid draft geometry.
static func _tracks(s: Ship,row: int,level: int,id: int,port: String,plan: bool) -> Array:
	var tracks := []
	for span in s.space.bundles[row]:
		if span.level!=level:
			continue
		if span.built:
			tracks.append({"a":span.a,"b":span.b,"along":Space.direction(span.a,span.b),"spare":Space.TRAY})
			continue
		for m in span.members:
			if (m.id!=id or m.port!=port) and not s.routes[m.id][m.port].get("blocked",false):
				var along := Space.direction(span.a,span.b)
				tracks.append({"a":span.a,"b":span.b,"along":along,"spare":Space.DIRECT})
				break
	if not plan:
		return tracks
	for area in s.space.trays[row]:
		if area.level!=level:
			continue
		var used: int = area.used
		for m in area.members:
			if m.id==id and m.port==port:
				used -= m.slots
		if used<1:
			continue
		var axis := Space.direction(area.a,area.b)
		for t in tracks:
			var width := Space.WIDTH*0.5 if area.get("shared",false) else 0.0
			if Space.parallel(t.along,axis) and absf(axis.cross(t.a-area.a))<width+Space.EPS:
				if (t.b-area.a).dot(axis)>Space.EPS and (area.b-t.a).dot(axis)>Space.EPS:
					t.spare = mini(t.spare,area.limit-used)
	return tracks


static func _overlap(path: PackedVector2Array,tracks: Array) -> float:
	var result := 0.0
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var axis := Space.direction(a,b)
		for t in tracks:
			if not Space.parallel(t.along,axis) or absf(axis.cross(t.a-a))>Space.EPS:
				continue
			var lo := maxf(minf(a.dot(axis),b.dot(axis)),t.a.dot(axis))
			var hi := minf(maxf(a.dot(axis),b.dot(axis)),t.b.dot(axis))
			result += maxf(0.0,hi-lo)
	return result


func _join(row: int,a: Vector2,b: Vector2,diagonal: bool,tracks: Array,slots: int) -> Array:
	var direct := router.section(row,a,b,[],diagonal)
	if not direct or direct.cost<MIN_GAIN:
		return []
	var existing := _overlap(direct.path,tracks)
	var score: float = direct.cost-SAVING*existing
	var limit: float = direct.cost*(1.0+MAX_DETOUR)
	var best := []
	for t in tracks:
		var axis: Vector2 = t.along
		if slots>t.spare or (not diagonal and axis.x and axis.y):
			continue
		if axis.dot(b-a)<0:
			axis = -axis
		# Approach a diagonal-capable tray at 45 degrees where possible.
		# Square approaches also let lines in adjacent bays use the rail.
		for slope in ([1.0,0.0] if diagonal else [0.0]):
			var u := Geometry2D.get_closest_point_to_segment(a+axis*absf(axis.cross(a-t.a))*slope,t.a,t.b)
			var v := Geometry2D.get_closest_point_to_segment(b-axis*absf(axis.cross(b-t.a))*slope,t.a,t.b)
			var length := axis.dot(v-u)
			if length<MIN_GAIN or a.distance_to(u)+length+b.distance_to(v)>limit:
				continue
			var pins := []
			if not u.is_equal_approx(a):
				pins.append(u)
			if not v.is_equal_approx(b):
				pins.append(v)
			if not pins:
				continue
			var option := router.section(row,a,b,pins,diagonal)
			if not option or option.cost>limit:
				continue
			var reuse := _overlap(option.path,tracks)
			# Charge for extra bends so tiny shared stretches do not
			# create a string of short jogs on an otherwise clear run.
			var cost: float = option.cost-SAVING*reuse+maxi(0,option.path.size()-direct.path.size())*2.0
			if reuse>existing+MIN_GAIN and cost<score-Space.EPS:
				best = pins
				score = cost
	return best
