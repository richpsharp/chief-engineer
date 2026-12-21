extends RefCounted
## Small pixel illustrations for the route board. Draw once per destination.
const PALETTES := {
	"ferry":["102439","18455c","24828d","4eb9bb","a7e9ce","fff4cc"],
	"freight":["281f39","5d3448","a45444","de8352","ffba75","fff2ce"],
	"rescue":["171e40","2e3d6c","545198","8776cf","ccadfd","f5e5ff"],
	"rush":["192337","344351","6c6784","b57175","fc9c7c","fff1ba"]}
const SIZE := Vector2i(292,74)


static func sky(key: String) -> ImageTexture:
	var override_path := "res://assets/derelict/missions/%s.png" % key
	if FileAccess.file_exists(override_path):
		var art := Image.new()
		if art.load_png_from_buffer(FileAccess.get_file_as_bytes(override_path))==OK:
			art.resize(SIZE.x*3,SIZE.y*3,Image.INTERPOLATE_NEAREST)
			return ImageTexture.create_from_image(art)
	var img := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8)
	var seed_id := PALETTES.keys().find(key)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_id+23
	var palette: Array = PALETTES[key].map(func(c): return Color(c))
	var center := Vector2(231,53)
	var radius := 46.0+seed_id*2
	var light := Vector3(-0.76,-0.53,0.26).normalized()
	var noise := FastNoiseLite.new()
	noise.seed = seed_id+16
	noise.frequency = 0.1
	var ink := Color("081523")
	for y in SIZE.y:
		for x in SIZE.x:
			var at := Vector2(x,y)
			var p := (at-center)/radius
			var d := p.length()
			var fade := smoothstep(35,160,x)
			var glow := maxf(0.0,1.6-d)*0.8
			var c := ink.lerp(palette[1],fade*(glow+0.07))
			if rng.randf()<0.011:
				c = c.lerp(Color("d8efef"),fade*rng.randf_range(0.2,0.95))
			# Rings pass behind the far limb and across the dark side.
			var axis := (at-center).rotated(0.27 if key!="rescue" else -0.27)
			var orbit := Vector2(axis.x,axis.y*5.2).length()
			if d<1.0:
				var normal := Vector3(p.x,p.y,sqrt(1-d*d))
				var coast := noise.get_noise_2d(x,y)
				var clouds := noise.get_noise_2d(x*0.47,y*3+8*sin(x*0.08))
				var band := clouds if key in ["rescue","freight"] else coast
				var sun := normal.dot(light)+0.29*band
				var index := clampi(floori(sun*3.9)+1,0,4)
				if clouds>0.35 or (coast>0.08 and key=="ferry"):
					index += 1
				if d>0.96 and sun>0.26:
					index = 5
				c = palette[index]
				if sun<0 and coast>0.21 and rng.randf()<0.16:
					c = Color("ffc376")
			if key in ["ferry","rescue"] and (d>=1 or axis.y>0) and (orbit>63 and orbit<68 or orbit>70 and orbit<80 or orbit>85 and orbit<87):
				var br := 0.32 if orbit<67 or orbit>77 else 0.58
				c = c.lerp(palette[4],br+rng.randf_range(-0.15,0.17))
			img.set_pixel(x,y,c)
	for pos in [Vector2i(130,19),Vector2i(278,16),Vector2i(157,57)]:
		img.fill_rect(Rect2i(pos-Vector2i(2,0),Vector2i(5,1)),palette[3])
		img.fill_rect(Rect2i(pos-Vector2i(0,2),Vector2i(1,5)),palette[3])
		img.set_pixelv(pos,Color.WHITE)
	_station(img,Vector2i(176,38),palette[4],key)
	img.resize(SIZE.x*3,SIZE.y*3,Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


static func _station(img: Image,at: Vector2i,glow: Color,key: String) -> void:
	var dark := Color("07121e")
	var steel := Color("436582")
	var rim := Color("bed8de")
	var lamps := Color("ffbf60")
	var rect := func(x,y,w,h,c): img.fill_rect(Rect2i(at+Vector2i(x,y),Vector2i(w,h)),c)
	if key=="rescue":
		# The habitat rotates around the docking spindle.
		for y in range(-27,28):
			for x in range(-27,28):
				var r := Vector2(x,y).length()
				if r>26:
					continue
				var spoke := absi(x)<2 or absi(y)<2 or absi(absi(x)-absi(y))<2
				if r>19 or spoke or r<8:
					var c := dark
					if r>25 and x+y<0 or r<20.5 and r>19 and x+y>0:
						c = rim
					elif r>23 or (r<18 and x+y<0 and spoke):
						c = steel
					elif r>21 and r<22.5 and not spoke:
						c = lamps if y<0 else glow
					img.set_pixelv(at+Vector2i(x,y),c)
		rect.call(-6,-5,13,11,dark)
		rect.call(-6,-5,13,2,rim)
		rect.call(-4,-1,9,3,steel)
		rect.call(-2,0,5,1,glow)
		return
	if key=="freight":
		# Three receivers above a shared optical bench.
		rect.call(-33,9,67,5,dark)
		rect.call(-33,9,67,1,rim)
		for x in [-25,0,25]:
			var h := -12 if not x else -3
			rect.call(x-2,h,5,18-h,dark)
			rect.call(x-2,h,1,14-h,steel)
			rect.call(x,h-9,1,11,rim)
			rect.call(x-1,h-10,3,2,lamps)
			for i in range(-11,12):
				var sag := floori(i*i/16.0)
				rect.call(x+i,h-sag,1,3,dark)
				rect.call(x+i,h-sag,1,1,rim if i<=0 else glow)
			rect.call(x-5,8,10,9,dark)
			rect.call(x-4,8,8,2,steel)
			rect.call(x-2,12,4,1,lamps)
		return
	if key=="rush":
		# Open repair dock, overhead rails and opposing service arms.
		for side in [-1,1]:
			var y: int = 12*side
			rect.call(-35,y-3,71,7,dark)
			rect.call(-35,y-3,71,1,rim)
			rect.call(-33,y-2,65,1,steel)
			for x in range(-30,36,12):
				rect.call(x,y-7,4,15,dark)
				rect.call(x,y-7,1,14,steel)
				rect.call(x+1,y-side*7,2,1,lamps)
				rect.call(x+3,y+1,6,1,glow)
		rect.call(-35,-17,9,35,dark)
		rect.call(-35,-17,2,33,steel)
		rect.call(-22,-23,4,46,dark)
		rect.call(-22,-23,1,46,rim)
		rect.call(-22,-26,2,3,lamps)
		return
	rect.call(-31,-1,65,3,dark)
	for x in [-28,-20,14,22]:
		rect.call(x,-10,7,21,dark)
		for j in 5:
			rect.call(x+1,-9+j*4,5,3,steel)
			rect.call(x+1,-9+j*4,1,3,glow)
		rect.call(x,-10,7,1,rim)
	for x in [-10,8]:
		rect.call(x,-16,2,33,dark)
		rect.call(x,-16,1,9,rim)
		rect.call(x,-16,2,1,lamps)
	rect.call(-2,-24,2,47,dark)
	rect.call(-2,-24,1,10,rim)
	rect.call(-6,-13,12,27,dark)
	rect.call(-5,-12,3,25,steel)
	for i in [-11,-4,5,10]:
		var w := 13 if i in [-4,5] else 8
		rect.call(-w,i,w*2+1,5,dark)
		rect.call(-w+1,i,w*2-3,1,rim)
		rect.call(-w+1,i+1,7,1,steel)
		for x in range(-w+3,w-2,3):
			rect.call(x,i+2,1,1,lamps if x>0 else glow)
	rect.call(-3,-25,3,2,lamps)
	rect.call(-3,16,6,4,dark)
	rect.call(-2,18,3,1,glow)
