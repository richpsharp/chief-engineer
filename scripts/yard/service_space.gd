extends RefCounted
## Services use direct mounts wherever permanent trays are absent.
## Rebuild the shared geometry when a line or permanent section changes.
const Hull = preload("res://ships/morrow_yard.gd")
const Sockets = preload("res://scripts/yard/sockets.gd")
const DIRECT := 2
const TRAY := 5
const SHAFT := 6
const HATCH := 3
const WIDTH := 2.0*Hull.TRAY_MARGIN
const MAX_LOSS := 0.20
const HALF_LOSS := 5.0 # Metres over by one slot for half the maximum loss.
const DIRECT_KG_PER_M := 3.0
const KG_PER_M := 8.0
const BRIDGE_KG := 25.0
var metres := 0.0
var kg := 0.0
var bridge_count := 0
var moment := Vector3.ZERO # Mass-weighted position of all the support hardware (kg).
var rails := [[],[],[],[],[]] # Exact spans for snapping, including single lines.
var bridges := [[],[],[],[],[]]
var branches := [[],[],[],[],[]]
var trays := [[],[],[],[],[]] # Clearance groups within a metre.
var bundles := [[],[],[],[],[]] # Lines on the very same brackets.
var gates := {}
var crowded := 0 # Number of distinct runs affected, across all decks.


# Tolerance in plan units (about 0.05 mm) for coincident projections.
const EPS := 0.001


static func direction(a: Vector2,b: Vector2) -> Vector2:
	var d := (b-a).normalized()
	return -d if d.x<0 or (d.x==0 and d.y<0) else d


static func normal(along: Vector2) -> Vector2:
	return Vector2.RIGHT if along.x==0 else Vector2(-along.y,along.x)


static func parallel(a: Vector2,b: Vector2) -> bool:
	return absf(a.cross(b))<0.00001


static func height(deck: int,ceiling: bool) -> float:
	return [254,319,401,502,583][deck] if ceiling else [299,371,477,558,638][deck]


func passage(at: Vector3) -> Dictionary:
	if gates.has(at):
		return gates[at]
	var idx := Hull.PLATES.find(int(at.y))
	return {"gate":at,"deck":idx,"used":0,"limit":SHAFT if at.x==Hull.LIFT else HATCH,"members":[]}


# Count the physical spans once. Nearby parallel lines may share a slot
# limit even though they sit on different steel.
func support_lengths(deck: int,level: int,line := {}) -> Dictionary:
	var lengths := {"permanent":0.0,"automatic":0.0,"empty":0.0}
	for span in bundles[deck]:
		if span.level!=level:
			continue
		if line and not span.members.any(func(m): return m.id==line.id and m.port==line.port):
			continue
		var length: float = span.a.distance_to(span.b)*Hull.METRES
		if span.built:
			lengths.permanent += length
			if not span.members:
				lengths.empty += length
		else:
			lengths.automatic += length
	return lengths


func busiest(deck := -1,level := -1) -> Dictionary:
	var best := {}
	var pressure := 0.0
	for row in trays.size():
		if deck>=0 and row!=deck:
			continue
		for group in trays[row]:
			if level>=0 and group.level!=level:
				continue
			var ratio: float = float(group.used)/group.limit
			if not best or ratio>pressure:
				best = group
				pressure = ratio
	for gate in gates.values():
		if deck>=0 and deck not in [gate.deck,gate.deck+1]:
			continue
		var ratio: float = float(gate.used)/gate.limit
		if ratio>pressure:
			best = gate
			pressure = ratio
	return best


func tray_at(deck: int,pt: Vector2,level := -1) -> Dictionary:
	var best := {}
	var distance := WIDTH*0.6
	for group in trays[deck]:
		if level>=0 and group.level!=level:
			continue
		var d := pt.distance_to(Geometry2D.get_closest_point_to_segment(pt,group.a,group.b))
		if d<distance:
			best = group
			distance = d
	return best


func _span(lanes: Dictionary,directions: Array,deck: int,level: int,a: Vector2,b: Vector2,line: Dictionary,i: int) -> void:
	if a==b:
		return
	# A tray has its own longitudinal and transverse coordinates.
	# Use the same basis for parallel spans, including reversed runs.
	var along := direction(a,b)
	for basis in directions[deck]:
		if parallel(basis,along):
			along = basis
			break
	if along not in directions[deck]:
		directions[deck].append(along)
	var side := normal(along)
	var key := [deck,level,along]
	var lane: Array = lanes.get_or_add(key,[])
	var across := side.dot(a)
	for seg in lane:
		if absf(seg.across-across)<EPS:
			across = seg.across
			break
	var lo := minf(a.dot(along),b.dot(along))
	var hi := maxf(a.dot(along),b.dot(along))
	rails[deck].append({"a":a,"b":b,"along":along,"level":level,"id":line.get("id",0),"port":line.get("port",""),
		"lo":lo,"hi":hi,"across":across,"end":i})
	lane.append({"lo":lo,"hi":hi,"across":across,"line":line})


func _init(routes: Dictionary,laid := []) -> void:
	var lanes := {}
	var directions := [[],[],[],[],[]]
	# Permanent steel participates in mass, snapping and crossings, with
	# no line or occupied slot of its own. Use its exact axis first.
	for i in laid.size():
		var t: Dictionary = laid[i]
		_span(lanes,directions,t.row,t.level,t.a,t.b,{},i)
	for id in routes:
		for port in routes[id]:
			var run: Dictionary = routes[id][port]
			run.slots = 2 if Sockets.family(port)=="loop" else 1
			run.clear_eff = run.get("clear_eff",run.eff)
			run.bridge_metres = 0.0
			run.bridge_count = 0
			run.excess = 0.0
			run.tray_peak = 0
			run.tray_limit = TRAY
			var line := {"id":id,"port":port,"slots":run.slots}
			for at in run.crossings.values():
				var gate := passage(at)
				gate.used += line.slots
				gate.members.append(line)
				gates[at] = gate
			for deck in run.plans:
				var path: PackedVector2Array = run.plans[deck]
				for i in range(1,path.size()):
					_span(lanes,directions,deck,int(deck in run.get("ceilings",[])),path[i-1],path[i],line,i)
	for gate in gates.values():
		var height: float = (Hull.DECK_Y[gate.deck+1]-Hull.DECK_Y[gate.deck])*Hull.METRES
		for line in gate.members:
			routes[line.id][line.port].excess += height*maxi(0,gate.used-gate.limit)
	for key in lanes:
		_measure(key[0],key[2],key[1],lanes[key],routes)
	_supports(routes)
	for id in routes:
		for run in routes[id].values():
			run.eff = run.clear_eff
			if run.bridge_count:
				run.eff = 1.0/(1.0/run.clear_eff+run.drop*run.bridge_metres)
			run.bridge_loss = run.clear_eff-run.eff
			var before_crowding: float = run.eff
			if run.excess>0:
				crowded += 1
				# Allow cramped retrofits. Even heavily shared lines still
				# work, so a short crowded path can beat a long empty one.
				run.eff *= 1.0-MAX_LOSS*run.excess/(HALF_LOSS+run.excess)
			run.crowding_loss = before_crowding-run.eff


func _supports(routes: Dictionary) -> void:
	# Exact bundles split at every change of hardware. Permanent steel
	# replaces the direct mounts underneath it, even on a shared run.
	for deck in bundles.size():
		for span in bundles[deck]:
			var m: float = span.a.distance_to(span.b)*Hull.METRES
			metres += m
			_weigh(deck,span.level,(span.a+span.b)*0.5,m*(KG_PER_M if span.built else DIRECT_KG_PER_M))
	# A bundle meeting another bundle needs one fitting, even at an
	# oblique crossing or a pin that splits one line into two spans.
	for deck in rails.size():
		var seen := [[],[]]
		for i in rails[deck].size():
			var a: Dictionary = rails[deck][i]
			for j in i:
				var b: Dictionary = rails[deck][j]
				if a.level!=b.level or a.along==b.along:
					continue
				var hit = Geometry2D.segment_intersects_segment(a.a,a.b,b.a,b.b)
				if hit==null or seen[a.level].any(func(pt): return pt.distance_to(hit)<EPS):
					continue
				seen[a.level].append(hit)
				_crossing(deck,a.level,hit,routes)


func _crossing(deck: int,level: int,at: Vector2,routes: Dictionary) -> void:
	var lines := _contacts(deck,level,at)
	var axes := []
	for line in lines:
		for axis in line.through:
			if axis not in axes:
				axes.append(axis)
	# Empty steel may carry a bridge but never appears as a service.
	lines = lines.filter(func(line): return not line.port.is_empty())
	if lines.size()<2 and axes.size()<2:
		return
	var node := {"deck":deck,"at":at,"level":level,"members":lines,"over":[],"under":[],"turning":[]}
	# The most transverse tray stays underneath. For equal slopes use
	# a stable tie break so reversing either cable does not swap the loss.
	axes.sort_custom(func(a,b): return a.y<b.y if a.x==b.x else a.x<b.x)
	for line in lines:
		if not line.through:
			node.turning.append(line)
			continue
		if axes[0] in line.through:
			node.under.append(line)
		if line.through.any(func(axis): return axis!=axes[0]):
			node.over.append(line)
	if axes.size()<2:
		branches[deck].append(node)
		return
	node.bridge = true
	node.upper = axes[-1]
	node.lower = axes[0]
	bridges[deck].append(node)
	bridge_count += 1
	_weigh(deck,level,at,BRIDGE_KG)
	for line in node.over:
		var run: Dictionary = routes[line.id][line.port]
		run.bridge_metres += bridge_equivalent(deck)
		run.bridge_count += 1


static func bridge_equivalent(deck: int) -> float:
	# Loss like two level changes plus a fitting. This does not change
	# the geometric cable length or add fictitious support mass.
	return 2.0*(height(deck,false)-height(deck,true))*Hull.METRES+0.5


static func fitting_loss(run: Dictionary,deck: int) -> float:
	# Recover the marginal loss from just this arch while holding the
	# line's other bridges and crowding at their current values.
	var before_crowding: float = run.eff+run.crowding_loss
	var fraction: float = before_crowding*run.drop*bridge_equivalent(deck)
	return run.eff*fraction/(1.0-fraction)


func _contacts(deck: int,level: int,at: Vector2) -> Array:
	var lines := {}
	for rail in rails[deck]:
		if rail.level!=level or at.distance_to(Geometry2D.get_closest_point_to_segment(at,rail.a,rail.b))>EPS:
			continue
		var axis: Vector2 = rail.along
		var key := [rail.id,rail.port] if rail.port else [null,rail.along]
		var line: Dictionary = lines.get_or_add(key,{"id":rail.id,"port":rail.port,
			"slots":2 if Sockets.family(rail.port)=="loop" else 1,"arms":[],"through":[]})
		var pos := at.dot(axis)
		if pos-rail.lo>EPS and -axis not in line.arms:
			line.arms.append(-axis)
		if rail.hi-pos>EPS and axis not in line.arms:
			line.arms.append(axis)
		if axis in line.arms and -axis in line.arms and axis not in line.through:
			line.through.append(axis)
	return lines.values()


func _weigh(deck: int,level: int,at: Vector2,weight: float) -> void:
	kg += weight
	moment += Vector3(at.x,height(deck,level==1),at.y)*weight


func _measure(deck: int,along: Vector2,level: int,segments: Array,routes: Dictionary) -> void:
	var side := normal(along)
	# Split only at actual endpoints. Perpendicular crossings and lines on
	# other decks never share a tray. No snapping to a hidden placement grid.
	var ends := {}
	for seg in segments:
		ends[seg.lo] = true
		ends[seg.hi] = true
	# Reprojecting a diagonal or casing edge can leave the two ends a
	# fraction of a millimetre apart. Avoid a phantom overloaded mount.
	var ordered := ends.keys()
	ordered.sort()
	var stops := []
	for edge in ordered:
		if not stops or edge-stops[-1]>EPS:
			stops.append(edge)
		ends[edge] = stops[-1]
	for seg in segments:
		seg.lo = ends[seg.lo]
		seg.hi = ends[seg.hi]
	segments.sort_custom(func(a,b): return a.across<b.across)
	var previous := {}
	var exact := {}
	for i in range(1,stops.size()):
		var lo: float = stops[i-1]
		var hi: float = stops[i]
		var active := []
		for seg in segments:
			if seg.lo<=lo and seg.hi>=hi:
				active.append(seg)
		# Exact collinear spans draw the hardware. The wider clearance
		# groups below include neighbours on separate brackets, too.
		var tracks := {}
		var installed := {}
		for seg in active:
			var sharing: Array = tracks.get_or_add(seg.across,[])
			if not seg.line:
				installed[seg.across] = true
			elif seg.line not in sharing:
				sharing.append(seg.line)
		var peaks := {}
		for cross in tracks:
			var a: Vector2 = along*lo+side*cross
			var b: Vector2 = along*hi+side*cross
			var built := installed.has(cross)
			if exact.has(cross) and exact[cross].b==a and exact[cross].members==tracks[cross] and exact[cross].built==built:
				exact[cross].b = b
			else:
				exact[cross] = {"a":a,"b":b,"level":level,"members":tracks[cross],"built":built}
				bundles[deck].append(exact[cross])
				if not built:
					var mount: Dictionary = exact[cross]
					mount.deck = deck
					mount.limit = DIRECT
					mount.used = 0
					for line in mount.members:
						mount.used += line.slots
					trays[deck].append(mount)
			if not built:
				_pressure(exact[cross],peaks,routes)
		# A line may belong to two overlapping metre-wide groups. Charge it
		# for the tightest fit once per interval, even if it doubles back.
		var current := {}
		var last_end := 0
		for start in active.size():
			var stop := start
			while stop<active.size() and active[stop].across-active[start].across<WIDTH:
				stop += 1
			if stop<=last_end:
				continue
			last_end = stop
			var shared: bool = active[start].across!=active[stop-1].across
			if not shared and not installed.has(active[start].across):
				continue # Already measured at the direct mounts.
			var members := []
			var used := 0
			for j in range(start,stop):
				var line: Dictionary = active[j].line
				if line and line not in members:
					members.append(line)
					used += line.slots
			# Keep empty supports selectable. Nearby parallel runs still
			# use the available clearance, even on separate brackets.
			var across: float = (active[start].across+active[stop-1].across)*0.5
			var a: Vector2 = along*lo+side*across
			var b: Vector2 = along*hi+side*across
			if previous.has(across) and previous[across].members==members and previous[across].shared==shared:
				current[across] = previous[across]
				current[across].b = b
			else:
				current[across] = {"deck":deck,"level":level,"a":a,"b":b,"members":members,"used":used,"limit":TRAY,"shared":shared}
				trays[deck].append(current[across])
			_pressure(current[across],peaks,routes)
		previous = current
		for key in peaks:
			var run: Dictionary = routes[key[0]][key[1]]
			run.excess += (hi-lo)*Hull.METRES*peaks[key]


# Direct brackets hold two slots on their own centreline. The metre-wide
# envelope still caps all adjacent runs together at five, including trays.
func _pressure(area: Dictionary,peaks: Dictionary,routes: Dictionary) -> void:
	for line in area.members:
		var key := [line.id,line.port]
		peaks[key] = maxi(peaks.get(key,0),area.used-area.limit)
		var run: Dictionary = routes[line.id][line.port]
		if area.used*run.tray_limit>run.tray_peak*area.limit:
			run.tray_peak = area.used
			run.tray_limit = area.limit
