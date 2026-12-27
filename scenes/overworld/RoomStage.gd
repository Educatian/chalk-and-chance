extends RefCounted
## v3 classroom picture: one painted backdrop plus the movable furniture. Presentation only.
## Walls, seats and walkability stay in Overworld.gd and are the same as before.
const Art = preload("res://scripts/Art.gd")
const Crisp = preload("res://scripts/Crisp.gd")
const V3 := "res://assets/v3/"
const T := 32
## Room (0, 0) on the backdrop picture: 200 + 96, 80 + 78.
const ORIGIN := Vector2(296, 158)

static func available() -> bool:
	return ResourceLoader.exists(V3 + "stage/room_us.png")

static func sprite(rel: String, pos: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(V3 + rel)
	s.centered = false
	s.position = pos
	Crisp.on(s)
	return s

static func backdrop(room: Node2D, style: String) -> Sprite2D:
	var s := sprite("stage/room_%s.png" % style, -ORIGIN)
	s.z_index = -19
	room.add_child(s)
	return s

## Soft oval under anything that stands on the floor.
static var _shade: Texture2D = null
static func contact_shadow(w: float, h: float, strength := 0.34) -> Sprite2D:
	if _shade == null:
		var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 32:
				var d := Vector2((x - 15.5) / 15.5, (y - 7.5) / 7.5).length()
				img.set_pixel(x, y, Color(0.13, 0.08, 0.2, clampf((1.0 - d) * 2.2, 0.0, 1.0)))
		_shade = ImageTexture.create_from_image(img)
	var s := Sprite2D.new()
	s.texture = _shade
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.scale = Vector2(w / 32.0, maxf(h, 12.5) / 16.0)
	s.modulate.a = strength
	return s

static func rug(room: Node2D, kind: String, tiles: Rect2i, z := -18) -> void:
	var n := NinePatchRect.new()
	n.texture = Art.tex(V3 + "props/rug_%s.png" % kind)
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for m in ["left", "right", "top", "bottom"]:
		n.set("patch_margin_" + m, 24)
	n.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	n.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	n.position = Vector2(tiles.position * T) + Vector2(2, 2)
	n.size = Vector2(tiles.size * T) - Vector2(4, 4)
	n.z_index = z
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_child(n)

## A y-sorted prop that belongs to a tile row (same draw layer as people).
static func prop(room: Node2D, rel: String, pos: Vector2, row: Vector2i, shadow := Vector2.ZERO) -> Node2D:
	var h := Node2D.new()
	h.position = Vector2(row * T)
	h.z_index = 1
	var s := sprite(rel, pos - h.position)
	if shadow != Vector2.ZERO:
		var sh := contact_shadow(shadow.x, shadow.y)
		sh.position = s.position + Vector2(s.texture.get_width() / 2.0 + 2, s.texture.get_height() - 3)
		h.add_child(sh)
	h.add_child(s)
	room.add_child(h)
	return h

static func desk(style: String, tile: Vector2i) -> Node2D:
	var n := Node2D.new()
	var sh := contact_shadow(44, 16, 0.4)
	sh.position = Vector2(18, 31)
	n.add_child(sh)
	n.add_child(sprite("props/desk_%s_%d.png" % [style, absi(tile.x * 3 + tile.y * 5) % 4], Vector2(-2, 1)))
	return n

## Seat furniture and dressing. Same rules as the v2 dressing: nothing here blocks a tile,
## and the reading corner is skipped wherever a layout puts a seat nearby.
static func dress(room: Node2D, style: String, seats: Array, occupied: Dictionary, walls: Dictionary) -> void:
	rug(room, "teal", Rect2i(9, 1, 6, 2))
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-1, -1)
	for s in seats:
		lo = Vector2i(mini(lo.x, s.x), mini(lo.y, s.y))
		hi = Vector2i(maxi(hi.x, s.x), maxi(hi.y, s.y))
	var inner := Rect2i(lo + Vector2i.ONE, hi - lo - Vector2i.ONE)
	if inner.size.x >= 3 and inner.size.y >= 2:
		var free := true
		for s in seats:
			free = free and not inner.has_point(s)
		if free:
			rug(room, "gold" if style == "us" else "plum", inner)
	var i := 0
	for s in seats:
		i += 1
		if not occupied.has(s):
			prop(room, "props/chair_%s.png" % style, Vector2(s.x * T + 3, s.y * T - 14), s)
		elif i % 2 == 0:
			prop(room, "props/backpack_%d.png" % (i % 6), Vector2(s.x * T + T + 2, s.y * T + 11), s, Vector2(22, 9))
	var corner := Rect2i(18, 9, 4, 2)
	var corner_free := true
	for s in seats:
		corner_free = corner_free and not corner.grow(1).has_point(s)
	if corner_free:
		rug(room, "plum" if style == "us" else "teal", corner)
		var k := 0
		for t in [Vector2(18.3, 9.35), Vector2(19.6, 10.1), Vector2(20.8, 9.45)]:
			prop(room, "props/cushion_%d.png" % k, t * T, Vector2i(t), Vector2(36, 12))
			k += 1
	for t in [Vector2i(1, 1), Vector2i(22, 1)]:
		if not seats.has(t) and not walls.has(t):
			prop(room, "props/floor_plant.png", Vector2(t.x * T - 2, t.y * T - 30), t, Vector2(30, 12))
	for k2 in range(4):
		var h := absi(hash(Vector2i(k2 * 7 + 3, k2 * 5 + 1)))
		var t2 := Vector2i(2 + h % 20, 3 + (h / 7) % 8)
		if not walls.has(t2) and not seats.has(t2):
			var p := sprite("props/paper.png", Vector2(t2.x * T + 6 + h % 12, t2.y * T + 8 + h % 10))
			p.z_index = -17
			room.add_child(p)
