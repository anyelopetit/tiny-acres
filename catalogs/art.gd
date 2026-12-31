extends RefCounted

# ID, atlas, cell size, columns and rows
const SHEETS = {
	"terrain": [preload("res://assets/terrain/ground.png"),64,32,8,4],
	"trees": [preload("res://assets/vegetation/trees.png"),64,96,8,1],
	"house": [preload("res://assets/buildings/modules.png"),96,96,8,1],
	"crop": [preload("res://assets/plants.png"),32,32,6,5],
	"fence": [preload("res://assets/decorations/fence.png"),32,32,16,1],
	"hen": [preload("res://assets/animals/gallina.png"),32,32,6,4],
	"item": [preload("res://assets/ui/items.png"),32,32,16,1],
	"head": [preload("res://assets/characters/v2/head.png"),96,96,35,8]
}
const REVISION = 1
const LIMITS = [6,8,6,5,4,4,8,4,3,3,4,3]

static func fits(entry: Array) -> bool:
	return entry.size()==5 and entry[0] is Texture2D and entry[0].get_size()==Vector2(entry[1]*entry[3],entry[2]*entry[4])


const VALLEY = preload("res://assets/terrain/valley.png")
const BAG = preload("res://assets/ui/inventory.png")

static func sprite(index: int, inventory := false) -> AtlasTexture:
	var region := AtlasTexture.new()
	region.atlas = BAG if inventory else VALLEY
	var col := index % 4
	var row := index >> 2
	var xs := [0,316,628,939,1254]
	var ys := [0,310,631,940,1254]
	region.region = Rect2(xs[col],ys[row],xs[col+1]-xs[col],ys[row+1]-ys[row])
	region.filter_clip = true
	return region

const BUILDINGS = preload("res://assets/buildings/farm.png")

static func building(id:int) -> Rect2:
	return Rect2(id%5*160,id/5*160,160,160)

const PRODUCTION = preload("res://assets/buildings/production.png")

static func production(id:int) -> Rect2:
	return Rect2(id%6*32,id/6*32,32,32)

static func badge(id:int) -> AtlasTexture:
	var icon:=AtlasTexture.new()
	icon.atlas=PRODUCTION
	icon.region=production(id)
	icon.filter_clip=true
	return icon

static func building_icon(id:int) -> AtlasTexture:
	var icon:=AtlasTexture.new()
	icon.atlas=BUILDINGS
	icon.region=building(id)
	icon.filter_clip=true
	return icon
