extends "res://scripts/first_light/engineer.gd"
## Reuse the boot contacts and acceleration, with a sprite in the room viewport.
var busy := false


func _ready() -> void:
	super._ready()
	visible = false
	bay_side = 900
	position = Vector2(146,164)
	stop()


func reachable(point: Vector2) -> Vector2:
	return point.clamp(Vector2(10,130),Vector2(470,192))


func pose() -> int:
	if work:
		return 5+int(work*8)%2
	if speed > 0:
		return 1+int(distance/STEP*2)%4
	return 7 if facing.y < -0.58 else 0
