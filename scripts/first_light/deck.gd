extends Node2D
## First Light runs independently of the legacy ship console.
const Core = preload("res://scripts/first_light/reactor.gd")
const Ship = preload("res://scripts/first_light/ship_art.gd")
const MID := Vector2(720, 411)
const OVERVIEW := 0.87
const TEST := Rect2(1173, 25, 230, 58)
var FOCUS := Rect2(1090, 812, 164, 62)
var RESET := Rect2(1264, 812, 140, 62)
const TEXT := Color("e5f2f4")
const MUTED := Color("9eb7c7")
const PANEL := Color("0e1e2b")
const LINE := Color("294255")
const HELP := [
	"Click or use WASD to walk. Hover to inspect a part, or click a fracture to repair it.",
	"Produces 4 kW and 4 heat/s per neighboring coil. Touching cells share heat.",
	"Collects power from each cell it touches. One coil can serve several cells.",
	"Joins cells and radiators into a shared cooling path. Only edges connect.",
	"Removes 8 heat/s. Mount along the top or bottom edge, touching a cell or pipe."
]
var core := Core.new()
var ship: Ship
var zoom := OVERVIEW
var focus := Vector2.ZERO
var pending := {}
var pressed_part := Core.NONE
var press_at := Vector2.ZERO
var drag := Core.NONE
var sandbox := Core.new()
var forecast := ""
var last_preview := []
var hover_time := 0.0
var notice := ""
var notice_time := 0.0
var reset_time := 0.0


func _ready() -> void:
	if ship == null:
		ship = Ship.new()
	ship.core = core
	ship.position = MID
	ship.scale = Vector2.ONE * zoom
	ship.z_index = -1
	add_child(ship)


func _process(delta: float) -> void:
	notice_time -= delta
	reset_time -= delta
	ship.clock += delta
	var was_testing := core.running
	core.advance(delta * 3.0)
	if was_testing and core.passed:
		zoom = OVERVIEW
		focus = Vector2.ZERO
	if core.passed:
		ship.travel += delta * 50
	_walk(delta)
	var t := 1.0 - exp((-3.5 if core.passed else -14.0) * delta)
	ship.scale = ship.scale.lerp(Vector2.ONE * zoom, t)
	ship.position = ship.position.lerp(MID - focus * zoom, t)
	var mouse := get_viewport().get_mouse_position()
	_preview(Ship.socket(ship.to_local(mouse)) if on_deck_view(mouse) else Core.NONE)
	hover_time += delta
	var obscured := (ship.engineer.position - Vector2(0,16)).distance_to(Ship.center(ship.hover)) < 35
	ship.engineer.modulate.a = 0.32 if obscured and pending.is_empty() and ship.engineer.speed == 0 else 1.0
	ship.queue_redraw()
	queue_redraw()


func _walk(delta: float) -> void:
	var steer := Vector2(
		int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).normalized()
	if steer != Vector2.ZERO:
		if not pending.is_empty():
			_cancel()
		ship.engineer.destination = ship.engineer.position
	var remaining := ship.engineer.advance(delta,steer)
	if steer != Vector2.ZERO:
		var padding := Vector2(535,190) / zoom
		var pos := ship.engineer.position
		focus = focus.clamp(pos-padding,pos+padding)
		_clamp_focus()
	if pending.is_empty() or remaining <= 0:
		return
	var person := ship.engineer
	person.facing = person.position.direction_to(person.contact)
	person.work = minf(1,person.work + remaining / pending.duration)
	if person.work < 1:
		return
	person.work = 0
	if pending.source != Core.NONE and not ship.carried:
		ship.carried = pending.tool
		person.approach(Ship.center(pending.tile))
		return
	_finish_job()


func _finish_job() -> void:
	_message(core.edit(pending.tile,pending.tool,pending.source))
	pending.clear()
	ship.carried = Core.HAND


func _cancel() -> void:
	ship.engineer.stop()
	ship.carried = Core.HAND
	pending.clear()
	pressed_part = Core.NONE
	drag = Core.NONE


func _order(tile: Vector2i, action: int, source := Core.NONE) -> void:
	var reason := core.problem(tile,action,source)
	if reason:
		_message(reason)
		return
	if zoom < 1.5:
		_focus_bay()
	_cancel()
	pending = {"tile":tile,"tool":action,"source":source,"duration":0.65 if action == Core.HAND else 0.32}
	ship.engineer.approach(Ship.center(tile if source == Core.NONE else source))
	notice_time = 0


func _preview(tile: Vector2i) -> void:
	ship.hover = tile
	ship.moving_from = pending.source if ship.carried else drag
	var tool := core.at(drag) if drag != Core.NONE else ship.tool
	var key := [tile,tool,drag,core.revision,core.running,pending.is_empty()]
	if key == last_preview:
		return
	hover_time = 0.0
	last_preview = key
	ship.preview = null
	ship.invalid = false
	forecast = ""
	if not pending.is_empty() or core.running or not core.bounds.has_point(tile):
		return
	if drag == tile or tool == Core.HAND or (drag == Core.NONE and core.at(tile)):
		return
	forecast = core.problem(tile,tool,drag)
	if forecast:
		ship.invalid = true
		return
	# Evaluate the exact edit on an independent layout. Never reset a live
	# test, consume stock or disturb the last result just by hovering.
	sandbox.parts = core.parts.duplicate()
	sandbox.damage = core.damage.duplicate()
	sandbox.rebuild()
	sandbox.edit(tile,tool,drag)
	ship.preview = sandbox
	forecast = "%s   /   Output %d → %d kW     •     Fastest heating cell   %.1f → %.1f °C/s" % [
		Core.NAMES[tool],core.output,sandbox.output,core.fastest_rise(),sandbox.fastest_rise()]


func _pointer(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		var tile := Ship.socket(ship.to_local(event.position))
		if not event.pressed:
			if pressed_part != Core.NONE:
				var source := pressed_part
				pressed_part = Core.NONE
				drag = Core.NONE
				if event.position.distance_to(press_at) < 6:
					_click(press_at,MOUSE_BUTTON_LEFT)
				elif on_deck_view(event.position) and tile != source and core.bounds.has_point(tile):
					_order(tile,core.at(source),source)
			return
		if on_deck_view(event.position) and core.active(tile) and not core.running and pending.is_empty():
			pressed_part = tile
			press_at = event.position
			return
	if event.pressed:
		_click(event.position,event.button_index)


func _message(message: String) -> void:
	notice = message
	notice_time = 2.8 if message else 0.0


func _focus_bay() -> void:
	zoom = 2.35 if zoom < 1.5 else OVERVIEW
	focus = Vector2.ZERO


func _clamp_focus() -> void:
	var safe := Vector2(670,290) / zoom
	var margin := (Vector2(455,122) - safe).max(Vector2.ZERO)
	focus = focus.clamp(-margin, margin)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			_focus_bay()
		elif event.keycode == KEY_SPACE:
			_test()
		elif event.keycode == KEY_ESCAPE:
			ship.tool = Core.HAND
			_cancel()
		elif event.keycode == KEY_M:
			var audio := ship.engineer.footfall
			audio.volume_db = -80 if audio.volume_db > -80 else ship.engineer.FOOTSTEP_DB
			_message("Footsteps muted" if audio.volume_db == -80 else "Footsteps on")
		elif event.keycode >= KEY_1 and event.keycode < KEY_1 + core.inventory.size():
			_select(event.keycode - KEY_1)
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		focus -= event.relative / zoom
		_clamp_focus()
	if event is InputEventMouseMotion and pressed_part != Core.NONE and event.position.distance_to(press_at) >= 6:
		drag = pressed_part
	if event is InputEventMouseButton:
		_pointer(event)


func _select(index: int) -> void:
	ship.tool = index
	if index != Core.HAND and zoom < 1.5:
		_focus_bay()
	notice_time = 0


func _test() -> void:
	if pressed_part != Core.NONE:
		return
	if not pending.is_empty():
		_message("Waiting for the engineer. Esc cancels the job.")
		return
	notice_time = 0
	if core.running:
		core.running = false
		core.result = "Test stopped. The next run starts cold."
	else:
		core.start()


func _click(pos: Vector2, button: int) -> void:
	if button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var before := zoom
		zoom = clampf(zoom * (1.2 if button == MOUSE_BUTTON_WHEEL_UP else 1.0/1.2), OVERVIEW, 4.5)
		focus += (pos - MID) * (1.0/before - 1.0/zoom)
		_clamp_focus()
		return
	if button not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if button == MOUSE_BUTTON_LEFT:
		if TEST.has_point(pos):
			_test()
			return
		if FOCUS.has_point(pos):
			_focus_bay()
			return
		if RESET.has_point(pos):
			if reset_time > 0:
				_cancel()
				core.restore()
				_select(Core.HAND)
				reset_time = 0
			else:
				reset_time = 3
				_message("Click Reset again to restore the original layout.")
			return
		for i in core.inventory.size():
			if tool_rect(i).has_point(pos):
				_select(i)
				return
	if not on_deck_view(pos):
		return
	var point := ship.to_local(pos)
	var tile := Ship.socket(point)
	var action := -1 if button == MOUSE_BUTTON_RIGHT else ship.tool
	if core.bounds.has_point(tile) and (action != Core.HAND or core.damage.has(tile)):
		_order(tile,action)
	elif Ship.FLOOR.has_point(point):
		_cancel()
		ship.engineer.walk_to(point)


func on_deck_view(pos: Vector2) -> bool:
	return pos.y > 105 and pos.y < 723


func tool_rect(i: int) -> Rect2:
	return Rect2(36 + i*209,812,200,62)


func label(x: float, y: float, value: String, size := 17, color := TEXT) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)


func panel(rect: Rect2, color := PANEL, edge := LINE) -> void:
	draw_rect(rect,color)
	draw_rect(rect,edge,false,1.0)


func button_box(rect: Rect2, title: String, fill: Color, color: Color) -> void:
	var hovering := rect.has_point(get_viewport().get_mouse_position())
	panel(rect,fill.lightened(0.13) if hovering else fill, LINE)
	draw_string(ThemeDB.fallback_font, rect.position+Vector2(0,rect.size.y/2+6),title,
			HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,18,color)


func _draw() -> void:
	panel(Rect2(0,0,1440,106))
	label(36,40,"FINCH   /   07",23)
	label(36,70,"SALVAGE TUG     •     ENGINEERING",14,MUTED)
	var mode := "Cold preview"
	if core.running:
		mode = "Testing   %.1f s" % core.elapsed
	elif core.passed:
		mode = "Under way"
	elif core.result:
		mode = "Test stopped"
	var metrics := [
		[357,"REACTOR",mode,Ship.MINT if core.passed else TEXT],
		[603,"OUTPUT","%d / %d kW" % [core.output,Core.TARGET],Ship.MINT if core.output >= Core.TARGET else Ship.GOLD],
		[820,"HOTTEST CELL","%.1f °C" % core.hottest(),Ship.RED if core.hottest() >= 80 else TEXT],
		[1027,"DAMAGE","%d" % core.damage.size(),Ship.RED if core.damage else Ship.MINT]
	]
	for item in metrics:
		draw_line(Vector2(item[0]-25,26),Vector2(item[0]-25,81),LINE,1)
		label(item[0],40,item[1],14,MUTED)
		label(item[0],72,item[2],23,item[3])
	button_box(TEST,"Stop test" if core.running else "Run load test   ▶",Ship.GOLD if core.running else Ship.MINT,Ship.INK)
	draw_rect(Rect2(0,102,1440*core.elapsed/Core.DURATION,4), Ship.MINT if core.passed or core.running else Ship.GOLD)
	_bottom()
	_part_hint()


func _part_hint() -> void:
	var tile := ship.hover
	var kind := core.at(tile)
	if not kind or hover_time < 0.38 or drag != Core.NONE or not pending.is_empty():
		return
	var caption: String = Core.NAMES[kind] + ("   /   Cracked" if core.damage.has(tile) else "")
	var hint := _hint(kind,tile)
	var p := ship.to_global(Ship.center(tile))
	var w := ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+34
	var gap := Ship.TILE*ship.scale.x*0.5+10
	var y := p.y-gap-68 if p.y > MID.y else p.y+gap
	var x := clampf(p.x-w/2,10,1430-w)
	panel(Rect2(x,y,w,68),Ship.INK,Ship.PALETTE[kind])
	label(x+16,y+26,caption,17,Ship.PALETTE[kind])
	label(x+16,y+51,hint,16)


func _hint(kind: int, tile: Vector2i) -> String:
	var hint := ""
	match kind:
		Core.CELL:
			hint = "Each adjacent coil adds 4 kW and 4 heat/s."
		Core.COIL:
			if core.damage.has(tile):
				hint = "Repair to draw power from adjacent cells."
			else:
				hint = "Collects power from every cell it touches."
		Core.PIPE:
			hint = "Shares heat along the blue path."
		Core.VENT:
			hint = "Sheds heat from the blue path at the rim."
	return hint


func _bottom() -> void:
	panel(Rect2(0,723,1440,177))
	var status := "Supply 24 kW for 24 s. Keep cells below 100 °C."
	var tint := TEXT
	if core.damage:
		status += "   Click the cracked coil to repair it."
	elif core.output < Core.TARGET:
		status += "   Add a coil beside a cell."
	if core.running:
		status = "Load test   /   %.1f of 24 s   •   Keep cells below 100 °C at 24 kW or more." % core.elapsed
	elif core.result:
		status = core.result
		tint = Ship.MINT if core.passed else Ship.GOLD
	if not pending.is_empty():
		status = "Walking to the socket"
		if ship.carried:
			status = "Carrying the %s" % Core.NAMES[ship.carried].to_lower()
		if ship.engineer.work > 0:
			status = "Repairing the coil" if pending.tool == Core.HAND else "Working on the fitting"
		status += "   •   Esc cancels the job."
	elif drag != Core.NONE:
		status = "Drop on an empty socket to move the %s.   Esc cancels." % Core.NAMES[core.at(drag)].to_lower()
	elif notice_time > 0:
		status = notice
		tint = Ship.GOLD
	label(36,755,status,19,tint)
	label(36,786,_inspect(),17,MUTED)
	label(1089,754,"Scroll to zoom   /   Middle-drag to pan",15,MUTED)
	label(1089,784,"Drag to move   /   Right-click to recover",15,MUTED)
	for i in core.inventory.size():
		var r := tool_rect(i)
		var hover := r.has_point(get_viewport().get_mouse_position())
		var active := i == ship.tool
		panel(r,Color("213c4c") if active or hover else Ship.INK, Ship.PALETTE[i] if active else LINE)
		Ship.icon(self,r.position+Vector2(29,31),i,false,0)
		label(r.position.x+55,839,Core.NAMES[i],17)
		label(r.position.x+55,861,"1   /   Local" if i == 0 else "%d   /   %d spare" % [i+1,core.stock[i]],14,Ship.PALETTE[i])
	button_box(FOCUS,"Reactor   F" if zoom < 1.5 else "Full ship   F",PANEL,TEXT)
	button_box(RESET,"Confirm?" if reset_time > 0 else "Reset",PANEL,Ship.GOLD if reset_time > 0 else MUTED)


func _inspect() -> String:
	if forecast:
		return forecast
	var mouse := get_viewport().get_mouse_position()
	for i in core.inventory.size():
		if tool_rect(i).has_point(mouse):
			return HELP[i]
	var tile := ship.hover
	if core.damage.has(tile):
		return "Cracked pickup coil   /   Offline. Select Walk / fix and click the red fracture."
	var kind := core.at(tile)
	if kind == Core.COIL:
		return "Pickup coil   /   %d kW   •   Collects 4 kW per adjacent cell. Coils do not conduct heat." % (core.neighbors_of_type(tile,Core.CELL)*Core.LINK_POWER)
	if core.groups.has(tile):
		var g: Dictionary = core.groups[tile]
		var role := "Heat pipe links the blue group"
		if kind == Core.CELL:
			role = "Flux cell feeds %d coils" % core.neighbors_of_type(tile,Core.COIL)
		elif kind == Core.VENT:
			role = "Radiator removes up to %d heat/s" % Core.REJECTION
		return "%s   /   %.1f °C   •   Group heat %d/s, cooling %d/s   •   +%.1f °C/s" % [
			role,core.temperature(tile),g.power,g.cooling,g.rise]
	if on_deck_view(mouse):
		var p := ship.to_local(mouse)
		if Rect2(-556,182,430,130).has_point(Vector2(p.x,absf(p.y))):
			var drive := "Port" if p.y < 0 else "Starboard"
			return drive + " drive   /   " + ("Cruising" if core.passed else ("Under test" if core.running and core.output else "Standing by for reactor power"))
		if Ship.FLOOR.has_point(p) and not Ship.BAY.has_point(p):
			return "Service deck   /   Click or use WASD to walk. Press M to toggle footsteps."
	return HELP[ship.tool]
