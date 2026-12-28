class_name CardDatabase
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const DIY_SERIES := "DIY"
const DIY_TITLE := "三国 DIY"
const DIY_CREDIT := "非官方 DIY · 作者 王小刚教了一个神"

static var _registry: Dictionary = {}
static var _catalog_registry: Dictionary = {}
static var _catalog_series_order: Array[String] = []
static var _catalog_by_series: Dictionary = {}
static var _archive_tex_cache: Dictionary = {}

static func initialize() -> void:
	if not _registry.is_empty():
		return
	
	_load_prints()
	_load_diy()
	_load_catalog()
	# 1. 鬼莲见习战士 萨卡
	register_card(_create_card(
		"EL-G1-BS-001",
		"鬼莲见习战士 萨卡",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.FIRE,
		2,
		{ Enums.Element.FIRE: 1 },
		3,
		2,
		"【攻击时】若对手防守区没有战魂，本次攻击伤害+1点。",
		"“怀着拯救世界的愿望，帅到掉渣的救世勇者在此登场！”",
		"SR",
		["人类", "反抗军", "鬼莲小队"]
	))
	
	# 2. 死神 · 乌玛 (具备【长距狙击】)
	var uma_card := _create_card(
		"EL-G1-BS-002",
		"死神 · 乌玛",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.DARK,
		3,
		{ Enums.Element.DARK: 2 },
		4,
		1,
		"【长距狙击】在攻击区发起攻击时，可直接选择敌方攻击区的战魂为攻击目标。",
		"“冷静寡言的狙击手。若在战场上听到他的叹息，死神便已站在你的身后。”",
		"R",
		["人类", "反抗军", "狙击手"]
	)
	uma_card.has_sniper = true
	register_card(uma_card)
	
	# 3. 鬼王 · 钢多
	register_card(_create_card(
		"EL-G1-BS-003",
		"鬼王 · 钢多",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.EARTH,
		4,
		{ Enums.Element.EARTH: 2 },
		3,
		5,
		"【铁壁护卫】放置在防守区时，己方所有战魂受到的反击伤害-1点。",
		"“唏嘘的须根和强而有力的臂弯，鬼莲小队的定海神针！”",
		"R",
		["人类", "反抗军", "鬼莲队长"]
	))
	
	# 4. 异端学者 · 伊娃
	register_card(_create_card(
		"EL-G1-BS-004",
		"异端学者 · 伊娃",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.WATER,
		2,
		{ Enums.Element.WATER: 1 },
		1,
		3,
		"【遗迹解读】翻开己方牌库顶 3 张牌，可将 1 张载具或魔法加入手牌。",
		"“通晓上古失落碑文的学者，发掘出失落文明的恐怖遗产。”",
		"U",
		["学者", "反抗军"]
	))
	
	# 5. 燧族灼刃刀客 蒙·轰巴 (具备【烈刃穿透】)
	var hongba_card := _create_card(
		"EL-G1-BS-005",
		"燧族灼刃刀客 蒙·轰巴",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.FIRE,
		2,
		{ Enums.Element.FIRE: 1 },
		3,
		1,
		"【烈刃穿透】消灭防守区战魂时，溢出的攻击力直接扣除敌方玩家生命点数。",
		"“双刀翻飞如红莲绽放，燧族最凶暴的突击锋刃。”",
		"C",
		["燧族", "战士"]
	)
	hongba_card.has_piercing = true
	register_card(hongba_card)
	
	# 6. 燧族爆锤力士 查查
	register_card(_create_card(
		"EL-G1-BS-006",
		"燧族爆锤力士 查查",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.EARTH,
		3,
		{ Enums.Element.EARTH: 1 },
		2,
		4,
		"【岩肤震地】放置在防守区时，敌方攻击区单位每回合第一次攻击必须以本卡为目标。",
		"“宛如磐石般结实的力士，一锤之下连城墙也会呻吟。”",
		"C",
		["燧族", "盾卫"]
	))
	
	# 7. 圣骸 · 亚火
	register_card(_create_card(
		"EL-G1-VH-010",
		"圣骸 · 亚火",
		Enums.CardType.VEHICLE,
		Enums.Element.DARK,
		4,
		{ Enums.Element.DARK: 2 },
		5,
		3,
		"【幻光之翼】处于攻击区且未被破坏时，对手无法将本卡作为攻击目标。",
		"“静止于战场阴影中的黑色猎犬，展翼时光线在其机体表面隐没。”",
		"SR",
		["上古圣骸", "狙击机甲"]
	))
	
	# 8. 圣骸 · 不破
	register_card(_create_card(
		"EL-G1-VH-011",
		"圣骸 · 不破",
		Enums.CardType.VEHICLE,
		Enums.Element.EARTH,
		5,
		{ Enums.Element.EARTH: 3 },
		4,
		7,
		"【绝不动摇】放置在防守区时免疫一切非战斗魔法直接破坏。",
		"“上古遗迹中出土的最强动力要塞，即使万丈雷霆加身亦无法撼动。”",
		"SR",
		["上古圣骸", "重攻城机甲"]
	))
	
	# 9. 拂晓之星 · 路希菲尔德
	register_card(_create_card(
		"EL-G1-BS-020",
		"拂晓之星 · 路希菲尔德",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.LIGHT,
		6,
		{ Enums.Element.LIGHT: 3 },
		6,
		6,
		"【灵质狂涌】己方全体战魂恢复全部 DP，获得一次免死保护。",
		"“象征纯洁与神圣秩序的天使长，无尽的灵质体为其披上永不陨落的耀金长袍。”",
		"UR",
		["天使", "九大天使长"]
	))
	
	# 10. 见习神眷 · 菲尼斯
	register_card(_create_card(
		"EL-G1-BS-021",
		"见习神眷 · 菲尼斯",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.LIGHT,
		3,
		{ Enums.Element.LIGHT: 1 },
		3,
		3,
		"【神键解放】选定己方 1 只防守区战魂，使其本回合 DP +2。",
		"“曾经与萨卡背靠背作战的挚友，如今却在白银铠甲与严苛神权中迷茫前行。”",
		"R",
		["人类", "神眷骑士"]
	))
	
	# 11. 圣童 · 宙 (场上唯一，官方卡名：圣童·宙)
	var zhou_card := _create_card(
		"EL-G1-BS-022",
		"圣童 · 宙",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.LIGHT,
		5,
		{ Enums.Element.LIGHT: 2 },
		2,
		7,
		"【场上唯一】【因果改道】只要本卡在防守区，敌方不可越过防守区造成任何效果直伤。",
		"“七岁之躯，万世之智。静坐在圣城顶端，俯瞰着整条泛滥改道的命运之河。”",
		"UR",
		["人类", "命运逆行者"]
	)
	zhou_card.is_unique_on_field = true
	register_card(zhou_card)
	
	# 12. 怒帝 · 李玄飞 (场上唯一，官方卡名：怒帝·李玄飞)
	var xuanfei_card := _create_card(
		"EL-G1-BS-030",
		"怒帝 · 李玄飞",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.FIRE,
		6,
		{ Enums.Element.FIRE: 4 },
		8,
		5,
		"【场上唯一】【霸道征伐】每回合可进行 2 次攻击。",
		"“以战为粮，以骨为王座。凡永恒之轮所定之命，朕必亲自踏碎之！”",
		"UR",
		["人类", "命运逆行者", "坏灭帝王"]
	)
	xuanfei_card.is_unique_on_field = true
	xuanfei_card.max_attacks_per_turn = 2
	register_card(xuanfei_card)
	
	# 13. 坏灭狂暴撕裂者 (具备【闪现】)
	var ripper_card := _create_card(
		"EL-G1-BS-031",
		"坏灭狂暴撕裂者",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.DARK,
		3,
		{ Enums.Element.DARK: 1 },
		4,
		2,
		"【闪现】【自残嗜血】登场时对己方玩家造成 1 点伤害，本卡 AP 永久 +2。",
		"“坏灭军团中最狂暴的敢死斥候，剧痛只会让他们笑得更加狰狞。”",
		"C",
		["坏灭战士"]
	)
	ripper_card.has_flash = true
	register_card(ripper_card)
	
	# 14. 女武神 · 奥尔露恩 (具备【进击】)
	var valkyrie_card := _create_card(
		"EL-G1-BS-040",
		"女武神 · 奥尔露恩",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.WIND,
		3,
		{ Enums.Element.WIND: 2 },
		3,
		3,
		"【进击】【疾风突进】置于防守区时亦可主动发起攻击；登场回合可直接发动攻击。",
		"“乘风而来的瓦尔基里，利刃闪过之处，敌人的阵线已被撕裂。”",
		"R",
		["英灵", "女武神"]
	)
	valkyrie_card.has_advance = true
	register_card(valkyrie_card)
	
	# 15. 女武神 · 萝塔 (防守区寒霜结界)
	var rota_card := _create_card(
		"EL-G1-BS-041",
		"女武神 · 萝塔",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.WATER,
		4,
		{ Enums.Element.WATER: 2 },
		3,
		4,
		"【寒霜守护】只要本卡处于防守区，敌方战魂攻击本卡结算后，该战魂下回合不能发起攻击。",
		"“带给战场暴风雪与冰封的使者，让最狂热的战意归于永恒的严寒。”",
		"R",
		["英灵", "女武神"]
	)
	register_card(rota_card)
	
	# 16. 徘徊之菲朵拉 (具备【场上唯一】与【护盾 1】)
	var fedora_card := _create_card(
		"EL-G1-BS-042",
		"徘徊之菲朵拉",
		Enums.CardType.BATTLE_SPIRIT,
		Enums.Element.NEUTRAL,
		5,
		{},
		1,
		8,
		"【场上唯一】【护盾 1】【因果错位】每次受创减免 1 点伤害；受到伤害时 50% 概率将伤害全额反弹给攻击者。",
		"“不属于任何时空的徘徊者，她的脚步声能扰乱因果律的琴弦。”",
		"UR",
		["异界旅人", "命运逆行者"]
	)
	fedora_card.is_unique_on_field = true
	fedora_card.shield_value = 1
	register_card(fedora_card)
	
	# 17. 战术魔法：【逆转之拳】
	register_card(_create_card(
		"EL-G1-SP-001",
		"逆转之拳",
		Enums.CardType.SPELL,
		Enums.Element.FIRE,
		2,
		{ Enums.Element.FIRE: 1 },
		0,
		0,
		"【狂暴增幅】选定己方攻击区 1 只战魂，直到本回合结束其 AP +3。",
		"“只要还没倒下，拳头就绝不会认输！”",
		"U",
		["战技", "魔法"]
	))
	
	# 18. 战术魔法：【命运泛滥】
	register_card(_create_card(
		"EL-G1-SP-002",
		"命运泛滥",
		Enums.CardType.SPELL,
		Enums.Element.WATER,
		3,
		{ Enums.Element.WATER: 2 },
		0,
		0,
		"【时空逆流】双方各抽取 2 张卡牌。",
		"“改道的命运之河冲垮了一切既定轨道。”",
		"R",
		["秘术", "魔法"],
		[{ "trigger": "ON_PLAY", "op": "DRAW_CARD", "value": 2 }]
	))
	
	# 19. 魔法卡：【圣光裁决】
	register_card(_create_card(
		"EL-G1-SP-040",
		"圣光裁决",
		Enums.CardType.SPELL,
		Enums.Element.LIGHT,
		3,
		{ Enums.Element.LIGHT: 2 },
		0,
		0,
		"【神圣扫荡】打出时，对敌方防守区全体战魂造成 3 点神圣伤害。",
		"“天界长枪贯穿云霄，一切阻挡秩序之障壁皆化为灰烬。”",
		"R",
		["神圣", "魔法"],
		[{ "trigger": "ON_PLAY", "op": "DAMAGE_ALL_DEFENDERS", "value": 3 }]
	))
	
	# 20. 魔法卡：【治愈灵泉】
	register_card(_create_card(
		"EL-G1-SP-041",
		"治愈灵泉",
		Enums.CardType.SPELL,
		Enums.Element.WATER,
		2,
		{ Enums.Element.WATER: 1 },
		0,
		0,
		"【生命滋养】打出时，回复己方玩家 5 点生命值。",
		"“映界深处永不干涸的甘霖，抚平战士们的一切伤痛。”",
		"C",
		["秘术", "魔法"],
		[{ "trigger": "ON_PLAY", "op": "HEAL_PLAYER", "target": "OWNER_PLAYER", "value": 5 }]
	))
	
	# 21. 持续魔法：【真理太阳】
	register_card(_create_card(
		"EL-G1-CSP-010",
		"真理太阳",
		Enums.CardType.CONTINUOUS_SPELL,
		Enums.Element.LIGHT,
		3,
		{ Enums.Element.LIGHT: 2 },
		0,
		0,
		"【持续魔法】入驻魔法区。己方防守区所有战魂 DP +1；己方回合结束时，若己方防守区满 3 个单位，己方玩家生命值 +1 点。",
		"“圣域上空的纯白人造太阳，日夜播撒着神权的加护。”",
		"R",
		["神圣", "持续魔法"]
	))
	
	# 22. 持续魔法：【攻击封印】
	register_card(_create_card(
		"EL-G1-CSP-011",
		"攻击封印",
		Enums.CardType.CONTINUOUS_SPELL,
		Enums.Element.DARK,
		2,
		{ Enums.Element.DARK: 1 },
		0,
		0,
		"【持续魔法】入驻魔法区。选定敌方攻击区 1 个槽位，只要本卡在场，该槽位上的战魂每回合攻击需额外满足其属性法力 +1。",
		"“紫黑色的符咒紧紧锁住刀刃，让战意化为沉重的铁锈。”",
		"U",
		["诅咒", "持续魔法"]
	))
	
	# 23. 战场阵型：【鬼莲突刺阵】(属于额外卡组)
	var formation_card := _create_card(
		"EL-G1-FM-001",
		"鬼莲突刺阵",
		Enums.CardType.FORMATION,
		Enums.Element.FIRE,
		2,
		{ Enums.Element.FIRE: 1 },
		0,
		0,
		"【额外卡组】【破阵突刺】将己方防守区 1 只战魂调换至攻击区，本回合 AP +1。",
		"“防线瞬间化为尖刀，鬼莲小队招牌的破阵突袭战术。”",
		"U",
		["鬼莲", "阵型"]
	)
	formation_card.is_extra_deck = true
	register_card(formation_card)
	
	# 24. 战场阵型：【铁壁护卫阵】(属于额外卡组)
	var shield_formation := _create_card(
		"EL-G1-FM-002",
		"铁壁护卫阵",
		Enums.CardType.FORMATION,
		Enums.Element.EARTH,
		2,
		{ Enums.Element.EARTH: 1 },
		0,
		0,
		"【额外卡组】【铁壁同盟】选定防守区 2 个相邻槽位，这两个槽位上的单位彼此共享防御力：当其中一只受到致命伤害时，另一只替其分担一半伤害。",
		"“盾盾相扣，如同山峦般横亘于敌人面前。”",
		"U",
		["防御", "阵型"]
	)
	shield_formation.is_extra_deck = true
	register_card(shield_formation)
	
	# 21 - 27: 七大法力石 (属于额外卡组)
	var mana_stones_def: Array = [
		["EL-G1-MS-001", "赤炎法力石", Enums.Element.FIRE],
		["EL-G1-MS-002", "碧波法力石", Enums.Element.WATER],
		["EL-G1-MS-003", "苍岚法力石", Enums.Element.WIND],
		["EL-G1-MS-004", "坚岩法力石", Enums.Element.EARTH],
		["EL-G1-MS-005", "极光法力石", Enums.Element.LIGHT],
		["EL-G1-MS-006", "幽暗法力石", Enums.Element.DARK],
		["EL-G1-MS-007", "虚无法力石", Enums.Element.NEUTRAL]
	]
	for ms in mana_stones_def:
		var stone_card := _create_card(
			ms[0],
			ms[1],
			Enums.CardType.MANA_STONE,
			ms[2],
			0,
			{},
			0,
			0,
			"【额外卡组】【法力共鸣】每回合限 1 次，充能入法力区以提供法力门槛。",
			"“凝聚映界本源力量的灵石。”",
			"C",
			["基础", "法力石"]
		)
		stone_card.is_extra_deck = true
		register_card(stone_card)

	# 实卡通用 6 属性纯法力石（白皮书 206.6：可放入额外卡组，计入额外 25 张上限，不限同名 3 张）
	var print_stones_def: Array = [
		["MS-FIRE", "火属性法力石", Enums.Element.FIRE, "红"],
		["MS-WATER", "水属性法力石", Enums.Element.WATER, "蓝"],
		["MS-WIND", "风属性法力石", Enums.Element.WIND, "绿"],
		["MS-EARTH", "地属性法力石", Enums.Element.EARTH, "黄"],
		["MS-LIGHT", "光属性法力石", Enums.Element.LIGHT, "白"],
		["MS-DARK", "暗属性法力石", Enums.Element.DARK, "紫"],
	]
	for ps in print_stones_def:
		var p_stone := _create_card(
			ps[0],
			ps[1],
			Enums.CardType.MANA_STONE,
			ps[2],
			0,
			{},
			0,
			0,
			"额外构筑\n规则 白皮书 206.6：纯法力石卡可放入额外卡组（计入额外卡组 25 张上限，同名可放入超过3张）。在「额外法力石」规则下，每回合限 1 次可从额外卡组置入法力区提供 1 点%s属性法力（与手牌充灵石共享每回合 1 次）。" % ps[3],
			"“纯粹的映界本源灵石。”",
			"C",
			["法力石", ps[3]]
		)
		p_stone.is_extra_deck = true
		p_stone.unlimited_copies = true
		p_stone.series_code = "MS"
		p_stone.art_source = ""
		p_stone.art_path = "res://assets/ui/stones/%s.png" % ps[0]
		register_card(p_stone)

static func register_card(card: CardData) -> void:
	_registry[card.id] = card

static func get_card(card_id: String) -> CardData:
	initialize()
	if _registry.has(card_id):
		return _registry[card_id]
	return _catalog_registry.get(card_id, null)

static func get_catalog_cards() -> Array:
	initialize()
	return _catalog_registry.values()

static func get_catalog_series() -> Array[String]:
	initialize()
	return _catalog_series_order.duplicate()

static func get_catalog_cards_by_series(series_code: String) -> Array:
	initialize()
	if series_code.is_empty() or series_code == "*":
		return _catalog_registry.values()
	return _catalog_by_series.get(series_code, []).duplicate()

static func get_all_playable_cards() -> Array:
	initialize()
	var result: Array = []
	for card in _registry.values():
		var c: CardData = card as CardData
		if CardData.is_print_id(c.id):
			result.append(c)
	result.append_array(_catalog_registry.values())
	return result

static func canonical_id(card: CardData) -> String:
	if card == null:
		return ""
	return card.reprint_of if not card.reprint_of.is_empty() else card.id

static func diy_credit(card: CardData) -> String:
	return DIY_CREDIT if card and card.series_code == DIY_SERIES else ""

## 同号资料 PDF 实为 SP-37。仅 G1-10 使用对应编号的原始实拍，另一个印号维持其原图。
const NUMBERED_PHOTOS := {"G1-10":"res://data/cards/photos/G1-10.jpg"}

static func numbered_photo(id: String) -> Texture2D:
	if not NUMBERED_PHOTOS.has(id): return null
	if _archive_tex_cache.has(id): return _archive_tex_cache[id]
	var path: String = NUMBERED_PHOTOS[id]
	var texture: Texture2D
	if ResourceLoader.exists(path) and (OS.has_feature("web") or FileAccess.file_exists(path+".import")):
		texture = ResourceLoader.load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var image := Image.new()
		if image.load_jpg_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			texture = ImageTexture.create_from_image(image)
	if texture: _archive_tex_cache[id] = texture
	return texture

static func get_art_texture(card:CardData) -> Texture2D:
	if card == null: return null
	if NUMBERED_PHOTOS.has(card.id): return numbered_photo(card.id)
	if card.art_source == "archive":
		if _archive_tex_cache.has(card.id):
			return _archive_tex_cache[card.id]
		if not OS.has_feature("web") and FileAccess.file_exists("res://archive/%s.webp" % card.id):
			var img := Image.new()
			if img.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://archive/%s.webp" % card.id)) == OK:
				var tex := ImageTexture.create_from_image(img)
				if _archive_tex_cache.size() >= 120:
					_archive_tex_cache.erase(_archive_tex_cache.keys()[0])
				_archive_tex_cache[card.id] = tex
				return tex
		return null
	var candidates:PackedStringArray = [card.art_path]
	if CardData.is_print_id(card.id):
		candidates.append("res://assets/prints/webp/%s.webp" % card.id)
		candidates.append("res://assets/prints/%s.jpg" % card.id)
	else:
		candidates.append("res://assets/cards/%s.png" % card.id)
	for path:String in candidates:
		if path.is_empty() or not ResourceLoader.exists(path): continue
		var resource := ResourceLoader.load(path)
		if resource is Texture2D: return resource
	return null

static func get_all_cards() -> Array:
	initialize()
	return _registry.values()

## 获取仅属于主卡组的卡牌 (过滤掉法力石、阵型卡等额外卡组卡牌)
static func get_main_deck_cards() -> Array:
	initialize()
	var result: Array = []
	for card in _registry.values():
		var c: CardData = card as CardData
		if not c.is_extra_deck and c.card_type != Enums.CardType.MANA_STONE and c.card_type != Enums.CardType.FORMATION:
			result.append(c)
	return result

## 获取属于额外卡组的卡牌
static func get_extra_deck_cards() -> Array:
	initialize()
	var result: Array = []
	for card in _registry.values():
		var c: CardData = card as CardData
		if c.is_extra_deck or c.card_type == Enums.CardType.MANA_STONE or c.card_type == Enums.CardType.FORMATION:
			result.append(c)
	return result

static func _create_card(
	p_id: String,
	p_name: String,
	p_type: Enums.CardType,
	p_elem: Enums.Element,
	p_total_cost: int,
	p_elem_cost: Dictionary,
	p_ap: int,
	p_dp: int,
	p_effect: String,
	p_flavor: String,
	p_rarity: String,
	p_subtypes: Array[String],
	p_effects: Array[Dictionary] = []
) -> CardData:
	var c := CardData.new(p_id, p_name, p_type, p_elem, p_total_cost, p_ap, p_dp)
	c.element_cost = p_elem_cost
	c.effect_text = p_effect
	c.flavor_text = p_flavor
	c.rarity = p_rarity
	c.subtypes = p_subtypes
	c.art_path = "res://assets/cards/" + p_id + ".png"
	c.effects = p_effects
	return c

static func _load_prints() -> void:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/prints.json"))
	rows.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/expansion.json")))
	var lore := {}
	for source in ["flavor_m1","flavor_extra","flavor_prints"]:
		lore.merge(JSON.parse_string(FileAccess.get_file_as_string("res://data/cards/%s.json" % source)))
	for row: Dictionary in rows:
		var c := CardData.new()
		_populate_print_card(c, row, lore.get(row.id, ""))
		var pdf_webp_path := "res://assets/prints/webp/%s.webp" % c.id
		c.art_path = pdf_webp_path if FileAccess.file_exists(pdf_webp_path) else "res://assets/prints/%s.jpg" % c.id
		c.data_status = "verified"
		c.art_source = ""
		register_card(c)
	var shield_pattern := RegEx.new()
	shield_pattern.compile("护盾[（(](\\d+)[）)]")
	var army_pattern := RegEx.new()
	army_pattern.compile("军团[（(](\\d+)[）)]")
	for archive_json: String in ["res://data/cards/g1g2.json", "res://data/cards/m_series.json", "res://data/cards/precons.json", "res://data/cards/classic_and_packs.json", "res://data/cards/s4_s7_gt.json"]:
		if not FileAccess.file_exists(archive_json):
			continue
		var extra_rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(archive_json))
		if not (extra_rows is Array):
			continue
		for row: Dictionary in extra_rows:
			var cid: String = str(row.get("id", ""))
			if cid.is_empty() or _registry.has(cid):
				continue
			var c := CardData.new()
			_populate_print_card(c, row, str(row.get("flavor", "")), shield_pattern, army_pattern)
			c.data_status = str(row.get("data_status", "reviewed"))
			c.art_source = "archive"
			c.has_archive_art = bool(row.get("has_image", false))
			c.reprint_of = str(row.get("reprint_of", ""))
			c.art_path = NUMBERED_PHOTOS.get(cid,"res://archive/%s.webp" % cid if c.has_archive_art else "")
			register_card(c)

static func _load_diy() -> void:
	var path := "res://data/cards/three_kingdoms_diy.json"
	if not FileAccess.file_exists(path):
		return
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not rows is Array:
		return
	for row: Dictionary in rows:
		var c := CardData.new()
		_populate_print_card(c, row, str(row.get("flavor", "")))
		if _registry.has(c.id):
			push_error("DIY 卡号与现有卡库重复：" + c.id)
			continue
		c.series_code = DIY_SERIES
		c.data_status = "diy"
		c.art_path = "res://assets/illustrations/diy_wxg/%s.jpg" % c.id
		# 曹操能把其他魔法结界于自己，战魂本身仍不是结界。
		c.is_enchant = "结界" in c.subtypes
		# 吕布的伤害保护只在进场触发成功后持续至回合结束。
		c.damage_unpreventable = false
		register_card(c)

static func _load_catalog() -> void:
	var path := "res://data/cards/catalog_cards.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Array):
		return
	var seen_series: Dictionary = {}
	var shield_pattern := RegEx.new()
	shield_pattern.compile("护盾[（(](\\d+)[）)]")
	var army_pattern := RegEx.new()
	army_pattern.compile("军团[（(](\\d+)[）)]")
	for row: Dictionary in parsed:
		var cid: String = str(row.get("id", ""))
		if cid.is_empty() or _registry.has(cid):
			continue
		var c := CardData.new()
		_populate_print_card(c, row, str(row.get("flavor", "")), shield_pattern, army_pattern)
		c.series_code = str(row.get("series", cid.get_slice("-", 0)))
		c.data_status = str(row.get("data_status", "reviewed"))
		c.art_source = "archive"
		c.has_archive_art = bool(row.get("has_image", false))
		c.art_path = "res://archive/%s.webp" % cid if c.has_archive_art else ""
		_catalog_registry[cid] = c
		if not seen_series.has(c.series_code):
			seen_series[c.series_code] = true
			_catalog_series_order.append(c.series_code)
			_catalog_by_series[c.series_code] = []
		(_catalog_by_series[c.series_code] as Array).append(c)

static var _rx_ug: RegEx = null
static var _rx_neg: RegEx = null
static var _rx_or: RegEx = null
static var _rx_lim: RegEx = null
static var _rx_mr: RegEx = null
static var _rx_shield: RegEx = null
static var _rx_regen: RegEx = null
static var _rx_copies: RegEx = null
static var _rx_army: RegEx = null
static var _rx_vehicle: RegEx = null
static var _rx_dedicated: RegEx = null

static func _ensure_regexes() -> void:
	if _rx_ug != null:
		return
	_rx_ug = RegEx.new()
	_rx_ug.compile("[『「【]([^』」】]+)[』」】]唯一")
	_rx_neg = RegEx.new()
	_rx_neg.compile("非[『「]([^』」]+)[』」]限定")
	_rx_or = RegEx.new()
	_rx_or.compile("(?:[『「]([^』」]+)[』」]、)?[『「]([^』」]+)[』」]或[『「]([^』」]+)[』」]限定(?:[（(](\\d+)[）)])?")
	_rx_lim = RegEx.new()
	_rx_lim.compile("[『「]([^』」]+)[』」]限定[（(]?(\\d*)[）)]?")
	_rx_mr = RegEx.new()
	_rx_mr.compile("魔法抗性[（(](\\d+)[）)]")
	_rx_shield = RegEx.new()
	_rx_shield.compile("护盾[（(](\\d+)[）)]")
	_rx_regen = RegEx.new()
	_rx_regen.compile("再生[（(](\\d+)[）)]")
	# 只读此卡自身的构筑许可，不把卡组特征配额、备牌限制或「不能」当作豁免。
	_rx_copies = RegEx.new()
	_rx_copies.compile("此卡(?:可以|只能|能)在卡组[中里内]?(?:最多)?放入(?:最多)?(超过[三3]|[一二两三四五六七八九十0-9]+)张")
	_rx_army = RegEx.new()
	_rx_army.compile("军团[（(](\\d+)[）)]")
	_rx_vehicle = RegEx.new()
	_rx_vehicle.compile("(?:[「『]([^」』]+)[」』](?:([和或])[「『]([^」』]+)[」』])?)?载具[（(](\\d+|∞)[）)]")
	_rx_dedicated = RegEx.new()
	_rx_dedicated.compile("[「『]([^」』]+)[」』]专用")

static func _populate_print_card(
	c: CardData,
	row: Dictionary,
	flavor: String,
	shield_pattern: RegEx = null,
	army_pattern: RegEx = null
) -> void:
	_ensure_regexes()
	c.id = str(row.id)
	c.flavor_text = flavor
	c.card_name = str(row.name)
	c.series_code = str(row.get("series", c.id.get_slice("-", 0)))
	c.rarity = c.id
	var type_idx := ["战魂","载具","魔法","持续魔法","阵型"].find(str(row.type))
	c.card_type = (type_idx if type_idx >= 0 else 0) as Enums.CardType
	var elem_str := str(row.get("element", "无"))
	var elem_idx := "火水风地光暗无".find(elem_str if not elem_str.is_empty() else "无")
	c.primary_element = (elem_idx if elem_idx >= 0 else 6) as Enums.Element
	var secondary := str(row.get("secondary_element", ""))
	var emblem := str(row.get("stone_element", ""))
	c.secondary_element = "火水风地光暗".find(secondary) if secondary.length() == 1 else -1
	c.stone_emblem = "火水风地光暗无".find(emblem) if emblem.length() == 1 else -1
	c.has_stone_emblem = bool(row.get("has_stone_emblem",true))
	c.is_extra_deck = bool(row.get("extra", false)) or c.card_type == Enums.CardType.FORMATION
	c.attack_power = int(row.ap if row.get("ap") != null else 0)
	c.defense_power = int(row.dp if row.get("dp") != null else 0)
	c.subtypes.assign(row.get("traits", []))
	# MR-26 卡面及卡文末行均为水晶、魔兽，旧表标签误录了谋士。
	if c.id == "MR-26" and "谋士" in c.subtypes:
		c.subtypes[c.subtypes.find("谋士")] = "水晶"
	var cost_dict: Variant = row.get("cost", {})
	if cost_dict is Dictionary:
		for color: String in cost_dict:
			if str(cost_dict[color]) == "X":
				c.variable_cost = true
				continue
			var amount := int(cost_dict[color])
			c.total_cost += amount
			if color != "无":
				var c_idx := "火水风地光暗无".find(color)
				if c_idx >= 0:
					c.element_cost[c_idx] = amount
	c.effect_text = str(row.get("effect", ""))
	c.deck_trait_restriction = str(row.get("deck_restriction", ""))
	var header := c.effect_text.get_slice("\n", 0)
	if header.left(2) in ["触发","自动","起动","规则","效果"]:
		header = ""
	# 白皮书 924 / 410：额外构筑（含非阵型额外构筑卡）强制归入额外卡组
	c.is_extra_deck = bool(row.get("extra", false)) or c.card_type == Enums.CardType.FORMATION or header.contains("额外构筑")
	# 白皮书 907 / 908 / 909 / 911 / 922 / 925
	c.is_unique_on_field = header.contains("场上唯一")
	c.is_deck_unique = header.contains("卡组唯一")
	c.is_round_unique = header.contains("回合唯一")
	c.is_sanctuary = header.contains("圣域")
	# 这些魔法处理别的结界或带有结界特征，自身不会附着于基础卡。
	var other_attachment := c.id in ["M1-107","G2-177","M2-82","G2-179","FH-91","M4-53"]
	var one_shot_magic := c.id in ["AS-80","S8-45","S9-46","S7-58","WD-92","S9-90","P1-94","QX-90","MR-74","SP-82"]
	c.is_enchant = not other_attachment and (("结界" in c.subtypes) or c.effect_text.contains("结界于"))
	# 405.2。提到结界的乘员、灵石和阵型自身并不因此成为结界魔法。
	if preload("res://core/M23Effects.gd").handles(c):
		c.is_enchant = preload("res://core/M23Effects.gd").is_enchant(c)
	if one_shot_magic:
		c.is_enchant = false
		c.card_type = Enums.CardType.SPELL
	elif c.card_type == Enums.CardType.SPELL and (header.contains("持续") or c.is_enchant):
		c.card_type = Enums.CardType.CONTINUOUS_SPELL
	c.has_ambush = header.contains("埋伏")
	var copies := _rx_copies.search(c.effect_text.replace(" ", ""))
	if copies:
		var amount := copies.get_string(1)
		c.unlimited_copies = amount.begins_with("超过")
		if not c.unlimited_copies:
			c.deck_copy_limit = CardData.parse_count(amount)
	var ug_match := _rx_ug.search(header)
	if ug_match:
		c.unique_group = ug_match.get_string(1).strip_edges()
		c.is_unique_on_field = true
	# M10 的幻典战灵限定单独占一行，不能把后续规则正文中的「限定」当成关键词。
	var restriction := header
	var second_line := c.effect_text.get_slice("\n",1).strip_edges()
	if second_line.contains("幻典战灵") and second_line.ends_with("限定"):
		restriction = second_line
	if c.deck_trait_restriction.is_empty() and restriction.contains("限定"):
		var neg_m := _rx_neg.search(restriction)
		var or_m := _rx_or.search(restriction)
		var lim_m := _rx_lim.search(restriction)
		if neg_m:
			c.deck_trait_restriction = neg_m.get_string(1).strip_edges()
			c.deck_restriction_negated = true
		elif or_m:
			for i in range(1,4):
				var term := or_m.get_string(i).strip_edges()
				if not term.is_empty(): c.deck_restriction_or_traits.append(term)
			c.deck_trait_restriction = "或".join(c.deck_restriction_or_traits)
			if not or_m.get_string(4).is_empty():
				c.deck_restriction_min_count = int(or_m.get_string(4))
		elif lim_m:
			c.deck_trait_restriction = lim_m.get_string(1).strip_edges()
			var min_str := lim_m.get_string(2)
			if not min_str.is_empty():
				c.deck_restriction_min_count = int(min_str)
	c.has_piercing = header.contains("突袭")
	c.has_flash = header.contains("闪现")
	# M1-146 等阵型左栏独立列条件，右栏的瞬间可能单占下一行。
	c.is_instant = header.contains("瞬间") or (c.card_type == Enums.CardType.FORMATION and second_line == "瞬间")
	c.has_advance = header.contains("进击")
	c.has_defense = header.contains("防守")
	c.has_flying = header.contains("飞翔") or header.contains("飞行")
	c.first_strike = header.contains("先攻")
	c.is_devout = header.contains("虔诚")
	var mr_match := _rx_mr.search(header)
	if mr_match:
		c.magic_resist = int(mr_match.get_string(1))
	# 仅接入独立的常驻自动效果，昼夜、费用或回合条件不能当作永久免疫。
	for line: String in c.effect_text.split("\n"):
		if line.strip_edges().replace(" ","").trim_suffix("。") in ["自动此卡免疫对方卡牌效果","自动此卡免疫对方的卡牌效果"]:
			c.immune_to_opponent_effects = true
			break
	c.immune_to_magic_move = c.effect_text.contains("不能被魔法的效果移动")
	var sp := shield_pattern if shield_pattern != null else _rx_shield
	var shield_match := sp.search(header)
	if shield_match:
		c.shield_value = int(shield_match.get_string(1))
	var reg_match := _rx_regen.search(header)
	if reg_match:
		c.regeneration_value = int(reg_match.get_string(1))
	var ap := army_pattern if army_pattern != null else _rx_army
	var army_match := ap.search(header)
	if army_match:
		c.army_limit = int(army_match.get_string(1))
	# 起动、舍弃等赋予的回合效果由结算时写入实例。仅对玩家生效的伤害也不能穿透单位的护盾。
	for line: String in c.effect_text.split("\n"):
		if line.contains("造成的伤害不能被防止") and not line.contains("本回合") and not line.contains("对玩家造成"):
			c.damage_unpreventable = true
			break
	# 白皮书 919 / 842：『A』载具(X) 搭载容量与特征
	if header.contains("载具"):
		var vm := _rx_vehicle.search(header.replace(" ",""))
		if vm:
			c.boarding_trait = vm.get_string(1).strip_edges()
			if not vm.get_string(2).is_empty(): c.boarding_trait += vm.get_string(2) + vm.get_string(3)
			c.boarding_capacity = 99 if vm.get_string(4) == "∞" else int(vm.get_string(4))
		elif header.contains("载具（∞）") or header.contains("载具(∞)"):
			c.boarding_capacity = 99
		if c.boarding_capacity > 0 and c.card_type == Enums.CardType.BATTLE_SPIRIT:
			c.card_type = Enums.CardType.VEHICLE
	if c.card_type == Enums.CardType.VEHICLE and c.boarding_capacity <= 0:
		c.boarding_capacity = 1
	# 830.1 双斜线数值也标识灵魂武装。右值为 0（玄武）和未记载不同。
	var split_stats := row.get("arm_ap") != null and row.get("arm_dp") != null
	c.has_soul_arm = header.contains("灵魂武装") or (c.card_type == Enums.CardType.BATTLE_SPIRIT and split_stats)
	c.arm_ap_bonus = int(row.get("arm_ap", 0)) if row.get("arm_ap") != null else 0
	c.arm_dp_bonus = int(row.get("arm_dp", 0)) if row.get("arm_dp") != null else 0
	for tr_s: String in c.subtypes:
		var dm := _rx_dedicated.search(tr_s)
		if dm:
			c.dedicated_target_name = dm.get_string(1).strip_edges()
			break
