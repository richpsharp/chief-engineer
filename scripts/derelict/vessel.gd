extends Node2D
## Local interactions and persistent shift state. Only committed actions
## are saved. Walking away never half-installs a component.
const Refit = preload("res://scripts/derelict/refit.gd")
const Plant = preload("res://scripts/derelict/plant.gd")
const Room = preload("res://scripts/derelict/room.gd")
const Section = preload("res://scripts/derelict/section.gd")
const Sound = preload("res://scripts/derelict/sound.gd")
const SITES = Room.SITES
const VIEW := Rect2(0,78,1440,774)
const MID := Vector2(720,465)
const FIT := 3.0
const WORK := {"lid":0.8,"wash":2.1,"swap":2.5,"basket":0.9,"probe":0.65,
	"open":0.62,"close":0.62,"half":0.62,"kit":0.55}
const PORTS := ["drive","valve","pot","pump","cooler"]
var plant := Plant.new()
var room := Room.new()
var section := Section.new()
var overview := true
var remote := ""
var sound := Sound.new()
var zoom := FIT
var focus := Room.SIZE/2
var fast := false
var silent := false
var journal := false
var history := false
var confirm := false
var show_names := false
var notice := ""
var notice_time := 0.0
var job := ""
var buttons := {}
var panel := Rect2()
var save_path := "user://morrow_shift_v1.sav"
var save_timer := 0.0
var save_failed := false
var log_page := 0
var new_shift := true
var arrival := false
var drag_start := Vector2.INF


func _ready() -> void:
	room.plant = plant
	add_child(room)
	room.z_index = -1
	add_child(sound)
	section.plant = plant
	section.room = room
	section.z_index = -1
	add_child(section)
	_set_overview(true)
	if not save_path.is_empty() and FileAccess.file_exists(save_path):
		if load_shift():
			new_shift = false
			tell("Shift resumed. " + plant.location() + ".")
		else:
			save_failed = true
			tell("Could not read the old shift. Saving suspended until a fresh start.")
	_camera(1)
	room.refresh(0)


func save_shift() -> bool:
	if save_path.is_empty() or save_failed:
		return false
	var f := FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if f:
		f.store_var({"plant":plant.snapshot(),"boots":room.person.position,
				"silent":silent,"thermal":room.thermal})
		f.flush()
		var ok := f.get_error() == OK
		f.close()
		if ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path+".tmp"),
				ProjectSettings.globalize_path(save_path)) == OK:
			save_timer = 0
			return true
	save_failed = true
	tell("Unable to save this shift. Changes will last for this session.")
	return false


func load_shift() -> bool:
	var f := FileAccess.open(save_path,FileAccess.READ)
	if not f:
		return false
	var data = f.get_var(false)
	f.close()
	if not data is Dictionary or not data.get("plant") is Dictionary or not data.get("boots") is Vector2:
		return false
	if not plant.restore(data.plant):
		return false
	room.person.position = room.person.reachable(data.boots)
	room.person.stop()
	silent = bool(data.get("silent",false))
	room.thermal = plant.kit and bool(data.get("thermal",false))
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save_shift()


func _fresh() -> void:
	plant = Plant.new()
	room.plant = plant
	section.plant = plant
	section.overlay = "general"
	section.editing = false
	_set_overview(true)
	room.thermal = false
	room.person.position = Vector2(146,164)
	cancel()
	fit()
	confirm = false
	journal = false
	notice_time = 0
	save_failed = false
	new_shift = true
	fast = false
	save_shift()


func tell(text: String) -> void:
	notice = text
	notice_time = 5.0


func fit() -> void:
	zoom = FIT
	focus = Room.SIZE/2
	section.reset_view()


func _set_overview(value: bool) -> void:
	overview = value
	remote = ""
	section.visible = overview
	room.visible = not overview
	room.hover = ""
	section.hover = ""
	panel = Rect2()
	fit()


func current_site() -> String:
	return remote if remote else room.selected


func _camera(delta: float) -> void:
	var extent := VIEW.size/(2*zoom)
	focus = focus.clamp(extent,Room.SIZE-extent)
	var ease := 1-exp(-16*delta)
	room.scale = room.scale.lerp(Vector2.ONE*zoom,ease)
	room.position = room.position.lerp(MID-focus*zoom,ease)


func _process(delta: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	room.hover = ""
	if not journal and not arrival:
		notice_time -= delta
		var steer := Vector2(int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
				int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))).normalized()
		advance(minf(delta,0.25),Vector2.ZERO if section.editing else steer)
		_camera(delta)
		room.refresh(delta)
		section.hover = ""
		section.selected = current_site()
		section.reveal = show_names
		if overview:
			section.update_view(delta)
			section.pointer = section.to_local(mouse)
		if VIEW.has_point(mouse) and not panel.has_point(mouse) and not _over_button(mouse):
			if overview:
				if not section.editing and mouse.y >= 146 and mouse.y < 756:
					section.hover = section.station(section.to_local(mouse))
			else:
				room.hover = room.site_at(room.to_local(mouse))
		save_timer += delta
		if save_timer > 3:
			save_shift()
	sound.mix(plant,silent or journal or arrival,room.person.position.x)
	room.person.footfall.volume_db = -80 if silent else -38
	var clickable := room.hover != "" or section.hover != "" or _over_button(mouse)
	if section.editing and not journal:
		clickable = clickable or plant.layout.bay_at(section.pointer)!="" or plant.layout.plate_at(section.pointer)!=Vector2.ZERO
		clickable = clickable or (not plant.layout.installed() and section.station(section.pointer)=="spare")
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if clickable else Input.CURSOR_ARROW)
	queue_redraw()


func _over_button(point: Vector2) -> bool:
	for rect in buttons.values():
		if rect.has_point(point):
			return true
	return false


func advance(dt: float, steer := Vector2.ZERO) -> void:
	var person := room.person
	if steer != Vector2.ZERO:
		remote = ""
		cancel_work()
		new_shift = false
	room.move(dt,steer)
	if zoom > FIT and (steer != Vector2.ZERO or room.target):
		var pos := person.position
		var padding := Vector2(410,194)/zoom
		focus = focus.clamp(pos-padding,pos+padding)
	if job:
		person.work = minf(1,person.work+dt/WORK[job])
		if person.work >= 1:
			var action := job
			cancel_work()
			_commit(action)
	plant.step(dt*(4 if fast else 1))
	if plant.event:
		tell(plant.event)
		if plant.arrived():
			arrival = true
			section.editing = false
			_set_overview(true)
			fit()
		fast = false
		plant.event = ""
		save_shift()


func cancel_work() -> void:
	job = ""
	room.person.work = 0
	room.person.busy = false


func cancel() -> void:
	remote = ""
	cancel_work()
	room.selected = ""
	room.target = ""
	room.person.stop()


func visit(site: String) -> void:
	remote = ""
	cancel_work()
	new_shift = false
	notice_time = 0
	if site not in SITES:
		cancel()
		remote = site
		return
	room.visit(site)
	if zoom > FIT:
		focus = (room.aim(site)+Vector2(Room.SITES[site][1]))/2


func _commit(action: String) -> void:
	tell(plant.operate(action,room.selected))
	save_shift()


func actions(site: String) -> Array:
	var list := []
	match site:
		"desk","bridge":
			list = [["stop","Stop"],["slow","Ahead slow"],["cruise","Cruise"],["full","Full"]]
			if not plant.off_dock and not plant.arrived():
				list.append(["leave","Cast off for Kite Yard"])
		"board":
			for i in 3:
				list.append(["feed%d" % i,("Isolate " if plant.feeds[i] else "Energize ")+Plant.FEEDS[i].to_lower()])
		"valve":
			list = [["close","Shut"],["half","Half turn"],["open","Open fully"]]
		"drive":
			if plant.trip:
				list.append(["reset","Reset cutout"])
			list.append(["stop","Local stop"])
		"pot":
			list.append(["lid","Refit lid" if plant.lid else "Undo lid"])
			if plant.lid:
				list.append(["basket","Lift basket" if plant.basket else "Fit basket"])
		"bench":
			if not plant.kit:
				list.append(["kit","Take gauge kit"])
			else:
				list.append(["thermal","Thermal view"])
			if not plant.basket:
				list.append(["wash","Flush basket"])
		"pump":
			list.append(["swap","Refit original motor" if plant.motor else "Swap with spare"])
		"cooler":
			list.append(["nav_radiator","Trace to fins"])
		"spare":
			list.append(["visit_pump","Go to pump"])
			list.append(["refit","Refit ship"])
		"radio","berth":
			list.append(["journal","Read log"])
			if site=="berth":
				list.append(["lights","Toggle lights"])
		"chart","lock","winch":
			list.append(["nav_bridge","Bridge controls"])
			if not plant.off_dock and not plant.arrived():
				list.append(["leave","Release lines"])
		"aux":
			list.append(["bus","Disconnect bus" if plant.main_bus else "Connect bus"])
			list.append(["nav_board","Go to breakers"])
		"air":
			list.append(["nav_berth",section.title("berth")])
		"return","radiator":
			list.append(["fins","Stow fins" if plant.radiator else "Deploy fins"])
			list.append(["nav_cooler","Visit exchanger"])
		"water":
			list.append(["nav_return","Coolant header"])
		"hold":
			list.append(["nav_spare","Inspect salvage"])
			list.append(["nav_bench","Visit workbench"])
	if site in Refit.BAYS:
		list.push_front(["refit","Refit ship"])
	if site in PORTS and plant.kit:
		list.append(["probe","Unclip gauge" if plant.probe == site else "Clip on gauge"])
	return list


func _toggle_refit() -> void:
	if not overview:
		_set_overview(true)
	cancel()
	section.editing = not section.editing
	section.carry = -1
	section.cutting = false
	section.hover = ""
	drag_start = Vector2.INF
	notice_time = 0
	new_shift = false
	panel = Rect2()
	if section.editing:
		section.overlay = "general"
		fit()


func _commit_refit(note: String) -> void:
	plant.refitted(note)
	section.carry = -1
	tell(note)
	save_shift()


func _unload(index: int) -> void:
	if index<0 or plant.layout.positions[index]==Vector2.ZERO:
		return
	if index!=Refit.GEN and plant.off_dock:
		tell("No quay alongside. Move gear between decks while under way.")
		return
	plant.layout.positions[index] = Vector2.ZERO
	if index==Refit.GEN:
		_commit_refit("Generator dismantled. Motor returned to the cradle.")
	else:
		_commit_refit(Refit.NAME[Refit.KIND[index]]+" stowed ashore.")


func _refit_tool(id: String) -> void:
	notice_time = 0
	var layout := plant.layout
	if id=="unload":
		_unload(section.carry)
		return
	section.cutting = id=="cut"
	section.carry = -1
	match id:
		"generator":
			section.carry = Refit.GEN
		"cargo","tank","bunk":
			if plant.off_dock:
				tell("The quay stores are out of reach.")
			else:
				section.carry = layout.from_dock(id)
				if section.carry<0:
					tell("None ashore. Select one on the ship to move it.")
		"bus":
			_commit("bus")


func _refit_click(point: Vector2) -> void:
	var p := section.to_local(point)
	var layout := plant.layout
	notice_time = 0
	if section.cutting:
		var cut := layout.plate_at(p)
		if cut==Vector2.ZERO:
			tell("Choose a highlighted plate along the floor or ceiling.")
		elif cut in layout.cuts:
			layout.cuts.erase(cut)
			_commit_refit("Deck opening patched. Cable route checked.")
		else:
			layout.cuts.append(cut)
			_commit_refit("Deck opened. A heavy lead can pass through here.")
		return
	if section.carry<0:
		if section.station(p)=="spare" and not layout.installed():
			section.carry = Refit.GEN
			return
		section.carry = layout.item_at(p)
		if section.carry<0:
			tell("Select a crate, bunk pair or tank in an outlined room.")
		return
	var i := section.carry
	var destination := layout.placement(i,p)
	if destination==Vector2.ZERO:
		tell("No clear space there. Move something or offload it at the quay.")
		return
	layout.positions[i] = destination
	var bay := layout.room_for(i)
	_commit_refit("%s fitted on deck 0%d.  /  %s" % [Refit.NAME[Refit.KIND[i]],
		Section.ZONES[bay][1]+1,layout.title(bay)])


func press(id: String) -> void:
	if id=="dismiss" and journal:
		journal = false
		confirm = false
		return
	if id=="dismiss" and section.editing:
		if section.carry>=0 or section.cutting:
			_refit_tool("move")
		else:
			_toggle_refit()
		return
	if id == "dismiss":
		notice_time = 0
		arrival = false
		journal = false
		confirm = false
		cancel()
		return
	if arrival:
		return
	if id == "journal":
		journal = not journal
		history = false
		confirm = false
		return
	if journal:
		match id:
			"papers": history = false
			"history":
				history = true
				log_page = 0
			"page": log_page = (log_page+1)%maxi(1,ceili(plant.entries.size()/8.0))
			"new":
				if confirm:
					_fresh()
				else:
					confirm = true
		return
	if id=="refit":
		_toggle_refit()
		return
	if section.editing and id not in ["fit","speed","sound","names"] and not id.begins_with("level_"):
		if id in ["move","cut","cargo","tank","bunk","unload","bus","generator"]:
			_refit_tool(id)
		return
	if id.begins_with("nav_"):
		var destination := id.trim_prefix("nav_")
		if destination not in SITES and not overview:
			_set_overview(true)
		visit(destination)
		if overview:
			section.reset_view()
		return
	if id.begins_with("level_"):
		var index := id.right(1).to_int()
		if current_site() and Section.ZONES[current_site()][1] != index and not job:
			cancel()
		section.frame_deck(index)
		return
	match id:
		"view": _set_overview(not overview)
		"general","coolant","power": section.overlay = id
		"sample":
			if plant.probe:
				var reading: String = "%s   ΔP %s   /   %s   /   %.1f °C" % [
					SITES[plant.probe][3],plant.gauge(),Plant.ORDER_NAMES[plant.order],plant.temp]
				plant.record(reading)
				tell("Reading saved to the shift log.")
				save_shift()
		"sound":
			silent = not silent
			save_shift()
		"speed": fast = not fast
		"names": show_names = not show_names
		"fit": fit()
		"helm":
			if overview:
				section.reset_view()
			visit("desk")
		"visit_pump": visit("pump")
		"thermal":
			if plant.kit:
				room.thermal = not room.thermal
				save_shift()
			else:
				tell("The thermal viewer is in the workbench kit.")
		_:
			if job or not current_site():
				return
			var valid := false
			for item in actions(current_site()):
				if item[0] == id:
					valid = true
			if not valid:
				return
			var reason := plant.problem(id)
			if reason:
				tell(reason)
			elif WORK.has(id):
				job = id
				room.person.busy = id in ["wash","swap"]
			else:
				_commit(id)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var shortcuts := {KEY_ESCAPE:"dismiss",KEY_J:"journal",KEY_TAB:"names",KEY_T:"thermal",
			KEY_SPACE:"speed",KEY_M:"sound",KEY_H:"helm",KEY_F:"fit",KEY_E:"view",KEY_R:"refit"}
		if overview and event.keycode >= KEY_1 and event.keycode <= KEY_5:
			press("level_%d" % (event.keycode-KEY_1))
		if shortcuts.has(event.keycode):
			press(shortcuts[event.keycode])
	if journal or arrival:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			click(event.position)
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		if overview:
			section.pan -= event.relative/section.magnification
		else:
			focus -= event.relative/zoom
	if not event is InputEventMouseButton:
		return
	if section.editing and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_start = event.position
		else:
			if section.carry>=0 and drag_start.is_finite() and drag_start.distance_to(event.position)>4:
				if not _over_button(event.position) or buttons.get("unload",Rect2()).has_point(event.position):
					click(event.position)
			drag_start = Vector2.INF
	if not event.pressed:
		return
	if section.editing and event.button_index==MOUSE_BUTTON_RIGHT:
		var item := plant.layout.item_at(section.to_local(event.position))
		if section.carry<0 and not section.cutting and item>=0 and event.position.y>146 and event.position.y<744:
			_unload(item)
		else:
			press("dismiss")
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT: click(event.position)
		MOUSE_BUTTON_RIGHT: press("dismiss")
		MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
			if overview:
				section.zoom_at(event.position,1.2 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.2)
				return
			var before := zoom
			zoom = clampf(zoom*(1.19 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1/1.19),FIT,7.0)
			focus += (event.position-MID)*(1/before-1/zoom)
			if zoom <= FIT:
				fit()


func click(p: Vector2) -> void:
	for id in buttons:
		if buttons[id].has_point(p):
			press(id)
			return
	if journal or arrival or panel.has_point(p) or not VIEW.has_point(p):
		return
	if overview:
		if p.y < 146 or p.y >= 756:
			return
		if section.editing:
			if p.y<744:
				_refit_click(p)
			return
		var chosen := section.station(section.to_local(p))
		if chosen:
			visit(chosen)
		else:
			cancel()
		return
	var point := room.to_local(p)
	var site := room.site_at(point)
	if site:
		visit(site)
	else:
		cancel_work()
		new_shift = false
		notice_time = 0
		room.walk(point)
