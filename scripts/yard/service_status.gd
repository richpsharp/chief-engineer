extends RefCounted
## Diagnose a solved run without changing the model. The first broken
## connection can be beyond the end of the leg under the pointer.
const Ship = preload("res://scripts/yard/ship.gd")
const Sockets = Ship.Sockets


static func name_of(run: Dictionary) -> String:
	match Sockets.base(run.from_socket):
		"plasma_in": return "Plasma"
		"field_out": return "Field"
		"fuel_out": return "Injection"
		"hot_out","radiator_out": return "Cooling"
		"hydrogen_in": return "H₂ supply"
	return "Power"


static func blocks_leg(stop: Dictionary,id: int,port: String) -> bool:
	return stop.blocked and stop.id==id and Sockets.service(stop.key)==Sockets.family(port)


static func _obstruction(s: Ship,id: int,port: String,key: String) -> Dictionary:
	for item in s.conflicts:
		if item.owner==id and item.port==port:
			var hit := _stop(s,id,key,item.why,"Open Review conflicts to locate it.")
			hit.row = item.row
			hit.blocked = true
			hit.state = "blocked"
			return hit
	return {}


static func _offline(s: Ship,id: int,key: String) -> Dictionary:
	var p: Dictionary = s.parts[id]
	if p.trip:
		var action := "Reset the thermal cutout." if p.temp<=Ship.COLD else "Cool to %.0f °C, then reset." % Ship.COLD
		return _stop(s,id,key,"Thermal cutout",action)
	if p.service>0:
		return _stop(s,id,key,"Under overhaul","%.1f s of service remaining." % p.service)
	if not p.on:
		return _stop(s,id,key,"Switched off","Enable "+Ship.Layout.label(s,id)+".")
	if not p.dial:
		if p.kind=="tank":
			return _stop(s,id,key,"Empty H₂ tank","Refill the tank in Fuel.")
		return _stop(s,id,key,"Dial at zero","Raise the output setting.")
	if p.kind in Ship.FUEL_USERS and not s.fuel_source(id):
		if p.fuel:
			var hit := _obstruction(s,id,"fuel","hydrogen_in")
			if hit:
				return hit
			if not s.active(p.fuel):
				return _offline(s,p.fuel,p.ends.fuel)
		return _stop(s,id,"hydrogen_in","No H₂ supply","Connect a filled H₂ tank.")
	return {}


# The same mechanical readiness check gates Start core. A cold, ready
# chamber and a countdown are normal operating states, not failed ports.
static func _chamber(s: Ship,id: int,key: String,origin: int) -> Dictionary:
	var p: Dictionary = s.parts[id]
	if p.burn_limit:
		return {}
	var blocker := s.start_blocker(id)
	if not blocker:
		var ready := _stop(s,id,key,"Cold  ·  Ignition ready","Reactor → Start core  ·  %.0f s ignition" % Ship.START_SECONDS)
		ready.state = "cold"
		if p.start_left:
			ready.state = "starting"
			ready.reason = "Ignition  ·  %.1f s remaining" % p.start_left
			ready.action = "Plasma flow begins after ignition."
		return ready
	if p.trip or p.service>0:
		return _offline(s,id,key)
	if p.stages[p.bottleneck]<=p.controls:
		var stage: String = p.bottleneck
		# A dead stage may have an intact link and no fuel, for example
		# when the injector and starter draw from the same empty tank.
		if stage in Ship.MODULES and not p.stages[stage]:
			for other in s.parts:
				if s.parts[other].kind==stage and s.chamber(other)==id and not s.active(other):
					return _offline(s,other,Sockets.pair(stage,"reactor")[1])
		var socket: String = {"field":"field_in","injector":"fuel_in","pickup":"plasma_out"}.get(stage,key)
		var action: String = {"field":"Check coils and field connections.","injector":"Check injectors and their H₂ supply.",
			"pickup":"Check pickups and plasma connections."}.get(stage,"Increase chamber output.")
		return _stop(s,id,socket,Ship.KIT[stage].title+" capacity too low",action)
	if not p.starter:
		# Point at the pickup's vacant power inlet, not the plasma jack.
		var tap := origin
		if s.parts[tap].kind!="pickup":
			for other in s.parts:
				if s.parts[other].kind=="pickup" and s.parts[other].delivered and s.endpoint(other,"reactor")==id:
					tap = other
					break
		return _stop(s,tap,"power_in","No ignition feed","Connect a power panel or generator.")
	var feed: Dictionary = s.parts[p.starter].start_line
	if not feed.get("paths",[]):
		var stop := trace(s,p.starter,"feed")
		if stop:
			return stop
	for path in feed.get("paths",[]):
		if not path.bus and s.parts[path.source].kind=="aux":
			return _offline(s,path.source,"power_out")
	return _stop(s,p.starter,"power_in","Ignition short  ·  %.2f / %.2f kW" % [p.start_kw,p.start_need],blocker)


static func trace(s: Ship,id: int,port: String) -> Dictionary:
	if Sockets.family(port)=="loop":
		return _cooling(s,id,port)
	var origin := id
	var leg: Dictionary = s.routes[id].get(port,{})
	while leg:
		var hit := _obstruction(s,id,port,leg.from_socket)
		if hit:
			return hit
		var p: Dictionary = s.parts[id]
		if (port=="reactor" or p.kind in Ship.BRANCHES or p.kind=="pickup") and not s.active(id):
			return _offline(s,id,leg.from_socket)
		if Sockets.closed(p,port):
			return _stop(s,id,leg.from_socket,"Port "+Sockets.slot_name(p,port)+" isolated","Reopen "+Sockets.slot_name(p,port)+".")
		var key: String = leg.to_socket
		id = leg.to
		p = s.parts[id]
		if p.kind=="chamber":
			return _chamber(s,id,key,origin)
		if not s.active(id):
			return _offline(s,id,key)
		if p.kind=="pickup":
			if s.supplying(id):
				return {}
			if p.reactor:
				return trace(s,id,"reactor")
			return _stop(s,id,"plasma_in","No plasma supply","Connect to a chamber or use a standby panel input.")
		if p.kind not in Ship.BRANCHES:
			return {}
		if Ship.controller(p.kind) and key[0] in p.panel.closed:
			var jack: String = key[0].to_upper()
			if p.panel.closed[key[0]]:
				return _stop(s,id,key,"Guard tripped on "+jack,"Check load cooling, then reset "+jack+".")
			return _stop(s,id,key,"Port "+jack+" isolated","Reopen "+jack+" on the controller.")
		# A regulated bus can have several sources. Don't flag a
		# dead trunk if a live alternate is carrying the load.
		if p.kind=="junction" and p.panel.trunks.size()!=1:
			if s.supplying(id):
				return {}
			return _stop(s,id,key,"No live input","Check the panel’s power inputs.")
		port = p.panel.trunks.keys()[0] if p.kind=="junction" else Sockets.trunk_for(p,key[0])
		if not port:
			return _stop(s,id,key,"No path configured","Change a free port’s direction.")
		leg = s.routes[id].get(port,{})
		if not leg and Ship.controller(p.kind):
			return _stop(s,id,Sockets.route_pair(p,port)[1],"Port "+Sockets.slot_name(p,port)+" unconnected","Connect the port or select another path.")
		if not leg:
			return _stop(s,id,Ship.BRANCHES[p.kind],"Square trunk unconnected","Connect the trunk to "+("a chamber." if port=="reactor" else "a power source."))
	return {}


# Follow the physical returns, including fittings whose missing trunk
# means they never made it into the solver's list of live branches.
# A cold but complete circuit has no fault even when it moves 0 kW.
static func _cooling(s: Ship,id: int,port: String) -> Dictionary:
	var driver := 0
	while id:
		var p: Dictionary = s.parts[id]
		if p.kind=="fins":
			if not s.active(id):
				return _stop(s,id,"radiator_in","Radiator offline","Check the radiator switch and dial.")
			break
		var pair := Sockets.route_pair(p,port)
		if not pair:
			return {}
		var key: String = pair[1]
		if Sockets.closed(p,port):
			return _stop(s,id,key,"Port "+Sockets.slot_name(p,port)+" isolated","Reopen "+Sockets.slot_name(p,port)+".")
		var hit := _obstruction(s,id,port,key)
		if hit:
			return hit
		if p.kind in Ship.BRANCHES or p.kind=="pump":
			if not s.active(id):
				return _stop(s,id,key,"Offline","Check the switch, dial and service time.")
			if p.kind=="pump":
				driver = id
		var leg: Dictionary = s.routes[id].get(port,{})
		if not leg:
			var reason := "Outlet unconnected"
			if p.kind in Ship.BRANCHES:
				reason = "Port "+Sockets.slot_name(p,port)+" unconnected" if Ship.controller(p.kind) else "Square trunk unconnected"
			var action := "Connect to a pump’s hot coolant inlet." if Sockets.base(key)=="hot_out" else "Connect the outlet to a radiator."
			return _stop(s,id,key,reason,action)
		id = leg.to
		var next: Dictionary = s.parts[id]
		var jack: String = leg.to_socket[0]
		if Ship.controller(next.kind) and jack in next.panel.closed:
			return _stop(s,id,leg.to_socket,"Port "+jack.to_upper()+" isolated","Reopen "+jack.to_upper()+" on the controller.")
		if Sockets.divided(next,jack):
			# A healthy outlet keeps the shared inlet live. Individual outlet
			# traces still diagnose each failed pipe or pump independently.
			var failure := {}
			for slot in Sockets.trunks(next):
				if not next[slot] or Sockets.closed(next,slot):
					continue
				failure = _cooling(s,id,slot)
				if not failure:
					return {}
			if failure:
				return failure
			return _stop(s,id,leg.to_socket,"No open outlet","Connect or reopen a pump outlet.")
		port = Sockets.trunk_for(next,jack) if next.kind in Ship.BRANCHES else "loop"
		if not port:
			return _stop(s,id,leg.to_socket,"No outlet configured","Make a free port an output.")
	if driver and not s.parts[driver].kw:
		return _stop(s,driver,"power_in","No pump power","Check the pump’s power feed.")
	return {}


static func _stop(s: Ship,id: int,key: String,reason: String,action: String) -> Dictionary:
	return {"id":id,"row":s.parts[id].row,"key":key,"reason":reason,"action":action,"blocked":false,"state":"offline"}


static func location(s: Ship,stop: Dictionary) -> String:
	var row: int = stop.row
	var deck: String = "D%02d" % (row+1) if row<5 else Ship.Hull.ROW_NAMES[row]
	return deck+"  /  "+Ship.Layout.label(s,stop.id)
