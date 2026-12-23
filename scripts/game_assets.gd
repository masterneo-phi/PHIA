class_name GameAssets
extends RefCounted
## PHIA側の資材アダプタ。NeoPHIの確認ウインドウが使う
## chip/items/chara の入口だけを、PHIAの実ファイル探索へつなぐ。
## 既存BMPは読み取るだけで改変しない。

var philly_roots: Array = []
var graphic_finder: Callable
var image_loader: Callable
var _texture_cache: Dictionary = {}


func _texture_for(name: String) -> Variant:
	if name.is_empty() or not graphic_finder.is_valid():
		return null
	var path := String(graphic_finder.call(name))
	if path.is_empty():
		return null
	if _texture_cache.has(path):
		return _texture_cache[path]
	var img: Image = null
	if image_loader.is_valid():
		img = image_loader.call(path) as Image
	if img == null or img.is_empty():
		return null
	var tex := ImageTexture.create_from_image(img)
	_texture_cache[path] = tex
	return tex


func chip(mapset: String) -> Variant:
	return _texture_for(mapset)


func items() -> Variant:
	return _texture_for("Items")


func chara(chara_name: String, gra: String, _code: int) -> Variant:
	var tex: Variant = _texture_for(gra)
	if tex == null and gra != chara_name:
		tex = _texture_for(chara_name)
	return tex


func clear_cache() -> void:
	_texture_cache.clear()
