extends RefCounted
## Draws pixel art evenly at any window size. One shared material keeps everything in one
## batch; a node that needs its own flash gets a private copy from own().
const SHADER := preload("res://shaders/crisp_pixel.gdshader")
static var _mat: ShaderMaterial = null

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	return _mat

static func on(n: CanvasItem) -> CanvasItem:
	n.material = mat()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return n

static func own(n: CanvasItem) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	n.material = m
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return m
