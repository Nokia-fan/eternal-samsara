extends SceneTree
## 游戏用的属性纹章图集。按 Enums.Element 排列，保留原卡银圈及圈内的原始像素。
## 从项目根运行 godot --headless --path . -s tools/import_duel_marks.gd。
## 导出的 Web 包只需这张小图集，无须把七张完整卡图常驻在内存里。

const OUTPUT := "res://assets/duel/attributes.webp"
const CELL := 96
# 卡号、原图宽度（高 735）、银圈中心、银圈外半径。卡面扫描留边不一致。
const MARKS := [
	["M1-03", 521, Vector2(47.5, 675.0), 41.5], # 火
	["M1-23", 525, Vector2(43.5, 684.5), 42.5], # 水
	["M1-61", 521, Vector2(44.0, 681.5), 42.0], # 风
	["M1-42", 525, Vector2(42.5, 686.0), 41.5], # 地
	["M1-80", 535, Vector2(55.0, 681.0), 41.5], # 光
	["M1-86", 535, Vector2(55.5, 678.0), 42.0], # 暗
	["M8-97", 528, Vector2(66.0, 657.5), 38.5], # 无
]

func _init() -> void:
	var sheet := Image.create_empty(CELL * MARKS.size(), CELL, false, Image.FORMAT_RGBA8)
	for index in MARKS.size():
		var mark: Array = MARKS[index]
		var raw := Image.new()
		var bytes := FileAccess.get_file_as_bytes("res://assets/prints/webp/%s.webp" % mark[0])
		if raw.load_webp_from_buffer(bytes) != OK or raw.get_size() != Vector2i(mark[1],735):
			push_error("%s 卡图尺寸已变，请重新核对银圈坐标" % mark[0])
			quit(1)
			return
		var center: Vector2 = mark[2]
		var radius: float = mark[3]
		var start := Vector2i(center.floor()) - Vector2i.ONE * (CELL >> 1)
		for y in CELL:
			for x in CELL:
				var src := start + Vector2i(x,y)
				var distance := (Vector2(src) + Vector2(0.5,0.5)).distance_to(center)
				if distance >= radius + 0.5:
					continue
				var color := raw.get_pixelv(src)
				color.a *= clampf(radius + 0.5 - distance,0,1)
				sheet.set_pixel(index*CELL+x,y,color)
	var error := sheet.save_webp(OUTPUT,false)
	if error == OK:
		print("Imported ",MARKS.size()," marks into ",OUTPUT)
	quit(error)
