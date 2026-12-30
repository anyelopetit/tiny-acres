extends RefCounted

const TILE := Vector2i(64,32)
const FRAME := Vector2i(64,64)
const FEET := Vector2i(32,54)
const PLANT := Vector2i(16,28)
const BASE := Vector2i(112,200)
const TREE := Vector2i(48,88)
const WIDTHS := [94,110,136,148,166,198,104,128,98,94]
const HEIGHTS := [75,91,89,123,172,153,90,155,91,89]
# Apoyo de cada edificio respecto al vértice inferior de su terreno. Lo comprueba tests/props.gd.
const SEATS := [Vector2i(-8,-16),Vector2i(-8,-8),Vector2i(-8,-32),Vector2i(0,-24),Vector2i(8,-16),Vector2i(0,-32),
	Vector2i(0,-16),Vector2i(0,-8),Vector2i(0,-16),Vector2i(0,-8)]
const MATERIALS := {
	"grass":["498736","73ad32","91bc45","a3cf52","b3d659","c6de60"],
	"timber":["542d1b","743d22","99552d","bf7338","e8a861","ffdb99"],
	"tile":["632637","942e29","bf3b28","d84932","f4784d","ffae76"],
	"leaf":["204539","287248","4d8b28","73ad32","a6d959","d3ec79"],
	"gold":["814420","bb621d","f68a18","ffc445","ffda69","ffed93"],
	"stone":["3c3346","625567","897882","ac9c96","d9c4ad","fff2d5"],
	"water":["233953","275b7c","348dbc","56bdec","84e2ec","dbfcff"],
	"blossom":["732741","aa3653","dc5366","f48693","ffb2b0","ffe0cb"],
	"skin":["592d1b","8e4d2b","b87342","e39e67","ffd199","ffe4c4"],
}

static func region(id:int,size:int,columns:int)->Rect2:
	return Rect2(id%columns*size,id/columns*size,size,size)

static func stage(deadline:int,duration:int,now:int)->int:
	if not deadline:
		return 0
	if now>=deadline:
		return 5
	return clampi(1+int(4.0*(duration-deadline+now)/duration),1,4)

