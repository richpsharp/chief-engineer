extends "res://scripts/first_light/reactor.gd"
## A single drive bus. All productive pickups tap the reactor's common bus.
## A cable can branch to multiple inverters, but never duplicates power.
const ENGINE_END := 1
const REACTOR_START := 4
const STERN := -4
const GOAL := 12.0
const RING_KW := 6
const LINE_KW := 6
const RING_THRUST := 4.0
const RING_HEAT := 4.0
var powered := {}
var firing := {}
var bells := {}
var demand := 0
var thrust := 0.0
var throttle := 0.0


func restore() -> void:
	bounds = Rect2i(STERN,0,16,5)
	inventory = [0,5,9,12,6,12,3,8,3]
	parts.clear()
	damage.clear()
	for x in [6,8]:
		parts[Vector2i(x,1)] = PIPE
		parts[Vector2i(x,2)] = CELL
		parts[Vector2i(x,3)] = COIL
	for x in [6,7,8]:
		parts[Vector2i(x,0)] = VENT
	for x in [5,7,9]:
		parts[Vector2i(x,2)] = COIL
	parts[Vector2i(STERN,2)] = BELL
	parts[Vector2i(0,1)] = INVERTER
	rebuild()


func problem(p: Vector2i, tool: int, source := NONE) -> String:
	var reason := super.problem(p,tool,source)
	if reason:
		return reason
	if tool in [CELL,COIL] and p.x < REACTOR_START:
		return "Cells and pickups fit in the teal reactor bay."
	if tool == BELL and p.x != STERN:
		return "Drive bells vent through the far left edge."
	if tool in [RING,INVERTER] and p.x > ENGINE_END:
		return "Fit engine parts in the orange bay on the left."
	return ""


func _solve() -> void:
	powered.clear()
	firing.clear()
	bells.clear()
	demand = 0
	var available := 0
	var frontier := []
	for p in parts:
		if active(p) == COIL:
			var kw := neighbors_of_type(p,CELL)*LINK_POWER
			if kw:
				available += kw
				powered[p] = true
				frontier.append(p)
	while not frontier.is_empty():
		var here: Vector2i = frontier.pop_back()
		for d in SIDES:
			var neighbor: Vector2i = here + d
			if powered.has(neighbor):
				continue
			if active(neighbor) == CABLE:
				powered[neighbor] = true
				frontier.append(neighbor)
			elif active(neighbor) == INVERTER and active(here) == CABLE:
				powered[neighbor] = true

	# A bell accepts one straight, uninterrupted line extending to its right.
	# Any adjacent energized inverter can excite that line.
	for p in parts:
		if active(p) != BELL:
			continue
		var line := []
		var fed := false
		var ring: Vector2i = p + Vector2i.RIGHT
		while active(ring) == RING:
			line.append(ring)
			for d in SIDES:
				if active(ring+d) == INVERTER and powered.has(ring+d):
					fed = true
			ring += Vector2i.RIGHT
		if not fed:
			continue
		bells[p] = line.size()
		demand += LINE_KW + RING_KW * line.size()
		for tile in line:
			firing[tile] = true
	throttle = minf(1.0,float(available)/demand) if demand else 0.0
	thrust = RING_THRUST * firing.size() * throttle
	super._solve()


func ring_heat(tile: Vector2i) -> float:
	return RING_HEAT * throttle if firing.has(tile) else 0.0


func start() -> void:
	super.start()
	if not demand:
		running = false
		result = diagnosis()


func diagnosis() -> String:
	if not output:
		return "No generation. Inspect the reactor pickups."
	if stock[BELL] == inventory[BELL]:
		return "No exhaust outlet. Inspect the drive bell tool."
	if stock[RING] == inventory[RING]:
		return "No thrust stage. Inspect the flux ring tool."
	if stock[INVERTER] == inventory[INVERTER]:
		return "No inverter installed."
	if not demand:
		for p in powered:
			if at(p) == INVERTER:
				return "Inverter live. Check the path from the rings to the bell."
		return "No power at the inverter. Trace the cable from a live pickup."
	return "Burn ready. Supply at least 12 kN for 24 s below 100 °C."


func _finish_test() -> void:
	if thrust < GOAL:
		result = "Short burn at %.1f kN. " % thrust
		result += "Power limited." if demand > output else "Check the active ring count."
	else:
		passed = true
		result = "Burn complete. Finch cleared the dock at %.1f kN." % thrust


func advance(seconds: float) -> void:
	var testing := running
	super.advance(seconds)
	if testing and not running and hottest() >= LIMIT-0.0001:
		result = "Thermal trip at %.1f s. Inspect the red group and its cooling path." % elapsed


func cable_problem(route: Array) -> String:
	if not route:
		return "Draw through empty sockets."
	if route.size() > stock[CABLE]:
		return "Route needs %d cables. You have %d." % [route.size(),stock[CABLE]]
	var seen := {}
	for tile in route:
		var reason := problem(tile,CABLE)
		if reason:
			return reason
		if seen.has(tile):
			return "Cable already planned here."
		seen[tile] = true
	return ""


func lay(route: Array) -> String:
	var reason := cable_problem(route)
	if reason:
		return reason
	for tile in route:
		parts[tile] = CABLE
	rebuild()
	return ""
