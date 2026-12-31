extends SceneTree

const Game = preload("res://game.gd")
const Store = preload("res://store.gd")

func _initialize():
	run.call_deferred()

func run():
	var path := "user://test_%s_" % Time.get_ticks_usec()
	var disk = Store.new(path)
	var first := Game.change(disk.restore(), "start", "seed", 42)
	assert(disk.save(first))
	assert(Game.change(first, "start", "volume", 30).is_empty())
	assert(Game.change(first, "different", "seed", 99).is_empty())
	var second := Game.change(first, "mute", "volume", 0)
	assert(disk.save(second))
	assert(disk.restore().volume == 0)
	var broken := FileAccess.open(path + "1", FileAccess.WRITE)
	broken.store_string("interrupted")
	broken.close()
	assert(disk.restore().seed == 42 and disk.recovered)
	assert(disk.read_slot(0).revision == 1)
	assert(disk.save(second))
	assert(disk.read_slot(0).revision == 1)
	var scene = load("res://main.tscn").instantiate()
	scene.disk = Store.new(path + "ui")
	root.add_child(scene)
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/tiny-acres-home.png")
	assert(press(scene, "Continuar", false) == 0)
	press(scene, "Nueva partida")
	var farm = scene.campaign_save.read().state.seed
	scene.get_child(-1).leave()
	assert(scene.campaign_save.exists())
	scene.home()
	assert(press(scene, "Continuar", false) == 1)
	scene.settings()
	scene.menu.get_child(3).value = 25
	scene.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(scene.disk.restore().volume == 25)
	scene.toggle("reduced")
	scene.toggle("vibration")
	scene.home()
	press(scene, "Continuar")
	var saved = Store.new(path + "ui").restore()
	assert(scene.campaign_save.read().state.seed == farm and saved.volume == 25 and saved.reduced and not saved.vibration)
	print("PASS: save, recovery, duplicate operations, menu, settings and resume")
	quit()

func press(scene, caption: String, emit := true) -> int:
	var found: Array = scene.menu.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with(caption))
	if emit:
		found[0].pressed.emit()
	return found.size()
