extends SceneTree

const Scene = preload("res://scenes/first_light.tscn")
const Core = preload("res://scripts/first_light/reactor.gd")
const Ship = preload("res://scripts/first_light/ship_art.gd")
const CRACK := Vector2i(3, 2)
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _run() -> void:
	var deck = Scene.instantiate()
	root.add_child(deck)
	deck.set_process(false)
	var core: Core = deck.core
	var ship: Ship = deck.ship
	var mute := InputEventKey.new()
	mute.keycode = KEY_M
	mute.pressed = true
	var footsteps := ship.engineer.footfall
	var initial_db := footsteps.volume_db
	deck._input(mute)
	_check(footsteps.volume_db <= -80, "M mutes footsteps.")
	deck._input(mute)
	_check(footsteps.volume_db == initial_db and initial_db == ship.engineer.FOOTSTEP_DB, "Unmuting restores the original footstep level.")
	_check(core.output == 12, "Broken coil contributes nothing.")
	var repair := ship.to_global(Ship.center(CRACK))
	deck._click(repair, MOUSE_BUTTON_LEFT)
	deck._process(0.2)
	_check(core.damage.has(CRACK), "Remote click requires travel.")
	deck._test()
	_check(not core.running, "Cannot start during local work.")
	deck._process(2.0)
	_check(ship.engineer.work > 0 and core.damage.has(CRACK), "Repair starts after the engineer arrives.")
	deck._process(0.8)
	_check(core.damage.is_empty() and core.output == 20, "One repaired coil collects from two cells.")
	_check(Ship.socket(ship.to_local(ship.to_global(Ship.center(CRACK)))) == CRACK, "Zoom preserves hit testing.")
	deck._test()
	deck._process(9.0)
	_check(not core.passed and core.result.contains("Thermal trip"), "An overloaded branch trips even below target.")
	deck._select(Core.COIL)
	var extra := Vector2i(4, 3)
	deck._click(ship.to_global(Ship.center(extra)), MOUSE_BUTTON_LEFT)
	deck._process(2.0)
	_check(core.output == 24 and core.stock[Core.COIL] == 4, "Walk and install from stock.")
	deck._click(deck.TEST.get_center(), MOUSE_BUTTON_LEFT)
	_check(core.edit(extra,-1) != "" and core.output == 24, "Load test locks the layout.")
	deck._process(8.0)
	_check(core.elapsed == 20 and not core.passed, "Even at target power, both groups overheat.")
	_check(core.edit(Vector2i(3,1),Core.VENT) != "", "Radiators need a hull edge.")
	core.edit(Vector2i(3,1),Core.PIPE)
	core.edit(Vector2i(3,0),Core.VENT)
	_check(core.groups[Vector2i(2,2)].cooling == 24, "Pipes share radiator capacity across branches.")
	deck._test()
	for i in 241:
		deck._process(1.0 / 30.0)
	_check(core.passed and core.hottest() == 20, "Balanced reactor completes test under its own power.")
	_check(deck.zoom == deck.OVERVIEW and deck.focus == Vector2.ZERO, "Departure reveals the ship.")
	deck._click(ship.to_global(Ship.center(extra)), MOUSE_BUTTON_RIGHT)
	deck._process(2.0)
	_check(not core.passed and core.output == 20 and core.stock[Core.COIL] == 5, "Recovering a coil invalidates the test.")
	deck._click(deck.RESET.get_center(), MOUSE_BUTTON_LEFT)
	_check(core.output == 20, "Reset needs confirmation.")
	deck._click(deck.RESET.get_center(), MOUSE_BUTTON_LEFT)
	_check(core.output == 12 and core.damage.has(CRACK), "Reset restores the damage.")
	# A different design uses a third cell and no new coils.
	core.edit(CRACK, Core.HAND)
	core.edit(Vector2i(1,3), Core.CELL)
	core.edit(Vector2i(1,4), Core.VENT)
	core.edit(Vector2i(1,1), Core.PIPE)
	core.edit(Vector2i(1,0), Core.VENT)
	core.start()
	core.advance(30.0)
	_check(core.passed and core.output == 28, "Another valid solution uses existing coil edges.")
	_experiments(deck)
	deck.free()
	print("%d First Light checks (%d failures)." % [checks,failures])
	quit(1 if failures else 0)


func _experiments(deck) -> void:
	var core: Core = deck.core
	var ship: Ship = deck.ship
	var person := ship.engineer
	var source := Vector2i(2,3)
	var target := Vector2i(6,3)
	var stock := core.stock.duplicate()
	var original := core.parts.duplicate()
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = ship.to_global(Ship.center(source))
	button.pressed = true
	deck._input(button)
	var motion := InputEventMouseMotion.new()
	motion.position = ship.to_global(Ship.center(target))
	deck._input(motion)
	deck._preview(target)
	_check(ship.preview != null and ship.preview.output == 20, "Dragging away a shared coil previews both lost edges.")
	_check(core.output == 28 and core.passed and core.parts == original, "Preview preserves the last certified layout.")
	button.pressed = false
	button.position = motion.position
	deck._input(button)
	deck._process(4)
	_check(ship.carried == Core.COIL and core.parts == original, "Engineer picks up before delivery.")
	deck._cancel()
	_check(ship.carried == Core.HAND and core.parts == original and core.passed, "Cancel rolls back the move.")
	deck._order(target,Core.COIL,source)
	deck._process(4)
	deck._process(4)
	_check(core.at(source) == Core.HAND and core.at(target) == Core.COIL, "Move commits on delivery.")
	_check(core.output == 20 and core.stock == stock and not core.passed, "Move matches preview and conserves stock.")
	deck._order(Vector2i(3,3),Core.VENT,Vector2i(2,0))
	_check(deck.pending.is_empty() and core.at(Vector2i(2,0)) == Core.VENT, "Bad radiator placement leaves the original intact.")
	deck._select(Core.PIPE)
	deck._preview(Vector2i(3,1))
	_check(ship.preview != null and ship.preview.groups[Vector2i(4,2)].cooling == 24, "New pipe previews shared cooling.")
	_check(core.groups[Vector2i(4,2)].cooling == 8, "Preview never joins the real networks.")
	person.position = Vector2(-360,0)
	person.walk_to(Vector2(130,-80))
	var clear := true
	for step in 300:
		person.advance(1.0/60)
		clear = clear and person.reachable(person.position).is_equal_approx(person.position)
	_check(clear and person.position.is_equal_approx(Vector2(130,-80)), "Engineer turns around the console bank.")
	person.advance(1,Vector2.UP)
	_check(person.position.y == -89 and person.speed == 0, "Direct movement stops at the deck edge.")
