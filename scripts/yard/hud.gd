extends "res://scripts/yard/yard.gd"
const INK := Color("091520")
const PANEL := Color("102330")
const FACE := Color("192f3f")
const EDGE := Color("355667")
const MUTED := Color("9bb5c3")
const TEXT := Color("eeeadd")
const MINT := Color("73e6cf")
const GOLD := Color("ffc16c")
const RED := Color("ff8466")
const RATING := {"aux":"24 kW","tank":"900 kg","drive":"18 kN","jet":"5.6 kN","pump":"38 kW","fins":"14 / 37 kW",
	"helm":"5 kW","air":"6 people","bunk":"2 berths","cargo":"4.6 t load"}


const MissionArt = preload("res://scripts/yard/mission_art.gd")
const Cooling = preload("res://scripts/yard/cooling.gd")
const ComponentGuide = preload("res://scripts/yard/component_guide.gd")
const JOB_COLORS := [MINT,GOLD,Color("c3abff"),Color("ff9473")]
var postcards := {}


func _mission_list() -> void:
	var i := 0
	for key in Missions.JOBS:
		var job: Dictionary = Missions.JOBS[key]
		var tint: Color = JOB_COLORS[i]
		var y := 176+i*139
		var rect := Rect2(52,y,434,126)
		var hot := rect.has_point(pointer)
		var pick: bool = key==offered
		buttons["offer_"+key] = rect
		box(rect,FACE if hot else (PANEL.lerp(tint,0.08) if pick else PANEL),tint if pick or hot else EDGE)
		if pick:
			box(Rect2(52,y,5,126),tint)
		label(76,y+30,"0%d    /    %s" % [i+1,job.type],13,tint)
		if mission==key:
			label(405,y+30,"ACTIVE",13,MINT)
		label(76,y+65,job.title,24,TEXT)
		label(76,y+100,job.focus,16,MUTED)
		var payload := "%d aboard" % job.people
		if job.tonnes:
			payload = "%.0f t" % job.tonnes if key=="freight" else "%d aboard + %.0f t" % [job.people,job.tonnes]
		draw_string(ThemeDB.fallback_font,Vector2(308,y+65),payload,HORIZONTAL_ALIGNMENT_RIGHT,152,16,TEXT)
		draw_string(ThemeDB.fallback_font,Vector2(340,y+100),Missions.deadline(job),HORIZONTAL_ALIGNMENT_RIGHT,120,16,MUTED)
		i += 1
	var free := Rect2(52,742,434,96)
	var over := free.has_point(pointer)
	buttons["free_refit"] = free
	box(free,FACE if over else INK,GOLD if over else EDGE)
	label(76,783,"Free refit",21,GOLD if over else TEXT)
	label(76,812,"Keep the ship and work without a contract.",15,MUTED,383)
	label(439,783,"→",23,GOLD if over else MUTED)


func _check_mark(x: int,y: int,ok) -> void:
	if ok==null:
		draw_arc(Vector2(x,y),5,0,TAU,16,MUTED,1.5,true)
	elif ok:
		draw_polyline(PackedVector2Array([Vector2(x-6,y),Vector2(x-2,y+4),Vector2(x+6,y-5)]),MINT,2.3,true)
	else:
		draw_line(Vector2(x-5,y),Vector2(x+5,y),GOLD,2.3)


# Both traces use the same axes. Distance is the horizontal coordinate,
# so the ship's velocity follows a square root on either side of the flip.
func _flight_profile(job: Dictionary,mass: float,thrust: float,tested: bool,mouse: Vector2) -> void:
	var chart := Rect2(1036,547,314,96)
	var required := Missions.required_thrust(job,mass)
	var target: float = Missions.flight_at(job.km,mass,required,0.5).speed
	var flight := Missions.flight_at(job.km,mass,thrust,0.5)
	var peak: float = flight.get("speed",0.0)
	var ceiling := ceilf(maxf(peak,target)/10.0)*10
	var ink := MINT if peak>=target else GOLD
	var mid := chart.get_center().x
	var bottom := chart.end.y
	box(Rect2(983,475,1,225),EDGE)
	label(1003,491,"SPEED   /   km/s",14,TEXT)
	draw_line(Vector2(1149,486),Vector2(1172,486),ink,2.5)
	label(1180,491,"Trial" if tested else "Fit",14,ink)
	draw_dashed_line(Vector2(1231,486),Vector2(1256,486),MUTED,2,5)
	label(1264,491,"On time",14,MUTED)
	if flight:
		box(Rect2(1036,505,156,24),Color(MINT,0.1))
		box(Rect2(1194,505,156,24),Color(GOLD,0.1))
		label(1050,522,"Burn   +%.2f kN" % thrust,14,MINT,138)
		label(1207,522,"Brake   −%.2f kN" % thrust,14,GOLD,139)
	else:
		label(1036,522,"Clear conflicts to estimate." if ship.conflicts else ("No sustained thrust" if tested else "No forward thrust"),15,GOLD)
	box(chart,INK)
	for i in 3:
		var y := bottom-i*chart.size.y/2.0
		draw_line(Vector2(chart.position.x,y),Vector2(chart.end.x,y),EDGE,1.0)
		draw_string(ThemeDB.fallback_font,Vector2(994,y+5),"%.0f" % (ceiling*i/2),HORIZONTAL_ALIGNMENT_RIGHT,34,13,MUTED)
	draw_dashed_line(Vector2(mid,530),Vector2(mid,bottom),MUTED,1.0,4)
	var trace := PackedVector2Array()
	var limit := PackedVector2Array()
	for i in 81:
		var f := i/80.0
		var x := chart.position.x+chart.size.x*f
		var height := chart.size.y*Missions.speed_fraction(f)/ceiling
		trace.append(Vector2(x,bottom-peak*height))
		limit.append(Vector2(x,bottom-target*height))
	if flight:
		draw_polyline(trace,ink,2.5,true)
	for i in range(0,80,2):
		draw_line(limit[i],limit[i+1],MUTED,1.6,true)
	label(1036,662,"0",13,MUTED)
	label(mid-45,662,"Reverse thrust",13,MUTED)
	draw_string(ThemeDB.fallback_font,Vector2(1245,662),Missions.distance(job.km),HORIZONTAL_ALIGNMENT_RIGHT,107,13,MUTED)
	if not flight:
		label(1003,693,"Need %.2f kN at %.1f t to arrive on time." % [required,mass],14,TEXT,350)
		return
	var inspect := chart.grow(5).has_point(mouse)
	var f := clampf((mouse.x-chart.position.x)/chart.size.x,0,1) if inspect else 0.5
	var point := Missions.flight_at(job.km,mass,thrust,f)
	var at := Vector2(chart.position.x+f*chart.size.x,bottom-chart.size.y*point.speed/ceiling)
	if inspect:
		draw_line(Vector2(at.x,chart.position.y),Vector2(at.x,bottom),TEXT,1)
	draw_circle(at,5,INK)
	draw_circle(at,3.6,ink)
	var stamp := Missions.duration(Missions.travel_hours(point.seconds))
	var detail := "%s    •    %.2f km/s    •    %.2fM km" % [stamp,point.speed,job.km*f/1e6]
	label(1003,693,detail if inspect else "Peak    "+detail,15,TEXT,352)


func _mission_board() -> void:
	box(Rect2(0,0,1440,900),INK)
	for i in 3:
		draw_line(Vector2(55+i*9,58),Vector2(65+i*9,30),GOLD,5)
	label(102,51,"NORTH LAYUP    /    DISPATCH",16,MINT)
	label(850,51,"MR–38    MORROW     •     %.1f t gross     •     %d aboard" % [ship.mass,ship.crew],16,MUTED,370)
	button("close","Back to ship   Esc",1230,24,158,41)
	box(Rect2(52,88,1336,1),EDGE)
	label(52,142,"Choose a mission",34)
	label(512,139,"Choose a job for the ship you have. Press M to change jobs and keep your refit.",17,MUTED,876)
	_mission_list()
	var job: Dictionary = Missions.JOBS[offered]
	var color: Color = JOB_COLORS[Missions.JOBS.keys().find(offered)]
	box(Rect2(512,176,876,662),PANEL,EDGE)
	if not postcards.has(offered):
		postcards[offered] = MissionArt.sky(offered)
	draw_texture(postcards[offered],Vector2(512,176))
	draw_rect(Rect2(512,176,876,222),EDGE,false)
	label(546,222,"FROM NORTH LAYUP     →",14,color)
	label(546,272,job.destination,34,TEXT,348)
	label(546,319,"DISTANCE",13,MUTED)
	label(702,319,"TIME LIMIT",13,MUTED)
	label(546,354,Missions.distance(job.km),23,TEXT)
	label(702,354,Missions.deadline(job),23,TEXT)
	label(546,437,job.brief,17,TEXT,805)
	box(Rect2(546,459,808,1),EDGE)
	label(546,491,"DOCK REQUIREMENTS",14,color)
	label(749,491,"TARGET",14,MUTED)
	var tested := offered==mission and not qualification.is_empty()
	label(861,491,"TEST RESULT" if tested else "CURRENT FIT",14,MUTED)
	var checks := qualification if tested else Missions.check(offered,ship)
	var mass: float = last_trial.mass if tested else ship.mass
	var thrust: float = last_trial.minimum if tested else ship.thrust
	var need := Missions.required_thrust(job,mass)
	_flight_profile(job,mass,0.0 if ship.conflicts else thrust,tested,pointer)
	var y := 526
	for row in checks.rows:
		_check_mark(554,y-6,row.ok)
		label(572,y,row.title,16,TEXT,169)
		label(749,y,row.target,16,TEXT,104)
		label(861,y,row.value,16,MUTED if row.ok==null else (MINT if row.ok else GOLD),112)
		y += 29 if checks.rows.size()==7 else 33
	box(Rect2(546,716,808,1),EDGE)
	if ship.conflicts:
		label(546,752,"Resolve layout conflicts before testing    /    %d open" % ship.conflicts.size(),17,GOLD,530)
		label(546,781,"You can still choose a job and continue fitting out.",16,TEXT,530)
	elif tested:
		label(546,752,"Qualified for dispatch" if checks.passed else "Refit needed",17,MINT if checks.passed else GOLD,530)
		label(546,781,"60s minimum %.2f kN    /    Need %.2f kN at %.1f t" % [thrust,need,mass],15,MUTED,530)
	else:
		label(546,752,"Need %.2f kN at %.1f t    /    Current thrust %.2f kN" % [need,mass,thrust],17,TEXT,530)
		label(546,781,"Check mission (T) tests the ship for 60s and uses its lowest thrust.",15,MUTED,530)
	label(546,808,"Trip fuel estimate    %s    •    Hover over the graph to follow the flight." % _fuel_amount(checks.fuel_kg),15,MUTED,530)
	button("take_job","Continue refit   →" if offered==mission else "Take mission   →",1103,749,251,59,true,19)


func _mission_flight(s: Ship) -> void:
	var job: Dictionary = Missions.JOBS[mission]
	var tested := not qualification.is_empty() and not preview
	label(1113,539,job.destination,18,TEXT,192)
	label(1310,539,Missions.deadline(job),15,MUTED,110)
	# Use the board's chart and its hit coordinates at inspector scale.
	var scale_factor := 0.89
	var origin := Vector2(1100,552)-Vector2(983,475)*scale_factor
	draw_set_transform(origin,0,Vector2.ONE*scale_factor)
	_flight_profile(job,s.mass,last_trial.minimum if tested else s.thrust,tested,(pointer-origin)/scale_factor)
	draw_set_transform(Vector2.ZERO)


func box(r: Rect2,c: Color,edge := Color.TRANSPARENT) -> void:
	draw_rect(r,c)
	if edge.a:
		draw_rect(r,edge,false,1)


func label(x: float,y: float,text: String,sz := 16,c := TEXT,max_width := 1440.0) -> void:
	var f := ThemeDB.fallback_font
	while sz>12 and f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>max_width:
		sz -= 1
	draw_string(f,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,max_width,sz,c)


func button(code: String,text: String,x: int,y: int,w: int,h:=38,lit:=false,sz:=15) -> void:
	var r := Rect2(x,y,w,h)
	buttons[code] = r
	var over := r.has_point(pointer)
	var tint := GOLD if over else (MINT if lit else TEXT)
	box(r,Color("224344") if lit else (Color("2b4353") if over else FACE),tint if lit or over else EDGE)
	draw_string(ThemeDB.fallback_font,Vector2(x,y+h/2.0+sz*0.35),text,HORIZONTAL_ALIGNMENT_CENTER,w,sz,tint)


func _draw() -> void:
	buttons.clear()
	if modal=="missions":
		_mission_board()
		return
	var s: Ship = preview if preview else ship
	var goal := {}
	if mission:
		goal = _mission_instruments(s)
	else:
		_instruments(s)
	if draft:
		_service_bar()
	else:
		_toolbar()
	_views(s)
	if draft:
		_service_controls()
	elif tool=="lay_tray":
		_tray_controls()
	elif layer=="rooms":
		_room_controls()
	elif selecting():
		_group_controls(s)
	else:
		_feedback(s)
	if modal:
		buttons.clear()
		box(Rect2(0,0,1440,900),Color(INK,0.76))
		if modal=="trial":
			_report()
		else:
			_guide()
	elif goal:
		_requirement_tip(goal)
	else:
		if on_socket():
			_port_tip()
		else:
			_tray_tip(s,tray_tip(s))


func _starter_note(s: Ship,id: int) -> String:
	var b := ComponentGuide.starter(s,id)
	if b.issue:
		return b.issue
	return "Start %.2f kW needed · %.2f available" % [b.need,b.available]


func _port_tip() -> void:
	var mate := matching_port_name(hover,hover_key)
	var title := "%s %02d    /    %s" % [KIT[ship.parts[hover].kind].title,hover,port_label(hover,hover_key)]
	var line := ship.attached(hover,hover_key)
	var note := "Free    /    Pairs with "+mate
	var tint: Color = diagram.socket_color(hover_key)
	if line:
		var to: int = ship.parts[line.id][line.port] if hover==line.id else line.id
		note = "%s %02d    /    Click to split or edit" % [KIT[ship.parts[to].kind].title,to]
		if not ship.branch_kind(line.id,line.port):
			note = "%s %02d    /    Click to edit" % [KIT[ship.parts[to].kind].title,to]
	if tool in Ship.PORTS and not occupied:
		if link_key==hover_key and hover==selected:
			note = "Choose "+mate
		elif line:
			note = "In use. Cancel, then edit this line."
			tint = GOLD
		elif not connection(hover,hover_key):
			note = "Needs "+matching_port_name(selected,link_key) if link_key else "Choose a matching part"
			tint = RED
		elif preview and preview.peer(ghost,tool):
			var run: Dictionary = preview.routes[ghost][tool]
			note = "%.1f m   /   %.1f%% on this leg" % [run.length,100*run.eff]
			if tool=="fuel":
				note = "%.1f m   /   %.1f%% peak flow" % [run.length,100*preview.fuel_limit(ghost)]
		else:
			note = "No clear path"
			tint = RED
	if ship.port_at_hull(hover,hover_key):
		tint = RED
		note = "Hull blocks this port. Turn or move unit."
	var extra := ""
	var p: Dictionary = ship.parts[hover]
	if Sockets.service(hover_key)=="fuel":
		extra = "%.2f kg/h   •   %.0f%% flow limit" % [ship.parts[line.id].kg_h,100*ship.fuel_limit(line.id)] if line else "Tank → generator or injector"
	if p.kind=="pickup" and hover_key=="power_in":
		title += "  ·  Ignition"
		extra = _starter_note(preview if preview and tool=="feed" else ship,hover)
	elif p.kind=="aux" and hover_key=="power_out":
		extra = "Use a panel to share this output."
	if p.kind in Ship.BRANCHES and (Ship.controller(p.kind) or hover_key!=Sockets.base(hover_key)):
		var jack := Sockets.letter(hover_key)
		var effect := "Straight" if jack=="b" else "90° turn"
		if Sockets.owns_line(p,jack):
			effect = "%s · %.2f kW" % ["Input" if hover_key.ends_with("_in") else "Output",Ship.through_flow(p,Sockets.input_port(p,hover_key))]
			if jack in p.panel.closed:
				effect = "Isolated"
		elif Ship.controller(p.kind):
			effect = "%d%% limit" % p.panel.limits[jack]
			if jack in p.panel.closed:
				effect = "Guard tripped" if p.panel.closed[jack] else "Isolated"
				tint = RED
		extra = effect if Sockets.owns_line(p,jack) else "%s    /    %.0f%% fitting loss" % [effect,100*(1-Ship.fitting_eff(p.kind,jack))]
	var h := 75 if extra else 54
	var x := clampf(pointer.x+17,10,800)
	var y := pointer.y+23 if pointer.y+23+h<760 else pointer.y-23-h
	box(Rect2(x,y,280,h),INK,tint)
	label(x+11,y+21,title,15,tint,258)
	label(x+11,y+42,note,14,TEXT,258)
	if extra:
		label(x+11,y+63,extra,14,tint,258)


func _run_caption(s: Ship,id: int,port: String) -> String:
	var run: Dictionary = s.routes[id][port]
	var arrow := "→" if run.from_socket.ends_with("_out") else "←"
	return "%s %02d %s %s %02d" % [KIT[s.parts[id].kind].title,id,arrow,KIT[s.parts[run.to].kind].title,run.to]


func _arm_symbol(at: Vector2,arms: Array,color: Color) -> void:
	for dir in arms:
		draw_line(at,at+dir*8,color,2.5,true)


func _tray_tip(s: Ship,area: Dictionary) -> void:
	if not area:
		return
	var bridge: bool = area.has("bridge")
	var tint := GOLD if bridge else MINT
	var title := "Tray bridge" if bridge else "Separate lines"
	var rows := []
	if bridge:
		rows.append("OVER    /    Same loss as %.1f m of extra line" % Ship.ServiceSpace.bridge_equivalent(deck) if area.over else "OVER    /    Empty tray")
		rows.append_array(area.over)
		rows.append("UNDER    /    No bridge loss" if area.under else "UNDER    /    Empty tray")
		rows.append_array(area.under)
		if area.turning:
			rows.append("TURNING OR ENDING HERE")
			rows.append_array(area.turning)
	else:
		rows.append_array(area.members)
	var count := rows.size()
	var overflow := maxi(0,count-19)
	if overflow:
		count = 19
	var w := 354
	var h := 72+23*count+(21 if overflow else 0)
	var x := roundi(pointer.x+26 if pointer.x<plan_rect.end.x-w-40 else pointer.x-w-26)
	# Keep the crossing and all four approaches visible while reading.
	var y := roundi(pointer.y)+30
	if y+h>755:
		y = maxi(143,roundi(pointer.y)-h-30)
	box(Rect2(x+4,y+5,w,h),Color(INK,0.74))
	box(Rect2(x,y,w,h),INK,EDGE)
	box(Rect2(x,y,3,h),tint)
	label(x+15,y+24,title,17,tint)
	label(x+193,y+24,"D%02d   /   %s" % [deck+1,"Ceiling" if area.level else "Floor"],14,TEXT)
	var note := "%d lines    •    No connection here" % area.members.size()
	if bridge:
		note = "%d kg fitting    •    Lines stay separate" % Ship.ServiceSpace.BRIDGE_KG
	elif area.has("used"):
		note = "%d lines    •    %d/%d slots    •    Shared space only" % [area.members.size(),area.used,area.limit]
	label(x+15,y+46,note,14,MUTED,w-24)
	box(Rect2(x+15,y+56,w-29,1),EDGE)
	for i in count:
		var row = rows[i]
		var base := y+77+23*i
		if row is String:
			label(x+15,base,row,14,GOLD if i==0 else MUTED,w-25)
			continue
		var color: Color = diagram.service_color(row.port)
		var at := Vector2(x+24,base-5)
		if row.has("arms"):
			_arm_symbol(at,row.arms,color)
		else:
			draw_line(at-Vector2(8,0),at+Vector2(8,0),color,2.5,true)
		label(x+42,base,Ship.port_name(row.port).capitalize(),13,color,65)
		var names := _run_caption(s,row.id,row.port)
		label(x+112,base,names,14,TEXT,w-121)
	if overflow:
		label(x+16,y+h-10,"+%d more   /   Select the tray for the full list" % overflow,13,MUTED)


# The mission occupies the same fixed header in every editing mode. The
# inspector is free to show the current machine, tray, room or selection.
func _mission_instruments(s: Ship) -> Dictionary:
	var check := mission_check()
	box(Rect2(0,0,1440,91),INK)
	if draft:
		label(22,26,"ROUTE PREVIEW",15,MINT)
	else:
		button("missions","Missions     M    ›",19,5,158,32,false,15)
	if check.draft:
		var n := s.conflicts.size()
		label(201,27,"%d layout conflict%s    /    Time held" % [n,"s" if n!=1 else ""],16,RED)
		label(515,27,"Clear conflicts to check performance.",15,MUTED)
		if not preview:
			button("review","Review conflicts",1110,5,200,32,true)
			button("help","Log   J",1320,5,100,32)
	else:
		var peak: float = s.parts[s.hottest].temp if s.hottest else Ship.AMBIENT
		if check.measured:
			peak = last_trial.peak
		var trim := Missions.trim_percent(last_trial.trim if check.measured else s.balance)
		var metrics := [
			[192,"Min thrust" if check.measured else "Thrust","%.2f kN" % check.thrust,MINT if check.thrust>=check.required else GOLD],
			[365,"Need","%.2f kN" % check.required,TEXT],
			[501,"Bus","%.1f / %.0f kW" % [s.draw,s.capacity],GOLD if s.draw+0.1<s.demand else TEXT],
			[681,"Peak" if check.measured else "Hottest","%.1f °C" % peak,RED if peak>=Ship.GUARD_TEMP else (GOLD if peak>=WARM_TEMP else TEXT)],
			[827,"Trim","%.2f%%" % trim,GOLD if trim>2.0 else TEXT],
			[946,"Mass","%.1f t" % s.mass,TEXT]]
		for i in metrics.size():
			var metric: Array = metrics[i]
			var right: int = metrics[i+1][0] if i+1<metrics.size() else 1072
			label(metric[0],26,metric[1],14,MUTED)
			var x: float = metric[0]+8+ThemeDB.fallback_font.get_string_size(metric[1],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
			label(x,26,metric[2],16,metric[3],right-x-10)
		if draft or layer=="rooms" or tool=="lay_tray":
			label(1096,27,"Time held    /    Finish editing to test",15,GOLD,325)
		else:
			button("pause","Resume" if paused else "Pause",1072,5,90,32,paused)
			button("trial","Results   T" if check.measured else "Check mission   T",1170,5,165,32,true,15)
			button("help","Log   J",1343,5,77,32,false,14)
	var state := "Preview" if preview else "Estimate"
	var verdict := "%d unmet" % check.failed if check.failed else "Ready to test"
	if check.measured:
		state = "Tested"
		if check.passed:
			verdict = "Qualified"
	elif check.draft:
		verdict = "Draft"
	var tint := GOLD if check.failed or check.draft else MINT
	box(Rect2(0,42,1440,48),Color("102937"))
	label(20,62,Missions.JOBS[mission].title,17,TEXT,185)
	label(20,81,state+"   /   "+verdict,13,tint,185)
	var hovered := {}
	var width: float = 1218.0/check.rows.size()
	for i in check.rows.size():
		var row: Dictionary = check.rows[i]
		var x := roundi(211+i*width)
		var ink := MUTED if row.ok==null else (MINT if row.ok else GOLD)
		var cell := Rect2(x,42,width,48)
		if cell.has_point(pointer) and not modal:
			hovered = row
			box(cell,Color(ink,0.12))
		elif row.ok==false:
			box(cell,Color(GOLD,0.055))
		box(Rect2(x,49,1,34),EDGE)
		_check_mark(x+16,57,row.ok)
		label(x+30,62,row.title.to_upper(),13,ink,width-35)
		label(x+12,83,row.compact,16,ink if row.ok==false else TEXT,width-19)
	box(Rect2(0,90,1440,1),EDGE)
	return hovered


func _requirement_tip(row: Dictionary) -> void:
	var x := clampf(pointer.x-175,12,886)
	var ink := MUTED if row.ok==null else (MINT if row.ok else GOLD)
	box(Rect2(x,96,542,63),INK,ink)
	label(x+15,121,"%s     /     %s     •     Target %s" % [row.title,row.value,row.target],15,ink,510)
	label(x+15,145,row.detail,15,TEXT,510)


func _instruments(s: Ship) -> void:
	box(Rect2(0,0,1440,78),INK)
	for i in 3:
		draw_line(Vector2(22+i*9,51),Vector2(32+i*9,23),GOLD,5)
	if not draft:
		var mark := Rect2(12,9,222,58)
		buttons["missions"] = mark
		var over := mark.has_point(pointer)
		box(Rect2(56,9,178,59),FACE if over else PANEL,GOLD if over else EDGE)
		label(68,32,"MISSIONS    M     ›",15,GOLD if over else MINT)
		var caption := "Morrow    /    Free refit"
		if preview:
			caption = "Group preview" if group_offer else ("Link preview" if tool in Ship.PORTS else "Fit preview")
			if splitting:
				caption = "Split preview"
		label(68,55,caption,15,TEXT,157)
	else:
		label(68,36,"MORROW",23)
		label(68,57,"ROUTE PREVIEW",12,MINT)
	if s.conflicts:
		box(Rect2(242,15,2,47),RED)
		var n := s.conflicts.size()
		var msg := "DRAFT    /    TIME HELD" if not preview else "DRAFT PREVIEW    /    TIME HELD"
		label(266,30,msg,14,RED)
		if preview:
			label(266,56,"You can keep editing. Clear the marked conflicts before running the ship.",17,TEXT,850)
			label(1245,44,"%d conflict%s" % [n,"s" if n!=1 else ""],18,RED)
		else:
			label(266,56,"Resolve all conflicts to resume, run a trial or test isolation.",17,TEXT,761)
			button("review","Review %d conflict%s" % [n,"s" if n!=1 else ""],1081,17,234,43,false,16)
			draw_rect(buttons.review,RED,false,1.4)
			button("help","Log   J",1327,17,92,43)
		box(Rect2(0,76,1440,2),EDGE)
		return
	var peak: float = s.parts[s.hottest].temp if s.hottest else Ship.AMBIENT
	var readings := [[262,"THRUST","%+.1f kN" % s.thrust,MINT],
		[423,"BUS LOAD","%.1f / %.0f kW" % [s.draw,s.capacity],GOLD if s.draw+0.1<s.demand else TEXT],
		[625,"HOTTEST","%.1f °C" % peak,RED if peak>=Ship.GUARD_TEMP else (GOLD if peak>=WARM_TEMP else TEXT)],
		[785,"TRIM LOSS","<0.1%" if s.balance<1.0 and s.balance>0.999 else "%.1f%%" % ((1-s.balance)*100),GOLD if s.balance<0.98 else TEXT],
		[924,"CABIN AIR","%.0f%%" % s.air,RED if s.breathing<s.crew else TEXT]]
	for r in readings:
		box(Rect2(r[0]-18,18,1,42),EDGE)
		label(r[0],29,r[1],13,MUTED)
		label(r[0],56,r[2],20,r[3])
	if layer=="rooms":
		label(1068,31,"TIME HELD    /    ROOMS",13,GOLD)
		label(1068,55,"Layout edits are saved. Breaches are tests.",14,TEXT,353)
	elif tool=="lay_tray":
		label(1070,31,"TIME HELD    /    TRAYS",13,GOLD)
		label(1070,55,"Each section installs on click.",16,TEXT)
	elif draft:
		label(1070,31,"TIME HELD",13,GOLD)
		label(1070,55,"Previewing changes to the ship",16,TEXT)
	else:
		button("pause","Resume" if paused else "Pause",1055,17,103,43,paused)
		button("trial","Run 60s trial",1167,17,151,43,true,16)
		button("help","Log   J",1327,17,92,43)
	box(Rect2(0,76,1440,2),EDGE)


func _conflict_list() -> void:
	var total := ship.conflicts.size()
	var item := conflict_at(issue_index)
	label(1114,165,"LAYOUT CONFLICTS",15,RED)
	label(1281,165,"%d / %d" % [issue_index+1,total],14,MUTED,64)
	button("review_close","Hide",1352,144,65,31,false,14)
	label(1114,194,"Select a conflict to locate it on the ship.",14,MUTED,306)
	var first := clampi(issue_index-1,0,maxi(0,total-4))
	for i in range(first,mini(first+4,total)):
		var entry: Dictionary = ship.conflicts[i]
		var y := 209+58*(i-first)
		var r := Rect2(1113,y,304,53)
		var active := i==issue_index
		var hot := r.has_point(pointer)
		buttons["review_at_%d" % i] = r
		box(r,Color("392627") if active else (FACE if hot else PANEL),GOLD if hot else (RED if active else EDGE))
		box(Rect2(1113,y,4,53),RED if active else EDGE)
		label(1126,y+22,"D%02d" % (entry.row+1) if entry.row<5 else "HULL",13,RED if active else MUTED)
		label(1176,y+22,entry.why,15,TEXT,233)
		label(1176,y+42,issue_caption(ship,entry),13,MUTED,233)
	if total>1:
		var nav := 214+58*mini(total,4)
		button("review_prev","‹   Previous",1113,nav,148,33,false,14)
		button("review_next","Next   ›",1269,nav,148,33,false,14)
	var rule := 222+58*mini(total,4)+(42 if total>1 else 0)
	box(Rect2(1093,rule,347,1),EDGE)
	label(1114,rule+29,"RESOLVE",14,GOLD)
	var prompt := "Move the marked equipment to a clear spot."
	var hint := "You can also unbolt the selected part."
	if item.owner:
		prompt = "%s line   /   %s" % [Ship.port_name(item.port).capitalize(),Ship.Layout.label(ship,item.owner)]
		hint = "Edit the route or move the obstruction."
		if item.has("span"):
			hint = "Dashed red was the old run. Teal is the detour."
		elif item.why=="Port blocked":
			hint = "Clear the port, turn the part or disconnect."
	elif item.has("tray"):
		prompt = "This tray needs clearance."
		hint = "Move the obstruction or remove the tray."
	elif item.other:
		prompt = "Choose either part, even if it is hidden."
		hint = "Click a new position to move it."
	elif item.has("transit"):
		prompt = "Transit %d needs more clearance." % (item.transit+1)
		hint = "Allow space for seals around each opening."
	elif item.hole!=Vector3.ZERO:
		prompt = "The hatch needs room on both decks."
		hint = item.get("hint","Move equipment or patch the opening.")
	elif item.wall>=0:
		prompt = "Clear the wall across the full deck."
		hint = "Original bulkheads stay in place." if item.why=="Fixed bulkhead" else "Select a partition in Rooms to move it."
	label(1114,rule+56,prompt,15,TEXT,305)
	label(1114,rule+79,hint,14,MUTED,305)
	var y := rule+96
	if item.owner:
		if item.has("span"):
			var run: Dictionary = ship.routes[item.owner][item.port]
			label(1114,y+13,"%.1f → %.1f m     •     %.1f → %.1f%% transfer" % [item.old_length,run.length,100*item.old_eff,100*run.eff],14,MINT,304)
			y += 28
			button("review_detour","Accept detour",1113,y,149,40,true,14)
		else:
			button("review_detach","Disconnect",1113,y,149,40,false,14)
		if ship.peer(item.owner,item.port):
			button("review_edit","Edit route",1270,y,147,40,false,14)
		y += 49
	for id in [item.id,item.other]:
		if id:
			button("review_move" if id==item.id else "review_other","Move  "+Ship.Layout.label(ship,id),1113,y,304,40,not item.owner and id==item.id,15)
			y += 49
	if item.has("tray"):
		button("review_tray","Remove permanent tray",1113,y,304,40,false,15)
		y += 49
	if item.has("transit"):
		button("review_transit","Remove transit %d" % (item.transit+1),1113,y,304,40,false,15)
		y += 49
	if item.wall>=0 and y<719:
		button("review_wall","Inspect wall in Rooms",1113,y,304,40,false,15)
		y += 49
	if item.hole!=Vector3.ZERO:
		button("review_hatch","Patch deck opening",1113,y,304,40,false,15)
		y += 49
	if y<=662:
		box(Rect2(1113,673,304,1),EDGE)
		label(1114,704,"DRAFT SAVED LOCALLY" if not save_failed else "CHANGES IN MEMORY ONLY",13,GOLD if save_failed else MUTED)
		label(1114,729,"Keep editing in either view. Ctrl+Z undoes.",14,TEXT,304)


func _toolbar() -> void:
	var y := 95 if mission else 88
	var top := 91 if mission else 78
	box(Rect2(0,top,1440,134-top),PANEL)
	var x := 20
	for tab in [["ship","All systems",87],["reactor","Reactor",70],["feed","Power",65],["loop","Cooling",70],
			["heat","Heat  H",64],["fuel","Fuel",53],["trim","Balance",70],["trays","Trays",66],["rooms","Rooms",65]]:
		button(tab[0],tab[1],x,y,tab[2],35,layer==tab[0],14)
		if tab[0]=="trays" and ship.space.crowded:
			draw_circle(Vector2(x+tab[2]-8,y+10),3.6,RED)
		x += tab[2]+5
	button("cut","Cut / patch",676,y,89,35,tool=="cut",14)
	button("names","Labels",770,y,62,35,names,14)
	label(847,y+23,"DRIVE",13,MUTED)
	for i in 5:
		var value := i*25
		button("throttle_%d" % value,["Stop","25%","50%","75%","Full"][i],902+63*i,y,58,35,is_equal_approx(ship.order,value/100.0),14)
	button("undo","Undo",1232,y,90,35,false,14)
	button("redo","Redo",1328,y,91,35,false,14)


func _room_controls() -> void:
	box(Rect2(0,764,1440,136),INK)
	box(Rect2(0,764,1440,2),EDGE)
	var info := "Select a wall to inspect its lines. Click a compartment to simulate a hull breach."
	var detail := "A cable or pipe through a hatch holds it open, even without power. Numbered transits preserve the seal."
	var ink := TEXT
	if room_tool=="move":
		info = "Move partition    /    Click the new hatch position on this deck."
		detail = "Sealed transits and their pins follow the hatch. Right-click cancels."
	elif room_tool=="partition":
		info = "Position the hatch in the plan. Click to build a partition across this deck."
		detail = "150 kg   /   Existing lines will reroute through the hatch. Leave 3 m between walls. Right-click cancels."
	elif room_tool=="transit":
		info = "Click a solid section of wall to add a sealed passage for services."
		detail = "20 kg   /   Shift+S toggles grid snap along the wall. Click a deck hatch to fit or remove a pressure collar."
	elif room_tool=="test" or room_report:
		info = "Choose a breach in either view. Route a line through a hatch or a numbered transit to compare the result."
		detail = "The breach is simulated. Routing and wall changes are saved. Crew access is measured from each deck’s lift."
	elif wall_lines:
		var line: Dictionary = wall_lines[wall_index]
		var run: Dictionary = ship.routes[line.id][line.port]
		info = "%s    /    %.1f m    •    %.1f%% transfer    •    %s" % [_run_caption(ship,line.id,line.port),run.length,run.eff*100,"Blocks hatch" if line.door else "Sealed crossing"]
	if room_tool in ["partition","transit","move"] and plan_rect.has_point(pointer):
		var reason := room_problem(pointer)
		if reason:
			info = reason
			ink = RED
		elif room_tool=="transit":
			var w := wall_under(pointer)
			if ship.access_at(deck,plan_coords(pointer).round())!=Vector3.ZERO:
				info = "Click this hatch to fit or remove its pressure collar."
			elif w and Rooms.transit_problem(w,transit_z(pointer)):
				info = "Draft transit    /    Leave clearance between openings."
				detail = "Click to place it anyway, then use Review to resolve the conflict."
				ink = RED
		elif room_tool in ["partition","move"]:
			var pt := plan_coords(pointer).round()
			var clash := partition_problem(pt,true)
			if clash:
				info = "Draft partition    /    "+clash
				detail = "Click to place it anyway. Resolve the conflict before resuming."
				ink = RED
	elif timer>0:
		detail = notice
	if room_tool in ["test","inspect"] and plan_rect.has_point(pointer):
		var pos := plan_coords(pointer)
		var hit_wall := wall_under(pointer)
		var unit := ship.plan_hit(deck,pos)
		var hole := ship.access_at(deck,pos)
		if hit_wall:
			var where := "Partition" if not hit_wall.fixed else "Fixed bulkhead"
			var desc := "Click to inspect crossing lines."
			if absf(pos.y-hit_wall.door)<=maxf(10,10/plan_scale):
				desc = "Crew hatch. A line here prevents closure."
			else:
				for i in hit_wall.seals.size():
					if absf(pos.y-hit_wall.seals[i])<=maxf(4,9/plan_scale):
						desc = "Transit %d. Services cross without leaking air." % (i+1)
			info = where+"    /    "+desc
		elif hole!=Vector3.ZERO:
			var held: bool = hole not in ship.collars and not ship.space.passage(hole).members.is_empty()
			var message := "Blocked. Use Fit transit to add a pressure collar." if held else ("Sealed by a pressure collar." if hole in ship.collars else "Clear to close.")
			info = "Deck hatch    /    "+message
		elif unit and room_report:
			var p: Dictionary = ship.parts[unit]
			var result := "Pressurized"
			if unit in room_report.disabled:
				result = "Shut down by loss of pressure"
			elif unit in room_report.starved:
				result = "Lost power through an upstream failure"
			elif Rooms.room(ship.walls,deck,p.x) in room_report.lost:
				result = "Exposed to vacuum"
			if unit in room_report.stranded:
				result += "    •    No safe path from the lift"
			info = "%s %02d    /    %s" % [KIT[p.kind].title,unit,result]
	if hand:
		info = "Pan is on. Drag the drawing or turn Pan off to work on a wall."
	label(23,790,info,17,ink,1386)
	label(23,813,detail,14,GOLD if timer>0 else MUTED,1386)
	button("room_inspect","Inspect walls",22,834,165,44,room_tool=="inspect")
	button("room_partition","Add partition",196,834,178,44,room_tool=="partition")
	button("room_transit","Fit transit",383,834,162,44,room_tool=="transit")
	var w := room_wall()
	if w and not w.fixed:
		button("room_move","Move wall",554,834,107,44,room_tool=="move")
		button("room_delete","Remove",669,834,100,44)
	else:
		label(571,861,"Fixed bulkhead" if w else "No wall selected",15,MUTED)
	button("room_test","Isolation test",781,834,213,44,room_tool=="test")
	if room_report:
		button("room_clear","End test",1004,834,152,44)
	button("room_done","Return to yard",1204,834,214,44)


func _room_inspector() -> void:
	var w := room_wall()
	var n := wall_lines.size()
	if not w:
		label(1113,168,"OPEN DECK    /    D%02d" % (deck+1),15,MINT)
		label(1113,205,"Add a partition to divide this space.",15,TEXT,304)
	else:
		label(1113,163,"D%02d    /    %s" % [deck+1,"FIXED BULKHEAD" if w.fixed else "PARTITION"],15,MINT)
		var blocked := wall_lines.filter(func(l): return l.door).size()
		var desc := "Hatch clear" if not blocked else "Blocked by %d line%s" % [blocked,"s" if blocked!=1 else ""]
		var steel := Rooms.tray_in_door(ship.laid_trays,w)
		label(1113,193,"Held by tray" if steel else desc,19,RED if blocked or steel else MINT,218)
		if n>3:
			button("room_prev","‹",1346,170,32,29)
			button("room_next","›",1385,170,32,29)
		label(1113,221,"CROSSING LINES    /    %d" % n,13,MUTED)
		var first := clampi(wall_index-1,0,maxi(0,n-3))
		for i in range(first,mini(first+3,n)):
			var line: Dictionary = wall_lines[i]
			var y := 231+38*(i-first)
			button("room_line_%d" % i,"",1113,y,304,34,i==wall_index)
			box(Rect2(1115,y+3,3,28),diagram.service_color(line.port))
			label(1126,y+22,"%s %02d" % [KIT[ship.parts[line.id].kind].title,line.id],14,TEXT,109)
			label(1240,y+22,Ship.port_name(line.port).capitalize(),13,MUTED,68)
			var idx := transit_index(w,line.z)
			var tag := "HATCH" if line.door else ("BLOCKED" if idx<0 else "TRANSIT %d" % (idx+1))
			label(1315,y+22,tag,13,RED if idx<0 else MINT,96)
		if n:
			var line: Dictionary = wall_lines[wall_index]
			var chosen := -1 if line.door else transit_index(w,line.z)
			label(1113,366,"HATCH OR TRANSIT",13,MUTED)
			button("room_edit","Edit route",1306,345,111,30,false,14)
			button("room_hatch","Hatch",1113,383,82,36,line.door,14)
			var pitch := mini(44,floori(218.0/maxi(1,w.seals.size())))
			for i in w.seals.size():
				button("room_via_%d" % i,str(i+1),1201+pitch*i,383,pitch-3,36,chosen==i,14)
			if not w.seals:
				label(1207,405,"Use Fit transit to add a seal.",13,GOLD,211)
		elif steel:
			label(1113,261,"Empty tray through the hatch.",16,TEXT)
			label(1113,293,"Open Trays (6) to remove the section.",14,MUTED,305)
		else:
			label(1113,261,"No lines through this wall.",16,TEXT)
			label(1113,293,"Connect equipment on opposite sides",14,MUTED)
			label(1113,315,"to run services through this wall.",14,MUTED)
	box(Rect2(1092,437,348,1),EDGE)
	label(1113,466,"ISOLATION TEST",14,GOLD)
	if ship.conflicts:
		label(1113,506,"Layout incomplete",18,RED)
		label(1113,536,"Resolve all conflicts to test a breach.",15,TEXT,304)
		label(1113,560,"You can still change walls and routes.",15,MUTED,304)
		return
	if not room_report:
		label(1113,506,"Click a compartment to breach it.",17,TEXT,304)
		label(1113,538,"All unobstructed hatches will close.",15,MUTED,302)
		label(1113,561,"Vented machinery shuts down.",15,MUTED)
		label(1113,584,"Sealed lines stay connected.",15,MUTED)
		label(1113,630,"The test uses a copy of the ship.",15,MINT)
		if room_tool!="test":
			button("room_test_here","Choose breach",1113,659,304,42,true)
		return
	var r := room_report
	var spread: bool = r.lost.size()>1
	label(1298,466,Rooms.name_of(r.origin)+" HIT",14,GOLD)
	label(1113,497,"Spread to %d rooms" % r.lost.size() if spread else "Breach contained",19,RED if spread else MINT)
	var names_lost := PackedStringArray()
	for key in r.lost:
		names_lost.append(Rooms.name_of(key))
	label(1113,520,", ".join(names_lost),14,TEXT,304)
	var rows := [["Crew exposed","%d / %d" % [r.exposed,ship.crew]],["Scrubber capacity","%.1f people" % r.breathing],
		["Shut down / lost power","%d / %d" % [r.disabled.size(),r.starved.size()]],["Out of reach from lift",str(r.stranded.size())],
		["Powered pumps","%d / %d" % [r.online,r.pumps]],["Power capacity","%.1f → %.1f kW" % [ship.capacity,r.power]],
		["Useful thrust","%+.1f → %+.1f kN" % [ship.thrust,r.thrust]]]
	for i in rows.size():
		var y := 549+26*i
		label(1113,y,rows[i][0],14,MUTED)
		var bad: bool = [r.exposed>0,r.breathing<ship.crew,r.disabled.size()+r.starved.size()>0,r.stranded.size()>0,r.online<r.pumps,r.power<ship.capacity,r.thrust<ship.thrust][i]
		draw_string(ThemeDB.fallback_font,Vector2(1270,y),rows[i][1],HORIZONTAL_ALIGNMENT_RIGHT,146,14,RED if bad else TEXT)
	label(1113,743,"×  Vented      P  Power lost      !  No access",13,MUTED,304)


func _service_bar() -> void:
	var top := 91 if mission else 78
	var y := 119 if mission else 112
	box(Rect2(0,top,1440,134-top),PANEL)
	label(22,y,"ROUTE    /    "+ServiceStatus.name_of(draft.run()).to_upper(),15,MINT)
	label(240,y,_run_caption(ship,selected,draft.port),18,TEXT,414)
	if draft.gap:
		label(658,y,"OPEN SECTION    /    D%02d" % (deck+1),16,GOLD)
		label(985,y,"Join the ends to update the readings.",16,MUTED)
		return
	var old := draft.old_run()
	var run := draft.run()
	label(658,y,"%.1f m    →    %.1f m" % [old.length,run.length],18,TEXT)
	var change: float = snappedf(run.length-old.length,0.1)
	label(878,y,"%+.1f m" % change if change else "0.0 m",17,GOLD if change>0 else MINT)
	var metric := "pressure" if draft.port=="fuel" else "line efficiency"
	label(1112,y,"%.1f%%    →    %.1f%% %s" % [old.eff*100,run.eff*100,metric],16,TEXT,310)


func _service_controls() -> void:
	box(Rect2(0,764,1440,136),INK)
	box(Rect2(0,764,1440,2),EDGE)
	if draft.gap:
		_gap_controls()
		return
	var info := "Drag a section sideways or click it to select it for deletion. Click the deck to add a bend. Drag a number to move it or click it to remove it."
	var detail := "Enter, Esc or click outside the deck to finish. Right-click discards. Ctrl+Z undoes the saved route."
	if draft.cutting:
		info = "Choose a hatch location between D%02d and D%02d. Hover in the plan to test the route, then click to keep the cut." % [draft.boundary+1,draft.boundary+2]
		detail = "Shift+S toggles grid snap. Keep a 2 × 2 m square clear on both decks. Red outlines show equipment on the other deck."
		if draft.candidate in ship.cuts:
			detail = "Reuse this opening. No new floor space required."
	elif draft.adding_node:
		info = "Click anywhere along the line in the deck plan to add a node, or drag it into position in one motion."
		detail = "The + marks the new node. Press N again to go back to sliding sections."
	if hand:
		info = "Drag the plan to look around. Click Pan again to edit the line."
	elif draft.slide:
		info = "Moving section    /    %.2f m    •    Release to preview. Ctrl+Z undoes this move." % (absf(draft.slide.offset)*Hull.METRES)
	if button_at(pointer)=="route_grid":
		detail = GRID_HELP
	elif draft.obstruction:
		detail = draft.obstruction
	elif draft.problem:
		detail = draft.problem
	elif draft.snapped_to and not draft.snapped_to.port:
		detail = "Snapped to a permanent tray. The section stays in place even when empty."
	elif draft.snapped_to:
		detail = "Snapped to %s %02d’s %s line. The shared stretch reuses its brackets. Check the peak slot count before saving." % [KIT[ship.parts[draft.snapped_to.id].kind].title,draft.snapped_to.id,Ship.port_name(draft.snapped_to.port)]
	elif button_at(pointer)=="diagonal":
		detail = "Diagonals take the shortest clear path between pins. Square turns can share more supports and avoid bridges."
	elif button_at(pointer)=="remove" and draft.picked_span<0:
		detail = "Disconnect only this run. The machines and existing deck openings stay in place. Ctrl+Z restores the line."
	elif button_at(pointer)=="snap":
		detail = "Sharing saves %d kg/m of new mounts. Runs within 1 m share a five-slot limit. A crossing adds a %d kg bridge." % [Ship.ServiceSpace.DIRECT_KG_PER_M,Ship.ServiceSpace.BRIDGE_KG]
	elif button_at(pointer)=="prefer_trays":
		detail = "Teal marks shared supports. Keep your bends and add editable nodes on the chosen levels. Press P again to compare."
	elif timer>0:
		detail = notice
	var held := Rooms.held_by(preview,draft.origin,draft.port)
	if held and not (draft.problem or draft.obstruction or draft.cutting or draft.adding_node):
		info = "This run holds %d hatch%s open. Use Rooms (7) to inspect it or pin it to a sealed transit." % [held,"es" if held>1 else ""]
	if preview.conflicts and not (draft.problem or draft.obstruction):
		for item in preview.conflicts:
			if (item.owner==draft.origin and item.port==draft.port) or (draft.cutting and item.hole==draft.candidate):
				info = "Draft    /    "+item.why+"    •    "+issue_caption(preview,item)
				detail = "Enter or Esc saves this route with conflicts. Right-click discards changes. Resolve conflicts before running."
				break
	if draft.picked_span>=0 and not draft.slide:
		info = "Section selected    /    Delete opens a gap between the two rings. Keep both ports and redraw only this section."
		detail = "Click the same section again to select the whole run. Drag to slide a section, or press N to add a node."
	elif span_under_mouse()>=0 and not (draft.adding_node or draft.slide or draft.held>=0 or draft.obstruction or preview.conflicts):
		detail = "Click to select this section, then press Delete to redraw it. Drag to slide it sideways."
	label(22,791,info,17,RED if preview.conflicts else (GOLD if held else TEXT),1390)
	label(22,815,detail,15,RED if draft.problem or draft.obstruction else (MINT if draft.snapped_to else (GOLD if timer>0 else MUTED)),1390)
	button("bend","Move line",22,833,100,46,not draft.cutting and not draft.adding_node)
	button("add_node","Add node   N",130,833,124,46,draft.adding_node)
	if draft.boundary>=0:
		button("shaft","Use shaft",262,833,100,46)
		button("hatch","New hatch",370,833,109,46,draft.cutting)
	else:
		label(275,862,"Same deck   /   no crossing",14,MUTED,202)
	button("back","Undo step",491,833,103,46)
	button("shortest","Reset route",602,833,115,46)
	if draft.cutting:
		button("grid_snap","Grid  Shift+S",729,833,100,46,grid_snap,13)
	else:
		button("snap","Rails  Shift+S",729,833,100,46,draft.snapping,13)
	var diagonal: bool = draft.guide.get("diagonal",false)
	button("diagonal","Diagonals "+("ON" if diagonal else "OFF")+"  Shift+D",837,833,161,46,diagonal,13)
	button("remove","Delete section  Del" if draft.picked_span>=0 else "Delete line   Del",1010,833,143,46,draft.picked_span>=0,14)
	button("route_cancel","Discard",1161,833,97,46)
	button("install","Done   Enter",1266,833,152,46,true,17)


func _gap_controls() -> void:
	var info := "Draw from A to B. Click the deck to place bends, then click B or press Enter to rejoin the line."
	if hand:
		info = "Click Pan again to resume drawing."
	elif draft.gap.blocked:
		info = "No clear path through that point. Move the pointer or undo the last bend."
	label(22,791,info,17,RED if draft.gap.blocked else TEXT,1390)
	label(22,815,"Right-click or Backspace steps back. Esc restores this section. The rest of your route stays in place.",15,MUTED)
	button("back","Undo step    Ctrl+Z",22,833,178,46)
	button("snap","Rails    Shift+S",208,833,153,46,draft.snapping)
	if not draft.gap.pins:
		button("straighten","Straighten",369,833,146,46)
	button("restore_section","Restore section    Esc",1008,833,211,46)
	button("join","Join ends   Enter" if draft.gap.pins else "Keep path   Enter",1227,833,191,46,true,16)


func _gap_inspector() -> void:
	var gap := draft.gap
	label(1113,166,"REPLACE SECTION",15,MINT)
	label(1113,201,"D%02d   /   %s   /   %.1f m removed" % [deck+1,"Ceiling" if draft.level(deck) else "Floor",gap.a.distance_to(gap.b)*Hull.METRES],16,TEXT,304)
	box(Rect2(1113,222,304,1),EDGE)
	label(1113,254,"A     Start here",17,MINT)
	label(1113,282,"Click to place bends in order.",15,TEXT)
	label(1113,306,"The dashed line follows your cursor.",15,MUTED,304)
	label(1113,352,"B     Rejoin here",17,GOLD)
	label(1113,380,"Check the route before saving it.",15,TEXT)
	label(1113,404,"Ctrl+Z undoes the whole replacement.",15,MUTED,304)
	box(Rect2(1113,435,304,1),EDGE)
	if gap.pins:
		label(1113,470,"New bends     %d" % gap.pins.size(),16,MINT)
	else:
		label(1113,470,"Removing a detour?",16,TEXT)
		label(1113,499,"Straighten releases the two end bends",15,MUTED,304)
		label(1113,522,"and finds a local shortcut.",15,MUTED)
		label(1113,545,"Ports and deck crossings stay fixed.",15,MUTED,304)


func _tray_choice() -> void:
	var applied := draft.guide==draft.preferred
	label(1113,163,"ROUTING",14,MINT)
	label(1312,163,"1 m trays",14,MUTED,105)
	button("prefer_trays","Prefer existing trays     P",1113,176,304,38,applied)
	var stats := draft.supports
	if draft.run().get("blocked",false):
		label(1113,242,"Tray clearance blocked",16,RED)
		label(1113,269,"Leave half a metre from the centre of",14,MUTED)
		label(1113,289,"the tray to the edge of each machine.",14,MUTED)
		return
	label(1113,242,"%.1f m shared" % stats.shared,16,MINT,151)
	label(1274,242,"%.1f m separate" % maxf(0.0,stats.total-stats.shared),16,TEXT,143)
	if draft.no_match:
		label(1113,270,"No lighter route found within +20%.",14,GOLD,304)
		label(1113,290,"Try another height or move a bend.",14,MUTED)
	elif applied:
		label(1113,270,"New nodes are editable. Press P again",14,TEXT,304)
		label(1113,290,"to restore the previous path.",14,MUTED)
	else:
		label(1113,270,"Trade up to 20% extra length for",14,TEXT)
		label(1113,290,"less hardware. Keep all pinned bends.",14,MUTED)


func _line_diagnosis(s: Ship,stop: Dictionary,y: int,local_block: bool) -> void:
	var heading := "ROUTE CLEAR" if not local_block else "ROUTE BLOCKED"
	var ink := RED if stop.blocked else (MINT if stop.state=="cold" else GOLD)
	box(Rect2(1113,y-13,3,67),ink)
	label(1124,y,heading,13,RED if local_block else MINT,124)
	_reading(y,ServiceStatus.location(s,stop),ink,171)
	label(1124,y+26,stop.reason,17,TEXT,293)
	label(1124,y+49,_line_action(stop),14,MUTED,293)


func _line_action(stop: Dictionary) -> String:
	if stop.state=="cold" and paused and not draft:
		return "Reactor → Start core → Space   ·   %.0f s" % Ship.START_SECONDS
	if stop.state=="starting":
		if draft:
			return "Finish the edit to continue ignition."
		if paused:
			return "Press Space to continue ignition."
	return stop.action


func _locate_service(stop: Dictionary,y: int) -> void:
	if not stop.blocked and not draft.cutting:
		var service := "cooling" if Sockets.family(draft.port)=="loop" else Sockets.service(stop.key)
		button("locate_%s_%d" % [service,stop.id],"Done + locate "+Ship.Layout.label(preview,stop.id),1113,y,304,32,false,14)


func _crossings() -> void:
	var run := draft.run()
	var stop := ServiceStatus.trace(preview,draft.origin,draft.port)
	if stop and draft.first==draft.last:
		_line_diagnosis(preview,stop,538,ServiceStatus.blocks_leg(stop,draft.origin,draft.port))
		_locate_service(stop,604)
	elif draft.first==draft.last:
		label(1113,540,"SAME DECK    /    D%02d" % (draft.first+1),14,MINT)
		label(1113,578,"Floor and ceiling have separate slots.",15,TEXT,304)
		label(1113,605,"Equipment blocks both levels.",15,MUTED,301)
	else:
		label(1113,537,"CHOOSE A DECK CROSSING",14,MINT)
		for idx in range(draft.first,draft.last):
			button("gate_%d" % idx,"%02d–%02d" % [idx+1,idx+2],1113+77*(idx-draft.first),550,71,35,idx==draft.boundary,14)
		var opening: Vector3 = run.crossings[draft.boundary]
		var desc := "Lift shaft" if opening.x==Hull.LIFT else ("Existing opening" if opening in ship.cuts else "Proposed hatch")
		var locked: bool = draft.guide.crossings.has(draft.boundary) or (draft.candidate!=Vector3.ZERO and not draft.problem)
		label(1113,612,desc+"   /   "+("Fixed" if locked else "Auto"),16,GOLD,302)
		var area := preview.space.passage(opening)
		var count: int = area.members.size()
		label(1113,637,"%d / %d slots    •    %d line%s" % [area.used,area.limit,count,"s" if count!=1 else ""],15,diagram.space_color(area))
	if stop and draft.first!=draft.last:
		_line_diagnosis(preview,stop,665,ServiceStatus.blocks_leg(stop,draft.origin,draft.port))
		_locate_service(stop,727)
		return
	box(Rect2(1113,655,302,1),EDGE)
	label(1113,681,"Acceleration at equal thrust",14,MUTED,211)
	label(1330,681,"%+.2f%%" % (100*(ship.mass/preview.mass-1.0)),15,TEXT,88)
	label(1113,710,"Thrust     %+.2f kN" % (preview.thrust-ship.thrust),16,TEXT)
	var note := "Cable losses    %+.2f kW" % (preview.loss-ship.loss)
	if Sockets.family(draft.port)=="reactor":
		note = "Reactor limit    %+.2f kW" % (preview.reactor_capacity-ship.reactor_capacity)
	elif draft.port=="fuel":
		note = "Peak flow %.1f%%   •   15%% pump margin" % (100*preview.fuel_limit(draft.origin))
	elif Sockets.family(draft.port)=="loop":
		note = "Transfer    %+.1f percentage points" % (100*(run.eff-draft.old_run().eff))
	label(1113,737,note,15,TEXT,304)


func _group_inspector(s: Ship) -> void:
	var n := selection.size()
	var count := Assembly.counts(ship,selection)
	label(1113,166,"BOX SELECT" if not n else "SELECTED    /    %d PART%s" % [n,"S" if n!=1 else ""],16,MINT)
	if not n:
		label(1113,210,"Drag around the centres of parts.",17,TEXT,304)
		label(1113,252,"Use the plan for a single deck.",15,MUTED)
		label(1113,279,"Use the elevation for multiple decks.",15,MUTED,304)
		label(1113,324,"Shift-click to add or remove one.",15,TEXT)
		label(1113,351,"Shift-drag to add another box.",15,TEXT)
		return
	var lengths := Vector2.ZERO
	for id in ship.routes:
		for port in ship.routes[id]:
			var to: int = ship.routes[id][port].to
			if id in selection or to in selection:
				lengths.x += ship.routes[id][port].length
				lengths.y += s.routes[id].get(port,{}).get("length",0.0)
	for i in 3:
		var title: String = ["Internal lines","Outside connections","Total run length"][i]
		var reading: String = [str(count.x),str(count.y),"%.1f m" % lengths.y][i]
		if preview and i==2:
			reading = "%.1f m  (%+.1f)" % [lengths.y,lengths.y-lengths.x]
		label(1113,203+26*i,title,15,MUTED)
		label(1290,203+26*i,reading,16,TEXT,130)
	box(Rect2(1093,275,347,1),EDGE)
	label(1113,306,"PARTS" if carrying or marquee else "PARTS    /    CLICK TO EXCLUDE",13,MUTED)
	var page := clampi(group_page,0,floori((n-1)/8.0))
	if n>8 and not carrying and not marquee:
		button("group_prev","‹",1346,284,32,29)
		button("group_next","›",1385,284,32,29)
	for i in range(page*8,mini(n,page*8+8)):
		var id: int = selection[i]
		var row: int = s.parts[id].row
		var y := 322+(i%8)*39
		var r := Rect2(1113,y,304,35)
		var over := r.has_point(pointer) and not carrying and not marquee
		if not carrying and not marquee:
			buttons["group_drop_%d" % id] = r
		box(r,FACE if over else PANEL,GOLD if over else EDGE)
		label(1124,y+23,"D%02d" % (row+1) if row<5 else "HULL",14,MINT if row==viewed_deck() else MUTED)
		label(1182,y+23,Ship.Layout.label(s,id),15,TEXT,192)
		label(1390,y+23,"×",17,GOLD if over else MUTED)
	box(Rect2(1093,650,347,1),EDGE)
	if group_offer and group_offer.problem:
		label(1113,683,"TOO WIDE FOR DECK" if group_offer.too_wide else "CANNOT PLACE HERE",14,RED)
		if group_offer.turns:
			label(1113,711,group_angle(group_offer.turns)+" would leave the hull.",15,TEXT,305)
			label(1113,737,"Try another angle or fewer parts.",14,MUTED)
		else:
			label(1113,711,"Keep the group and its bends aboard.",15,TEXT,305)
			label(1113,737,"Try moving it in the deck plan.",14,MUTED)
	elif preview:
		label(1113,682,"TURN PREVIEW" if group_offer.turns else "MOVE PREVIEW",14,GOLD)
		label(1113,708,"%d of %d internal paths changed" % [group_offer.adjusted,count.x],16,TEXT,304)
		label(1113,735,"%d layout conflict%s   /   %d before" % [s.conflicts.size(),"s" if s.conflicts.size()!=1 else "",ship.conflicts.size()],14,RED if s.conflicts else MINT,304)
	else:
		label(1113,682,"SHIFT   /   REFINE SELECTION",14,GOLD)
		label(1113,709,"Click a part to toggle it or drag to add.",15,TEXT,304)
		label(1113,735,"Switch decks to include other parts.",14,MUTED)


func _group_controls(s: Ship) -> void:
	box(Rect2(0,764,1440,136),INK)
	box(Rect2(0,764,1440,2),EDGE)
	var info := "Drag across parts in the plan or elevation. Include each centre in the box."
	var detail := "Shift-drag adds to a selection. Shift-click toggles a part. Esc cancels."
	var ink := TEXT
	if not selection or marquee:
		if marquee:
			info = "%d selected    /    Release to finish the box." % selection.size()
		label(22,802,info,17,MINT)
		label(22,839,detail,15,MUTED)
		button("group_clear","Cancel   Esc",1240,821,177,46)
		return
	var more := Assembly.reactor(ship,selection).size()-selection.size()
	if carrying:
		if not carrying.drag:
			button("group_turn","Turn 90°   Q",22,833,145,46,carrying.turns!=0)
		button("group_cancel","Cancel move   Esc",1226,833,191,46)
	else:
		button("group_move","Move group",22,833,135,46,true,16)
		button("group_turn","Turn 90°   Q",167,833,139,46)
		button("group_up","↑   Up one deck",316,833,148,46)
		button("group_down","↓   Down one deck",474,833,172,46)
		if more:
			button("group_reactor","Include reactor   +%d" % more,656,833,190,46)
		if Assembly.counts(ship,selection).x:
			button("group_turns","Keep bends   "+("ON" if keep_turns else "OFF"),856,833,157,46,keep_turns)
		button("remove","Delete group   Del",1023,833,175,46)
		button("group_clear","Clear selection   Esc",1208,833,209,46)
	info = "Drag any selected part to move the group. Q turns clockwise. Shift+Q turns counterclockwise."
	detail = "Hover over Turn or a deck arrow to preview. Bends between selected parts move with them. Deck openings stay in place."
	if carrying:
		info = "Choose the destination in either view. Change decks with Page Up or Page Down."
		if carrying.turns:
			info += "    •    "+group_angle(carrying.turns)
		detail = "Q or Shift+Q turns the group. %s to place it. Esc cancels." % ("Release" if carrying.drag else "Click")
	elif button_at(pointer)=="remove":
		info = "Remove the selected parts and all lines attached to them. Other equipment stays in place."
		detail = "Ctrl+Z restores the whole group and its connections."
	elif button_at(pointer)=="group_turns":
		info = "Keep bends pins the current path wherever it still fits after a move or turn."
		detail = "Switch off for fresh automatic routes. Hand-placed bends and chosen tray heights always follow internal lines."
	elif button_at(pointer)=="group_reactor" and more:
		info = "Include %d more reactor part%s across all decks." % [more,"s" if more!=1 else ""]
		detail = "Follow fuel, field and plasma lines in both directions. Cooling and power stay connected to their existing machines."
	if group_offer and group_offer.problem:
		info = group_offer.problem
		if carrying:
			detail = "Try Q again for another angle. Esc cancels."
		elif group_offer.get("waiting",false):
			detail = "Try Q or Shift+Q for another angle. The ship is unchanged."
			if group_offer.turns!=2:
				detail = "Press %s again to try 180°. The ship is unchanged." % ("Q" if group_offer.turns==1 else "Shift+Q")
		elif group_offer.turns:
			detail = "Press Q twice to try 180°. Shift-click a part to leave it out."
		ink = RED
	elif preview:
		var delta: Vector2 = group_offer.offset*Hull.METRES
		var vertical := "Same deck" if not group_offer.step else "%d deck%s %s" % [absi(group_offer.step),"s" if absi(group_offer.step)!=1 else "","up" if group_offer.step<0 else "down"]
		info = "%d part%s    /    %s" % [selection.size(),"s" if selection.size()!=1 else "",vertical]
		if group_offer.turns:
			info += "    •    "+group_angle(group_offer.turns)
		if delta.x:
			info += "    •    %.2f m %s" % [absf(delta.x),"forward" if delta.x>0 else "aft"]
		if delta.y:
			info += "    •    %.2f m %s" % [absf(delta.y),"starboard" if delta.y>0 else "port"]
		if group_offer.pinned:
			info += "    •    %d run%s with new pins" % [group_offer.pinned,"s" if group_offer.pinned!=1 else ""]
		detail = "All ports retained. "
		if group_offer.quick=="group_turn":
			detail = "Click to turn around the gold pivot. Shift+Q turns the other way. "
		elif carrying:
			detail = "Q or Shift+Q turns the group. %s to place. Esc cancels. " % ("Release" if carrying.drag else "Click")
		if group_offer.released:
			detail += "%d crossing%s switched to automatic routing. " % [group_offer.released,"s" if group_offer.released!=1 else ""]
		detail += "No holes cut. "
		if s.conflicts:
			detail += "You can place this as a draft and resolve conflicts later."
			ink = GOLD
		else:
			detail += "Ctrl+Z undoes the whole move."
			ink = MINT
	elif timer>0 and button_at(pointer)!="remove":
		detail = notice
	label(22,790,info,17,ink,1390)
	label(22,814,detail,14,GOLD if timer>0 else MUTED,1390)


const GRID_HELP := "G cycles coarse (1 m), fine (0.5 m) and off. Shift+S toggles snapping to nearby supports."


func _route_grid_button(x: int,y: int,width: int) -> void:
	var mode := "Off"
	if route_step:
		mode = "Coarse" if route_step==PlacementGrid.STEP else "Fine"
	button("route_grid","Grid  %s   G" % mode,x,y,width,34,route_step>0,13 if width<120 else 14)


func _plan_toolbar() -> void:
	if expanded():
		box(Rect2(0,134,1092,50),PANEL)
		var one := draft!=null and (draft.first==draft.last or not draft.gap.is_empty())
		if one:
			label(23,165,"DECK %02d     /     PLAN" % (deck+1),16,MINT)
		for row in 5:
			if not one and (not draft or draft.on_deck(row)):
				button("deck_%d" % row,"D%02d" % (row+1),17+58*row,142,53,34,row==deck,14)
		button("view_less","−",330,142,38,34,false,20)
		label(380,165,"%d%%" % roundi(100*plan_scale/SIDE_SCALE.x),15,TEXT)
		button("view_more","+",432,142,38,34,false,19)
		button("view_pan","Pan",480,142,69,34,hand,14)
		var focus := "Focus line" if draft else ("Focus tray" if layer=="trays" else "Recenter")
		button("view_focus",focus,561,142,105,34,false,14)
		button("view_fit","Fit deck",674,142,86,34,false,14)
		if draft:
			button("view_lines","Other lines",768,142,89,34,show_others,13)
		if routing_grid():
			_route_grid_button(865 if draft else 768,142,110 if draft else 166)
		elif can_show_grid():
			button("grid_snap","Grid  Shift+S",768,142,96,34,grid_snap,13)
		if not draft and not tool and layer not in ["rooms","trays"] and not carrying:
			button("group_box","Box  G",871,142,63,34,box_mode,14)
		button("view_split","Both views",983 if draft else 942,142,89 if draft else 130,34,false,13 if draft else 14)
	else:
		label(20,162,"ELEVATION",14,MUTED)
		if not draft and not tool and layer not in ["rooms","trays"] and not carrying:
			button("group_box","Box select   G",797,142,141,33,box_mode,14)
		label(964,162,"FORE   →",13,MUTED)
		for row in 5:
			if draft and (not draft.on_deck(row) or (draft.gap and row!=deck)):
				continue
			var y := roundi(side_screen(Vector2(0,Hull.DECK_Y[row])).y)
			button("deck_%d" % row,"D%02d" % (row+1),18,y-16,57,32,row==viewed_deck(),14)
		if routing_grid():
			_route_grid_button(764,514,158)
		elif can_show_grid():
			button("grid_snap","Grid snap  Shift+S",781,514,141,33,grid_snap,14)
		button("view_focus","Enlarge plan   +",932,514,140,33,false,14)


func _core_action(p: Dictionary) -> String:
	if p.trip:
		return "Reset"
	if p.start_left:
		return "Abort"
	return "Stop core" if p.on else "Start core"


func _core_panel(s: Ship,id: int,show_switch := true) -> void:
	var p: Dictionary = s.parts[id]
	label(1113,155,"CHAMBER %02d" % id,15,TEXT)
	var state := "%.2f / %.1f kW" % [p.kw,p.limit]
	if not p.limit:
		state = "TRIPPED" if p.trip else ("STARTING" if p.start_left else ("OFFLINE" if p.on else "COLD"))
	label(1260,155,state,17,MINT if p.limit else (RED if p.trip else GOLD))
	label(1113,175,"STAGE",12,MUTED)
	label(1179,175,"CONTROLS",12,MUTED)
	label(1355,175,"LIMIT",12,MUTED)
	var high := maxf(KIT.chamber.rating,p.stages.values().max())
	for i in 4:
		var kind: String = ["injector","field","pickup","chamber"][i]
		var value: float = p.stages[kind]
		var tint: Color = diagram.socket_color(["fuel_in","field_in","plasma_out"][i]) if i<3 else TEXT
		var y := 192+17*i
		label(1113,y,["Fuel","Field","Pickup","Core"][i],14,tint)
		label(1179,y,"%.0f W" % (p.control_loads[kind]*1000),14,MUTED)
		box(Rect2(1250,y-9,84,7),EDGE)
		box(Rect2(1250,y-9,84*value/high,7),tint)
		label(1344,y,"%.1f kW" % value,14,RED if value==0 else TEXT,78)
	if p.limit:
		box(Rect2(1249+84*p.limit/high,181,2,66),GOLD)
	var path := "No ignition feed"
	var live: bool = p.start_kw>=p.start_need
	if p.starter:
		path = "Pickup %02d  ·  %.2f kW free" % [p.starter,p.start_kw]
	var status: String = "%.2f kW controls" % p.controls
	if p.trip:
		status = "Cool below 58 °C to reset" if p.temp>Ship.COLD else "Ready to reset"
	elif not p.stages[p.bottleneck]:
		status = "Check "+KIT[p.bottleneck].title.to_lower()
	elif p.start_left:
		status = ("Paused   /   Space to run" if paused else "Ignition   /   %.1f s left" % p.start_left)
		box(Rect2(1113,295,182,3),EDGE)
		box(Rect2(1113,295,182*(1-p.start_left/Ship.START_SECONDS),3),MINT)
	elif not p.on:
		status = "%.2f kW needed to start" % p.start_need
	elif not live:
		status = "Restart needs %.2f kW" % p.start_need
	elif p.limit<=p.controls:
		status = "Insufficient control power"
	label(1113,266,path,14,MINT if live else GOLD,185)
	label(1113,287,status,14,MUTED if p.limit and live else GOLD,185)
	if show_switch and not tool and not preview:
		button("core_%d" % id,_core_action(p),1308,253,110,44,not p.on and not p.start_left)


func _fuel_amount(kg: Variant) -> String:
	if kg==null:
		return "—"
	return "%.1f g" % (kg*1000) if kg<1 else "%.1f kg" % kg


func _endurance(hours: float) -> String:
	if hours<1:
		return "< 1 min" if hours<1.0/60 else "%d min" % floori(hours*60)
	return Missions.duration(floori(hours))


func _fuel_panel(s: Ship) -> void:
	var cap := 0.0
	var missing := 0
	for id in s.parts:
		var p: Dictionary = s.parts[id]
		if p.kind=="tank":
			cap += KIT.tank.kg
		elif p.kind in Ship.FUEL_USERS and not s.fuel_source(id):
			missing += 1
	label(1113,159,"LIQUID HYDROGEN",14,diagram.HYDROGEN)
	label(1303,159,"%.2f kg/h" % s.fuel_kg_per_hour(),16,TEXT,117)
	label(1113,190,"%.1f / %.0f kg" % [s.fuel_kg,cap],22,TEXT,303)
	box(Rect2(1113,202,304,6),FACE)
	if cap:
		box(Rect2(1113,202,304*s.fuel_kg/cap,6),diagram.HYDROGEN)
	var first := "No flow" if cap else "Fit a tank to supply H₂"
	if s.first_dry:
		first = "Tank %02d empty in %s" % [s.first_dry,_endurance(s.hours_to_dry)]
	label(1113,234,first,17,GOLD if s.first_dry or not cap else MUTED,305)
	var note := "Both outlets share one tank."
	var tint := MUTED
	if mission:
		var hours := Missions.travel_seconds(Missions.JOBS[mission].km,s.mass,s.thrust)/3600.0
		note = "No thrust for trip estimate"
		if hours>0:
			var shortfall := hours-s.hours_to_dry
			note = "Trip %s  •  " % Missions.duration(ceili(hours))
			note += _endurance(shortfall)+" short" if shortfall>0 else "Supply lasts"
			tint = GOLD if shortfall>0 else MINT
	label(1113,259,note,15,tint,304)
	var demand := "Generator %.2f   •   Core %.2f kg/h" % [s.generator_load*KIT.aux.kg_per_kwh,s.reactor_load*KIT.chamber.kg_per_kwh]
	if missing:
		demand = "%d missing H₂ supply  •  Check pink ports" % missing
	label(1113,285,demand,14,GOLD if missing else MUTED,306)


func _burn_preview(s: Ship) -> void:
	var result := s.burn_preview(burn_percent/100.0)
	label(1113,335,"BURN PREVIEW",14,MINT)
	var stamp := "Now" if not result.hours else "+ "+_endurance(result.hours)
	label(1300,335,stamp,15,TEXT,117)
	for i in 5:
		button("burn_%d" % (25*i),["Now","25%","50%","75%","Dry"][i],1113+i*62,347,56,31,burn_percent==25*i,14)
	label(1113,400,"At current flow until the first tank empties",13,MUTED,306)
	var cm: Vector3 = result.shift*100
	label(1113,426,"%.2f → %.2f t" % [s.mass,result.mass],16,TEXT)
	label(1280,426,"%.0f kg H₂ left" % result.kg,14,diagram.HYDROGEN,140)
	label(1113,449,"Trim loss  %.2f%% → %.2f%%" % [(1-s.balance)*100,(1-result.balance)*100],16,GOLD if result.balance<s.balance else TEXT)
	label(1113,474,"Centre of mass shift  /  cm",13,MUTED)
	for i in 3:
		var axis: String = (["Fore","Down","Stbd"] if cm[i]>=0 else ["Aft","Up","Port"])[i]
		label(1113+i*103,494,"%s %.1f" % [axis,absf(cm[i])],14,MINT if absf(cm[i])>=0.05 else MUTED,100)


func _tank_list(s: Ship) -> void:
	label(1113,537,"TANKS   /   SELECT TO INSPECT",14,MINT)
	var y := 555
	for id in s.parts:
		var p: Dictionary = s.parts[id]
		if p.kind!="tank":
			continue
		if y>709:
			label(1113,747,"Select other tanks on the ship.",14,MUTED)
			break
		var active_tank: bool = id==s.first_dry
		var flow := "%.2f kg/h" % p.kg_h if p.on else "Closed"
		button("fuel_part_%d" % id,"Tank %02d   •   D%02d" % [id,p.row+1],1113,y,142,36,false,14)
		label(1265,y+23,"%.0f kg" % (p.dial*KIT.tank.kg),14,TEXT,68)
		label(1335,y+23,flow,14,GOLD if active_tank else MUTED,88)
		y += 43
	if y==555:
		label(1113,577,"Place an H₂ tank from the parts rack.",15,TEXT,304)
		label(1113,602,"Connect a pink outlet to a generator",15,MUTED,304)
		label(1113,625,"or to the inlet on an injector.",15,MUTED)


func _power_panel(s: Ship) -> void:
	# Match the two bars by source so a small electrical load with a
	# disproportionate share of the fuel is visible at a glance.
	var core: float = 24*s.reactor_load*KIT.chamber.kg_per_kwh
	var gen: float = 24*s.generator_load*KIT.aux.kg_per_kwh
	var rows := [["Reactors",s.reactor_load,s.reactor_capacity,core,MINT],
		["Generators",s.generator_load,s.capacity-s.reactor_capacity,gen,GOLD],
		["Total",s.draw,s.capacity,core+gen,TEXT]]
	label(1113,158,"SOURCE",13,MUTED)
	label(1227,158,"kW / LIMIT",13,MUTED)
	label(1338,158,"FUEL / DAY",13,MUTED)
	for i in rows.size():
		var row: Array = rows[i]
		var y: int = [182,205,244][i]
		label(1113,y,row[0],15,row[4])
		label(1227,y,"%.1f / %.1f" % [row[1],row[2]],15,TEXT,104)
		label(1338,y,"%.1f kg" % row[3],15,row[4],84)
	for bar in [[1227,96,s.reactor_load,s.draw],[1338,80,core,core+gen]]:
		box(Rect2(bar[0],214,bar[1],5),GOLD if bar[3] else EDGE)
		if bar[3]:
			box(Rect2(bar[0],214,roundf(bar[1]*bar[2]/bar[3]),5),MINT)
	label(1113,267,"Demand %.1f   •   Delivered %.1f   •   Loss %.1f kW" % [s.demand,s.draw-s.loss,s.loss],14,MUTED,305)
	var note := "Dock fuel used"
	var amount := _fuel_amount(s.fuel_used_kg)
	if mission:
		var check := mission_check()
		note = "Trip fuel at trial rate" if check.measured else "Trip fuel at current rate"
		amount = _fuel_amount(check.fuel_kg)
	label(1113,291,note,14,TEXT,198)
	label(1320,291,amount,16,MINT,99)


# Each comparison uses one physical unit and scale. A red extension is
# demand that the fitted system cannot meet, even if draw is currently low.
func _component_panel(s: Ship,id: int,y := 134) -> void:
	var k: String = s.parts[id].kind
	var guide := ComponentGuide.new(s,id,Missions.JOBS.get(mission,{}))
	var title := "BURN DEMAND" if k=="chamber" and y==317 else "%s %02d" % [KIT[k].title.to_upper(),id]
	label(1113,y+25,title,15,TEXT,170)
	_reading(y+25,guide.summary,MINT,134)
	var high := maxf(0.001,maxf(guide.rated,maxf(guide.demand,guide.available)))
	var gap := guide.demand>guide.available+0.001
	for i in 3:
		var v: float = [guide.rated,guide.demand,guide.available][i]
		var at := y+55+25*i
		var ink: Color = [MUTED,GOLD,MINT][i]
		label(1113,at,guide.labels[i],14,ink,93)
		box(Rect2(1211,at-10,108,8),FACE)
		box(Rect2(1211,at-10,108*v/high,8),ink)
		if i==1 and gap:
			var covered := 108*guide.available/high
			box(Rect2(1211+covered,at-10,108*v/high-covered,8),RED)
		var amount := ("%.2f" if guide.unit in ["kN·m","t"] else "%.1f") % v
		if k=="bunk" or guide.unit=="ports":
			amount = str(roundi(v))
		_reading(at,amount+" "+guide.unit,RED if i==1 and gap else TEXT,94)
	label(1113,y+134,guide.status,16,GOLD if guide.warning else TEXT,305)
	if k in ["pump","fins"] and layer!="loop":
		label(1113,y+157,guide.detail,14,MUTED,196)
		button("cool_part_%d" % id,"Cooling  ›",1311,y+139,106,28,false,14)
	else:
		label(1113,y+157,guide.detail,14,MUTED,305)


func _reading(y: int,value: String,ink: Color,width: int) -> void:
	var font := ThemeDB.fallback_font
	var sz := 15
	while sz>12 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x>width:
		sz -= 1
	draw_string(font,Vector2(1418-width,y),value,HORIZONTAL_ALIGNMENT_RIGHT,width,sz,ink)


func _panel_pickup(s: Ship,id: int) -> int:
	# Show a single forecast only when it belongs to an unambiguous load.
	var tap := 0
	for key in Sockets.ports(s.parts[id]):
		if not key.ends_with("_power_out"):
			continue
		var line := s.attached(id,key)
		if line and s.parts[line.id].kind=="pickup":
			if tap:
				return 0
			tap = line.id
	return tap


func _starter_panel(s: Ship,id: int,y := 307) -> void:
	var height := 200 if y==307 else 173
	var b := ComponentGuide.starter(s,id)
	var title := "COLD START" if not b.engaged else "IGNITION"
	label(1113,y+24,title,14,GOLD)
	if b.tap and s.parts[b.tap].feed:
		var peer: int = s.parts[b.tap].feed
		var via: String = {"junction":"Panel","aux":"Gen","splice":"Splice"}.get(s.parts[peer].kind,"Pickup")
		var path := "%s %02d → Pickup %02d" % [via,peer,b.tap]
		if peer==selected and b.core:
			path = "Pickup %02d → Core %02d" % [b.tap,b.core]
		_reading(y+24,path,TEXT,205)
		if not tool and selected==peer and s.parts[peer].kind=="junction" and b.core:
			button("core_%d" % b.core,_core_action(s.parts[b.core]),1310,y+height-46,108,34,false,14)
		elif not tool and s.peer(b.tap,"feed"):
			button("route_%d_feed" % b.tap,"Edit feed",1310,y+height-46,108,34,false,14)
	if not b.core or not b.source or not s.parts[b.tap].delivered:
		label(1113,y+62,b.issue,18,GOLD,304)
		label(1113,y+90,"Feed a pickup’s power input for ignition.",15,MUTED,304)
		label(1113,y+112,"Use two panel inputs for backup loads.",15,MUTED,304)
		if b.core:
			label(1113,y+height-24,"Core %02d needs %.2f kW" % [b.core,b.need],15,TEXT,192)
		return
	var core: Dictionary = s.parts[b.core]
	var source: Dictionary = s.parts[b.source]
	var margin: float = b.available-b.need
	var tint := RED if margin<0 else MINT
	label(1113,y+54,"%.2f kW needed" % b.need,18,TEXT)
	_reading(y+54,"%.2f kW available" % b.available,tint,155)
	var scale_kw := 304/maxf(b.need,b.available)
	box(Rect2(1113,y+68,304,9),FACE)
	box(Rect2(1113,y+68,b.available*scale_kw,9),MINT)
	if margin<0:
		box(Rect2(1113+b.available*scale_kw,y+68,-margin*scale_kw,9),RED)
	box(Rect2(1112+b.need*scale_kw,y+64,2,17),TEXT)
	label(1113,y+100,"Ignition %.2f  +  Controls %.2f kW" % [Ship.IGNITION_KW,core.controls],15,TEXT,305)
	var budget := "%.2f kW  −  %.2f essentials  −  %.2f route" % [source.limit,b.priority,b.loss]
	if b.issue:
		budget = b.issue
	elif b.mixed:
		budget = "Shared supply  ·  Includes mixing and cable loss"
	elif source.kind=="pickup":
		budget = "From pickup %02d on a separate reactor" % b.source
	elif b.priority>source.limit:
		budget = "Essentials need %.2f of %.2f kW" % [b.priority,source.limit]
	label(1113,y+123,budget,14,GOLD if b.issue else MUTED,305)
	var note := "%.2f kW %s" % [absf(margin),"short" if margin<0 else "spare"]
	if b.alternate:
		note = "Using pickup %02d instead" % b.alternate
		tint = GOLD
	elif b.engaged:
		note = "%.1f s left  ·  %.2f kW spare" % [core.start_left,margin]
	label(1113,y+height-24,note,16,tint,305 if tool else 190)


func _heat_inspector(s: Ship) -> void:
	var sources := heat_sources(s)
	var tripped := 0
	for id in sources:
		if s.parts[id].trip:
			tripped += 1
	label(1113,162,"TEMPERATURES",15,MINT)
	_reading(162,"%d tripped" % tripped if tripped else "%d sources" % sources.size(),RED if tripped else TEXT,120)
	label(1113,189,"%.0f° warm" % WARM_TEMP,14,GOLD)
	label(1213,189,"%.0f° guard" % Ship.GUARD_TEMP,14,RED)
	label(1321,189,"%.0f° trip" % Ship.TRIP,14,RED)
	if not sources:
		label(1113,247,"No heat sources installed.",16,TEXT)
		label(1113,278,"Only machines that generate heat",15,MUTED)
		label(1113,300,"have a temperature reading.",15,MUTED)
		return
	label(1113,219,"DECK   /   UNIT",13,MUTED)
	label(1274,219,"°C",13,MUTED)
	label(1354,219,"°C / s",13,MUTED)
	var pages := ceili(float(sources.size())/HEAT_PAGE)
	heat_page = mini(heat_page,pages-1)
	var start_row := heat_page*HEAT_PAGE
	var focus := focus_part(s)
	if focus not in sources:
		focus = selected if selected in sources else sources[0]
	for i in range(start_row,mini(start_row+HEAT_PAGE,sources.size())):
		var id: int = sources[i]
		var p: Dictionary = s.parts[id]
		var key := "heat_part_%d" % id
		var y := 230+48*(i-start_row)
		var color: Color = diagram.heat_color(p)
		button(key,"",1113,y,304,43,id==selected)
		var row: String = "D%02d" % (p.row+1) if p.row<5 else ("TOP" if p.row==5 else "BTM")
		label(1121,y+21,row,13,MUTED)
		label(1156,y+21,"%s %02d" % [KIT[p.kind].title,id],14,TEXT,102)
		label(1266,y+21,"%.1f" % p.temp,15,color,53)
		if p.trip:
			label(1340,y+21,"TRIP",14,RED)
		else:
			label(1338,y+21,"%+.2f" % p.rate if absf(p.rate)>=0.005 else "0.00",14,GOLD if p.rate>0.005 else MUTED,73)
		box(Rect2(1122,y+30,286,5),INK)
		box(Rect2(1122,y+30,286*clampf(p.temp/Ship.TRIP,0,1),5),color)
		for mark in [WARM_TEMP,Ship.GUARD_TEMP]:
			box(Rect2(1122+286*mark/Ship.TRIP,y+28,1,9),TEXT)
		if buttons[key].has_point(pointer):
			focus = id
	if pages>1:
		button("heat_prev","Previous",1113,520,100,32,false,14)
		label(1246,542,"%d / %d" % [heat_page+1,pages],14,TEXT)
		button("heat_next","Next",1317,520,100,32,false,14)
	else:
		label(1113,541,"Click a row to locate the machine.",14,MUTED,304)
	box(Rect2(1113,565,304,1),EDGE)
	var unit: Dictionary = s.parts[focus]
	var ink: Color = diagram.heat_color(unit)
	label(1113,591,"%s %02d" % [KIT[unit.kind].title.to_upper(),focus],15,ink,158)
	_reading(591,"%.1f °C   %+.2f °C/s" % [unit.temp,unit.rate],TEXT,155)
	var state := "Steady" if absf(unit.rate)<0.005 else ("Heating" if unit.rate>0 else "Cooling")
	var note := "%s   ·   %.1f °C to cutout" % [state,maxf(0,Ship.TRIP-unit.temp)]
	if unit.trip:
		note = "Tripped   ·   "+("Ready to reset" if unit.temp<=Ship.COLD else "Reset at %.0f °C" % Ship.COLD)
	label(1113,620,note,16,ink,304)
	label(1113,649,"Heat generated",14,MUTED)
	_reading(649,"%.2f kW" % unit.heat,TEXT,120)
	label(1113,675,"Removed by coolant",14,MUTED)
	_reading(675,"%.2f kW" % unit.cool,TEXT,120)
	button("cool_part_%d" % focus,"Inspect cooling  /  "+Ship.Layout.label(s,focus),1113,700,304,43,true,14)


func _views(s: Ship) -> void:
	_plan_toolbar()
	if layer=="trays" and not tool:
		var x := 768 if expanded() else 675
		var y := 142 if expanded() else 514
		button("view_counts","Counts",x,y,78,34,not show_strands,14)
		button("view_strands","Strands",x+82,y,84,34,show_strands,14)
	box(Rect2(1092,134,348,630),INK)
	box(Rect2(1092,134,1,630),EDGE)
	if selecting():
		_group_inspector(s)
		return
	if review_open() and not tool:
		_conflict_list()
		return
	if layer=="heat" and not tool:
		_heat_inspector(s)
		return
	if layer=="rooms":
		_room_inspector()
		return
	if draft and draft.gap:
		_gap_inspector()
		return
	if tool=="lay_tray":
		_tray_builder()
		return
	if layer=="trays" and not tool:
		_space_inspector()
		return
	var inspect := selected!=0 and not draft and not tool
	var kind: String = s.parts[selected].kind if inspect else ""
	var body := inspect and not line_hover and not on_socket()
	if body and layer=="loop" and (kind in ["pump","fins"] or KIT[kind].has("heat")):
		_cooling_inspector(s)
		return
	if inspect and Ship.controller(kind) and kind!="junction" and s.parts[selected].panel.trunks.size()!=1:
		_branch_paths(s,selected)
		_distribution(s,selected)
		return
	var multi_input: bool = inspect and kind=="junction" and s.parts[selected].panel.trunks.size()!=1
	var stage_panel := body and layer=="ship" and kind=="chamber"
	var local := inspect and not stage_panel and (layer in ["ship","feed"] or (layer=="reactor" and kind=="aux"))
	box(Rect2(1112,307,306,1),EDGE)
	box(Rect2(1092,507,348,1),EDGE)
	var panel_tap := _panel_pickup(s,selected) if body and local and kind=="junction" and not multi_input else 0
	var id := focus_chamber(s)
	var line_core := s.chamber(line_hover.id) if line_hover.get("port")=="reactor" else 0
	if draft:
		_tray_choice()
	elif tool=="feed" and occupied and s.parts[occupied.id].kind=="pickup":
		_starter_panel(s,occupied.id,134)
	elif tool=="feed" and preview and ghost and s.parts[ghost].kind=="pickup":
		_starter_panel(s,ghost,134)
	elif line_core:
		# Only offer the switch if it will still control this chamber
		# when the pointer leaves the line for the panel.
		_core_panel(s,line_core,layer=="reactor" and id==line_core and not local and not multi_input)
	elif multi_input:
		_power_inputs(s,selected)
	elif local:
		_component_panel(s,selected)
	elif layer=="fuel":
		_fuel_panel(s)
	elif stage_panel:
		_core_panel(s,selected)
	elif layer=="reactor" and id:
		_core_panel(s,id)
	elif layer in ["ship","feed","reactor"]:
		_power_panel(s)
	else:
		var readings := []
		if layer=="trim":
			readings = [["Pitch","%+.2f kN·m" % s.torque],["Yaw","%+.2f kN·m" % s.yaw],
				["Roll","%+.2f kN·m" % s.roll],["Side thrust","%.2f kN %s" % [absf(s.lateral_thrust),"stbd" if s.lateral_thrust>0 else ("port" if s.lateral_thrust<0 else "")]],
				["Gyro input","%.1f kW" % s.gyro_kw],["Gyro authority","%.2f kN·m" % s.control],
				["Gyro margin" if s.steering_margin()>=0 else "Beyond gyro","%.2f kN·m" % absf(s.steering_margin())]]
		elif layer=="loop":
			var heat := 0.0
			var cool := 0.0
			for p in s.parts.values():
				if KIT[p.kind].has("heat"):
					heat += p.heat
					cool += p.cool
			readings = [["Heat generated","%.1f kW" % heat],["Pumped away","%.1f kW" % cool],["Thermal cutout","100 °C"],["Reset below","58 °C"]]
		label(1113,163,{"trim":"STEERING","loop":"HEAT FLOW"}.get(layer,"POWER DISTRIBUTION"),15,MINT)
		for i in readings.size():
			var y := 182+i*19 if layer=="trim" else 196+i*29
			label(1113,y,readings[i][0],15,MUTED)
			var tint := (MINT if s.steering_margin()>=0 else GOLD) if layer=="trim" and i==readings.size()-1 else TEXT
			label(1304,y,readings[i][1],16,tint,117)
	var focus := focus_part(s)
	if draft:
		_space_preview()
		_crossings()
	else:
		if body and multi_input:
			_supply_controls(s,selected)
		elif panel_tap:
			_starter_panel(s,panel_tap)
		elif body and local and (kind=="aux" or (kind=="pickup" and s.parts[selected].feed)):
			_starter_panel(s,selected)
		elif stage_panel or (body and layer=="reactor" and not local):
			_component_panel(s,selected,317)
		elif layer=="fuel" and not line_hover and not on_socket() and tool not in Ship.PORTS:
			_burn_preview(s)
		elif body and local and kind in ["bunk","cargo"]:
			_balance_info(s,selected)
		elif layer=="trim" and tool not in Ship.PORTS:
			_balance_info(s,focus)
		else:
			_route_info(s,focus)
		if line_core and s.parts[line_hover.id].kind in Ship.MODULES:
			_reactor_line(s,line_hover.id,line_core)
		elif layer=="fuel" and not focus and not tool:
			_tank_list(s)
		elif inspect and kind in Ship.BRANCHES:
			_distribution(s,selected)
		elif body and layer in ["fuel","loop","trim"]:
			_component_panel(s,selected,528)
		else:
			_plan_info(s,focus)


# A sound leg can have useful potential with no live burn. Keep heat
# removal separate from the conditions that actually block ignition.
func _reactor_line(s: Ship,id: int,core: int) -> void:
	var p: Dictionary = s.parts[id]
	var chamber: Dictionary = s.parts[core]
	var rated: float = KIT[p.kind].rating
	label(1113,535,Ship.Layout.label(s,id).to_upper()+"    /    BURN SHARE",14,MINT,304)
	label(1113,564,"%.2f kW now" % p.output,17,TEXT,145)
	_reading(564,"%.1f kW potential" % p.delivered,MUTED,155)
	box(Rect2(1113,576,304,7),FACE)
	box(Rect2(1113,576,304*p.delivered/rated,7),EDGE)
	box(Rect2(1113,576,304*p.output/rated,7),diagram.socket_color(s.routes[id].reactor.from_socket))
	label(1113,606,"%.1f kW rated    ·    %.1f%% path efficiency" % [rated,s.reach(id,"reactor")*100],14,MUTED,304)
	box(Rect2(1113,621,304,1),EDGE)
	var cooling := Cooling.trace(s,core)
	label(1113,648,"CHAMBER %02d    /    COOLING" % core,14,GOLD if cooling else MINT)
	if cooling:
		label(1113,677,"Passive cooling only",17,GOLD)
		label(1113,704,ServiceStatus.location(s,cooling)+"  ·  "+cooling.reason,14,TEXT,304)
		label(1113,730,cooling.action,14,MUTED,304)
	else:
		label(1113,677,"%.1f °C    ·    %+.2f °C/s" % [chamber.temp,chamber.rate],17,TEXT)
		label(1113,704,"%.1f kW generated    ·    %.1f kW removed" % [chamber.heat,chamber.cool],14,TEXT,304)
		label(1113,730,"Inspect Cooling (3) for pump limits.",14,MUTED,304)


# Keep the selection fixed while the pointer travels to a different deck
# or to a load in the list. Hovering a line still gives its route details.
func _cooling_inspector(s: Ship) -> void:
	var circuit := Cooling.new(s,selected)
	var title := "COOLING   /   "+("PAUSED" if paused or s.conflicts else "LIVE")
	label(1113,163,title,14,MINT)
	var origin := selected
	if s.parts[selected].kind=="fins":
		for id in s.parts:
			if s.peer(id,"loop")==selected:
				origin = id
				break
	if s.peer(origin,"loop"):
		button("route_%d_loop" % origin,"Edit route",1306,143,111,30,false,14)
	if circuit.shares.size()>1:
		_split_cooling(s,circuit)
		return
	var limited := circuit.pump_shortfall>0.001 or circuit.radiator_shortfall>0.001
	if circuit.radiator:
		var fins: Dictionary = s.parts[circuit.radiator]
		limited = limited or fins.need>fins.limit
	label(1113,194,circuit.headline,22,RED if circuit.fault else (GOLD if limited else TEXT),305)
	label(1113,216,circuit.note,14,MUTED,305)
	label(1113,241,"REQUEST  /  CAPACITY     ·     kW",13,MUTED)
	var scale_kw := 1.0
	for id in [circuit.pump,circuit.radiator]:
		if id:
			scale_kw = maxf(scale_kw,maxf(s.parts[id].need,s.parts[id].limit))
	var stop := Cooling.trace(s,selected) if not circuit.radiator and s.peer(selected,"loop") else {}
	if stop and (stop.blocked or stop.id in [selected,circuit.pump]):
		stop = {} # Existing pump card already links to this part.
	if not circuit.pump and circuit.pumps:
		# A pump with spare capacity can't serve another pump's loads.
		# Sum the individually capped requests instead of pooling ratings.
		var total := 0.0
		for id in circuit.pumps:
			total += s.parts[id].need
		var sent: float = s.parts[circuit.radiator].need
		box(Rect2(1113,250,304,107),PANEL,EDGE)
		label(1125,280,"%.1f kW requested at %d pumps" % [total,circuit.pumps.size()],16,TEXT,280)
		label(1125,309,"%.1f kW held back by pump limits" % (total-sent),14,GOLD if total>sent else MUTED,280)
		label(1125,334,"%.1f kW requested from radiator" % sent,14,MINT,280)
	else:
		_cooling_meter(s,circuit.pump,250,scale_kw,"Pump",circuit.pumps.size(),stop)
	_cooling_meter(s,circuit.radiator,365,scale_kw,"Radiator",circuit.pumps.size(),stop if circuit.pump else {})
	if circuit.pump:
		var pump: Dictionary = s.parts[circuit.pump]
		var values := [pump.flow,circuit.pipe_loss,pump.cool]
		for i in 3:
			var x := 1113+i*106
			label(x,504,"%.1f" % values[i],21,[TEXT,GOLD,MINT][i],86)
			label(x,525,["Allocated","Pipe loss","Removed"][i],14,MUTED)
			if i<2:
				label(x+79,504,"−" if i==0 else "=",19,MUTED)
	elif circuit.pumps:
		var fins: Dictionary = s.parts[circuit.radiator]
		label(1113,501,"%.1f kW shared   •   %.1f kW removed" % [minf(fins.need,fins.limit),fins.cool],16,MINT,305)
		var policy := "Flow is split in proportion to demand."
		for id in circuit.pumps:
			for box_id in s.routes[id].loop.boxes:
				if s.parts[box_id].get("panel",{}).get("allocation","limits")!="limits":
					policy = "Manifold %02d sets the flow split." % box_id
		label(1113,524,policy,14,MUTED,305)
	elif circuit.radiator:
		label(1113,504,"No pump is feeding these fins.",16,MUTED)
	else:
		label(1113,502,"%.1f kW of heat generated" % s.parts[selected].heat,17,TEXT)
		label(1113,525,"Only passive cooling is available.",14,GOLD)
	_cooling_rows(s,circuit)


func _split_cooling(s: Ship,circuit: Cooling) -> void:
	var load: Dictionary = s.parts[selected]
	label(1113,194,circuit.headline,22,TEXT,305)
	label(1113,216,circuit.note,14,MUTED,305)
	box(Rect2(1113,239,304,81),PANEL,EDGE)
	label(1126,265,"%s %02d" % [KIT[load.kind].title,selected],17,TEXT,280)
	label(1126,298,"%.2f kW asked    ·    %.2f removed" % [load.need,load.cool],15,MINT,280)
	label(1113,353,"PUMP CONTRIBUTIONS   /   kW",14,MINT)
	var pages := ceili(circuit.pumps.size()/3.0)
	cooling_page = clampi(cooling_page,0,pages-1)
	if cooling_page:
		button("cool_prev","‹",1345,332,32,30)
	if cooling_page+1<pages:
		button("cool_next","›",1385,332,32,30)
	for i in range(3*cooling_page,mini(circuit.pumps.size(),3*cooling_page+3)):
		var id := circuit.pumps[i]
		var share: Dictionary = circuit.shares[id]
		var y := 370+96*(i%3)
		_cooling_link(id,Rect2(1113,y,304,88))
		label(1125,y+24,"Pump %02d    ·    %.0f%% of request" % [id,100*share.weight],16,TEXT,260)
		label(1125,y+49,"%.2f asked    ·    %.2f removed" % [share.need,share.cool],15,MINT,278)
		var branch := Cooling.new(s,id)
		label(1125,y+73,branch.headline,14,GOLD if branch.fault or branch.pump_shortfall+branch.radiator_shortfall>0.001 else MUTED,278)
	label(1113,682,"Each path pays its own pipe losses.",14,MUTED,304)
	button("cool_part_%d" % circuit.selector,"Inspect Manifold %02d   →" % circuit.selector,1113,706,304,40,false,15)


func _cooling_link(id: int,rect: Rect2) -> void:
	var over := rect.has_point(pointer)
	if id!=selected:
		buttons["cool_part_%d" % id] = rect
	box(rect,FACE if over and id!=selected else PANEL,MINT if id==selected else (GOLD if over else EDGE))
	if id!=selected:
		label(rect.end.x-19,rect.position.y+24,"›",19,GOLD if over else MINT)


func _cooling_meter(s: Ship,id: int,y: int,scale_kw: float,stage: String,count: int,stop: Dictionary) -> void:
	var rect := Rect2(1113,y,304,107)
	if not id:
		if stop:
			_cooling_link(stop.id,rect)
			label(1125,y+27,ServiceStatus.location(s,stop),16,GOLD,265)
			label(1125,y+55,stop.action,14,TEXT,280)
			label(1125,y+82,"Click to locate the port",14,MINT)
			return
		box(rect,PANEL,EDGE)
		label(1125,y+29,stage+" unavailable",17,GOLD)
		if stage=="Pump":
			label(1125,y+59,"A powered pump pulls heat from one",14,MUTED)
			label(1125,y+81,"machine or a group on a manifold.",14,MUTED)
		else:
			label(1125,y+59,"Route the pump outlet to a radiator.",14,MUTED)
			label(1125,y+81,"A manifold can join several pumps.",14,MUTED,280)
		return
	var p: Dictionary = s.parts[id]
	_cooling_link(id,rect)
	label(1125,y+25,"%s %02d" % [stage,id],17,TEXT)
	var amount := "%.1f / %.1f" % [p.need,p.limit]
	draw_string(ThemeDB.fallback_font,Vector2(1242,y+25),amount,HORIZONTAL_ALIGNMENT_RIGHT,145,17,TEXT)
	var capacity: float = 280*p.limit/scale_kw
	var request: float = 280*p.need/scale_kw
	var excess: float = p.need-p.limit
	box(Rect2(1125,y+37,280,8),EDGE)
	box(Rect2(1125,y+37,minf(capacity,request),8),MINT)
	if excess>0:
		box(Rect2(1125+capacity,y+37,request-capacity,8),RED)
	box(Rect2(1124+capacity,y+33,2,16),TEXT)
	var margin := "%.1f kW spare" % -excess if excess<0 else "%.1f kW short" % excess
	if not p.limit:
		margin = "No flow"
	elif absf(excess)<0.05:
		margin = "At capacity"
	label(1125,y+69,margin,15,GOLD if excess>0.001 or not p.limit else MINT,135)
	var context := "Exposed fins" if p.row>=5 else "Inside hull"
	var detail := "Dial %.0f%%    •    %.1f kW rejected" % [p.dial*100,p.cool]
	if p.kind=="pump":
		var valve: float = s.routes[id].loop.regulation if s.peer(id,"loop") else 0.0
		context = "%.0f%% outlet transfer" % (s.reach(id,"loop")*100)
		if valve<1.0 and s.endpoint(id,"loop"):
			context = "%.0f%% pipe · %.0f%% valve" % [s.reach(id,"loop")*100,valve*100]
		detail = "Power %.1f / %.1f kW   •   %.0f%% condition" % [p.kw,p.want,p.health*100]
	elif count>1:
		context += "   ·   %d pumps" % count
	label(1262,y+69,context,14,MUTED,144)
	label(1125,y+94,detail,14,TEXT,280)


func _cooling_rows(s: Ship,circuit: Cooling) -> void:
	if circuit.standby:
		var paths := circuit.standby
		cooling_page = clampi(cooling_page,0,paths.size()-1)
		var path: Dictionary = paths[cooling_page]
		label(1113,560,"RETURN PATH   ·   %d %s" % [path.count,"LOAD" if path.count==1 else "LOADS"],14,MINT)
		if cooling_page:
			button("cool_prev","‹",1345,537,32,30)
		if cooling_page+1<paths.size():
			button("cool_next","›",1385,537,32,30)
		box(Rect2(1113,574,304,121),PANEL,EDGE)
		label(1126,599,"Manifold %02d   /   Input %s" % [path.box,path.jack],16,TEXT,280)
		label(1126,625,"%s   →   %s   →   Pump %02d   ·   Selected" % [path.jack,path.via,path.active],15,MINT,280)
		label(1126,650,"%s   →   %s   →   Pump %02d   ·   Standby" % [path.jack,path.outlet,circuit.pump],15,MUTED,280)
		label(1126,680,"On %s, choose Via %s or Split for both." % [path.jack,path.outlet],14,TEXT,280)
		button("cool_part_%d" % path.box,"Inspect Manifold %02d   →" % path.box,1113,706,304,40,false,15)
		return
	if circuit.return_line and not circuit.loads:
		var upstream: int = circuit.return_line.id
		label(1113,560,"RETURN PIPE",14,MINT)
		button("cool_part_%d" % upstream,"Inspect "+Ship.Layout.label(s,upstream)+"   →",1113,576,304,40,false,15)
		return
	var shared := not circuit.pump and circuit.radiator!=0
	var ids := circuit.pumps if shared else circuit.loads
	var pages := ceili(ids.size()/3.0)
	cooling_page = clampi(cooling_page,0,maxi(0,pages-1))
	var header := "PUMPS" if shared else "HEAT SOURCES"
	label(1113,560,header+"   /   kW",14,MINT)
	if pages>1:
		if cooling_page:
			button("cool_prev","‹",1295,537,32,30)
		label(1336,558,"%d / %d" % [cooling_page+1,pages],14,TEXT,43)
		if cooling_page+1<pages:
			button("cool_next","›",1385,537,32,30)
	elif shared and ids:
		label(1308,560,"Click to trace",13,MUTED)
	elif circuit.pump and ids:
		var trend := "Cooling down" if circuit.cooling else "Temps steady"
		if circuit.warming:
			trend = "%d warming up" % circuit.warming
		label(1304,560,trend,14,GOLD if circuit.warming else MINT,113)
	elif not ids:
		label(1113,596,"No open connections.",15,MUTED)
	for i in range(cooling_page*3,mini(ids.size(),cooling_page*3+3)):
		var id := ids[i]
		var p: Dictionary = s.parts[id]
		var y := 573+60*(i%3)
		_cooling_link(id,Rect2(1113,y,304,54))
		label(1125,y+21,"%s %02d" % [KIT[p.kind].title,id],15,TEXT,120)
		if shared:
			label(1248,y+21,"%.1f allocated" % p.flow,14,MINT,144)
			label(1125,y+43,"%.1f asked   •   %.1f capacity   •   %.1f removed" % [p.need,p.limit,p.cool],14,MUTED,278)
		else:
			label(1248,y+21,"%.0f °C" % p.temp,14,RED if p.trip else TEXT,60)
			label(1310,y+21,"%+.2f °C/s" % p.rate,14,GOLD if p.rate>=0.005 else MINT,86)
			var share: Dictionary = circuit.contributions.get(id,{})
			if share and share.weight<0.99999:
				label(1125,y+43,"%.0f%%   ·   %.2f asked   ·   %.2f removed" % [100*share.weight,share.need,share.cool],14,MINT,278)
			else:
				label(1125,y+43,"%.1f asked   •   %.1f heat   •   %.1f removed" % [p.need,p.heat,p.cool],14,MUTED,278)


func _balance_info(s: Ship,focus: int) -> void:
	# A one-metre scale makes small changes visible without moving the
	# actual centre marker on the hull. The tick is the pre-move position.
	var z := s.cg_z*Hull.METRES
	var old := ship.cg_z*Hull.METRES
	var span := maxf(1,ceilf(maxf(absf(z),absf(old))))
	label(1113,335,"CENTRE OF MASS    /    %.1f t" % s.mass,14,MUTED)
	var where := "On centreline" if absf(z)<0.005 else "%.2f m %s" % [absf(z),"port" if z<0 else "starboard"]
	label(1113,366,where,20,GOLD)
	label(1113,397,"PORT",12,MUTED)
	label(1239,397,"±%.0f m" % span,12,MUTED)
	label(1343,397,"STARBOARD",12,MUTED)
	box(Rect2(1122,414,286,2),EDGE)
	for i in 9:
		box(Rect2(1122+i*35.75,409,1,12),MUTED)
	box(Rect2(1264,404,2,22),TEXT)
	if preview:
		box(Rect2(1264+143*old/span,403,2,24),MINT)
	draw_circle(Vector2(1265+143*z/span,415),6,GOLD,true,-1,true)
	var info := "Pitch, yaw and roll share gyro authority."
	if focus:
		var tonnes := s.part_mass(focus)
		var weight := "%.1f t" % tonnes if tonnes>=1 else "%.0f kg" % (tonnes*1000)
		info = "%s %02d    •    %s    /    %.2f%%" % [KIT[s.parts[focus].kind].title,focus,weight,tonnes/s.mass*100]
	label(1113,456,info,15,TEXT,305)
	if preview:
		var shift := "No lateral shift" if absf(z-old)<0.0005 else "%.1f cm %s" % [absf(z-old)*100,"port" if z<old else "starboard"]
		label(1113,483,"%s    /    Trim loss %+.2f pts" % [shift,(ship.balance-s.balance)*100],14,MINT,305)
	else:
		label(1113,483,"Next gyro at 5 kW    +%.2f kN·m" % s.next_gyro_gain(),14,MUTED,305)


func _level_switch(row: int,level: int,y: int) -> void:
	label(1113,y+22,"D%02d" % (row+1),15,MINT)
	button("floor","Floor",1167,y,117,33,level==0,15)
	button("ceiling","Ceiling",1291,y,125,33,level==1,15)


func _space_preview() -> void:
	var run := draft.run()
	var old := draft.old_run()
	var limit: int = run.tray_limit
	var peak: int = run.tray_peak
	var space := preview.space
	_level_switch(deck,draft.level(deck),317)
	label(1113,372,"Peak slots   •   line uses %d" % run.slots,14,TEXT,187)
	label(1300,372,"%d/%d → %d/%d" % [old.tray_peak,old.tray_limit,peak,limit],16,RED if peak>limit else (GOLD if peak==limit else MINT),107)
	label(1113,395,"Crowding loss",14,TEXT)
	label(1258,395,"%.1f → %.1f pts" % [old.crowding_loss*100,run.crowding_loss*100],15,RED if run.excess else MINT,159)
	label(1113,416,"Bridge loss",14,TEXT)
	label(1258,416,"%.1f → %.1f pts" % [old.bridge_loss*100,run.bridge_loss*100],15,GOLD if run.bridge_loss else MINT,159)
	if prior_view.has("section"):
		var section: Dictionary = prior_view.section
		var current := original_load()
		label(1113,437,"Original crossing" if section.has("gate") else "Original support",14,TEXT)
		var change := "%d → %d / %d" % [section.used,current.used if current else 0,section.limit]
		label(1298,437,change,15,diagram.space_color(current) if current else MINT,119)
	else:
		label(1113,437,"Crowded lines on ship",14,TEXT)
		label(1310,437,"%d → %d" % [ship.space.crowded,space.crowded],15,RED if space.crowded>ship.space.crowded else MINT)
	box(Rect2(1113,445,302,1),EDGE)
	label(1113,466,"Supports    %+.1f m" % (space.metres-ship.space.metres),15,TEXT)
	label(1276,466,"Bridges    %+d" % (space.bridge_count-ship.space.bridge_count),15,TEXT)
	var delta := space.kg-ship.space.kg
	label(1113,491,"Support mass",16,TEXT)
	label(1282,491,"%+.1f kg" % delta,18,GOLD if delta>0.05 else MINT,136)


func _node_header(area: Dictionary) -> void:
	var bridge: bool = area.has("bridge")
	label(1113,161,("TRAY BRIDGE" if bridge else "TRAY BRANCH")+"    /    D%02d" % (area.deck+1),14,GOLD if bridge else MINT)
	if ship.space.crowded:
		button("busiest","Find worst",1320,141,97,29,false,13)
	var summary := "%d separate lines" % area.members.size()
	if area.members.size()<2:
		summary = "Empty trays" if not area.members else ("One line crosses itself" if area.over and area.under else "One line and a tray")
	label(1113,194,summary,21,TEXT)
	var counts := {"feed":0,"loop":0,"reactor":0,"fuel":0}
	for member in area.members:
		counts[Sockets.family(member.port)] += 1
	label(1113,218,"%d power" % counts.feed,14,GOLD)
	label(1190,218,"%d coolant" % counts.loop,14,MINT)
	label(1277,218,"%d reactor" % counts.reactor,14,Color("c1a9ff"))
	label(1364,218,"%d H₂" % counts.fuel,14,diagram.HYDROGEN)
	var note := "Only equipment connects the lines."
	if bridge:
		note = "Over %d    •    Under %d    •    %d kg bridge" % [area.over.size(),area.under.size(),Ship.ServiceSpace.BRIDGE_KG]
	label(1113,241,note,14,MUTED,305)


func _tray_builder() -> void:
	label(1113,163,"LAY TRAY    /    D%02d" % (deck+1),15,MINT)
	_level_switch(deck,tray_level,181)
	label(1113,252,"NEXT SECTION",13,MUTED)
	var ready := tray_offer.has("section")
	label(1113,288,"%.1f m" % tray_offer.length if ready else "—",25,TEXT)
	label(1267,288,"%+.1f kg" % tray_offer.kg if ready else "—",23,GOLD if ready and tray_offer.kg>0.05 else MINT,151)
	label(1113,313,"Length",14,MUTED)
	label(1267,313,"Added mass",14,MUTED)
	label(1113,351,"New bridges",16,TEXT)
	label(1345,351,"%+d" % tray_offer.bridges if ready else "—",16,TEXT)
	var hint := "Choose a start point"
	var ink := MINT
	if tray_anchor.is_finite():
		hint = "Choose an end point"
	if ready:
		hint = "Clear to install"
		if tray_offer.issue:
			ink = RED
			hint = tray_offer.issue.why+"   /   Draft"
		elif tray_offer.held:
			ink = GOLD
			hint = "Holds a hatch open"
		elif tray_offer.bridges:
			ink = GOLD
			hint = "Crossing needs a bridge"
	elif tray_offer.has("overlap"):
		hint = "Already installed"
		ink = GOLD
	label(1113,393,hint,17,ink,304)
	box(Rect2(1093,420,347,1),EDGE)
	label(1113,451,"PERMANENT SUPPORTS",13,MINT)
	label(1113,484,"1 m wide    •    5 slots    •    8 kg/m",16,TEXT)
	label(1113,520,"The tray stays when you remove",15,MUTED)
	label(1113,542,"the last cable or pipe.",15,MUTED)
	label(1113,584,"Press P while connecting ports to",15,TEXT)
	label(1113,606,"try routing along existing trays.",15,TEXT)
	box(Rect2(1093,645,347,1),EDGE)
	label(1113,677,"ALL SUPPORTS ON SHIP",13,MUTED)
	label(1113,712,"%.1f m    /    %.1f kg" % [ship.space.metres,ship.space.kg],18,TEXT)


func _tray_controls() -> void:
	box(Rect2(0,764,1440,136),INK)
	box(Rect2(0,764,1440,2),EDGE)
	var info := "Click the deck to start a tray, then click each bend. You can also drag out the first section."
	var detail := GRID_HELP if route_step else "G cycles the grid. Shift+S snaps to existing supports, the centreline and 45° turns."
	var color := TEXT
	if tray_anchor.is_finite():
		info = "Click to install the next section. Right-click to start elsewhere. Esc finishes and keeps installed sections."
		detail = "Each section is saved as you lay it. Ctrl+Z undoes one section."
	if tray_offer.get("issue",{}):
		info = "Click to keep this section as a draft. Clear the conflict before resuming the ship."
		detail = "Leave 0.5 m from the centre to each casing. Cross a wall at a hatch or transit."
		color = RED
	elif tray_offer.get("held",false):
		info = "This tray will hold the hatch open even when empty. Use a sealed transit to preserve isolation."
		color = GOLD
	elif tray_offer.get("overlap",false):
		info = "A permanent tray is already here. Start at its end to extend it."
		color = GOLD
	elif hand:
		info = "Drag the plan to look around. Turn Pan off to keep building."
	if button_at(pointer)=="route_grid":
		detail = GRID_HELP
	label(22,792,info,17,color,1390)
	label(22,815,detail,15,MUTED,1390)
	button("tray_restart","New start",22,833,144,46)
	button("grid_snap","Rails   Shift+S" if route_step else "Snap   Shift+S",176,833,157,46,tray_snap)
	button("tray_done","Done    Esc",1254,833,164,46,true)


func _support_summary(area: Dictionary) -> void:
	var line := traced_line()
	if not line and area.members.size()==1:
		line = area.members[0]
	var totals := ship.space.support_lengths(deck,tray_level)
	var used := ship.space.support_lengths(deck,tray_level,line) if line else {}
	box(Rect2(1113,546,304,1),EDGE)
	label(1113,571,"D%02d   /   %s" % [deck+1,"CEILING" if tray_level else "FLOOR"],14,MINT)
	label(1260,571,"Total",14,MUTED)
	label(1341,571,"This line" if line else "In use",14,MUTED)
	for i in 2:
		var y := 599+29*i
		var key := "automatic" if i else "permanent"
		var ink: Color = diagram.LIVE if i else diagram.ICE
		for side in [-6,6]:
			var a := Vector2(1114,y-5+side)
			if i:
				draw_dashed_line(a,a+Vector2(32,0),ink,1.6,5)
			else:
				draw_line(a,a+Vector2(32,0),ink,1.6)
		if not i:
			for x in [1115,1125,1135,1145]:
				draw_line(Vector2(x,y-11),Vector2(x,y+1),ink,1.2)
		label(1156,y,"Direct" if i else "Tray",15,ink)
		label(1260,y,"%.2f m" % totals[key],14,TEXT,80)
		var occupied: float = used[key] if line else totals[key]-(0 if i else totals.empty)
		label(1341,y,"%.2f m" % occupied,14,TEXT,80)
	var idle: float = totals.empty
	label(1113,661,"Empty tray    %.2f m    •    %.0f kg" % [idle,idle*Ship.ServiceSpace.KG_PER_M],15,GOLD if idle>0 else MUTED,305)
	label(1113,696,"Direct    %d slots    •    %d kg/m while in use" % [Ship.ServiceSpace.DIRECT,Ship.ServiceSpace.DIRECT_KG_PER_M],14,diagram.LIVE,305)
	label(1113,717,"Tray       %d slots    •    %d kg/m even empty" % [Ship.ServiceSpace.TRAY,Ship.ServiceSpace.KG_PER_M],14,diagram.ICE,305)
	label(1113,738,"Select dashed mounts to upgrade.",14,MUTED)


func _space_inspector() -> void:
	var area := inspected_section()
	_level_switch(deck,tray_level,252)
	if not area:
		label(1113,171,"NO SUPPORTS ON THIS LEVEL    /    D%02d" % (deck+1),15,MINT)
		label(1113,204,"Use Lay tray to start a new section.",15,TEXT)
		if ship.space.crowded:
			button("busiest","Find crowded lines",1113,310,302,40,true)
		return
	var count: int = area.members.size()
	if area.has("at"):
		_node_header(area)
	else:
		var c: Color = diagram.space_color(area)
		var type := "SHARED" if area.get("shared",false) else ("DIRECT" if area.limit==Ship.ServiceSpace.DIRECT else "TRAY")
		var title := "%s   /   D%02d" % [type,area.deck+1]
		if area.has("gate"):
			title = "%s    /    D%02d–%02d" % ["LIFT" if area.gate.x==Hull.LIFT else "HATCH",area.deck+1,area.deck+2]
		else:
			title += "    /    %.1f m" % (area.a.distance_to(area.b)*Hull.METRES)
		label(1113,161,title,14,MINT,201)
		if ship.space.crowded and area!=ship.space.busiest():
			button("busiest","Find worst",1320,141,97,29,false,13)
		label(1113,196,"%d line%s" % [count,"s" if count!=1 else ""],22,TEXT)
		label(1258,196,"%d / %d slots" % [area.used,area.limit],21,c,162)
		var total := maxi(area.used,area.limit)
		var step := 306.0/total
		for i in total:
			box(Rect2(1113+i*step,211,maxf(step-3,1),9),EDGE if i>=area.used else (RED if i>=area.limit else (GOLD if area.used>=area.limit else MINT)))
		var status := "Full" if area.used==area.limit else "Space available"
		if area.used>area.limit:
			status = "Over by %d slot%s" % [area.used-area.limit,"s" if area.used-area.limit!=1 else ""]
		label(1113,246,status,15,c)
		label(1263,246,"%d crowded on ship" % ship.space.crowded,14,MUTED,155)

	if count<=4 and not area.has("gate"):
		_support_summary(area)
	if count==0:
		label(1113,331,"EMPTY SUPPORTS",14,MINT)
		label(1113,365,"Connect ports and press P to try",16,TEXT)
		label(1113,388,"using this tray.",16,TEXT)
		label(1113,438,"The steel stays until you remove it.",15,MUTED,305)
		return
	var first := clampi(tray_page,0,maxi(count-PAGE_SIZE,0))
	if count>PAGE_SIZE:
		button("tray_prev","↑",1343,287,34,25,false,16)
		button("tray_next","↓",1383,287,34,25,false,16)
		label(1113,305,"%d–%d of %d    /    Scroll for more" % [first+1,first+PAGE_SIZE,count],13,MUTED)
	else:
		label(1113,305,"Hover to trace a line. Click to reroute.",13,MUTED)
	for i in mini(PAGE_SIZE,count-first):
		var member: Dictionary = area.members[first+i]
		var run: Dictionary = ship.routes[member.id][member.port]
		var code := "route_%d_%s" % [member.id,member.port]
		var y := 314+56*i
		var rect := Rect2(1113,y,304,51)
		buttons[code] = rect
		var over := rect.has_point(pointer)
		var color: Color = diagram.service_color(member.port)
		box(rect,FACE if over else PANEL,color if over else EDGE)
		box(Rect2(1113,y,4,51),color)
		var caption := _run_caption(ship,member.id,member.port)
		label(1126,y+20,caption,15,TEXT,264)
		label(1394,y+23,"›",21,color)
		var lane := "%d slot%s" % [member.slots,"s" if member.slots!=1 else ""]
		if area.has("at"):
			if area.has("bridge"):
				lane = "Over" if member in area.over else ("Under" if member in area.under else "Turn")
			elif member.through:
				lane = "Through"
			else:
				lane = "End" if member.arms.size()==1 else "Turn"
		label(1126,y+40,"%s   •   %s" % [Ship.port_name(member.port).capitalize(),lane],13,color,148)
		if area.has("bridge"):
			var local := Ship.ServiceSpace.fitting_loss(run,deck)*100 if member in area.over else 0.0
			label(1280,y+40,"Here  −%.1f pts" % local if local else "No loss here",14,GOLD if local else MINT,130)
		elif area.has("at"):
			_arm_symbol(Vector2(1304,y+34),member.arms,color)
			label(1331,y+40,"%d slot%s" % [member.slots,"s" if member.slots!=1 else ""],14,MUTED)
		else:
			var loss: float = (run.clear_eff-run.eff)*100
			var reason := "Bridge" if run.bridge_count else "Crowding"
			if run.bridge_count and run.excess:
				reason = "Both"
			label(1280,y+40,"%s  −%.1f pts" % [reason,loss] if loss>0 else "No extra loss",14,RED if run.excess else (GOLD if loss>0 else MINT),130)


func _link_info() -> void:
	var length := 0.0
	for i in range(1,link_path.size()):
		length += link_path[i-1].distance_to(link_path[i])*Hull.METRES
	var level := int(deck in link_ceilings)
	label(1113,335,"NEW RUN    /    D%02d    /    %s" % [deck+1,"CEILING" if level else "FLOOR"],14,MINT)
	label(1113,369,"%.1f m along this deck" % length if not link_blocked else "Path obstructed",20,RED if link_blocked else TEXT)
	label(1113,394,"%d node%s on this run    •    Uses %s" % [link_nodes.size(),"s" if link_nodes.size()!=1 else "","2 slots" if Sockets.family(tool)=="loop" else "1 slot"],15,MUTED,304)
	box(Rect2(1113,411,303,1),EDGE)
	var area := ship.space.tray_at(deck,link_aim,level) if link_aim.is_finite() else {}
	if area:
		var name := "Shared clearance" if area.get("shared",false) else ("Direct mounts" if area.limit==Ship.ServiceSpace.DIRECT else "Tray")
		label(1113,439,"%s    •    %d / %d slots used" % [name,area.used,area.limit],15,diagram.space_color(area),304)
	else:
		label(1113,439,"Direct mounts    •    2 slots    •    3 kg/m",15,diagram.LIVE,304)
	label(1113,475,"Hover a free port for the full route.",15,TEXT,304)


func _route_info(s: Ship,focus: int) -> void:
	if tool in Ship.PORTS and not occupied and not preview:
		_link_info()
		return
	# Prefer the hovered fitting's active layer. With no selection, show
	# the longest run on this deck so that the figures have a visible subject.
	var best := -1.0
	var origin := 0
	var via := ""
	for id in s.routes:
		for port in s.routes[id]:
			var run: Dictionary = s.routes[id][port]
			if focus and focus!=id and focus!=run.to:
				continue
			if not focus and (not run.plans.has(viewed_deck()) or (layer!=Sockets.family(port) and layer!="ship")):
				continue
			var score: float = run.length+(500 if Sockets.family(port)==layer else 0)+(200 if id==focus else 0)
			if score>best:
				best = score
				origin = id
				via = port
	if draft:
		origin = draft.origin
		via = draft.port
	elif line_hover:
		origin = line_hover.id
		via = line_hover.port
	elif occupied:
		origin = occupied.id if s.peer(occupied.id,tool) else 0
		via = tool
	elif preview and tool in Ship.PORTS:
		origin = ghost if s.peer(ghost,tool) else 0
		via = tool
	elif on_socket():
		origin = 0
		for id in s.routes:
			for port in s.routes[id]:
				var candidate: Dictionary = s.routes[id][port]
				if (id==hover and candidate.from_socket==hover_key) or (candidate.to==hover and candidate.to_socket==hover_key):
					if not origin or candidate.length>s.routes[origin][via].length:
						origin = id
						via = port
	if not origin:
		label(1113,337,"SERVICE RUNS",14,MUTED)
		label(1113,377,"No lines to measure",18,TEXT)
		label(1113,410,"Point at connected machinery to see",14,MUTED)
		label(1113,433,"the route through the ship.",14,MUTED)
		return
	if splitting and preview and not split_blocked:
		var a: Dictionary = s.routes[splitting.id][splitting.port]
		var b: Dictionary = s.routes[ghost][Sockets.family(splitting.port)]
		var old: Dictionary = ship.routes[splitting.id].get(splitting.port,{})
		label(1113,334,"PROPOSED ROUTE",14,MINT)
		label(1113,362,_run_caption(s,splitting.id,splitting.port),15,TEXT,300)
		label(1113,384,"Branch    %.1f m    /    %.1f%%" % [a.length,a.eff*100],14,MUTED)
		label(1113,413,_run_caption(s,ghost,Sockets.family(splitting.port)),15,TEXT,300)
		var side := "Port D" if Ship.controller(tool) else "Trunk"
		label(1113,435,"%s      %.1f m    /    %.1f%%" % [side,b.length,b.eff*100],14,MUTED)
		label(1113,465,"Through B    %.0f%%" % (100*Ship.fitting_eff(tool,"b")),14,GOLD)
		var note := "Full path    %.1f%% → %.1f%%" % [old.get("transfer",0.0)*100,a.transfer*100] if a.source else "Upstream path incomplete"
		label(1113,489,note,15,MINT if a.source else GOLD)
		return
	var run: Dictionary = s.routes[origin][via]
	var title := ServiceStatus.name_of(run)
	var kind := "MANUAL" if run.manual else ("RUN" if focus or line_hover else "LONGEST RUN")
	if run.plans.has(viewed_deck()):
		title += "  /  Ceiling" if viewed_deck() in run.ceilings else "  /  Floor"
	label(1113,334,kind+"   /   "+title.to_upper(),13,MUTED,222)
	label(1343,334,"%.1f m" % snappedf(run.length,0.1),17,MINT,76)
	label(1113,360,_run_caption(s,origin,via),16,TEXT,304)
	var stop := ServiceStatus.trace(s,origin,via)
	if stop:
		var blocked := ServiceStatus.blocks_leg(stop,origin,via)
		_line_diagnosis(s,stop,389,blocked)
		label(1113,480,"Check clearance" if blocked else "%.1f%% line efficiency" % (100*run.eff),15,RED if blocked else MUTED,185)
		if not tool:
			button("route_%d_%s" % [origin,via],"Edit route",1304,454,114,40,true)
		return
	# Count diagonals once at their actual length. Vertical legs include
	# both port-to-tray drops, even on a route with no deck crossing.
	# Reconcile the two displayed tenths with the displayed total.
	var rise_metres := snappedf(run.axes.y,0.1)
	var lengths := [maxf(0,snappedf(run.length,0.1)-rise_metres),rise_metres]
	for i in 2:
		var y := 389+24*i
		var tint: Color = [MINT,Color("c1a9ff")][i]
		label(1113,y,["Along decks","Rises & drops"][i],14,tint,107)
		box(Rect2(1224,y-9,104,6),FACE)
		box(Rect2(1224,y-9,104*lengths[i]/maxf(run.length,0.0001),6),tint)
		label(1344,y,"%.1f m" % lengths[i],14,TEXT,74)
	var rise := "Port to tray, plus %d deck crossing%s." % [run.crossings.size(),"s" if run.crossings.size()!=1 else ""]
	if run.crossings.is_empty():
		rise = "Same deck · Ports sit above or below the tray." if run.axes.y>0.01 else "Same deck and height."
	label(1113,439,rise,14,MUTED,304)
	var note := "%.1f%% line efficiency" % (100*run.eff)
	if run.boxes or not run.source:
		note = "%.1f%% leg  /  %.1f%% total" % [100*run.eff,100*run.transfer] if run.source else ("Branch isolated" if not run.regulation else "Path offline")
	if via=="fuel":
		note = "%.1f%% max flow" % (100*s.fuel_limit(origin))
	if preview and ship.routes.has(origin) and ship.peer(origin,via)==run.to:
		note += "     %+.1f m" % (run.length-ship.routes[origin][via].length)
	label(1113,480,note,15,MUTED,305 if tool else 185)
	if not tool:
		button("route_%d_%s" % [origin,via],"Edit route",1304,454,114,40,true)


func _fitting_loss(kind: String) -> String:
	var straight := roundi((1.0-Ship.fitting_eff(kind,"b"))*100)
	var turn := roundi((1.0-Ship.fitting_eff(kind,"a"))*100)
	if straight==turn:
		return "%d%% loss per path" % straight if straight else "No extra loss"
	return "B −%d%%    /    A & C −%d%%" % [straight,turn]


const INPUT_COLORS := [MINT,GOLD,Color("b9a3ff"),Color("91cffb")]


func _power_inputs(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var slots := Sockets.trunks(p)
	label(1113,158,"PANEL %02d  ·  LIVE INPUTS" % id,14,TEXT,156)
	_reading(158,"%.2f / %.2f kW" % [p.kw,p.requested_kw],RED if p.kw+0.001<p.requested_kw else MINT,146)
	box(Rect2(1113,291,304,7),FACE)
	var x := 1113.0
	for i in slots.size():
		var slot: String = slots[i]
		var tint: Color = INPUT_COLORS[i]
		var name := Sockets.slot_name(p,slot)
		var y := 185+i*57 if slots.size()==2 else (180+i*40 if slots.size()==3 else 187+i*28)
		var run: Dictionary = s.routes[id].get(slot,{})
		var source := "Free input"
		var note := "Connect a power outlet"
		if run:
			source = Ship.Layout.label(s,run.to)
			note = "Offline"
			var buses := {}
			for path in run.paths:
				if path.bus:
					buses[path.bus] = true
			if not p.on or Sockets.closed(p,slot):
				note = "Isolated"
			elif buses:
				var bus: Dictionary = s.parts[buses.keys()[0]]
				var device := "Source" if run.to==buses.keys()[0] else Ship.Layout.label(s,buses.keys()[0])
				note = "%s %.1f / %.1f kW" % [device,bus.kw,bus.limit]
				if buses.size()>1:
					note = "%d live sources" % buses.size()
				if slot not in p.active_inputs:
					note = "Standby   ·   "+note
				elif p.kw:
					note = "%.0f%% now   ·   " % (100*p.intake[slot]/p.kw)+note
		box(Rect2(1113,y-13,3,18 if slots.size()==4 else 34),tint)
		label(1124,y,name+"  ←  "+source,15,tint,205)
		_reading(y,"%.2f kW" % p.intake[slot],TEXT,85)
		if slots.size()<4:
			label(1124,y+17,note,13,MUTED,292)
		if p.kw:
			var width: float = 304*p.intake[slot]/p.kw
			box(Rect2(x,291,width,7),tint)
			x += width


func _live_inputs(s: Ship,id: int) -> int:
	var p: Dictionary = s.parts[id]
	var count := 0
	for slot in Sockets.trunks(p):
		var run: Dictionary = s.routes[id].get(slot,{})
		if not Sockets.closed(p,slot) and run.get("paths",[]).any(func(path): return path.bus!=0):
			count += 1
	return count


func _supply_controls(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var slots := Sockets.trunks(p)
	if slots.size() in [0,4]:
		label(1113,344,"NO INPUT" if not slots else "NO OUTPUT",16,GOLD)
		label(1113,377,"All four ports face the same way.",16,TEXT)
		label(1113,402,"Change a free port’s direction below.",14,MUTED,304)
		return
	var ranked: bool = p.panel.get("source_priority",false)
	var order_list := s.source_order(id)
	button("source_manual","Target mix",1113,314,147,30,not ranked,14)
	button("source_priority","Input priority",1266,314,151,30,ranked,14)
	for i in slots.size():
		var slot: String = slots[i]
		var jack: String = p.panel.trunks[slot]
		var y := 349+i*34
		label(1123,y+21,jack.to_upper(),16,INPUT_COLORS[i])
		if ranked:
			var rank := order_list.find(jack)+1
			label(1155,y+21,"First choice" if rank==1 else "Backup %d" % (rank-1),14,TEXT)
			if slots.size()>1:
				button("source_"+jack,"#%d" % rank,1320,y,97,30,rank==1,14)
		else:
			var value: int = p.panel.mix[slot]
			label(1155,y+21,"%d%%" % value,15,TEXT)
			if slots.size()>1:
				button("less_"+jack,"−",1214,y,43,30,false,17)
				button("more_"+jack,"+",1263,y,43,30,false,17)
				button("prefer_"+jack,"100% on "+jack.to_upper(),1312,y,105,30,value==100,14)
	if slots.size()==2 and not ranked:
		button("share_half","50 / 50",1312,417,105,29,p.panel.mix[slots[0]]==50,14)
	var note := "Use spare inputs to cover shortfalls." if ranked else "Live inputs cover a failed feed."
	var detail := "Click a rank to promote it, or #1 to demote." if ranked else "± trades 10% with the largest other share."
	if not p.on:
		note = "Panel offline"
	elif not s.supplying(id):
		note = "No live input"
		detail = "Connect a live generator or pickup."
	elif _live_inputs(s,id)==1:
		note = "One live input"
		detail = "Connect another live feed for backup."
	elif p.mixing:
		note = "Mixing   ·   %.1f%% conversion loss" % (100*(1-Ship.PowerGrid.MIX_EFF))
	if p.kw+0.001<p.requested_kw:
		note = "%.2f kW short   ·   Check supplies" % (p.requested_kw-p.kw)
	label(1113,466,note,15,TEXT,304)
	label(1113,488,detail,13,MUTED,304)


func _branch_paths(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var trunk: String = Ship.BRANCHES[p.kind]
	var port := Sockets.service(trunk)
	var slots := Sockets.trunks(p)
	var output := trunk.ends_with("_out")
	var choose: bool = p.kind=="plasma_tap" and slots.size() in [2,3]
	var ranked: bool = choose and p.panel.get("source_priority",false)
	var manifold: bool = p.kind=="manifold"
	var divided: bool = manifold and p.panel.has("split")
	var weights := s.outlet_weights(id) if manifold else {}
	var total := 0
	for value in weights.values():
		total += value
	label(1113,162,"%d %s" % [slots.size(),"OUTPUTS" if output else "INPUTS"],15,MINT)
	_reading(162,"%.2f kW total" % (p.cool if port=="loop" else p.output),TEXT,152)
	for i in slots.size():
		var slot: String = slots[i]
		var y := 197+i*56
		var name := Sockets.slot_name(p,slot)
		var to: int = p[slot]
		var peer := Ship.Layout.label(s,to) if to else "Free"
		var rate := Ship.through_flow(p,slot)
		label(1113,y,name+("  →  " if output else "  ←  ")+peer,15,INPUT_COLORS[i],209)
		_reading(y,"%.2f kW" % rate,TEXT,92)
		var state := "Click the port below to connect it."
		var adjustable: bool = divided and slot in weights and weights.size()>1
		if to:
			var stop := ServiceStatus.trace(s,id,slot)
			var format := "%.1f m   ·   %.1f%% efficient" if adjustable else "%.1f m   ·   %.1f%% line efficiency"
			state = stop.reason if stop else format % [s.routes[id][slot].length,100*s.routes[id][slot].eff]
		if ranked:
			var jack: String = p.panel.trunks[slot]
			var rank := s.source_order(id).find(jack)+1
			button("source_"+jack,"#%d" % rank,1350,y+3,67,27,rank==1,14)
		if adjustable:
			var weight: int = weights[slot]
			var fraction := "%d/%d   ·   %.0f%%" % [weight,total,100.0*weight/total]
			button("outlet_"+name.to_lower(),fraction,1304,y+3,113,29,true,14)
		label(1113,y+22,state,14,MUTED,185 if adjustable else (231 if ranked else 304))
	var y := 190+slots.size()*56
	box(Rect2(1113,y,304,1),EDGE)
	if slots.size() in [0,4]:
		label(1113,y+24,"NO INPUT" if output!=slots.is_empty() else "NO OUTPUT",16,GOLD)
		label(1113,y+48,"Reverse a free port to complete the path.",14,MUTED,304)
	else:
		if choose:
			button("source_manual","Manual paths",1113,y+5,147,30,not ranked,14)
			button("source_priority","Input priority",1266,y+5,151,30,ranked,14)
			y += 42
		else:
			var caption := "SEND EACH BRANCH TO" if output else "SUPPLY EACH BRANCH FROM"
			label(1113,y+25,"ROUTE EACH RETURN" if manifold else caption,14,MUTED)
			y += 35
		for key in Ship.Distribution.JACKS:
			if Sockets.owns_line(p,key):
				continue
			var line := s.attached(id,Sockets.branch_key(p,key))
			var peer := Ship.Layout.label(s,line.id) if line else "Free"
			var via := Sockets.trunk_for(p,key)
			var name := Sockets.slot_name(p,via)
			label(1113,y+23,key.to_upper()+"  ·  "+peer,15,TEXT if line else MUTED,139 if manifold else 160)
			if manifold and not line and not Sockets.divided(p,key):
				label(1256,y+23,"No return connected",14,MUTED,161)
			elif manifold:
				var split := Sockets.divided(p,key)
				button("divert_"+key,"Via "+name+"  ⇄" if not split else "Via "+name,1256,y,82,35,not split,14)
				button("split_"+key,"Split",1344,y,73,35,split,15)
			elif slots.size()>1 and not ranked:
				button("divert_"+key,"Via "+name+"   ⇄",1276,y,141,35,true,15)
			else:
				label(1290,y+23,"Via "+name if name else "No input",15,MINT)
			y += 43
		if manifold:
			if divided:
				var note := "Click a fraction to change the split." if weights.size()>1 else ("Only one outlet has an open path." if weights else "No open path to a pump.")
				label(1113,460,note,15,TEXT if weights.size()>1 else GOLD,304)
				label(1113,482,"Via selects one outlet again.",14,MUTED,304)
			else:
				label(1113,460,"Via sends the whole return to one outlet.",14,TEXT,304)
				label(1113,482,"Split divides it across open outlets.",14,MINT,304)
		elif ranked:
			label(1113,460,"First running core feeds all outlets.",14,TEXT,304)
			label(1113,482,"Click a rank to promote it, or #1 to demote.",14,MUTED,304)
		else:
			if slots.size()>1:
				label(1113,460,"Click Via to switch paths without rewiring.",14,TEXT,304)
			label(1113,482,"Each branch uses one path at a time.",14,MUTED,304)
	box(Rect2(1092,507,348,1),EDGE)


func _distribution(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var k: String = p.kind
	var passive := k in Hull.PASSIVE
	var trunk: String = Ship.BRANCHES[k]
	var service := Sockets.service(trunk)
	var ink: Color = diagram.socket_color(trunk)
	var other := Ship.counterpart(k)
	var custom := not Sockets.standard(p)
	var count := Sockets.trunks(p).size()
	var mode: String = p.get("panel",{}).get("allocation","limits")
	# Priority and Shares allocate between competing inlets. When only
	# one return uses each outlet, put the inlet caps within reach instead.
	var solo: bool = k=="manifold" and count in [2,3]
	if solo:
		for jack in Sockets.JACKS:
			if not Sockets.owns_line(p,jack) and s.branch_order(id,jack).size()>1:
				solo = false
				break
	if solo:
		mode = "limits"
	var title := "%s %02d" % [KIT[k].title.to_upper(),id]
	if k=="junction" and count!=1:
		title = "OUTLET POWER" if count in [1,2,3] else "PORT DIRECTIONS"
	label(1113,536,title,15,ink,174)
	if k=="junction":
		button("guard","Guard %.0f °C  " % Ship.GUARD_TEMP+("ON" if p.panel.guard else "OFF"),1295,515,122,30,p.panel.guard,13)
	else:
		var meter := "OUTPUTS" if k=="plasma_tap" else "INPUTS"
		label(1310,536,"PASSIVE" if passive else meter,14,MUTED,107)
	if passive:
		label(1113,562,"Fitting loss    /    Square port to branch",14,MUTED,302)
	elif count in [0,4]:
		label(1113,567,"All four ports face the same way.",14,GOLD,304)
	elif solo:
		label(1113,566,"Inlet limits and port isolation",14,MUTED,304)
	else:
		button("mode_limits","Limits",1113,549,92,29,mode=="limits",14)
		button("mode_priority","Priority",1210,549,102,29,mode=="priority",14)
		button("mode_shares","Shares",1317,549,100,29,mode=="shares",14)
	var shared := false
	for i in (3 if passive else 4):
		var jack: String = Sockets.JACKS[i]
		var y := 571+i*43 if passive else 580+i*31
		var owner := Sockets.owns_line(p,jack)
		var key := Sockets.branch_key(p,jack)
		var input := key.ends_with("_in")
		var line := s.attached(id,key)
		var closed: bool = not passive and jack in p.panel.closed
		box(Rect2(1113,y,21,29),Color(ink,0.13))
		label(1118,y+20,jack.to_upper(),15,RED if closed else ink)
		var peer := "Free"
		if line:
			var other_id: int = p[line.port] if owner else line.id
			var child: Dictionary = s.parts[other_id]
			var name: String = {"junction":"Panel","aux":"Gen","drive":"Drive","field":"Coil","jet":"Jet",
				"fuel_tap":"Fuel","field_tap":"Field","plasma_tap":"Plasma","return_cross":"Cross","sink_cross":"Cross",
				"fuel_cross":"Cross","plasma_cross":"Cross","field_splice":"Splice"}.get(child.kind,KIT[child.kind].title)
			peer = "%s %02d" % [name,other_id]
			if not passive:
				var rate := Ship.through_flow(s.parts[line.id],line.port)
				if service=="feed" and child.kind=="pickup" and not owner:
					peer = "Start %02d" % other_id
				draw_string(ThemeDB.fallback_font,Vector2(1206,y+20),"%.1f kW" % rate,HORIZONTAL_ALIGNMENT_RIGHT,62,13,MINT if rate else MUTED)
		if not passive and not line:
			label(1142,y+20,"Free input" if input else "Free output",14,MUTED,105)
			button("input_"+jack,"Make output" if input else "Make input",1263,y,154,29,true,14)
			continue
		var capped: bool = mode!="limits" and not owner and p.panel.limits[jack]<100
		label(1142,y+(12 if capped else 20),peer,14,TEXT if line else MUTED,127 if passive else 73)
		if capped:
			label(1142,y+26,"Limit %d%%" % p.panel.limits[jack],12,GOLD,73)
		if passive:
			var loss := (1.0-Ship.fitting_eff(k,jack))*100
			label(1270,y+20,"Straight" if jack=="b" else "Turn",14,MUTED)
			label(1360,y+20,"%.0f%%" % loss,15,GOLD if loss else MINT)
		else:
			if owner:
				label(1279,y+20,"Input" if input else "Output",14,GOLD,55)
			elif mode=="limits":
				button("limit_"+jack,"%d%%" % p.panel.limits[jack],1275,y,58,29,p.panel.limits[jack]!=100,14)
			else:
				var peers := s.branch_order(id,jack)
				shared = shared or peers.size()>1
				if jack not in peers:
					label(1281,y+20,"Start" if line and not closed else "—",13,MUTED)
				elif peers.size()==1:
					label(1281,y+20,"Solo",14,MUTED)
				elif mode=="priority":
					var rank := peers.find(jack)+1
					button("rank_"+jack,"#%d" % rank,1275,y,58,29,rank==1,14)
				else:
					var weights: Dictionary = p.panel.get("weights",{})
					var total := 0
					for member in peers:
						total += weights.get(member,1)
					var weight: int = weights.get(jack,1)
					button("weight_"+jack,"%d / %d" % [weight,total],1275,y,58,29,weight!=1,14)
			var state := "Reopen" if closed else "Isolate"
			if closed and p.panel.closed[jack]:
				state = "Reset"
			button("isolate_"+jack,state,1340,y,77,29,closed,14)
		if passive:
			box(Rect2(1113,y+38,304,1),EDGE)
	var hint := "No meters or shutoffs" if passive else "Click a limit to cycle 100 / 75 / 50 / 25%"
	if mode=="priority":
		hint = "Click a rank to move it first, or #1 to go last."
	elif mode=="shares":
		hint = "Click a fraction to cycle 1–9 shares."
	if mode!="limits" and not shared:
		hint = "Two open inputs must share an outlet." if trunk.ends_with("_out") else "Two open outputs must share a supply."
		if count==2 and service!="feed" and p.panel.via.size()==1:
			hint = "Separate paths. Switch Via to share capacity."
	if solo:
		hint = "Priority and Shares apply to competing inputs."
	if count in [1,2,3]:
		label(1113,717,hint,13,MUTED,304)
	if custom:
		label(1113,745,"Disconnect a line to change its port direction.",13,MUTED,304)
		return
	var change := "Swap to %s   /   %.0f kg" % [KIT[other].title,KIT[other].mass*1000]
	if not passive and (not p.on or p.panel.closed):
		change = "Swap to %s and reopen all" % KIT[other].title
	button("swap",change,1113,724,304,32,false,14)


func _plan_info(s: Ship,focus: int) -> void:
	if mission and not s.conflicts and (not focus or (s.parts[focus].kind in ["cargo","bunk","air"] and tool not in Ship.PORTS and not on_socket())):
		_mission_flight(s)
		return
	var row := viewed_deck()
	var count := 0
	for p in s.parts.values():
		if p.row==row:
			count += 1
	var length: float = (Hull.SPANS[row][1][1]-Hull.SPANS[row][0][0])*Hull.METRES
	label(1113,537,"DECK %02d    /    %d FITTINGS" % [row+1,count],14,MINT)
	label(1113,565,"%.1f m long    •    %.1f m beam" % [length,Hull.HALF_BEAM[row]*2*Hull.METRES],15,TEXT)
	box(Rect2(1113,585,305,1),EDGE)
	if focus:
		var p: Dictionary = s.parts[focus]
		var size := s.footprint(focus).size*Hull.METRES
		label(1113,614,"%s %02d    /    %s" % [KIT[p.kind].title,focus,Hull.ROW_NAMES[p.row]],16,GOLD,301)
		if splitting and preview and not split_blocked:
			var old: Dictionary = ship.routes[splitting.id].get(splitting.port,{})
			var a: Dictionary = s.routes[splitting.id][splitting.port]
			var b: Dictionary = s.routes[ghost][Sockets.family(splitting.port)]
			label(1113,643,"Bridges on run    %d → %d" % [old.get("bridge_count",0),a.bridge_count+b.bridge_count],15,TEXT)
			label(1113,668,"Crowded lines     %d → %d" % [ship.space.crowded,s.space.crowded],15,TEXT)
			label(1113,693,"Ship mass         %+.0f kg" % ((s.mass-ship.mass)*1000),15,TEXT)
			label(1113,722,"B keeps the existing connection.",14,MINT)
			label(1113,744,"A and C remain free.",14,MINT)
			return
		if not moving() and layer in ["ship","feed","loop","reactor","fuel"] and Sockets.ports(p):
			var y := 643
			for key in Sockets.ports(p):
				var v := Sockets.facing(p,key)
				var face := "Fore" if v.x>0 else ("Aft" if v.x<0 else ("Port" if v.z<0 else "Starboard"))
				if v.y:
					face += " / low" if v.y>0 else " / high"
				var ink: Color = diagram.socket_color(key) if socket_visible(focus,key) else MUTED
				var attached := s.attached(focus,key)
				if not attached:
					face += "  ·  Free"
				box(Rect2(1113,y-10,4,11),ink)
				label(1126,y,port_label(focus,key) if s==ship else Sockets.title(key),15,ink,145)
				label(1277,y,face,14,TEXT,139)
				y += 24
			label(1113,747,"Filled = in use    /    Hollow = free",14,MUTED)
			return
		label(1113,643,"Footprint   %.1f × %.1f m" % [size.x,size.y],15,TEXT)
		var cross := "%.2f m %s" % [absf(p.z)*Hull.METRES,"port" if p.z<0 else "starboard"] if p.z else "Centreline"
		label(1113,670,cross,16,MINT)
		if preview:
			label(1113,709,"Thrust    %+.2f kN" % (s.thrust-ship.thrust),15,TEXT)
			label(1113,735,"Yaw       %+.1f kN·m" % (s.yaw-ship.yaw),15,TEXT)
		elif p.row<5:
			label(1113,709,"Drag in the plan to move across.",14,MUTED)
			label(1113,733,"Drag in profile to change decks.",14,MUTED)
		else:
			label(1113,709,"Hull clamps sit on the centreline.",14,MUTED)
	elif layer=="trim":
		label(1113,614,"STEERING",14,GOLD)
		label(1113,646,"Trim loss starts when pitch, yaw and",15,TEXT)
		label(1113,670,"roll together exceed gyro authority.",15,TEXT)
		label(1113,714,"Each extra 5 kW gyro adds half as",14,MUTED)
		label(1113,737,"much steering. Check the load first.",14,MUTED)
	elif s.space.crowded and not tool:
		label(1113,614,"SERVICE SPACE",14,RED)
		label(1113,645,"%d line%s losing efficiency" % [s.space.crowded,"s" if s.space.crowded!=1 else ""],17,TEXT)
		label(1113,671,"Check shared trays and deck crossings.",14,MUTED,301)
		button("busiest","Inspect crowded lines",1113,695,302,44,true)
	else:
		label(1113,614,"WORKING IN TWO VIEWS",14,GOLD)
		label(1113,644,"Select a deck at left or click a fitting.",14,TEXT)
		label(1113,670,"Drop equipment in either drawing.",14,TEXT)
		label(1113,709,"Profile sets the deck. Plan sets the",14,MUTED)
		label(1113,733,"distance from the centreline.",14,MUTED)


func _details(s: Ship,id: int) -> String:
	var p: Dictionary = s.parts[id]
	var k: String = p.kind
	var title := "%s %02d    /    %s    /    %d°" % [KIT[k].title,id,Hull.ROW_NAMES[p.row],p.turns*90]
	var info := ""
	if k in Ship.BRANCHES:
		var port := Sockets.service(Ship.BRANCHES[k])
		var rate: float = p.kw if port=="feed" else (p.cool if port=="loop" else p.output)
		var status := "Connected" if s.supplying(id) else "Offline"
		if Ship.controller(k):
			var count := Sockets.trunks(p).size()
			var inputs := count if Ship.BRANCHES[k].ends_with("_in") else 4-count
			status = "%d in  /  %d out" % [inputs,4-inputs]
		elif not p[port]:
			status = "Trunk unconnected"
		var meter := "" if k in Hull.PASSIVE else "    •    %.1f kW %s" % [rate,{"feed":"in","loop":"heat","reactor":"burn"}[port]]
		var loss := "2% panel + 3% mixing loss" if p.get("mixing",false) else _fitting_loss(k)
		return title+"    /    %s%s    •    %s    •    %.0f kg" % [status,meter,loss,KIT[k].mass*1000]
	match k:
		"drive","jet":
			var force := "%+.1f kN" % p.output
			if p.turns%2:
				force = "%.1f kN %s" % [absf(p.lateral),"starboard" if p.turns==1 else "port"]
			info = "%s    •    %.1f kW    •    %.0f%% exhaust efficiency    •    %.1f °C  (%+.1f/s)" % [force,p.kw,100*s.exhaust(id),p.temp,p.rate]
		"tank":
			info = "%.1f / %.0f kg H₂    •    %.2f kg/h    •    %.0f kg dry    •    %.3f t loaded" % [p.dial*KIT.tank.kg,KIT.tank.kg,p.kg_h,KIT.tank.mass*1000,s.part_mass(id)]
		"chamber","aux":
			info = "%.1f / %.1f kW    •    %.1f °C  (%+.1f/s)    •    %.1f kW removed" % [p.kw,p.limit,p.temp,p.rate,p.cool]
			info += "    •    %.1f kg fuel/day" % (24*p.kw*KIT[k].kg_per_kwh)
		"injector","field","pickup":
			if s.peer(id,"reactor"):
				var line: Dictionary = s.routes[id].reactor
				info = "%.1f / %.1f kW    •    %s    •    %.1f m leg    •    %.1f%% total" % [p.output,p.delivered,"Chamber %02d" % s.chamber(id) if s.chamber(id) else "Open path",line.length,line.transfer*100]
			else:
				info = "Unlinked    •    %.0f kW rated" % KIT[k].rating
			if k=="pickup":
				info += "    •    %.1f kW to loads    •    %.1f °C" % [p.kw,p.temp]
		"pump":
			info = "%.1f kW requested    •    %.1f kW capacity    •    %.1f kW removed    •    %.1f kW power" % [p.need,p.limit,p.cool,p.kw]
		"fins":
			info = "%.1f kW requested    •    %.1f kW capacity    •    %.1f kW rejected    •    %s" % [p.need,p.limit,p.cool,"Exposed to space" if p.row>=5 else "Inside pressure hull"]
		"air": info = "%.1f people served    •    %.1f kW draw    •    Ship demand %d" % [p.output,p.kw,s.crew]
		"helm": info = "%.1f kW input    •    %.2f kN·m combined authority    •    %.2f kN·m demand" % [p.kw,s.control,s.steering_demand()]
		"bunk": info = "%d occupied    •    %d people aboard    •    Air capacity %.1f" % [roundi(p.dial*2),s.crew,s.breathing]
		"cargo": info = "%.2f t loaded    •    %.1f t gross ship mass    •    %+.1f kN·m pitch" % [p.dial*Ship.PAYLOAD_T,s.mass,s.torque]
	if k in Ship.REACTOR:
		info += "    •    %.0f W controls" % (Ship.CONTROL_KW[k]*1000)
	return title+"      "+info


func _status(s: Ship,id: int) -> String:
	var p: Dictionary = s.parts[id]
	if p.trip:
		return "Thermal cutout latched. Cool below 58 °C, then reset."
	if p.service>0:
		return "Overhaul under way. %.1f seconds remaining." % p.service
	for port in Ship.PORTS:
		if p[port] and not s.peer(id,port):
			return "No clear path to the pinned %s connection. Move the equipment or choose another destination." % Ship.port_name(port)
		if s.routes[id].has(port) and not s.routes[id][port].regulation:
			return "Branch isolated. Follow the line to its controller to reopen it."
	if p.kind=="tank":
		if not p.on:
			return "Both tank outlets isolated. Enable to restore supply."
		if not p.dial:
			return "Empty. Use Fill to refuel at the yard."
		if p.kg_h:
			return "Tank %02d runs dry in %s at current draw. Both outlets drain the same supply." % [id,_endurance(p.dial*KIT.tank.kg/p.kg_h)]
		return "No flow. Connect the pink outlets to generators or injectors. Both outlets share this tank."
	if p.kind in Ship.FUEL_USERS:
		if not p.fuel:
			return "No H₂ supply. Connect the pink inlet to an outlet on an H₂ tank."
		if not s.fuel_source(id):
			return "No flow from tank %02d. Check the line and fill or enable the tank in Fuel (8)." % p.fuel
		if layer=="fuel" or s.fuel_limit(id)<1.0:
			return "Tank %02d    •    %.2f kg/h    •    %.1f%% peak flow    •    Long runs and bridges reduce available pressure." % [p.fuel,p.kg_h,100*s.fuel_limit(id)]
	if p.kind in Ship.BRANCHES:
		if button_at(pointer)=="swap":
			return "Keep the ports and lines. The replacement starts with all branches open and no limits. Ctrl+Z undoes the swap."
		if p.kind in Hull.PASSIVE:
			return KIT[p.kind].help+" The square is the trunk. Swap to a controller for meters and shutoffs."
		var code := button_at(pointer)
		if p.panel.trunks.size() in [0,4]:
			return "No flow. Choose Make input or Make output on a free jack to restore a path. Disconnect a cable first if all jacks are occupied."
		if p.panel.trunks.size()>1 and (p.panel.get("source_priority",false) or code=="source_priority"):
			if p.kind=="plasma_tap":
				return "Input priority selects one running chamber. If all are cold, the first connected chamber can receive ignition power."
			if code.begins_with("source_") or not code:
				return "Use #1 first, then draw the shortfall from the next live input. Mixing costs 3%. Outlet priorities are independent."
		if code.begins_with("outlet_"):
			return "Click to cycle 1–9 shares for this outlet. Fractions divide the request before pipe losses. Each split inlet uses the same proportions."
		if code=="mode_limits":
			return "Use the normal supply order. Each limit caps a branch’s request and stays in effect in Priority and Shares."
		if code=="mode_priority" or code.begins_with("rank_"):
			return "Serve #1 first, then #2 and #3, up to each branch limit. Click a rank to move it first. Click #1 to move it last."
		if code=="mode_shares" or code.begins_with("weight_"):
			return "Divide capacity before line losses. Click a fraction to cycle 1–9 shares. Unused capacity goes to branches still asking for more."
		if p.kind=="junction":
			for jack in p.panel.closed:
				var cause: int = p.panel.closed[jack]
				if cause:
					return "Guard cut %s when load %02d reached %.0f °C. Check cooling before resetting. Everything on this branch shares the cutoff." % [jack.to_upper(),cause,Ship.GUARD_TEMP]
			if p.panel.trunks.size()>1:
				if p.kw+0.001<p.requested_kw:
					if _live_inputs(s,id)<2:
						return "Input short by %.2f kW. Restore the offline feed or reduce a load. Changing the target needs two live inputs." % (p.requested_kw-p.kw)
					return "Input short by %.2f kW. Shift the target toward the source with spare power, or reduce an output limit." % (p.requested_kw-p.kw)
				return "Adjust the mix in 10% steps. Live inputs take over from a failed source. Mixing costs an extra 3%."
			var tap := _panel_pickup(s,id)
			if tap:
				return "Output %s powers ignition through pickup %02d. Use a second input on the panel serving loads you need during a shutdown." % [s.parts[tap].ends.feed[0].to_upper(),tap]
			return "Select Make input on a free output for automatic transfer or shared power. The guard cuts hot branches at %.0f °C." % Ship.GUARD_TEMP
		if p.panel.trunks.size()>1:
			if p.kind=="plasma_tap":
				return "Use Via to pick a chamber for each outlet, or Input priority to select a running chamber automatically."
			if p.kind=="manifold":
				if p.panel.has("split"):
					return "The fractions divide the requested cooling. Actual heat removed depends on each path. Isolate a stalled outlet to redirect its share."
				return "Use Split on an input to feed several pumps. Via selects one outlet. Priority and Shares divide capacity between inputs."
			return "Each input follows one output. Use Via to change the path. Disconnect a port to reverse its direction."
		return KIT[p.kind].help+" Each free jack can change direction."
	if layer=="loop" and KIT[p.kind].has("heat") and s.endpoint(id,"loop"):
		var pumps := Cooling.by_pump(s,id)
		if pumps.size()>1:
			return "%d pumps share this return. Select a pump to inspect its contribution and radiator." % pumps.size()
		var pump := s.endpoint(id,"loop")
		var valve: float = s.routes[id].loop.regulation
		var limit := "    •    Valve %.0f%%" % (100*valve) if valve<1.0 else ""
		return "Pump %02d    •    Return pipe and fittings %.0f%% efficient%s    •    Temperature change includes passive heat loss." % [pump,100*s.reach(id,"loop"),limit]
	if p.kind in Ship.MODULES and p.reactor and not s.chamber(id):
		return "The branch has no path to a chamber. Check the controller connections."
	if p.kind in Ship.MODULES and not p.reactor:
		return "Drag its port to a matching chamber inlet or outlet. Loose parts supply nothing."
	if p.kind in Ship.REACTOR:
		var vessel: Dictionary = s.parts[s.chamber(id)]
		if vessel.start_left:
			return "Ignition    /    %.2f kW through pickup %02d including %.2f kW controls    •    %.1f s remaining    •    %s" % [vessel.start_need,vessel.starter,vessel.controls,vessel.start_left,"Press Space to resume." if paused else "Drive gets remaining power."]
		if not vessel.on:
			var reason := s.start_blocker(s.chamber(id))
			if reason:
				return reason
			return "Cold. Start with %.2f kW ignition + %.2f kW controls for %.0f s. Pickup %02d has %.2f kW available." % [Ship.IGNITION_KW,vessel.controls,Ship.START_SECONDS,vessel.starter,vessel.start_kw]
		if vessel.burn_limit==0:
			if vessel.stages[vessel.bottleneck]>0:
				return "The core needs more than %.2f kW to sustain the controls. Increase the limiting stage." % vessel.controls
			var missing := PackedStringArray()
			for stage in vessel.stages:
				if vessel.stages[stage]==0:
					missing.append(KIT[stage].title)
			return "No output. Check for missing links or offline equipment    /    "+", ".join(missing)
		if p.kind=="chamber":
			if p.start_kw<p.start_need:
				return "Restart unavailable. "+s.start_blocker(id)
			return "%s limits output to %.1f kW. Restart via pickup %02d needs %.2f of %.2f kW. Check backup loads in Power." % [KIT[p.bottleneck].title,p.limit,p.starter,p.start_need,p.start_kw]
	if p.kind=="aux":
		var budget := ComponentGuide.starter(s,id)
		if budget.engaged:
			return "Ignition active. %.2f kW from this generator, including cable and panel losses." % p.ignition
		if budget.tap and budget.issue:
			return "Restart unavailable. "+budget.issue
		if budget.tap and budget.available<budget.need:
			return "Pickup %02d is %.2f kW short for ignition. Raise supply or shed an essential load. Propulsion already yields." % [budget.tap,budget.need-budget.available]
		return "Feed a pickup input for ignition. For backup, connect the generator and a pickup output to a two-input power panel."
	if p.health<1 and p.kind=="pump":
		return "Bearing wear limits circulation. Overhaul stops this pump for eight seconds."
	if p.kind in Ship.ENGINES and p.turns%2:
		return "Side thrust affects yaw and roll. Only forward thrust counts towards travel time."
	if p.kind in Ship.ENGINES and p.clearance<80:
		return "Exhaust strikes the hull or another fitting. Lost thrust heats the casing."
	if p.want>p.kw+0.01:
		return "Supply shortfall of %.1f kW. Select Power to inspect the feed or choose another source." % (p.want-p.kw)
	if p.heat>0.01 and p.cool<0.01 and p.temp>24:
		return "No active cooling. Check the pump and radiator."
	return KIT[p.kind].help


func _live_readings(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var guide := ComponentGuide.new(s,id,Missions.JOBS.get(mission,{}))
	var values := guide.readings(s,id)
	var labels := ["IN","OUT","DEMAND"]
	if p.kind in ["bunk","cargo"]:
		labels = ["LOAD","USED","JOB SHARE"]
	elif p.kind=="tank":
		labels[0] = "TANK"
	label(24,790,Ship.Layout.label(s,id),16,TEXT,166)
	var x := 198
	for i in 3:
		var next: int = [471,754,1062][i]
		var offset: int = 100 if i==2 else (52 if labels[i].length()>3 else 44)
		box(Rect2(x,774,1,20),EDGE)
		label(x+10,790,labels[i],13,[MUTED,MINT,GOLD][i])
		label(x+offset,790,values[i],16,TEXT,next-x-offset-6)
		x = next


func _feedback(s: Ship) -> void:
	box(Rect2(0,764,1440,136),INK)
	box(Rect2(0,764,1440,2),EDGE)
	var reading_id := 0
	var info := "Drag from a free port to connect. Click a filled port to split, reroute or disconnect."
	var detail := "Kite Yard tow    /    How much sustained thrust can you get with all four freight pods and six people aboard?"
	if mission:
		detail = Missions.JOBS[mission].hint
	var tint := TEXT
	if selected or hover:
		var id := selected if selected else hover
		if ship.parts.has(id):
			reading_id = id
			info = ""
			detail = _status(ship,id)
	if tool=="cut":
		info = "Cut in profile on the centreline, or in plan between decks %02d and %02d. Click an opening to seal it." % [mini(deck,3)+1,mini(deck,3)+2]
		detail = "Shift+S toggles grid snap. Each hatch reserves 2 × 2 m on both decks. Move any fixed lines before patching."
		var at := opening(pointer)
		if at!=Vector3.ZERO and ship.cut_problem(at):
			detail = ship.cut_problem(at)
			if not ship.cut_problem(at,true):
				info = "Draft hatch    /    Click to place it anyway and clear the obstruction later."
			tint = RED
	elif splitting and (preview or dest.is_empty() or dest.get("ok",false)):
		var comparison := _split_preview(s)
		info = comparison[0]
		detail = comparison[1]
		tint = RED if split_blocked else MINT
	elif occupied:
		var origin: int = occupied.id
		var peer: int = ship.parts[origin][tool]
		info = "Port occupied    /    %s %02d    ↔    %s %02d" % [KIT[ship.parts[origin].kind].title,origin,KIT[ship.parts[peer].kind].title,peer]
		if ship.peer(origin,tool):
			var run: Dictionary = ship.routes[origin][tool]
			var metric := "pressure" if tool=="fuel" else "on this leg"
			info += "    •    %.1f m    •    %.1f%% %s" % [run.length,100*run.eff,metric]
		detail = "Choose a passive fitting or a controller with meters, limits and shutoffs. B keeps this line. A and C stay free."
		if tool in Sockets.EXTRA and Sockets.family(tool)=="feed":
			detail = "Extra power input. Split or edit the cable, or disconnect it before changing direction."
		if tool=="fuel":
			detail = "A tank can supply two independent lines. Edit the route or disconnect it to change outlets."
		if tool=="feed" and ship.parts[origin].kind=="pickup":
			detail = "This feed powers ignition. For automatic backup, use a second input on the panel serving your loads."
	elif tool in Ship.PORTS:
		var name: String = KIT[ship.parts[selected].kind].title
		var target := matching_port_name(selected,link_key) if link_key else "an injector, field coil or pickup"
		var source := port_label(selected,link_key) if link_key else "Reactor"
		info = "%s %02d    /    %s    →    Choose %s" % [name,selected,source,target]
		detail = "Click the deck to add nodes, then a free port to finish. Right-click undoes a node. Esc cancels."
		if tool=="fuel":
			detail = "Connect a pink tank outlet to the inlet on a generator or injector. Both tank outlets draw from the same supply."
		if link_key=="power_in" and ship.parts[selected].kind=="pickup":
			detail = "Choose a power output that stays live with the core off. Add a panel to share the supply."
		if preview and not s.peer(ghost,tool):
			detail = "No clear path. Turn a unit or move it clear of the hull."
			tint = RED
		elif preview:
			var run: Dictionary = s.routes[ghost][tool]
			info = "%s %02d    ↔    %s %02d    /    %.1f m    •    %.1f%% transmitted" % [name,selected,KIT[s.parts[hover].kind].title,hover,run.length,100*run.eff]
			if tool=="fuel":
				info = "Tank %02d → %s %02d    /    %.1f m    •    %.1f%% peak flow    •    %.2f kg/h" % [run.to,KIT[s.parts[ghost].kind].title,ghost,run.length,100*s.fuel_limit(ghost),s.parts[ghost].kg_h]
			if tool=="reactor" and s.parts[ghost].kind in Ship.MODULES:
				info += "    •    %.1f kW delivered capacity" % s.parts[ghost].delivered
			detail = "Connect here    /    Reactor capacity %+.1f kW     •     Thrust %+.2f kN     •     Esc cancels" % [s.reactor_capacity-ship.reactor_capacity,s.thrust-ship.thrust]
			if tool=="feed" and s.parts[ghost].kind=="pickup":
				detail = "Ignition    /    "+_starter_note(s,ghost)+"    •    Backup loads need a two-input power panel."
			if s.parts[ghost].kind=="helm":
				detail = "Gyro input %.1f kW    •    Steering %+.2f kN·m    •    Trim loss %+.2f pts    •    Thrust %+.2f kN" % [s.parts[ghost].kw,s.control-ship.control,(ship.balance-s.balance)*100,s.thrust-ship.thrust]
			if Rooms.held_by(s,ghost,tool):
				detail += "    •    Blocks hatch. Inspect in Rooms (7)."
				tint = GOLD
		elif connection(hover,hover_key):
			detail = "A node lies beyond that port. Right-click to undo the last node."
			tint = GOLD
		elif on_socket() and ship.attached(hover,hover_key):
			detail = "That port is occupied. Cancel and click it to edit the line."
			tint = GOLD
		elif not _has_target():
			detail = "No free match. Cancel and click an occupied port to split a line, or fit another unit."
			if tool=="fuel":
				detail = "No free H₂ port. Fit another unit or disconnect an existing line."
		elif on_socket() and hover!=selected:
			detail = "Incompatible port. Choose "+target+"."
			tint = RED
	elif moving():
		tint = MINT
		if preview:
			var tag := "PREVIEW"
			if grid_snap:
				tag = "GRID    /    ≥1 m tray gap"
				if dest.get("mirror",0):
					tag += "    •    Mirror of %s %02d" % [KIT[tool].title,dest.mirror]
			if copy_from:
				tag = "COPY    /    "+tag if grid_snap else "COPY"
			info = tag+"    /    "+_details(s,ghost)
			detail = "Net thrust %+.2f kN     •     Cable losses %+.2f kW     •     Pitch %+.1f kN·m     •     Esc cancels" % [s.thrust-ship.thrust,s.loss-ship.loss,s.torque-ship.torque]
			if tool in Ship.REACTOR:
				detail = "Reactor capacity %+.1f kW     •     Thrust %+.2f kN     •     %s" % [s.reactor_capacity-ship.reactor_capacity,s.thrust-ship.thrust,"Drag a port to connect after fitting." if not dragging else "Attached lines follow the part."]
			if tool in Ship.ENGINES and s.parts[ghost].turns%2:
				detail = "Side thrust only    •    Yaw %+.1f kN·m    •    Roll %+.1f kN·m    •    Forward thrust %+.2f kN" % [s.yaw,s.roll,s.thrust]
			if tool=="helm" and not dragging:
				detail = "Unpowered until connected. With 5 kW to spare, this gyro adds %.2f kN·m. Each additional gyro adds half as much." % s.next_gyro_gain()
			if ship.space.crowded!=s.space.crowded:
				detail += "     •     Crowded lines %d → %d" % [ship.space.crowded,s.space.crowded]
		elif dest.get("grid_miss",false):
			tint = GOLD
			info = "No grid point close enough for this part."
			detail = "Aim at a dot to leave 1 m for trays, or press Shift+S to place freely, including over other parts."
		else:
			info = "Place %s    /    Click either drawing. Use the elevation for exterior clamps. Esc cancels." % KIT[tool].title.to_lower()
			detail = KIT[tool].help
			if grid_snap:
				info = "Place %s    /    Aim at a dot to leave at least 1 m between parts." % KIT[tool].title.to_lower()
				detail = "Gold diamonds mark matching positions across the centreline. Press Shift+S for free placement."
			if not dest.is_empty():
				tint = RED
				info = "No clearance here. Move along the deck or try another surface."
				if Rooms.blocks_hardware(ship.walls,dest.row,Hull.footprint(tool,dest.x,dest.get("z",0.0),dest.turns)):
					detail = "A pressure wall crosses this footprint. Open Rooms (7) to inspect it."
				elif ship.covers_route(tool,dest.row,dest.x,dest.get("z",0.0),dragging,dest.turns):
					detail = "Move the fixed service bend or crossing before installing equipment here."
				elif ship.hatch_at(tool,dest.row,dest.x,dest.get("z",0.0),dest.turns)!=Vector3.ZERO:
					detail = "A service hatch needs this space. Use Cut / patch to seal it first."
		if copy_from and (preview or dest.is_empty()):
			if not preview:
				info = "Copy %s    /    %d°    •    Settings kept    •    Ports free" % [Ship.Layout.label(ship,copy_from),preview_turns*90]
			detail = "Click to place with empty ports. Shift+click to place another. Q rotates. Esc cancels."
	elif not selected and not hover:
		if layer=="reactor":
			info = "Reactor output %.1f / %.1f kW    •    Drag a port to connect a part to a chamber." % [s.reactor_load,s.reactor_capacity]
			detail = "Use Power to wire a pickup input for ignition. Fit a two-input panel to switch loads to a generator."
			if focus_chamber(s) and not s.parts[focus_chamber(s)].on:
				detail = _status(s,focus_chamber(s))
			if not focus_chamber(s):
				info = "Place a chamber, an injector, a field coil and a pickup anywhere they fit."
				detail = "Drag a port on each part to the chamber. Wire power and cooling separately."
		if layer=="fuel":
			info = "Route pink lines from tanks to generators and injectors. An injector’s orange outlet feeds the chamber."
			detail = "Select a tank to change its fill. Preview how much the centre of mass shifts before the first supply runs dry."
		if layer=="feed":
			info = "Electrical load %.1f kW    /    Requested %.1f kW    /    Cable losses %.1f kW    /    Core controls %.2f kW" % [s.draw,s.demand,s.loss,s.controls_kw]
			detail = "Fuel per kWh    /    Reactor %.0f g    •    Generator %.0f g    •    Unloaded generators use no fuel. Cable losses count." % [KIT.chamber.kg_per_kwh*1000,KIT.aux.kg_per_kwh*1000]
		if layer=="loop":
			info = "Cyan lines trace each cooling circuit through a pump to a radiator."
			detail = "Click a pump, radiator or heat source to compare demand and capacity. Follow the rows to inspect connected machines."
		if layer=="trim":
			info = "Steering demand %.2f kN·m    /    Gyro authority %.2f kN·m    /    %.1f%% useful thrust" % [s.steering_demand(),s.control,100*s.balance]
			detail = "The gold line marks the centre of mass. Gyros draw their set power even at rest. Adjust the dial to trade steering for power."
		if mount!=Vector2.ZERO or open_span.has_area():
			var at := mount if mount!=Vector2.ZERO else pointer
			var z := plan_coords(at).y*Hull.METRES if plan_rect.has_point(at) else 0.0
			info = ("%.1f m %s" % [absf(z),"port" if z<0 else "starboard"] if z else "Centreline")+"    /    "+("Choose equipment below to install here." if mount!=Vector2.ZERO else "Click to mark a position for new equipment.")
		if mission and layer!="fuel" and not open_span.has_area() and mount==Vector2.ZERO:
			var job: Dictionary = Missions.JOBS[mission]
			info = "%s   →   %s    •    %s in %s" % [job.title,job.destination,Missions.distance(job.km),Missions.deadline(job)]
			if qualification.get("passed",false):
				info += "    •    Qualified for dispatch."
				detail = "Press M to choose another job or continue refining the ship."
			else:
				info += "    •    View results (T)" if qualification else "    •    Check mission (T) to qualify."
				detail = job.hint
		var code := button_at(pointer)
		if code.begins_with("fit_"):
			var k := code.trim_prefix("fit_")
			var size := Hull.deck_size(k)*Hull.METRES
			info = "%s    /    %.1f × %.1f m    •    %.1f t" % [KIT[k].title,size.x,size.y,KIT[k].mass]
			detail = KIT[k].help
			if k=="tank":
				info = "H₂ tank    /    %.1f × %.1f m    •    %.0f kg dry    •    %.2f t full" % [size.x,size.y,KIT.tank.mass*1000,KIT.tank.mass+KIT.tank.kg/1000]
			if k=="helm":
				info += "    •    +%.2f kN·m with 5 kW to spare" % ship.next_gyro_gain()
	if layer=="heat" and not tool and not selected and not hover:
		info = "Arrows show heating or cooling. A dash means steady. Select a row to inspect its deck."
		detail = "Amber starts at 75 °C. An enabled panel guard can cut power at 90 °C. Machines trip at 100 °C. Dim parts have no temperature sensor."
	if not tool and on_socket():
		info = "%s %02d    /    %s    ↔    %s" % [KIT[ship.parts[hover].kind].title,hover,port_label(hover,hover_key),matching_port_name(hover,hover_key)]
		detail = "Drag from either free port or click once at each end. Drag the body to move the machine."
		if ship.attached(hover,hover_key):
			detail = "Port occupied. Click to split this line, edit its route or disconnect it."
		if Sockets.service(hover_key)=="fuel":
			detail = "Click to edit the H₂ line or disconnect it." if ship.attached(hover,hover_key) else "Drag between a tank outlet and the inlet on a generator or injector."
		if hover_key=="power_in" and ship.parts[hover].kind=="pickup":
			detail = "Ignition input. Connect to a live power output. A panel with multiple inputs can transfer loads when a reactor stops."
	if not tool and plan_rect.has_point(pointer):
		var hatch := ship.access_at(deck,plan_coords(pointer))
		if hatch!=Vector3.ZERO:
			var upper := Hull.PLATES.find(int(hatch.y))+1
			info = "Service hatch    /    D%02d–D%02d    /    2 × 2 m reserved on both decks" % [upper,upper+1]
			detail = "Move fixed lines first. Use Cut / patch on D%02d to reclaim this space." % upper
	if line_hover:
		info = "Click to edit this %s line    /    %.1f m" % [Ship.port_name(line_hover.port),ship.routes[line_hover.id][line_hover.port].length]
		detail = "Place bends, choose the lift or route through a hatch. Preview the change before installing."
		var stop := ServiceStatus.trace(ship,line_hover.id,line_hover.port)
		if stop:
			var state := "Route blocked" if ServiceStatus.blocks_leg(stop,line_hover.id,line_hover.port) else "Route clear"
			var service := ServiceStatus.name_of(ship.routes[line_hover.id][line_hover.port])
			info = "%s    /    %s    •    %s    /    %s" % [service,state,ServiceStatus.location(ship,stop),stop.reason]
			detail = _line_action(stop)+"    •    Click the line to inspect the route."
			tint = RED if stop.blocked else (MINT if stop.state=="cold" else GOLD)
		if overlapping_tray():
			info = "Several lines share this tray. Click to choose one from the list."
	if layer=="trays" and not tool and not selected:
		info = "Strands    /    One stroke per line. Hover a crossing to see its connections." if show_strands else "Counts    /    ×3 means three lines share supports. 3/5 means three slots are occupied."
		detail = "Ship    /    %.1f m    •    %d bridge%s    •    %.0f kg of supports       /       Click dashed mounts to upgrade. Solid trays remain when empty." % [s.space.metres,s.space.bridge_count,"s" if s.space.bridge_count!=1 else "",s.space.kg]
		var area := section_at(pointer)
		var trace := traced_line()
		if trace:
			var lengths := ship.space.support_lengths(deck,tray_level,trace)
			info = _run_caption(ship,trace.id,trace.port)
			detail = "D%02d %s    /    %.2f m on permanent trays    •    %.2f m on direct mounts" % [deck+1,"ceiling" if tray_level else "floor",lengths.permanent,lengths.automatic]
		if area.has("at"):
			var name := "bridge" if area.has("bridge") else "branch"
			info = "Inspect this %s    /    %d line%s    •    Click to inspect each side." % [name,area.members.size(),"s" if area.members.size()!=1 else ""]
			tint = GOLD if area.has("bridge") else MINT
		elif area:
			var n: int = area.members.size()
			info = "Inspect %s    /    %d of %d slots    /    %d line%s" % ["this passage" if area.has("gate") else ("direct mounts" if area.limit==Ship.ServiceSpace.DIRECT else "this section"),area.used,area.limit,n,"s" if n!=1 else ""]
			tint = diagram.space_color(area)
		for i in Ship.SERVICES.size():
			if selected_mount:
				break
			var port: String = Ship.SERVICES[i]
			var color: Color = diagram.service_color(port)
			var lx := 887+i*89
			box(Rect2(lx,783,19,3),color)
			label(lx+26,790,Ship.port_name(port).capitalize(),14,color)
	if branch_rack and not tool and not selected:
		info = _rack_description()
		detail = "Choose a loose fitting here, or click a filled port on the ship to split a line in place."
		if button_at(pointer).begins_with("fit_"):
			var k := button_at(pointer).trim_prefix("fit_")
			detail = KIT[k].help+"    /    "+_fitting_loss(k)
	if timer>0 and not moving() and not preview and not on_socket() and not line_hover:
		detail = notice
	if preview and s.conflicts and (moving() or tool in Ship.PORTS):
		for item in s.conflicts:
			if ghost in [item.id,item.other,item.owner] or item.owner and s.parts[item.owner][item.port]==ghost:
				info = "Draft    /    "+item.why+"    •    "+issue_caption(s,item)
				detail = "Drop here to keep this layout. Resolve the conflict later or press Esc to cancel."
				tint = RED
				break
	elif not tool and ship.conflicts and not on_socket() and not line_hover:
		var item := conflict_at(issue_index)
		for candidate in ship.conflicts:
			if hover and hover in [candidate.id,candidate.other]:
				item = candidate
				break
		if item and (hover in [item.id,item.other] and hover or not hover and not mount and not branch_rack and not button_at(pointer)):
			info = item.why+"    /    "+issue_caption(ship,item)
			tint = RED
			if timer<=0:
				detail = "Drag equipment to reposition it. Review conflicts to select hidden parts or adjust a line."
	if button_at(pointer)=="grid_snap" and tool=="cut":
		info = "Grid snap    /    Align new openings with equipment and wall transits."
		detail = "In elevation only the fore-aft position snaps. Existing openings stay selectable."
	elif button_at(pointer)=="grid_snap":
		info = "Grid snap    /    Leave at least 1 m between equipment casings for cable trays."
		detail = "Dots mark available centres. A gold diamond mirrors a matching part across the centreline. Press Shift+S to toggle while placing."
		tint = MINT
	var can_turn := moving() and not splitting
	var can_copy := copy_source()!=0
	if can_turn:
		button("turn","Turn 90°   Q",1082,775,150,39,preview_turns!=0)
	elif can_copy and selected:
		button("copy","Copy    E",1082,775,150,39)
		if button_at(pointer)=="copy":
			detail = "Copy settings and orientation to a new part with free ports. Click or drag to place."
	elif can_copy:
		box(Rect2(1092,782,28,25),FACE,EDGE)
		label(1101,800,"E",15,MINT)
		label(1130,800,"Copy part",15,MUTED)
	if layer=="trays" and not tool and not selected and not branch_rack:
		button("lay_tray","Lay tray    L",1243,775,175,39,true,15)
		if selected_tray>=0:
			var tray: Dictionary = ship.laid_trays[selected_tray]
			info = "Permanent %s tray    /    %.1f m    •    Removing it keeps connected lines." % ["ceiling" if tray.level else "floor",tray.a.distance_to(tray.b)*Hull.METRES]
			button("remove","Remove tray    Del",652,773,203,31,false,14)
		elif selected_mount:
			var length: float = selected_mount.a.distance_to(selected_mount.b)*Hull.METRES
			var delta := length*(Ship.ServiceSpace.KG_PER_M-Ship.ServiceSpace.DIRECT_KG_PER_M)
			info = "Direct mounts    /    %.2f m    •    %d / %d slots    →    %d / %d slots on tray" % [length,selected_mount.used,selected_mount.limit,selected_mount.used,Ship.ServiceSpace.TRAY]
			tint = GOLD if selected_mount.used>selected_mount.limit else MINT
			if length>=0.1:
				button("upgrade_tray","Upgrade to tray    +%.1f kg" % delta,887,775,330,39,true,16)
				if timer<=0:
					detail = "Keep the lines in place. The tray stays when empty. Parallel runs within 1 m still share a five-slot limit."
			else:
				detail = "Too short for a separate tray. A section must be at least 0.1 m long."
		elif button_at(pointer)=="lay_tray":
			info = "Lay permanent tray sections before connecting equipment. Each metre adds 8 kg."
	elif selected or tool:
		button("rack","Equipment    R",1243,775,175,39,false,15)
	else:
		button("branches","Equipment    R" if branch_rack else "Branches    B",1243,775,175,39,branch_rack,15)
	if tool in Ship.PORTS or splitting:
		_line_controls()
	elif selected and not moving() and tool!="cut":
		_controls()
	elif branch_rack:
		_branch_rack()
	else:
		_rack()
	if button_at(pointer)=="turn":
		var turns: int = placement_turns(dragging) if moving() else ship.parts[selected].turns
		detail = "Facing %d° in plan. Q turns clockwise. Shift+Q turns counterclockwise." % (turns*90)
	var width := 1040 if can_turn or can_copy else 1200
	if not info and reading_id:
		_live_readings(ship,reading_id)
	else:
		label(24,790,info,17,tint,615 if selected_tray>=0 else (846 if layer=="trays" and not tool and not selected else width))
	label(24,813,detail,14,GOLD if timer>0 else MUTED,width)


func _has_target() -> bool:
	for id in ship.parts:
		for key in Sockets.ports(ship.parts[id]):
			if connection(id,key):
				return true
	return false


func _rack() -> void:
	for i in RACK.size():
		var k: String = RACK[i]
		var x := 22+99*i+(10 if i>=4 else 0)
		var r := Rect2(x,827,94,58)
		buttons["fit_"+k] = r
		var over := r.has_point(pointer)
		var c := MINT if tool==k else (GOLD if over else TEXT)
		box(r,Color("214244") if tool==k else FACE,c if over or tool==k else EDGE)
		if k in Ship.REACTOR:
			box(Rect2(x+1,828,92,3),diagram.reactor_color(k))
		elif k=="tank":
			box(Rect2(x+1,828,92,3),diagram.HYDROGEN)
		label(x+6,851,KIT[k].title,14,c,83)
		var rating: String = "%.0f kW" % KIT[k].rating if k in Ship.REACTOR else RATING[k]
		if k=="helm":
			rating = "+%.2f kN·m" % ship.next_gyro_gain()
		label(x+6,873,rating,13,MUTED,70)
		label(x+76,873,"+",17,MINT)


func _short(id: int,port: String) -> String:
	var to := ship.peer(id,port)
	if not to:
		return "None"
	return "%s %02d" % [KIT[ship.parts[to].kind].title,to]


func _branch_controls(k: String) -> void:
	if k in Hull.PASSIVE:
		label(23,862,"Passive",16,MUTED)
	else:
		button("toggle","Cut all" if ship.parts[selected].on else "Enable",22,834,100,45)
	var i := 0
	for key in Sockets.ports(ship.parts[selected]):
		var line := ship.attached(selected,key)
		var name := "Free"
		if line:
			var to: int = ship.parts[selected][line.port] if line.id==selected else line.id
			name = "%s %02d" % [KIT[ship.parts[to].kind].title,to]
		var letter: String = Sockets.letter(key).to_upper() if Ship.controller(k) else ["Trunk","A","B","C"][i]
		var role := letter
		if Ship.controller(k):
			role += " in" if key.ends_with("_in") else " out"
		button("trunk" if letter=="Trunk" else "jack_"+letter.to_lower(),role+"  /  "+name,132+i*217,834,209,45,not line,14)
		i += 1
	button("turn","Turn 90°   Q",1006,834,144,45)
	button("move","Move",1161,834,118,45)
	button("remove","Unbolt",1288,834,130,45)


func _rack_description() -> String:
	var k := "splice" if passive_rack else "junction"
	var size := Hull.footprint(k,0,0).size*Hull.METRES
	var title := "Passive fittings" if passive_rack else "Controllers"
	var feature := "Splices carry power or field signals. Fluid crosses lose more on turns." if passive_rack else _fitting_loss(k)+"    •    Branch meters, limits and shutoffs"
	return "%s    /    %.0f kg    •    %.2f × %.2f m    •    %s" % [title,KIT[k].mass*1000,size.x,size.y,feature]


func _branch_rack() -> void:
	button("controllers","Controllers",22,827,150,28,not passive_rack,14)
	button("passives","Passive fittings",22,858,150,28,passive_rack,14)
	var kinds := Hull.PASSIVE.keys() if passive_rack else Hull.PASSIVE.values()
	kinds.erase("sink_cross" if passive_rack else "header")
	for i in kinds.size():
		var k: String = kinds[i]
		var x := 182+248*i
		button("fit_"+k,"",x,827,240,58)
		box(Rect2(x+1,828,238,3),diagram.socket_color(Ship.BRANCHES[k]))
		label(x+12,851,KIT[k].title,16,TEXT)
		label(x+12,873,["Power to loads","To a pump or radiator","Fuel to chamber","Coils to chamber","Plasma to pickups"][i],14,MUTED)
		label(x+214,864,"+",20,MINT)


func _split_choice(kind: String,x: int,active := false) -> void:
	var passive := kind in Hull.PASSIVE
	var code := "split_passive" if passive else "split"
	if active:
		box(Rect2(x,827,322,58),Color("224344"),MINT)
	else:
		button("swap" if splitting else code,"",x,827,322,58)
	var title := "Passive" if passive else "Control"
	label(x+14,851,title+"    /    "+KIT[kind].title,16,MINT if active else TEXT)
	label(x+14,874,"%.0f kg    •    %s" % [KIT[kind].mass*1000,_fitting_loss(kind)],14,MUTED)


func _line_controls() -> void:
	if occupied or splitting:
		var run := occupied if occupied else splitting
		var kind := ship.branch_kind(run.id,run.port)
		if kind:
			label(24,862,"Split line",16,MINT)
			_split_choice(Ship.counterpart(kind),118,tool in Hull.PASSIVE)
			_split_choice(kind,450,tool==kind)
		elif run.port=="fuel":
			label(24,862,"H₂ supply    /    One line per outlet",16,diagram.HYDROGEN)
		if splitting:
			button("turn","Turn 90°    Q",796,834,164,44)
			label(982,862,"Click the deck to install",15,MUTED)
			button("cancel_split","Cancel",1270,834,148,44)
		else:
			if ship.peer(occupied.id,tool):
				button("route_%d_%s" % [occupied.id,tool],"Edit route",796,834,164,44)
			button("detach","Disconnect   Del",971,834,184,44)
			button("cancel_link","Done",1270,834,148,44)
	else:
		button("cancel_link","Cancel    Esc",24,834,145,44)
		button("link_back","Undo node",180,834,136,44,false,15)
		button("link_snap","Rails  Shift+S",327,834,120,44,snap_trays,14)
		button("link_level","D%02d   %s" % [deck+1,"Ceiling" if deck in link_ceilings else "Floor"],458,834,141,44,deck in link_ceilings,15)
		button("prefer_trays","Prefer trays    P",610,834,177,44,prefer_trays,15)
		var hint := "Click the deck to pin a node. Shift+S toggles snapping to supports."
		var ink := MINT
		if link_nodes:
			hint = "Last node on D%02d    •    Backspace removes it. P keeps your nodes." % (link_nodes[-1].row+1)
		if button_at(pointer)=="route_grid":
			hint = GRID_HELP
		elif button_at(pointer)=="link_level":
			hint = "Switch this deck’s run and snap targets between floor and ceiling."
		elif button_at(pointer)=="link_back":
			hint = "Right-click, Backspace or Ctrl+Z removes the last node."
		elif button_at(pointer)=="link_snap":
			hint = "Snap nodes to nearby mounts and trays on this level."
		elif button_at(pointer)=="prefer_trays":
			hint = "Keep your nodes. Try up to 20% extra length to reuse supports."
		elif preview and (not preview.peer(ghost,tool) or preview.routes[ghost][tool].get("blocked",false)):
			hint = "Route blocked. Resolve the conflict before running the ship."
			ink = RED
		elif preview and link_supports:
			var run: Dictionary = preview.routes[ghost][tool]
			hint = "%.1f m reused    •    %.1f m new mounts    •    Peak %d/%d slots" % [link_supports.shared,maxf(0.0,link_supports.total-link_supports.shared),run.tray_peak,run.tray_limit]
			if run.excess:
				ink = GOLD
				hint += "    •    Crowded"
		elif link_blocked:
			hint = "No clear path to this node. Red sections need attention."
			ink = RED
		label(804,862,hint,15,ink,614)


func _split_preview(s: Ship) -> Array:
	var id: int = splitting.id
	var port: String = splitting.port
	var title := "Split line   /   %s   /   %d°" % [KIT[tool].title,placement_turns(0)*90]
	if not preview:
		return [title+"    •    Place in either view. Q turns the fitting.", KIT[tool].help+" B keeps the line. Esc cancels."]
	if split_blocked:
		return [title+"    /    No clear path for both legs.", "Try another location or press Q to turn. Your original line is still installed."]
	var branch: Dictionary = s.routes[id][port]
	var trunk: Dictionary = s.routes[ghost][Sockets.family(port)]
	var old: Dictionary = ship.routes[id].get(port,{})
	var length: float = branch.length+trunk.length
	var eff: float = branch.eff*trunk.eff*Ship.fitting_eff(tool,"b")
	var info := "%s    •    %.1f → %.1f m    •    %.1f%% → %.1f%% on this section" % [title,old.get("length",0.0),length,100*old.get("eff",0.0),100*eff]
	var change := s.thrust-ship.thrust
	var thrust := "Thrust unchanged" if absf(change)<0.005 else "Thrust %+.2f kN" % change
	var detail := "Branch %.1f m   +   shared line %.1f m    •    %s    •    %s    •    Q turns    /    Click installs    /    Esc cancels" % [branch.length,trunk.length,_fitting_loss(tool),thrust]
	return [info,detail]


func _controls() -> void:
	var p: Dictionary = ship.parts[selected]
	var k: String = p.kind
	if k in Ship.BRANCHES:
		_branch_controls(k)
		return
	var adjustable := k not in ["bunk","cargo"]
	var x := 22
	if adjustable:
		var action_name := "Reset" if p.trip else ("Isolate" if p.on else "Enable")
		button("toggle",_core_action(p) if k=="chamber" else action_name,x,834,100,45,not p.on)
		x += 110
	button("down","−",x,834,39,45,false,22)
	var desc := "%d%%" % roundi(100*p.dial)
	if k=="bunk":
		desc = "%d crew" % roundi(p.dial*2)
	if k=="tank":
		desc = "%.0f kg" % (KIT.tank.kg*p.dial)
	if k=="cargo":
		desc = "%.2f t" % (Ship.PAYLOAD_T*p.dial)
	label(x+50,862,desc,17,MINT)
	button("up","+",x+124,834,39,45,false,21)
	x += 181
	if k in Ship.REACTOR:
		var title := "Link a part" if k=="chamber" else (_short(selected,"reactor") if p.reactor else "Link to chamber")
		button("link",title,x,834,178,45,true)
		x += 187
		if p.reactor:
			button("unlink","Disconnect",x,834,123,45)
			x += 132
	if KIT[k].has("kw") and k not in Ship.SOURCES:
		button("wire","Power  /  "+_short(selected,"feed"),x,834,208,45,false,14)
		x += 217
	if KIT[k].has("heat") or k=="pump":
		button("pipe","Cooling  /  "+_short(selected,"loop"),x,834,222,45,false,14)
		x += 231
	if k=="tank":
		button("fill","Fill",x,834,68,45)
		button("empty","Drain",x+77,834,80,45)
		x += 177
		for jack in ["a_hydrogen_out","b_hydrogen_out"]:
			var line := ship.attached(selected,jack)
			var to := "Connect" if not line else "%s %02d" % [KIT[ship.parts[line.id].kind].title,line.id]
			button(jack,"Outlet %s  /  %s" % [jack[0].to_upper(),to],x,834,202,45,not line,14)
			x += 211
	if k in Ship.FUEL_USERS:
		button("hydrogen_in","H₂  /  "+(_short(selected,"fuel") if p.fuel else "Connect tank"),x,834,154,45,not p.fuel,14)
		x += 163
	if k in Ship.SOURCES and (p.health>=1 or k=="aux"):
		button("power_out" if k=="aux" else "power_in","Power out" if k=="aux" else "Ignition in",x,834,132,45,false,14)
		x += 141
	button("turn","Turn 90°   Q",1006,834,144,45)
	if p.health<1:
		button("service","Overhaul  8s",x,834,132,45)
	button("move","Move",1161,834,118,45)
	button("remove","Unbolt",1288,834,130,45)


func _guide() -> void:
	box(Rect2(268,139,904,614),PANEL,EDGE)
	label(307,189,"MORROW    /    YARD BOOK",24)
	button("close","Close",1024,161,111,40)
	var sections := [
		["MISSIONS    /    M","Pick a job. Hover its targets above the deck controls for details. T checks the mission on a copy of the ship.",
			"Accelerate halfway, then brake. Hover the mission graph for speed, distance and time. Your refit stays aboard."],
		["TWO VIEWS    /    PAGE UP & PAGE DOWN","Ctrl+scroll changes decks. Pan with WASD or Ctrl+drag. Shift+S toggles snap. H shows heat.",
			"Drag a box or press G. Shift-click adjusts the group. E copies the part under the pointer. R opens stores."],
		["REACTOR    /    5","Wire power to a pickup input for ignition. Use a panel with two inputs to switch loads to backup.",
			"Supply H₂ to the injector and generator in Fuel (8). Ignition needs %.1f kW plus controls for %.0f s." % [Ship.IGNITION_KW,Ship.START_SECONDS]],
		["SERVICE TRAYS    /    6","Click a free port, click the deck for nodes, then a matching port. Right-click undoes a node. Esc cancels.",
			"In Trays, click dashed mounts to upgrade or press L to lay a tray. G cycles the grid while routing."],
		["ROOMS    /    7","Click a compartment to test a breach. A cable through a hatch holds it open even if power is off.",
			"Select the wall, choose a line, then use a numbered transit. Add partition builds a wall across the deck."],
		["DOCK TRIAL","Open Engineering data after a mission check to compare thrust and heat over 60 seconds.",
			"Space pauses time. Tab labels equipment. Ctrl+Z undoes a refit."]]
	for i in sections.size():
		var y := 222+70*i
		label(307,y,sections[i][0],14,GOLD)
		label(307,y+25,sections[i][1],16,TEXT,827)
		label(307,y+48,sections[i][2],16,TEXT,827)
	box(Rect2(307,643,827,1),EDGE)
	label(307,673,"Local yard save    /    Unfinished layouts are saved. Resolve conflicts before running.",14,MUTED)
	button("blank","Strip to bare hull",307,690,213,42)
	button("stock","Restore original fit",531,690,215,42)
	button("strip_reactor","Remove reactor",905,690,229,42,true)


func _mission_report() -> void:
	var job: Dictionary = Missions.JOBS[mission]
	var before := Missions.check(mission,ship)
	var r := last_trial
	var passed: bool = qualification.passed
	var failed: int = qualification.failed
	var title := "Qualified for dispatch" if passed else "%d requirement%s unmet" % [failed,"s" if failed!=1 else ""]
	box(Rect2(90,93,1260,714),PANEL,EDGE)
	label(129,138,"MISSION CHECK    /    "+job.title.to_upper()+"    →    "+job.destination.to_upper(),15,MINT)
	label(129,186,title,31,MINT if passed else GOLD)
	label(129,217,"%.1f t loaded    •    %d%% drive    •    %s in %s" % [r.mass,roundi(r.order*100),Missions.distance(job.km),Missions.deadline(job)],17,TEXT)
	button("dismiss","Close   Esc",1187,118,125,38)
	box(Rect2(129,244,1182,65),INK)
	var thrusts := [["THRUST NEEDED",qualification.required,TEXT],["AT START",r.initial,TEXT],
		["LOWEST IN TEST",r.minimum,MINT if r.minimum>=qualification.required else GOLD]]
	for i in thrusts.size():
		var x := 150+i*195
		label(x,267,thrusts[i][0],13,MUTED)
		label(x,294,"%.2f kN" % thrusts[i][1],20,thrusts[i][2])
	box(Rect2(708,255,1,42),EDGE)
	label(735,270,"Estimated trip fuel    %s    •    Dock test used %s" % [_fuel_amount(qualification.fuel_kg),_fuel_amount(r.fuel_kg)],16,TEXT,566)
	label(735,294,"Uses minimum thrust and mean fuel rate from a 60s test on a copy.",15,MUTED,566)
	label(160,347,"REQUIREMENT",14,MUTED)
	label(378,347,"TARGET",14,MUTED)
	label(532,347,"BEFORE TEST",14,MUTED)
	label(686,347,"TEST RESULT",14,MUTED)
	label(846,347,"FINDING",14,MUTED)
	for i in qualification.rows.size():
		var row: Dictionary = qualification.rows[i]
		var prior: Dictionary = before.rows[i]
		var y: int = 389+i*45
		var ink := MINT if row.ok else GOLD
		if not row.ok:
			box(Rect2(129,y-28,1182,44),Color(GOLD,0.08))
		box(Rect2(129,y-29,1182,1),EDGE)
		_check_mark(141,y-6,row.ok)
		label(160,y,row.title,17,TEXT,211)
		label(378,y,row.target,17,TEXT,149)
		label(532,y,prior.value if prior.ok!=null else "—",16,MUTED,145)
		label(686,y,row.value,17,ink,145)
		label(846,y,row.detail,15,ink if not row.ok else MUTED,457)
	box(Rect2(129,691,1182,1),EDGE)
	button("trial_data","Engineering data",129,720,190,50)
	if mission=="rescue":
		button("inspect_breach","See D02 drill",331,720,175,50)
	elif r.first_trip and r.hot_id:
		button("locate","Inspect hottest unit",331,720,203,50)
	button("missions","Missions   M",912,720,173,50)
	button("close","Back to ship",1097,720,214,50,true,17)


func _report() -> void:
	var r := last_trial
	if mission and not trial_data:
		_mission_report()
		return
	var left := 259
	box(Rect2(left,117,922,664),PANEL,EDGE)
	label(left+38,167,"DOCK TRIAL    /    60 SECONDS",24)
	label(left+38,197,"%.0f%% throttle    •    %.2f t freight    •    %d aboard    •    %.1f tonnes" % [100*r.order,r.freight*Ship.PAYLOAD_T,r.crew,r.mass],16,MUTED)
	button("dismiss","Close",left+775,140,109,42)
	var stats := [["MEAN THRUST","%.1f kN" % r.mean],["PEAK HEAT","%.1f °C" % r.peak],["LOW AIR","%.0f%%" % r.air],
		["ENERGY","%.2f kWh" % r.energy],["FUEL USED",_fuel_amount(r.fuel_kg)]]
	for i in stats.size():
		var x := left+38+170*i
		box(Rect2(x,228,162,79),INK)
		label(x+13,254,stats[i][0],13,MUTED)
		label(x+13,288,stats[i][1],22,MINT if i!=1 else GOLD,140)
	var high := 20.0
	for value in r.curve:
		high = maxf(high,absf(value.x))
	label(left+40,342,"THRUST MAGNITUDE    /    0 – %.1f kN" % high,13,MINT)
	label(left+714,342,"HOTTEST    /    0 – 100 °C",13,GOLD)
	box(Rect2(left+40,354,837,157),INK)
	for j in 5:
		box(Rect2(left+41,355+38*j,834,1),EDGE)
	for axis in 2:
		var path := PackedVector2Array()
		for i in r.curve.size():
			var value: Vector2 = r.curve[i]
			var ratio := absf(value.x)/high if axis==0 else value.y/100.0
			path.append(Vector2(left+42+833*i/59.0,508-ratio*150))
		draw_polyline(path,MINT if axis==0 else GOLD,2.7,true)
	label(left+42,529,"0s",13,MUTED)
	label(left+851,529,"60s",13,MUTED)
	var note: String = r.first_trip if r.first_trip else "No new thermal cutout. Minimum thrust %+.1f kN." % r.minimum
	label(left+39,570,note,17,RED if r.first_trip else MINT,830)
	label(left+39,600,"Mean acceleration %+.3f m/s²    •    Worst trim loss %.1f%%    •    Cable losses %.1f kW" % [r.mean/r.mass,(1-r.trim)*100,r.loss],16,TEXT)
	if previous:
		var delta_kn: float = r.mean-previous.mean
		var change := "<0.01 kN" if absf(delta_kn)<0.005 else "%+.2f kN" % delta_kn
		label(left+39,644,"Since last trial    /    %s mean thrust change     %+.1f °C peak     %+.2f kWh     %+.1f g fuel" % [change,r.peak-previous.peak,r.energy-previous.energy,1000*(r.fuel_kg-previous.fuel_kg)],17,GOLD,836)
	else:
		label(left+39,644,"Run another trial to compare the next layout or throttle setting.",16,MUTED)
	if r.hot_id:
		button("locate","Inspect hottest unit    /    "+KIT[ship.parts[r.hot_id].kind].title,left+39,690,363,48)
	if mission:
		button("trial_data","Mission results",left+454,690,220,48)
	button("close","Back to ship",left+686,690,196,48,true)
