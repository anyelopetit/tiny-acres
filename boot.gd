extends "res://main.gd"
const Welcome=preload("res://welcome.gd")
var entry
var guest_save
var profile:="guest"

func _ready():
	super()
	guest_save=campaign_save
	if not state.is_empty(): show_entry()

func show_entry():
	menu.hide()
	entry=Welcome.new()
	entry.seen=guest_save.exists() or state.seed!=0
	entry.selected.connect(access)
	add_child(entry)

func access(provider:String):
	if provider!="guest":
		entry.login("Acceso aún sin configurar. Puedes jugar como invitado.")
		return
	enter("guest")

func enter(account:String):
	profile=account
	campaign_save=guest_save if account=="guest" else CoreSave.new(disk.prefix+"_"+account+".json")
	remove_child(entry)
	entry.queue_free()
	entry=null
	home()
	menu.show()
	if not campaign_save.exists() and state.seed==0:
		open_campaign()

func home():
	super()
	menu.get_child(0).custom_minimum_size.y=105
	button("Cambiar cuenta",show_entry)
