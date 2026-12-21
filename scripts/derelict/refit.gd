extends RefCounted
## The shell defines usable spans. A compartment's function follows its contents.
## Positions are bottom-left design coordinates, or ZERO for an item ashore.
const BAYS := {
	"berth":Rect2(597,314,255,60),
	"water":Rect2(907,495,249,63),
	"hold":Rect2(545,573,307,65)
}
# Adjacent deck plates separating the rooms from the engineering cable run.
const PLATES := {"berth":380,"water":487,"hold":567}
const KIND := ["cargo","cargo","cargo","cargo","cargo","cargo",
	"bunk","bunk","bunk","tank","tank","tank","generator"]
const SIZE := {"cargo":Vector2(43,40),"bunk":Vector2(62,43),
	"tank":Vector2(57,37),"generator":Vector2(93,42)}
const NAME := {"cargo":"Freight crate","bunk":"Bunk pair","tank":"Water tank","generator":"Generator"}
const ROOMS := {"cargo":"Freight hold","bunk":"Crew quarters","tank":"Water stores","generator":"Generator bay"}
const GEN := 12
var positions := [
	Vector2(550,638),Vector2(599,638),Vector2(648,638),Vector2(697,638),Vector2(746,638),Vector2(795,638),
	Vector2(609,374),Vector2(687,374),Vector2(766,374),
	Vector2(924,558),Vector2(992,558),Vector2(1060,558),Vector2.ZERO
]
var cuts := []
var left_at_layup := []


func bay_at(point: Vector2) -> String:
	for bay in BAYS:
		if BAYS[bay].grow(3).has_point(point):
			return bay
	return ""


func installed() -> bool:
	return positions[GEN]!=Vector2.ZERO


func room_for(index: int) -> String:
	return bay_at(positions[index])


func contents(bay: String) -> Array:
	var items := []
	for i in positions.size():
		if room_for(i)==bay:
			items.append(i)
	return items


func title(bay: String) -> String:
	var types := {}
	for i in contents(bay):
		types[KIND[i]] = true
	if types.has("generator"):
		return "Generator bay"
	if types.is_empty():
		return "Empty bay"
	return ROOMS[types.keys()[0]] if types.size()==1 else "Mixed stores"


func count_kind(kind: String, ashore := false) -> int:
	var n := 0
	for i in positions.size():
		if KIND[i]==kind and (positions[i]==Vector2.ZERO)==ashore and i not in left_at_layup:
			n += 1
	return n


func depart() -> void:
	for i in GEN:
		if positions[i]==Vector2.ZERO:
			left_at_layup.append(i)


func from_dock(kind: String) -> int:
	for i in positions.size():
		if KIND[i]==kind and positions[i]==Vector2.ZERO and i not in left_at_layup:
			return i
	return -1


func footprint(i: int, pos: Vector2) -> Rect2:
	var size: Vector2 = SIZE[KIND[i]]
	return Rect2(pos-Vector2(0,size.y),size)


func item_at(point: Vector2) -> int:
	for i in positions.size():
		if positions[i]!=Vector2.ZERO and footprint(i,positions[i]).grow(2).has_point(point):
			return i
	return -1


func fits(i: int, pos: Vector2) -> bool:
	var bay := bay_at(pos)
	var area := footprint(i,pos)
	if not bay or BAYS[bay].end.y!=pos.y or not BAYS[bay].encloses(area):
		return false
	for j in positions.size():
		if i!=j and positions[j]!=Vector2.ZERO and footprint(j,positions[j]).grow(3).intersects(area):
			return false
	return true


func placement(i: int, pointer: Vector2) -> Vector2:
	# Find the closest free part of a continuous deck. No mandatory sockets.
	var bay := bay_at(pointer)
	if not bay:
		return Vector2.ZERO
	var span: Rect2 = BAYS[bay]
	var width: float = SIZE[KIND[i]].x
	var desired := clampf(roundf(pointer.x-width/2),span.position.x,span.end.x-width)
	var xs := [desired,span.position.x,span.end.x-width]
	for j in contents(bay):
		if j!=i:
			xs.append(positions[j].x+SIZE[KIND[j]].x+3)
			xs.append(positions[j].x-width-3)
	var best := Vector2.ZERO
	for x in xs:
		var pos := Vector2(x,span.end.y)
		if fits(i,pos) and absf(x-desired)<absf(best.x-desired):
			best = pos
	return best


func plate_at(pointer: Vector2) -> Vector2:
	for bay in PLATES:
		var span: Rect2 = BAYS[bay]
		var y: int = PLATES[bay]
		if absf(pointer.y-y)<=14 and pointer.x>=span.position.x and pointer.x<=span.end.x:
			var cut := Vector2(clampf(roundf(pointer.x),span.position.x+13,span.end.x-13),y)
			for old in cuts:
				if old.distance_to(cut)<28:
					return old
			return cut
	return Vector2.ZERO


func feed_opening() -> Vector2:
	if not installed():
		return Vector2.ZERO
	var pos: Vector2 = positions[GEN]+Vector2(SIZE.generator.x/2,0)
	var plate: int = PLATES[room_for(GEN)]
	var best := Vector2.ZERO
	for cut in cuts:
		if cut.y==plate and absf(cut.x-pos.x)<absf(best.x-pos.x):
			best = cut
	return best


func snapshot() -> Dictionary:
	return {"positions":positions.duplicate(),"cuts":cuts.duplicate(),"left":left_at_layup.duplicate()}


func restore(data: Dictionary) -> bool:
	if not data.get("positions") is Array or data.positions.size()!=KIND.size() or not data.get("cuts") is Array:
		return false
	for pos in data.positions:
		if not pos is Vector2 or not pos.is_finite():
			return false
	positions = data.positions.duplicate()
	if not data.get("left",[]) is Array:
		return false
	left_at_layup = []
	for index in data.get("left",[]):
		if not index is int or index<0 or index>=GEN or positions[index]!=Vector2.ZERO or index in left_at_layup:
			return false
		left_at_layup.append(index)
	for i in positions.size():
		if positions[i]!=Vector2.ZERO and not fits(i,positions[i]):
			return false
	cuts = []
	for cut in data.cuts:
		if not cut is Vector2 or cut==Vector2.ZERO or plate_at(cut)!=cut or cut in cuts:
			return false
		cuts.append(cut)
	return true
