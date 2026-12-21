extends RefCounted
## A continuous, fictional dock trial. The loop runs
## pump -> pot -> handwheel -> drive jacket -> cooler -> pump.
## Only the instruments expose measurements to the engineer.
const AMBIENT := 21.0
const Refit = preload("res://scripts/derelict/refit.gd")
const TRIP := 98.0
const RESET := 60.0
const ROUTE := 650.0 # impulse needed for the short tow-lane transit
const ORDERS := [0.0, 0.23, 0.66, 1.0]
const ORDER_NAMES := ["Stop", "Ahead slow", "Cruise", "Full"]
const VALVES := ["Closed", "Half turn", "Open"]
const FEEDS := ["Drive", "Pump", "Fan"]
const VERSION := 1
const SAVE_KEYS := ["order","valve","feeds","trip","lid","basket","dirty","kit","motor",
	"temp","return_temp","rpm","fan","load","off_dock","progress","runtime","unfiltered",
	"hours","trip_count","highest","passage","entries","probe","main_bus","radiator","cabin_lights"]
var main_bus := true
var layout := Refit.new()
var radiator := false
var cabin_lights := true
var order := 0
var valve := 2
var feeds := [true,true,true]
var trip := false
var lid := false
var basket := true
var dirty := true
var kit := false
var probe := ""
var motor := false # alternate motor in use
var temp := AMBIENT
var return_temp := AMBIENT
var rpm := 0.0
var fan := 0.0
var load := 0.0
var off_dock := false
var progress := 0.0
var runtime := 0.0
var unfiltered := 0.0
var hours := 0.0
var trip_count := 0
var highest := AMBIENT
var passage := ""
var entries: Array = []
var event := ""


func arrived() -> bool:
	return progress >= ROUTE


func thrust() -> float:
	return 18.0*load


func supplied(feed: int) -> bool:
	if not feeds[feed]:
		return false
	return main_bus or (layout.installed() and (feed!=0 or layout.feed_opening()!=Vector2.ZERO))


func source() -> String:
	if main_bus:
		return "Main bank"
	if not layout.installed():
		return "Offline"
	return "Emergency" if layout.feed_opening()!=Vector2.ZERO else "Services only"


func refitted(note: String) -> void:
	if not supplied(0):
		order = 0
	record(note)


func resistance() -> float:
	if not basket:
		return 0.0
	return 26.0 if dirty else 0.11


func valve_drag() -> float:
	return [10000.0, 2.8, 0.07][valve]


func flow() -> float:
	if not valve or lid:
		return 0
	return 12.0*rpm/sqrt(1.0 + resistance() + valve_drag())


func head() -> float:
	return 2.8*rpm*rpm


func drop(fitting: String) -> float:
	var total := 1.0 + resistance() + valve_drag()
	match fitting:
		"pump":
			return head()
		"pot":
			return head()*resistance()/total
		"valve":
			return head()*valve_drag()/total
		"drive":
			return head()*0.64/total
		"cooler":
			return head()*0.36/total
	return 0


func chatter() -> float:
	# The relief chatters when the pump turns against a restriction.
	var blocked := 1.0 - flow()/maxf(0.001,12*rpm)
	return clampf((blocked-0.4)*2.5,0,1)*rpm


func motor_amps() -> float:
	return rpm*(3.0+flow()*0.42+chatter()*1.2)


func exchange() -> float:
	return (temp-return_temp)*(0.002 + 0.031*flow())


func trend() -> float:
	return 11.0*pow(load,1.28)-exchange()-0.006*(temp-AMBIENT)


func governor() -> float:
	return clampf(1.0 - (temp-79)*0.009,0.82,1.0)


func step(delta: float) -> void:
	# Substeps also cover fast forward without skipping a thermal cutout.
	while delta > 0.000001:
		var dt := minf(delta,1.0/30.0)
		delta -= dt
		hours += dt
		var target: float = ORDERS[order]*governor() if supplied(0) and not trip else 0.0
		if not main_bus:
			target = minf(target,ORDERS[1])
		load = move_toward(load,target,dt*0.45)
		var speed := (0.56 + 0.44*load)*(0.78 if motor else 1.0)
		rpm = move_toward(rpm,speed if supplied(1) and not lid else 0.0,dt*0.54)
		fan = move_toward(fan,1.0 if supplied(2) else 0.0,dt*0.4)
		var cooled := (0.022 + 0.45*fan + (0.29 if radiator else 0.0))*(return_temp-AMBIENT)
		var coolant_rate := (exchange()-cooled)/1.65
		temp += trend()*dt
		return_temp += coolant_rate*dt
		if load > 0:
			runtime += dt
		if flow() > 0.1 and not basket:
			unfiltered += dt
		highest = maxf(highest,temp)
		if temp >= TRIP and not trip:
			trip = true
			trip_count += 1
			order = 0
			load = 0
			event = "Drive cut out on heat. Local reset at the drive after cooldown."
			record("Thermal cutout at %.0f °C. Throttle returned to stop." % temp)
		if off_dock:
			progress = minf(ROUTE,progress+thrust()*dt)
			if arrived():
				off_dock = false
				order = 0
				load = 0
				passage = "Made fast at Kite Yard. " + condition()
				event = passage
				record(passage)


func condition() -> String:
	if not basket:
		return "Cooling loop left unscreened."
	if dirty:
		return "Original basket still in service."
	return "Reconditioned basket in service."


func record(note: String) -> void:
	entries.push_front("%02d:%02d   %s" % [int(hours/60),int(hours)%60,note])
	if entries.size() > 24:
		entries.pop_back()


func location() -> String:
	if arrived():
		return "Kite Yard"
	if off_dock:
		return "Coasting" if load < 0.01 else "In transit"
	return "North Layup"


func gauge() -> String:
	return "%s%.2f bar" % ["+" if probe=="pump" else "−",drop(probe)]


func isolation() -> String:
	if feeds[1]:
		return "Open the pump breaker at the cabinet before working on the line."
	if rpm > 0.005:
		return "Wait for the pump shaft to stop."
	return ""


func problem(action: String) -> String:
	match action:
		"slow","cruise","full":
			if not main_bus and not layout.installed():
				return "The auxiliary bank on deck 02 is disconnected."
			if not main_bus and layout.feed_opening()==Vector2.ZERO:
				return "Service cable only. The drive needs a heavy lead through a deck plate."
			if not main_bus and action!="slow":
				return "The emergency generator can carry ahead slow at most."
			if trip:
				return "The drive cutout is latched. Reset it at the drive."
			if not feeds[0]:
				return "Drive feed is isolated at the breaker cabinet."
		"leave":
			if arrived() or off_dock:
				return "The tug has already cast off."
			if not order or load < 0.1:
				return "Get some thrust on the dock lines before casting off."
		"reset":
			if not trip:
				return "Cutout is clear."
			if temp > RESET:
				return "Cutout is still hot. Wait for the jacket to cool below 60 °C."
		"feed1":
			if not feeds[1] and lid:
				return "Open housing. The pump interlock is holding the breaker out."
		"lid","basket","swap":
			if action=="swap" and layout.installed():
				return "The spare motor is powering the generator. Dismantle it in Refit first."
			var reason := isolation()
			if reason:
				return reason
			if action == "basket" and not lid:
				return "Undo the lid first."
		"wash":
			if basket:
				return "No loose basket to work on."
			if not dirty:
				return "The screen is already clean."
		"probe":
			if not kit:
				return "The gauge kit is on the workbench."
	return ""


func operate(action: String, site := "") -> String:
	var reason := problem(action)
	if reason:
		return reason
	var message := ""
	match action:
		"bus":
			main_bus = not main_bus
			if not supplied(0):
				order = 0
			elif not main_bus:
				order = mini(order,1)
			message = "Main bank connected." if main_bus else "Main disconnected. Supply  /  "+source()
		"fins":
			radiator = not radiator
			message = "Radiator fins deployed." if radiator else "Radiator fins stowed."
		"lights":
			cabin_lights = not cabin_lights
			message = "Berth lights on." if cabin_lights else "Berth lights off."
		"stop","slow","cruise","full":
			order = ["stop","slow","cruise","full"].find(action)
			message = "Telegraph set to %s." % ORDER_NAMES[order].to_lower()
			if not off_dock and order:
				message += " Dock lines holding."
		"leave":
			layout.depart()
			off_dock = true
			message = "Moorings released. Bound for Kite Yard."
		"feed0","feed1","feed2":
			var index := action.right(1).to_int()
			feeds[index] = not feeds[index]
			if index == 0:
				order = 0
			message = FEEDS[index] + (" feed energized." if feeds[index] else " feed isolated.")
		"close","half","open":
			valve = ["close","half","open"].find(action)
			message = "Jacket handwheel set to %s." % VALVES[valve].to_lower()
		"reset":
			trip = false
			message = "Cutout reset. Drive ready for orders."
		"lid":
			lid = not lid
			message = "Brass lid lifted." if lid else "Lid seated and sealed."
			if not lid and not basket:
				message += " No screen fitted."
		"basket":
			basket = not basket
			message = "Basket refitted." if basket else "Basket in hand. The pot is empty."
		"wash":
			dirty = false
			message = "Flushed out a handful of black flakes. Light passes through the mesh."
		"swap":
			motor = not motor
			message = "Spare motor mounted. Shorter gearing." if motor else "Original pump motor refitted."
		"kit":
			kit = true
			message = "Gauge kit packed. Sample a fitting locally or switch on thermal vision."
		"probe":
			probe = "" if site == probe else site
			return "Gauge disconnected." if not probe else "Differential gauge clipped on. Readings follow you."
		_:
			return "No such operation."
	record(message)
	return message


func snapshot() -> Dictionary:
	var data := {"version":VERSION,"layout":layout.snapshot()}
	for key in SAVE_KEYS:
		data[key] = get(key)
	return data.duplicate(true)


func restore(data: Dictionary) -> bool:
	if data.get("version") != VERSION:
		return false
	# Earlier room-only shifts predate the remote controls.
	data = data.duplicate()
	data.merge({"main_bus":true,"cabin_lights":true,"radiator":false})
	for key in SAVE_KEYS:
		if not data.has(key):
			return false
		var kind := typeof(get(key))
		if kind in [TYPE_FLOAT,TYPE_INT]:
			if typeof(data[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(data[key]):
				return false
		elif typeof(data[key]) != kind:
			return false
	if data.order not in [0,1,2,3] or data.valve not in [0,1,2] or data.feeds.size() != 3:
		return false
	for b in data.feeds:
		if typeof(b) != TYPE_BOOL:
			return false
	if data.lid and data.feeds[1] or data.probe not in ["","drive","pot","pump","valve","cooler"]:
		return false
	var saved_layout := Refit.new()
	if data.has("layout") and (not data.layout is Dictionary or not saved_layout.restore(data.layout)):
		return false
	layout = saved_layout
	for key in SAVE_KEYS:
		set(key,data[key])
	return true
