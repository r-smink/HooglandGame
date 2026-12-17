extends SceneTree
## Renders the coat of arms of Hoogland to the icon and splash images.
## Usage: godot --headless -s build_branding.gd -- <svg> <output folder>

const ICON_SIZES: Array[int] = [16, 32, 48, 64, 128, 256]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var svg := FileAccess.get_file_as_bytes(args[0])
	var image := Image.new()
	if image.load_svg_from_buffer(svg, 2.0) != OK:
		push_error("SVG could not be read")
		quit(1)
		return
	image = image.get_region(image.get_used_rect())
	var out := args[1]
	_fit(image, Vector2i(512, 512), 0.96).save_png(out.path_join("icon.png"))
	_fit(image, Vector2i(640, 900), 1.0).save_png(out.path_join("coat_of_arms.png"))
	_save_ico(image, out.path_join("icon.ico"))
	quit()


## Centers the image on a transparent canvas, keeping its proportions.
func _fit(image: Image, size: Vector2i, share: float) -> Image:
	var factor := minf(float(size.x) / image.get_width(), float(size.y) / image.get_height()) * share
	var scaled: Image = image.duplicate()
	scaled.resize(maxi(roundi(image.get_width() * factor), 1), maxi(roundi(image.get_height() * factor), 1), Image.INTERPOLATE_LANCZOS)
	var canvas := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	scaled.convert(Image.FORMAT_RGBA8)
	canvas.blit_rect(scaled, Rect2i(Vector2i.ZERO, scaled.get_size()), (size - scaled.get_size()) / 2)
	return canvas


func _save_ico(image: Image, path: String) -> void:
	var pictures: Array[PackedByteArray] = []
	for size in ICON_SIZES:
		pictures.append(_fit(image, Vector2i(size, size), 1.0).save_png_to_buffer())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_16(0)
	file.store_16(1)
	file.store_16(ICON_SIZES.size())
	var offset := 6 + 16 * ICON_SIZES.size()
	for i in ICON_SIZES.size():
		file.store_8(ICON_SIZES[i] % 256)
		file.store_8(ICON_SIZES[i] % 256)
		file.store_16(0)
		file.store_16(1)
		file.store_16(32)
		file.store_32(pictures[i].size())
		file.store_32(offset)
		offset += pictures[i].size()
	for picture in pictures:
		file.store_buffer(picture)
