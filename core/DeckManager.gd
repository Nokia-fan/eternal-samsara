class_name DeckManager
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")

const MIN_MAIN_DECK_SIZE: int = 50
const MAX_MAIN_DECK_SIZE: int = 60
const MAX_COPIES_PER_CARD: int = 3
const MIN_EXTRA_DECK_SIZE: int = 7
const MAX_EXTRA_DECK_SIZE: int = 15

static func _decks_dir() -> String:
	if OS.has_feature("web"):
		var profile := str(JavaScriptBridge.eval("window.ewProfile || ''"))
		if profile.length() == 32 and profile.is_valid_hex_number(false):
			return "user://decks_"+profile+"/"
	return "user://decks/"
const CODE_PREFIX: String = "ES://"

## 验证卡组合法性
static func validate_deck(main_card_ids: Array, extra_card_ids: Array) -> Dictionary:
	CardDatabase.initialize()
	var errors: Array[String] = []
	var warnings: Array[String] = []
	
	var main_count: int = main_card_ids.size()
	var extra_count: int = extra_card_ids.size()
	var prints: bool = main_count > 0 and CardData.is_print_id(str(main_card_ids[0]))
	for id in main_card_ids + extra_card_ids:
		if CardData.is_print_id(str(id)) != prints:
			errors.append("实卡与旧版演示卡请分开构筑")
			break
	if extra_card_ids.count("M1-145") > 2: errors.append("零距离射击限两张")
	
	# 1. 主卡组张数核验 (50 - 60 张)
	if main_count < MIN_MAIN_DECK_SIZE:
		errors.append("主卡组张数不足 50 张 (当前: %d 张，还缺 %d 张)" % [main_count, MIN_MAIN_DECK_SIZE - main_count])
	elif main_count > MAX_MAIN_DECK_SIZE:
		errors.append("主卡组张数超出 60 张上限 (当前: %d 张，超标 %d 张)" % [main_count, main_count - MAX_MAIN_DECK_SIZE])
	
	# 2. 额外卡组张数核验 (7 - 15 张)
	if not prints and extra_count < MIN_EXTRA_DECK_SIZE:
		warnings.append("额外卡组建议至少携带 7 张魂石与阵型卡 (当前: %d 张)" % extra_count)
	elif extra_count > MAX_EXTRA_DECK_SIZE:
		errors.append("额外卡组张数超出 15 张上限 (当前: %d 张)" % extra_count)
	
	# 3. 统计主卡组与同名卡限制
	var names: Dictionary = {}
	var card_counts: Dictionary = {}
	var element_counts: Dictionary = {}
	var type_counts: Dictionary = {}
	var total_cost_sum: int = 0
	
	for id_val in main_card_ids:
		var card_id: String = str(id_val)
		var card: CardData = CardDatabase.get_card(card_id)
		if card == null:
			errors.append("主卡组包含未知的卡牌 ID: %s" % card_id)
			continue
		
		# 卡类核验：主卡组禁止包含法力石与阵型卡
		if card.card_type == Enums.CardType.MANA_STONE:
			errors.append("【%s】是法力石，依规则只能放入额外卡组，禁止放入主卡组" % card.card_name)
		elif card.card_type == Enums.CardType.FORMATION or card.is_extra_deck:
			errors.append("【%s】是额外卡组专属卡，禁止放入主卡组" % card.card_name)
		
		if not names.has(card.card_name): names[card.card_name] = card.id
		var key: String = names[card.card_name]
		card_counts[key] = card_counts.get(key, 0) + 1
		var c_elem: int = card.primary_element as int
		element_counts[c_elem] = element_counts.get(c_elem, 0) + 1
		var c_type: int = card.card_type as int
		type_counts[c_type] = type_counts.get(c_type, 0) + 1
		total_cost_sum += card.total_cost
	
	# 同名卡限制核验 (通常同名卡最多 3 张，卡组唯一最多 1 张)
	for card_id in card_counts:
		var c_card: CardData = CardDatabase.get_card(card_id)
		var count: int = card_counts[card_id]
		if c_card != null:
			if c_card.is_deck_unique and count > 1:
				errors.append("【%s】具备【卡组唯一】限制，卡组中最多携带 1 张 (当前: %d 张)" % [c_card.card_name, count])
			else:
				var limit := c_card.army_limit if c_card.army_limit > 0 else MAX_COPIES_PER_CARD
				if count > limit:
					errors.append("【%s】超出同名卡最多 %d 张限制 (当前: %d 张)" % [c_card.card_name,limit,count])

	# 「A限定」要求卡组内的战魂均具有 A 特征。
	var deck_restrictions: Array[String] = []
	var restriction_sources: Dictionary = {}
	for id_val in main_card_ids:
		var restricted_card: CardData = CardDatabase.get_card(str(id_val))
		if restricted_card and not restricted_card.deck_trait_restriction.is_empty() and restricted_card.deck_trait_restriction not in deck_restrictions:
			deck_restrictions.append(restricted_card.deck_trait_restriction)
			restriction_sources[restricted_card.deck_trait_restriction] = restricted_card.card_name
	for trait_name: String in deck_restrictions:
		var available_trait_spirits := 0
		for pool_card: CardData in CardDatabase.get_main_deck_cards():
			if pool_card.card_type == Enums.CardType.BATTLE_SPIRIT and trait_name in pool_card.subtypes:
				available_trait_spirits += 1
		if available_trait_spirits * MAX_COPIES_PER_CARD < MIN_MAIN_DECK_SIZE:
			warnings.append("「%s限定」暂未完成校验：当前实卡池只有 %d 种对应战魂，等待导入后续系列后复核" % [trait_name,available_trait_spirits])
			continue
		for id_val in main_card_ids:
			var candidate: CardData = CardDatabase.get_card(str(id_val))
			if candidate and candidate.card_type == Enums.CardType.BATTLE_SPIRIT and trait_name not in candidate.subtypes:
				errors.append("【%s】要求主卡组战魂均具有「%s」特征，当前含有不符合的战魂【%s】" % [restriction_sources[trait_name],trait_name,candidate.card_name])
				break
	
	# 4. 统计额外卡组
	for id_val in extra_card_ids:
		var card_id: String = str(id_val)
		var card: CardData = CardDatabase.get_card(card_id)
		if card == null:
			errors.append("额外卡组包含未知的卡牌 ID: %s" % card_id)
			continue
		if not card.is_extra_deck and card.card_type != Enums.CardType.MANA_STONE and card.card_type != Enums.CardType.FORMATION:
			errors.append("【%s】是主卡组卡牌，禁止放入额外卡组" % card.card_name)
	
	var avg_cost: float = float(total_cost_sum) / max(1, main_count)
	
	return {
		"is_legal": errors.is_empty(),
		"errors": errors,
		"warnings": warnings,
		"main_count": main_count,
		"extra_count": extra_count,
		"stats": {
			"by_element": element_counts,
			"by_type": type_counts,
			"avg_cost": avg_cost
		}
	}

## 导出为便携卡组代码 (ES:// + Base64)
static func export_deck_to_code(deck_name: String, main_ids: Array, extra_ids: Array) -> String:
	var payload: Dictionary = {
		"name": deck_name,
		"version": 1,
		"main": main_ids,
		"extra": extra_ids
	}
	var json_str: String = JSON.stringify(payload)
	var b64: String = Marshalls.utf8_to_base64(json_str)
	return CODE_PREFIX + b64

## 从卡组代码导入 (解析 ES://)
static func import_deck_from_code(code: String) -> Dictionary:
	var trimmed: String = code.strip_edges()
	if not trimmed.begins_with(CODE_PREFIX):
		return {
			"success": false,
			"error": "无效的卡组代码格式（必须以 ES:// 开头）"
		}
	
	var b64: String = trimmed.substr(CODE_PREFIX.length())
	var json_str: String = Marshalls.base64_to_utf8(b64)
	if json_str.is_empty():
		return {
			"success": false,
			"error": "卡组代码 Base64 解析失败"
		}
	
	var json := JSON.new()
	var parse_err: Error = json.parse(json_str)
	if parse_err != OK:
		return {
			"success": false,
			"error": "卡组数据 JSON 解析失败: " + json.get_error_message()
		}
	
	var data: Variant = json.data
	if not (data is Dictionary):
		return {
			"success": false,
			"error": "卡组数据结构非法"
		}
	
	var dict: Dictionary = data as Dictionary
	var deck_name: String = dict.get("name", "未命名卡组")
	var main_arr: Array = dict.get("main", [])
	var extra_arr: Array = dict.get("extra", [])
	
	return {
		"success": true,
		"deck_name": deck_name,
		"main": main_arr,
		"extra": extra_arr,
		"error": ""
	}

## 保存卡组到文件 (原子写入 safe write)
static func save_deck_to_file(deck_name: String, main_ids: Array, extra_ids: Array) -> bool:
	var safe_name: String = deck_name.replace("/", "_").replace("\\", "_").replace(":", "_").strip_edges()
	if safe_name.is_empty():
		safe_name = "未命名卡组"
	
	# 确保 user://decks 目录存在
	if not DirAccess.dir_exists_absolute(_decks_dir()):
		DirAccess.make_dir_recursive_absolute(_decks_dir())
	
	var file_path: String = _decks_dir() + safe_name + ".json"
	var tmp_path: String = file_path + ".tmp"
	
	var payload: Dictionary = {
		"name": deck_name,
		"version": 1,
		"saved_at": Time.get_datetime_string_from_system(),
		"main": main_ids,
		"extra": extra_ids
	}
	var json_str: String = JSON.stringify(payload, "\t")
	
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(json_str)
	file.close()
	
	# 原子重命名
	var dir := DirAccess.open(_decks_dir())
	if dir != null:
		if dir.file_exists(safe_name + ".json"):
			dir.remove(safe_name + ".json")
		var ren_err: Error = dir.rename(safe_name + ".json.tmp", safe_name + ".json")
		return ren_err == OK
	
	return false

## 从文件加载卡组
static func load_deck_from_file(deck_name: String) -> Dictionary:
	var safe_name: String = deck_name.replace("/", "_").replace("\\", "_").replace(":", "_").strip_edges()
	if not safe_name.ends_with(".json"):
		safe_name += ".json"
	
	var file_path: String = _decks_dir() + safe_name
	if not FileAccess.file_exists(file_path):
		return { "success": false, "error": "卡组文件不存在" }
	
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return { "success": false, "error": "无法读取卡组文件" }
	
	var json_str: String = file.get_as_text()
	file.close()
	
	var json := JSON.new()
	if json.parse(json_str) != OK:
		return { "success": false, "error": "卡组文件 JSON 解析失败" }
	
	var dict: Dictionary = json.data as Dictionary
	return {
		"success": true,
		"deck_name": dict.get("name", safe_name.trim_suffix(".json")),
		"main": dict.get("main", []),
		"extra": dict.get("extra", []),
		"saved_at": dict.get("saved_at", "")
	}

## 枚举所有已存卡组列表
static func list_saved_decks() -> Array[String]:
	var result: Array[String] = []
	if not DirAccess.dir_exists_absolute(_decks_dir()):
		return result
	
	var dir := DirAccess.open(_decks_dir())
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while not file_name.is_empty():
			if not dir.current_is_dir() and file_name.ends_with(".json"):
				result.append(file_name.trim_suffix(".json"))
			file_name = dir.get_next()
		dir.list_dir_end()
	return result

## 删除已存卡组
static func delete_deck_file(deck_name: String) -> bool:
	var safe_name: String = deck_name.strip_edges()
	if not safe_name.ends_with(".json"):
		safe_name += ".json"
	var file_path: String = _decks_dir() + safe_name
	if FileAccess.file_exists(file_path):
		var dir := DirAccess.open(_decks_dir())
		if dir != null:
			return dir.remove(safe_name) == OK
	return false

## 获取 3 套预设标准构筑卡组 (各 50 张合规主卡组 + 额外卡组)
static func get_preset_decks() -> Dictionary:
	CardDatabase.initialize()
	
	# 预设 1: 鬼莲破阵战团 (火/黄/暗攻坚)
	# 核心: 萨卡(3), 钢多(3), 乌玛(3), 伊娃(3), 蒙轰巴(3), 查查(3), 亚火(3), 不破(3), 逆转之拳(3), 命运泛滥(3), 圣光裁决(3), 治愈灵泉(3), 撕裂者(3), 奥尔露恩(3), 菲尼斯(3), 菲朵拉(2), 路希菲尔德(2), 李玄飞(1) = 50张
	var rebel_main: Array[String] = [
		"EL-G1-BS-001", "EL-G1-BS-001", "EL-G1-BS-001", # 萨卡 x3
		"EL-G1-BS-002", "EL-G1-BS-002", "EL-G1-BS-002", # 乌玛 x3
		"EL-G1-BS-003", "EL-G1-BS-003", "EL-G1-BS-003", # 钢多 x3
		"EL-G1-BS-004", "EL-G1-BS-004", "EL-G1-BS-004", # 伊娃 x3
		"EL-G1-BS-005", "EL-G1-BS-005", "EL-G1-BS-005", # 蒙·轰巴 x3
		"EL-G1-BS-006", "EL-G1-BS-006", "EL-G1-BS-006", # 查查 x3
		"EL-G1-VH-010", "EL-G1-VH-010", "EL-G1-VH-010", # 亚火 x3
		"EL-G1-VH-011", "EL-G1-VH-011", "EL-G1-VH-011", # 不破 x3
		"EL-G1-SP-001", "EL-G1-SP-001", "EL-G1-SP-001", # 逆转之拳 x3
		"EL-G1-SP-002", "EL-G1-SP-002", "EL-G1-SP-002", # 命运泛滥 x3
		"EL-G1-SP-040", "EL-G1-SP-040", "EL-G1-SP-040", # 圣光裁决 x3
		"EL-G1-SP-041", "EL-G1-SP-041", "EL-G1-SP-041", # 治愈灵泉 x3
		"EL-G1-BS-031", "EL-G1-BS-031", "EL-G1-BS-031", # 撕裂者 x3
		"EL-G1-BS-040", "EL-G1-BS-040", "EL-G1-BS-040", # 女武神奥尔露恩 x3
		"EL-G1-BS-021", "EL-G1-BS-021", "EL-G1-BS-021", # 菲尼斯 x3
		"EL-G1-BS-042", "EL-G1-BS-042",                 # 菲朵拉 x2
		"EL-G1-BS-020", "EL-G1-BS-020",                 # 路希菲尔德 x2
		"EL-G1-BS-030"                                  # 怒帝李玄飞 x1
	]
	var rebel_extra: Array[String] = [
		"EL-G1-MS-001", "EL-G1-MS-001", "EL-G1-MS-001", # 赤炎石 x3
		"EL-G1-MS-004", "EL-G1-MS-004", "EL-G1-MS-004", # 坚岩石 x3
		"EL-G1-MS-006", "EL-G1-MS-006",                 # 幽暗石 x2
		"EL-G1-FM-001", "EL-G1-FM-002"                  # 鬼莲突刺阵 + 铁壁护卫阵
	]
	
	# 预设 2: 圣域光辉秩序 (光/水神圣天使结界)
	var holy_main: Array[String] = [
		"EL-G1-BS-020", "EL-G1-BS-020", "EL-G1-BS-020", # 路希菲尔德 x3
		"EL-G1-BS-021", "EL-G1-BS-021", "EL-G1-BS-021", # 菲尼斯 x3
		"EL-G1-BS-022",                                 # 圣童·宙 x1 (场上唯一)
		"EL-G1-BS-004", "EL-G1-BS-004", "EL-G1-BS-004", # 伊娃 x3
		"EL-G1-BS-041", "EL-G1-BS-041", "EL-G1-BS-041", # 萝塔 x3
		"EL-G1-CSP-010", "EL-G1-CSP-010", "EL-G1-CSP-010", # 真理太阳 x3
		"EL-G1-SP-040", "EL-G1-SP-040", "EL-G1-SP-040", # 圣光裁决 x3
		"EL-G1-SP-041", "EL-G1-SP-041", "EL-G1-SP-041", # 治愈灵泉 x3
		"EL-G1-SP-002", "EL-G1-SP-002", "EL-G1-SP-002", # 命运泛滥 x3
		"EL-G1-BS-003", "EL-G1-BS-003", "EL-G1-BS-003", # 钢多 x3
		"EL-G1-BS-006", "EL-G1-BS-006", "EL-G1-BS-006", # 查查 x3
		"EL-G1-BS-040", "EL-G1-BS-040", "EL-G1-BS-040", # 奥尔露恩 x3
		"EL-G1-BS-042", "EL-G1-BS-042", "EL-G1-BS-042", # 菲朵拉 x3
		"EL-G1-VH-011", "EL-G1-VH-011", "EL-G1-VH-011", # 不破 x3
		"EL-G1-BS-001", "EL-G1-BS-001", "EL-G1-BS-001", # 萨卡 x3
		"EL-G1-SP-001", "EL-G1-SP-001", "EL-G1-SP-001", # 逆转之拳 x3
		"EL-G1-BS-005", "EL-G1-BS-005", "EL-G1-BS-005", # 蒙·轰巴 x3
		"EL-G1-BS-002"                                  # 死神乌玛 x1
	]
	var holy_extra: Array[String] = [
		"EL-G1-MS-005", "EL-G1-MS-005", "EL-G1-MS-005", # 极光石 x3
		"EL-G1-MS-002", "EL-G1-MS-002", "EL-G1-MS-002", # 碧波石 x3
		"EL-G1-MS-007", "EL-G1-MS-007",                 # 虚无石 x2
		"EL-G1-FM-002", "EL-G1-FM-001"                  # 铁壁阵 + 突刺阵
	]
	
	# 预设 3: 坏灭血战霸权 (火/暗强袭速攻)
	var ruin_main: Array[String] = [
		"EL-G1-BS-030", "EL-G1-BS-030", "EL-G1-BS-030", # 怒帝李玄飞 x3
		"EL-G1-BS-031", "EL-G1-BS-031", "EL-G1-BS-031", # 坏灭撕裂者 x3
		"EL-G1-BS-002", "EL-G1-BS-002", "EL-G1-BS-002", # 死神乌玛 x3
		"EL-G1-BS-005", "EL-G1-BS-005", "EL-G1-BS-005", # 蒙轰巴 x3
		"EL-G1-VH-010", "EL-G1-VH-010", "EL-G1-VH-010", # 亚火 x3
		"EL-G1-CSP-011", "EL-G1-CSP-011", "EL-G1-CSP-011", # 攻击封印 x3
		"EL-G1-SP-001", "EL-G1-SP-001", "EL-G1-SP-001", # 逆转之拳 x3
		"EL-G1-BS-001", "EL-G1-BS-001", "EL-G1-BS-001", # 萨卡 x3
		"EL-G1-BS-040", "EL-G1-BS-040", "EL-G1-BS-040", # 奥尔露恩 x3
		"EL-G1-BS-003", "EL-G1-BS-003", "EL-G1-BS-003", # 钢多 x3
		"EL-G1-BS-006", "EL-G1-BS-006", "EL-G1-BS-006", # 查查 x3
		"EL-G1-BS-004", "EL-G1-BS-004", "EL-G1-BS-004", # 伊娃 x3
		"EL-G1-BS-041", "EL-G1-BS-041", "EL-G1-BS-041", # 萝塔 x3
		"EL-G1-SP-002", "EL-G1-SP-002", "EL-G1-SP-002", # 命运泛滥 x3
		"EL-G1-BS-042", "EL-G1-BS-042", "EL-G1-BS-042", # 菲朵拉 x3
		"EL-G1-SP-040", "EL-G1-SP-040", "EL-G1-SP-040", # 圣光裁决 x3
		"EL-G1-VH-011", "EL-G1-VH-011"                  # 不破 x2
	]
	var ruin_extra: Array[String] = [
		"EL-G1-MS-001", "EL-G1-MS-001", "EL-G1-MS-001", # 赤炎石 x3
		"EL-G1-MS-006", "EL-G1-MS-006", "EL-G1-MS-006", # 幽暗石 x3
		"EL-G1-MS-007", "EL-G1-MS-007",                 # 虚无石 x2
		"EL-G1-FM-001", "EL-G1-FM-002"                  # 突刺阵 + 铁壁阵
	]
	
	return {
		"M1 · 赤炎": _practice_pack("M1", [1,2,3,4,5,6,7,8,9,10,11,12,13,14,102,98,99]),
		"M1 · 圣骸": _practice_pack("M1", [149,80,81,82,83,75,76,77,78,79,65,66,67,68,132,133,84]),
		"M1 · 海底人": _practice_pack("M1",[16,17,18,19,20,21,22,23,27,28,29,30,31,32,33,110,111]),
		"M2 · 黄道卫士": _zodiac_pack(),
		"M1 · 琉璃风阵": _practice_pack("M1",[50,51,52,53,54,55,56,57,58,59,60,61,62,63,112,113,117]),
		"M2 · 阿尔法与神键": _alpha_pack(),
		"M8 · 星武装机": _practice_pack("M8", [3,4,7,8,9,10,11,12,13,14,15,16,41,42,43,48,49]),
		"M8 · 轩辕变幻": _practice_pack("M8",[1,2,3,4,7,8,9,10,11,12,13,14,15,16,41,42,43]),
		"M8 · 天机": _practice_pack("M8", [29,30,31,32,33,34,35,36,37,38,39,3,4,7,8,9,10]),
		"S12 · 迪亚比露（项目试玩）": { "main": _s12_diabiel_main(), "extra": [] },
		"鬼莲破阵战团": { "main": rebel_main, "extra": rebel_extra },
		"圣域光辉秩序": { "main": holy_main, "extra": holy_extra },
		"坏灭血战霸权": { "main": ruin_main, "extra": ruin_extra }
	}

static func _s12_diabiel_main() -> Array[String]:
	var ids: Array[String] = []
	# S12 核心各一张；M9-64 与暗属性 M1 恶魔/战魂用于项目补强，不代表官方预组牌表。
	for code in ["S12-C01","S12-C02","S12-C03","S12-C04","S12-C05","S12-C06","S12-C07","S12-C08","S12-C09"]:
		for copy in 3: ids.append(code)
	for copy in 3: ids.append("M9-64")
	for number in [89,90,91,94,95,96]:
		for copy in 3: ids.append("M1-%02d" % number)
	for copy in 2: ids.append("M1-92")
	return ids

static func _practice_pack(series: String, numbers: Array) -> Dictionary:
	var ids: Array[String] = []
	for number: int in numbers:
		for copy in 3:
			ids.append("%s-%02d" % [series, number])
	return {"main": ids, "extra": ["M1-144","M1-145","M1-146"] if series == "M1" else ["M8-23","M8-67","M8-68","M8-80"]}

static func _zodiac_pack() -> Dictionary:
	var deck := _practice_pack("M1",[16,17,18,19,20,21,22,23,24,25,26,27,87,88])
	for id: String in ["M2-13","M2-66","G2-42"]:
		for i in 3: deck.main.append(id)
	return deck

static func _alpha_pack() -> Dictionary:
	var deck := _practice_pack("M1",[149,80,81,82,83,75,76,77,78,79,65,66,67,68])
	deck.main.append_array(["M2-52","M2-52","G2-117","M2-93","M2-93","G2-213","M2-94","M2-94","G2-211"])
	return deck
