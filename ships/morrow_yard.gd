extends RefCounted
## Dimensions in the same 1440 × 900 coordinates as morrow.svg. The lift
## separates two continuous spans on each deck. Neither side has room types.
const DECK_Y := [279,347,440,531,610]
const METRES := 0.053
# X points forward, Y down through the decks, Z to starboard. Both
# projections and the simulation use the original hull drawing's units.
const HALF_BEAM := [91,111,132,114,96]
# Both families fit the same lines. A passive cross has no instruments.
const PASSIVE := {"splice":"junction","return_cross":"manifold","sink_cross":"header",
	"fuel_cross":"fuel_tap","field_splice":"field_tap","plasma_cross":"plasma_tap"}
const DEPTH := {"junction":30,"manifold":30,"header":30,"fuel_tap":30,"field_tap":30,"plasma_tap":30,
	"splice":16,"return_cross":16,"sink_cross":16,"fuel_cross":16,"field_splice":16,"plasma_cross":16,
	"chamber":68,"injector":44,"field":46,"pickup":44,"aux":56,"tank":48,
	"drive":78,"jet":46,"pump":52,"fins":54,"helm":56,"air":48,"bunk":48,"cargo":50}
const SPANS := [
	[[639,853],[901,1044]], [[435,853],[901,1147]],
	[[238,853],[901,1292]], [[365,853],[901,1153]],
	[[547,853],[901,1034]], [[234,577],[850,1254]], [[284,1150]]
]
const PLATES := [308,380,487,567]
const LIFT := 877.0
const TOP := [[160,366],[255,350],[294,290],[326,276],[399,275],[436,292],[471,277],
	[585,263],[632,230],[880,230],[895,217],[975,217],[1036,237],[1150,315],[1266,347],[1384,398]]
const BASE := [[150,506],[277,516],[330,584],[485,600],[555,669],[590,700],[665,700],
	[670,683],[924,683],[929,700],[996,700],[1004,675],[1111,573],[1160,573]]
const ROW_NAMES := ["Deck 01","Deck 02","Deck 03","Deck 04","Deck 05","Dorsal hull","Ventral hull"]
# These legacy identifiers describe which side of the pump the same
# fitting serves. Keep both port layouts so installed pipes load in place.
const COOLANT_CONTROLLER := {"title":"Manifold","width":32,"mass":0.18,"help":"Route hot returns to one pump or split them between pumps. Connect pump outlets to a radiator on the other side."}
const COOLANT_CROSS := {"title":"Coolant cross","width":16,"mass":0.018,"help":"Join coolant pipes on either side of a pump. B is straight. A and C turn."}
const KIT := {
	"junction":{"title":"Power panel","width":32,"mass":0.18,"help":"Set any free port to input or output. Rank sources or set a target mix."},
	"manifold":COOLANT_CONTROLLER,
	"header":COOLANT_CONTROLLER,
	"fuel_tap":{"title":"Fuel manifold","width":32,"mass":0.18,"drop":0.009,"offset":-8,"help":"Set the flow and priority of each injector feeding the same chamber."},
	"field_tap":{"title":"Field panel","width":32,"mass":0.18,"drop":0.023,"offset":0,"help":"Choose which chamber each coil serves and regulate its contribution."},
	"plasma_tap":{"title":"Plasma divider","width":32,"mass":0.18,"drop":0.014,"offset":8,"help":"Choose a chamber for each pickup or rank the chamber inputs for automatic transfer."},
	"splice":{"title":"Power splice","width":16,"mass":0.018,"help":"Branch a power feed. No extra fitting loss or branch protection."},
	"return_cross":COOLANT_CROSS,
	"sink_cross":COOLANT_CROSS,
	"fuel_cross":{"title":"Fuel cross","width":16,"mass":0.018,"drop":0.009,"offset":-8,"help":"Combine injector lines. Use B for the straight run."},
	"field_splice":{"title":"Field splice","width":16,"mass":0.018,"drop":0.023,"offset":0,"help":"Join coil leads without extra fitting loss. No individual regulation."},
	"plasma_cross":{"title":"Plasma cross","width":16,"mass":0.018,"drop":0.014,"offset":8,"help":"Split plasma to pickups. Use B for the straight run."},
	"chamber": {"title":"Chamber","width":80,"mass":5.0,"rating":96.0,"heat":14.0,"kg_per_kwh":0.02,"help":"Link fuel, field and pickup. A generator ignites the core. The core then uses 20 g of fuel per kWh."},
	"injector": {"title":"Injector","width":60,"mass":1.4,"rating":82.0,"drop":0.009,"offset":-8,"help":"Connect H₂ from a tank, then connect the metered outlet to the chamber. Long lines lose pressure."},
	"tank": {"title":"H₂ tank","width":84,"mass":0.25,"kg":900.0,"help":"900 kg of liquid hydrogen. Each outlet feeds one generator or injector. Both draw from the same tank."},
	"field": {"title":"Field coil","width":64,"mass":1.8,"rating":80.0,"drop":0.023,"offset":0,"help":"Confines the plasma. A long field lead sharply reduces the safe burn. Coils on one chamber work together."},
	"pickup": {"title":"Pickup","width":60,"mass":1.9,"rating":40.0,"drop":0.014,"offset":8,"heat":1.5,"help":"Converts plasma to power. Connect power in for ignition. For backup, feed a two-input power panel from this pickup and a generator."},
	"aux": {"title":"Generator","width":80,"mass":4.0,"kw":24.0,"heat":4.0,"kg_per_kwh":0.2,"help":"Supply H₂ from a tank. Use a power panel to share the outlet between ignition and other loads. Idle standby uses no fuel."},
	"drive": {"title":"Main drive","width":146,"mass":11.0,"kw":47.0,"heat":15.0,"kn":18.0,"help":"A long exhaust duct wastes thrust and heats the casing."},
	"jet": {"title":"Thruster","width":68,"mass":2.2,"kw":16.0,"heat":4.6,"kn":5.6,"help":"A hull clamp clears the exhaust. Off-centre thrust turns the ship."},
	"pump": {"title":"Pump","width":76,"mass":2.0,"kw":5.0,"help":"Circulates coolant between hot machinery and a radiator. Long pipes lose pressure."},
	"fins": {"title":"Radiator","width":108,"mass":3.0,"help":"Rejects heat from pumps. Exposure to space makes the fins more effective."},
	"helm": {"title":"Gyro","width":74,"mass":3.0,"kw":5.0,"help":"At full power, gyros add 9, then 4.5, then 2.25 kN·m. Each draws 5 kW even at rest. Lower the dial to save power."},
	"air": {"title":"Scrubber","width":83,"mass":2.4,"kw":4.0,"help":"Recycles cabin air for up to six people. Reserve air buys time during an outage."},
	"bunk": {"title":"Quarters","width":72,"mass":1.8,"help":"Two berths. Occupants draw from the shared cabin air reserve."},
	"cargo": {"title":"Freight","width":57,"mass":5.0,"help":"A full pod carries 4.6 t of freight in a 0.4 t container. Where you stow it affects trim."}
}
# Installed hardware only. Links and room use are derived by the simulation.
# Kind, deck / exterior, centre x, local dial, condition, transverse z.
const MANIFEST := [
	["helm",0,806,1.0,1.0,-39], ["air",0,959,1.0,1.0,28],
	["aux",1,515,1.0,1.0,28], ["bunk",1,631,1.0,1.0,-45], ["bunk",1,720,1.0,1.0,-45],
	["bunk",1,808,1.0,1.0,-45], ["air",1,1053,0.5,1.0,25],
	["drive",2,315,1.0,1.0,0], ["pump",2,492,1.0,0.48,-42], ["chamber",2,699,1.0,1.0,-12],
	["fins",3,497,1.0,1.0,-40], ["pump",3,749,0.7,1.0,32], ["fins",3,1009,1.0,1.0,38],
	["cargo",4,593,1.0,1.0,-29], ["cargo",4,664,1.0,1.0,29],
	["cargo",4,734,1.0,1.0,-29], ["cargo",4,805,1.0,1.0,29],
	["injector",3,608,1.0,1.0,44], ["field",2,805,1.0,1.0,-64],
	["pickup",2,579,1.0,1.0,59], ["pickup",2,961,1.0,1.0,45],
	["junction",1,679,1.0,1.0,27], ["junction",2,466,1.0,1.0,50],
	["manifold",2,565,1.0,1.0,-59], ["manifold",3,804,1.0,1.0,-33],
	["plasma_tap",2,665,1.0,1.0,-85],
	["tank",1,523,1.0,1.0,-48], ["tank",3,450,1.0,1.0,42],
	["junction",1,603,1.0,1.0,46]
]
# Original floor trays at the generator bus, reactor and cooling headers.
# Ends sit half a metre from the corresponding equipment casings.
const TRAY_MARGIN := 0.5/METRES
const FLOOR_TRAYS := [
	[1,663-TRAY_MARGIN,0,874,0],
	[1,555+TRAY_MARGIN,0,555+TRAY_MARGIN,12-TRAY_MARGIN],
	[2,478,0,492,0],
	[2,565,-74-TRAY_MARGIN,581+TRAY_MARGIN,-74-TRAY_MARGIN],
	[2,581+TRAY_MARGIN,-74-TRAY_MARGIN,581+TRAY_MARGIN,-64],
	[2,649-TRAY_MARGIN,-70+TRAY_MARGIN,649-TRAY_MARGIN,-44+TRAY_MARGIN],
	[2,880,0,931-TRAY_MARGIN,0],
	[3,467,0,478,0],
	[3,788-TRAY_MARGIN,6-TRAY_MARGIN,787+TRAY_MARGIN,6-TRAY_MARGIN],
	[3,804,0,880,0],
	[3,804,6-TRAY_MARGIN,804,0],
	[3,787+TRAY_MARGIN,0,787+TRAY_MARGIN,32]]

const TURNED := [9,18,25,29]
# Panel 23 normally uses the pickup. C is its generator standby.
const SETTINGS := [[23,"input_c"]]
# Connections name the machine that owns the route, the service, the
# other machine, optional physical jack and optional diagonal routing.
const CONNECTIONS := [
	[29,"feed",3,"power_out",true],[22,"feed",29,"b_power_out",true],[1,"feed",22,"a_power_out"],[2,"feed",22,"b_power_out"],[7,"feed",22,"c_power_out"],
	[23,"feed",20],[8,"feed",23,"b_power_out"],[9,"feed",23,"a_power_out"],[12,"feed",21],
	[20,"feed",29,"a_power_out",true],[23,"supply",29,"c_power_out",true],
	[3,"fuel",27,"a_hydrogen_out",true],[18,"fuel",28,"a_hydrogen_out",true],
	[24,"loop",9],[8,"loop",24,"b_hot_in",true],[10,"loop",24,"a_hot_in"],[20,"loop",24,"c_hot_in"],
	[25,"loop",12],[3,"loop",25,"a_hot_in"],[21,"loop",25,"b_hot_in"],
	[9,"loop",11],[12,"loop",13],
	[18,"reactor",10],[19,"reactor",10],[26,"reactor",10],
	[20,"reactor",26,"b_plasma_out"],[21,"reactor",26,"c_plasma_out"]]
const OPENINGS := [Vector3(475,487,0),Vector3(660,380,0),Vector3(676,308,0),Vector3(515,380,76)]


static func half_beam(row: int,x: float) -> float:
	# A straight midbody and chamfered ends. Keep a clear central run for
	# every fitting that could be installed on the original elevation.
	var stern: float = SPANS[row][0][0]
	var bow: float = SPANS[row][1][1]
	return minf(HALF_BEAM[row],46.0+minf((x-stern)*0.64,(bow-x)*0.45))


# Quarter turns are clockwise in plan. X is forward and Z is starboard.
const FORWARD := [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]


static func deck_size(kind: String,turns := 0) -> Vector2:
	var size := Vector2(KIT[kind].width,DEPTH[kind])
	return Vector2(size.y,size.x) if turns%2 else size


static func transverse_limit(kind: String,row: int,x: float,turns := 0) -> float:
	if row>=5:
		return 0.0
	var half := deck_size(kind,turns)*0.5
	return minf(half_beam(row,x-half.x),half_beam(row,x+half.x))-half.y


static func footprint(kind: String,x: float,z: float,turns := 0) -> Rect2:
	var size := deck_size(kind,turns)
	return Rect2(Vector2(x,z)-size*0.5,size)


static func opening_limit(plate: int,x: float) -> float:
	return minf(half_beam(plate,x),half_beam(plate+1,x))-10


static func skin(row: int, x: float) -> float:
	var edge: Array = TOP if row==5 else BASE
	for i in range(1,edge.size()):
		if x<=edge[i][0]:
			return remap(x,edge[i-1][0],edge[i][0],edge[i-1][1],edge[i][1])
	return edge.back()[1]


static func center(row: int, x: float, kind: String, turns := 0) -> Vector2:
	if row<5:
		return Vector2(x,DECK_Y[row])
	var r := deck_size(kind,turns).x*0.5
	var y := skin(row,x)
	for pt in (TOP if row==5 else BASE):
		if absf(pt[0]-x)<r:
			y = minf(y,pt[1]) if row==5 else maxf(y,pt[1])
	for sign_x in [-1,1]:
		var side := skin(row,x+r*sign_x)
		y = minf(y,side) if row==5 else maxf(y,side)
	return Vector2(x,roundf(y)+(-31 if row==5 else 31))


static func height(kind: String) -> float:
	# Compact cabinets and crosses have a square face in the elevation.
	return minf(48,KIT[kind].width)


static func bounds(kind: String, row: int, x: float, turns := 0) -> Rect2:
	var size := Vector2(deck_size(kind,turns).x,height(kind))
	return Rect2(center(row,x,kind,turns)-size/2,size)


static func supported(kind: String, row: int, x: float, turns := 0) -> bool:
	if not KIT.has(kind) or row<0 or row>=SPANS.size():
		return false
	var half := deck_size(kind,turns).x*0.5
	for span in SPANS[row]:
		if x-half>=span[0] and x+half<=span[1]:
			return true
	return false


static func plate_at(p: Vector2) -> Vector2:
	for i in PLATES.size():
		if absf(p.y-PLATES[i])>13:
			continue
		for j in 2:
			var left := maxi(SPANS[i][j][0],SPANS[i+1][j][0])+12
			var right := mini(SPANS[i][j][1],SPANS[i+1][j][1])-12
			if p.x>=left and p.x<=right:
				return Vector2(roundf(p.x),PLATES[i])
	return Vector2.ZERO


static func inner_row(row: int, x: float) -> int:
	if row<5:
		return row
	if row==5:
		return 0 if x>=639 and x<=1044 else (1 if x>=435 and x<=1147 else 2)
	return 4 if x>=547 and x<=1034 else 3
