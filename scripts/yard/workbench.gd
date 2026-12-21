extends "res://scripts/yard/hud.gd"
## Shift change workbench. Keep the yard's drawing coordinates and input,
## and read only solved ships. All edit and test commands go to the yard.
const COPY_INK := Color("c4b3ff")
const DEEP := Color("061620")
const SIGNAL := Color("62e1d2")
const ALERT := Color("ff8273")
const AIR_PAGE := 6
var numbers := SystemFont.new()
var face := SystemFont.new()
var trace := []
var air_page := 0
var details := false


func _init() -> void:
	numbers.font_names = PackedStringArray(["Consolas","DejaVu Sans Mono","Menlo","monospace"])
	face.font_names = PackedStringArray(["Bahnschrift","Segoe UI","DejaVu Sans"])


func _station() -> bool:
	return mission=="ferry" and not (draft or selecting() or carrying or splitting or branch_rack or ship.conflicts or layer in ["rooms","trays"]) and (not tool or moving())


func _panel() -> bool:
	if not _station() or details:
		return false
	if moving():
		return tool in ["bunk","air"] and ghost and preview and not preview.conflicts
	if selected:
		return ship.parts[selected].kind not in Ship.BRANCHES
	return layer in ["reactor","feed","ship"]


func _remember_view() -> void:
	trace.append({"id":selected,"deck":deck,"layer":layer,"scale":plan_scale,"wide":expanded(),
		"centre":plan_coords(plan_rect.get_center()),"details":details,"page":air_page})
	if trace.size()>24:
		trace.pop_front()


func _return_view() -> void:
	if not trace:
		return
	var v: Dictionary = trace.pop_back()
	cancel()
	layer = v.layer
	show_deck(v.deck)
	_camera(v.wide,v.scale,v.centre)
	selected = v.id if ship.parts.has(v.id) else 0
	details = v.details
	air_page = v.page
	buttons.clear()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and not modal and _station():
		if event.keycode==KEY_BACKSPACE and trace and not tool:
			_return_view()
			return
		if event.keycode==KEY_ESCAPE and copy_from and ship.parts.has(copy_from):
			var id := copy_from
			cancel()
			selected = id
			buttons.clear()
			return
	super._input(event)


func pointer_down(pos: Vector2,additive := false) -> void:
	if mission=="ferry" and not modal and in_drawing(pos) and not button_at(pos) and not tool and not draft:
		details = false
		trace.clear()
	super.pointer_down(pos,additive)


func action(code: String) -> void:
	if mission!="ferry":
		super.action(code)
		return
	if code in ["watch_reserve","watch_capacity"]:
		code = "watch_air"
	if _station() and modal=="trial" and code=="missions":
		var prior := selected
		super.action(code)
		selected = prior
		return
	if (_station() and not modal) or modal=="trial":
		if code.begins_with("path_"):
			code = "follow_"+code.trim_prefix("path_")
		if code=="watch_air" or code.begins_with("follow_"):
			var id := code.trim_prefix("follow_").to_int() if code!="watch_air" else 0
			if id and not ship.parts.has(id):
				return
			_remember_view()
			modal = ""
			cancel()
			air_page = 0
			details = false
			layer = "feed"
			if id:
				var kind: String = ship.parts[id].kind
				if kind in Ship.BRANCHES:
					layer = Sockets.service(Ship.BRANCHES[kind])
				elif kind=="tank":
					layer = "fuel"
				elif kind in ["pump","fins"]:
					layer = "loop"
				elif kind in Ship.REACTOR:
					layer = "reactor"
				show_deck(ship.service_deck(id))
				selected = id
				if expanded():
					frame_plan()
			buttons.clear()
			return
		if not modal:
			match code:
				"air_next","air_prev":
					air_page += 1 if code=="air_next" else -1
					return
				"station_back":
					_return_view()
					return
				"station_details":
					details = not details
					buttons.clear()
					return
				"help","missions":
					# A reference interruption must not drop a working selection.
					if not tool:
						var id := selected
						super.action(code)
						selected = id
						return
	if code in ["undo","redo","stock","blank","strip_reactor","take_job","free_refit","remove","rack","rooms","trays","branches","group_box"]:
		trace.clear()
		air_page = 0
	if code in ["rack","undo","redo","ship","reactor","feed","loop","trim","fuel","heat","rooms","trays","take_job","free_refit","stock","blank","strip_reactor","remove"] or code.begins_with("fit_"):
		details = false
	super.action(code)


# The number column is right aligned. Keep the measured quantity and unit
# together even when the platform substitutes a wider font.
func _type(x: int,y: int,w: int,value: String,size: int,tint: Color=TEXT,right:=false,mono:=false) -> void:
	var font := numbers if mono else face
	while size>12 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w:
		size -= 1
	draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT,w,size,tint)


func _key(code: String,title: String,x: int,y: int,w: int,h:=38,primary:=false,locked:=false) -> void:
	var rect := Rect2(x,y,w,h)
	var over := not locked and rect.has_point(pointer)
	if not locked:
		buttons[code] = rect
	var ink := DEEP if primary and not locked else (MUTED if locked else TEXT)
	box(rect,DEEP if locked else (SIGNAL.lightened(0.18) if primary and over else SIGNAL if primary else Color("285062") if over else FACE),SIGNAL if over else EDGE)
	var size := 16
	while size>12 and face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w-10:
		size -= 1
	draw_string(face,Vector2(x,y+(h+size)*0.5-2),title,HORIZONTAL_ALIGNMENT_CENTER,w,size,ink)


func _instrument(x: int,w: int,caption: String,value: String,tint:=TEXT) -> void:
	box(Rect2(x-10,9,1,36),EDGE)
	_type(x,19,w,caption,13,MUTED)
	_type(x,41,w,value,20,tint,false,true)


func _mission_instruments(s: Ship) -> Dictionary:
	if not _station():
		return super._mission_instruments(s)
	var check := mission_check()
	var need := Missions.required_thrust(Missions.JOBS.ferry,ship.mass)
	var peak: float = ship.parts[ship.hottest].temp if ship.hottest else Ship.AMBIENT
	var basis := "PREVIEW" if preview else ("DOCK PASS" if check.passed else "DOCK FAIL" if check.measured else "ESTIMATE")
	var held := moving() or not modal.is_empty()
	box(Rect2(0,0,1440,100),DEEP)
	for i in 3:
		draw_line(Vector2(15+i*6,38),Vector2(19+i*6,21-i*4),SIGNAL,3,true)
	_type(42,21,100,"MR-38   /   YARD",13,SIGNAL)
	_type(41,42,108,"MORROW",20)
	_instrument(160,112,"SHIP NOW","HELD" if held else "PAUSED" if paused else "RUNNING",SIGNAL if not paused and not held else TEXT)
	_instrument(280,195,"THRUST  /  NEED","%.2f / %.2f kN" % [ship.thrust,need],GOLD if ship.thrust<need else TEXT)
	_instrument(490,180,"BUS  /  CAPACITY","%.1f / %.1f kW" % [ship.draw,ship.capacity],GOLD if ship.draw+0.01<ship.demand else TEXT)
	_instrument(684,104,"HOTTEST","%.1f °C" % peak,ALERT if peak>=Ship.GUARD_TEMP else GOLD if peak>=WARM_TEMP else TEXT)
	_instrument(807,91,"TRIM LOSS","%.2f%%" % absf(Missions.trim_percent(ship.balance)))
	_instrument(912,94,"MASS","%.1f t" % ship.mass)
	_key("pause","Tool hold" if moving() else "Run   Space" if paused else "Pause   Space",1017,7,113,39,false,held)
	_key("trial","On copy" if modal=="trial" else "Results   T" if check.measured else "Dock test   T",1138,7,121,39,true,held)
	_key("help","Log   J",1267,7,72,39,false,held)
	_key("missions","Jobs   M",1347,7,82,39,false,held)
	box(Rect2(0,53,1440,47),PANEL)
	_type(17,73,164,Missions.JOBS.ferry.title,18)
	_type(17,91,164,basis,14,COPY_INK if preview or check.measured else MUTED)
	var hovered := {}
	var w := 250
	for i in check.rows.size():
		var r: Dictionary = check.rows[i]
		var x: int = 186+w*i
		var air: bool = i in [1,2] and not tool and not modal
		var cell := Rect2(x,53,w,47)
		var color := GOLD if r.ok==false else MUTED if r.ok==null else SIGNAL
		if air:
			buttons["watch_capacity" if i==1 else "watch_reserve"] = cell
		if cell.has_point(pointer) and not modal:
			box(cell,FACE)
			hovered = r
		box(Rect2(x,60,1,32),EDGE)
		_check_mark(x+16,69,r.ok)
		var name: String = ["ABOARD","AIR CAPACITY","CABIN MIN · COPY" if check.measured else "CABIN RESERVE","TRAVEL TIME","NEW CUTOUTS"][i]
		_type(x+31,73,212,name+("    ›" if air else ""),14,color)
		_type(x+31,93,212,"Pending   /   none allowed" if r.ok==null and not check.draft else r.compact,17,GOLD if r.ok==false else TEXT,false,true)
	return hovered


func _toolbar() -> void:
	if not _station():
		super._toolbar()
		return
	box(Rect2(0,100,1440,34),DEEP)
	var x := 10
	for item in [["ship","Hull",52],["reactor","Reactor",77],["feed","Power",66],["loop","Cooling",77],["heat","Heat H",65],["fuel","Fuel",51],["trim","Balance",75],["trays","Trays",58],["rooms","Rooms",67]]:
		var r := Rect2(x,100,item[2],34)
		buttons[item[0]] = r
		if layer==item[0] or r.has_point(pointer):
			box(Rect2(x,131,item[2],3),SIGNAL if layer==item[0] else MUTED)
		draw_string(face,Vector2(x,123),item[1],HORIZONTAL_ALIGNMENT_CENTER,item[2],16,SIGNAL if layer==item[0] else MUTED)
		if item[0]=="trays" and ship.space.crowded:
			draw_circle(Vector2(x+item[2]-3,107),3,ALERT)
		x += item[2]
	_key("cut","Cut / patch",609,102,89,30)
	_key("names","Labels",702,102,63,30,names)
	_type(781,122,90,"SHIP DRIVE",14,MUTED)
	for i in 5:
		_key("throttle_%d" % (25*i),["Stop","25%","50%","75%","Full"][i],863+i*57,102,54,30,is_equal_approx(ship.order,0.25*i))
	_key("undo","Undo",1154,102,64,30)
	_key("redo","Redo",1222,102,62,30)
	if trace and not tool and not details:
		_key("station_back","Back   Backspace",1289,102,140,30)
	elif not tool and details:
		_key("station_details","Operate",1289,102,140,30)


func _panel_base(tag: String,title: String,state: String,tint: Color) -> void:
	box(Rect2(1092,134,348,630),DEEP)
	box(Rect2(1092,134,348,72),PANEL)
	box(Rect2(1092,134,1,630),EDGE)
	box(Rect2(1092,134,4,72),tint)
	_type(1111,157,202,tag,14,tint,false,true)
	_type(1111,189,207,title,25)
	_type(1318,189,105,state,15,tint,true)


func _reading_row(y: int,name: String,value: String,tint:=TEXT) -> void:
	_type(1111,y,134,name,16,MUTED)
	_type(1247,y,175,value,17,tint,true,true)
	box(Rect2(1111,y+9,311,1),EDGE)


func _trend(s: Ship) -> String:
	if is_equal_approx(s.breathing,s.crew):
		return "Steady"
	if s.breathing<s.crew:
		return ("Will fall" if paused else "Falling") if s.air>0 else "Depleted"
	return "Refilling" if s.air<100 else "Full"


func _watch(summary_only:=false) -> void:
	var target := maxi(ship.crew,Missions.JOBS.ferry.people)
	var shortfall := ship.breathing<target-0.00001
	_panel_base("D01–05    /    SHIP NOW","Life support","SHORT" if shortfall else "COVERED",GOLD if shortfall else SIGNAL)
	_type(1111,242,310,"%.1f  /  %d people" % [ship.breathing,target],26,GOLD if shortfall else SIGNAL,false,true)
	_reading_row(276,"Aboard / job","%d / %d" % [ship.crew,Missions.JOBS.ferry.people])
	_reading_row(310,"Cabin reserve","%.1f%%  %s" % [ship.air,_trend(ship)],GOLD if ship.breathing<ship.crew else TEXT)
	_reading_row(344,"Dock minimum","%.1f%%   copy" % (floorf(last_trial.air*10)/10) if qualification else "Untested",COPY_INK)
	if summary_only:
		return
	_type(1111,387,311,"SCRUBBERS    /    SELECT TO OPERATE",14,SIGNAL)
	var ids := []
	for id in ship.parts:
		if ship.parts[id].kind=="air":
			ids.append(id)
	air_page = clampi(air_page,0,maxi(0,ceili(float(ids.size())/AIR_PAGE)-1))
	var start_at := air_page*AIR_PAGE
	for i in mini(AIR_PAGE,ids.size()-start_at):
		var id: int = ids[start_at+i]
		var p: Dictionary = ship.parts[id]
		var y := 401+i*44
		var rect := Rect2(1110,y,312,41)
		buttons["follow_%d" % id] = rect
		box(rect,FACE if rect.has_point(pointer) else PANEL)
		_type(1118,y+26,124,"D%02d   %s" % [p.row+1,Ship.Layout.label(ship,id)],15)
		_type(1247,y+26,67,"%.0f%%" % (p.dial*100) if p.on else "OFF",16,MUTED,true,true)
		_type(1320,y+26,94,"%.1f   ›" % p.output,18,SIGNAL if p.output else GOLD,true,true)
	if not ids:
		_type(1111,437,310,"No scrubbers installed. Fit one below.",16,GOLD)
	if ids.size()>AIR_PAGE:
		_key("air_prev","Previous",1110,666,151,36,false,not air_page)
		_key("air_next","Next",1269,666,153,36,false,start_at+AIR_PAGE>=ids.size())
	else:
		_type(1111,687,311,"Setting    /    people supported per unit",15,MUTED)
	_key("station_details","Layer instruments",1110,710,312,40)


func _views(s: Ship) -> void:
	if not _panel():
		super._views(s)
		return
	_plan_toolbar()
	if moving() or selected:
		_unit(s,ghost if moving() else selected)
	else:
		_watch()


func _state(p: Dictionary) -> String:
	if p.kind in ["bunk","cargo"]:
		return "LOADED" if p.dial else "EMPTY"
	if p.trip:
		return "TRIPPED"
	if p.service:
		return "SERVICE"
	if p.kind=="chamber":
		if p.start_left:
			return "STARTING"
		if not p.on:
			return "COLD"
		if not p.limit:
			return "OFFLINE"
	if not p.on:
		return "ISOLATED"
	if p.kind=="tank":
		return "SUPPLYING" if p.kg_h else "STANDBY" if p.dial else "EMPTY"
	if not p.dial:
		return "IDLE"
	if p.want and not p.kw:
		return "NO POWER"
	return "RUNNING" if p.kw or p.output or p.cool else "IDLE"


func _unit(s: Ship,id: int) -> void:
	var p: Dictionary = s.parts[id]
	var k: String = p.kind
	var g := ComponentGuide.new(s,id,Missions.JOBS.ferry)
	var tint := COPY_INK if moving() else ALERT if p.trip else GOLD if g.warning else SIGNAL
	var where := "D%02d" % (p.row+1) if p.row<5 else "HULL"
	_panel_base(where+"    /    "+("PREVIEW" if moving() else "SHIP NOW"),Ship.Layout.label(s,id),_state(p),tint)
	var hero := g.summary
	var rows := [[g.labels[1],"%.2f %s" % [g.demand,g.unit]],["Delivered","%.2f %s" % [g.actual,g.unit]],
		[g.labels[2],"%.2f %s" % [g.available,g.unit]],["Rated","%.2f %s" % [g.rated,g.unit]]]
	var cause := g.status
	var reason := g.detail
	if KIT[k].has("heat"):
		hero = "%.1f °C   %+.2f °C/s" % [p.temp,p.rate]
		if p.trip:
			cause = "Reset available" if p.temp<=Ship.COLD else "Reset locked above %.0f °C" % Ship.COLD
			reason = "Protection latched. The order is retained."
	if k=="air":
		hero = "%.1f people" % p.output
		rows = [["Needed now","%.1f people" % g.demand],["Delivered","%.1f people" % p.output],
			["Rated at full","%.1f people" % g.rated],["Power in / ask","%.2f / %.2f kW" % [p.kw,p.want]]]
		if s.active(id) and p.kw+0.001>=p.want and p.output+0.001>=p.dial*g.rated:
			if g.demand>p.output+0.001:
				cause = "Dial limits output" if p.dial<1 else "At rated capacity"
				reason = "Power met. Ship short by %.1f." % (g.demand-p.output)
			else:
				cause = "Current demand met"
				reason = "Ship support %.1f for %d aboard." % [s.breathing,s.crew]
		elif not p.on:
			reason = "No draw until enabled. Dial retained."
	elif k=="bunk":
		hero = "%d / 2 occupied" % roundi(g.actual)
		rows = [["Crew before","%d aboard" % (ship.crew if moving() else s.crew-roundi(g.actual))],
			["With quarters","%d / %d aboard" % [s.crew,Missions.JOBS.ferry.people]],
			["Air capacity","%.1f people" % s.breathing],["Gross mass","%.2f t" % s.part_mass(id)]]
		if not moving():
			rows[0] = ["Needed here","%d people" % roundi(g.demand)]
		if s.breathing<s.crew:
			cause = "Reserve will fall" if paused or moving() else cause
			reason = "Support short by %.1f for this load." % (s.crew-s.breathing)
	elif k=="tank":
		hero = "%.1f / %.0f kg" % [p.dial*KIT.tank.kg,KIT.tank.kg]
		rows = [["Requested","%.3f kg/h" % (g.demand/24)],["Draw","%.3f kg/h" % p.kg_h],
			["24 h demand","%.1f kg" % g.demand],["Usable","%.1f kg" % g.available]]
	elif k=="chamber":
		rows[3] = ["Hydrogen","%.3f kg/h" % (p.kw*KIT.chamber.kg_per_kwh)]
		if p.on and p.kw>=g.demand-0.001 and p.limit>0:
			cause = "Demand met  /  " + KIT[p.bottleneck].title + " ceiling"
		if not p.on and not p.trip and not p.service:
			rows[3] = ["Start / free","%.2f / %.2f kW" % [p.start_need,p.start_kw]]
			reason = "Run time to finish ignition." if p.start_left else s.start_blocker(id)
			if not reason:
				reason = "Start available. Run time for %.0f s." % Ship.START_SECONDS
	elif k in Ship.ENGINES:
		rows[3] = ["Power in / ask","%.2f / %.2f kW" % [p.kw,p.want]]
	elif k in ["pump","fins"]:
		rows[3] = ["Condition","%.0f%%" % (p.health*100)]
	_type(1111,245,310,hero,26,SIGNAL if not moving() else COPY_INK,false,true)
	for i in rows.size():
		_reading_row(280+32*i,rows[i][0],rows[i][1])
	_type(1111,420,311,cause,18,tint)
	_type(1111,445,311,reason,15,MUTED)
	if moving():
		_type(1111,500,311,"PLACEMENT    /    HELD",14,COPY_INK)
		_reading_row(540,"Ship now","%.1f t" % ship.mass)
		_reading_row(573,"If fitted","%.1f t" % s.mass)
		_reading_row(606,"Thrust needed","%.2f kN" % Missions.required_thrust(Missions.JOBS.ferry,s.mass))
		_type(1111,671,311,"Click a clear mounting to fit.",17)
		_type(1111,701,311,"Q turns    /    Esc discards preview",16,MUTED)
		return
	if modal=="trial" and not trial_data:
		_trial_context()
	else:
		_connections(s,id)
		_operate(p)


func _connections(s: Ship,id: int) -> void:
	_type(1111,477,311,"CONNECTIONS    /    FOLLOW",14,MUTED)
	var peers := []
	for key in Sockets.ports(s.parts[id]):
		var line := s.attached(id,key)
		if line:
			var peer: int = line.id if line.id!=id else s.parts[id][line.port]
			if peer and peer not in peers:
				peers.append(peer)
	for i in mini(4,peers.size()):
		var peer: int = peers[i]
		_key("follow_%d" % peer,Ship.Layout.label(s,peer)+"   ›",1110+160*(i%2),488+44*floori(i/2.0),152)
	if s.parts[id].kind in ["air","bunk"]:
		if s.parts[id].kind=="bunk":
			_type(1111,518,311,"Shared cabin air",16)
		elif s.peer(id,"feed"):
			_type(1270,513,152,"%.1f%% leg" % (100*s.routes[id].feed.eff),16,MUTED,true,true)
		else:
			_type(1111,518,311,"No power feed",16,GOLD)
		_type(1111,559,311,"Cabin  %.1f%%    /    %s" % [s.air,_trend(s)],16,SIGNAL if s.breathing>=s.crew else GOLD)
	elif not peers:
		_type(1111,518,311,"No equipment connected",16,MUTED)


func _operate(p: Dictionary) -> void:
	var k: String = p.kind
	var load_only := k in ["bunk","cargo"]
	var text := "Reset" if p.trip else ("Isolate" if p.on else "Enable")
	if k=="chamber":
		text = _core_action(p)
	_type(1111,602,310,"OPERATE",14,SIGNAL)
	if not load_only:
		var locked: bool = p.service>0 or (p.trip and p.temp>Ship.COLD)
		_key("toggle",text+("  ×" if locked else ""),1110,615,125,41,false,locked)
	var dial := "%.0f%%" % (100*p.dial)
	if k=="bunk":
		dial = "%d crew" % roundi(p.dial*2)
	elif k=="cargo":
		dial = "%.2f t" % (p.dial*Ship.PAYLOAD_T)
	elif k=="tank":
		dial = "%.0f kg" % (p.dial*KIT.tank.kg)
	if load_only:
		_type(1111,642,123,"Occupancy" if k=="bunk" else "Payload",16,MUTED)
	_key("down","−",1240,615,42,41,false,p.dial<=0)
	_type(1289,642,82,dial,18,SIGNAL,false,true)
	_key("up","+",1380,615,42,41,false,p.dial>=1)
	var actions := []
	if k in Ship.REACTOR:
		actions.append(["link","Link part"])
		if p.reactor:
			actions.append(["unlink","Disconnect"])
	if KIT[k].has("kw") and k not in Ship.SOURCES:
		actions.append(["wire","Power in"])
	if KIT[k].has("heat") or k=="pump":
		actions.append(["pipe","Cooling"])
	if k=="air" and ship.peer(selected,"feed"):
		actions.append(["route_%d_feed" % selected,"Edit route"])
	if k=="tank":
		actions = [["fill","Fill"],["empty","Drain"],["a_hydrogen_out","Outlet A"],["b_hydrogen_out","Outlet B"]]
	if k in Ship.FUEL_USERS:
		actions.append(["hydrogen_in","H₂ supply"])
	if k in Ship.SOURCES and (p.health>=1 or k=="aux"):
		actions.append(["power_out","Power out"] if k=="aux" else ["power_in","Ignition in"])
	if p.health<1:
		actions.append(["service","Overhaul 8 s"])
	for i in actions.size():
		var code: String = actions[i][0]
		var locked: bool = (code=="service" and p.service>0) or (code=="fill" and p.dial>=1) or (code=="empty" and p.dial<=0)
		_key(code,actions[i][1],1110+160*(i%2),665+44*floori(i/2.0),152,38,false,locked)
	if load_only:
		_type(1111,695,311,"Changes apply immediately.",16)
		_type(1111,725,311,"Ctrl+Z restores the previous snapshot.",15,MUTED)


func _feed_path(id: int) -> void:
	var x := 110
	var seen := []
	while id and id not in seen:
		seen.append(id)
		var p: Dictionary = ship.parts[id]
		var caption := Ship.Layout.label(ship,id)
		if id==selected:
			_type(x,792,156,caption,17)
		else:
			_type(x-21,792,20,"‹",20,MUTED)
			_key("path_%d" % id,caption,x,770,156,34)
		x += 190
		if x>900:
			if p.kind not in Ship.SOURCES:
				_type(x,792,146,"More upstream",14,MUTED)
			break
		if p.kind in Ship.SOURCES:
			break
		if p.kind=="junction" and p.panel.trunks.size()!=1:
			_type(x,792,155,"Inspect inputs",16,GOLD)
			break
		if not ship.peer(id,"feed"):
			_type(x,792,155,"No feed",16,ALERT)
			break
		id = ship.peer(id,"feed")


func _feedback(s: Ship) -> void:
	if not _panel() or not selected or tool:
		super._feedback(s)
		return
	var p: Dictionary = s.parts[selected]
	var needed := maxi(s.crew,Missions.JOBS.ferry.people)
	var margin := s.breathing-needed
	var tint := GOLD if margin < -0.00001 else SIGNAL
	box(Rect2(0,764,1440,136),DEEP)
	box(Rect2(0,764,1440,1),EDGE)
	_type(20,792,100,"TRACE",14,SIGNAL)
	if p.feed or p.kind=="air":
		_feed_path(selected)
	else:
		_type(110,792,945,Ship.Layout.label(ship,selected)+"    /    "+layer.capitalize(),17)
	var msg := _status(ship,selected)
	if timer>0:
		msg = notice
	elif button_at(pointer) in ["undo","redo"]:
		msg = "Snapshot history restores time, heat, service and fuel with the layout."
	elif button_at(pointer)=="copy":
		msg = "New hardware with matching settings and free ports. Esc cancels."
	elif button_at(pointer)=="turn":
		msg = "Facing %d°    /    Q clockwise    Shift+Q counterclockwise" % (90*p.turns)
	_type(20,819,1037,msg,15,GOLD if timer>0 else MUTED)
	_key("station_details","Layer instruments",1080,776,173,41)
	_type(1263,804,158,"D%02d   /   %d°" % [s.service_deck(selected)+1,90*p.turns],16,MUTED,true,true)
	box(Rect2(0,832,1440,68),PANEL)
	box(Rect2(0,832,5,68),tint)
	_type(20,855,198,"SHIFT CHANGE    /    AIR",14,tint)
	_type(20,883,590,"%.1f for %d required     /     %+.1f margin     /     %.1f%% reserve" % [s.breathing,needed,margin,s.air],18,TEXT)
	_key("watch_air","Trace air",602,845,125,42)
	_key("copy","Copy   E",754,845,121,42)
	_key("move","Move",882,845,109,42)
	_key("turn","Turn   Q",998,845,120,42)
	_key("remove","Unbolt",1125,845,112,42)
	_key("rack","Stores   R",1263,845,158,42)


func _trial_context() -> void:
	_type(1111,501,311,"CABIN    /    SHIP NOW",14,SIGNAL)
	_reading_row(540,"Aboard","%d people" % ship.crew)
	_reading_row(575,"Sustained air","%.1f people" % ship.breathing)
	_reading_row(610,"Reserve","%.1f%%" % ship.air)
	_type(1111,675,311,"Return to the ship to operate.",16,MUTED)


func _draw() -> void:
	if mission!="ferry" or modal!="trial" or trial_data or not _station():
		super._draw()
		return
	# Results replace the drawings. Keep the actual machine and ship readings
	# alongside, but never let a click fall through to an operating control.
	buttons.clear()
	_mission_instruments(ship)
	box(Rect2(0,100,1440,800),DEEP)
	if selected and ship.parts[selected].kind not in Ship.BRANCHES:
		_unit(ship,selected)
	else:
		_watch(true)
		_type(1111,417,310,"SHIP NOW    /    POWER",14,SIGNAL)
		_reading_row(458,"Demand","%.2f kW" % ship.demand)
		_reading_row(492,"Draw","%.2f kW" % ship.draw)
		_reading_row(526,"Line losses","%.2f kW" % ship.loss)
		_reading_row(560,"Fuel aboard","%.1f kg" % ship.fuel_kg)
	buttons.clear()
	_mission_report()


func _mission_report() -> void:
	if not _station():
		super._mission_report()
		return
	var job: Dictionary = Missions.JOBS.ferry
	var before := Missions.check(mission,ship)
	var r := last_trial
	var pass_color := SIGNAL if qualification.passed else GOLD
	box(Rect2(0,134,1092,630),DEEP)
	box(Rect2(0,100,1440,3),COPY_INK)
	_type(28,148,880,"SHIFT CHANGE     /     "+job.destination.to_upper()+"     /     60 s DOCK TEST     /     COPY",17,COPY_INK)
	_type(28,195,880,"Dock checks passed" if qualification.passed else "%d checks failed" % qualification.failed,34,pass_color)
	_key("dismiss","Close   Esc",935,136,130,41)
	_type(28,226,1018,"Ship unchanged     /     %.1f t     /     %.0f%% drive     /     %s in %s" % [r.mass,r.order*100,Missions.distance(job.km),Missions.deadline(job)],18,MUTED)
	box(Rect2(28,249,1036,76),PANEL)
	_in_report(43,"THRUST NEEDED","%.2f kN" % qualification.required)
	_in_report(231,"AT START","%.2f kN" % r.initial)
	_in_report(398,"MINIMUM","%.2f kN" % r.minimum)
	_in_report(562,"CABIN NOW","%.1f%%" % ship.air)
	_in_report(728,"COPY MINIMUM",qualification.rows[2].value)
	_in_report(910,"PEAK ON COPY","%.1f °C" % r.peak)
	for pair in [[57,"REQUIREMENT"],[265,"TARGET"],[394,"SHIP NOW"],[534,"TEST COPY"],[676,"FINDING"]]:
		_type(pair[0],354,200,pair[1],14,MUTED)
	for i in qualification.rows.size():
		var row: Dictionary = qualification.rows[i]
		var prior: Dictionary = before.rows[i]
		var y: int = 398+i*46
		var tint := SIGNAL if row.ok else GOLD
		var finding: String = row.detail
		if i==2 and not row.ok and ship.air>=90:
			finding = "Reserve fell below 90% on the copy."
		if not row.ok:
			box(Rect2(28,y-29,1036,45),Color(GOLD,0.09))
		box(Rect2(28,y-30,1036,1),EDGE)
		_check_mark(42,y-6,row.ok)
		_type(57,y,204,row.title,18)
		_type(265,y,125,row.target,17)
		_type(394,y,137,prior.value if prior.ok!=null else "Pending",17,MUTED,false,true)
		_type(534,y,137,row.value,17,tint,false,true)
		_type(676,y,384,finding,15,tint if not row.ok else MUTED)
	box(Rect2(28,599,1036,1),EDGE)
	_type(28,635,1036,"Dock use  %s     /     Trip estimate  %s at mean burn and minimum thrust" % [_fuel_amount(r.fuel_kg),_fuel_amount(qualification.fuel_kg)],17)
	var hours := Missions.travel_seconds(job.km,ship.mass,ship.thrust)/3600.0
	var risk := ship.first_dry and hours>ship.hours_to_dry
	var note := "Trip fuel is advisory. A dock pass covers only the five checks above."
	if risk:
		note = "Advisory    /    At current rates tank %02d runs dry %.1f h before arrival. Endurance is outside the dock checks." % [ship.first_dry,hours-ship.hours_to_dry]
	_type(28,675,1036,note,17,GOLD if risk else MUTED)
	box(Rect2(0,764,1440,136),PANEL)
	_type(28,800,1310,"DOCK RECORD    /    Return to the same selection or follow the air supply to its equipment.",17,MUTED)
	_key("trial_data","Engineering data",28,822,190,49)
	_key("missions","Jobs   M",231,822,126,49)
	if r.first_trip and r.hot_id:
		_key("locate","Inspect hottest unit",370,822,179,49)
	_key("watch_air","Trace air supply",1000,822,192,49,not qualification.passed)
	_key("close","Back to ship",1206,822,199,49,qualification.passed)


func _in_report(x: int,caption: String,value: String) -> void:
	_type(x,277,150,caption,14,MUTED)
	_type(x,308,150,value,23,TEXT,false,true)
