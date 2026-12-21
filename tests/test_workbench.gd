extends SceneTree
## Rendered interaction regression. Run with Godot --windowed --script
## res://tests/test_workbench.gd. Uses a private, unsaved Open Yard scene.
const Yard = preload("res://scenes/derelict.tscn")
var game
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool,what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func paint() -> void:
	game.queue_redraw()
	game.diagram.queue_redraw()
	game.plan.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw


func key(code: Key,ctrl:=false,shift:=false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	game._input(event)
	await paint()


func click(pos: Vector2) -> void:
	game.pointer_down(pos)
	game.pointer_up(pos)
	await paint()


func press(code: String) -> void:
	check(game.buttons.has(code),"Missing button "+code)
	if game.buttons.has(code):
		var pos: Vector2 = game.buttons[code].get_center()
		check(game.button_at(pos)==code,"Obscured "+code)
		await click(pos)


func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Use a graphical display for the rendered input test.")
		quit(1)
		return
	game = Yard.instantiate()
	game.save_path = ""
	root.add_child(game)
	game.set_process(false)
	await paint()
	await paint()
	await press("take_job")
	check(game.mission=="ferry" and game.paused,"Shift change starts paused")
	await key(KEY_R)
	await press("fit_bunk")
	await click(Vector2(847,638))
	var source: int = game.selected
	var original: Dictionary = game.ship.snapshot()
	check(game.ship.crew==8 and source!=0,"First occupied quarters")
	await key(KEY_E)
	game.point(Vector2(909,684))
	await paint()
	check(game.preview and game.preview.crew==10 and game.ship.snapshot()==original,"Preview stays provisional")
	await key(KEY_ESCAPE)
	check(game.selected==source and not game.preview and game.ship.snapshot()==original,"Cancel restores source")
	await key(KEY_R)
	await press("fit_bunk")
	await click(Vector2(909,684))
	var fit: Dictionary = game.ship.snapshot()
	check(game.ship.crew==10 and is_equal_approx(game.ship.breathing,9),"Air shortfall")
	await key(KEY_T)
	check(game.modal=="trial" and game.qualification.failed==2 and game.last_trial.air<90,"Failed copy")
	check(game.ship.air==100 and game.ship.snapshot()==fit and not game.buttons.has("remove"),"No click through or live changes")
	await press("watch_air")
	await press("follow_7")
	check(game.selected==7 and game.deck==1 and game.layer=="feed","Follow to scrubber")
	await key(KEY_F)
	var origin: Vector2 = game.plan_origin
	await press("path_3")
	check(game.selected==3,"Direct jump to supply")
	await key(KEY_BACKSPACE)
	check(game.selected==7 and game.plan_origin.is_equal_approx(origin),"Restore zoom and selection")
	await press("follow_22")
	check(game.selected==22 and game.buttons.has("jack_d"),"Controller retains four ports")
	await press("station_back")
	await press("view_split")
	for code in ["watch_capacity","watch_reserve"]:
		await press(code)
		check(game.buttons.has("follow_7"),"Both air checks open the supply list")
		await key(KEY_BACKSPACE)
	await press("toggle")
	check(not game.ship.parts[7].on and game.ship.parts[7].kw==0,"Isolate removes load")
	await press("toggle")
	check(game.ship.snapshot()==fit,"Enable restores duty")
	await press("up")
	check(is_equal_approx(game.ship.breathing,9.6) and not game.qualification,"Partial improvement invalidates trial")
	for shortcut in [KEY_J,KEY_M]:
		await key(shortcut)
		check(not game.modal.is_empty(),"Reference interruption")
		await key(KEY_ESCAPE)
		check(game.selected==7 and game.buttons.has("up"),"Resume at dial")
	await press("up")
	check(is_equal_approx(game.ship.breathing,10.2),"Measured output after adjustment")
	await press("trial")
	check(game.qualification.passed,"Fresh trial passes")
	await press("trial_data")
	check(game.trial_data,"Engineering results retained")
	await key(KEY_ESCAPE)
	await key(KEY_Z,true)
	check(not game.qualification and is_equal_approx(game.ship.breathing,9.6),"Undo without stale certification")
	await key(KEY_Z,true,true)
	await key(KEY_T)
	check(game.qualification.passed,"Redo and retest")
	await key(KEY_ESCAPE)
	await key(KEY_SPACE)
	check(not game.paused,"Resume")
	game._process(0.1)
	check(not game.qualification,"Running invalidates trial")
	await key(KEY_SPACE)
	for id in game.ship.parts:
		game.selected = id
		await paint()
		for code in game.buttons:
			var rect: Rect2 = game.buttons[code]
			check(Rect2(0,0,1440,900).encloses(rect) and game.button_at(rect.get_center())==code,"Part %d, unreachable %s" % [id,code])
	game.selected = 7
	await paint()
	await press("station_details")
	check(game.details,"Layer instruments accessible")
	await press("station_details")
	await press("route_7_feed")
	check(game.draft!=null,"Original routing editor")
	await key(KEY_G)
	check(game.route_step>0,"Routing grid shortcut")
	await press("route_cancel")
	await key(KEY_M)
	await press("free_refit")
	check(game.mission.is_empty() and not game.buttons.has("watch_capacity"),"Free refit uses existing HUD")
	print("%d workbench checks (%d failures)." % [checks,failures])
	quit(1 if failures else 0)
