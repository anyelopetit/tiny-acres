extends RefCounted

const CROPS = ["Rábano","Zanahoria","Trigo","Maíz","Tomate"]
const TIME = [60,300,900,3600,14400]
const BUY = [2,5,8,5,5,18,35]
const SELL = [5,14,22,58,135]
const MAX_BEDS = [5,8,12,16,24,32,40,48,56,64,80]
const START = [27,28,35,36]
const PRICES = [2,1,3,10]
const OBJECTS = ["Cerca","Camino","Flores","Banco"]
const COSTS = [[80,8,4,60],[250,20,10,300],[600,35,20,900],[1200,55,35,2700],[2400,80,50,5400]]
const STALL := Rect2i(24,31,3,3)
const FINAL_STATE := {"special":0,"stall":0,"stall_ready":0,"trophy":0,"offer_ready":0}
const SPECIAL_PRICE := 795
const OVEN := Rect2i(24,24,4,4)
const MILL := Rect2i(35,25,5,5)
const LOGS := [26+30*64,27+29*64]
const MILL_STATE := {"mill":0,"mill_ready":0,"grind":0,"flour":0,"milled":0,"oven":0,"oven_ready":0,"bake":0,"bread":0,"baked":0,"week":0,"fair":0}

static func upgrade(f: Dictionary):
	if not f.has("lots"):
		f.merge({"lots":START.duplicate(),"placed":{},"house":0,"finish":0,"axe":1,
			"orders":0,"cooldown":[0,0,0],"stash":[0,0,0,0],"removed":[]})
		while f.beds.size()<24:
			f.beds.append([-1,0])
		f.seeds.append(0)
		f.stock.append(0)

	if not f.has("coop"):
		f.merge({"coop":0,"coop_ready":0,"eggs":0,"laid":0,"batch":0,"pickaxe":1,"new_orders":0})
		while f.beds.size()<40:
			f.beds.append([-1,0])
		f.seeds.append(0)
		f.stock.append(0)

	if not f.has("mill"):
		f.merge(MILL_STATE)
		while f.beds.size()<56:
			f.beds.append([-1,0])

	if not f.has("stall"):
		f.merge(FINAL_STATE)
		while f.beds.size()<80:
			f.beds.append([-1,0])
		# A migrated bench may straddle a new crop row. Store it only once.
		for key in f.placed.keys():
			var id:=int(key)
			if not f.placed.has(key) or not extension(id%64,id>>6):
				continue
			if f.placed[key]==4:
				id-=1
			var kind:=int(f.placed[str(id)])
			f.stash[kind]+=1
			f.placed.erase(str(id))
			if kind==3:
				f.placed.erase(str(id+1))

static func extension(x:int,y:int) -> bool:
	return (y==25 and x>=29 and x<=34) or (y==38 and x>=30 and x<=37) or (x in [38,39] and y>=30 and y<=37) or STALL.has_point(Vector2i(x,y))

static func adjacent(lots:Array, id:int) -> bool:
	if id<9 or id>54 or id%8 in [0,7] or id in lots:
		return false
	for offset in [-8,8,-1,1]:
		if id+offset in lots:
			return true
	return false

static func sector(cell:int) -> int:
	return (cell>>9)*8+(cell%64>>3)

static func feature(f:Dictionary, cell:int) -> int:
	if cell in f.removed or f.placed.has(str(cell)):
		return 0
	if cell in LOGS:
		return 3
	if sector(cell) in START:
		var x:=cell%64
		var y:=cell>>6
		if extension(x,y):
			return 0
		if not OVEN.has_point(Vector2i(x,y)) and not MILL.has_point(Vector2i(x,y)) and (x==25 or y==25 or x==38 or y==38) and x%8 and y%8:
			return [0,1,0,2,1][(x+3*y)%5]
		return 0
	var local := cell%8+((cell>>6)%8)*8
	if local in [10,22,41,52]:
		return 1
	return 2 if local in [13,35,46] else 0

static func occupied(f:Dictionary,cell:int) -> bool:
	var x := cell%64
	var y := cell>>6
	# Keep the house, beds, tutorial objects and two through paths accessible.
	return extension(x,y) or OVEN.has_point(Vector2i(x,y)) or MILL.has_point(Vector2i(x,y)) or (x>=26 and x<=37 and y>=26 and y<=37) or x%8==0 or y%8==0 or feature(f,cell)!=0 or f.placed.has(str(cell))

static func fences(f:Dictionary) -> int:
	var count := 0
	for piece in f.placed.values():
		if int(piece)==0:
			count+=1
	return count

static func order(_f:Dictionary,i:int) -> Array:
	return [[3,0,0],[0,2,0],[1,1,1]][i]

static func price(recipe:Array) -> int:
	var total := 0
	for j in range(3):
		total+=recipe[j]*SELL[j]
	return ceili(total*1.2)

static func develop(n:Dictionary, op:String, index:int, now:int) -> bool:
	var f: Dictionary=n.farm
	if n.level<2:
		return false
	if op in ["build","coop","mill","oven","stall"] and (f.finish or f.coop_ready or f.mill_ready or f.oven_ready or f.stall_ready):
		return false
	if op in ["mill","oven"]:
		var site:=MILL if op=="mill" else OVEN
		for key in f.placed:
			var id:=int(key)
			if site.has_point(Vector2i(id%64,id>>6)):
				return false
	match op:
		"special":
			if n.level!=9 or index!=f.special or f.special>=3 or f.stock[4]<2 or f.eggs<2 or f.bread<2:
				return false
			f.stock[4]-=2
			f.eggs-=2
			f.bread-=2
			f.special+=1
			n.coins+=SPECIAL_PRICE
			n.xp+=10
		"stall":
			if n.level!=10 or f.house!=5 or f.stall or n.coins<900 or f.wood<30 or f.stone<20:
				return false
			n.coins-=900
			f.wood-=30
			f.stone-=20
			f.stall_ready=now+1800
		"open_stall":
			if not f.stall_ready or now<f.stall_ready:
				return false
			f.stall_ready=0
			f.stall=1
		"offer":
			if not f.stall or f.offer_ready>now or index not in [3,4] or f.stock[index]<2:
				return false
			f.stock[index]-=2
			n.coins+=ceili(SELL[index]*2*1.2)
			n.xp+=10
			f.orders+=1
			f.offer_ready=now+900
		"oven":
			if n.level<8 or f.house<4 or f.oven or n.coins<650 or f.wood<25 or f.stone<15:
				return false
			n.coins-=650
			f.wood-=25
			f.stone-=15
			f.oven_ready=now+1200
		"open_oven":
			if not f.oven_ready or now<f.oven_ready:
				return false
			f.oven_ready=0
			f.oven=1
		"bake":
			if not f.oven or f.bake or not f.flour or not f.eggs:
				return false
			f.flour-=1
			f.eggs-=1
			f.bake=now+1200
		"bread":
			if not f.bake or now<f.bake:
				return false
			f.bake=0
			f.bread+=1
			f.baked+=1
			n.xp+=8
		"sell_bread":
			if not f.bread:
				return false
			n.coins+=155*f.bread
			f.bread=0
		"fair":
			if n.level<8 or f.house<4 or not f.stock[4]:
				return false
			var week:=int((now+259200)/604800)
			if f.week!=week:
				f.week=week
				f.fair=0
			if f.fair>=10 or index!=f.fair:
				return false
			f.stock[4]-=1
			f.fair+=1
		"mill":
			if n.level<6 or f.house<3 or f.finish or f.coop_ready or f.mill or f.mill_ready or n.coins<350 or f.wood<20 or f.stone<12:
				return false
			n.coins-=350
			f.wood-=20
			f.stone-=12
			f.mill_ready=now+600
		"open_mill":
			if not f.mill_ready or now<f.mill_ready:
				return false
			f.mill_ready=0
			f.mill=1
		"grind":
			if not f.mill or f.grind or f.stock[2]<3:
				return false
			f.stock[2]-=3
			f.grind=now+600
		"flour":
			if not f.grind or now<f.grind:
				return false
			f.grind=0
			f.flour+=1
			f.milled+=1
			n.xp+=5
		"sell_flour":
			if not f.flour:
				return false
			n.coins+=80*f.flour
			f.flour=0
		"axe3":
			if n.level<7 or f.axe!=2 or f.stone<10 or n.coins<160:
				return false
			f.stone-=10
			n.coins-=160
			f.axe=3
		"build":
			if f.finish or f.coop_ready or f.mill_ready or f.house>=5 or n.level<2+2*f.house or index!=f.house:
				return false
			var cost:Array=COSTS[index]
			if n.coins<cost[0] or f.wood<cost[1] or f.stone<cost[2]:
				return false
			n.coins-=cost[0]
			f.wood-=cost[1]
			f.stone-=cost[2]
			f.finish=now+cost[3]
		"finish":
			if not f.finish or now<f.finish:
				return false
			f.house+=1
			f.finish=0
		"deliver":
			if index>2 or f.cooldown[index]>now:
				return false
			var recipe := order(f,index)
			for j in range(3):
				if f.stock[j]<recipe[j]:
					return false
			for j in range(3):
				f.stock[j]-=recipe[j]
			f.orders+=1
			if n.level==5:
				f.new_orders+=1
			n.coins+=price(recipe)
			n.xp+=10
			f.cooldown[index]=now+900
		"coop":
			if n.level<4 or f.house<2 or f.finish or f.mill_ready or f.coop or f.coop_ready or n.coins<120 or f.wood<12 or f.stone<4:
				return false
			n.coins-=120
			f.wood-=12
			f.stone-=4
			f.coop_ready=now+180
		"open_coop":
			if not f.coop_ready or now<f.coop_ready:
				return false
			f.coop=1
			f.coop_ready=0
		"feed":
			if not f.coop or f.batch or f.stock[3]<1:
				return false
			f.stock[3]-=1
			f.batch=now+1800
		"collect":
			if not f.batch or now<f.batch:
				return false
			f.eggs+=2
			f.laid+=2
			f.batch=0
			n.xp+=4
		"sell_eggs":
			if not f.eggs:
				return false
			n.coins+=36*f.eggs
			f.eggs=0
		"pickaxe":
			if n.level<5 or f.pickaxe!=1 or f.wood<8 or n.coins<80:
				return false
			f.wood-=8
			n.coins-=80
			f.pickaxe=2
		"axe":
			if n.level<3 or f.house<1 or f.axe!=1 or f.stone<4 or n.coins<40:
				return false
			f.stone-=4
			n.coins-=40
			f.axe=2
		"land":
			var cost:int=(f.lots.size()-3)*100
			if n.level<3 or not adjacent(f.lots,index) or n.coins<cost:
				return false
			n.coins-=cost
			f.lots.append(index)
		"place0","place1","place2","place3":
			if f.house<1 or index>=4096 or sector(index) not in f.lots or occupied(f,index):
				return false
			var kind := int(op.right(1))
			if kind==3 and (index%8==7 or occupied(f,index+1)):
				return false
			if f.stash[kind]>0:
				f.stash[kind]-=1
			elif n.coins>=PRICES[kind]:
				n.coins-=PRICES[kind]
			else:
				return false
			f.placed[str(index)]=kind
			if kind==3:
				f.placed[str(index+1)]=4
		"recover":
			if not f.placed.has(str(index)):
				return false
			if f.placed[str(index)]==4:
				index-=1
			var kind := int(f.placed[str(index)])
			f.stash[kind]+=1
			f.placed.erase(str(index))
			if kind==3:
				f.placed.erase(str(index+1))
		"gather":
			if index>=4096 or sector(index) not in f.lots:
				return false
			var kind := feature(f,index)
			var cost := 2 if (kind==1 and f.axe>=2) or (kind==2 and f.pickaxe==2) else 3
			if kind==3:
				if f.axe<3:
					return false
				cost=6
			if not kind or n.energy<cost:
				return false
			n.energy-=cost
			if kind==3:
				f.wood+=10
			elif kind==1:
				f.wood+=4
			else:
				f.stone+=3
			f.removed.append(index)
		_:
			return false
	return true




static func fresh(now: int) -> Dictionary:
	var beds := []
	for i in range(12):
		beds.append([0 if i < 3 else -1,0])
	return {"beds":beds,"seeds":[5,0,0],"stock":[0,0,0],"wood":0,"stone":0,
		"sold":0,"carrots":0,"cleared":[false,false,false,false],"water":10,"tick":now,"last":now}

static func valid(f: Variant) -> bool:
	if not f is Dictionary:
		return false
	if f.has("lots"):
		var model:=fresh(0)
		upgrade(model)
		if not f.has("coop"):
			for k in ["coop","coop_ready","batch","eggs","laid","pickaxe","new_orders"]:
				model.erase(k)
		else:
			for k in ["coop","coop_ready","batch","eggs","laid","pickaxe","new_orders"]:
				if not natural(f.get(k)):
					return false
			if f.coop>1 or f.pickaxe not in [1,2,1.0,2.0] or (f.batch and not f.coop) or (f.coop_ready and (f.coop or f.finish)):
				return false
		for key in MILL_STATE:
			if not f.has("mill"):
				model.erase(key)
			elif not natural(f.get(key)):
				return false
		for key in FINAL_STATE:
			if not f.has("stall"):
				model.erase(key)
			elif not natural(f.get(key)):
				return false
		for key in model:
			if not f.has(key):
				return false
		for key in ["house","finish","axe","orders"]:
			if not natural(f[key]):
				return false
		if not f.placed is Dictionary or not f.lots is Array or not f.removed is Array or not f.cooldown is Array or not f.stash is Array:
			return false
		if f.cooldown.size()!=3 or f.stash.size()!=4 or f.house>5 or f.axe>3:
			return false
		for value in f.cooldown+f.stash+f.lots+f.removed:
			if not natural(value):
				return false
		for value in f.placed.values():
			if not natural(value) or value>4:
				return false
	var shape := fresh(0)
	if f.has("lots"):
		upgrade(shape)
		if not f.has("stall"):
			shape.beds.resize(56)
		elif not f.has("mill") or f.special>3 or f.stall>1 or f.trophy>1 or (f.trophy and not f.stall) or ((f.stall or f.stall_ready) and f.house!=5) or (f.stall_ready and (f.stall or f.finish or f.mill_ready or f.oven_ready or f.coop_ready)):
			return false
		if not f.has("mill"):
			shape.beds.resize(40)
		elif f.fair>10 or f.oven>1 or f.bread>f.baked or (f.bake and not f.oven) or (f.oven_ready and (f.oven or f.finish or f.coop_ready or f.mill_ready)):
			return false
		elif f.mill>1 or f.flour>f.milled or (f.grind and not f.mill) or (f.mill_ready and (f.finish or f.coop_ready or f.mill)):
			return false
		if not f.has("coop"):
			shape.beds.resize(24)
			shape.seeds.resize(4)
			shape.stock.resize(4)
	for key in fresh(0):
		if not f.has(key):
			return false
		if key in ["beds","seeds","stock","cleared"]:
			if not f[key] is Array or f[key].size()!=shape[key].size():
				return false
		elif not natural(f[key]):
			return false
	for bed in f.beds:
		if not bed is Array or bed.size()!=2 or not (bed[0] is float or bed[0] is int) or not natural(bed[0]+1) or bed[0]>=shape.seeds.size() or not natural(bed[1]):
			return false
	for v in f.seeds+f.stock:
		if not natural(v):
			return false
	for v in f.cleared:
		if not v is bool:
			return false
	return f.water<=10

static func natural(v: Variant) -> bool:
	return (v is float or v is int) and v>=0 and int(v)==v

static func eligible(s: Dictionary) -> bool:
	var f: Dictionary = s.farm
	if s.level==0:
		return f.sold>=3 and s.xp>=3
	if s.level==8:
		return f.house>=4 and f.oven and f.baked>=4 and s.xp>=1355
	if s.level==9:
		return f.lots.size()>=8 and f.special==3 and s.xp>=1930
	if s.level==10:
		return f.house==5 and f.stall and not f.trophy and f.bread>=5 and f.stock[3]>=5 and f.stock[4]>=5
	if s.level==6:
		return f.house>=3 and f.mill and f.milled>=3 and s.xp>=620
	if s.level==7:
		return f.axe==3 and f.lots.size()>=7 and LOGS.all(func(id): return id in f.removed) and s.xp>=935
	if s.level==4:
		return f.house>=2 and f.coop and f.laid>=2 and s.xp>=235
	if s.level==5:
		return f.pickaxe==2 and f.lots.size()>=6 and f.new_orders>=3 and s.xp>=395
	if s.level==2:
		return f.get("house",0)>=1 and f.orders>0 and s.xp>=60
	if s.level==3:
		return f.lots.size()>4 and f.axe==2 and fences(f)>=3 and s.xp>=130
	return s.level==1 and f.carrots>=5 and not false in f.cleared and s.xp>=20

static func regen(s: Dictionary, now: int):
	var f: Dictionary = s.farm
	var cap := 30+3*int(s.level)
	var ticks := maxi(0,floori((now-f.tick)/180.0))
	s.energy = mini(cap,s.energy+ticks)
	f.tick = maxi(f.tick,now) if s.energy==cap else f.tick+ticks*180

# Debug speed: bring every pending wait closer instead of moving the clock, so
# saves never hold future dates. New timed systems (buildings, animals) go here.
static func skip(f: Dictionary, seconds: int):
	if f.has("lots"):
		for timer in ["coop_ready","batch","mill_ready","grind","oven_ready","bake","stall_ready","offer_ready"]:
			if f.get(timer,0):
				f[timer]=maxi(1,int(f[timer])-seconds)
		if f.finish:
			f.finish=maxi(1,int(f.finish)-seconds)
		for i in range(3):
			f.cooldown[i]=maxi(0,int(f.cooldown[i])-seconds)
	for key in ["tick","last"]:
		f[key]=maxi(0,int(f[key])-seconds)
	for bed in f.beds:
		if bed[1]>0:
			bed[1]=maxi(1,int(bed[1])-seconds)

# Return an independent candidate. The caller persists it before updating the HUD.
static func apply(s: Dictionary, op: String, index: int, now: int, revision: int) -> Dictionary:
	if s.seed==0 or s.revision!=revision or index<0:
		return {}
	var n := s.duplicate(true)
	if not n.has("farm"):
		n.farm = fresh(now)
	var f: Dictionary = n.farm
	upgrade(f)
	now = maxi(f.last,now)
	f.last = now
	regen(n,now)
	match op:
		"enter":
			pass
		"buy":
			if (index==6 and n.level<6) or (index==5 and n.level<4) or index>=BUY.size() or (index<3 and index>n.level) or n.coins<BUY[index]:
				return {}
			n.coins -= BUY[index]
			if index<3:
				f.seeds[index]+=1
			elif index>=5:
				f.seeds[index-2]+=1
			elif index==3:
				f.wood+=1
			else:
				f.stone+=1
		"sell":
			if index>=5 or f.stock[index]<=0:
				return {}
			n.coins+=f.stock[index]*SELL[index]
			if index==0:
				f.sold+=f.stock[index]
			f.stock[index]=0
		"clear":
			if index>=4 or f.cleared[index] or n.energy<3:
				return {}
			n.energy-=3
			f.cleared[index]=true
			if index<2:
				f.wood+=4
			else:
				f.stone+=3
		"refill":
			if f.water==10:
				return {}
			f.water=10
		"claim":
			if not eligible(n) or index!=n.level:
				return {}
			if index==10:
				f.bread-=5
				f.stock[3]-=5
				f.stock[4]-=5
				f.trophy=1
				n.coins+=500
			else:
				n.coins+=[15,25,35,50,75,100,140,180,240,300][index]
				n.xp+=[7,15,20,25,35,45,60,75,95,120][index]
				n.level+=1
		"special","stall","open_stall","offer","oven","open_oven","bake","bread","sell_bread","fair","mill","open_mill","grind","flour","sell_flour","axe3","coop","open_coop","feed","collect","sell_eggs","pickaxe","build","finish","deliver","axe","land","place0","place1","place2","place3","recover","gather":
			if not develop(n,op,index,now):
				return {}
		_:
			if index>=MAX_BEDS[n.level]:
				return {}
			var bed: Array = f.beds[index]
			var kind := int(bed[0])
			match op:
				"sow0","sow1","sow2","sow3","sow4":
					var crop := int(op.right(1))
					if (crop==4 and n.level<6) or (crop==3 and n.level<4) or kind!=-1 or crop>n.level or f.seeds[crop]<=0:
						return {}
					f.seeds[crop]-=1
					bed[0]=crop
				"water":
					if kind<0 or bed[1]!=0 or f.water<=0:
						return {}
					f.water-=1
					bed[1]=now+TIME[kind]
				"pick":
					if kind<0 or bed[1]==0 or bed[1]>now:
						return {}
					f.stock[kind]+=1
					n.xp+=[1,2,3,5,8][kind]
					if kind==1:
						f.carrots+=1
					f.beds[index]=[-1,0]
				_:
					return {}
	if n.coins<2 and (f.seeds+f.stock).all(func(q): return q==0) and f.beds.all(func(b): return b[0]==-1):
		f.seeds[0]=3
	n.revision+=1
	n.operations.append("farm_%d"%n.revision)
	return n

