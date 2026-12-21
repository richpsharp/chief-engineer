extends RefCounted
## Fictional induction core. A kW of pickup also produces one unit of heat/s.
## Facing edges connect automatically. A contiguous metal island equalizes
## instantly, with one unit of heat capacity per cell and zero in the pipes.

enum { HAND, CELL, COIL, PIPE, VENT, CABLE, INVERTER, RING, BELL }
const SIZE := Vector2i(8, 5)
const BOUNDS := Rect2i(Vector2i.ZERO, SIZE)
const SIDES := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const NAMES := ["Walk / fix", "Flux cell", "Pickup coil", "Heat pipe", "Radiator", "Cable", "Inverter", "Flux ring", "Drive bell"]
const STOCK := [0, 5, 9, 12, 5]
const TARGET := 24
const DURATION := 24.0
const LIMIT := 100.0
const AMBIENT := 20.0
const LINK_POWER := 4
const REJECTION := 8

var parts := {}
var damage := {}
var stock := []
var groups := {}
var output := 0
var elapsed := 0.0
var running := false
var passed := false
var result := ""
var revision := 0
var bounds := BOUNDS
var inventory := STOCK
const NONE := Vector2i(-1,-1)


func _init() -> void:
	restore()


func restore() -> void:
	parts.clear()
	for x in [2, 4]:
		parts[Vector2i(x, 0)] = VENT
		parts[Vector2i(x, 1)] = PIPE
		parts[Vector2i(x, 2)] = CELL
	for x in [1, 3, 5]:
		parts[Vector2i(x, 2)] = COIL
	parts[Vector2i(2, 3)] = COIL
	damage = {Vector2i(3, 2): true}
	rebuild()


func at(p: Vector2i) -> int:
	return parts.get(p, HAND)


func active(p: Vector2i) -> int:
	return HAND if damage.has(p) else at(p)


func neighbors_of_type(p: Vector2i, kind: int) -> int:
	var count := 0
	for d in SIDES:
		if active(p + d) == kind:
			count += 1
	return count


func problem(p: Vector2i, tool: int, source := NONE) -> String:
	if running:
		return "Stop the test before opening the deck."
	if not bounds.has_point(p):
		return "Select a socket in the reactor bay."
	if tool < -1 or tool >= inventory.size():
		return "Unknown part."
	if damage.has(p):
		if tool != HAND:
			return "Use Walk / fix on the damaged part first."
		return ""
	if tool == HAND:
		return ""
	if source != NONE and (tool <= 0 or active(source) != tool):
		return "Select a working part to move."
	if tool == -1:
		return "" if parts.has(p) else "This socket is empty."
	elif parts.has(p):
		return "Choose an empty socket or right-click to recover the part."
	elif tool == VENT and p.y != 0 and p.y != SIZE.y - 1:
		return "Fit radiators along the upper or lower edge of the bay."
	elif source == NONE and stock[tool] == 0:
		return "No spares. Right-click an installed part to recover it."
	return ""


func edit(p: Vector2i, tool: int, source := NONE) -> String:
	var reason := problem(p,tool,source)
	if reason:
		return reason
	if tool == HAND:
		if not damage.has(p):
			return ""
		damage.erase(p)
		rebuild()
		return "Repaired %s." % NAMES[at(p)].to_lower()
	if tool == -1:
		parts.erase(p)
	else:
		parts.erase(source)
		parts[p] = tool
	rebuild()
	return ""


func rebuild() -> void:
	revision += 1
	running = false
	passed = false
	result = ""
	elapsed = 0.0
	output = 0
	stock = inventory.duplicate()
	_solve()


func _solve() -> void:
	groups.clear()
	for p in parts:
		stock[at(p)] -= 1
		if active(p) not in [CELL, PIPE, VENT, RING] or groups.has(p):
			continue
		var island := {"cells": 0, "power": 0, "cooling": 0, "rise": 0.0, "heat": 0.0}
		var queue := [p]
		groups[p] = island
		while not queue.is_empty():
			var tile: Vector2i = queue.pop_back()
			if active(tile) == CELL:
				island.cells += 1
				island.power += LINK_POWER * neighbors_of_type(tile, COIL)
			if active(tile) == RING:
				island.cells += 1
				island.heat += ring_heat(tile)
			if active(tile) == VENT:
				island.cooling += REJECTION
			for d in SIDES:
				var other: Vector2i = tile + d
				if not groups.has(other) and active(other) in [CELL, PIPE, VENT, RING]:
					groups[other] = island
					queue.append(other)
		output += island.power
		island.heat += island.power
		if island.cells:
			island.rise = maxf(0.0, (island.heat - island.cooling) / island.cells)


func ring_heat(_tile: Vector2i) -> float:
	return 0.0


func temperature(p: Vector2i) -> float:
	return AMBIENT + elapsed * groups[p].rise if groups.has(p) else AMBIENT


func hottest() -> float:
	var peak := AMBIENT
	for p in groups:
		peak = maxf(peak, temperature(p))
	return peak


func fastest_rise() -> float:
	var rise := 0.0
	for g in groups.values():
		rise = maxf(rise,g.rise)
	return rise


func start() -> void:
	rebuild()
	running = true


func advance(seconds: float) -> void:
	if not running:
		return
	var end := DURATION
	for island in groups.values():
		if island.rise > 0.0:
			end = minf(end, (LIMIT - AMBIENT) / island.rise)
	elapsed = minf(end, elapsed + seconds)
	if elapsed < end:
		return
	running = false
	if hottest() >= LIMIT - 0.0001:
		result = "Thermal trip at %.1f s. Connect the hot cells to more radiators." % elapsed
	else:
		_finish_test()


func _finish_test() -> void:
	if output < TARGET:
		result = "Short by %d kW. Each shared cell and coil edge adds %d kW." % [TARGET - output, LINK_POWER]
	else:
		passed = true
		result = "Test passed. Finch is under her own power."
