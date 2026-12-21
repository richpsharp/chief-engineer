extends SceneTree

const Scene = preload("res://scenes/first_thrust.tscn")
const Drive = preload("res://scripts/first_thrust/drive.gd")
const Ship = preload("res://scripts/first_thrust/ship.gd")
const PICKUP := Vector2i(5,2)
const SOCKET := Vector2i(0,2)
const FIRST := Vector2i(1,2)
var deck
var drive: Drive
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)


func pointer(p: Vector2i, pressed: bool, key := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = key
	event.position = deck.ship.to_global(Ship.center(p))
	event.pressed = pressed
	deck._input(event)


func settle() -> void:
	for i in 600:
		deck._process(1.0/60)
		if deck.pending.is_empty():
			return
	check(false,"Engineer could not reach the job.")


func fit(tool: int, p: Vector2i) -> void:
	deck._click(deck.tool_rect(tool).get_center(),MOUSE_BUTTON_LEFT)
	deck._process(1)
	pointer(p,true)
	pointer(p,false)
	settle()
	check(drive.at(p) == tool,"Tool fits requested part at %s." % p)


func _run() -> void:
	deck = Scene.instantiate()
	root.add_child(deck)
	deck.set_process(false)
	drive = deck.drive
	check(drive.output == 24 and drive.thrust == 0 and drive.fastest_rise() == 0,"Stable initial reactor, isolated drive.")
	deck._test()
	check(not drive.running and not drive.passed and drive.result != "","No false start on disconnected engine.")
	check(drive.edit(Vector2i(4,4),Drive.RING) != "" and drive.edit(Vector2i(-2,4),Drive.BELL) != "","Incorrect mounts rejected.")
	for x in [-3,-2,-1]:
		fit(Drive.RING,Vector2i(x,2))
	pointer(Vector2i(0,1),true)
	pointer(SOCKET,false)
	settle()
	check(drive.at(SOCKET) == Drive.INVERTER and not drive.demand,"Installed rows need power.")
	deck._select(Drive.CABLE)
	pointer(PICKUP,true)
	deck._extend(SOCKET)
	deck._preview(SOCKET)
	check(deck.ship.preview != null and deck.plan.thrust == 12 and drive.thrust == 0,"Preview from a productive pickup does not change live output.")
	pointer(SOCKET,false)
	deck._process(0.2)
	deck._cancel()
	check(not drive.at(FIRST) and drive.stock[Drive.CABLE] == 12 and deck.hull.route.is_empty(),"Cancellation restores the whole route.")
	pointer(SOCKET,true)
	pointer(PICKUP,false)
	settle()
	check(drive.thrust == 12 and drive.demand == 24 and drive.stock[Drive.CABLE] == 8,"Fast drag lays every intermediate tile in reverse direction.")
	deck._test()
	check(drive.running and drive.edit(FIRST,-1) != "","Live burn locks electrical work.")
	deck._process(8)
	check(not drive.passed and drive.elapsed == 20 and drive.temperature(Vector2i(-1,2)) == 100 and drive.temperature(Vector2i(6,2)) == 20,"Drive trips separately from cold reactor.")
	fit(Drive.PIPE,Vector2i(-1,1))
	fit(Drive.VENT,Vector2i(-1,0))
	deck._test()
	deck._process(8)
	check(drive.passed and drive.hottest() == 52 and deck.zoom == deck.OVERVIEW,"Full UI build passes and zooms out.")
	pointer(FIRST,true,MOUSE_BUTTON_RIGHT)
	settle()
	check(not drive.passed and not drive.powered.has(SOCKET) and drive.thrust == 0,"Cutting the feeder stops thrust.")
	drive.edit(FIRST,Drive.CABLE)
	drive.edit(Vector2i(9,2),-1)
	check(drive.output == 20 and drive.thrust == 10,"Lost generation proportionally limits thrust.")
	drive.start()
	drive.advance(25)
	check(not drive.passed and drive.result.contains("Power limited"),"Insufficient thrust fails the test.")
	drive.edit(Vector2i(9,2),Drive.COIL)
	drive.edit(Vector2i(-2,2),-1)
	check(drive.thrust == 0,"Gap between bell and powered stage breaks the row.")
	drive.edit(Vector2i(-2,2),Drive.RING)
	drive.edit(Vector2i(-4,3),Drive.BELL)
	drive.edit(Vector2i(-3,3),Drive.RING)
	drive.edit(Vector2i(-2,3),Drive.RING)
	drive.edit(Vector2i(-1,3),Drive.RING)
	drive.edit(Vector2i(0,3),Drive.INVERTER)
	drive.edit(Vector2i(1,3),Drive.CABLE)
	check(drive.demand == 48 and drive.thrust == 12 and drive.throttle == 0.5,"Branched power cannot duplicate the supply.")
	drive.start()
	drive.advance(24)
	check(drive.passed and drive.bells.size() == 2,"A second, twin-row design passes.")
	deck._click(deck.RESET.get_center(),MOUSE_BUTTON_LEFT)
	deck._click(deck.RESET.get_center(),MOUSE_BUTTON_LEFT)
	check(drive.thrust == 0 and drive.output == 24 and drive.stock[Drive.CABLE] == 12,"Reset clears the construction.")
	deck._select(Drive.CABLE)
	deck._process(1)
	pointer(Vector2i(4,1),true)
	pointer(Vector2i(7,1),false)
	check(deck.pending.is_empty() and drive.stock[Drive.CABLE] == 12,"Blocked drag does not install a partial cable.")
	var too_long := []
	for x in range(-4,9):
		too_long.append(Vector2i(x,4))
	check(drive.lay(too_long) != "" and not drive.at(too_long[0]),"Stock limit is atomic.")
	deck.free()
	print("%d First Thrust checks (%d failures)." % [checks,failures])
	quit(1 if failures else 0)
