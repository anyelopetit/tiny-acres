extends SceneTree

# Empaqueta los mismos recursos de la bienvenida en un icono opaco.
func _initialize():
	var sky := preload("res://assets/welcome/valley.png").get_image()
	var logo := preload("res://assets/branding/logo.png").get_image()
	var side := roundi(sky.get_height() * 0.59)
	var icon := sky.get_region(Rect2i((sky.get_width()-side)/2,0,side,side))
	icon.convert(Image.FORMAT_RGBA8)
	icon.resize(1024,1024,Image.INTERPOLATE_LANCZOS)
	logo.convert(Image.FORMAT_RGBA8)
	logo = logo.get_region(logo.get_used_rect())
	var scale_factor := 986.0 / maxi(logo.get_width(),logo.get_height())
	logo.resize(roundi(logo.get_width()*scale_factor),roundi(logo.get_height()*scale_factor),Image.INTERPOLATE_LANCZOS)
	icon.blend_rect(logo,Rect2i(Vector2i.ZERO,logo.get_size()),(icon.get_size()-logo.get_size())/2)
	icon.convert(Image.FORMAT_RGB8)
	var result := icon.save_png("res://assets/branding/app_icon.png")
	quit(result)
