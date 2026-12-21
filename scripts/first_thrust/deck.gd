extends "res://scripts/first_light/deck.gd"
const Drive = preload("res://scripts/first_thrust/drive.gd")
const Hull = preload("res://scripts/first_thrust/ship.gd")
const TIPS := [
	"Click or WASD to walk. Drag fitted parts to move them. M toggles footsteps.",
	"Each neighboring pickup adds 4 kW and 4 heat/s.",
	"Live pickups share reactor power. Each can supply a cable.",
	"Joins cells, rings and radiators into one cooling group.",
	"Sheds 8 heat/s on the upper or lower rim.",
	"Drag through empty sockets to lay cable. Gold dots show power.",
	"Converts cable power for any flux ring touching its sides.",
	"Forms a straight row to the right of a bell. Each adds 4 kN at full power.",
	"Mount at the left edge. Each firing row draws 6 kW plus 6 per ring."
]
var drive := Drive.new()
var hull := Hull.new()
var plan := Drive.new()
var drawing := false
var blocked := false
var tail := Core.NONE
var route := []


func _ready() -> void:
	FOCUS = Rect2(1206,806,104,72)
	RESET = Rect2(1317,806,102,72)
	core = drive
	sandbox = plan
	ship = hull
	super._ready()


func _focus_bay() -> void:
	zoom = 1.72 if zoom < 1.5 else OVERVIEW
	focus = Vector2.ZERO


func _cancel() -> void:
	super._cancel()
	drawing = false
	blocked = false
	route.clear()
	hull.route = []
	last_preview = []


func _test() -> void:
	if not drawing:
		super._test()


func _input(event: InputEvent) -> void:
	if drawing and event is InputEventMouseMotion:
		_extend(Ship.socket(ship.to_local(event.position)))
		return
	if drawing and event is InputEventKey and event.keycode != KEY_ESCAPE:
		return
	super._input(event)


func _pointer(event: InputEventMouseButton) -> void:
	var tile := Ship.socket(ship.to_local(event.position))
	if drawing:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel()
		elif not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_extend(tile)
			var path := route.duplicate()
			var reason := _route_problem()
			_cancel()
			if not on_deck_view(event.position) or not drive.bounds.has_point(tile):
				return
			if reason:
				_message(reason)
				return
			hull.route = path
			pending = {"tile":path[0],"tool":Core.CABLE,"source":Core.NONE,"duration":0.10,"index":0}
			ship.engineer.approach(Ship.center(path[0]))
		return
	if ship.tool == Core.CABLE and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and on_deck_view(event.position) and drive.bounds.has_point(tile):
		if drive.running or not pending.is_empty():
			_message("Finish the current operation before laying cable.")
			return
		_cancel()
		drawing = true
		tail = tile
		if not drive.at(tile):
			route.append(tile)
		hull.route = route
		return
	super._pointer(event)


func _route_problem() -> String:
	return "Route blocked. Draw around installed parts." if blocked else drive.cable_problem(route)


func _extend(tile: Vector2i) -> void:
	blocked = false
	if not drive.bounds.has_point(tile):
		return
	# Fill skipped sockets on fast drags, using only shared edges.
	while tile != tail:
		var delta := tile-tail
		var step := Vector2i(signi(delta.x),0) if abs(delta.x) >= abs(delta.y) else Vector2i(0,signi(delta.y))
		var next := tail + step
		if drive.at(next) not in [Core.HAND,Core.CABLE,Core.COIL,Core.INVERTER]:
			blocked = true
			return
		tail = next
		if route.has(tail):
			route.resize(route.find(tail)+1)
		elif not drive.at(tail):
			route.append(tail)
	last_preview = []


func _finish_job() -> void:
	if not pending.has("index"):
		super._finish_job()
		return
	pending.index += 1
	if pending.index == hull.route.size():
		_message(drive.lay(hull.route))
		hull.route = []
		pending.clear()
	else:
		pending.tile = hull.route[pending.index]
		ship.engineer.approach(Ship.center(pending.tile))


func _preview(tile: Vector2i) -> void:
	if drawing:
		ship.hover = tile
		hover_time = 0
		ship.preview = null
		forecast = _route_problem()
		ship.invalid = not forecast.is_empty()
		if ship.invalid:
			return
		plan.parts = drive.parts.duplicate()
		plan.rebuild()
		plan.lay(route)
		ship.preview = plan
	else:
		super._preview(tile)
	if ship.preview:
		forecast = "Preview     •     %.1f → %.1f kN     /     Draw %d → %d kW     /     Peak heating %.1f → %.1f °C/s" % [
			drive.thrust,plan.thrust,drive.demand,plan.demand,drive.fastest_rise(),plan.fastest_rise()]


func _hint(kind: int, _tile: Vector2i) -> String:
	return TIPS[kind]


func tool_rect(i: int) -> Rect2:
	return Rect2(22+i*131,806,124,72)


func _draw() -> void:
	panel(Rect2(0,0,1440,106))
	label(28,44,"FIRST THRUST",23)
	label(28,72,"FINCH    /    07",15,MUTED)
	var metrics := [
		[266,"REACTOR","%d kW" % drive.output,Ship.MINT],
		[448,"DRIVE DRAW","%d / %d kW" % [mini(drive.output,drive.demand),drive.demand],Ship.GOLD if drive.demand > drive.output else TEXT],
		[662,"THRUST","%.1f / 12 kN" % drive.thrust,Ship.MINT if drive.thrust >= Drive.GOAL else Ship.GOLD],
		[877,"PEAK TEMP","%.1f °C" % drive.hottest(),Ship.RED if drive.hottest() >= 80 else TEXT],
		[1046,"BURN","%.1f s" % drive.elapsed,TEXT]
	]
	for item in metrics:
		draw_line(Vector2(item[0]-20,25),Vector2(item[0]-20,81),LINE)
		label(item[0],40,item[1],14,MUTED)
		label(item[0],73,item[2],22,item[3])
	button_box(TEST,"Stop burn" if drive.running else "Test burn   ▶",Ship.GOLD if drive.running else Ship.MINT,Ship.INK)
	draw_rect(Rect2(0,102,1440*drive.elapsed/Drive.DURATION,4),Ship.MINT if drive.running or drive.passed else Ship.GOLD)
	_bottom()
	if not drawing:
		_part_hint()


func _bottom() -> void:
	panel(Rect2(0,723,1440,177))
	var status := "Deliver 12 kN for 24 s below 100 °C. Build the drive and connect it to the reactor."
	var tint := TEXT
	if drive.running:
		status = "Burn in progress   /   Maintain 12 kN for 24 s below 100 °C."
	elif drive.result:
		status = drive.result
		tint = Ship.MINT if drive.passed else Ship.GOLD
	elif drive.demand:
		status = drive.diagnosis() if drive.demand <= drive.output else "Power limited. Connected rows share the available output."
	if drawing:
		status = "Routing cable   /   %d segments   •   Release to fit, Esc to cancel." % route.size()
	elif not pending.is_empty():
		status = "Working on the fitting   /   Esc cancels"
		if pending.has("index"):
			status = "Installing cable   /   %d of %d   •   Esc cancels the whole route" % [pending.index+1,hull.route.size()]
	elif drag != Core.NONE:
		status = "Drop the %s on an empty socket. Esc cancels." % Core.NAMES[drive.at(drag)].to_lower()
	elif notice_time > 0:
		status = notice
	label(26,754,status,19,tint)
	label(26,784,_inspect(),17,Ship.RED if ship.invalid else MUTED)
	label(1090,754,"Scroll to zoom   /   Middle-drag to pan",15,MUTED)
	label(1090,784,"Drag to move   /   Right-click to recover",15,MUTED)
	for i in drive.stock.size():
		var r := tool_rect(i)
		var over := r.has_point(get_viewport().get_mouse_position())
		panel(r,Color("213c4c") if over or i == ship.tool else Ship.INK,Ship.PALETTE[i] if i == ship.tool else LINE)
		var x := r.position.x
		draw_set_transform(Vector2(x+26,830),0,Vector2.ONE*0.85)
		Ship.icon(self,Vector2.ZERO,i,false,0)
		draw_set_transform(Vector2.ZERO)
		label(x+50,837,str(i+1)+("    ×%d" % drive.stock[i] if i else ""),15,Ship.PALETTE[i])
		label(x+10,869,"Walk" if not i else Core.NAMES[i],16)
	button_box(FOCUS,"Deck   F" if zoom < 1.5 else "Ship   F",PANEL,TEXT)
	button_box(RESET,"Sure?" if reset_time > 0 else "Reset",PANEL,Ship.GOLD if reset_time > 0 else MUTED)


func _inspect() -> String:
	if forecast:
		return forecast
	for i in drive.stock.size():
		if tool_rect(i).has_point(get_viewport().get_mouse_position()):
			return TIPS[i]
	var p := ship.hover
	var kind := drive.at(p)
	var state := "Live" if drive.powered.has(p) else "No power"
	match kind:
		Core.INVERTER,Core.CABLE,Core.COIL:
			return "%s   /   %s   •   %s" % [Core.NAMES[kind],state,TIPS[kind]]
		Core.RING,Core.CELL,Core.PIPE,Core.VENT:
			var group: Dictionary = drive.groups[p]
			var desc: String = Core.NAMES[kind]
			if kind == Core.RING:
				desc += "   /   %.1f kN" % (Drive.RING_THRUST*drive.throttle if drive.firing.has(p) else 0)
			return "%s   /   %.1f °C     •     Group heat %.1f/s, cooling %d/s     •     +%.1f °C/s" % [
				desc,drive.temperature(p),group.heat,group.cooling,group.rise]
		Core.BELL:
			return "Drive bell   /   %d active rings   •   %s" % [drive.bells.get(p,0),TIPS[kind]]
	return TIPS[ship.tool]
