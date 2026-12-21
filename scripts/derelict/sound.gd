extends Node
## Low-volume, looped machine tones synthesized locally. The pump knock
## follows the relief load, so there is an audible test at the handwheel.
var tracks: Array[AudioStreamPlayer] = []


func _ready() -> void:
	if AudioServer.get_driver_name() == "Dummy":
		return
	for n in 4:
		var player := AudioStreamPlayer.new()
		add_child(player)
		tracks.append(player)
		player.stream = _wave(n)
		player.volume_db = -80
		player.play()


func _wave(n: int) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 22050
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = s.mix_rate*2
	var data := PackedByteArray()
	data.resize(s.loop_end*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 838
	var noise := 0.0
	for i in s.loop_end:
		var t := float(i)/s.mix_rate
		noise = lerpf(noise,rng.randf_range(-1,1),0.2)
		var v := 0.0
		match n:
			0: v = 0.24*sin(TAU*t*76) + 0.18*sin(TAU*t*153) + noise*0.3
			1: v = 0.34*sin(TAU*t*122) + 0.08*sin(TAU*t*365) + noise*0.42
			2:
				var k := fmod(t,0.25)
				v = (0.55*sin(TAU*k*325)+0.25*sin(TAU*k*1550)+noise)*exp(-35*k)
			3: v = sin(TAU*t*59)*0.29+sin(TAU*t*119)*0.19+sin(TAU*t*179)*0.07+noise*0.6
		data.encode_s16(i*2,int(clampf(v,-1,1)*28000))
	s.data = data
	return s


func mix(plant, silent: bool, x: float) -> void:
	if tracks.is_empty():
		return
	var near_pump := 1.0-clampf(absf(x-365)/430.0,0,0.68)
	var levels := [0.018 + plant.fan*0.019,plant.rpm*0.065*near_pump,
		plant.chatter()*0.105*near_pump,plant.load*0.11]
	for i in tracks.size():
		tracks[i].volume_linear = 0.0 if silent else levels[i]
	tracks[1].pitch_scale = 0.62+0.56*plant.rpm
	tracks[2].pitch_scale = 0.46+0.65*plant.rpm
	tracks[3].pitch_scale = 0.7+plant.load*0.54
