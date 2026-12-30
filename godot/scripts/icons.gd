class_name Icons
extends RefCounted
## Finds the picture for anything in the game by its name.


static func of(item: String) -> Texture2D:
	return load("res://assets/icons/%s.svg" % item.to_lower().replace(" ", "_").replace("-", "_"))


static func rect(item: String, size: float) -> TextureRect:
	var node := TextureRect.new()
	node.custom_minimum_size = Vector2(size, size)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item:
		node.texture = of(item)
	return node
