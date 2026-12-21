extends Node2D
## Position is the point between the boots. The service grating is level
## with the central aisle, with banks of consoles flanking both ends.
const AISLE := 48.0
var bay_side := 201.0
const SPEED := 128.0
const STEP := 24.0
const FOOTSTEP_DB := -33.0
const INK := Color("08131f")
const SUIT := Color("ff982d")
const LIGHT := Color("ffdb86")
const CERAMIC := Color("fff3da")
const VISOR := Color("67ecff")
var destination := Vector2.ZERO
var facing := Vector2.RIGHT
var speed := 0.0
var distance := 0.0
var time := 0.0
var work := 0.0
var contact := Vector2.ZERO
var footfall := AudioStreamPlayer.new()


func _ready() -> void:
	position = Vector2(-310,12)
	destination = position
	add_child(footfall)
	footfall.stream = _boot_sound()
	footfall.volume_db = FOOTSTEP_DB


func _boot_sound() -> AudioStreamWAV:
	# Short, damped metallic knock, synthesized once.
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(5200)
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	for i in 2600:
		var t := float(i) / sound.mix_rate
		var thud := sin(TAU * (150 - 480*t) * t) * exp(-41*t)
		var click := rng.randf_range(-1,1) * exp(-160*t) + 0.24 * sin(TAU*810*t) * exp(-36*t)
		data.encode_s16(i*2, int(14000 * (thud + click)))
	sound.data = data
	return sound


func reachable(point: Vector2) -> Vector2:
	var p := point.clamp(Vector2(-380,-89),Vector2(380,104))
	if absf(p.x) > bay_side:
		p.y = clampf(p.y,-AISLE,AISLE)
	return p


func stop() -> void:
	destination = position
	speed = 0
	work = 0


func walk_to(point: Vector2) -> void:
	destination = reachable(point)
	work = 0


func approach(target: Vector2) -> void:
	# Work at arm's length, with the engineer's boots below her hands.
	var offset := Vector2(-33 if position.x < target.x else 33, 15)
	walk_to(target + offset)
	contact = target


func _waypoint() -> Vector2:
	# Turn the inside corner of a console instead of cutting through it.
	if absf(position.x) > bay_side and absf(destination.y) > AISLE:
		return Vector2(signf(position.x)*bay_side,signf(destination.y)*AISLE)
	if absf(position.y) > AISLE and absf(destination.x) > bay_side:
		return Vector2(signf(destination.x)*bay_side,signf(position.y)*AISLE)
	return destination


func advance(delta: float, steer := Vector2.ZERO) -> float:
	time += delta
	queue_redraw()
	var remaining := delta
	# Short steps keep braking and foot contacts consistent at low frame rates.
	while remaining > 0.000001:
		var dt := minf(remaining, 1.0/90)
		var point := _waypoint()
		if steer != Vector2.ZERO:
			point = reachable(position + steer * SPEED * dt)
			if absf(position.y) > AISLE and absf(point.x) > bay_side:
				point = reachable(Vector2(signf(point.x)*bay_side,position.y + steer.y*SPEED*dt))
		if point.is_equal_approx(position):
			speed = 0
			return remaining
		var gap := position.distance_to(point)
		var limit := SPEED if steer != Vector2.ZERO else minf(SPEED,sqrt(2*820*gap))
		speed = move_toward(speed,limit,820*dt)
		facing = position.direction_to(point)
		var travel := minf(speed * dt,gap)
		var previously := floori(distance/STEP)
		distance += travel
		if floori(distance/STEP) != previously and AudioServer.get_driver_name() != "Dummy" and footfall.volume_db > -80:
			footfall.pitch_scale = 0.94 if previously % 2 else 1.06
			footfall.play()
		position = position.move_toward(point,travel)
		if steer != Vector2.ZERO:
			destination = position
		remaining -= dt
	return 0.0


func _limb(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	draw_line(a,b,INK,width+2,true)
	draw_line(a,b,color,width,true)
	draw_circle(b,width/2.0,color,true,-1,true)


func _draw() -> void:
	var moving := speed > 0
	var phase := PI * distance/STEP
	var stride := minf(speed/SPEED,1.0)
	var step := cos(phase)*stride
	var crouch := sin(PI*work)
	var lift := absf(sin(phase))*stride
	var facing_left := facing.x < -0.05
	var flip := -1 if facing_left else 1
	var profile := absf(facing.x)
	var back := facing.y < -0.65
	var body := Vector2(2*stride+4*crouch,-15-2*lift+5*crouch+0.55*sin(time*3))
	draw_set_transform(Vector2(0,1),0,Vector2(1,0.34))
	draw_circle(Vector2.ZERO,16,Color(INK,0.6))
	draw_set_transform(Vector2.ZERO,0,Vector2(flip,1))
	if moving:
		var goal := (destination-position)*Vector2(flip,1)
		if goal.length() > 38:
			draw_arc(goal,7,0,TAU,18,Color(LIGHT,0.7),1,true)
	for side in [-1,1]:
		var swing: float = side*step
		var boot := Vector2(side*(5-3*profile)+swing*11*profile,
			swing*facing.y*7 - maxf(0,-sin(phase)*side)*stride*6)
		var hip := body + Vector2(side*3,4)
		var knee := hip.lerp(boot,0.5)+Vector2(2*profile,0)
		_limb(hip,knee,6,Color("a7552a"))
		_limb(knee,boot,5,CERAMIC)
		_limb(boot-Vector2(2,0),boot+Vector2(4,0),4,Color("40596c"))
	# Pack, pressure suit, harness and utility belt.
	_limb(body+Vector2(-8,-5),body+Vector2(-8,4),8,Color("648292"))
	_limb(body+Vector2(0,5),body+Vector2(0,-6),15,SUIT)
	draw_line(body+Vector2(-8,3),body+Vector2(8,3),INK,3)
	draw_rect(Rect2(body+Vector2(-1,1),Vector2(5,4)),LIGHT)
	if back:
		draw_rect(Rect2(body+Vector2(-6,-7),Vector2(12,12)),Color("415567"))
		draw_line(body+Vector2(-4,-1),body+Vector2(4,-1),VISOR,2)
	for side in [-1,1]:
		var shoulder := body+Vector2(side*(8-5*profile),-4)
		var glove := body+Vector2(side*(10-6*profile)-step*side*9*profile,4-step*facing.y*side*4)
		if work > 0 and side == 1:
			var tip := (contact-position)*Vector2(flip,1)
			glove = shoulder.move_toward(tip,15+2*sin(work*TAU*3))
			_limb(glove,tip,3,Color("a4c0cf"))
			for i in 6:
				var ray := Vector2.from_angle(2+i*0.76)
				var spark := fmod(work*4+i*0.37,1)
				draw_line(tip+ray*14*spark,tip+ray*(14*spark+4),LIGHT,1.4,true)
			draw_circle(tip,3+sin(work*TAU*4),VISOR)
		_limb(shoulder,glove,5,SUIT)
		draw_circle(glove,3.6,INK)
		draw_circle(glove,2.6,CERAMIC)
	var head := body + Vector2(2*profile,-11)
	draw_circle(head,11,INK,true,-1,true)
	draw_circle(head,9.6,CERAMIC,true,-1,true)
	if not back:
		var eye := head+Vector2(4*profile,1+2*crouch)
		_limb(eye-Vector2(5,0),eye+Vector2(4,0),8,Color("12334a"))
		draw_line(eye-Vector2(4,2),eye+Vector2(3,2),VISOR,2,true)
	draw_circle(head+Vector2(-7,1),3.2,INK)
	draw_circle(head+Vector2(-7,1),2,SUIT)
	draw_line(head+Vector2(-4,-7),head+Vector2(3,-7),LIGHT,2)
