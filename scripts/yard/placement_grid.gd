extends RefCounted
## Snap centres for one fitting on one deck. Rebuild when the fitting or
## deck changes, never for a camera move or a new position of the ghost.
const Ship = preload("res://scripts/yard/ship.gd")
const Hull = Ship.Hull
# Round a tray's spacing up to whole drawing units. Even the closest
# pair of casings must leave room for the router's margin on both sides.
const STEP := ceili(Ship.ServiceSpace.WIDTH)
const FINE := STEP*0.5
const GAP := maxf(STEP,2.0*Ship.Router.CLEARANCE)

var row: int
var kind: String
var skip: int
var turns: int
var points := PackedVector2Array()
var profile := PackedVector2Array()
var mirrors := {} # Exact reflections also work for parts placed freehand.
var _blocked: Array[Rect2] = []
var _runs: Array[PackedVector2Array] = []


# Wall transits, deck openings and machinery share one ship-wide origin.
static func ticks(low: float,high: float) -> Array:
	return range(ceili(low/STEP)*STEP,floori(high)+1,STEP)


# On an existing rail, keep the point on the steel. Align the longer
# axis to a grid line, including on a diagonal or off-grid installation.
static func along_segment(point: Vector2,a: Vector2,b: Vector2,step: float) -> Vector2:
	if step<=0 or a==b:
		return point
	var delta := b-a
	var axis := delta.abs().max_axis_index()
	var t := (snappedf(point[axis],step)-a[axis])/delta[axis]
	return a.lerp(b,clampf(t,0,1))


func _init(ship: Ship,part: String,deck: int,moving: int,split := {},orientation := 0) -> void:
	row = deck
	kind = part
	skip = moving
	turns = orientation
	for id in ship.parts:
		if id!=skip and ship.parts[id].row==row:
			_blocked.append(ship.footprint(id).grow(GAP))
	# A moved machine takes its leads with it. A branch can sit directly
	# on the line being split. Leave all other installed trays intact.
	for id in ship.routes:
		for port in ship.routes[id]:
			var run: Dictionary = ship.routes[id][port]
			if id==skip or run.to==skip or (split and id==split.id and port==split.port):
				continue
			if not run.get("blocked",false) and run.plans.has(row):
				_runs.append(run.plans[row])
	# The elevation only moves fore and aft. Retain an installed part's
	# lateral offset, even when it was originally placed off the grid.
	var lateral: float = ship.parts[skip].z if skip and row<5 else 0.0
	for span in Hull.SPANS[row]:
		for x in ticks(span[0],span[1]):
			if not Hull.supported(kind,row,x,turns):
				continue
			var steps := floori(Hull.transverse_limit(kind,row,x,turns)/STEP)
			for i in range(-steps,steps+1):
				var at := Vector2(x,i*STEP)
				if _clear(ship,at):
					if row<5:
						points.append(at)
					if at.y==lateral:
						profile.append(at)
			if fmod(lateral,STEP)!=0 and _clear(ship,Vector2(x,lateral)):
				profile.append(Vector2(x,lateral))
	if row<5:
		for id in ship.parts:
			var p: Dictionary = ship.parts[id]
			if id!=skip and p.row==row and p.kind==kind and p.z:
				var opposite := Vector2(p.x,-p.z)
				if _clear(ship,opposite):
					mirrors[opposite] = id


func _clear(ship: Ship,at: Vector2) -> bool:
	var area := Hull.footprint(kind,at.x,at.y,turns)
	for other in _blocked:
		if other.intersects(area):
			return false
	var tray := area.grow(Ship.Router.CLEARANCE)
	for path in _runs:
		if Ship.Layout.covered_span(path,tray):
			return false
	return ship.fits(kind,row,at.x,skip,at.y,true,turns)


func nearest(aim: Vector2,in_plan: bool) -> Vector2:
	# Don't pull a blocked drop across the room to a distant open spot.
	var best := Vector2.INF
	var distance := STEP*1.25
	for at in (points if in_plan else profile):
		var gap := aim.distance_to(at) if in_plan else absf(aim.x-at.x)
		if gap<distance:
			best = at
			distance = gap
	if in_plan:
		for at: Vector2 in mirrors:
			var gap := aim.distance_to(at)
			if gap<=distance:
				best = at
				distance = gap
	return best
