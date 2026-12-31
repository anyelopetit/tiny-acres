extends Node2D

const V=preload("res://catalogs/visual.gd")
const FRAMES := {"idle":4,"walk":8,"chop":6,"mine":6,"dig":6,"sow":5,"pick":5,"water":8,"wave":6}
var direction := 2
var action := "idle"
var phase := 0.0
var textures := {}

# Cuatro tonos por color, de sombra a brillo. Mismo orden que los seis primeros rasgos del aspecto.
const RAMPS := [
	["d6805c f2aa7c ffcda0 ffdeba","c8764c e49a66 f8bd88 ffd2a4","b0602f d0814a e6a066 f4ba84","8f4824 b06436 ca8048 de9c64","6e3218 8c4a28 a8633a c07e52","45200f 60311b 7c4529 96603e"],
	["602418 803220 a0482a c46e46","c4781e eca428 fcc846 ffe48c","1c1626 2b2338 40364f 645a78","9a3010 c44a1c ea6426 ff9450","74421f 96592b b8763c d89c5e","54286a 723c8a 9458aa b880cc","b05074 d0708f ec94ae ffbccb","a8988c cabcaa e8dcc8 fff8ea"],
	["8c1818 ba201e e22c26 f65640","235428 35703a 4c9048 74b464","a4480e cc661a ee8a2e ffb258","54286a 723c8a 9458aa b880cc","174a5c 24677c 38889e 64b0c0","c8a888 e6d0b0 fff0d4 fffaf0"],
	["143c7a 1c56a6 2670cc 5c9ce8","2a2e3a 3d4352 565e70 7e889a","0c4a28 14682f 24883c 54b058","7a4020 9c582c c0763e dc9c64","621c2a 822a38 a43e4a c66470"],
	["682c18 924222 b4582e da8858","302030 443044 5e465c 846a80","a4621a cc8426 eca63a ffcc6c","232c3a 34414f 4c5c6c 74889a"],
	["7a3a20","2f7a48","2f64ac","b0642c"]
]
const BLUSH := ["f8a084","f29474","e2825e","d8643c","b8502e","9a4028"]
# Pañuelo y cinturón: sin ellos, la zona sigue el color de la camisa y del pantalón.
const SCARF := ["c8781a eca428 fcc846 ffe48c","174a5c 24677c 38889e 64b0c0","0c4a28 14682f 24883c 54b058"]
const BELT := ["4a2010 6a3018 8a4624 b0683c","a86414 d08c20 f0b438 ffdc78"]
# Lo que baja la cabeza en cada cuadro. Coincide con tools/capas_v2.py y lo comprueba tests/faces.gd.
const BOB := {"idle":[0,0,1,1],"walk":[1,0,0,0,1,0,0,0],"chop":[0,0,0,1,2,1],"mine":[0,0,0,1,2,1],"dig":[0,0,0,1,2,1],
	"sow":[0,1,1,1,0],"pick":[0,2,3,2,0],"water":[0,0,0,1,1,1,0,0],"wave":[0,0,0,0,0,0]}
# Columnas: 8 peinados, paja, gorra, flor y los 8 peinados bajo cada uno de los tres sombreros.
const HEAD = preload("res://assets/characters/v2/head.png")
const FACE = preload("res://assets/characters/v2/face.png")
var look := [0,0,0,0,0,0,0,1,0,0,0,0]

func dress(values: Array):
	look = values.duplicate()
	var tones: Array = []
	for i in RAMPS.size():
		tones.append(RAMPS[i][look[i]])
	tones.append(BLUSH[look[0]])
	tones.append(SCARF[look[10]-1] if look[10]>0 else tones[2])
	tones.append(BELT[look[11]-1] if look[11]>0 else tones[3])
	var ramps := PackedColorArray()
	for ramp in tones:
		var steps: PackedStringArray = ramp.split(" ")
		for i in 4:
			ramps.append(Color(steps[mini(i,steps.size()-1)]))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/characters/v2/dyes.gdshader")
	mat.set_shader_parameter("ramps",ramps)
	material = mat
	queue_redraw()

func _ready():
	dress(look)
	for key in FRAMES:
		textures[key] = load("res://assets/characters/v2/%s.png" % key)

func pose(key: String, facing: int, progress: float):
	action = key if FRAMES.has(key) else "idle"
	direction = posmod(facing, 8)
	phase = fposmod(progress, 1.0)
	queue_redraw()

func layer(sheet: Texture2D, column: int, row: int, down := 0):
	draw_texture_rect_region(sheet, Rect2(Vector2(0,down)-Vector2(V.FEET),V.FRAME), Rect2(Vector2(column,row)*Vector2(V.FRAME),V.FRAME))

# Las capas de la cabeza, de atrás adelante: el peinado cambia de dibujo bajo cada sombrero.
func head() -> Array:
	return [look[6]] if look[7]==0 else [3+8*look[7]+look[6],7+look[7]]

func _draw():
	draw_set_transform(Vector2(4,0),0,Vector2(1,0.36))
	draw_circle(Vector2.ZERO,16,Color("20453966"))
	draw_set_transform(Vector2.ZERO)
	var column := floori(phase * FRAMES[action])
	var bob: int = BOB[action][column]
	layer(textures[action],column,direction)
	if direction < 5:
		var happy: bool = action=="wave" and column in [1,2,3,4]
		layer(FACE,0,direction,bob)
		layer(FACE,2 if happy else [1,2,3][look[9]],direction,bob)
		layer(FACE,7 if happy else [5,6,7][look[8]],direction,bob)
	for piece in head():
		layer(HEAD,piece,direction,bob)
	# El brazo que pasa por delante de la cara y del ala, con su herramienta.
	layer(textures[action],column,direction+8)
