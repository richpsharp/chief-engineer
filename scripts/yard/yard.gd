extends Node2D
## Cutaway editor. A drag is tried against a copy of the running ship.
## Committing the edit keeps the installed machine's identity and heat.
const Ship = preload("res://scripts/yard/ship.gd")
const ServiceStatus = preload("res://scripts/yard/service_status.gd")
const Missions = preload("res://scripts/yard/missions.gd")
var mission := ""
var offered := "ferry"
var qualification := {} # Only valid for the unedited ship at the tested time.
var trial_data := false
const Assembly = preload("res://scripts/yard/assembly.gd")
var selection := []
var box_mode := false
var marquee := {}
var carrying := {}
var group_offer := {}
var group_page := 0
var just_moved := ""
var keep_turns := true
const ServiceDraft = preload("res://scripts/yard/service_draft.gd")
const Hull = Ship.Hull
const Sockets = Ship.Sockets
const KIT = Hull.KIT
const SIDE := Rect2(0,134,1092,374)
const PLAN := Rect2(0,508,1092,255)
const SIDE_SCALE := Vector2(0.765,0.61)
const SIDE_ORIGIN := Vector2(10,40)
const PLAN_ORIGIN := Vector2(10,644)
const LARGE_PLAN := Rect2(0,184,1092,580)
var plan_rect := PLAN
var side_rect := SIDE
var plan_scale := SIDE_SCALE.x
var plan_origin := PLAN_ORIGIN
const PAN_KEYS := {KEY_W:Vector2.UP,KEY_A:Vector2.LEFT,KEY_S:Vector2.DOWN,KEY_D:Vector2.RIGHT}
const PAN_SPEED := 520.0 # Screen pixels per second at any zoom.
var pan_keys := {}
var deck_scroll := 0.0
var last_scroll_ms := 0
var pan_from := Vector2.INF
var hand := false
var show_others := false
var prior_view := {}
const RACK := ["chamber","injector","field","pickup","aux","tank","drive","jet","pump","fins","helm","air","bunk","cargo"]
var ship: Ship = Ship.new():
	set(value):
		ship = value
		ship.editing = true
var reviewing := false
var issue_index := 0
var layout_held := false
var diagram: Node2D
var plan: Node2D
var deck := 2
const SAVE := "user://morrow_yard_v%d.sav" % Ship.VERSION
var branch_rack := false
var passive_rack := false
var occupied := {} # Existing line selected at either end.
var splitting := {} # Original line retained until placement is confirmed.
var preview_turns := 0
var split_blocked := false
var save_path := SAVE
var draft: ServiceDraft
var line_hover := {}
var tray_point := Vector2.INF
var node_selected := false
var tray_gate := Vector3.ZERO
var tray_page := 0
var tray_level := 0 # The tray inspector isolates one height in plan.
var tray_anchor := Vector2.INF
var tray_aim := Vector2.INF
var tray_offer := {}
var tray_snap := true
var selected_tray := -1
var selected_mount := {}
var snap_trays := true
var prefer_trays := false
var link_supports: ServiceDraft.TrayPreference
const PlacementGrid = preload("res://scripts/yard/placement_grid.gd")
var grid_snap := false
var route_step := 0.0 # Shared by tray placement, new lines and the route editor.
var grid: PlacementGrid
var show_strands := true
var return_to_trays := false
const PAGE_SIZE := 8
var save_failed := false
var save_clock := 0.0
var paused := false
var layer := "reactor"
var burn_percent := 100
var cooling_page := 0
var heat_page := 0
const HEAT_PAGE := 6
const WARM_TEMP := 75.0 # Advisory only. Guard and cutout thresholds come from the ship.
const Rooms = Ship.Rooms
var room_tool := "inspect"
var prior_layer := "ship"
var return_to_rooms := false
var wall_x := -1
var wall_lines := []
var wall_index := 0
var breach := Vector2.INF # Deck and longitudinal position of the drill.
var room_report := {}
var names := false
var hover := 0
var hover_key := ""
var link_key := ""
var link_nodes := [] # In click order, even when starting from the supply end.
var link_ceilings := []
var link_router: Ship.Router
var link_aim := Vector2.INF
var link_path := PackedVector2Array()
var link_blocked := false
var selected := 0
var pending := 0
var dragging := 0
var copy_from := 0
var tool := ""
var start := Vector2.INF
var pointer := Vector2.ZERO
var dest := {}
var mount := Vector2.ZERO
var open_span := Rect2()
var rack_origin := Vector2.ZERO
var preview: Ship
var ghost := 0
var notice := ""
var timer := 0.0
var undo_stack := []
var redo_stack := []
var buttons := {}
var modal := ""
var last_trial := {}
var previous := {}
var phase := 0.0


func _ready() -> void:
	ship.editing = true
	var resume := save_path
	if resume==SAVE and not FileAccess.file_exists(resume):
		for version in range(Ship.VERSION-1,1,-1):
			var previous_save := "user://morrow_yard_v%d.sav" % version
			if FileAccess.file_exists(previous_save):
				resume = previous_save
				break
	if not resume.is_empty() and FileAccess.file_exists(resume):
		var f := FileAccess.open(resume,FileAccess.READ)
		var data = f.get_var(false) if f else null
		if not data is Dictionary or not ship.restore(data):
			save_failed = true
			tell("Could not read the earlier yard save. Saving disabled.")
		else:
			if data.get("mission") is String and Missions.JOBS.has(data.mission):
				mission = data.mission
				offered = mission
				paused = true
			if ship.import_note:
				paused = true
				tell(ship.import_note)
			elif data.version<14:
				paused = true
				layer = "fuel"
				tell("Earlier layout kept. Fit H₂ tanks and connect generators and injectors before resuming.")
			elif resume!=save_path:
				paused = true
				tell("Earlier layout imported. Your previous save is unchanged.")
			else:
				tell("Morrow • saved refit resumed")
	if ship.conflicts:
		layout_held = true
		paused = true
		reviewing = true
		var issue := conflict_at(0)
		if issue.row<5:
			deck = issue.row
		tell("Unfinished layout restored. Resolve conflicts to resume.")
	diagram = preload("res://scripts/yard/blueprint.gd").new()
	diagram.yard = self
	diagram.z_index = -1
	diagram.position = SIDE_ORIGIN
	diagram.scale = SIDE_SCALE
	add_child(diagram)
	plan = preload("res://scripts/yard/plan.gd").new()
	plan.yard = self
	plan.z_index = -1
	add_child(plan)
	modal = "missions"


func save() -> bool:
	if save_path.is_empty() or save_failed:
		return false
	var temp := save_path+".tmp"
	var f := FileAccess.open(temp,FileAccess.WRITE)
	if f:
		var data := ship.snapshot()
		if mission:
			data.mission = mission
		f.store_var(data)
		f.flush()
		var valid := f.get_error()==OK
		f.close()
		if valid and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(save_path))==OK:
			save_clock = 0
			return true
	save_failed = true
	tell("Could not save changes. This session is still playable.")
	return false


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		pan_keys.clear()
		pan_from = Vector2.INF
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save()


func tell(s: String) -> void:
	notice = s
	timer = 4.5


func _process(delta: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	if pointer.distance_to(mouse)>0.1:
		point(mouse)
	if pan_keys:
		_pan_keyboard(delta)
	if not modal:
		timer = maxf(0,timer-delta)
		if layer!="rooms" and not paused and not ship.conflicts and not moving() and tool not in Ship.PORTS and tool!="lay_tray" and not draft and not (marquee or carrying or group_offer):
			qualification = {}
			ship.advance(minf(delta,0.25))
			phase += delta
			if ship.warning:
				tell(ship.warning)
				ship.warning = ""
			save_clock += delta
			if save_clock>5:
				save()
	var cursor := Input.CURSOR_ARROW
	if button_at(pointer)!="" or (not modal and (layer=="rooms" and in_drawing(pointer) or hover or line_hover or open_span.has_area() or (layer=="trays" and section_at(pointer)))):
		cursor = Input.CURSOR_POINTING_HAND
	if not modal and in_drawing(pointer) and tool:
		cursor = Input.CURSOR_CROSS
	if not modal and plan_rect.has_point(pointer) and not button_at(pointer):
		if draft and not draft.cutting:
			var span := span_under_mouse()
			if draft.adding_node or draft.gap:
				cursor = Input.CURSOR_CROSS
			elif draft.slide:
				cursor = _slide_cursor(draft.slide.side)
			elif span>=0:
				var path: PackedVector2Array = draft.run().plans[deck]
				cursor = _slide_cursor((path[span+1]-path[span]).normalized().orthogonal())
			elif draft.held>=0 or draft.bend_at(deck,plan_coords(pointer),handle_radius())>=0:
				cursor = Input.CURSOR_MOVE
	if can_select() and in_drawing(pointer) and not button_at(pointer):
		if marquee or box_mode:
			cursor = Input.CURSOR_CROSS
		elif carrying or hover in selection:
			cursor = Input.CURSOR_MOVE
	if pan_from.is_finite() or (not modal and plan_rect.has_point(pointer) and not button_at(pointer) and (hand or Input.is_key_pressed(KEY_CTRL))):
		cursor = Input.CURSOR_DRAG
	Input.set_default_cursor_shape(cursor)
	diagram.queue_redraw()
	plan.queue_redraw()
	queue_redraw()


static func _slide_cursor(side: Vector2) -> int:
	if absf(side.x)<0.38:
		return Input.CURSOR_VSIZE
	if absf(side.y)<0.38:
		return Input.CURSOR_HSIZE
	return Input.CURSOR_BDIAGSIZE if side.x*side.y>0 else Input.CURSOR_FDIAGSIZE


func button_at(pos: Vector2) -> String:
	for code in buttons:
		if buttons[code].has_point(pos):
			return code
	return ""


func moving() -> bool:
	return tool in KIT


func in_drawing(at: Vector2) -> bool:
	return side_rect.has_point(at) or plan_rect.has_point(at)


func focus_part(s: Ship) -> int:
	for id in [ghost,hover,selected]:
		if s.parts.has(id):
			return id
	return 0


func side_screen(at: Vector2) -> Vector2:
	return SIDE_ORIGIN+at*SIDE_SCALE


func side_coords(at: Vector2) -> Vector2:
	return (at-SIDE_ORIGIN)/SIDE_SCALE


func expanded() -> bool:
	return plan_rect==LARGE_PLAN


func _camera(wide: bool,scale := SIDE_SCALE.x,centre := Vector2.ZERO) -> void:
	if expanded()!=wide:
		buttons.clear() # Screen positions change before the next draw.
	plan_rect = LARGE_PLAN if wide else PLAN
	side_rect = Rect2() if wide else SIDE
	diagram.visible = not wide
	plan_scale = clampf(scale,SIDE_SCALE.x,6.0) if wide else SIDE_SCALE.x
	if wide:
		# Leave enough margin to grab an edge without losing the ship.
		centre.x = clampf(centre.x,Hull.SPANS[deck][0][0],Hull.SPANS[deck][1][1])
		centre.y = clampf(centre.y,-Hull.HALF_BEAM[deck],Hull.HALF_BEAM[deck])
		plan_origin = plan_rect.get_center()-centre*plan_scale
	else:
		plan_origin = PLAN_ORIGIN
		pan_keys.clear()
		hand = false
		pan_from = Vector2.INF


# A floating placement or unfinished line can follow the camera. A held
# part, bend or selection owns its drag until the mouse button comes up.
func _can_pan() -> bool:
	return not (modal or pan_from.is_finite() or start.is_finite() or pending or marquee or carrying.get("drag",false) or (draft and (draft.held>=0 or draft.slide)))


func _pan_plan(offset: Vector2) -> void:
	if offset.is_zero_approx():
		return
	mount = Vector2.ZERO
	if not expanded() and pan_from.is_finite():
		# Opening the larger viewport moves its centre up. Zoom around the
		# grabbed point so it stays under the pointer, within the hull limits.
		var scale := 2.0*SIDE_SCALE.x
		_camera(true,scale,plan_coords(pan_from)+(LARGE_PLAN.get_center()-pan_from+offset)/scale)
	else:
		_camera(true,plan_scale,plan_coords(plan_rect.get_center()+offset))


func _pan_keyboard(delta: float) -> void:
	if not _can_pan():
		pan_keys.clear()
		return
	var direction := Vector2.ZERO
	for key in pan_keys:
		direction += PAN_KEYS[key]
	if direction!=Vector2.ZERO:
		_pan_plan(direction.normalized()*PAN_SPEED*minf(delta,0.05))
		point(pointer)


func frame_plan(focus := true) -> void:
	var bounds := Rect2(Vector2(Hull.SPANS[deck][0][0],-Hull.HALF_BEAM[deck]),Vector2.ZERO)
	bounds = bounds.expand(Vector2(Hull.SPANS[deck][1][1],Hull.HALF_BEAM[deck]))
	if focus and draft:
		var path: PackedVector2Array = draft.run().plans[deck]
		bounds = Rect2(path[0],Vector2.ZERO)
		for pt in path:
			bounds = bounds.expand(pt)
		if draft.boundary>=0:
			# Keep alternate crossings reachable on both adjoining decks.
			bounds = bounds.expand(Vector2(Hull.LIFT,0))
			for h in draft.model.cuts:
				if h.y==Hull.PLATES[draft.boundary]:
					bounds = bounds.expand(Vector2(h.x,h.z))
	elif focus and layer=="trays":
		var area := inspected_section()
		if area.has("a"):
			bounds = Rect2(area.a,area.b-area.a).abs()
		elif area.has("at"):
			bounds = Rect2(area.at,Vector2.ZERO)
		elif area.has("gate"):
			bounds = Rect2(Vector2(area.gate.x,area.gate.z),Vector2.ZERO)
	elif focus and selection and Assembly.bounds(ship,selection,deck).has_area():
		bounds = Assembly.bounds(ship,selection,deck)
	elif focus and selected and ship.parts[selected].row==deck and not tool:
		bounds = ship.footprint(selected)
	var span := bounds.size+Vector2(172,135)
	var scale := minf(LARGE_PLAN.size.x/span.x,LARGE_PLAN.size.y/span.y)
	_camera(true,minf(4*SIDE_SCALE.x,scale),bounds.get_center())


func zoom_plan(factor: float,at: Vector2) -> void:
	var anchor := plan_coords(at)
	var scale := clampf(plan_scale*factor,SIDE_SCALE.x,6.0)
	var centre := anchor+(LARGE_PLAN.get_center()-at)/scale if expanded() else anchor
	_camera(true,scale,centre)


func _camera_action(code: String) -> void:
	match code:
		"view_focus": frame_plan()
		"view_fit": frame_plan(false)
		"view_split": _camera(false)
		"view_more": zoom_plan(1.25,plan_rect.get_center())
		"view_less": zoom_plan(0.8,plan_rect.get_center())
		"view_pan": hand = not hand
		"view_lines": show_others = not show_others
		"view_counts","view_strands": show_strands = code=="view_strands"


func handle_radius() -> float:
	return 10.0/plan_scale


func span_under_mouse() -> int:
	if not draft or not plan_rect.has_point(pointer) or hand or pan_from.is_finite():
		return -1
	return draft.span_at(deck,plan_coords(pointer),handle_radius())


func plan_screen(at: Vector2) -> Vector2:
	return plan_origin+at*plan_scale


func plan_coords(at: Vector2) -> Vector2:
	return (at-plan_origin)/plan_scale


func plan_socket(s: Ship,id: int,key: String) -> Vector2:
	var p: Dictionary = s.parts[id]
	var at := Sockets.point(p,key)
	return plan_screen(Vector2(at.x,at.z))


func socket_visible(id: int,key: String) -> bool:
	if draft or tool=="cut" or box_mode or selection or marquee:
		return false
	if moving() and id==ghost:
		return true
	if layer in ["rooms","trays"]:
		return false
	if not tool and id==selected:
		return true
	# Reactor view shows complete modules, including cooling and power.
	# While connecting a line, only show ports for the chosen service.
	if layer=="reactor" and tool not in Ship.PORTS:
		var model := preview if preview else ship
		if model.parts[id].kind in Ship.REACTOR or (model.parts[id].kind=="aux" and key=="power_out"):
			return true
	return layer=="ship" or Sockets.service(key)==layer


func port_label(id: int,key: String) -> String:
	var p: Dictionary = ship.parts[id]
	var letter := Sockets.letter(key).to_upper()+" · " if Ship.controller(p.kind) or Sockets.base(key)!=key else ""
	if p.kind in Ship.COOLANT_ROLES:
		return letter+("Coolant out" if key.ends_with("_out") else "Coolant in")
	return letter+Sockets.title(Sockets.base(key))


func matching_port_name(id: int,key: String) -> String:
	if ship.parts[id].kind in Ship.COOLANT_ROLES and ship._loose_coolant(id):
		return "pump or radiator inlet" if key.ends_with("_out") else "machine or pump outlet"
	return Sockets.title(Sockets.mate(key))


func on_socket() -> bool:
	return hover!=0 and hover_key!="" and socket_visible(hover,hover_key) and not moving()


func connection(id: int,key := "") -> Dictionary:
	if occupied or tool not in Ship.PORTS or not selected or not id:
		return {}
	return ship.connection(selected,id,tool,link_key,key)


# Derive the frontmost fittings from the same model for drawing and clicks.
func heat_sources(s: Ship) -> Array:
	var ids := []
	for id in s.parts:
		if KIT[s.parts[id].kind].has("heat"):
			ids.append(id)
	ids.sort_custom(func(a,b):
		var left: Dictionary = s.parts[a]
		var right: Dictionary = s.parts[b]
		if left.temp!=right.temp:
			return left.temp>right.temp
		return left.rate>right.rate if left.rate!=right.rate else a<b)
	return ids


func side_units(s: Ship,counts := {}) -> Array:
	var focus := focus_part(s)
	var order := s.parts.keys()
	if layer=="heat":
		# On stacked decks the hottest machine gets the visible silhouette.
		var sources := heat_sources(s)
		order = sources+order.filter(func(id): return id not in sources)
		if side_rect.has_point(pointer) and not ghost:
			focus = selected
	if layer=="fuel":
		# Crossing from plan to profile must not leave the previous
		# hover in front of the tank under the pointer.
		if side_rect.has_point(pointer) and not ghost:
			focus = selected
		for id in s.parts:
			if s.parts[id].kind=="tank" or s.parts[id].kind in Ship.FUEL_USERS:
				order.erase(id)
				order.push_front(id)
	for i in range(selection.size()-1,-1,-1):
		var id: int = selection[i]
		order.erase(id)
		order.push_front(id)
	for id in [selected,focus]:
		if id in order:
			order.erase(id)
			order.push_front(id)
	# A fuel pipe can start and end on machines stacked in elevation.
	# Keep the free destination accessible once the first end is chosen.
	if tool=="fuel" and not occupied and selected:
		for id in s.parts:
			if id!=selected and (s.parts[id].kind=="tank" or s.parts[id].kind in Ship.FUEL_USERS):
				for key in Sockets.ports(s.parts[id]):
					if connection(id,key):
						order.erase(id)
						order.push_front(id)
						break
	var visible := []
	for id in order:
		var stacked := false
		for front in visible:
			if s.rect(front).intersects(s.rect(id)):
				stacked = true
				counts[front] = counts.get(front,1)+1
				break
		if not stacked:
			visible.append(id)
	return visible


func _pick_socket(at: Vector2) -> int:
	if draft or moving() or tool=="cut" or layer in ["rooms","trays"] or hand or selection or box_mode:
		return 0
	var in_plan := plan_rect.has_point(at)
	var best := 0
	var radius := maxf(9.0,5.0*plan_scale) if in_plan else 7.0
	var ids := ship.parts.keys() if in_plan else side_units(ship)
	for id in ids:
		var p: Dictionary = ship.parts[id]
		if in_plan and p.row!=deck:
			continue
		# Preserve a centre target for moving even the smallest cross.
		var reach := radius
		if p.kind in Ship.BRANCHES:
			var scale_at := plan_scale if in_plan else SIDE_SCALE.y
			var body := plan_screen(Vector2(p.x,p.z)) if in_plan else side_screen(ship.position(id))
			if at.distance_to(body)<minf(5,Hull.deck_size(p.kind,p.turns).x*scale_at*0.35):
				continue
			reach = minf(reach,Hull.deck_size(p.kind,p.turns).x*0.35*scale_at)
		for key in Sockets.ports(p):
			if not socket_visible(id,key):
				continue
			var centre := plan_socket(ship,id,key) if in_plan else side_screen(ship.socket(id,key))
			var d := at.distance_to(centre)
			if d>reach or d>radius:
				continue
			if d==radius and best and not connection(id,key) and (tool or id!=selected):
				continue
			best = id
			hover_key = key
			radius = d
	return best


func show_deck(row: int,keep_view := false) -> void:
	if row<0 or row>=5 or (draft and (draft.gap or not draft.on_deck(row))):
		return
	var switched := row!=deck
	if switched and not draft:
		selected_tray = -1
		selected_mount = {}
		if tool=="lay_tray":
			_lift_tray()
		tray_point = Vector2.INF
		node_selected = false
		tray_gate = Vector3.ZERO
		tray_page = 0
	deck = row
	if switched and layer=="rooms":
		if room_tool=="move":
			room_tool = "inspect"
		select_wall()
		timer = 0
	if draft:
		draft.choose_deck(row)
		preview = draft.model
	if expanded() and switched and not carrying:
		if keep_view:
			_camera(true,plan_scale,plan_coords(plan_rect.get_center()))
		else:
			frame_plan(layer!="rooms")
	if not tool and not pending and selected and ship.parts[selected].row!=deck:
		selected = 0
	mount = Vector2.ZERO
	open_span = Rect2()
	if plan_rect.has_point(pointer):
		point(pointer)


func viewed_deck() -> int:
	# A drag to the elevation previews the destination deck until released.
	if preview and group_offer and group_offer.row<5:
		return group_offer.row
	return dest.row if moving() and (preview or dest.get("grid_miss",false)) and dest.row<5 else deck


func hit(at: Vector2) -> int:
	hover_key = ""
	if in_drawing(at):
		var jack := _pick_socket(at)
		if jack:
			return jack
	if plan_rect.has_point(at):
		var pos := plan_coords(at)
		if selected and ship.conflicts and ship.parts[selected].row==deck and ship.footprint(selected).has_point(pos):
			return selected
		return ship.plan_hit(deck,pos)
	if side_rect.has_point(at):
		var pos := side_coords(at)
		# An elevation can project several fittings onto the same spot.
		# Keep a chosen fitting on top. The plan separates them exactly.
		if layer in ["fuel","heat"] or tool=="fuel":
			for id in side_units(ship):
				if ship.rect(id).grow(2).has_point(pos):
					return id
			return 0
		if selected and ship.rect(selected).grow(2).has_point(pos):
			return selected
		return ship.hit(pos)
	return 0


func routing_grid() -> bool:
	return tool=="lay_tray" or (tool in Ship.PORTS and not occupied) or (draft and not draft.cutting)


func can_show_grid() -> bool:
	if layer=="rooms":
		return room_tool=="transit"
	return tool=="cut" or moving() or (not draft and not tool and not selecting() and layer!="trays")


func placement_turns(skip: int) -> int:
	var initial: int = ship.parts[skip].turns if skip else 0
	return (initial+preview_turns)%4


func grid_for(kind: String,row: int,skip: int) -> PlacementGrid:
	var turns := placement_turns(skip)
	if not grid or grid.kind!=kind or grid.row!=row or grid.skip!=skip or grid.turns!=turns:
		grid = PlacementGrid.new(ship,kind,row,skip,splitting,turns)
	return grid


func active_grid() -> PlacementGrid:
	if not grid_snap or not moving():
		return null
	return grid_for(tool,dest.get("row",deck),dragging)


func placement(kind: String,at: Vector2,skip := 0) -> Dictionary:
	if not in_drawing(at):
		return {}
	var in_plan := plan_rect.has_point(at)
	var aim := plan_coords(at) if in_plan else side_coords(at)
	var turns := placement_turns(skip)
	var place := ship.plan_space(kind,deck,aim,skip,turns) if in_plan else ship.nearest_space(kind,aim,skip,turns)
	if place:
		place.turns = turns
	if grid_snap and place.get("ok",false):
		var sites := grid_for(kind,place.row,skip)
		var snapped := sites.nearest(aim,in_plan)
		if snapped.is_finite():
			place.x = snapped.x
			place.z = snapped.y
			place.mirror = sites.mirrors.get(snapped,0)
		else:
			place.ok = false
			place.grid_miss = true
	return place


func opening(at: Vector2,boundary := -1) -> Vector3:
	# Hit the original opening before snapping. A hatch cut freehand must
	# still be selectable for patching or reuse from either projection.
	var point: Vector2
	var z := 0.0
	if side_rect.has_point(at):
		point = side_coords(at)
		if boundary>=0:
			if absf(point.y-Hull.PLATES[boundary])>16:
				return Vector3.ZERO
			point.y = Hull.PLATES[boundary]
		for hole in ship.cuts:
			if point.distance_to(Vector2(hole.x,hole.y))<15:
				return hole
	elif plan_rect.has_point(at):
		var pos := plan_coords(at)
		var plate: int = Hull.PLATES[boundary if boundary>=0 else mini(deck,3)]
		for hole in ship.cuts:
			if hole.y==plate and pos.distance_to(Vector2(hole.x,hole.z))<13:
				return hole
		point = Vector2(pos.x,plate)
		z = pos.y
	else:
		return Vector3.ZERO
	if not grid_snap:
		return ship.plate(point,z)
	point.x = snappedf(point.x,PlacementGrid.STEP)
	var target := ship.plate(point,snappedf(z,PlacementGrid.STEP))
	# The ship merges nearby cuts. Never seal one by clicking empty space.
	return Vector3.ZERO if target in ship.cuts else target


func focus_chamber(s: Ship) -> int:
	for id in [ghost,hover,selected]:
		if s.chamber(id):
			return s.chamber(id)
	for id in s.parts:
		if s.parts[id].kind=="chamber":
			return id
	return 0


func gate_tag(h: Vector3,row: int,in_plan: bool) -> Vector2:
	if not in_plan:
		return side_screen(Vector2(h.x+44,h.y))
	var side := 1 if Hull.PLATES.find(int(h.y))==row else -1
	return plan_screen(Vector2(h.x,h.z))+Vector2(32,side*(27 if plan_scale>2 else 21))


func _lift_tray() -> void:
	tray_anchor = Vector2.INF
	tray_aim = Vector2.INF
	tray_offer = {}
	start = Vector2.INF


func _tray_snap(p: Vector2,link := false) -> Vector2:
	var level := int(deck in link_ceilings) if link else tray_level
	var target := p.snappedf(route_step) if route_step else p
	if not (snap_trays if link else tray_snap):
		return target
	var radius := 8.0/plan_scale
	if route_step:
		# At low zoom, keep the next parallel grid row reachable.
		radius = minf(radius,route_step*0.5)
	var best := p
	var nearest := radius
	# Endpoints come first, then the centre of nearby supports.
	for rail in ship.space.rails[deck]:
		if rail.level!=level:
			continue
		for end: Vector2 in [rail.a,rail.b]:
			var dist := p.distance_to(end)
			if dist<nearest:
				best = end
				nearest = dist
	if nearest<radius:
		return best
	for rail in ship.space.rails[deck]:
		if rail.level!=level:
			continue
		var at := Geometry2D.get_closest_point_to_segment(p,rail.a,rail.b)
		if p.distance_to(at)<nearest:
			best = PlacementGrid.along_segment(at,rail.a,rail.b,route_step)
			nearest = p.distance_to(at)
	if nearest<radius:
		return best
	if link or route_step:
		return target
	if tray_anchor.is_finite():
		var delta := p-tray_anchor
		var axis := Vector2.from_angle(snappedf(delta.angle(),PI/4.0))
		if absf(delta.cross(axis))<radius:
			# Keep horizontal and vertical spans exactly on the same axis.
			if absf(axis.x)<0.001:
				return Vector2(tray_anchor.x,p.y)
			if absf(axis.y)<0.001:
				return Vector2(p.x,tray_anchor.y)
			return tray_anchor+delta.project(axis)
	elif absf(p.y)<radius:
		return Vector2(p.x,0)
	return p


func _aim_tray(pos: Vector2) -> void:
	hover = 0
	hover_key = ""
	tray_offer = {}
	tray_aim = Vector2.INF
	if hand or not plan_rect.has_point(pos) or button_at(pos):
		return
	var end := _tray_snap(plan_coords(pos))
	if not Ship.Router.inside(deck,end):
		return
	tray_aim = end
	var t := {"row":deck,"level":tray_level,"a":tray_anchor,"b":end}
	if not tray_anchor.is_finite() or not Ship.Layout.valid_tray(t):
		return
	if Ship.tray_overlap(t,ship.laid_trays):
		tray_offer = {"overlap":true}
		return
	# Measure the union with installed steel, including crossings, without
	# writing bridge losses into the live ship during a mouse move.
	var next := Ship.ServiceSpace.new(ship.routes.duplicate(true),ship.laid_trays+[t])
	var issue := Ship.Layout.tray_issue(Ship.Router.new(ship.parts,ship.walls),t)
	var held := ship.walls.any(func(w): return Rooms.tray_in_door([t],w))
	tray_offer = {"section":t,"length":tray_anchor.distance_to(end)*Hull.METRES,"kg":next.kg-ship.space.kg,
		"bridges":next.bridge_count-ship.space.bridge_count,"arches":next.bridges[deck],"issue":issue,"held":held}


func _place_tray(pos: Vector2) -> void:
	if not tray_aim.is_finite():
		tell("Pick a point inside the deck plan.")
		return
	if not tray_anchor.is_finite():
		tray_anchor = tray_aim
		start = pos
	elif tray_offer.has("section"):
		checkpoint()
		ship.lay_tray(tray_offer.section)
		tray_anchor = tray_aim
		tray_offer = {}
		changed("Tray installed. Click to extend or press Esc to finish.")
		hover = 0
		hover_key = ""


func _select_support(pos: Vector2,area: Dictionary) -> void:
	var at := plan_coords(pos)
	if Rect2(tray_tag(area)-Vector2(39,11),Vector2(78,22)).has_point(pos):
		at = (area.a+area.b)*0.5
	var nearest := maxf(Ship.Router.CLEARANCE,6.0/plan_scale)
	# Independent permanent pieces can meet end to end. Preserve the
	# clicked piece's index, even when the inspector combines their loads.
	for i in ship.laid_trays.size():
		var t: Dictionary = ship.laid_trays[i]
		if t.row!=deck or t.level!=tray_level:
			continue
		var dist := at.distance_to(Geometry2D.get_closest_point_to_segment(at,t.a,t.b))
		if dist<nearest:
			nearest = dist
			selected_tray = i
	# Pick the actual bracket centreline, never the midpoint of a wider
	# clearance group. Stop at the next fork or change of hardware.
	for span in ship.space.bundles[deck]:
		if span.level!=tray_level or span.built:
			continue
		var dist := at.distance_to(Geometry2D.get_closest_point_to_segment(at,span.a,span.b))
		if dist+Ship.ServiceSpace.EPS<nearest:
			nearest = dist
			selected_tray = -1
			selected_mount = span
			tray_point = (span.a+span.b)*0.5


func _upgrade_mount() -> void:
	if not selected_mount:
		return
	var t := {"row":deck,"level":tray_level,"a":selected_mount.a,"b":selected_mount.b}
	var before := ship.snapshot()
	if not ship.lay_tray(t):
		tell("This section needs at least 0.1 m of clear run for a tray.")
		return
	_remember(before)
	cancel()
	selected_tray = ship.laid_trays.size()-1
	changed("Tray installed. All lines keep their routes.")


func _remove_tray(index: int) -> void:
	if index<0 or index>=ship.laid_trays.size():
		return
	checkpoint()
	cancel()
	ship.remove_tray(index)
	changed("Tray removed. Existing lines now use direct mounts.")


func tray_tag(group: Dictionary) -> Vector2:
	var centre := plan_screen((group.a+group.b)*0.5)
	var offset := Vector2(-69,0) if group.a.x==group.b.x else Vector2(0,-30)
	if centre.x<101 or centre.y<plan_rect.position.y+45:
		offset *= -1
	return centre+offset


func on_tag(pos: Vector2,centre: Vector2) -> bool:
	return Rect2(centre-Vector2(18,10),Vector2(36,20)).has_point(pos)


func shows_crossing(node: Dictionary) -> bool:
	if draft:
		if node.level!=draft.level(deck):
			return false
		if show_others or not expanded():
			return true
	elif (tool and tool!="lay_tray") or layer=="trim":
		return false
	elif layer=="trays":
		return node.level==tray_level
	elif layer=="ship":
		return true
	for member in node.members:
		if draft and member.id==draft.origin and member.port==draft.port:
			return true
		if not draft and Sockets.family(member.port)==layer:
			return true
	return false


func tray_tip(s: Ship) -> Dictionary:
	if modal or layer in ["rooms","heat"] or not plan_rect.has_point(pointer) or hand or pan_from.is_finite() or button_at(pointer):
		return {}
	if draft:
		if draft.slide or draft.held>=0 or draft.cutting or draft.adding_node or draft.gap:
			return {}
	elif tool or layer=="trim":
		return {}
	# Use a constant screen radius. Resolve the actual crossing before
	# looking for shared clearance on either side of the pointer.
	if layer=="trays" and not draft:
		var area := section_at(pointer)
		if area.has("at") or (area.has("a") and area.members.size()>1):
			return area
		return {}
	var nearest := _node_at(s,pointer)
	return nearest if nearest or draft else overlapping_tray()


func _node_at(s: Ship,pos: Vector2) -> Dictionary:
	var nearest := {}
	var radius := 13.0
	for nodes in [s.space.bridges[deck],s.space.branches[deck]]:
		for node in nodes:
			var d := plan_screen(node.at).distance_to(pos)
			if d<radius and shows_crossing(node):
				nearest = node
				radius = d
	return nearest


func section_at(at: Vector2) -> Dictionary:
	if not in_drawing(at):
		return {}
	var in_plan := plan_rect.has_point(at)
	var chosen := inspected_section()
	if in_plan and chosen.has("a") and Rect2(tray_tag(chosen)-Vector2(39,11),Vector2(78,22)).has_point(at):
		return chosen
	var hit_gate := {}
	for gate in ship.space.gates.values():
		if in_plan and deck not in [gate.deck,gate.deck+1]:
			continue
		var h: Vector3 = gate.gate
		var centre := plan_screen(Vector2(h.x,h.z)) if in_plan else side_screen(Vector2(h.x,h.y))
		if (in_plan or gate.used>=gate.limit or chosen.get("gate")==h) and on_tag(at,gate_tag(h,deck,in_plan)):
			return gate
		if at.distance_to(centre)<=11:
			# At the lift, the top and bottom halves lead to different decks.
			if not hit_gate or (at.y>=centre.y)==(deck==gate.deck):
				hit_gate = gate
	if not in_plan:
		return hit_gate
	var node := _node_at(ship,at)
	if hit_gate and not node.has("bridge"):
		return hit_gate
	return node if node else ship.space.tray_at(deck,plan_coords(at),tray_level)


func inspected_section() -> Dictionary:
	# Resolve the location again after a refit, undo, or source change.
	if selected_mount:
		return selected_mount
	if ship.space.gates.has(tray_gate):
		return ship.space.gates[tray_gate]
	if tray_point.is_finite():
		if node_selected:
			for nodes in [ship.space.bridges[deck],ship.space.branches[deck]]:
				for node in nodes:
					if node.level==tray_level and node.at==tray_point:
						return node
		var group := ship.space.tray_at(deck,tray_point,tray_level)
		if group:
			return group
	return ship.space.busiest(deck,tray_level)


func inspect_section(group: Dictionary) -> void:
	cancel()
	layer = "trays"
	if group and deck!=group.deck and not (group.has("gate") and deck==group.deck+1):
		show_deck(group.deck)
	tray_page = 0
	tray_level = group.get("level",tray_level)
	tray_gate = group.get("gate",Vector3.ZERO)
	node_selected = group.has("at")
	tray_point = (group.a+group.b)*0.5 if group.has("a") else group.get("at",Vector2.INF)


func overlapping_tray() -> Dictionary:
	if not line_hover or not plan_rect.has_point(pointer) or layer=="trays":
		return {}
	var run: Dictionary = ship.routes[line_hover.id][line_hover.port]
	var area := ship.space.tray_at(deck,plan_coords(pointer),int(deck in run.ceilings))
	var visible := 0
	var contains := false
	for member in area.get("members",[]):
		if layer=="ship" or layer==Sockets.family(member.port):
			visible += 1
		if member.id==line_hover.id and member.port==line_hover.port:
			contains = true
	return area if contains and visible>1 else {}


func original_load() -> Dictionary:
	# Measure the original location even after the line moves away.
	var section: Dictionary = prior_view.get("section",{})
	if not section or not draft:
		return {}
	if section.has("gate"):
		return preview.space.passage(section.gate)
	var centre: Vector2 = (section.a+section.b)*0.5
	var direction: Vector2 = (section.b-section.a).normalized()
	for area in preview.space.trays[section.deck]:
		if area.level!=section.level or not Ship.ServiceSpace.parallel(direction,(area.b-area.a).normalized()):
			continue
		var near := Geometry2D.get_closest_point_to_segment(centre,area.a,area.b)
		if section.get("shared",false)!=area.get("shared",false):
			continue
		if centre.distance_to(near)<Ship.ServiceSpace.EPS:
			return area
	return {}


func traced_line() -> Dictionary:
	if layer!="trays" or tool:
		return {}
	if line_hover:
		return line_hover
	var code := button_at(pointer)
	if code.begins_with("route_"):
		var parts := code.split("_")
		var id := parts[1].to_int()
		if ship.routes.has(id) and ship.routes[id].has(parts[2]):
			return {"id":id,"port":parts[2]}
	return {}


func line_at(at: Vector2) -> Dictionary:
	# Machine bodies and ports take precedence over lines in their trays.
	if not in_drawing(at) or layer=="trim":
		return {}
	var in_plan := plan_rect.has_point(at)
	if layer=="trays" and not in_plan:
		return {} # Elevation shows deck crossings only in this layer.
	var best := 5.5
	var result := {}
	for id in ship.routes:
		for port in ship.routes[id]:
			if layer not in ["ship","trays",Sockets.family(port)]:
				continue
			var run: Dictionary = ship.routes[id][port]
			if layer=="trays" and int(deck in run.ceilings)!=tray_level:
				continue
			if in_plan and not run.plans.has(deck):
				continue
			var points: PackedVector2Array = plan.strand_path(ship,deck,id,port,tray_level if layer=="trays" else -1) if in_plan else run.line
			for i in range(1,points.size()):
				var a := points[i-1] if in_plan else side_screen(points[i-1])
				var b := points[i] if in_plan else side_screen(points[i])
				var d := at.distance_to(Geometry2D.get_closest_point_to_segment(at,a,b))
				if d<best:
					best = d
					result = {"id":id,"port":port}
	return result


func start_route(id: int,port: String) -> void:
	if not ship.parts.has(id) or not ship.routes[id].has(port):
		return
	cancel()
	show_others = false
	return_to_rooms = layer=="rooms"
	return_to_trays = layer=="trays"
	if return_to_rooms:
		prior_view = {"wide":expanded(),"scale":plan_scale,"centre":plan_coords(plan_rect.get_center()),"deck":deck}
	if return_to_trays:
		prior_view = {"wide":expanded(),"scale":plan_scale,"centre":plan_coords(plan_rect.get_center()),"deck":deck}
		var section := inspected_section()
		for member in section.get("members",[]):
			if not section.has("at") and member.id==id and member.port==port:
				prior_view.section = section
				break
	selected = id
	layer = Sockets.family(port)
	tool = "route"
	if not ship.routes[id][port].plans.has(deck):
		deck = ship.service_deck(id)
	draft = ServiceDraft.new(ship,id,port,deck)
	draft.snapping = snap_trays
	draft.grid_step = route_step
	if return_to_trays and tray_gate!=Vector3.ZERO:
		var idx := Hull.PLATES.find(int(tray_gate.y))
		if idx>=draft.first and idx<draft.last:
			draft.boundary = idx
	preview = draft.model
	ghost = id
	if return_to_trays or return_to_rooms:
		frame_plan()


func _remove_line(id: int,port: String,keep_machine := false) -> void:
	if not ship.parts.has(id) or not ship.parts[id].get(port,0):
		return
	# Delete just the installed lead. Uncommitted bends and hatches go
	# away with its preview and the equipment keeps both of its sockets.
	checkpoint()
	ship.pin(id,port,0)
	cancel(not keep_machine)
	changed("Line removed. Both ports are free. Ctrl+Z restores the line.")


func _finish_route() -> void:
	# A hover is never permission to cut a hole. Only a clicked crossing
	# belongs to the route. Dropping an invalid drag reverts that drag.
	draft.release_span()
	draft.release_bend()
	draft.stop_cut()
	var id := draft.origin
	var port := draft.port
	var before: Dictionary = ship.parts[id].guides.get(port,{})
	var after: Dictionary = draft.model.parts[id].guides.get(port,{})
	if before==after and ship.hatches==draft.model.hatches:
		# Merely inspecting a cable must not accept a pending detour,
		# consume an undo step, or clear redo.
		cancel()
		return
	checkpoint()
	ship = draft.model
	cancel()
	changed("Route saved. Ctrl+Z restores the previous run.")


func _draft_action(code: String) -> void:
	if code in ["shaft","bend","add_node","hatch","cut","shortest","prefer_trays"]:
		hand = false
	if code=="route_cancel":
		cancel(false)
		return
	if draft.gap and code not in ["snap","grid_snap","names"]:
		match code:
			"back","undo": draft.back()
			"restore_section": draft.stop_cut()
			"join","install","straighten": draft.join_gap(code=="straighten")
		preview = draft.model
		if draft.gap:
			_draft_point(pointer)
		return
	if code=="remove":
		if draft.held>=0 or draft.slide:
			return
		if draft.picked_span>=0:
			draft.lift_span()
			_draft_point(pointer)
		else:
			_remove_line(draft.origin,draft.port)
		return
	if code.begins_with("locate_"):
		var target := code.get_slice("_",1)
		var id := code.get_slice("_",2).to_int()
		_finish_route()
		_locate_part(id,"loop" if target=="cooling" else target)
		return
	if code=="install":
		_finish_route()
		return
	if code.begins_with("deck_"):
		show_deck(code.trim_prefix("deck_").to_int())
	elif code.begins_with("gate_"):
		var i := code.trim_prefix("gate_").to_int()
		if i>=draft.first and i<draft.last:
			draft.boundary = i
			show_deck(i)
	else:
		match code:
			"diagonal": draft.toggle_diagonal()
			"prefer_trays": draft.prefer_existing()
			"floor","ceiling": draft.change_level(deck,code=="ceiling")
			"snap","grid_snap":
				snap_trays = not snap_trays
				draft.snapping = snap_trays
				draft.snapped_to = {}
				point(pointer)
			"shaft": draft.through_shaft()
			"bend": draft.stop_cut()
			"add_node":
				if draft.held<0 and not draft.slide:
					var enable := not draft.adding_node
					draft.stop_cut()
					draft.adding_node = enable
			"hatch","cut":
				if draft.boundary>=0:
					var was := draft.cutting
					if deck not in [draft.boundary,draft.boundary+1]:
						show_deck(draft.boundary)
					draft.stop_cut()
					draft.cutting = not was
			"undo","back": draft.back()
			"shortest": draft.shortest()
			"names": names = not names
			_: return
	preview = draft.model
	timer = 0


func _draft_point(pos: Vector2) -> void:
	if draft.gap:
		var aiming := plan_rect.has_point(pos) and not hand and not button_at(pos)
		draft.aim_gap(plan_coords(pos) if aiming else Vector2.INF,plan_scale)
	elif draft.cutting:
		draft.try_cut(opening(pos,draft.boundary))
	elif draft.slide and plan_rect.has_point(pos):
		draft.drag_span(deck,plan_coords(pos),plan_scale)
	elif draft.held>=0 and plan_rect.has_point(pos):
		var at := plan_coords(pos)
		draft.drag_bend(deck,at if route_step else at.round(),plan_scale)
	preview = draft.model


func _draft_click(pos: Vector2) -> void:
	timer = 0
	if draft.gap:
		draft.pin_gap()
	elif draft.cutting:
		if draft.candidate==Vector3.ZERO:
			tell("Choose a point inside the highlighted overlap between these decks.")
		else:
			draft.crossing(draft.candidate)
	elif draft.adding_node:
		var span := span_under_mouse()
		if span>=0:
			draft.press_bend(deck,plan_coords(pos),handle_radius(),plan_scale,span)
		else:
			tell("Choose an unnumbered section of the line in the deck plan. Press N to return to moving sections.")
	elif side_rect.has_point(pos):
		var p := side_coords(pos)
		for idx in range(draft.first,draft.last):
			if absf(p.y-Hull.PLATES[idx])>18:
				continue
			if absf(p.x-Hull.LIFT)<23:
				draft.boundary = idx
				draft.through_shaft()
				show_deck(idx)
				return
			for h in ship.cuts:
				if h.y==Hull.PLATES[idx] and absf(p.x-h.x)<16:
					draft.boundary = idx
					draft.crossing(h)
					show_deck(idx)
					return
		_finish_route()
		return
	elif draft.on_deck(deck):
		var at := plan_coords(pos)
		if not route_step:
			at = at.round()
		# A dragged bend can end up on an opening. Let the player pick it
		# back up before interpreting the click as a crossing change.
		if draft.boundary>=0 and draft.bend_at(deck,at,handle_radius())<0:
			if (absf(at.x-Hull.LIFT)*plan_scale<18 and absf(at.y)*plan_scale<25) or on_tag(pos,gate_tag(Ship.shaft(draft.boundary),deck,true)):
				draft.through_shaft()
				preview = draft.model
				return
			for h in ship.cuts:
				if h.y==Hull.PLATES[draft.boundary] and (at.distance_to(Vector2(h.x,h.z))*plan_scale<=12.5 or on_tag(pos,gate_tag(h,deck,true))):
					draft.crossing(h)
					preview = draft.model
					return
		var span := span_under_mouse()
		if span>=0:
			draft.press_span(deck,span,plan_coords(pos))
		elif Ship.tray_contains(deck,at):
			draft.press_bend(deck,at,handle_radius(),plan_scale)
		else:
			_finish_route()
			return
	else:
		tell("Choose a deck traversed by this run.")
	preview = draft.model


# Selection is transient. Moving or deleting the group takes one undo step.
func selecting() -> bool:
	return box_mode or not selection.is_empty() or marquee.get("active",false)


func can_select() -> bool:
	return not (tool or draft or modal or hand) and layer not in ["rooms","trays"]


func select_box() -> Rect2:
	var r: Rect2 = plan_rect if marquee.plan else side_rect
	var at := Vector2(clampf(pointer.x,r.position.x,r.end.x),clampf(pointer.y,r.position.y,r.end.y))
	return Rect2(marquee.origin,at-marquee.origin).abs()


func _box_point() -> void:
	if not marquee.active and pointer.distance_to(marquee.origin)<5:
		return
	marquee.active = true
	var rect := select_box()
	selection = marquee.kept.duplicate()
	for id in ship.parts:
		if marquee.plan and ship.parts[id].row!=deck:
			continue
		var centre := plan_screen(ship.footprint(id).get_center()) if marquee.plan else side_screen(ship.position(id))
		if rect.has_point(centre) and id not in selection:
			selection.append(id)
	hover = 0
	hover_key = ""
	mount = Vector2.ZERO
	open_span = Rect2()


func _box_release() -> void:
	if not marquee.active and marquee.explicit:
		selection = marquee.kept.duplicate()
		var id: int = marquee.hit
		if id in selection:
			selection.erase(id)
		elif id:
			selection.append(id)
	if marquee.active or marquee.explicit:
		box_mode = false
		if not selection:
			tell("No centres in the box. Shift-drag across parts to add them.")
	marquee = {}


func _selection_down(pos: Vector2,additive: bool) -> bool:
	if carrying:
		_commit_group()
		return true
	var in_plan := plan_rect.has_point(pos)
	var explicit := additive or box_mode
	if not explicit:
		for id in selection:
			var p: Dictionary = ship.parts[id]
			if (in_plan and p.row==deck and ship.footprint(id).grow(2).has_point(plan_coords(pos))) or (not in_plan and ship.rect(id).grow(2).has_point(side_coords(pos))):
				var grab := plan_coords(pos) if in_plan else Vector2(side_coords(pos).x,p.z)
				carrying = {"origin":pos,"grab":grab,"row":p.row,"id":id,"drag":true,"turns":0}
				return true
		if hover or line_hover:
			selection = []
			return false
	var kept := selection.duplicate() if additive else []
	if additive and selected and selected not in kept:
		kept.append(selected)
	group_page = 0
	marquee = {"plan":in_plan,"origin":pos,"active":false,"explicit":explicit,"hit":hover,"kept":kept}
	selected = 0
	selection = kept.duplicate()
	timer = 0
	if explicit:
		mount = Vector2.ZERO
	return explicit


func _clear_group_preview() -> void:
	if group_offer:
		preview = null
		ghost = 0
		group_offer = {}


func _preview_group(step: int,offset: Vector2,row: int,quick := "",turns := 0) -> void:
	if group_offer and group_offer.step==step and group_offer.offset==offset and group_offer.quick==quick and group_offer.turns==turns:
		return
	_clear_group_preview()
	var proposal := Assembly.propose(ship,selection,step,offset,keep_turns,turns)
	group_offer = {"offset":offset,"step":step,"row":row,"turns":turns,"quick":quick,"problem":proposal.problem,
		"too_wide":proposal.get("too_wide",false),
		"adjusted":proposal.get("adjusted",0),"pinned":proposal.get("pinned",0),"released":proposal.get("released",0)}
	preview = proposal.get("model")
	if preview:
		ghost = carrying.get("id",selection[0])


func _group_anchor() -> int:
	for id in selection:
		if ship.parts[id].row==deck:
			return id
	return selection[0]


func _quick_group(code: String,turns := 1) -> void:
	var row: int = ship.parts[_group_anchor()].row
	if code=="group_turn":
		_preview_group(0,Vector2.ZERO,row,code,posmod(turns,4))
		return
	if group_offer.get("quick","")==code:
		return
	var step := -1 if code=="group_up" else 1
	_preview_group(step,Assembly.deck_offset(ship,selection,step),row+step,code)


func _group_point(pos: Vector2) -> void:
	if not in_drawing(pos) or (carrying.drag and not carrying.turns and pos.distance_to(carrying.origin)<5):
		_clear_group_preview()
		return
	hover = 0
	hover_key = ""
	var row: int = carrying.row
	var offset: Vector2
	if plan_rect.has_point(pos):
		row = deck
		offset = (plan_coords(pos)-carrying.grab).round()
	else:
		var side := side_coords(pos)
		if carrying.row<5:
			var distance := INF
			for d in 5:
				if absf(side.y-Hull.DECK_Y[d])<distance:
					row = d
					distance = absf(side.y-Hull.DECK_Y[d])
		offset = Vector2(roundf(side.x-carrying.grab.x),0)
	_preview_group(row-carrying.row,offset,row,"",carrying.turns)


func group_angle(turns: int) -> String:
	return ["","90° clockwise","180°","90° counterclockwise"][turns]


func _turn_group(steps: int) -> void:
	if marquee or not selection:
		return
	if carrying:
		carrying.turns = posmod(carrying.turns+steps,4)
		_group_point(pointer)
		return
	# A long assembly may fit fore and aft but never across the beam.
	# Allow a second key or click to skip the impossible intermediate pose.
	if group_offer.get("waiting",false):
		steps += group_offer.turns
	_quick_group("group_turn",steps)
	just_moved = "group_turn"
	if group_offer.problem:
		group_offer.waiting = true
		return
	_commit_group()


func _commit_group() -> void:
	if group_offer.get("problem",""):
		tell(group_offer.problem)
	elif preview and (group_offer.turns or group_offer.step or group_offer.offset!=Vector2.ZERO):
		checkpoint()
		ship = preview
		if group_offer.row<5:
			deck = group_offer.row
		var parts := "%d part%s" % [selection.size(),"s" if selection.size()!=1 else ""]
		var message := "Turned %s %s. " % [parts,group_angle(group_offer.turns)] if group_offer.turns else "Moved %s. " % parts
		message += "All connections retained. "
		if group_offer.released:
			message += "%d crossing%s switched to automatic routing. No new cuts. " % [group_offer.released,"s" if group_offer.released!=1 else ""]
		message += "Ctrl+Z undoes the move."
		_clear_group_preview()
		carrying = {}
		changed(message)
		return
	_clear_group_preview()
	carrying = {}


func _group_action(code: String) -> void:
	if code=="group_box":
		var enable := not box_mode
		if layer=="rooms":
			_room_action("room_done")
		cancel()
		if layer=="trays":
			layer = "ship"
		box_mode = enable
		return
	if code=="group_clear":
		cancel()
		return
	if not selection:
		return
	hand = false
	timer = 0
	match code:
		"group_turn":
			_turn_group(1)
		"group_up","group_down":
			_quick_group(code)
			just_moved = code
			_commit_group()
		"group_move":
			var id := _group_anchor()
			var row: int = ship.parts[id].row
			if row<5:
				show_deck(row)
			else:
				_camera(false)
			carrying = {"grab":Assembly.bounds(ship,selection).get_center(),"row":row,"id":id,"drag":false,"turns":0}
		"group_turns":
			keep_turns = not keep_turns
		"group_reactor":
			selection = Assembly.reactor(ship,selection)
		"group_cancel":
			carrying = {}
			_clear_group_preview()
		_:
			if code.begins_with("group_drop_"):
				selection.erase(code.trim_prefix("group_drop_").to_int())
				group_page = clampi(group_page,0,maxi(0,floori((selection.size()-1)/8.0)))
			elif code in ["group_prev","group_next"]:
				group_page = clampi(group_page+(1 if code=="group_next" else -1),0,floori((selection.size()-1)/8.0))


func point(pos: Vector2) -> void:
	pointer = pos
	if pan_from.is_finite():
		_pan_plan(pan_from-pos)
		pan_from = pos
		return
	if marquee:
		_box_point()
		return
	if carrying:
		_group_point(pos)
		return
	if selection:
		var shortcut := button_at(pos)
		if shortcut=="group_turn" and group_offer.get("waiting",false):
			return
		if shortcut!=just_moved:
			just_moved = ""
		if shortcut in ["group_up","group_down","group_turn"] and not just_moved:
			hover = 0
			_quick_group(shortcut)
			return
		_clear_group_preview()
	var last_hover := hover
	var last_key := hover_key
	hover = hit(pos) if not modal else 0
	line_hover = {}
	open_span = Rect2()
	if tool=="lay_tray":
		_aim_tray(pos)
		return
	if draft:
		_draft_point(pos)
		return
	if layer=="rooms":
		hover = 0
		hover_key = ""
		return
	if layer=="trays" and not tool and not modal and not pending and section_at(pos):
		hover = 0
		return
	if not (modal or hover or tool or pending or selection or box_mode):
		line_hover = line_at(pos)
		if line_hover:
			return
		if side_rect.has_point(pos):
			open_span = ship.free_span(side_coords(pos))
		if plan_rect.has_point(pos):
			var at := plan_coords(pos)
			if ship.access_at(deck,at)!=Vector3.ZERO:
				return
			for span in Hull.SPANS[deck]:
				if at.x>=span[0] and at.x<=span[1] and absf(at.y)<=Hull.half_beam(deck,at.x):
					open_span = Rect2(pos-Vector2(8,8),Vector2(16,16))
	if modal:
		return
	if tool in Ship.PORTS:
		var match_ports := connection(hover,hover_key)
		if not match_ports or not _link_reaches(ship.service_deck(hover)):
			preview = null
			ghost = 0
			if not occupied:
				_sketch_link(pos)
		elif not preview or last_hover!=hover or last_key!=hover_key:
			preview = ship.edit_copy()
			tool = match_ports.port
			preview.pin(match_ports.id,tool,match_ports.to,match_ports.to_key,true)
			if link_nodes or link_ceilings:
				var guide := _link_guide(match_ports.id,match_ports.to)
				if not preview.route(match_ports.id,tool,match_ports.to,guide):
					preview = null
					ghost = 0
					_sketch_link(pos)
					return
			preview.solve()
			ghost = match_ports.id
			if prefer_trays:
				var suggested := ServiceDraft.TrayPreference.suggest(preview,ghost,tool)
				if suggested:
					preview = suggested
			link_supports = ServiceDraft.TrayPreference.new(preview,ghost,tool)
		return
	if pending and pos.distance_to(start)>5:
		dragging = pending
		pending = 0
		tool = ship.parts[dragging].kind
		if layer not in ["trim","fuel"] and tool in Ship.REACTOR:
			layer = "reactor"
	if moving():
		var place := placement(tool,pos,dragging)
		if place==dest:
			return
		dest = place
		split_blocked = false
		preview = null
		ghost = 0
		if dest.get("ok",false):
			preview = ship.edit_copy()
			ghost = dragging
			if dragging:
				preview.move(dragging,dest.row,dest.x,dest.z)
				if preview_turns:
					preview.rotate_part(dragging,preview_turns)
			elif copy_from:
				ghost = preview.add_copy(copy_from,dest.row,dest.x,dest.z,dest.turns)
			else:
				ghost = preview.add(tool,dest.row,dest.x,1.0,1.0,dest.z,dest.turns)
			if ghost:
				if splitting:
					split_blocked = not preview.split(splitting.id,splitting.port,ghost,ship.routes[splitting.id].get(splitting.port,{}))
				Ship.Layout.cover(preview,ship.routes,ghost)
			preview.solve()
			if splitting:
				split_blocked = split_blocked or preview.peer(splitting.id,splitting.port)!=ghost or not preview.peer(ghost,Sockets.family(splitting.port))


func cancel(clear := true) -> void:
	_lift_tray()
	selected_tray = -1
	selected_mount = {}
	cooling_page = 0
	selection = []
	box_mode = false
	marquee = {}
	carrying = {}
	group_offer = {}
	group_page = 0
	just_moved = ""
	hand = false
	pan_keys.clear()
	pan_from = Vector2.INF
	if draft and return_to_rooms:
		deck = prior_view.deck
		_camera(prior_view.wide,prior_view.scale,prior_view.centre)
		prior_view = {}
		layer = "rooms"
		clear = true
		return_to_rooms = false
		refresh_rooms()
	if draft and return_to_trays:
		deck = prior_view.deck
		_camera(prior_view.wide,prior_view.scale,prior_view.centre)
		prior_view = {}
		layer = "trays"
		clear = true
		return_to_trays = false
	draft = null
	occupied = {}
	splitting = {}
	split_blocked = false
	preview_turns = 0
	branch_rack = false
	link_key = ""
	link_nodes.clear()
	link_ceilings.clear()
	link_router = null
	link_path.clear()
	link_blocked = false
	link_aim = Vector2.INF
	link_supports = null
	hover_key = ""
	line_hover = {}
	if clear:
		selected = 0
	pending = 0
	mount = Vector2.ZERO
	open_span = Rect2()
	rack_origin = Vector2.ZERO
	dragging = 0
	copy_from = 0
	tool = ""
	dest = {}
	grid = null
	ghost = 0
	preview = null
	timer = 0


func conflict_at(index: int) -> Dictionary:
	if ship.conflicts.is_empty():
		return {}
	return ship.conflicts[clampi(index,0,ship.conflicts.size()-1)]


func review_open() -> bool:
	return reviewing and not ship.conflicts.is_empty() and not draft and layer not in ["trays","rooms"] and tool not in Ship.PORTS


func issue_caption(s: Ship,item: Dictionary) -> String:
	if item.has("tray"):
		var t: Dictionary = s.laid_trays[item.tray]
		return ("Ceiling" if t.level else "Floor")+" tray"+("  /  "+Ship.Layout.label(s,item.id) if item.id else "")
	if item.has("transit"):
		return "Transit %d" % (item.transit+1)
	var who := Ship.Layout.label(s,item.id) if item.id else ("Partition" if item.wall>=0 else "Deck hatch")
	if item.owner:
		var line := "%s %02d" % [Ship.port_name(item.port).capitalize(),item.owner]
		return who+"  /  "+line
	if item.other:
		return who+"  +  "+Ship.Layout.label(s,item.other)
	return who


func inspect_conflict(index: int) -> void:
	cancel()
	if layer in ["rooms","trays"]:
		layer = "ship"
		room_report = {}
		breach = Vector2.INF
		room_tool = "inspect"
	reviewing = true
	issue_index = clampi(index,0,ship.conflicts.size()-1)
	var item := conflict_at(issue_index)
	if item.row<5:
		show_deck(item.row)
		if expanded():
			_camera(true,plan_scale,item.at)
	else:
		_camera(false)
	selected = item.id


func _review_action(code: String) -> void:
	if not ship.conflicts:
		return
	if code=="review_close":
		reviewing = false
		return
	if code=="review":
		inspect_conflict(issue_index)
		return
	if code.begins_with("review_at_"):
		inspect_conflict(code.trim_prefix("review_at_").to_int())
		return
	var item := conflict_at(issue_index)
	match code:
		"review_prev","review_next":
			inspect_conflict(posmod(issue_index+(-1 if code=="review_prev" else 1),ship.conflicts.size()))
		"review_move","review_other":
			var id: int = item.id if code=="review_move" else item.other
			if not id:
				return
			cancel()
			selected = id
			if ship.parts[id].row>=5:
				_camera(false)
			else:
				show_deck(ship.parts[id].row)
			action("move")
		"review_detour":
			if item.has("span"):
				checkpoint()
				ship.accept_detour(item.owner,item.port)
				changed("Accepted the new route. Undo restores the original span.")
		"review_edit":
			if item.owner:
				show_deck(item.row)
				start_route(item.owner,item.port)
		"review_detach":
			if item.owner:
				_remove_line(item.owner,item.port)
		"review_tray":
			if item.has("tray"):
				_remove_tray(item.tray)
		"review_transit":
			if item.has("transit"):
				checkpoint()
				ship.walls[item.frame].seals.remove_at(item.transit)
				ship.links_dirty = true
				changed("Conflicting transit removed.")
		"review_wall":
			action("rooms")
			show_deck(item.row)
			select_wall(item.wall)
		"review_hatch":
			var reason := ship.cut_problem(item.hole)
			if reason:
				tell(reason)
			else:
				checkpoint()
				ship.cut(Vector2(item.hole.x,item.hole.y),item.hole.z)
				changed("Hatch patched.")


func _require_clear() -> bool:
	if not ship.conflicts:
		return true
	paused = true
	inspect_conflict(issue_index)
	tell("Resolve the marked conflicts before running the ship or testing a breach.")
	return false


func checkpoint() -> void:
	_remember(ship.snapshot())


func _remember(before: Dictionary) -> void:
	undo_stack.append(before)
	if undo_stack.size()>48:
		undo_stack.pop_front()
	redo_stack.clear()


func changed(text := "") -> void:
	qualification = {}
	grid = null
	var was_held := layout_held
	ship.solve()
	layout_held = not ship.conflicts.is_empty()
	issue_index = clampi(issue_index,0,maxi(0,ship.conflicts.size()-1))
	if ship.conflicts:
		paused = true
		if not was_held:
			reviewing = true
		if selected:
			for i in ship.conflicts.size():
				if selected in [ship.conflicts[i].id,ship.conflicts[i].other]:
					issue_index = i
					break
		if breach.is_finite():
			breach = Vector2.INF
			room_tool = "inspect"
	elif was_held:
		reviewing = false
		text = "Layout clear. Press Space to resume when ready."
	if layer=="rooms":
		hover = 0
		refresh_rooms()
	else:
		hover = hit(pointer)
	if text:
		tell(text)
	save()


func history(back: bool) -> void:
	cancel()
	if room_tool=="move":
		room_tool = "inspect"
	var source: Array = undo_stack if back else redo_stack
	if source.is_empty():
		tell("No earlier edit." if back else "No later edit.")
		return
	var target: Array = redo_stack if back else undo_stack
	target.append(ship.snapshot())
	ship.restore(source.pop_back())
	changed("Edit undone." if back else "Edit restored.")


func copy_source() -> int:
	if not can_select() or selecting() or marquee or carrying or pending or pan_from.is_finite():
		return 0
	var id := hover if hover and not button_at(pointer) else selected
	return id if ship.parts.has(id) else 0


func _begin_copy(id: int) -> void:
	cancel()
	copy_from = id
	tool = ship.parts[id].kind
	preview_turns = ship.parts[id].turns


func _place(repeat_copy := false) -> void:
	if split_blocked:
		tell("No clear route for both legs. Turn or move the fitting.")
		return
	if not preview or not ghost:
		if dragging:
			cancel(false)
		tell("Aim at a grid point or press Shift+S for free placement." if grid_snap else "Choose a deck or an exterior mounting rail.")
		return
	if dest.row<5:
		deck = dest.row
	if dragging and not preview_turns and ship.parts[dragging].row==dest.row and ship.parts[dragging].x==dest.x and ship.parts[dragging].z==dest.z:
		selected = dragging
		cancel(false)
		return
	checkpoint()
	ship = preview
	selected = ghost
	var split := not splitting.is_empty()
	var again := repeat_copy and copy_from!=0
	cancel(false)
	changed("Line split. B carries the old run. Drag from A or C to add a branch." if split else "")
	if again:
		_begin_copy(selected)


# The deck router crosses each plate once. Never drop a player's nodes
# just because the hovered destination stops short or doubles back.
func _link_reaches(row: int) -> bool:
	var first := ship.service_deck(selected)
	var last: int = link_nodes[-1].row if link_nodes else first
	return last>=mini(first,row) and last<=maxi(first,row)


func _link_guide(id: int,to: int) -> Dictionary:
	var guide := {"bends":{},"crossings":{},"diagonal":true,"ceilings":[]}
	var first := ship.service_deck(id)
	var last := ship.service_deck(to)
	for row in link_ceilings:
		if row>=mini(first,last) and row<=maxi(first,last):
			guide.ceilings.append(row)
	for node in link_nodes:
		var pins: Array = guide.bends.get_or_add(node.row,[])
		if id==selected:
			pins.append(node.at)
		else:
			pins.push_front(node.at)
	return guide


func _sketch_link(pos: Vector2) -> void:
	link_aim = Vector2.INF
	if not hover and not hand and plan_rect.has_point(pos) and not button_at(pos):
		var at := _tray_snap(plan_coords(pos),true)
		if Ship.tray_contains(deck,at):
			link_aim = at
	var points := []
	link_path.clear()
	link_blocked = false
	if link_key and ship.service_deck(selected)==deck:
		var socket := Sockets.point(ship.parts[selected],link_key)
		var start_at := Vector2(socket.x,socket.z)
		link_path.append(start_at)
		var terminal := link_router.terminal(deck,selected,start_at)
		points.append(terminal if terminal.is_finite() else start_at)
	for node in link_nodes:
		if node.row==deck:
			points.append(node.at)
	if link_aim.is_finite():
		points.append(link_aim)
	if points.size()<2:
		link_path.append_array(PackedVector2Array(points))
		return
	# Use the same clearances as a finished line. The actual shaft and
	# any optional detours along other trays are solved at the far port.
	link_router.cache.clear()
	var section := link_router.section(deck,points[0],points[-1],points.slice(1,-1),true)
	link_blocked = not section
	link_path.append_array(PackedVector2Array(points) if link_blocked else section.path)


func _join() -> void:
	if occupied:
		tell("One line per port. Disconnect the line first or use Split line where available.")
		return
	var pair := connection(hover,hover_key)
	if not pair:
		if not hover and link_aim.is_finite():
			if not _link_reaches(deck):
				tell("The run would double back between decks. Undo the last node first.")
				return
			if not link_nodes or link_nodes[-1].row!=deck or not link_nodes[-1].at.is_equal_approx(link_aim):
				link_nodes.append({"row":deck,"at":link_aim})
				timer = 0
		elif hover and not hover_key and ship.parts[hover].kind=="tank":
			tell("Choose tank outlet A or B.")
		elif hover and not hover_key and ship.parts[hover].kind in Ship.BRANCHES:
			tell("Choose a specific free jack on the fitting.")
		elif on_socket() and ship.attached(hover,hover_key):
			tell("Port in use. Cancel and click that port to edit its line.")
		else:
			tell("Choose a free "+matching_port_name(selected,link_key)+"." if link_key else "Choose a free matching port.")
		return
	if not _link_reaches(ship.service_deck(hover)):
		tell("A node lies beyond that port. Right-click to undo the last node.")
		return
	if not preview or preview.peer(pair.id,tool)!=pair.to:
		tell("No clear path. Turn the unit or move its port clear of the hull.")
		return
	checkpoint()
	# Commit exactly the pins and crossings the player saw on hover.
	ship.pin(pair.id,tool,pair.to,pair.to_key,true)
	if preview.parts[pair.id].guides.has(tool):
		ship.parts[pair.id].guides[tool] = preview.parts[pair.id].guides[tool].duplicate(true)
	cancel(false)
	match pair.from_key:
		"hydrogen_in": changed("H₂ connected. Click either port to reroute or disconnect.")
		_: changed("Connected. Click either port to split, reroute or disconnect.")


func _begin_link(port: String,key := "") -> void:
	cancel(false)
	tool = port
	if layer!="ship" or not key:
		layer = Sockets.family(port)
	link_key = key
	if not key:
		var pair := Sockets.pair(ship.parts[selected].kind,port)
		if pair:
			link_key = pair[1]
	occupied = ship.attached(selected,link_key)
	if occupied:
		tool = occupied.port
	elif key:
		tool = Sockets.input_port(ship.parts[selected],key)
	if not occupied:
		link_router = Ship.Router.new(ship.parts,ship.walls)


func _begin_split(passive: bool) -> void:
	if not occupied or not ship.branch_kind(occupied.id,occupied.port):
		return
	var line := occupied
	cancel()
	splitting = line
	tool = ship.branch_kind(line.id,line.port)
	if passive:
		tool = Ship.counterpart(tool)
	layer = Sockets.family(line.port)
	if not ship.routes[line.id].has(line.port) or not ship.routes[line.id][line.port].plans.has(deck):
		show_deck(ship.service_deck(line.id))


func _attached(id: int) -> Dictionary:
	var result := {"metres":0.0,"lines":0,"bridges":0}
	for origin in ship.routes:
		for run in ship.routes[origin].values():
			if origin==id or run.to==id:
				result.metres += run.length
				result.lines += 1
				result.bridges += run.bridge_count
	return result


# The room view holds time. Layout edits are real and undoable. Breach
# results are derived from a disposable ship and never go into a save.
func room_wall() -> Dictionary:
	# A newly placed partition can coincide with permanent framing.
	# Give the removable one priority until the overlap is resolved.
	for i in range(ship.walls.size()-1,-1,-1):
		var w: Dictionary = ship.walls[i]
		if w.row==deck and w.x==wall_x:
			return w
	return {}


func select_wall(x: int = -1,keep_line := false) -> void:
	var candidates := []
	for w in ship.walls:
		if w.row==deck:
			candidates.append(w)
	candidates.sort_custom(func(a,b): return a.x<b.x)
	wall_x = -1
	wall_lines = []
	if not keep_line:
		wall_index = 0
	for w in candidates:
		var lines := Rooms.crossings(ship.routes,w)
		if x==w.x or wall_x==-1 or (x==-1 and lines.any(func(l): return l.door)):
			wall_x = w.x
			wall_lines = lines
		if x==w.x:
			break
	if room_wall():
		wall_lines = Rooms.crossings(ship.routes,room_wall())
	wall_index = clampi(wall_index,0,maxi(0,wall_lines.size()-1))


func refresh_rooms() -> void:
	select_wall(wall_x,true)
	room_report = ship.isolation_test(int(breach.x),breach.y) if breach.is_finite() else {}


func wall_under(at: Vector2) -> Dictionary:
	if not plan_rect.has_point(at):
		return {}
	var pos := plan_coords(at)
	var nearest := {}
	var radius := maxf(5,12/plan_scale)
	for w in ship.walls:
		if w.row==deck and absf(pos.x-w.x)<=radius and absf(pos.y)<=Hull.half_beam(deck,w.x)+6:
			nearest = w
			radius = absf(pos.x-w.x)
	return nearest


func partition_problem(pos: Vector2,clearance := false) -> String:
	var frames := ship.walls.duplicate()
	if room_tool=="move":
		var old := room_wall()
		if not old or old.fixed:
			return "Select your own partition."
		frames.erase(old)
		var moved := Rooms.shifted(old,pos.x,pos.y)
		for seal in moved.seals:
			if absf(seal)>Hull.half_beam(deck,pos.x)-10:
				return "Keep the sealed transits inside the hull."
	if clearance:
		return Rooms.problem(ship,frames,deck,pos.x,pos.y,ship.cuts)
	return Rooms.mount_problem(deck,pos.x,pos.y)


func transit_z(at: Vector2) -> int:
	# The wall owns the fore-aft position. Only snap across the beam.
	var z := plan_coords(at).y
	return roundi(snappedf(z,PlacementGrid.STEP)) if grid_snap else roundi(z)


func room_problem(at: Vector2) -> String:
	if not plan_rect.has_point(at):
		return "Use the deck plan."
	var pos := plan_coords(at).round()
	if room_tool in ["partition","move"]:
		return partition_problem(pos)
	if room_tool=="transit":
		if ship.access_at(deck,pos)!=Vector3.ZERO:
			return ""
		var w := wall_under(at)
		if not w:
			return "Click a wall away from the hatch or a deck hatch."
		return Rooms.transit_problem(w,transit_z(at),true)
	return ""


func room_label(row: int,bay: Dictionary) -> Vector2:
	var mid: float = (bay.left+bay.right)*0.5
	var top := plan_screen(Vector2(mid,-Hull.half_beam(row,mid)))
	return Vector2(top.x,clampf(top.y-16,plan_rect.position.y+18,plan_rect.end.y-15))


func _room_click(at: Vector2) -> void:
	var pos := plan_coords(at).round()
	var w := wall_under(at)
	if room_tool in ["partition","transit","move"]:
		var problem := room_problem(at)
		if problem:
			tell(problem)
			return
		var trial_ship: Ship = ship.edit_copy()
		var hole := ship.access_at(deck,pos)
		var message := ""
		if room_tool=="move":
			# Moving a pinned opening explicitly carries its service with
			# it. Other lines displaced by the wall still need review.
			Ship.Layout.cover(trial_ship,ship.routes,0,Rooms.shifted(room_wall(),pos.x,pos.y))
			if not trial_ship.move_partition(room_wall(),pos.x,pos.y):
				tell("Keep the hatch and its transits inside the deck.")
				return
			w = trial_ship.walls[ship.walls.find(room_wall())]
			message = "Partition moved with its sealed transits."
		elif room_tool=="partition":
			if not trial_ship.add_partition(deck,pos.x,pos.y):
				return
			w = trial_ship.walls.back()
			message = "Partition installed. Check its hatch for crossing lines."
		elif hole!=Vector3.ZERO:
			if hole in trial_ship.collars:
				trial_ship.collars.erase(hole)
				message = "Collar removed. A line through this deck hatch will stop it closing."
			else:
				trial_ship.collars.append(hole)
				message = "Pressure collar fitted. Services can cross this deck hatch with the lid sealed."
		else:
			if not trial_ship.fit_transit(trial_ship.walls[ship.walls.find(w)],transit_z(at)):
				return
			message = "Sealed transit fitted. Choose a line and use the numbered transit to pin its route."
		if room_tool=="partition":
			Ship.Layout.cover(trial_ship,ship.routes,0,w)
		trial_ship.solve()
		checkpoint()
		ship = trial_ship
		room_tool = "inspect"
		if w:
			select_wall(w.x)
		changed(message)
		return
	if w:
		select_wall(w.x)
		timer = 0
		return
	var row := deck
	if side_rect.has_point(at):
		var side := side_coords(at)
		row = -1
		for d in 5:
			if absf(side.y-Hull.DECK_Y[d])<=28:
				row = d
		pos = Vector2(side.x,0)
		for bulkhead in ship.walls:
			if bulkhead.row==row and absf(pos.x-bulkhead.x)<7:
				show_deck(row)
				select_wall(bulkhead.x)
				return
	elif not Ship.Router.inside(row,pos):
		for bay in Rooms.bays(ship.walls,row):
			var delta := (room_label(row,bay)-at).abs()
			if delta.y<=11 and delta.x<minf(55,(bay.right-bay.left)*plan_scale/2):
				pos = Vector2((bay.left+bay.right)/2.0,0)
				break
	if not Ship.Router.inside(row,pos):
		return
	if row!=deck:
		show_deck(row)
	if not _require_clear():
		return
	breach = Vector2(row,pos.x)
	room_tool = "test"
	timer = 0
	refresh_rooms()


func _wall_route(w: Dictionary,z: int) -> void:
	var candidate: Ship = ship.edit_copy()
	candidate.solve()
	var line: Dictionary = wall_lines[wall_index]
	if not Rooms.via(candidate,w,line,z):
		tell("No clear path. Try another transit or edit the route.")
		return
	var old: Dictionary = ship.routes[line.id][line.port]
	var run: Dictionary = candidate.routes[line.id][line.port]
	if run.path==old.path and run.manual==old.manual and ship.displaced==candidate.displaced:
		return
	checkpoint()
	ship = candidate
	changed("%s %02d    /    %.1f → %.1f m    •    %.1f%% → %.1f%% transfer    •    Ctrl+Z to undo" % [KIT[ship.parts[line.id].kind].title,line.id,old.length,run.length,100*old.eff,100*run.eff])


static func transit_index(w: Dictionary,z: float) -> int:
	for i in w.seals.size():
		if absf(w.seals[i]-z)<=Rooms.SEAL:
			return i
	return -1


func _room_action(code: String) -> void:
	if code in ["room_test","room_test_here"] and not _require_clear():
		return
	var w := room_wall()
	timer = 0
	hand = false
	match code:
		"room_done":
			layer = prior_layer
			room_report = {}
			breach = Vector2.INF
			room_tool = "inspect"
			cancel()
		"room_test_here": room_tool = "test"
		"room_test","room_inspect","room_partition","room_transit","room_move":
			room_tool = code.trim_prefix("room_")
		"room_clear":
			breach = Vector2.INF
			room_report = {}
			room_tool = "inspect"
		"room_delete":
			if w and not w.fixed:
				checkpoint()
				ship.remove_partition(w)
				room_tool = "inspect"
				changed("Partition removed. The two spaces are now one compartment.")
		"room_hatch":
			if w and wall_lines:
				_wall_route(w,w.door)
		"room_prev","room_next":
			if wall_lines:
				wall_index = posmod(wall_index+(-1 if code=="room_prev" else 1),wall_lines.size())
		"room_edit":
			if wall_lines:
				var line: Dictionary = wall_lines[wall_index]
				start_route(line.id,line.port)
		_:
			if code.begins_with("room_via_") and w and wall_lines:
				var idx := code.trim_prefix("room_via_").to_int()
				if idx>=0 and idx<w.seals.size():
					_wall_route(w,w.seals[idx])
			elif code.begins_with("room_line_"):
				wall_index = clampi(code.trim_prefix("room_line_").to_int(),0,maxi(0,wall_lines.size()-1))


func _turn(steps: int) -> void:
	if selection:
		_turn_group(steps)
		return
	if moving():
		preview_turns = posmod(preview_turns+steps,4)
		dest = {}
		point(pointer)
		return
	if not selected or tool:
		return
	var old := _attached(selected)
	checkpoint()
	ship.rotate_part(selected,steps)
	changed()
	var angle := "Turned to %d°" % (ship.parts[selected].turns*90)
	var now := _attached(selected)
	if now.lines!=old.lines:
		tell(angle+"    /    Attached lines %d → %d. Check the ports and routes. Ctrl+Z to undo." % [old.lines,now.lines])
	elif now.lines:
		tell(angle+"    /    Attached runs %+.1f m    •    Bridges %d → %d    •    Ctrl+Z to undo" % [now.metres-old.metres,old.bridges,now.bridges])
	else:
		tell(angle+". Ctrl+Z to undo.")


func mission_check() -> Dictionary:
	if not mission:
		return {}
	if qualification and not preview:
		return qualification
	return Missions.check(mission,preview if preview else ship)


func _mission_action(code: String) -> void:
	if code in ["close","dismiss","missions","take_job","free_refit"]:
		buttons.clear()
	if code.begins_with("offer_"):
		var key := code.trim_prefix("offer_")
		if key in Missions.JOBS:
			offered = key
		return
	if code in ["close","dismiss","missions"]:
		modal = ""
		return
	if code not in ["take_job","free_refit"]:
		return
	modal = ""
	var choice := offered if code=="take_job" else ""
	if choice!=mission:
		mission = choice
		qualification = {}
		save()
	if mission:
		paused = true
		if not save_failed:
			tell(Missions.JOBS[mission].hint)
	elif not save_failed:
		tell("Free refit. Press M to choose a mission.")
	if not save_failed and layer=="fuel" and not ship.fuel_kg and ship.parts:
		tell("Fit H₂ tanks and connect generators and injectors before resuming. Log (J) has a working example.")


func _operate_chamber(id: int) -> void:
	if not ship.parts.has(id) or ship.parts[id].kind!="chamber":
		return
	var p: Dictionary = ship.parts[id]
	if not p.on and not _require_clear():
		return
	cancel()
	selected = id
	var before := ship.snapshot()
	if not ship.adjust(id,"toggle"):
		tell(ship.start_blocker(id))
		return
	_remember(before)
	changed()
	if p.start_left:
		tell("Starter engaged. Press Space to run the ignition sequence." if paused else "Starting on external power. Essential loads have priority.")
	elif ship.start_blocker(id):
		tell(ship.start_blocker(id))
	else:
		tell("Chamber cold. Check Power for panel transfers. Pickup %02d has %.2f kW for ignition." % [p.starter,p.start_kw])


func _locate_part(id: int,service: String) -> void:
	if not ship.parts.has(id) or (service!="heat" and service not in Ship.SERVICES):
		return
	cancel()
	layer = service
	if ship.parts[id].row>=5:
		_camera(false)
	show_deck(ship.service_deck(id))
	selected = id
	if expanded():
		frame_plan()


func action(code: String) -> void:
	if code=="copy":
		var source := copy_source()
		if source:
			_begin_copy(source)
			if not hover and in_drawing(pointer):
				point(pointer)
		elif can_select() and not selecting():
			tell("Point at a part or select it, then press E to copy it.")
		return
	if modal=="missions":
		_mission_action(code)
		return
	if code=="missions" and not draft:
		if layer=="rooms":
			_room_action("room_done")
		cancel()
		if mission:
			offered = mission
		modal = "missions"
		return
	if not modal and code.begins_with("view_"):
		_camera_action(code)
		return
	if not modal and code=="route_grid" and routing_grid():
		if not route_step:
			route_step = PlacementGrid.STEP
		elif route_step==PlacementGrid.STEP:
			route_step = PlacementGrid.FINE
		else:
			route_step = 0.0
		if draft:
			draft.grid_step = route_step
			draft.snapped_to = {}
		point(pointer)
		return
	if not modal and code=="grid_snap" and (can_show_grid() or (draft and draft.cutting)):
		grid_snap = not grid_snap
		point(pointer)
		return
	if draft:
		_draft_action(code)
		return
	if not modal and tool in Ship.PORTS and not occupied and code in ["prefer_trays","link_snap","grid_snap","link_level","link_back","undo"]:
		match code:
			"prefer_trays": prefer_trays = not prefer_trays
			"link_snap","grid_snap": snap_trays = not snap_trays
			"link_level":
				if deck in link_ceilings:
					link_ceilings.erase(deck)
				else:
					link_ceilings.append(deck)
			"link_back","undo":
				if link_nodes:
					link_nodes.pop_back()
		timer = 0
		preview = null
		point(pointer)
		return
	if code.begins_with("route_") and not modal:
		var tokens := code.split("_")
		if tokens.size()==3:
			start_route(tokens[1].to_int(),tokens[2])
		return
	if modal:
		match code:
			"close","dismiss": modal = ""
			"trial_data":
				trial_data = not trial_data
				buttons.clear()
			"inspect_breach":
				modal = ""
				action("rooms")
				show_deck(Missions.BREACH_DECK)
				breach = Vector2(Missions.BREACH_DECK,Missions.BREACH_X)
				refresh_rooms()
			"locate":
				modal = ""
				selected = last_trial.hot_id
				if selected:
					show_deck(ship.parts[selected].row)
			"strip_reactor":
				checkpoint()
				for id in ship.parts.keys():
					if ship.parts[id].kind in Ship.REACTOR or (ship.parts[id].kind in Ship.BRANCHES and Sockets.service(Ship.BRANCHES[ship.parts[id].kind])=="reactor"):
						ship.remove(id)
				modal = ""
				cancel()
				layer = "reactor"
				paused = true
				changed("Reactor removed. Pumps and other equipment retained. Ctrl+Z undoes this refit.")
			"blank","stock":
				checkpoint()
				var framing := ship.walls.filter(func(w): return w.fixed)
				ship = Ship.new(code=="stock")
				if code=="blank":
					ship.walls = framing.duplicate(true)
				modal = ""
				cancel()
				layer = "reactor"
				paused = true
				save_failed = false
				changed("Hull cleared. Undo restores the last layout." if code=="blank" else "Original fit restored. Simulation paused.")
		return
	if code.begins_with("group_"):
		_group_action(code)
		return
	if code.begins_with("review"):
		_review_action(code)
		return
	if code in ["pause","trial"] and not _require_clear():
		return
	if code.begins_with("core_"):
		_operate_chamber(code.trim_prefix("core_").to_int())
		return
	if code.begins_with("deck_"):
		show_deck(code.trim_prefix("deck_").to_int())
		return
	if code in ["heat_prev","heat_next"]:
		heat_page = maxi(0,heat_page+(1 if code=="heat_next" else -1))
		return
	if code.begins_with("heat_part_"):
		_locate_part(code.get_slice("_",2).to_int(),"heat")
		return
	if code in ["cool_prev","cool_next"]:
		cooling_page = maxi(0,cooling_page+(1 if code=="cool_next" else -1))
		return
	if code.begins_with("cool_part_") or code.begins_with("fuel_part_"):
		_locate_part(code.get_slice("_",2).to_int(),"fuel" if code.begins_with("fuel_") else "loop")
		return
	if layer=="rooms":
		if code.begins_with("room_"):
			_room_action(code)
			return
		if code=="rooms":
			_room_action("room_done")
			return
		if code in ["cancel","remove"]:
			if room_tool!="inspect":
				room_tool = "inspect"
			else:
				_room_action("room_done")
			return
		if code in ["help","trial","rack","branches","cut","trays","ship","feed","loop","fuel","trim","heat","reactor"]:
			_room_action("room_done")
		elif code not in ["undo","redo","names","pause"] and not code.begins_with("throttle_"):
			return
	elif code=="rooms":
		cancel()
		prior_layer = layer
		layer = "rooms"
		hover = 0
		select_wall()
		return
	if layer=="trays" and code=="lay_tray":
		cancel()
		tool = "lay_tray"
		point(pointer)
		return
	if tool=="lay_tray":
		match code:
			"tray_done","remove":
				cancel()
				return
			"tray_restart":
				_lift_tray()
				return
			"grid_snap":
				tray_snap = not tray_snap
				point(pointer)
				return
			"floor","ceiling":
				if tray_level!=int(code=="ceiling"):
					_lift_tray()
					tray_level = int(code=="ceiling")
				return
	elif layer=="trays" and not tool and code=="upgrade_tray":
		_upgrade_mount()
		return
	elif layer=="trays" and not tool and selected_tray>=0 and code=="remove":
		_remove_tray(selected_tray)
		return
	if code in ["floor","ceiling"] and layer=="trays":
		tray_level = int(code=="ceiling")
		inspect_section(ship.space.busiest(deck,tray_level))
		return
	if code in ["trays","busiest"]:
		if selection or box_mode:
			cancel()
		var group := ship.space.busiest(deck)
		if code=="busiest" or not group:
			group = ship.space.busiest()
		inspect_section(group)
		if expanded():
			frame_plan()
		return
	if code in ["tray_next","tray_prev"]:
		var last := maxi(0,inspected_section().get("members",[]).size()-PAGE_SIZE)
		tray_page = clampi(mini(tray_page,last)+(1 if code=="tray_next" else -1),0,last)
		return
	if code.begins_with("burn_"):
		burn_percent = clampi(code.trim_prefix("burn_").to_int(),0,100)
		return
	if code in ["ship","feed","loop","fuel","trim","heat","reactor"]:
		layer = code
		heat_page = 0
		if tool and not moving():
			cancel(false)
		return
	if code.begins_with("fit_"):
		cancel()
		tool = code.trim_prefix("fit_")
		if layer=="trim":
			return
		if tool in Ship.BRANCHES:
			layer = Sockets.service(Ship.BRANCHES[tool])
		elif tool=="tank":
			layer = "fuel"
		elif tool in Ship.REACTOR and (tool!="injector" or layer!="fuel"):
			layer = "reactor"
		return
	if code.begins_with("throttle_"):
		var value := clampf(code.trim_prefix("throttle_").to_int()/100.0,0,1)
		if not is_equal_approx(value,ship.order):
			cancel(false)
			checkpoint()
			ship.order = value
			changed()
		return
	match code:
		"pause": paused = not paused
		"undo","redo": history(code=="undo")
		"names": names = not names
		"rack","cancel_split": cancel()
		"branches":
			var open := not branch_rack
			cancel()
			branch_rack = open
		"controllers","passives":
			passive_rack = code=="passives"
		"split","split_passive": _begin_split(code=="split_passive")
		"swap":
			if splitting:
				tool = Ship.counterpart(tool)
				preview = null
				dest = {}
				ghost = 0
				split_blocked = false
				point(pointer)
			elif selected:
				var before := ship.snapshot()
				if not Sockets.standard(ship.parts[selected]):
					tell("Restore the original port directions before swapping to a passive fitting.")
				elif ship.swap_fitting(selected):
					_remember(before)
					changed("Fitting exchanged. Wiring retained and all branches open. Ctrl+Z to undo.")
				else:
					tell("No room for that fitting or its lines. Move it clear of hardware, bends and hatches.")
		"detach":
			if occupied:
				_remove_line(occupied.id,occupied.port,true)
		"trunk","jack_a","jack_b","jack_c","jack_d":
			if selected and ship.parts[selected].kind in Ship.BRANCHES:
				var key: String = Ship.BRANCHES[ship.parts[selected].kind]
				var port := Sockets.service(key)
				if code!="trunk":
					var jack := code.right(1)
					key = Sockets.branch_key(ship.parts[selected],jack)
				_begin_link(port,key)
		"cancel_link": cancel(false)
		"cut":
			var was := tool=="cut"
			cancel()
			tool = "" if was else "cut"
		"trial":
			cancel(mission.is_empty())
			# Reopening an unchanged fit should not replace the comparison
			# with a second copy of the same trial.
			if not qualification:
				previous = last_trial
				last_trial = trial()
				if mission:
					paused = true
					qualification = Missions.check(mission,ship,last_trial)
			trial_data = false
			modal = "trial"
		"help":
			cancel()
			modal = "help"
		"move":
			if selected:
				cancel(false)
				dragging = selected
				tool = ship.parts[selected].kind
				if layer not in ["trim","fuel"] and tool in Ship.REACTOR:
					layer = "reactor"
		"link":
			if selected and ship.parts[selected].kind in Ship.REACTOR:
				_begin_link("reactor")
		"unlink":
			if selected and ship.parts[selected].reactor:
				checkpoint()
				ship.pin(selected,"reactor",0)
				cancel(false)
				changed()
		"hydrogen_in","a_hydrogen_out","b_hydrogen_out":
			if selected and code in Sockets.ports(ship.parts[selected]):
				_begin_link("fuel",code)
		"power_out","power_in":
			if selected and code in Sockets.ports(ship.parts[selected]):
				_begin_link("feed",code)
		"wire","pipe":
			if selected:
				var link := "feed" if code=="wire" else "loop"
				_begin_link(link)
		"remove":
			if occupied:
				_remove_line(occupied.id,occupied.port)
			elif not tool and not marquee and (selection or selected):
				var ids := selection if selection else [selected]
				checkpoint()
				for id in ids:
					ship.remove(id)
				cancel()
				changed("Removed %d parts. Ctrl+Z restores the group and its lines." % ids.size() if ids.size()>1 else "Returned to yard stores. Ctrl+Z restores the installation.")
		"turn": _turn(1)
		"turn_back": _turn(-1)
		"flip": _turn(2)
		"input_a","input_b","input_c","input_d","divert_a","divert_b","divert_c","divert_d","share_up","share_down","prefer_main","prefer_extra","share_half","more_a","more_b","more_c","more_d","less_a","less_b","less_c","less_d","prefer_a","prefer_b","prefer_c","prefer_d":
			if not selected:
				return
			var before := ship.snapshot()
			if ship.adjust(selected,code):
				_remember(before)
				changed()
			else:
				tell("Disconnect the line on that jack before changing its direction.")
		"split_a","split_b","split_c","split_d","outlet_a","outlet_b","outlet_c","outlet_d",\
		"source_priority","source_manual","source_a","source_b","source_c","source_d",\
		"mode_limits","mode_priority","mode_shares","rank_a","rank_b","rank_c","rank_d","weight_a","weight_b","weight_c","weight_d":
			if selected:
				var before := ship.snapshot()
				if ship.adjust(selected,code):
					_remember(before)
					changed()
		"fill","empty","down","up","toggle","service","guard","limit_a","limit_b","limit_c","limit_d","isolate_a","isolate_b","isolate_c","isolate_d":
			if not selected:
				return
			if code=="toggle" and ship.parts[selected].kind=="chamber":
				_operate_chamber(selected)
				return
			cancel(false)
			var before := ship.snapshot()
			if ship.adjust(selected,code):
				_remember(before)
				changed()
			else:
				tell("Wait for the overhaul to finish." if ship.parts[selected].service>0 else "Let the unit cool below 58 °C before reset.")


func pointer_down(pos: Vector2,additive := false) -> void:
	point(pos)
	var code := button_at(pos)
	if code:
		var chosen_space := mount
		action(code)
		if code.begins_with("fit_") or code in ["move","copy"]:
			start = pos
			rack_origin = chosen_space if code!="copy" else Vector2.ZERO
		return
	if modal or not in_drawing(pos):
		return
	if hand and expanded():
		pan_from = pos
		return
	selected_tray = -1
	selected_mount = {}
	if tool=="lay_tray":
		_place_tray(pos)
	elif can_select() and _selection_down(pos,additive):
		return
	elif layer=="rooms":
		_room_click(pos)
	elif draft:
		_draft_click(pos)
	elif layer=="trays" and not tool and section_at(pos):
		var area := section_at(pos)
		inspect_section(area)
		if area.has("a") and plan_rect.has_point(pos):
			_select_support(pos,area)
	elif not tool and line_hover:
		var shared := overlapping_tray()
		if shared:
			inspect_section(shared)
			_select_support(pos,shared)
		else:
			start_route(line_hover.id,line_hover.port)
	elif moving():
		_place(additive)
	elif tool in Ship.PORTS:
		if occupied and on_socket():
			selected = hover
			_begin_link(Sockets.service(hover_key),hover_key)
		else:
			_join()
	elif not tool and on_socket():
		selected = hover
		var key := hover_key
		_begin_link(Sockets.service(key),key)
		show_deck(ship.service_deck(selected))
		start = pos
	elif tool=="cut":
		var hole := opening(pos)
		var problem := ship.cut_problem(hole,true)
		if problem:
			tell(problem)
			return
		checkpoint()
		var sealing := hole in ship.cuts
		ship.cut(Vector2(hole.x,hole.y),hole.z)
		changed("Passage sealed. Automatic lines rerouted." if sealing else "Hatch installed. A 2 × 2 m square is reserved on both decks.")
	else:
		timer = 0
		mount = pos if open_span.has_area() else Vector2.ZERO
		cooling_page = 0
		selected = hover
		if selected:
			show_deck(ship.parts[selected].row)
		elif mount!=Vector2.ZERO and side_rect.has_point(pos):
			for row in 5:
				if absf(Hull.DECK_Y[row]-side_coords(pos).y)<28:
					deck = row
		pending = hover
		start = pos


func pointer_up(pos: Vector2) -> void:
	# After Shift+click, wait for motion before previewing another unit on top.
	if not (copy_from and pos==pointer and not start.is_finite()):
		point(pos)
	if pan_from.is_finite():
		pan_from = Vector2.INF
		point(pos)
		return
	if marquee:
		_box_release()
	elif carrying:
		if carrying.drag:
			_commit_group()
	elif draft:
		draft.release_span()
		draft.release_bend()
		preview = draft.model
	elif tool=="lay_tray" and start.is_finite() and start.distance_to(pos)>6:
		_place_tray(pos)
	elif tool in Ship.PORTS and start.is_finite() and start.distance_to(pos)>5:
		_join()
	elif moving() and rack_origin!=Vector2.ZERO and start.distance_to(pos)<=5:
		var place := placement(tool,rack_origin)
		if place.get("ok",false) and place.row<5 and (plan_rect.has_point(rack_origin) or absf(Hull.DECK_Y[place.row]-side_coords(rack_origin).y)<=27):
			point(rack_origin)
			_place()
		else:
			tell("Aim at a grid point or press Shift+S for free placement." if grid_snap else "That unit needs a longer clear span. Try another mounting.")
		point(pos)
	elif moving() and start.is_finite() and pos.distance_to(start)>5 and not modal and (dragging or in_drawing(pos)):
		_place()
	pending = 0
	rack_origin = Vector2.ZERO
	start = Vector2.INF


func _scroll_deck(at: Vector2,steps: float) -> void:
	# High-resolution wheels and two-finger scrolling send partial steps.
	var now := Time.get_ticks_msec()
	if now-last_scroll_ms>250 or deck_scroll*steps<0:
		deck_scroll = 0.0
	last_scroll_ms = now
	deck_scroll += steps
	if absf(deck_scroll)>=1.0:
		pointer = at
		show_deck(deck+(1 if deck_scroll>0 else -1),true)
		deck_scroll = 0.0


func _camera_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.keycode in PAN_KEYS:
		if not event.pressed:
			pan_keys.erase(event.keycode)
		elif not (event.echo or modal or event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			if event.shift_pressed:
				return false # Shift+S and Shift+D are editing shortcuts.
			if _can_pan():
				pan_keys[event.keycode] = true
		return true
	if event is InputEventMouseButton:
		# Capture the whole drag, even if Ctrl comes up before the button.
		if pan_from.is_finite():
			if not event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
				pointer_up(event.position)
			return true
		if event.pressed and (event.button_index==MOUSE_BUTTON_MIDDLE or (event.button_index==MOUSE_BUTTON_LEFT and event.ctrl_pressed)):
			if _can_pan() and plan_rect.has_point(event.position) and not button_at(event.position):
				pointer = event.position
				pan_from = event.position
				return true
	if not _can_pan():
		return false
	if event is InputEventMouseButton:
		if not event.pressed or event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			return false
		var up: bool = event.button_index==MOUSE_BUTTON_WHEEL_UP
		if event.ctrl_pressed and in_drawing(event.position):
			_scroll_deck(event.position,(-1 if up else 1)*(event.factor if event.factor else 1.0))
			return true
		if layer=="trays" and not tool and Rect2(1092,134,348,630).has_point(event.position):
			action("tray_prev" if up else "tray_next")
			return true
		if plan_rect.has_point(event.position):
			zoom_plan(1.25 if up else 0.8,event.position)
			point(event.position)
			return true
	if event is InputEventMagnifyGesture and plan_rect.has_point(event.position):
		zoom_plan(event.factor,event.position)
		point(event.position)
		return true
	if event is InputEventPanGesture and event.ctrl_pressed and in_drawing(event.position):
		_scroll_deck(event.position,event.delta.y/3.0)
		return true
	if event is InputEventPanGesture and layer=="trays" and not tool and Rect2(1092,134,348,630).has_point(event.position):
		if event.delta.y!=0:
			action("tray_prev" if event.delta.y<0 else "tray_next")
		return true
	if event is InputEventPanGesture and plan_rect.has_point(event.position):
		_pan_plan(event.delta*20.0)
		point(event.position)
		return true
	return false


func _input(event: InputEvent) -> void:
	if _camera_input(event):
		return
	if event is InputEventMouseMotion:
		point(event.position)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				pointer_down(event.position,event.shift_pressed)
			else:
				pointer_up(event.position)
		elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			if modal:
				action("close")
			elif carrying:
				action("group_cancel")
			elif layer=="rooms":
				action("cancel")
			elif tool=="lay_tray" and tray_anchor.is_finite():
				_lift_tray()
			elif draft and draft.gap:
				action("back")
			elif link_nodes:
				action("link_back")
			else:
				cancel(tool=="")
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F11:
			var window := get_window()
			window.mode = Window.MODE_WINDOWED if window.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		elif not modal and tool=="lay_tray" and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE]:
			cancel()
		elif not modal and not draft and layer=="trays" and not tool and not selected and event.keycode==KEY_L:
			action("lay_tray")
		elif draft and draft.gap and event.keycode in [KEY_ESCAPE,KEY_BACKSPACE]:
			action("restore_section" if event.keycode==KEY_ESCAPE else "back")
		elif draft and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
			action("install")
		elif not modal and event.keycode==KEY_G and routing_grid():
			action("route_grid")
		elif event.shift_pressed and event.keycode==KEY_S:
			action("grid_snap")
		elif draft and event.shift_pressed and event.keycode==KEY_D:
			action("diagonal")
		elif not modal and tool in Ship.PORTS and event.keycode==KEY_BACKSPACE:
			action("link_back")
		elif event.keycode==KEY_P and not event.ctrl_pressed and (draft or tool in Ship.PORTS):
			action("prefer_trays")
		elif draft and event.keycode==KEY_N and not event.ctrl_pressed:
			action("add_node")
		elif event.keycode==KEY_ESCAPE:
			if modal:
				action("close")
			elif carrying:
				action("group_cancel")
			elif layer=="rooms" and room_tool!="inspect":
				action("cancel")
			elif tool or selecting() or marquee or hand or branch_rack:
				cancel(tool=="")
			else:
				# Leave the service overlay without changing deck or camera.
				cancel()
				action("ship")
				point(pointer)
		elif event.ctrl_pressed and event.keycode==KEY_Z:
			action("redo" if event.shift_pressed else "undo")
		elif event.keycode==KEY_E and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			action("copy")
		elif not modal and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			show_deck(deck+(1 if event.keycode==KEY_PAGEDOWN else -1))
		else:
			var keys := {KEY_M:"missions",KEY_G:"group_box",KEY_SPACE:"pause",KEY_R:"rack",KEY_TAB:"names",KEY_C:"cut",KEY_F:"view_focus",
				KEY_1:"ship",KEY_2:"feed",KEY_3:"loop",KEY_4:"trim",KEY_T:"trial",
				KEY_5:"reactor",KEY_6:"trays",KEY_7:"rooms",KEY_8:"fuel",KEY_9:"heat",KEY_H:"heat",KEY_Q:"turn_back" if event.shift_pressed else "turn",KEY_B:"branches",KEY_L:"link",KEY_J:"help",KEY_DELETE:"remove"}
			if keys.has(event.keycode):
				action(keys[event.keycode])


func trial() -> Dictionary:
	if ship.links_dirty:
		ship.solve()
	if ship.conflicts:
		return {}
	# Keep the real ship untouched, including its current temperatures.
	var bench := Ship.new(false)
	bench.restore(ship.snapshot())
	bench.fuel_used_kg = 0.0
	var result := {"initial":bench.thrust,"mean":0.0,"minimum":bench.thrust,
		"peak":Ship.AMBIENT,"hot_id":0,"air":bench.air,"support":bench.breathing,"energy":0.0,"loss":0.0,
		"trim":1.0,"first_trip":"","curve":[],"freight":bench.freight,"crew":bench.crew,
		"order":bench.order,"mass":bench.mass}
	if mission=="rescue":
		result.breach = ship.isolation_test(Missions.BREACH_DECK,Missions.BREACH_X)
	for i in 600:
		# Sample the same side of each tick as the fuel meter, including
		# the final tick of a start or a load that is about to trip.
		result.energy += bench.draw*Ship.STEP/3600.0
		bench.advance(Ship.STEP)
		result.support = minf(result.support,bench.breathing)
		result.mean += bench.thrust/600
		result.minimum = minf(bench.thrust,result.minimum)
		result.trim = minf(bench.balance,result.trim)
		result.loss += bench.loss/600.0
		result.air = minf(result.air,bench.air)
		var hot := bench.hottest
		var t: float = bench.parts[hot].temp if hot else Ship.AMBIENT
		if hot and t>=result.peak:
			result.peak = t
			result.hot_id = hot
		if (bench.warning.contains("tripped") or bench.warning.begins_with("Power panel")) and not result.first_trip:
			result.first_trip = "%.1fs    %s" % [(i+1)*Ship.STEP,bench.warning]
		bench.warning = ""
		if i%10==9:
			result.curve.append(Vector2(bench.thrust,t))
	result.fuel_kg = bench.fuel_used_kg
	return result
