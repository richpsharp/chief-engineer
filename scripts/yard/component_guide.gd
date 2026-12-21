extends RefCounted
## Read the solved machine, including the path to its source. Keep the
## demand at the same end of the cable as the capacity it is compared with.
const Ship = preload("res://scripts/yard/ship.gd")
const Cooling = preload("res://scripts/yard/cooling.gd")
const ServiceStatus = preload("res://scripts/yard/service_status.gd")
const KIT = Ship.KIT
const Sockets = Ship.Sockets

var rated := 0.0
var demand := 0.0
var available := 0.0
var actual := 0.0
var unit := "kW"
var labels := ["Rated","Demand","Available"]
var summary := ""
var status := ""
var detail := ""
var warning := false
var path_request := 0.0


func _init(s: Ship,id: int,job := {}) -> void:
	var p: Dictionary = s.parts[id]
	match p.kind:
		"aux": _generator(s,id)
		"chamber","injector","field","pickup": _reactor(s,id)
		"drive","jet","helm","air": _consumer(s,id)
		"pump","fins": _cooling(s,id)
		"tank": _tank(s,id)
		"cargo","bunk": _payload(s,id,job)
		_: _fitting(s,id)
	var cause := offline(s,id)
	if cause:
		status = cause
	warning = warning or cause!="" or demand>available+0.001
	if not summary:
		summary = "%.1f %s now" % [actual,unit]


static func offline(s: Ship,id: int) -> String:
	var p: Dictionary = s.parts[id]
	if p.trip:
		return "Thermal cutout · Reset below %.0f °C" % Ship.COLD
	if p.service>0:
		return "Overhaul · %.1f s remaining" % p.service
	if not p.on and p.kind!="chamber":
		return "Isolated · Enable to restore service"
	if p.kind in ["bunk","cargo"]:
		return ""
	if not p.dial:
		return "Tank empty · Refill at the yard" if p.kind=="tank" else "Output dial at zero"
	if p.kind in Ship.FUEL_USERS and not s.fuel_source(id):
		if not p.fuel:
			return "Connect an H₂ tank"
		var tank: Dictionary = s.parts[p.fuel]
		if not tank.dial:
			return "Tank %02d empty · Refill at the yard" % p.fuel
		return "Tank %02d isolated" % p.fuel if not tank.on else "Check H₂ line from tank %02d" % p.fuel
	return ""


# Report the cold route even if the panel would use another feed in flight.
static func starter(s: Ship,id: int) -> Dictionary:
	var tap := id if s.parts[id].kind=="pickup" else 0
	if not tap:
		for other in s.parts:
			var part: Dictionary = s.parts[other]
			if part.kind!="pickup":
				continue
			for path in part.start_line.get("paths",[]):
				if path.source==id and (not tap or part.ignition or part.start_available>s.parts[tap].start_available):
					tap = other
	var core := s.chamber(tap)
	var result := {"tap":tap,"source":0,"core":core,"issue":"","need":0.0,
		"available":0.0,"priority":0.0,"loss":0.0,"engaged":false,"alternate":0,"mixed":false}
	if core:
		result.need = s.parts[core].start_need
	if not tap or not s.parts[tap].feed:
		result.issue = "Connect power to a pickup input"
	elif not core:
		result.issue = "Link pickup %02d to a chamber" % tap
	elif not s.parts[tap].delivered:
		result.issue = "Check pickup %02d and its plasma line" % tap
	else:
		var chamber: Dictionary = s.parts[core]
		var pickup: Dictionary = s.parts[tap]
		var paths: Array = pickup.start_line.get("paths",[])
		result.available = pickup.start_available
		result.engaged = pickup.ignition>0
		result.mixed = paths.size()>1
		if chamber.starter!=tap:
			result.alternate = chamber.starter
		if paths:
			result.source = paths[0].source if id==tap else id
			var bus: int = paths[0].bus if paths[0].bus else result.source
			result.priority = pickup.start_loads.get(bus,0.0)
			result.loss = maxf(0,s.parts[bus].limit-result.priority-result.available)
		if result.source and s.parts[result.source].kind=="aux":
			result.issue = offline(s,result.source)
		if not result.issue:
			result.issue = s.start_power_problem(tap)
		if not result.issue:
			if chamber.trip:
				result.issue = "Chamber tripped · Cool and reset"
			elif chamber.service>0:
				result.issue = "Chamber under overhaul"
			elif chamber.stages[chamber.bottleneck]<=chamber.controls:
				result.issue = "Check "+KIT[chamber.bottleneck].title.to_lower()+" capacity"
	return result


func _generator(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	rated = KIT.aux.kw
	demand = p.essential+p.motors
	available = p.limit
	actual = p.kw
	var pressure := s.fuel_limit(id)*rated
	if pressure<rated*p.dial*p.health:
		status = "H₂ pressure caps output at %.1f kW" % pressure
	elif p.dial*p.health<1:
		status = "Dial limits output to %.1f kW" % available
		if p.health<1:
			status = "Dial %.0f%%  ·  Condition %.0f%%" % [100*p.dial,100*p.health]
	elif demand>available+0.001:
		status = "Generator short by %.2f kW" % (demand-available)
	else:
		status = "%.2f kW spare under live load" % maxf(0,available-demand)
	detail = "H₂ feed supports %.1f kW" % pressure
	if pressure<rated*p.dial*p.health:
		detail = "Check the fuel hose to tank %02d." % p.fuel if p.fuel else "Connect the pink supply port."
	if p.full_motors:
		detail = "Essentials %.1f  ·  Full drive total %.1f kW" % [p.essential-p.ignition,p.essential+p.full_motors]
	if p.ignition:
		detail = "Starting · %.2f kW drawn at generator" % p.ignition


# Normal connected load at the chamber, before any brownout or backup
# transfer. Include the controls once, even with several parallel pickups.
static func core_load(s: Ship,core: int,full := false) -> float:
	var load: float = s.parts[core].controls
	for id in s.parts:
		var tap: Dictionary = s.parts[id]
		if tap.kind=="pickup" and s.endpoint(id,"reactor")==core and tap.delivered:
			load += tap.essential+(tap.full_motors if full else tap.motors)
	return load


# Project the same dispatch as the live burn without changing the ship.
# Above the stage rating every module is saturated. Keep its part of
# the unmet request visible in the inspector.
static func module_load(s: Ship,id: int,core: int,request: float) -> float:
	var p: Dictionary = s.parts[id]
	var total: float = s.parts[core].stages[p.kind]
	if not total:
		return request
	var normal: float = request*p.delivered/total
	if "reactor" not in s.managed or request>=total or not p.delivered:
		return normal
	var projection := {}
	var dispatch := Ship.Distribution.new()
	for other in s.parts:
		var unit: Dictionary = s.parts[other]
		if unit.kind!=p.kind or not unit.delivered or s.endpoint(other,"reactor")!=core:
			continue
		projection[other] = {"kw":request*unit.delivered/total}
		dispatch.add(s.parts,s.routes[other].reactor.legs,projection[other],"kw",unit.delivered)
	dispatch.apply()
	return projection[id].kw


func _reactor(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var k: String = p.kind
	var core := s.chamber(id)
	rated = KIT[k].rating
	if not core:
		status = "No path to a chamber"
		detail = "Link the matching ports and check trunks."
		warning = true
		return
	var chamber: Dictionary = s.parts[core]
	var stage: String = chamber.bottleneck
	var cap: float = chamber.stages[stage]
	demand = core_load(s,core)
	if k=="chamber":
		actual = p.kw
		available = cap
		labels[2] = "Burn limit"
		var full := core_load(s,core,true)
		status = "%s stage limits burn" % KIT[stage].title
		detail = "Full drive %.1f kW  ·  Controls %.2f kW" % [full,p.controls]
		if full>cap:
			warning = true
			detail = "Full drive %.1f kW  ·  %.1f kW short" % [full,full-cap]
		if not p.on:
			status = "Cold · "+status.to_lower()
			if p.start_left:
				status = "Starting · %.1f s left" % p.start_left
		return
	actual = p.output
	available = p.delivered
	labels[2] = "At chamber"
	demand = module_load(s,id,core,demand)
	var full := module_load(s,id,core,core_load(s,core,true))
	var run: Dictionary = s.routes[id].get("reactor",{})
	var regulation: float = run.get("regulation",1.0)
	var transfer := s.reach(id,"reactor")
	detail = "Full drive %.1f kW  ·  %s limits core" % [full,KIT[stage].title]
	warning = full>available+0.001
	if not regulation:
		status = "Controller has isolated this branch"
	elif not available:
		status = "No live path · Check the trunk"
	elif k=="injector" and s.fuel_limit(id)<p.health*p.dial:
		status = "Fuel pressure %.0f%%  ·  Line %.0f%%" % [100*s.fuel_limit(id),100*transfer]
	else:
		status = "Dial %.0f%%  ·  Line %.0f%%  ·  Control %.0f%%" % [100*p.dial,100*transfer,100*regulation]
	if not chamber.on:
		detail = "Chamber %02d cold · Demand on restart" % core
	elif k=="pickup":
		detail = "Full drive share %.1f  ·  Loads %.1f kW" % [full,p.essential+p.motors]


func _consumer(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var k: String = p.kind
	var run: Dictionary = s.routes[id].get("feed",{})
	var source := s.endpoint(id,"feed")
	var bus: int = s.parts[source].bus if source else 0
	var regulation: float = run.get("regulation",1.0)
	var engine: bool = k in Ship.ENGINES
	var share := 0.0
	var split: bool = run.get("paths",[]).size()>1
	for path in run.get("paths",[]):
		if path.bus:
			share += path.weight*Ship.power_fraction(s.parts[path.bus],engine,true)
	if "feed" in s.managed and p.dial*regulation>0:
		share = (p.full_kw if engine else p.kw)/(KIT[k].kw*p.dial*regulation)
	detail = "Feed %.2f / %.2f kW  ·  Dial %.0f%%" % [p.kw,p.want,p.dial*100]
	if engine:
		unit = "kN"
		rated = KIT[k].kn
		demand = rated*p.dial*s.order
		actual = Vector2(p.output,p.lateral).length()
		if s.active(id):
			available = rated*p.dial*p.health*regulation*share*s.exhaust(id)
		labels[2] = "Full drive"
		status = "Order %.0f%%  ·  Exhaust %.0f%%" % [s.order*100,s.exhaust(id)*100]
		if p.clearance<80:
			status = "Exhaust blocked · %.0f%% efficient" % (s.exhaust(id)*100)
		if p.turns:
			summary = "%.1f kN %s" % [actual,["","stbd","aft","port"][p.turns]]
	elif k=="air":
		unit = "people"
		rated = 6.0
		actual = p.output
		available = actual
		demand = maxf(0,s.crew-(s.breathing-actual))
		labels[1] = "Needed here"
		status = "Ship air %.1f for %d people" % [s.breathing,s.crew]
		if demand>available:
			status = "Ship needs air for %.1f more people" % (demand-available)
	else:
		unit = "kN·m"
		rated = Ship.GYRO_AUTHORITY
		actual = p.output
		available = actual
		demand = maxf(0,s.steering_demand()-(s.control-actual))
		labels[1] = "Needed here"
		status = "Ship %.2f kN·m %s" % [absf(s.steering_margin()),"short" if demand>available else "spare"]
		if s.gyro_units>1:
			detail = "Shared limit · Next gyro adds %.2f kN·m" % s.next_gyro_gain()
	if not regulation:
		status = "Controller has isolated this branch"
	elif not bus:
		status = "No live power source"
		detail = "Check %s %02d and its feed" % [KIT[s.parts[p.feed].kind].title,p.feed] if p.feed else "Connect the power inlet."
	elif share<0.9999:
		var who := "Panel" if split else "%s %02d" % [KIT[s.parts[bus].kind].title,bus]
		status = "%s supplies %.0f%% %s" % [who,100*share,"at full drive" if engine else "of demand"]
	elif regulation<1:
		status = "Controller allows %.0f%% of demand" % (100*regulation)
	warning = not bus or share<0.9999 or regulation<1


func _cooling(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var pump: bool = p.kind=="pump"
	rated = Ship.PUMP_KW if pump else Ship.FIN_KW
	demand = p.need
	available = p.limit
	actual = p.flow if pump else minf(p.need,p.limit)
	if pump:
		var sink := s.endpoint(id,"loop")
		var valve: float = s.routes[id].loop.regulation if sink else 0.0
		status = "Condition %.0f%%  ·  Pipe %.0f%%" % [100*p.health,100*s.reach(id,"loop")]
		if not sink:
			status = "No live path to a radiator"
		elif p.kw+0.001<p.want or not p.kw:
			status = "Power %.1f of %.1f kW requested" % [p.kw,p.want]
		elif actual+0.001<minf(demand,available):
			status = "Radiator %02d limits flow" % sink
		elif valve<1:
			status = "Outlet valve restricts flow to %.0f%%" % (valve*100)
		elif s.routes[id].feed.regulation<1:
			status = "Panel limits power to %.0f%%" % (100*s.routes[id].feed.regulation)
		warning = not sink or not p.kw or actual+0.001<demand
	else:
		status = "Inside hull · %.0f kW maximum" % Ship.INTERNAL_FIN_KW if p.row<5 else "Exposed to space"
	# The thermostat requests zero coolant at ambient temperature, even
	# with hot-running equipment. Show the heat being produced separately.
	var heat := 0.0
	var shared := false
	for load in s.parts:
		if not s.parts[load].heat:
			continue
		for path in s.return_paths(load):
			if (path.pump==id if pump else s.endpoint(path.pump,"loop")==id):
				heat += s.parts[load].heat*path.weight
				shared = shared or path.weight<0.99999
	detail = ("Share of load heat %.1f kW" if shared else "Loads generate %.1f kW") % heat
	if pump and not demand and not warning:
		var circuit := Cooling.new(s,id)
		if not circuit.loads:
			status = circuit.headline
			detail = circuit.note
			warning = circuit.fault


func _tank(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	unit = "kg"
	rated = KIT.tank.kg
	available = rated*p.dial if s.active(id) else 0.0
	labels = ["Capacity","24 h need","Usable"]
	summary = "%.2f kg/h now" % p.kg_h
	var outlets := 0
	for jack in ["a","b"]:
		var line := s.attached(id,jack+"_hydrogen_out")
		if not line:
			continue
		outlets += 1
		var user: Dictionary = s.parts[line.id]
		if user.kind=="aux":
			demand += (user.essential+user.motors)*KIT.aux.kg_per_kwh
		elif user.delivered:
			var core := s.endpoint(line.id,"reactor")
			if s.parts[core].on:
				demand += module_load(s,line.id,core,core_load(s,core))*KIT.chamber.kg_per_kwh
	demand *= 24
	status = "No draw · %d / 2 outlets connected" % outlets
	if p.kg_h:
		status = "Empty in %.1f h at current draw" % (available/p.kg_h)
	detail = "24 h at requested load, including losses."


func _payload(s: Ship,id: int,job: Dictionary) -> void:
	var p: Dictionary = s.parts[id]
	var bunks: bool = p.kind=="bunk"
	var load := float(s.crew) if bunks else s.freight*Ship.PAYLOAD_T
	unit = "people" if bunks else "t"
	var target: float = job.get("people" if bunks else "tonnes",0)
	rated = 2.0 if bunks else Ship.PAYLOAD_T
	actual = roundi(p.dial*2) if bunks else p.dial*Ship.PAYLOAD_T
	available = actual
	demand = maxf(0,target-(load-actual))
	labels = ["Capacity","Job share","Occupied" if bunks else "Loaded"]
	summary = "%.2f t gross" % s.part_mass(id)
	status = "No mission requirement" if not target else "Mission load met"
	if not target:
		labels[1] = "No job"
	if demand>rated+0.001:
		status = "Even full, %.1f %s short" % [demand-rated,unit]
	elif demand>available+0.001:
		status = "Load %.1f more %s here" % [demand-available,unit]
	if bunks:
		detail = "Scrubbers support %.1f of %d people" % [s.breathing,s.crew]
		if s.breathing<s.crew:
			warning = true
			status = "Cabin air reserve falling" if s.air else "Cabin air depleted"
	else:
		detail = "Ship %.1f t  ·  Trim loss %.2f%%" % [s.mass,(1-s.balance)*100]


# Fittings don't have an independent kW rating. Compare design demand
# with the device shared by all the branches. Only controllers meter flow.
func _fitting(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var port := Sockets.service(Ship.BRANCHES[p.kind])
	var end := 0
	var slots := Sockets.trunks(p)
	var passive: bool = p.kind in Ship.Hull.PASSIVE
	for slot in slots:
		if not Sockets.closed(p,slot):
			end = s.endpoint(id,slot)
			if end:
				break
	var branch_ports := 4-slots.size()
	summary = "%d / %d ports" % [s.branch_count(id),branch_ports]
	var branch := 0.0
	for child in s.parts:
		var run: Dictionary = s.routes[child].get(port,{})
		if not run or not run.source or id not in run.boxes or s.parts[child].kind in Ship.BRANCHES:
			continue
		var load: Dictionary = s.parts[child]
		if port=="feed":
			for path in run.paths:
				for leg in path.legs:
					if leg.box==id:
						branch += (load.ignition if load.kind=="pickup" else load.want)*path.weight/path.transfer
		elif port=="loop":
			if load.kind=="pump":
				branch += minf(load.need,load.limit)
			else:
				for path in run.returns:
					for leg in path.legs:
						if leg.box==id:
							branch += path.ask
							break
			path_request = branch
		else:
			branch += load.delivered
			if load.delivered:
				path_request += module_load(s,child,run.source,core_load(s,run.source))
	if port=="feed":
		path_request = p.requested_kw
	if end and port=="feed" and s.parts[end].kind=="pickup":
		end = s.parts[end].bus
	if not end:
		unit = "ports"
		labels = ["Capacity","Connected","Live"]
		rated = branch_ports
		demand = s.branch_count(id)
		warning = true
		status = "No live trunk" if passive else "No live path"
		detail = "Check the square port and its source." if passive else "Check port directions and connections."
		if port=="loop" and slots:
			var stop := ServiceStatus.trace(s,id,slots[0])
			if stop:
				status = stop.reason if stop.id==id else ServiceStatus.location(s,stop)
				detail = stop.action if stop.id==id else stop.reason
		return
	var source: Dictionary = s.parts[end]
	labels = ["This path","All demand","Shared cap"]
	rated = branch
	available = source.limit
	if port=="feed":
		demand = source.essential+source.motors+source.get("controls",0.0)
	elif port=="loop":
		demand = source.need
	else:
		var stage: String = {"fuel_out":"injector","field_out":"field","plasma_in":"pickup"}[Ship.BRANCHES[p.kind]]
		demand = core_load(s,end)
		available = source.stages[stage]
		labels[0] = "Path limit"
	status = "Shared %s %02d" % [KIT[source.kind].title.to_lower(),end]
	detail = "Calculated at the far end of the line."
	if demand>available:
		detail = "Demand exceeds capacity by %.1f kW" % (demand-available)
	elif port=="feed":
		detail = "Full drive total %.1f kW" % (source.essential+source.full_motors+source.get("controls",0.0))
	elif port=="reactor":
		detail = "Full drive burn %.1f kW" % core_load(s,end,true)
	if not passive and p.panel.closed:
		detail = "%d isolated · Check branch controls" % p.panel.closed.size()
		warning = true
	elif not s.active(end):
		detail = "Check the upstream switch and supply."
		warning = true


# Current input, useful output and the request in the units of the job.
# A cold stage can have a design request even when no fuel is moving.
func readings(s: Ship,id: int) -> Array:
	var p: Dictionary = s.parts[id]
	var k: String = p.kind
	var power := "%.2f kW" % p.kw
	var asked := "%.2f kW" % demand
	var controls := 0.0
	if k in Ship.REACTOR:
		var core := s.chamber(id)
		if core and (k=="chamber" or p.delivered):
			var vessel: Dictionary = s.parts[core]
			if vessel.burn_limit or (vessel.starter and s.parts[vessel.starter].ignition):
				controls = Ship.CONTROL_KW[k]
	match k:
		"injector":
			return ["%.3f kg/h H₂ + %.0f W" % [p.kg_h,controls*1000],"%.3f kg/h · %.2f kW burn" % [p.kg_h,p.output],
				"%.3f kg/h · %s" % [demand*KIT.chamber.kg_per_kwh,asked]]
		"field":
			return ["%.0f W controls" % (controls*1000),"%.2f kW confined" % p.output,asked+" burn"]
		"pickup":
			var draw := "%.2f kW plasma + %.0f W" % [p.output,controls*1000]
			if p.ignition:
				draw = "%.2f kW ignition" % p.ignition
			return [draw,power+" to loads","%.2f kW loads" % (p.essential+p.motors)]
		"chamber":
			return ["%.3f kg/h H₂" % (p.kw*KIT.chamber.kg_per_kwh),power+" burn",asked+" incl. controls"]
		"aux":
			return ["%.3f kg/h H₂" % p.kg_h,power+" generated",asked+" electrical"]
		"tank":
			return ["%.1f kg H₂ stored" % (p.dial*KIT.tank.kg),"%.3f kg/h H₂" % p.kg_h,"%.3f kg/h H₂" % (demand/24)]
		"drive","jet":
			var direction: String = ["ahead","stbd","aft","port"][p.turns]
			return [power,"%.2f kN %s" % [actual,direction],"%.2f kW · %.1f kN" % [p.want,demand]]
		"air":
			return [power,"Air for %.1f people" % p.output,"%.2f kW · %.1f people" % [p.want,demand]]
		"helm":
			return [power,"%.2f kN·m steering" % p.output,"%.2f kW · %.2f kN·m" % [p.want,demand]]
		"pump":
			return [power,"%.2f kW removed" % p.cool,"%.2f kW power · %.2f kW cooling" % [p.want,p.need]]
		"fins":
			return ["%.2f kW allocated" % actual,"%.2f kW rejected" % p.cool,"%.2f kW cooling" % p.need]
		"bunk":
			return ["Air for %d" % roundi(actual),"%d / 2 berths used" % roundi(actual),"%.0f people" % demand if demand else "No open berth request"]
		"cargo":
			return ["%.2f t gross" % s.part_mass(id),"%.2f t freight" % actual,"%.2f t freight" % demand if demand else "No open freight request"]
	var port := Sockets.service(Ship.BRANCHES[k])
	if port=="feed":
		var factor := Ship.fitting_eff(k,"b")*(Ship.PowerGrid.MIX_EFF if p.get("mixing",false) else 1.0)
		return [power,"%.2f kW to lines" % (p.kw*factor),"%.2f kW in" % path_request]
	if port=="loop":
		return ["%.2f kW collected" % p.cool,"%.2f kW removed" % p.cool,"%.2f kW cooling" % path_request]
	var stage: String = {"field_out":"field","fuel_out":"injection","plasma_in":"plasma"}[Ship.BRANCHES[k]]
	var draw := "%.2f kW %s" % [p.output,stage]
	if stage=="injection":
		draw = "%.3f kg/h H₂" % (p.output*KIT.chamber.kg_per_kwh)
	return [draw,"%.2f kW burn share" % p.output,"%.2f kW burn" % path_request]
