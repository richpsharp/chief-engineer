extends RefCounted
## Read one solved cooling circuit. Heat production, temperature-driven
## requests and the heat that actually gets out are different quantities.
const Ship = preload("res://scripts/yard/ship.gd")
const ServiceStatus = preload("res://scripts/yard/service_status.gd")

var pump := 0
var radiator := 0
var pumps: Array[int] = []
var loads: Array[int] = []
var standby: Array[Dictionary] = []
var return_line := {}
var shares := {} # Pump ID → this machine's request and heat removed
var contributions := {} # Machine ID → this pump's part of its load
var selector := 0
var pump_shortfall := 0.0
var radiator_shortfall := 0.0
var pipe_loss := 0.0
var warming := 0
var cooling := 0
var headline := ""
var note := ""
var fault := false


func _init(s: Ship,id: int) -> void:
	var kind: String = s.parts[id].kind
	if kind=="fins":
		radiator = id
	else:
		shares = by_pump(s,id)
		if shares.size()>1:
			for target in shares:
				pumps.append(target)
			for leg in s.routes[id].loop.legs:
				if Ship.Sockets.divided(s.parts[leg.box],leg.jack):
					selector = leg.box
					break
			headline = "Split return · %d pumps" % pumps.size()
			note = "Manifold %02d divides this return." % selector
			return
		pump = id if kind=="pump" else s.endpoint(id,"loop")
		if not pump:
			_missing(s,id,"pump")
			loads.append(id)
			return
		radiator = s.endpoint(pump,"loop")
	if radiator:
		for other in s.parts:
			if s.parts[other].kind=="pump" and s.endpoint(other,"loop")==radiator:
				pumps.append(other)
		if pumps.size()==1:
			pump = pumps[0]
	if pump:
		for other in s.parts:
			if not Ship.KIT[s.parts[other].kind].has("heat"):
				continue
			var portions := by_pump(s,other)
			if pump in portions:
				contributions[other] = portions[pump]
				loads.append(other)
				if s.parts[other].rate>=0.005:
					warming += 1
				elif s.parts[other].rate<=-0.005:
					cooling += 1
		if not loads:
			return_line = s.attached(pump,"hot_in")
			if return_line:
				_standby_paths(s)
		if loads.size()>3 and id in loads:
			loads.erase(id)
			loads.push_front(id)
	if not radiator:
		_missing(s,pump,"radiator")
		return
	var fins: Dictionary = s.parts[radiator]
	if pump:
		var p: Dictionary = s.parts[pump]
		# The radiator sees only what the pump can send. With a shared
		# header, flow is this pump's allocation, not the whole sink.
		var sent := minf(p.need,p.limit)
		pump_shortfall = p.need-sent
		radiator_shortfall = sent-p.flow
		pipe_loss = maxf(0.0,p.flow-p.cool)
		if not s.active(pump) or not p.kw:
			fault = true
			if p.service>0:
				headline = "Pump under overhaul"
				note = "Overhaul finishes in %.1f s." % p.service
			elif not s.active(pump):
				headline = "Pump offline"
				note = "Check the pump switch and dial."
			else:
				headline = "Pump has no power"
				note = "Check the power feed and its controller."
			return
	if not s.active(radiator):
		fault = true
		headline = "Radiator offline"
		note = "Check the radiator switch and dial."
	elif not pump:
		if not pumps:
			_missing(s,id,"pump")
		else:
			headline = "Radiator limited" if fins.need>fins.limit else "Within radiator capacity"
			note = "Shared by %d pumps. Select one below." % pumps.size()
	elif standby:
		headline = "Connected · Standby"
		var path := standby[0]
		note = "Manifold %02d sends %s to Pump %02d." % [path.box,path.jack,path.active]
	elif not loads:
		fault = true
		if return_line:
			headline = "No open return path"
			var stop := ServiceStatus.trace(s,return_line.id,return_line.port)
			note = ServiceStatus.location(s,stop)+" · "+stop.reason if stop else "Check the manifold inputs and shutoffs."
		else:
			headline = "No loads connected"
			note = "Connect a return pipe to the pump inlet."
	elif s.parts[pump].need<=0:
		headline = "No cooling requested"
		note = "Demand rises as machinery heats up."
	else:
		var pump_full := pump_shortfall>0.001
		var fins_full := radiator_shortfall>0.001
		if pump_full and fins_full:
			headline = "Pump and radiator limited"
		elif pump_full:
			headline = "Pump limited"
		elif fins_full:
			headline = "Radiator limited"
		else:
			headline = "Within capacity"
		if pumps.size()>1:
			var allocated: float = s.parts[pump].flow
			note = "Pump %02d gets %.1f of %.1f kW requested." % [pump,allocated,allocated+radiator_shortfall]
		elif fins_full:
			note = "More pump capacity alone won't help."
		elif pump_full:
			note = "The radiator only sees what gets through."
		else:
			note = "Demand rises as machinery heats up."


# A split can reach the same pump by more than one route.
static func by_pump(s: Ship,id: int) -> Dictionary:
	var totals := {}
	for path in s.return_paths(id):
		var share: Dictionary = totals.get_or_add(path.pump,{"need":0.0,"cool":0.0,"weight":0.0})
		share.need += path.ask
		share.cool += path.removed
		share.weight += path.weight
	return totals


# A pipe on an unused outlet is still connected. Group the live returns
# by the selector that would switch them, including nested manifolds.
func _standby_paths(s: Ship) -> void:
	var selectors := {}
	for id in s.parts:
		if not Ship.KIT[s.parts[id].kind].has("heat"):
			continue
		var active := s.endpoint(id,"loop")
		if not active:
			continue
		for leg in s.routes[id].loop.legs:
			var valve: Dictionary = s.parts[leg.box]
			if valve.kind!="manifold" or Ship.Sockets.divided(valve,leg.jack):
				continue
			for slot in Ship.Sockets.trunks(valve):
				if slot==leg.port or s.endpoint(leg.box,slot)!=pump:
					continue
				var key := "%d/%s" % [leg.box,leg.jack]
				if not selectors.has(key):
					var choice := {"box":leg.box,"jack":leg.jack.to_upper(),"active":active,
						"via":Ship.Sockets.slot_name(valve,leg.port),"outlet":Ship.Sockets.slot_name(valve,slot),"count":0}
					selectors[key] = choice
					standby.append(choice)
				selectors[key].count += 1
				break


static func trace(s: Ship,id: int) -> Dictionary:
	return ServiceStatus.trace(s,id,"loop")


func _missing(s: Ship,id: int,stage: String) -> void:
	fault = true
	headline = "No path to "+stage
	var stop := trace(s,id) if s.parts[id].loop else {}
	if stop:
		note = ServiceStatus.location(s,stop)+" · "+stop.reason
	else:
		note = "Connect a cooling line to a "+stage+"."
