extends "res://scripts/derelict/vessel.gd"
const INK := Color("0b141e")
const BASE := Color("111f2c")
const FACE := Color("1c303d")
const EDGE := Color("395362")
const TEXT := Color("f0e8d3")
const MUTED := Color("a2b7bd")
const MINT := Color("85e4cc")
const GOLD := Color("ffb95f")
const RUST := Color("ff9766")
const MODEL := {"desk":"HALDANE    /    DYNAMOMETER  06","drive":"MK IV    /    No. 0448    •    2184",
	"pot":"F-6    /    SERVICE POT","valve":"JACKET FEED    /    V-2","pump":"GULL    /    P-7    •    48 V",
	"cooler":"RADIATOR    /    HX-9","board":"DISTRIBUTION    /    48 V DC",
	"bench":"TOOLS    /    SINK    •    LOCKER 4","spare":"SALVAGE    /    CRADLE B"}


func box(r: Rect2, color: Color, outline := Color.TRANSPARENT) -> void:
	draw_rect(r,color)
	if outline.a:
		draw_rect(r,outline,false,1)


func label(x: float,y: float,value: String,size := 17,color := TEXT) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)


func words(x: float,y: float,value: String,width: float,size := 17,color := TEXT) -> void:
	draw_multiline_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,width,size,-1,color)


func button(id: String,title: String,r: Rect2,active := false,sz := 16) -> void:
	var over := r.has_point(get_viewport().get_mouse_position())
	buttons[id] = r
	box(r,Color("28424b") if over or active else FACE,MINT if active else (GOLD if over else EDGE))
	draw_string(ThemeDB.fallback_font,r.position+Vector2(0,r.size.y/2+sz*0.34),title,
			HORIZONTAL_ALIGNMENT_CENTER,r.size.x,sz,GOLD if over else (MINT if active else TEXT))


func _draw() -> void:
	buttons.clear()
	panel = Rect2()
	_header()
	_footer()
	if journal or arrival:
		buttons.clear()
		box(Rect2(0,0,1440,900),Color(INK,0.73))
		if arrival:
			_made_fast()
		else:
			_journal()
		return
	if section.editing:
		_refit_ui()
		return
	if overview:
		_section_ui()
	if current_site():
		_local(current_site())
	_markers()


func _header() -> void:
	box(Rect2(0,0,1440,78),INK)
	for i in 3:
		var a := Vector2(21+9*i,50)
		draw_line(a,a+Vector2(10,-26),GOLD,5)
	label(68,36,"MORROW",23)
	label(69,58,"5 DECKS   /   MR–38" if overview else "ENGINE ROOM   /   03",13,MUTED)
	var where := "North Layup   →   Kite Yard"
	if plant.arrived():
		where = "Kite Yard   /   Moored"
	elif plant.off_dock:
		where = "%s   •   %.0f%% to Kite" % [plant.location(),100*plant.progress/Plant.ROUTE]
	var state: String = Plant.ORDER_NAMES[plant.order]
	if plant.trip:
		state = "Cutout"
	elif not plant.supplied(0):
		state = "Isolated"
	elif plant.governor() < 1.0 and plant.order:
		state = "Limiting"
	var items := [[283,"TRANSFER",where,TEXT],[589,"TELEGRAPH",state,GOLD if plant.trip else TEXT],
		[768,"THRUST","%.1f kN" % plant.thrust(),MINT],
		[918,"JACKET","%.1f °C  %s" % [plant.temp,"↑" if plant.trend()>0.06 else ("↓" if plant.trend() < -0.06 else "")],RUST if plant.temp>79 else TEXT]]
	for item in items:
		box(Rect2(item[0]-20,18,1,42),EDGE)
		label(item[0],29,item[1],13,MUTED)
		label(item[0],56,item[2],19,item[3])
	button("speed","4×   Space" if fast else "1×   Space",Rect2(1094,18,119,43),fast)
	button("journal","Ship’s log    J",Rect2(1225,18,193,43))
	box(Rect2(0,76,1440,2),EDGE)
	if plant.off_dock or plant.arrived():
		box(Rect2(0,75,1440*plant.progress/Plant.ROUTE,3),MINT)


func _footer() -> void:
	box(Rect2(0,852,1440,48),INK)
	var text := "Select a station    •    Scroll to zoom    •    Middle-drag to pan" if overview else "Click equipment    •    WASD to walk    •    Scroll to zoom"
	if new_shift:
		text = "Bring Morrow to Kite Yard. Select a room or a piece of equipment."
	if room.hover:
		text = SITES[room.hover][3]+"    /    Click to inspect locally"
	if notice_time > 0:
		text = notice
	if room.target:
		text = "Walking to "+SITES[room.target][3].to_lower()+"     •     Esc to cancel"
	if job:
		text = "Working at the "+SITES[room.selected][3].to_lower()+"     •     Esc to cancel"
	if section.editing:
		label(20,882,notice if notice_time>0 else "Refit   /   Scroll to zoom    •    Middle-drag to pan    •    Esc to cancel",15,GOLD if notice_time>0 else TEXT)
		label(746,881,"%d crates aboard     •     %d bunks     •     %d water tanks" % [
			plant.layout.count_kind("cargo"),plant.layout.count_kind("bunk")*2,plant.layout.count_kind("tank")],15,MUTED)
		button("fit","Fit  F",Rect2(1314,860,104,32),false,14)
		return
	label(20,882,text,15,GOLD if notice_time>0 else TEXT)
	button("view","Engine room   E" if overview else "Ship view   E",Rect2(700,860,159,32),false,14)
	button("helm","Desk  H",Rect2(866,860,95,32),room.selected=="desk",14)
	button("names","Names  Tab",Rect2(967,860,122,32),show_names,14)
	button("thermal","Heat  T",Rect2(1095,860,94,32),room.thermal,14)
	button("sound","Muted  M" if silent else "Audio  M",Rect2(1195,860,113,32),silent,14)
	button("fit","Fit  F",Rect2(1314,860,104,32),false,14)


func _markers() -> void:
	for id in SITES:
		if overview:
			break
		if not show_names and id != room.hover and id != room.target and not (id=="desk" and new_shift):
			continue
		if id == room.selected:
			continue
		var anchor := room.to_global(room.aim(id))
		if not VIEW.has_point(anchor):
			continue
		var title: String = SITES[id][3]
		var w := ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+22
		var dy := -78 if anchor.y>200 else 51
		if id in ["pump","valve","board"]:
			dy = 42
		if id == "pot":
			dy = -108
		var r := Rect2(clampf(anchor.x-w/2,7,1432-w),clampf(anchor.y+dy,85,809),w,30)
		if panel.intersects(r):
			continue
		draw_line(anchor,Vector2(anchor.x,r.get_center().y),Color(GOLD,0.7),1)
		box(r,INK,GOLD if id==room.hover else EDGE)
		label(r.position.x+11,r.position.y+21,title,15)
		buttons["nav_"+id] = r
	if plant.probe or room.thermal:
		var data := "THERMAL   /   cool → hot" if room.thermal else ""
		if plant.probe:
			data += "    ΔP    %s   %s" % [SITES[plant.probe][3],plant.gauge()]
		var width := ThemeDB.fallback_font.get_string_size(data,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+28
		var x: float = 27 if overview or panel.position.x>720 or not panel.size.x else 1320-width
		var y := 803 if overview else 91
		box(Rect2(x,y,width,37),INK,MINT)
		label(x+14,y+25,data,16,MINT)
		if plant.probe:
			button("sample","Log ΔP",Rect2(x+width+4,y,81,37),false,14)


func _refit_ui() -> void:
	var layout := plant.layout
	var item := section.carry
	box(Rect2(0,78,1440,68),INK)
	label(26,107,"REFIT    /    MORROW",19)
	label(26,130,"D02    •    D04    •    D05",14,MUTED)
	button("move","Move gear",Rect2(294,92,144,40),not section.cutting and item<0)
	button("generator","Move generator" if layout.installed() else "Build generator",Rect2(446,92,184,40),item==Refit.GEN)
	button("cut","Cut / patch",Rect2(638,92,151,40),section.cutting)
	button("bus","Disconnect main" if plant.main_bus else "Connect main",Rect2(821,92,184,40),not plant.main_bus)
	label(1021,107,"SUPPLY",12,MUTED)
	label(1021,128,plant.source(),16,MINT if plant.source()!="Offline" else RUST)
	button("refit","Done    R",Rect2(1277,92,141,40),true)
	for i in 5:
		button("level_%d" % i,"0%d" % (i+1),Rect2(20,Section.LEVEL[i]-17,45,34),section.level==i,15)
	box(Rect2(0,744,1440,108),INK)
	box(Rect2(0,744,1440,1),EDGE)
	var hint := "Move gear between outlined rooms. Right-click an item to offload it."
	var detail := "Drag the 48 V motor into a clear span to build a backup generator."
	if section.cutting:
		hint = "Click a gold plate to cut a passage. Click an opening to patch it."
		detail = "A heavy lead uses the nearest cut adjoining the generator bay."
	elif item==Refit.GEN:
		hint = "Fit the starter turbine and the spare 48 V motor in a clear span."
		detail = "The motor leaves the cradle. Allow about two crates of space."
	elif item>=0:
		hint = Refit.NAME[Refit.KIND[item]]+" selected. Choose a clear spot in any outlined room."
		detail = "Esc cancels the move. A red room has too little free space."
	elif layout.installed():
		hint = "Generator on standby. Disconnect the main bank to test the backup." if plant.main_bus else "Backup running. Reconnect the main bank to restore full power."
		detail = "Heavy lead fitted. Backup can drive ahead slow." if layout.feed_opening()!=Vector2.ZERO else "Light lead serves pump and fan. Cut a plate for a heavy lead."
	label(26,778,hint,17,TEXT)
	label(26,811,detail,16,MUTED)
	var quay := "UNDER WAY    /    QUAY STORES UNAVAILABLE" if plant.off_dock else "QUAY STORES    /    SELECT TO BRING ABOARD"
	label(735,773,quay,13,MUTED)
	for i in 3:
		var kind: String = ["cargo","bunk","tank"][i]
		var name: String = ["Crates","Pairs","Tanks"][i]
		button(kind,"%s   %d" % [name,layout.count_kind(kind,true)],Rect2(735+112*i,787,104,41),false,15)
	if item>=0 and layout.positions[item]!=Vector2.ZERO:
		button("unload","Dismantle" if item==Refit.GEN else "Offload",Rect2(1080,787,137,41),false,15)
	label(1250,774,"OPEN PLATES",13,MUTED)
	label(1250,810,str(layout.cuts.size()),22,GOLD if layout.cuts else MINT)


func _section_ui() -> void:
	var active := section.overlay
	box(Rect2(0,78,1440,68),Color(INK,0.91))
	label(26,106,"LONGITUDINAL SECTION" if section.level<0 else "DECK 0%d    /    %s" % [
		section.level+1,Section.TITLES[section.level].to_upper()],18)
	label(26,129,"MORROW     /     ORBITAL RECOVERY TUG",13,MUTED)
	for i in 3:
		var id: String = ["general","power","coolant"][i]
		button(id,["All systems","Power","Coolant"][i],Rect2(510+139*i,93,131,38),active==id,15)
	for i in 5:
		button("level_%d" % i,"0%d" % (i+1),Rect2(20,Section.LEVEL[i]-17,45,34),section.level==i,15)
		if section.magnification<1.05 and i!=2:
			label(78,Section.LEVEL[i]+5,Section.TITLES[i].to_upper(),13,MUTED)
	button("refit","Refit    R",Rect2(952,93,128,38),false,15)
	label(1167,116,"SELECT DECK    /    1 – 5" if section.level<0 else "F    /    SHOW ALL DECKS",14,MUTED)
	if section.magnification>1.04:
		box(Rect2(0,756,1440,96),Color(INK,0.96))
		box(Rect2(0,756,1440,1),EDGE)
	if section.magnification<1.05:
		label(109,204,"AFT",14,MUTED)
		label(1257,204,"FORWARD   →",14,MUTED)
	var id := section.hover if section.hover else current_site()
	var instruments := room.thermal or plant.probe != ""
	var left := 28 if instruments else 111
	if id:
		var vals := _readings(id)
		var nameplate := "D0%d   /   %s" % [Section.ZONES[id][1]+1,section.title(id).to_upper()]
		label(left,784,nameplate,15,GOLD)
		label(left+221,784,"%s   %s      •      %s   %s" % vals,15,MINT)
		if not instruments:
			var prompt := "Select for local inspection." if id in SITES else "Select to open the remote station."
			if id==current_site():
				prompt = "Engineer on site    /    E for close-up" if id in SITES else "Remote link open    /    Esc to close"
			label(left,812,prompt,16,MUTED)
	elif not instruments:
		var remote_deck := section.level>=0 and section.level!=2
		label(left,784,"REMOTE STATIONS" if remote_deck else "ENGINE ROOM   /   D03",14,GOLD)
		label(left,812,"Select a room to open its station." if remote_deck else "Select a fitting to send the engineer.",16,MUTED)
	box(Rect2(842,786,35,3),GOLD)
	label(888,792,"Power",15,TEXT)
	box(Rect2(980,786,35,3),MINT)
	label(1026,792,"Coolant",15,TEXT)
	draw_circle(Vector2(1164,788),6,GOLD)
	label(1181,792,"Engineer",15,TEXT)


func _observation(site: String) -> String:
	if site in Refit.BAYS:
		var layout := plant.layout
		if layout.room_for(Refit.GEN)==site:
			return "Starter turbine coupled to the spare motor. "+("The heavy lead reaches the drive. Backup supports ahead slow." if layout.feed_opening()!=Vector2.ZERO else "The light lead serves only the pump and fan. A deck opening will take a heavy cable.")
		if layout.title(site)!=Section.ZONES[site][2]:
			return "No fixed assignment. In Refit you can move crates, bunks and tanks between rooms, or put the space to another use."
	match site:
		"desk","bridge":
			if plant.trip:
				return "The thermal relay has opened. The reset is on the drive casing."
			if plant.off_dock:
				return "Moorings clear. The tug can drift here while you work. Kite traffic has the approach."
			if plant.arrived():
				return "Kite Yard has the lines. You can still run a dock trial."
			return "Run the drive against the dock lines. Cast off when you trust it. You can work while drifting."
		"drive":
			if plant.trip:
				return "Cutout latched. The brass plate reads “Reset below 60 °C”. Heat lingers after shutdown."
			if plant.load > 0.1:
				return "The collars hum in unison. " + ("The governor is pulling the thrust back." if plant.temp > 79 else "No arcing at the terminals.")
			return "38 years on the original mounts. A local glass thermometer sits against the jacket."
		"pump":
			if not plant.supplied(1):
				return "Feed isolated. "+("The shaft is still turning." if plant.rpm>0.01 else "Both motor mounts take a 48 V frame.")
			if plant.chatter() > 0.28:
				return "The motor turns evenly. There’s a knock at the relief port, like a loose bolt in a tin."
			return "An even whirr. The relief port is quiet."
		"valve":
			return "The brass index follows the spindle. Faint scratches mark the normal fully open position."
		"pot":
			if not plant.lid:
				return "A brass canister in the line. The lid is stamped “Isolate pump before opening”."
			if not plant.basket:
				return "Empty bore. The basket is out. Sealing it like this will pass coolant and debris alike."
			if plant.dirty:
				return "Black curls of rubber mat the wire mesh. Only a sliver of light gets through."
			return "Clear wire mesh in a brass sleeve. The screen sits flush in its seat."
		"board":
			return "The cabin lights have a separate feed. These breakers protect the drive, pump and exchanger fan."
		"bench":
			if not plant.basket:
				return "The loose basket fits the rinse gun. "+("The mesh smells of old hose." if plant.dirty else "The water runs clear.")
			if plant.kit:
				return "The differential gauge clips across pipe fittings. T toggles the thermal viewer."
			return "The canvas bag holds a differential gauge and a thermal viewer. There’s a rinse gun by the sink."
		"cooler":
			return "The fan draws air through the fins. The two pipe stubs have old test ports." if plant.supplied(2) else "The exchanger is quiet. Check the folding fins on deck 04 for extra cooling."
		"spare":
			if plant.layout.installed():
				return "Empty mounting rails. The spare motor is serving as an alternator. Dismantle the generator to recover it."
			return "A 48 V winch motor. The foot pattern matches the circulation pump. Its slow gearing is for hauling." if not plant.motor else "The original motor is strapped down here. There’s no play in the bearing."
		"radio": return "Kite traffic is holding a repair berth for Morrow. The transfer order is in the ship’s log."
		"chart","lock","winch": return "North Layup clamps released. Kite Yard has the approach." if plant.off_dock else ("Secured to Kite Yard." if plant.arrived() else "The mooring winch is taking the load. Use the bridge telegraph to put thrust on the lines.")
		"aux": return "This bank normally supplies all three engineering feeds. Disconnect it here to test the standby supply."
		"berth": return "The crew left twelve years ago. V. Imani’s handover is still filed in the ship’s log."
		"air": return "Cabin ventilation is on the independent hotel circuit. The drive breakers do not affect it."
		"radiator","return": return "The folding fins shed heat from the return tank, even with the exchanger fan stopped. They have no effect on circulation."
		"water": return "The freshwater tanks are separate from the sealed drive loop. The return header is just aft."
		"hold": return "The crates are on removable rails. Clear some deck for equipment, or keep the freight aboard for Kite Yard."
	return ""


func _readings(site: String) -> Array:
	if site in Refit.BAYS:
		if plant.layout.room_for(Refit.GEN)==site:
			return ["GENERATOR","Standby" if plant.main_bus else "Running","CABLE","Heavy" if plant.layout.feed_opening()!=Vector2.ZERO else "Light"]
		var items := plant.layout.contents(site)
		var used := 0.0
		for i in items:
			used += Refit.SIZE[Refit.KIND[i]].x
		return ["FITTINGS",str(items.size()),"DECK USED","%.0f%%" % (100*used/Refit.BAYS[site].size.x)]
	match site:
		"drive": return ["JACKET","%.1f °C" % plant.temp,"TREND","%+.2f °C/s" % plant.trend()]
		"desk","bridge": return ["THRUST","%.1f kN" % plant.thrust(),"RATING","18 kN"]
		"pot": return ["LID","Open" if plant.lid else "Sealed","TEST TAPS","In / out"]
		"pump": return ["SHAFT","%d rpm" % roundi(plant.rpm*2400),"DRAW","%.1f A" % plant.motor_amps()]
		"board","aux": return ["SUPPLY",plant.source(),"BREAKERS","%d closed" % plant.feeds.count(true)]
		"valve": return ["SPINDLE",Plant.VALVES[plant.valve],"SIGHT GLASS","%.1f L/s" % plant.flow()]
		"cooler": return ["RETURN","%.1f °C" % plant.return_temp,"FAN","%d rpm" % roundi(plant.fan*880)]
		"bench": return ["GAUGE KIT","Carried" if plant.kit else "On bench","BASKET","In line" if plant.basket else "Loose"]
		"spare": return ["CRADLE","Empty","MOTOR","Generator"] if plant.layout.installed() else ["FRAME","48 V DC","RATING","2400 rpm" if plant.motor else "1870 rpm"]
		"chart","lock","winch","radio": return ["POSITION",plant.location(),"TRANSFER","%.0f%%" % (plant.progress/Plant.ROUTE*100)]
		"air": return ["LIGHTS","On" if plant.cabin_lights else "Off","HOTEL BUS","On"]
		"return","radiator": return ["RETURN","%.1f °C" % plant.return_temp,"FINS","Deployed" if plant.radiator else "Stowed"]
	return []


func _local(site: String) -> void:
	var actions_here := actions(site)
	var rows := ceili(actions_here.size()/2.0)
	var center := section.to_global(section.anchor(site)) if overview else room.to_global(room.aim(site))
	var x := 956 if center.x < 720 else (79 if overview else 26)
	var y := 179 if overview else 144
	panel = Rect2(x,y,458,305+rows*51)
	box(Rect2(x+6,y+7,panel.size.x,panel.size.y),Color(INK,0.5))
	box(panel,BASE,EDGE)
	box(Rect2(x,y,5,60),GOLD)
	label(x+23,y+27,MODEL[site] if site in MODEL else "DECK 0%d    /    REMOTE" % (Section.ZONES[site][1]+1),14,GOLD)
	label(x+23,y+60,SITES[site][3] if site in SITES else section.title(site),25)
	button("dismiss","×",Rect2(x+401,y+15,39,38),false,22)
	var vals := _readings(site)
	box(Rect2(x+22,y+79,414,80),INK)
	for i in 2:
		label(x+39+202*i,y+105,vals[2*i],13,MUTED)
		label(x+39+202*i,y+140,vals[2*i+1],23,MINT)
	words(x+23,y+187,_observation(site),410,17)
	if site in PORTS and not plant.kit:
		label(x+23,y+263,"Gauge fittings   /   Instrument kit at workbench",15,MUTED)
	elif plant.probe == site:
		label(x+23,y+263,"Gauge attached    •    ΔP "+plant.gauge(),16,MINT)
	elif site in ["desk","bridge"]:
		label(x+23,y+263,"Orders   /   "+Plant.ORDER_NAMES[plant.order],16,MUTED)
	elif site=="board":
		var names := PackedStringArray()
		for i in 3:
			names.append(Plant.FEEDS[i]+(" ON" if plant.feeds[i] else " OFF"))
		label(x+23,y+263,"     •     ".join(names),16,MUTED)
	elif site=="pump":
		label(x+23,y+263,"Motor   /   "+("Salvaged winch" if plant.motor else "Original P-7"),16,MUTED)
	for i in actions_here.size():
		var action: String = actions_here[i][0]
		var title: String = actions_here[i][1]
		var w := 413 if i%2==0 and i==actions_here.size()-1 else 202
		var r := Rect2(x+22+211*(i%2),y+282+floori(i/2.0)*51,w,42)
		var active := (site in ["desk","bridge"] and i==plant.order) or (site=="valve" and i==plant.valve) or action==job
		button(action,title,r,active)
		if action == job:
			box(Rect2(r.position.x,r.end.y-3,r.size.x*room.person.work,3),MINT)

func _journal() -> void:
	box(Rect2(279,98,882,699),BASE,EDGE)
	label(319,147,"MORROW    /    ENGINEER’S LOG",24)
	label(923,146,"PAUSED",14,GOLD)
	button("dismiss","Close",Rect2(1016,117,108,42))
	button("papers","Ship’s papers",Rect2(319,175,204,42),not history)
	button("history","This shift",Rect2(532,175,168,42),history)
	if history:
		label(319,262,"ELAPSED    /    EVENT",15,GOLD)
		if plant.entries.is_empty():
			label(319,309,"No entries yet.",18,MUTED)
		for i in 8:
			var index := log_page*8+i
			if index >= plant.entries.size():
				break
			label(319,306+i*43,plant.entries[index],16)
		if plant.entries.size()>8:
			button("page","More entries",Rect2(319,642,164,38))
	else:
		label(319,257,"TRANSFER ORDER    /    NORTH LAYUP    →    KITE YARD",16,GOLD)
		words(319,294,"Twelve years cold. The owner wants her at Kite under her own power. You decide what can wait. The trial desk still works against the moorings.",795,18)
		label(319,374,"YARD RECORD    /    2210    •    V. IMANI",16,GOLD)
		words(319,409,"“Replaced a length of perished hose. Ran out of daylight before the long trial. If she starts knocking, compare the gauges before you blame the motor.”",790,18)
		label(319,490,"COOLING LOOP    /    SERVICE CARD",16,GOLD)
		label(319,529,"Pump   →   Brass pot   →   Jacket valve   →   Drive   →   Exchanger   →   Pump",18,MINT)
		words(319,569,"At idle, a free loop circulates about 6 L/s. Pressure rises across the pump. A large drop across a single fitting means resistance there. Clip the gauge on locally, then change the load at the desk.",790,17)
		label(319,668,"WASD or click to walk    •    Scroll to zoom    •    Middle-drag to pan    •    Esc to cancel",16,MUTED)
	box(Rect2(319,694,803,1),EDGE)
	label(319,740,"Replace this shift and discard all work?" if confirm else ("Save unavailable" if save_failed else "One local shift   /   Autosaves on this computer"),17,RUST if confirm or save_failed else MUTED)
	button("new","Confirm restart" if confirm else "Fresh start",Rect2(921,712,200,46))


func _made_fast() -> void:
	box(Rect2(333,250,774,396),BASE,MINT)
	label(380,307,"KITE YARD    /    TRANSFER LOG",17,MINT)
	label(380,365,"Morrow is alongside.",34)
	words(380,409,plant.passage,662,19)
	label(380,486,"Peak jacket   %.1f °C     •     Cutouts   %d     •     Unscreened   %.0f s" % [
		plant.highest,plant.trip_count,plant.unfiltered],17,MUTED)
	label(380,528,"Freight    %d / 6 crates     •     Open plates    %d     •     Backup    %s" % [
		plant.layout.count_kind("cargo"),plant.layout.cuts.size(),"Fitted" if plant.layout.installed() else "None"],17)
	button("dismiss","Back to the ship",Rect2(380,564,296,48))
