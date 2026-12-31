extends "res://main.gd"
const Welcome=preload("res://welcome.gd")
var auth:=preload("res://auth.gd").new()
var entry
var guest_save
var profile:="guest"

func _ready():
	super()
	guest_save=campaign_save
	add_child(auth)
	auth.authenticated.connect(enter)
	auth.failed.connect(access_error)
	if not state.is_empty(): show_entry()

func show_entry():
	menu.hide()
	entry=Welcome.new()
	entry.seen=guest_save.exists() or state.seed!=0
	entry.selected.connect(access)
	entry.verify.connect(auth.redeem)
	entry.cancelled.connect(func():
		auth.cancel()
		entry.login()
	)
	add_child(entry)

func access(provider:String):
	if provider!="guest":
		if auth.start(provider): entry.pairing()
		return
	enter("guest")

func access_error(note:String):
	if entry.page=="pairing" and not auth.verifier.is_empty():
		entry.warning.text=note
	else:
		entry.login(note)

func enter(account:String):
	profile=account
	campaign_save=guest_save if account=="guest" else CoreSave.new(disk.prefix+"_"+account+".json")
	remove_child(entry)
	entry.queue_free()
	entry=null
	home()
	menu.show()
	if not campaign_save.exists() and (state.seed==0 or account!="guest"):
		open_campaign()

func has_old()->bool:
	return super() and profile=="guest"

func home():
	super()
	tile("Cuenta",12,show_entry)

func open_campaign():
	var fresh:bool=not campaign_save.exists()
	super()
	if menu.visible: return
	var farm=get_child(-1)
	var marker:String=campaign_save.path+".tutorial"
	if fresh:
		var flag:=FileAccess.open(marker,FileAccess.WRITE)
		if flag: flag.store_string("active-"+str(farm.game.s.seed))
	if farm.game.s.level!=0 or not FileAccess.file_exists(marker) or FileAccess.get_file_as_string(marker)!="active-"+str(farm.game.s.seed): return
	var guide=preload("res://tutorial.gd").new()
	guide.marker=marker
	guide.farm=farm
	farm.add_child(guide)
	guide.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw():
	# Detrás de la finca solo hay prado, nunca la ilustración de la bienvenida.
	if not menu.visible and entry==null:
		draw_rect(Rect2(Vector2.ZERO,size),Color("a4ce51"))
		return
	var extent:=Vector2(960,540)*maxf(size.x/960.0,size.y/540.0)
	draw_texture_rect(Welcome.Valley,Rect2((size-extent)*0.5,extent),false)
