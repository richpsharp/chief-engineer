extends RefCounted
## Fixed hardware on the casing. X points forward, Y down through the
## deck, Z to starboard. Deck turns change X and Z but keep Y low/high.
const Hull = preload("res://ships/morrow_yard.gd")
const LIP := 2.0 # A short stub reaches the tray past the cabinet wall.
const FORE := Vector3(1,0,0)
const AFT := Vector3(-1,0,0)
const LOW := Vector3(0,1,1)
const HIGH := Vector3(0,-1,-1)
# Default orientation for passive fittings and newly installed controllers.
# The simulator follows each line from the socket that owns its route.
const BRANCHES := {"junction":"power_in","manifold":"hot_out","header":"radiator_out",
	"fuel_tap":"fuel_out","field_tap":"field_out","plasma_tap":"plasma_in",
	"splice":"power_in","return_cross":"hot_out","sink_cross":"radiator_out",
	"fuel_cross":"fuel_out","field_splice":"field_out","plasma_cross":"plasma_in"}
const MOUNTS := {
	"junction":{"power_in":FORE,"a_power_out":HIGH,"b_power_out":AFT,"c_power_out":LOW},
	"manifold":{"hot_out":FORE,"a_hot_in":HIGH,"b_hot_in":AFT,"c_hot_in":LOW},
	"header":{"radiator_out":FORE,"a_radiator_in":HIGH,"b_radiator_in":AFT,"c_radiator_in":LOW},
	"fuel_tap":{"fuel_out":FORE,"a_fuel_in":HIGH,"b_fuel_in":AFT,"c_fuel_in":LOW},
	"field_tap":{"field_out":FORE,"a_field_in":HIGH,"b_field_in":AFT,"c_field_in":LOW},
	"plasma_tap":{"plasma_in":FORE,"a_plasma_out":HIGH,"b_plasma_out":AFT,"c_plasma_out":LOW},
	"chamber":{"fuel_in":LOW,"field_in":FORE,"plasma_out":HIGH,"hot_out":AFT},
	"injector":{"fuel_out":FORE,"hydrogen_in":AFT},
	"tank":{"a_hydrogen_out":LOW,"b_hydrogen_out":HIGH},
	"field":{"field_out":AFT},
	"pickup":{"plasma_in":FORE,"power_out":AFT,"hot_out":HIGH,"power_in":LOW},
	"aux":{"power_out":AFT,"hot_out":FORE,"hydrogen_in":HIGH},
	"drive":{"power_in":FORE,"hot_out":HIGH},
	"jet":{"power_in":FORE,"hot_out":LOW},
	"pump":{"power_in":FORE,"hot_in":LOW,"radiator_out":HIGH},
	"fins":{"radiator_in":AFT},
	"helm":{"power_in":AFT},
	"air":{"power_in":AFT}
}
# Service, connection owner, matching socket. Each physical port takes one line.
const PAIRS := [
	["reactor","fuel_out","fuel_in"],
	["reactor","field_out","field_in"],
	["reactor","plasma_in","plasma_out"],
	["feed","power_in","power_out"],
	["fuel","hydrogen_in","hydrogen_out"],
	["loop","hot_out","hot_in"],
	["loop","radiator_out","radiator_in"]
]


static func keys(kind: String) -> Array:
	return MOUNTS.get(Hull.PASSIVE.get(kind,kind),{}).keys()


# Slot names stay with the physical cable. Releasing A cannot rename a
# cable on B, move its bends or change references in a layout draft.
const SERVICES := ["feed","loop","reactor","fuel"]
const EXTRA := ["supply","bypass","relay","supply2","bypass2","relay2","supply3","bypass3","relay3"]
const PORTS := SERVICES+EXTRA
const SLOTS := {
	"feed":["feed","supply","supply2","supply3"],
	"loop":["loop","bypass","bypass2","bypass3"],
	"reactor":["reactor","relay","relay2","relay3"],
	"fuel":["fuel"]
}


static func family(port: String) -> String:
	if port in EXTRA:
		for main in SLOTS:
			if port in SLOTS[main]:
				return main
	return port


const JACKS := ["a","b","c","d"]


# The old unlettered socket is D. Keep its original route key when it
# faces the default direction so existing bends and slot IDs survive.
static func letter(key: String) -> String:
	return "d" if base(key)==key else key[0]


static func standard(p: Dictionary) -> bool:
	if not p.has("panel"):
		return true
	var main := service(BRANCHES[p.kind])
	return p.panel.trunks.size()==1 and p.panel.trunks.get(main)=="d"


static func trunks(p: Dictionary) -> Array:
	var main := service(BRANCHES[p.kind])
	if p.kind in Hull.PASSIVE:
		return [main]
	var slots: Array = p.panel.trunks.keys()
	if slots.size()>1:
		slots.sort_custom(func(a,b): return p.panel.trunks[a]<p.panel.trunks[b])
	return slots


static func slot_name(p: Dictionary,slot: String) -> String:
	return p.panel.trunks.get(slot,"").to_upper() if p.has("panel") else "Trunk"


static func owns_line(p: Dictionary,jack: String) -> bool:
	return p.panel.trunks.find_key(jack)!=null if p.has("panel") else jack=="d"


static func closed(p: Dictionary,slot: String) -> bool:
	return p.kind in BRANCHES and p.has("panel") and p.panel.trunks.get(slot) in p.panel.closed


static func branch_key(p: Dictionary,jack: String) -> String:
	var trunk: String = BRANCHES[p.kind]
	if owns_line(p,jack):
		return trunk if jack=="d" else jack+"_"+trunk
	return jack+"_"+mate(trunk)


static func ports(p: Dictionary) -> Array:
	if p.kind not in BRANCHES or p.kind in Hull.PASSIVE:
		return keys(p.kind)
	var list := []
	for jack in JACKS:
		list.append(branch_key(p,jack))
	return list


static func route_pair(p: Dictionary,port: String) -> Array:
	if p.kind in BRANCHES and p.kind not in Hull.PASSIVE:
		var jack: String = p.panel.trunks.get(port,"")
		if not jack:
			return []
		return [port,branch_key(p,jack),mate(BRANCHES[p.kind])]
	return pair(p.kind,port)


static func input_port(p: Dictionary,key: String) -> String:
	if base(key)!=key and base(key) in BRANCHES.values():
		var slot = p.get("panel",{}).get("trunks",{}).find_key(key[0])
		return slot if slot else ""
	return service(key)


# A hot return can be opened to several pumps. Keep Via intact so closing
# the split restores the player's previous single outlet.
static func divided(p: Dictionary,jack: String) -> bool:
	return p.kind=="manifold" and jack in p.panel.get("split",[])


# With all sockets facing one way a controller can be wired but cannot pass flow.
static func trunk_for(p: Dictionary,jack: String) -> String:
	var main := service(BRANCHES[p.kind])
	if p.kind in Hull.PASSIVE or p.kind=="junction":
		return main
	if p.kind=="plasma_tap" and p.panel.get("source_priority",false) and p.has("selected_inlet"):
		return p.selected_inlet
	if p.panel.via.has(jack):
		return p.panel.via[jack]
	return p.panel.trunks.keys()[0] if p.panel.trunks else ""


static func pair(kind: String,service: String) -> Array:
	kind = Hull.PASSIVE.get(kind,kind)
	for link in PAIRS:
		if link[0]==service and MOUNTS.has(kind) and MOUNTS[kind].has(link[1]):
			return link
	return []


static func base(key: String) -> String:
	return key.substr(2) if key.length()>2 and key[1]=="_" else key


static func service(key: String) -> String:
	key = base(key)
	for link in PAIRS:
		if key==link[1] or key==link[2]:
			return link[0]
	return ""


static func mate(key: String) -> String:
	key = base(key)
	for link in PAIRS:
		if key==link[1]:
			return link[2]
		if key==link[2]:
			return link[1]
	return ""


static func title(key: String) -> String:
	if key!=base(key):
		return key[0].to_upper()+" · "+title(base(key))
	return {"hydrogen_in":"H₂ supply in","hydrogen_out":"H₂ tank outlet",
		"hot_out":"Hot coolant out","hot_in":"Hot coolant in","radiator_out":"To radiator",
		"radiator_in":"From pump"}.get(key,key.replace("_"," ").capitalize())


static func facing(p: Dictionary,key: String) -> Vector3:
	if key.begins_with("d_") and p.kind in BRANCHES:
		key = BRANCHES[p.kind]
	elif base(key)!=key and base(key)==BRANCHES.get(p.kind,""):
		key = key[0]+"_"+mate(key)
	var v: Vector3 = MOUNTS[Hull.PASSIVE.get(p.kind,p.kind)][key]
	var fore: Vector2 = Hull.FORWARD[p.turns]
	return Vector3(v.x*fore.x-v.z*fore.y,v.y,v.x*fore.y+v.z*fore.x)


static func point(p: Dictionary,key: String) -> Vector3:
	var v := facing(p,key)
	var side := Hull.center(p.row,p.x,p.kind,p.turns)
	var rect := Hull.footprint(p.kind,p.x,p.z,p.turns).grow(LIP)
	# Use the router's exact edge coordinates even on fractional mounts.
	var x: float = p.x if not v.x else (rect.position.x if v.x<0 else rect.end.x)
	var z: float = p.z if not v.z else (rect.position.y if v.z<0 else rect.end.y)
	return Vector3(x,side.y+v.y*Hull.height(p.kind)*0.5,z)


static func elevation(p: Dictionary,key: String) -> Vector2:
	var tip := point(p,key)
	var v := facing(p,key)
	# Separate end-on ports in the elevation without changing their actual
	# height in the 3D path. Leave the centre available to grab the part.
	if v.z and not v.y:
		tip.y += v.z*Hull.height(p.kind)*0.5
	return Vector2(tip.x,tip.y)
