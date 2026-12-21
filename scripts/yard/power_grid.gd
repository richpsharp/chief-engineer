extends RefCounted
## A power input follows a cable upstream. Requests split at regulated
## panels, before source limits are applied. Each leg pays its own losses.
const Distribution = preload("res://scripts/yard/distribution.gd")
const Sockets = preload("res://scripts/yard/sockets.gd")
const MIX_EFF := 0.97
const INPUTS = Sockets.SLOTS.feed

var ship
var cold: int
var cache := {}
var dispatch := {}


func _init(s,stop_core := 0) -> void:
	ship = s
	cold = stop_core


func bus(id: int) -> int:
	var p: Dictionary = ship.parts[id]
	if p.kind=="aux":
		return id if ship.active(id) else 0
	var core: int = ship.endpoint(id,"reactor")
	if p.delivered and core!=cold and ship.parts[core].burn_limit:
		return core
	return 0


# Each step trades ten percentage points with the largest other share.
# Keep manual targets available when switching to automatic dispatch.
static func adjust_mix(p: Dictionary,action: String) -> bool:
	var mix: Dictionary = p.panel.mix
	if mix.size()<2:
		return false
	var slot = p.panel.trunks.find_key(action.right(1))
	# Older shortcuts address the pair in configuration order.
	if action in ["share_up","prefer_main"]:
		slot = mix.keys()[0]
	elif action in ["share_down","prefer_extra","share_half"]:
		slot = mix.keys()[1]
	if slot==null:
		return false
	if action=="share_half" and mix.size()==2:
		for key in mix:
			mix[key] = 50
	elif action.begins_with("prefer_"):
		for key in mix:
			mix[key] = 100 if key==slot else 0
	else:
		var other: String = ""
		for key in mix:
			if key!=slot and (not other or mix[key]>mix[other]):
				other = key
		var more := action in ["share_up","share_down"] or action.begins_with("more_")
		var points := mini(10,mix[other]) if more else -mini(10,mix[slot])
		mix[other] -= points
		mix[slot] += points
	p.panel.erase("source_priority")
	return true


# Renormalise the targets of surviving inputs. When only zero-percent
# standbys remain, pick the first online one in configuration order.
func inputs(id: int) -> Dictionary:
	if cache.has(id):
		return cache[id]
	var p: Dictionary = ship.parts[id]
	var panel: Dictionary = p.get("panel",{})
	var targets: Dictionary = panel.get("mix",{"feed":100})
	var routes := {}
	var live := {}
	for slot in Sockets.trunks(p):
		if Sockets.closed(p,slot):
			continue
		var line := trace(id,slot)
		if line:
			routes[slot] = line
			if line.live:
				live[slot] = line
	# Keep requests visible on an unpowered circuit.
	var pool := live if live else routes
	if panel.get("source_priority",false):
		targets = dispatch.get(id,{})
		if not targets:
			for jack in ship.source_order(id):
				var slot = panel.trunks.find_key(jack)
				if slot in pool:
					targets = {slot:1.0}
					break
	var total := 0.0
	for slot in pool:
		total += targets.get(slot,0.0)
	var chosen := {}
	for slot in pool:
		if not total:
			chosen[slot] = {"line":pool[slot],"weight":1.0}
			break
		if targets.get(slot,0.0):
			chosen[slot] = {"line":pool[slot],"weight":float(targets[slot])/total}
	cache[id] = chosen
	return chosen


func trace(id: int,port: String) -> Dictionary:
	var line: Dictionary = ship.routes[id].get(port,{})
	if not line:
		return {}
	var next: int = line.to
	var p: Dictionary = ship.parts[next]
	if p.kind in ship.SOURCES:
		var source := bus(next)
		return {"live":source!=0,"regulation":1.0,"paths":[{"source":next,"bus":source,
			"transfer":line.eff,"weight":1.0,"legs":[]}]}
	var jack: String = line.to_socket[0]
	var limit := 1.0
	if p.kind=="junction":
		limit = 0.0 if jack in p.panel.closed else p.panel.limits[jack]/100.0
	var result := {"live":false,"regulation":limit,"paths":[]}
	if not limit or not ship.active(next):
		return result
	var feeds := inputs(next)
	if not feeds:
		return result
	var through: float = line.eff*ship.fitting_eff(p.kind,jack)
	if feeds.size()>1 and feeds.values()[0].line.live:
		through *= MIX_EFF
	var total := 0.0
	for slot in feeds:
		var upstream: Dictionary = feeds[slot].line
		var fraction: float = feeds[slot].weight*upstream.regulation
		total += fraction
		result.live = result.live or upstream.live
		for path in upstream.paths:
			var leg := {"box":next,"port":slot,"jack":jack,"eff":through}
			result.paths.append({"source":path.source,"bus":path.bus,"weight":path.weight*fraction,
				"transfer":through*path.transfer,"legs":[leg]+path.legs})
	result.regulation *= total
	for path in result.paths:
		path.weight /= total
	return result


# Work back from the loads. Reserve other consumers' requests on each
# physical bus, then spend its remaining kW in the chosen port order.
# A second cable to the same generator cannot create extra capacity.
func _targets(id: int,throttle: float,start: int) -> Dictionary:
	var free := {}
	var demand := 0.0
	for other in ship.parts:
		var unit: Dictionary = ship.parts[other]
		if unit.kind=="aux":
			free[other] = ship.generator_capacity(other)
		elif unit.kind=="chamber":
			free[other] = maxf(0.0,unit.burn_limit-unit.controls)
	var mixed := inputs(id).size()>1
	for other in ship.parts:
		var unit: Dictionary = ship.parts[other]
		if not unit.feed or not ship.active(other):
			continue
		var need := 0.0
		if other==start:
			need = ship.parts[cold].start_need
		elif unit.kind not in ship.SOURCES and ship.KIT[unit.kind].has("kw"):
			need = ship.KIT[unit.kind].kw*unit.dial
			if unit.kind in ship.ENGINES:
				need *= throttle
		if not need:
			continue
		var line := trace(other,"feed")
		for path in line.get("paths",[]):
			if not path.bus:
				continue
			var watts: float = need*line.regulation*path.weight
			var through_panel := false
			for leg in path.legs:
				watts /= leg.eff
				if leg.box==id:
					demand += watts*(MIX_EFF if mixed else 1.0)
					through_panel = true
					break
			if not through_panel:
				free[path.bus] -= need*line.regulation*path.weight/path.transfer
	if demand<=0:
		return {}
	var panel: Dictionary = ship.parts[id].panel
	var targets := {}
	var supplied := 0.0
	for jack in ship.source_order(id):
		if jack in panel.closed:
			continue
		var slot: String = panel.trunks.find_key(jack)
		var line := trace(id,slot)
		if not line or not line.live:
			continue
		var costs := {}
		for path in line.paths:
			costs[path.bus] = costs.get(path.bus,0.0)+path.weight/path.transfer
		var capacity := INF
		for bus_id in costs:
			capacity = minf(capacity,free[bus_id]/costs[bus_id])
		if capacity<=0.000001:
			continue
		var required := demand if not targets else demand/MIX_EFF
		var take := minf(capacity,required-supplied)
		targets[slot] = take
		for bus_id in costs:
			free[bus_id] -= take*costs[bus_id]
		supplied += take
		if supplied>=required-0.000001:
			break
	return targets


func _dispatch(throttle: float,start := 0) -> void:
	# Revisit upstream panels when a downstream selector changes its draw.
	# Never edit the player’s target mix, including during cold projections.
	for pass_index in ship.ranked_feeds.size()+1:
		var changed := false
		for id in ship.ranked_feeds:
			var targets := _targets(id,throttle,start)
			if dispatch.get(id,{})!=targets:
				dispatch[id] = targets
				cache.clear()
				changed = true
		if not changed:
			break


func connect_grid() -> void:
	var projections := {}
	_dispatch(ship.order)
	var forecast = null
	if ship.ranked_feeds and ship.order!=1.0:
		forecast = get_script().new(ship)
		forecast._dispatch(1.0)
	for id in ship.routes:
		var p: Dictionary = ship.parts[id]
		if p.kind=="pickup":
			p.start_line = {}
			p.start_loads = {}
		if p.kind=="junction":
			var chosen := inputs(id)
			p.active_inputs = chosen.keys()
			p.mixing = chosen.size()>1 and chosen.values()[0].line.live
		for port in INPUTS:
			var run: Dictionary = ship.routes[id].get(port,{})
			if not run:
				continue
			var line := trace(id,port)
			if ship.ranked_feeds and port=="feed" and ship.KIT[p.kind].has("kw") and p.kind not in ship.SOURCES:
				run.forecast = forecast.trace(id,port) if forecast else line
			run.paths = line.paths
			run.regulation = line.regulation
			run.source = 0
			run.transfer = 0.0
			run.boxes = []
			var inverse := 0.0
			for path in line.paths:
				if not run.source:
					run.source = path.source
				inverse += path.weight/path.transfer
				for leg in path.legs:
					if leg.box not in run.boxes:
						run.boxes.append(leg.box)
			if inverse:
				run.transfer = 1.0/inverse
	# Predict the actual switch positions with the chamber offline. Neither
	# the core itself nor a second pickup on it can supply its own ignition.
	for id in ship.parts:
		var p: Dictionary = ship.parts[id]
		if p.kind!="pickup" or not p.feed or not p.delivered:
			continue
		var core: int = ship.endpoint(id,"reactor")
		if ship.ranked_feeds:
			var grid = get_script().new(ship,core)
			grid._dispatch(0.0,id)
			p.start_line = grid.trace(id,"feed")
			p.start_loads = grid.essential_loads()
		else:
			if not projections.has(core):
				var grid = get_script().new(ship,core) if ship.parts[core].burn_limit else self
				projections[core] = {"grid":grid,"loads":grid.essential_loads()}
			p.start_line = projections[core].grid.trace(id,"feed")
			p.start_loads = projections[core].loads


func essential_loads() -> Dictionary:
	var loads := {}
	for id in ship.parts:
		var p: Dictionary = ship.parts[id]
		if p.kind in ship.SOURCES or p.kind in ship.ENGINES or not ship.KIT[p.kind].has("kw") or not ship.active(id):
			continue
		var line := trace(id,"feed")
		if not line:
			continue
		var need: float = ship.KIT[p.kind].kw*p.dial*line.regulation
		for path in line.paths:
			if path.bus:
				var kw: float = need*path.weight/path.transfer
				loads[path.bus] = loads.get(path.bus,0.0)+kw
	return loads


# A panel can receive both feeds from the same physical bus. Sum their
# upstream costs before applying the source's remaining capacity.
static func start_capacity(s,tap: int) -> float:
	var p: Dictionary = s.parts[tap]
	var line: Dictionary = p.start_line
	if not line or not line.live:
		return 0.0
	var costs := {}
	for path in line.paths:
		if not path.bus:
			return 0.0
		costs[path.bus] = costs.get(path.bus,0.0)+path.weight/path.transfer
	var available := INF
	for id in costs:
		var source: Dictionary = s.parts[id]
		var free: float = source.limit-p.start_loads.get(id,0.0)-source.ignition
		if source.kind=="chamber":
			free -= source.controls
		available = minf(available,free/costs[id])
	if line.regulation<1:
		available = minf(available,s.parts[s.chamber(tap)].start_need*line.regulation)
	return maxf(0,available)


# Requests are expressed at the load. Convert each fraction back through
# its complete route before reserving capacity on the real shared bus.
static func request(s,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var engine: bool = p.kind in s.ENGINES
	var run: Dictionary = s.routes[id].get("feed",{})
	var full: float = s.KIT[p.kind].kw*p.dial*run.get("regulation",1.0)
	p.want = full*s.order if engine else full
	if not run or not run.paths:
		s.demand += p.want
		return
	var inverse := 0.0
	for path in run.paths:
		var tap: Dictionary = s.parts[path.source]
		var incoming: float = p.want*path.weight
		for leg in path.legs:
			incoming /= leg.eff
			s.parts[leg.box].requested_kw += incoming
		var ratio: float = path.weight/path.transfer
		if tap.kind=="pickup":
			tap["motors" if engine else "essential"] += p.want*ratio
			if engine and not s.ranked_feeds:
				tap.full_motors += full*ratio
		inverse += ratio
		var watts: float = p.want*ratio
		s.demand += watts
		var target: int = path.bus if path.bus else (path.source if tap.kind=="aux" else 0)
		if target:
			s.parts[target]["motors" if engine else "essential"] += watts
			if engine and not s.ranked_feeds:
				s.parts[target].full_motors += full*ratio
	if s.ranked_feeds:
		var projected: Dictionary = run.forecast
		var key := "full_motors" if engine else "full_essential"
		for path in projected.paths:
			var amount: float = s.KIT[p.kind].kw*p.dial*projected.regulation*path.weight/path.transfer
			s.parts[path.source][key] += amount
			if path.bus and path.bus!=path.source:
				s.parts[path.bus][key] += amount
	p.feed_eff = 1.0/inverse


# Start with the source's normal budget for each path. A regulated panel
# can reassign its own part of that budget, including between propulsion
# and hotel loads. Ignition and the core's own controls are reserved.
static func allocate(s,full := false) -> void:
	var sharing := Distribution.new()
	var pending := []
	var managed: bool = "feed" in s.managed
	for id in s.parts:
		var p: Dictionary = s.parts[id]
		var engine: bool = p.kind in s.ENGINES
		var run: Dictionary = s.routes[id].get("feed",{})
		if not run:
			continue
		var need: float = p.want
		if full and run.has("forecast"):
			run = run.forecast
			if not engine and s.active(id):
				need = s.KIT[p.kind].kw*p.dial*run.regulation
		if full and engine and s.active(id):
			need = s.KIT[p.kind].kw*p.dial*run.regulation
		if need<=0:
			continue
		for path in run.paths:
			if not path.bus:
				continue
			var source: Dictionary = s.parts[path.bus]
			var fraction: float = s.power_fraction(source,engine,full)
			if managed:
				var ask: float = need*path.weight/path.transfer
				var entry := {"part":p,"path":path,"grant":ask*fraction}
				sharing.add(s.parts,path.legs,entry,"grant",ask)
				pending.append(entry)
			else:
				var kw: float = need*path.weight*fraction
				p.kw += kw
				deliver(s,path,kw)
		if not managed:
			p.util = p.kw/s.KIT[p.kind].kw*p.health
	sharing.apply()
	for entry in pending:
		var kw: float = entry.grant*entry.path.transfer
		var p: Dictionary = entry.part
		if full:
			p.full_kw += kw
		else:
			p.kw += kw
			p.util = p.kw/s.KIT[p.kind].kw*p.health
			deliver(s,entry.path,kw)


# Normal loads and ignition pay for the same wires, fittings and mixing.
static func deliver(s,path: Dictionary,kw: float,starting := false) -> void:
	var source: Dictionary = s.parts[path.bus]
	var watts: float = kw/path.transfer
	source.kw += watts
	if starting:
		source.ignition += watts
		source.essential += watts
		if s.ranked_feeds:
			source.full_essential += watts
		s.demand += watts
	var incoming := kw
	for leg in path.legs:
		incoming /= leg.eff
		var panel: Dictionary = s.parts[leg.box]
		panel.kw += incoming
		if panel.kind=="junction":
			panel.intake[leg.port] += incoming
		if starting:
			panel.requested_kw += incoming
	if s.parts[path.source].kind=="pickup":
		s.parts[path.source].kw += watts
	s.draw += watts
	s.loss += watts-kw
