extends SceneTree
const V = preload("res://catalogs/visual.gd")

func _initialize():
	var image := Image.create(512,512,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3167
	var noise := FastNoiseLite.new()
	noise.seed = 914
	noise.frequency = 0.014
	noise.fractal_octaves = 3
	var mask := noise.get_seamless_image(512,512,false,false,0.25)
	for y in 512:
		for x in 512:
			var value := mask.get_pixel(x,y).r
			var tone := 2 if value < 0.31 else (4 if value > 0.63 else 3)
			image.set_pixel(x,y,Color(V.MATERIALS.grass[tone]))
	for i in 580:
		var x := rng.randi_range(3,503)
		var y := rng.randi_range(4,507)
		var light := Color(V.MATERIALS.grass[5 if i%4 else 4])
		image.fill_rect(Rect2i(x,y,5,1),Color("91bc45"))
		image.fill_rect(Rect2i(x,y-1,3,1),light)
		if i%3==0:
			image.fill_rect(Rect2i(x+4,y-3,2,3),light)
			image.fill_rect(Rect2i(x-1,y-2,2,1),light)
	assert(image.save_png("res://assets/terrain/pradera.png")==OK)
	var beds := Image.create(64,64,false,Image.FORMAT_RGBA8)
	for wet in 2:
		for y in 32:
			for x in 64:
				var d := absf(x-31.5)+2*absf(y-15.5)
				if d>31:
					continue
				var ridge := (x+2*y)%16
				var tone := 3-wet
				if d>28:
					tone = 4-wet if y<16 else 1
				elif ridge<3:
					tone -= 1
				elif ridge<6 or rng.randi()%18==0:
					tone += 1
				beds.set_pixel(x,y+32*wet,Color(V.MATERIALS.timber[tone]))
	assert(beds.save_png("res://assets/terrain/surcos.png")==OK)
	quit()
