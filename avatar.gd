extends Node2D

const V=preload("res://catalogs/visual.gd")
const FRAMES := {"idle":4,"walk":8,"chop":6,"mine":6,"dig":6,"sow":5,"pick":5,"water":8,"wave":6}
var direction := 2
var action := "idle"
var phase := 0.0
var textures := {}

const COLORS = [
	["ffe4c4","ffd199","e39e67","b87342","8e4d2b","592d1b"],
	["6e3829","f3c65f","292139","d85328","a8683a","8c54a8","df98b4","eee0cc"],
	["d84932","477d47","da8330","8653a1","3a7187","fde49e"],
	["3a90d2","54556c","557248","b26c42","8f3d45"],
	["6e3829","51384e","d99439","38485c"],
	["522c22","356149","365d90","8c472b"]
]
# Lo que baja la cabeza en cada cuadro. Coincide con tools/granjero.py y lo comprueba tests/faces.gd.
const BOB := {"idle":[0,0,1,1],"walk":[1,0,0,0,1,0,0,0],"chop":[0,0,0,1,2,1],"mine":[0,0,0,1,2,1],"dig":[0,0,0,1,2,1],
	"sow":[0,1,1,1,0],"pick":[0,2,2,1,0],"water":[0,0,0,1,1,1,0,0],"wave":[0,0,0,0,0,0]}
# Columnas: 6 peinados, vacía, paja, gorra, 6 peinados bajo la paja y 6 bajo la gorra.
const HEAD = preload("res://assets/characters/head.png")
var look := [0,0,0,0,0,0,0,1,0,0,0,0]

func dress(values: Array):
	look = values.duplicate()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/characters/dyes.gdshader")
	for i in range(COLORS.size()):
		mat.set_shader_parameter("dye%d" % i, Color(COLORS[i][look[i]]))
	material = mat
	queue_redraw()

func _ready():
	dress(look)
	for key in FRAMES:
		textures[key] = load("res://assets/characters/%s.png" % key)

func pose(key: String, facing: int, progress: float):
	action = key if FRAMES.has(key) else "idle"
	direction = posmod(facing, 8)
	phase = fposmod(progress, 1.0)
	queue_redraw()

func _draw():
	draw_set_transform(Vector2(3,0),0,Vector2(1,0.36))
	draw_circle(Vector2.ZERO,12,Color("20453966"))
	draw_set_transform(Vector2.ZERO)
	var column := floori(phase * FRAMES[action])
	draw_texture_rect_region(textures[action], Rect2(-Vector2(V.FEET),Vector2(V.FRAME)), Rect2(column*64,direction*64,64,64))

	var bob: int = BOB[action][column]
	var hair: int = look[6] if look[7]==0 else 3+6*look[7]+look[6]
	for piece in [hair,6+look[7]]:
		draw_texture_rect_region(HEAD, Rect2(-Vector2(V.FEET)+Vector2(0,bob),Vector2(V.FRAME)), Rect2(piece*64,direction*64,64,64))
	if direction < 5:
		draw_face(2-direction,bob,column)
	if look[10]>0:
		draw_rect(Rect2(-5,-19+bob,10,min(look[10],2)),Color("d84932"))
	if look[11]>0:
		draw_rect(Rect2(-5,-15+bob,10,min(look[11],2)),Color("3a90d2"))


# Medidas mirando a la derecha; hacia la izquierda se refleja cada rectángulo.
func draw_face(turn:int,bob:int,column:int):
	var side:=absi(turn)
	var part:=func(x:int,y:int,w:int,h:int,color:Color):
		draw_rect(Rect2(x if turn>=0 else -x-w,y+bob,w,h),color)
	var happy:bool=action=="wave" and column in [1,2,3,4]
	var ink:=Color("6b3428" if look[0]<4 else "2c120c")
	var blush:=Color(["ffac95","f69a80","ec826e","df7566","d46a5d","bf6256"][look[0]])
	for x:int in [[3,-5],[6,-2],[6]][side]:
		if happy or look[9]==1:
			part.call(x,-28,2,1,ink)
			part.call(x-1,-27,1,2,ink)
			part.call(x+2,-27,1,2,ink)
		else:
			part.call(x,-28,2,2,Color("24120f"))
			part.call(x,-26,2,2,Color("292139"))
			draw_rect(Rect2(x if turn>=0 else -x-2,-28+bob,1,1),Color("fff2d5"))
			if look[9]==2:
				part.call(x-1,-29,4,1,ink)
	for x:int in [[-8,5],[-5,8],[2]][side]:
		part.call(x,-24,3,2,blush)
	var mouth:int=[0,3,7][side]
	if happy or look[8]==2:
		part.call(mouth-3,-23,6,1,ink)
		part.call(mouth-2,-22,4,1,Color("f29078"))
		part.call(mouth-2,-21,4,1,ink)
	else:
		var r:=1 if look[8]==1 or side==2 else 2
		part.call(mouth-r,-22,r*2,1,ink)
		part.call(mouth-r-1,-23,1,1,ink)
		part.call(mouth+r,-23,1,1,ink)
