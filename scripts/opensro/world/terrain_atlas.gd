extends RefCounted
## Bilinear blending of the four authored terrain tiles at each native cell.

static func _mask(horizontal: bool) -> Image:
	var img := Image.create(16,16,false,Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var a := float(x if horizontal else y) / 15.0
			img.set_pixel(x,y,Color(1,1,1,a))
	return img

static func _patch(word: int, gx: int, gz: int, tiles: Dictionary, cache: Dictionary) -> Image:
	var id := word & 1023
	if not tiles.has(id): return null
	var scale: float = [1.0,0.5,0.25,2.0,4.0,1.0,1.0,1.0][(word >> 13) & 7]
	var period := int(64.0 / scale)
	var key := "%d:%d" % [id,period]
	if not cache.has(key):
		var image := OpenSROAssets.decode_texture(OpenSROAssets.read_bytes(tiles[id]))
		if image == null: return null
		image.convert(Image.FORMAT_RGBA8)
		image.resize(period,period,Image.INTERPOLATE_BILINEAR)
		cache[key] = image
	var src: Image = cache[key]
	return src.get_region(Rect2i((gx*16)%period,(gz*16)%period,16,16))

static func build(bundle: Dictionary) -> Texture2D:
	var tiles: Dictionary = {}
	for row: Dictionary in bundle.get("terrainTextures",{}).get("tileCatalog",{}).get("referencedTiles",[]):
		tiles[int(row.textureId)] = str(row.imagePublicPath)
	var cache: Dictionary = {}
	var result := Image.create(1536,1536,false,Image.FORMAT_RGBA8)
	var horizontal := _mask(true)
	var vertical := _mask(false)
	var rect := Rect2i(0,0,16,16)
	for block: Dictionary in bundle.get("terrain",{}).get("blocks",[]):
		var words: Array = block.get("textureData",[])
		if words.size() < 289: continue
		for z in 16:
			for x in 16:
				var gx := int(block.blockX)*16+x
				var gz := int(block.blockZ)*16+z
				var i := z*17+x
				var a := _patch(int(words[i]),gx,gz,tiles,cache)
				var b := _patch(int(words[i+1]),gx,gz,tiles,cache)
				var c := _patch(int(words[i+17]),gx,gz,tiles,cache)
				var d := _patch(int(words[i+18]),gx,gz,tiles,cache)
				if a == null or b == null or c == null or d == null: continue
				a.blend_rect_mask(b,horizontal,rect,Vector2i.ZERO)
				c.blend_rect_mask(d,horizontal,rect,Vector2i.ZERO)
				a.blend_rect_mask(c,vertical,rect,Vector2i.ZERO)
				result.blit_rect(a,rect,Vector2i(gx*16,gz*16))
	return ImageTexture.create_from_image(result)
