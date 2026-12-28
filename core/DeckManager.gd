class_name DeckManager
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const CardDatabase = preload("res://data/cards/CardDatabase.gd")

const MIN_MAIN_DECK_SIZE: int = 50
const MAX_MAIN_DECK_SIZE: int = 60
const MAX_COPIES_PER_CARD: int = 3
const MIN_EXTRA_DECK_SIZE: int = 7
const MAX_EXTRA_DECK_SIZE: int = 25
const MAX_SIDE_DECK_SIZE: int = 15

static func _decks_dir() -> String:
	var profile := _web_account()
	return "user://decks/" if profile.is_empty() else "user://decks_"+profile+"/"
const CODE_PREFIX: String = "ES://"

enum DeckZone { MAIN, EXTRA, SIDE }

static func copy_name(card: CardData) -> String:
	# 两版黄巾力士的效果与限额不同，按各自卡文分别构筑。
	if card.id == "KS-43": return "黄巾力士（KS-43）"
	# 只合并已核对的连接号差异，保留其他版本的本来名称。
	if card.id == "GT-14": return "棋魂-兵" # AS-25
	return "乱世奸雄—曹操" if card.id == "QX-05" else card.card_name

## 仅用于构筑。明文张数不赋予战魂「军团」能力，0 表示没有同名上限。
static func copy_limit(card: CardData) -> int:
	if card.is_deck_unique: return 1
	if card.deck_copy_limit > 0: return card.deck_copy_limit
	if card.army_limit > 0: return card.army_limit
	if card.unlimited_copies: return 0
	return MAX_COPIES_PER_CARD

## 白皮书 100.2。三处合计，同名重印取较严限制，不依据加入顺序。
class CopyCount:
	var total := 0
	var limit := 0
	var label := ""
	var extra_formations := 0
	var side_shots := 0

	func add(card: CardData, zone: DeckZone) -> void:
		total += 1
		var cap := DeckManager.copy_limit(card)
		if total == 1 or (cap > 0 and (limit == 0 or cap < limit)):
			limit = cap
			label = "【%s】" % card.card_name
			if card.is_deck_unique: label += "具备【卡组唯一】限制，"
		if zone == DeckZone.EXTRA and card.card_type == Enums.CardType.FORMATION:
			extra_formations += 1
		if zone == DeckZone.SIDE and card.id in ["M1-145", "G2-257"]:
			side_shots += 1

	func error() -> String:
		if extra_formations > 1:
			return "%s额外卡组中同名阵型最多携带 1 张" % label
		if side_shots > 2:
			return "【零距离射击】在备牌（副卡组）中最多放入 2 张"
		if limit > 0 and total > limit:
			return "%s主卡组、额外卡组和备牌合计最多 %d 张" % [label, limit]
		return ""

static func _count_copy(groups: Dictionary, card: CardData, zone: DeckZone) -> void:
	var key := copy_name(card)
	if not groups.has(key): groups[key] = CopyCount.new()
	groups[key].add(card, zone)

## 只检查本次增加的同名牌，允许继续编辑存在其他问题的草稿。
static func addition_error(card: CardData, target: DeckZone, main: Array, extra: Array, side: Array) -> String:
	if target == DeckZone.MAIN and main.size() >= MAX_MAIN_DECK_SIZE:
		return "主卡组已达 %d 张上限" % MAX_MAIN_DECK_SIZE
	if target == DeckZone.EXTRA and extra.size() >= MAX_EXTRA_DECK_SIZE:
		return "额外卡组已达 %d 张上限" % MAX_EXTRA_DECK_SIZE
	if target == DeckZone.SIDE and side.size() >= MAX_SIDE_DECK_SIZE:
		return "备牌已达 %d 张上限" % MAX_SIDE_DECK_SIZE
	var key := copy_name(card)
	var copies := CopyCount.new()
	var zones := [main, extra, side]
	for zone in [DeckZone.MAIN, DeckZone.EXTRA, DeckZone.SIDE]:
		for id in zones[zone]:
			var existing := CardDatabase.get_card(str(id))
			if existing and copy_name(existing) == key:
				copies.add(existing, zone)
	copies.add(card, target)
	return copies.error()

## 判断单卡在当前卡组环境下可放入主卡组 / 额外卡组的权限
## 覆盖：SP-154 银河空刃（神键魔法进额外）、M14-74 魔幻城堡（5费以下公主战魂进额外）、花神（可进额外）
static func card_zone_permission(card: CardData, context_ids: Array) -> Dictionary:
	if card == null:
		return {"can_main": false, "can_extra": false, "reason": ""}
	var has_sp154 := false
	var has_m1474 := false
	for id_v in context_ids:
		var cid := str(id_v)
		if cid == "SP-154":
			has_sp154 = true
		elif cid == "M14-74":
			has_m1474 = true
	if has_sp154 and _is_spell_card(card) and "神键" in card.subtypes:
		return {"can_main": false, "can_extra": true, "reason": "银河空刃规则：特征『神键』魔法只能放入额外卡组"}
	if has_m1474 and card.card_type == Enums.CardType.BATTLE_SPIRIT and not card.variable_cost and card.total_cost <= 5 and card.card_name.contains("公主"):
		return {"can_main": false, "can_extra": true, "reason": "魔幻城堡规则：5费以下『公主』战魂只能放入额外卡组"}
	if card.effect_text.contains("此卡可以放入额外卡组"):
		return {"can_main": true, "can_extra": true, "reason": "卡面规则：可放入主卡组或额外卡组"}
	if card.card_type == Enums.CardType.MANA_STONE or card.card_type == Enums.CardType.FORMATION or card.is_extra_deck:
		return {"can_main": false, "can_extra": true, "reason": ""}
	return {"can_main": true, "can_extra": false, "reason": ""}

## 验证卡组合法性（支持主卡组 + 额外卡组 + 可选备牌 Side Deck）
static func validate_deck(main_card_ids: Array, extra_card_ids: Array, side_card_ids: Array = []) -> Dictionary:
	CardDatabase.initialize()
	var errors: Array[String] = []
	var warnings: Array[String] = []
	
	var main_count: int = main_card_ids.size()
	var extra_count: int = extra_card_ids.size()
	var side_count: int = side_card_ids.size()
	var context_ids: Array = main_card_ids + extra_card_ids
	var prints: bool = main_count > 0 and CardData.is_print_id(str(main_card_ids[0]))
	for id in main_card_ids + extra_card_ids + side_card_ids:
		if CardData.is_print_id(str(id)) != prints:
			errors.append("实卡与旧版演示卡请分开构筑")
			break

	# 1. 主卡组张数核验 (50 - 60 张)
	if main_count < MIN_MAIN_DECK_SIZE:
		errors.append("主卡组张数不足 50 张 (当前: %d 张，还缺 %d 张)" % [main_count, MIN_MAIN_DECK_SIZE - main_count])
	elif main_count > MAX_MAIN_DECK_SIZE:
		errors.append("主卡组张数超出 60 张上限 (当前: %d 张，超标 %d 张)" % [main_count, main_count - MAX_MAIN_DECK_SIZE])
	
	# 2. 额外卡组与备牌张数核验 (白皮书 100.2：额外上限 25，备牌上限 15)
	if not prints and extra_count < MIN_EXTRA_DECK_SIZE:
		warnings.append("额外卡组建议至少携带 7 张魂石与阵型卡 (当前: %d 张)" % extra_count)
	elif extra_count > MAX_EXTRA_DECK_SIZE:
		errors.append("额外卡组张数超出 25 张上限 (当前: %d 张)" % extra_count)
	if side_count > MAX_SIDE_DECK_SIZE:
		errors.append("备牌（Side）张数超出 %d 张上限 (当前: %d 张)" % [MAX_SIDE_DECK_SIZE, side_count])
	
	# 3. 统计主卡组与同名卡限制
	var copies: Dictionary = {}
	var element_counts: Dictionary = {}
	var type_counts: Dictionary = {}
	var total_cost_sum: int = 0
	
	for id_val in main_card_ids:
		var card_id: String = str(id_val)
		var card: CardData = CardDatabase.get_card(card_id)
		if card == null:
			errors.append("主卡组包含未知的卡牌 ID: %s" % card_id)
			continue
		
		var perm := card_zone_permission(card, context_ids)
		if not bool(perm.can_main):
			if not str(perm.reason).is_empty():
				errors.append("【%s】%s" % [card.card_name, str(perm.reason)])
			elif card.card_type == Enums.CardType.MANA_STONE:
				errors.append("【%s】是法力石，依规则只能放入额外卡组，禁止放入主卡组" % card.card_name)
			else:
				errors.append("【%s】是额外卡组专属卡，禁止放入主卡组" % card.card_name)
		
		_count_copy(copies, card, DeckZone.MAIN)
		var c_elem: int = card.primary_element as int
		element_counts[c_elem] = element_counts.get(c_elem, 0) + 1
		# 203.4。双色卡只占一个牌位，在两种属性下各计一张。
		if card.secondary_element >= 0 and card.secondary_element != c_elem:
			var other := card.secondary_element
			element_counts[other] = element_counts.get(other,0)+1
		var c_type: int = card.card_type as int
		type_counts[c_type] = type_counts.get(c_type, 0) + 1
		total_cost_sum += card.total_cost
	
	# 4. 统计额外卡组（白皮书 100.2 同名合并计数、206.5.b 阵型同名限 1、动态外挂许可）
	for id_val in extra_card_ids:
		var card_id: String = str(id_val)
		var card: CardData = CardDatabase.get_card(card_id)
		if card == null:
			errors.append("额外卡组包含未知的卡牌 ID: %s" % card_id)
			continue
		var perm := card_zone_permission(card, context_ids)
		if not bool(perm.can_extra):
			errors.append("【%s】是主卡组卡牌，禁止放入额外卡组" % card.card_name)
		_count_copy(copies, card, DeckZone.EXTRA)

	# 5. 统计备牌（Side Deck：白皮书 100.2 主+额外+备牌同名合共最多 3 张）
	for id_val in side_card_ids:
		var card_id: String = str(id_val)
		var card: CardData = CardDatabase.get_card(card_id)
		if card == null:
			errors.append("备牌包含未知的卡牌 ID: %s" % card_id)
			continue
		# 924.5。只按额外构筑能力判断，阵型另按 206.5.b 处理。
		if card.is_extra_deck and "额外构筑" in card.effect_text.get_slice("\n",0):
			errors.append("【%s】具有额外构筑，不能放入备牌" % card.card_name)
		_count_copy(copies, card, DeckZone.SIDE)

	for group: CopyCount in copies.values():
		var error := group.error()
		if not error.is_empty(): errors.append(error)

	# 白皮书 923：「A」限定(X) / 非「A」限定 / 「A」或「B」限定（来源含主卡组与额外卡组）
	var restriction_rules: Dictionary = {}
	var source_code := extra_card_ids.has("SP-105")
	var restricted_pool := context_ids + side_card_ids
	for id_val in context_ids:
		var rc: CardData = CardDatabase.get_card(str(id_val))
		# 源代码只豁免幻典战灵战魂自身的限定，不取消魔法的限定或规则式张数要求。
		if source_code and rc and rc.card_type == Enums.CardType.BATTLE_SPIRIT and "幻典战灵" in rc.subtypes:
			continue
		if rc and not rc.deck_trait_restriction.is_empty() and not restriction_rules.has(rc.deck_trait_restriction):
			restriction_rules[rc.deck_trait_restriction] = {
				"source": rc.card_name,
				"trait": rc.deck_trait_restriction,
				"min_count": rc.deck_restriction_min_count,
				"negated": rc.deck_restriction_negated,
				"or_traits": rc.deck_restriction_or_traits,
			}
	for rkey: String in restriction_rules:
		var rule: Dictionary = restriction_rules[rkey]
		var trait_name: String = str(rule.trait)
		var min_count: int = int(rule.min_count)
		var negated: bool = bool(rule.negated)
		var or_traits: Array = rule.or_traits
		if min_count > 0:
			var matched := 0
			for id_val in main_card_ids:
				var cand: CardData = CardDatabase.get_card(str(id_val))
				if not cand or cand.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				var allowed := or_traits if not or_traits.is_empty() else [trait_name]
				for allowed_trait: String in allowed:
					if allowed_trait in cand.subtypes:
						matched += 1
						break
			if matched < min_count:
				errors.append("【%s】要求主卡组至少放入 %d 张「%s」特征战魂 (当前: %d 张)" % [rule.source, min_count, trait_name, matched])
			continue
		if negated:
			for id_val in restricted_pool:
				var cand: CardData = CardDatabase.get_card(str(id_val))
				if cand and cand.card_type == Enums.CardType.BATTLE_SPIRIT and trait_name in cand.subtypes:
					errors.append("【%s】要求主卡组、额外卡组和备牌不能含有「%s」特征战魂，当前含有【%s】" % [rule.source, trait_name, cand.card_name])
					break
			continue
		if not or_traits.is_empty():
			for id_val in restricted_pool:
				var cand: CardData = CardDatabase.get_card(str(id_val))
				if cand and cand.card_type == Enums.CardType.BATTLE_SPIRIT:
					var ok_any := false
					for t: String in or_traits:
						if t in cand.subtypes:
							ok_any = true
							break
					if not ok_any:
						errors.append("【%s】要求战魂具有「%s」特征，当前含有不符合的战魂【%s】" % [rule.source, trait_name, cand.card_name])
						break
			continue
		var available_trait_spirits := 0
		for pool_card: CardData in CardDatabase.get_main_deck_cards():
			if pool_card.card_type == Enums.CardType.BATTLE_SPIRIT and trait_name in pool_card.subtypes:
				available_trait_spirits += 1
		if available_trait_spirits * MAX_COPIES_PER_CARD < MIN_MAIN_DECK_SIZE:
			warnings.append("「%s限定」暂未完成校验：当前实卡池只有 %d 种对应战魂，等待导入后续系列后复核" % [trait_name,available_trait_spirits])
			continue
		for id_val in restricted_pool:
			var candidate: CardData = CardDatabase.get_card(str(id_val))
			if candidate and candidate.card_type == Enums.CardType.BATTLE_SPIRIT and trait_name not in candidate.subtypes:
				errors.append("【%s】要求主卡组、额外卡组和备牌战魂均具有「%s」特征，当前含有不符合的战魂【%s】" % [rule.source,trait_name,candidate.card_name])
				break
	
	_validate_rule_line_constraints(main_card_ids, extra_card_ids, errors)

	var avg_cost: float = float(total_cost_sum) / max(1, main_count)
	
	return {
		"is_legal": errors.is_empty(),
		"errors": errors,
		"warnings": warnings,
		"main_count": main_count,
		"extra_count": extra_count,
		"side_count": side_count,
		"stats": {
			"by_element": element_counts,
			"by_type": type_counts,
			"avg_cost": avg_cost
		}
	}

static func _extract_quoted_terms(text: String) -> Array[String]:
	var out: Array[String] = []
	var rx := RegEx.new()
	rx.compile("[『「]([^』」]+)[』」]")
	for m: RegExMatch in rx.search_all(text):
		var term := m.get_string(1).strip_edges()
		if not term.is_empty() and term not in out:
			out.append(term)
	return out

static func _element_from_cn(ch: String) -> int:
	match ch:
		"火", "红": return Enums.Element.FIRE
		"水", "蓝": return Enums.Element.WATER
		"风", "绿": return Enums.Element.WIND
		"地", "黄": return Enums.Element.EARTH
		"光", "白": return Enums.Element.LIGHT
		"暗", "紫": return Enums.Element.DARK
		_: return -1

static func _is_spell_card(c: CardData) -> bool:
	return c != null and c.card_type in [Enums.CardType.SPELL, Enums.CardType.CONTINUOUS_SPELL]

static func _color_count(cards: Array[CardData]) -> int:
	var colors := {}
	for c: CardData in cards:
		if c.primary_element != Enums.Element.NEUTRAL: colors[c.primary_element] = true
		if c.secondary_element >= 0 and c.secondary_element != Enums.Element.NEUTRAL:
			colors[c.secondary_element] = true
	return colors.size()

static func _validate_source_code(main: Array[CardData], extra: Array[CardData], errors: Array[String]) -> void:
	if _color_count(main) < 2: return
	var spells := {}
	var spirits := {}
	for c: CardData in extra:
		if _is_spell_card(c):
			spells[c.card_name] = true
		elif c.card_type == Enums.CardType.BATTLE_SPIRIT and "幻典战灵" in c.subtypes:
			if spirits.has(c.card_name):
				errors.append("【源代码】多属性主卡组的额外卡组每款幻典战灵战魂限一张，【%s】重复" % c.card_name)
			spirits[c.card_name] = true
	if spells.size() > 2:
		errors.append("【源代码】多属性主卡组的额外卡组最多放入两款魔法，当前 %d 款" % spells.size())

static func _validate_rule_line_constraints(main_ids: Array, extra_ids: Array, errors: Array[String]) -> void:
	var main_cards: Array[CardData] = []
	var extra_cards: Array[CardData] = []
	for id_v in main_ids:
		var c := CardDatabase.get_card(str(id_v))
		if c: main_cards.append(c)
	for id_v in extra_ids:
		var c := CardDatabase.get_card(str(id_v))
		if c: extra_cards.append(c)
	var all_cards: Array[CardData] = main_cards + extra_cards
	if extra_ids.has("SP-105"): _validate_source_code(main_cards,extra_cards,errors)

	# 预编译常用正则
	var rx_attr_limit := RegEx.new()
	rx_attr_limit.compile("主卡组中只能有([一二两三四五六0-9]+)种属性")
	var rx_need_trait := RegEx.new()
	rx_need_trait.compile("(主卡组|卡组)中(?:必须|最少)放入(?:([一二两三四五六七八九十0-9]+)张(?:以上)?)?特征([^。；！]+?)的(战魂|魔法|卡牌)")
	var rx_need_name := RegEx.new()
	rx_need_name.compile("(主卡组|卡组)中(?:必须|最少)放入(?:([一二两三四五六七八九十0-9]+)张(?:以上)?)?名称含有([^。；！]+?)的(战魂|魔法|卡牌)")
	var rx_need_elem := RegEx.new()
	rx_need_elem.compile("(主卡组|卡组)中必须放入([一二两三四五六七八九十0-9]+)张以上的([火水风地光暗])属性卡牌")
	var rx_need_spell := RegEx.new()
	rx_need_spell.compile("(主卡组|卡组)中必须放入([一二两三四五六七八九十0-9]+)张以上的魔法")
	var rx_forbid_non_trait := RegEx.new()
	rx_forbid_non_trait.compile("不能放入(?:合计法力费用([0-9]+)以上[、，]?)?非特征([^。；！]+?)的(战魂|魔法|卡牌)")
	var rx_forbid_except_trait := RegEx.new()
	rx_forbid_except_trait.compile("不能放入[『「]([^』」]+)[』」]以外[、，]?特征[『「]([^』」]+)[』」]的(战魂|魔法|卡牌)")
	var rx_forbid_trait := RegEx.new()
	rx_forbid_trait.compile("不能放入特征([^。；！]+?)的(战魂|魔法|卡牌)")
	var rx_forbid_name := RegEx.new()
	rx_forbid_name.compile("不能放入名称含有([^。；！]+?)的(战魂|魔法|卡牌)")
	var rx_max_name_cards := RegEx.new()
	rx_max_name_cards.compile("最多只能放入([一二两三四五六七八九十0-9]+)张名称含有[『「]([^』」\\]]+)[』」\\]]的卡牌")
	var rx_max_trait_kinds := RegEx.new()
	rx_max_trait_kinds.compile("(?:额外卡组|卡组)中(?:不能放入|最多只能放入)([一二两三四五六七八九十0-9]+)款(?:以上)?特征[『「]([^』」]+)[』」]的?(战魂|魔法|卡牌)")
	var rx_max_trait_cards := RegEx.new()
	rx_max_trait_cards.compile("只能放入(?:最多)?([一二两三四五六七八九十0-9]+)张特征[『「]([^』」]+)[』」]的(战魂|魔法|卡牌)")
	var rx_max_extra_spells := RegEx.new()
	rx_max_extra_spells.compile("额外卡组中最多只能放入([一二两三四五六七八九十0-9]+)款魔法")

	var checked_ids: Dictionary = {}
	for src: CardData in all_cards:
		if checked_ids.has(src.id):
			continue
		checked_ids[src.id] = true
		if src.effect_text.is_empty():
			continue
		for raw_line: String in src.effect_text.split("\n"):
			var line := raw_line.strip_edges()
			if not line.begins_with("规则"):
				continue
			# 1. 主卡组只能有 N 种属性
			var m_attr := rx_attr_limit.search(line)
			if m_attr:
				var max_e := CardData.parse_count(m_attr.get_string(1))
				var count := _color_count(main_cards)
				if max_e > 0 and count > max_e:
					errors.append("【%s】规则要求主卡组最多只能有 %d 种属性（当前 %d 种）" % [src.card_name, max_e, count])

			# 836.1。数量要求默认只计主卡组，规则来源仍可在额外卡组。
			var counted := extra_cards if "额外卡组中" in line else main_cards
			# 2. 必须放入 N 张以上特征 X 的战魂/魔法/卡牌
			var m_nt := rx_need_trait.search(line)
			if m_nt:
				var scope := counted
				var req_n := maxi(1, CardData.parse_count(m_nt.get_string(2)))
				var terms := _extract_quoted_terms(m_nt.get_string(3))
				var kind := m_nt.get_string(4)
				if not terms.is_empty():
					var cnt := 0
					for c: CardData in scope:
						var kind_ok := (kind == "卡牌") or (kind == "战魂" and c.card_type == Enums.CardType.BATTLE_SPIRIT) or (kind == "魔法" and _is_spell_card(c))
						if not kind_ok: continue
						for t: String in terms:
							if t in c.subtypes:
								cnt += 1
								break
					if cnt < req_n:
						errors.append("【%s】规则要求%s至少放入 %d 张特征「%s」的%s（当前 %d 张）" % [src.card_name, m_nt.get_string(1), req_n, "/".join(terms), kind, cnt])

			# 3. 必须放入 N 张以上名称含有 X 的战魂/魔法/卡牌
			var m_nn := rx_need_name.search(line)
			if m_nn:
				var scope := counted
				var req_n := maxi(1, CardData.parse_count(m_nn.get_string(2)))
				var terms := _extract_quoted_terms(m_nn.get_string(3))
				var kind := m_nn.get_string(4)
				if not terms.is_empty():
					var cnt := 0
					for c: CardData in scope:
						var kind_ok := (kind == "卡牌") or (kind == "战魂" and c.card_type == Enums.CardType.BATTLE_SPIRIT) or (kind == "魔法" and _is_spell_card(c))
						if not kind_ok: continue
						for t: String in terms:
							if c.card_name.contains(t):
								cnt += 1
								break
					if cnt < req_n:
						errors.append("【%s】规则要求%s至少放入 %d 张名称含「%s」的%s（当前 %d 张）" % [src.card_name, m_nn.get_string(1), req_n, "/".join(terms), kind, cnt])

			# 4. 必须放入 N 张以上某属性卡牌
			var m_ne := rx_need_elem.search(line)
			if m_ne:
				var scope := counted
				var req_n := CardData.parse_count(m_ne.get_string(2))
				var elem_id := _element_from_cn(m_ne.get_string(3))
				if req_n > 0 and elem_id >= 0:
					var cnt := 0
					for c: CardData in scope:
						if c.has_element(elem_id):
							cnt += 1
					if cnt < req_n:
						errors.append("【%s】规则要求%s至少放入 %d 张%s属性卡牌（当前 %d 张）" % [src.card_name, m_ne.get_string(1), req_n, m_ne.get_string(3), cnt])

			# 5. 必须放入 N 张以上魔法
			var m_ns := rx_need_spell.search(line)
			if m_ns:
				var scope := counted
				var req_n := CardData.parse_count(m_ns.get_string(2))
				if req_n > 0:
					var cnt := 0
					for c: CardData in scope:
						if _is_spell_card(c):
							cnt += 1
					if cnt < req_n:
						errors.append("【%s】规则要求%s至少放入 %d 张魔法（当前 %d 张）" % [src.card_name, m_ns.get_string(1), req_n, cnt])

			# 6. 不能放入『X』以外、特征『Y』的战魂/魔法/卡牌
			var m_fex := rx_forbid_except_trait.search(line)
			if m_fex:
				var allow_nm := m_fex.get_string(1).strip_edges()
				var tr_nm := m_fex.get_string(2).strip_edges()
				var kind := m_fex.get_string(3)
				for c: CardData in all_cards:
					var kind_ok := (kind == "卡牌") or (kind == "战魂" and c.card_type == Enums.CardType.BATTLE_SPIRIT) or (kind == "魔法" and _is_spell_card(c))
					if kind_ok and tr_nm in c.subtypes and not c.card_name.contains(allow_nm):
						errors.append("【%s】规则禁止放入「%s」以外的特征「%s」%s，当前含有【%s】" % [src.card_name, allow_nm, tr_nm, kind, c.card_name])
						break

			# 7. 不能放入非特征『X』的战魂/魔法/卡牌（含可选费用门槛）
			var m_fn := rx_forbid_non_trait.search(line)
			if m_fn:
				var min_c := int(m_fn.get_string(1)) if not m_fn.get_string(1).is_empty() else -1
				var terms := _extract_quoted_terms(m_fn.get_string(2))
				var kind := m_fn.get_string(3)
				if not terms.is_empty():
					for c: CardData in all_cards:
						var kind_ok := (kind == "卡牌") or (kind == "战魂" and c.card_type == Enums.CardType.BATTLE_SPIRIT) or (kind == "魔法" and _is_spell_card(c))
						if not kind_ok: continue
						if min_c >= 0 and c.total_cost < min_c: continue
						var has_any := false
						for t: String in terms:
							if t in c.subtypes: has_any = true; break
						if not has_any:
							errors.append("【%s】规则禁止放入非特征「%s」的%s，当前含有【%s】" % [src.card_name, "/".join(terms), kind, c.card_name])
							break

			# 8. 不能放入特征『X』的战魂/魔法/卡牌
			var m_ft := rx_forbid_trait.search(line)
			if m_ft and not m_fex and not m_fn:
				var terms := _extract_quoted_terms(m_ft.get_string(1))
				var kind := m_ft.get_string(2)
				if not terms.is_empty():
					for c: CardData in all_cards:
						var kind_ok := (kind == "卡牌") or (kind == "战魂" and c.card_type == Enums.CardType.BATTLE_SPIRIT) or (kind == "魔法" and _is_spell_card(c))
						if not kind_ok: continue
						var hit := false
						for t: String in terms:
							if t in c.subtypes: hit = true; break
						if hit:
							errors.append("【%s】规则禁止放入特征「%s」的%s，当前含有【%s】" % [src.card_name, "/".join(terms), kind, c.card_name])
							break

			# 9. 不能放入名称含有『X』的卡牌
			var m_fname := rx_forbid_name.search(line)
			if m_fname:
				var terms := _extract_quoted_terms(m_fname.get_string(1))
				var kind := m_fname.get_string(2)
				for c: CardData in all_cards:
					var kind_ok := (kind == "卡牌") or (kind == "战魂" and c.card_type == Enums.CardType.BATTLE_SPIRIT) or (kind == "魔法" and _is_spell_card(c))
					if not kind_ok: continue
					var hit := false
					for t: String in terms:
						if c.card_name.contains(t): hit = true; break
					if hit:
						errors.append("【%s】规则禁止放入名称含「%s」的%s，当前含有【%s】" % [src.card_name, "/".join(terms), kind, c.card_name])
						break

			# 10. 额外卡组不能放入战魂 / 特定费用限制 / 数量上限
			if line.contains("额外卡组中不能放入战魂"):
				for c: CardData in extra_cards:
					if c.card_type == Enums.CardType.BATTLE_SPIRIT:
						errors.append("【%s】规则禁止在额外卡组放入战魂，当前含有【%s】" % [src.card_name, c.card_name])
						break
			if line.contains("不能放入合计法力费用2以下的战魂"):
				for c: CardData in all_cards:
					if c.card_type == Enums.CardType.BATTLE_SPIRIT and c.total_cost <= 2:
						errors.append("【%s】规则禁止放入合计费用2以下的战魂，当前含有【%s】" % [src.card_name, c.card_name])
						break
			if line.contains("不能放入合计法力费用4以上的魔法"):
				for c: CardData in all_cards:
					if _is_spell_card(c) and c.total_cost >= 4:
						errors.append("【%s】规则禁止放入合计费用4以上的魔法，当前含有【%s】" % [src.card_name, c.card_name])
						break
			if line.contains("不能放入特定法力费用1以下的魔法"):
				for c: CardData in all_cards:
					if _is_spell_card(c):
						var colored := 0
						for ek: Variant in c.element_cost:
							if int(ek) != Enums.Element.NEUTRAL:
								colored += int(c.element_cost[ek])
						if colored <= 1:
							errors.append("【%s】规则禁止放入特定费用1以下的魔法，当前含有【%s】" % [src.card_name, c.card_name])
							break
			if line.contains("不能放入合计法力费用为3的水属性战魂"):
				for c: CardData in all_cards:
					if c.card_type == Enums.CardType.BATTLE_SPIRIT and c.has_element(Enums.Element.WATER) and c.total_cost == 3:
						errors.append("【%s】规则禁止放入合计费用3的水属性战魂，当前含有【%s】" % [src.card_name, c.card_name])
						break
			if line.contains("不能放入合计法力费用4以下的、特征『神』的非地属性战魂"):
				for c: CardData in all_cards:
					if c.card_type == Enums.CardType.BATTLE_SPIRIT and c.total_cost <= 4 and "神" in c.subtypes and not c.has_element(Enums.Element.EARTH):
						errors.append("【%s】规则禁止放入费用4以下的非地属性「神」战魂，当前含有【%s】" % [src.card_name, c.card_name])
						break
			var m_mn := rx_max_name_cards.search(line)
			if m_mn:
				var max_n := CardData.parse_count(m_mn.get_string(1))
				var kw := m_mn.get_string(2).strip_edges()
				var cnt := 0
				for c: CardData in counted:
					if c.card_name.contains(kw): cnt += 1
				if max_n > 0 and cnt > max_n:
					errors.append("【%s】规则要求名称含「%s」的卡牌最多放入 %d 张（当前 %d 张）" % [src.card_name, kw, max_n, cnt])
			var m_mk := rx_max_trait_kinds.search(line)
			if m_mk:
				var max_k := CardData.parse_count(m_mk.get_string(1))
				var tr_nm := m_mk.get_string(2).strip_edges()
				var kind := m_mk.get_string(3)
				var scope := extra_cards if line.contains("额外卡组中") else all_cards
				var kinds := {}
				for c: CardData in scope:
					var kind_ok := (kind == "卡牌") or (kind == "战魂" and c.card_type == Enums.CardType.BATTLE_SPIRIT) or (kind == "魔法" and _is_spell_card(c))
					if kind_ok and tr_nm in c.subtypes:
						kinds[c.card_name] = true
				var limit := (max_k - 1) if line.contains("不能放入") and line.contains("以上") else max_k
				if limit >= 0 and kinds.size() > limit:
					errors.append("【%s】规则要求特征「%s」%s最多放入 %d 款（当前 %d 款）" % [src.card_name, tr_nm, kind, limit, kinds.size()])
			var m_mc := rx_max_trait_cards.search(line)
			if m_mc:
				var max_c := CardData.parse_count(m_mc.get_string(1))
				var tr_nm := m_mc.get_string(2).strip_edges()
				var kind := m_mc.get_string(3)
				var cnt := 0
				for c: CardData in counted:
					var kind_ok := (kind == "卡牌") or (kind == "战魂" and c.card_type == Enums.CardType.BATTLE_SPIRIT) or (kind == "魔法" and _is_spell_card(c))
					if kind_ok and tr_nm in c.subtypes:
						cnt += 1
				if max_c > 0 and cnt > max_c:
					errors.append("【%s】规则要求特征「%s」%s最多放入 %d 张（当前 %d 张）" % [src.card_name, tr_nm, kind, max_c, cnt])
			var m_mes := rx_max_extra_spells.search(line)
			if m_mes:
				var max_k := CardData.parse_count(m_mes.get_string(1))
				var kinds := {}
				for c: CardData in extra_cards:
					if _is_spell_card(c):
						kinds[c.card_name] = true
				if max_k > 0 and kinds.size() > max_k:
					errors.append("【%s】规则要求额外卡组最多放入 %d 款魔法（当前 %d 款）" % [src.card_name, max_k, kinds.size()])
			if line.contains("只能放入一款具有检视卡组效果的战魂"):
				var kinds := {}
				for c: CardData in main_cards:
					if c.card_type == Enums.CardType.BATTLE_SPIRIT and c.effect_text.contains("检视"):
						kinds[c.card_name] = true
				if kinds.size() > 1:
					errors.append("【%s】规则要求主卡组最多只能放入 1 款具有检视卡组效果的战魂（当前 %d 款）" % [src.card_name, kinds.size()])

## 导出为便携卡组代码 (ES:// + Base64)
static func export_deck_to_code(deck_name: String, main_ids: Array, extra_ids: Array, side_ids: Array = []) -> String:
	var payload: Dictionary = {
		"name": deck_name,
		"version": 1,
		"main": main_ids,
		"extra": extra_ids,
		"side": side_ids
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
	var side_arr: Array = dict.get("side", [])
	
	return {
		"success": true,
		"deck_name": deck_name,
		"main": main_arr,
		"extra": extra_arr,
		"side": side_arr,
		"error": ""
	}

## 保存卡组到文件 (原子写入 safe write) + Web 账号云端同步与 localStorage 双重兜底
static func _ls_storage_key() -> String:
	var prof := _web_account()
	return ("ew_saved_decks_v1_" + prof) if not prof.is_empty() else "ew_saved_decks_v1"

static func _web_account() -> String:
	if not OS.has_feature("web"): return ""
	return str(JavaScriptBridge.eval("typeof window.ewProfile==='string' && /^[0-9a-f]{32}$/.test(window.ewProfile)?window.ewProfile:''"))

static func _has_web_account() -> bool:
	return not _web_account().is_empty()

static func _ls_read_all() -> Dictionary:
	if not OS.has_feature("web"):
		return {}
	var key := _ls_storage_key()
	var raw := str(JavaScriptBridge.eval("try{localStorage.getItem('%s')||'{}'}catch(e){'{}'}" % key))
	var parsed: Variant = JSON.parse_string(raw)
	return parsed if parsed is Dictionary else {}

static func _ls_write_all(all_decks: Dictionary) -> bool:
	if not OS.has_feature("web"):
		return false
	var encoded := Marshalls.utf8_to_base64(JSON.stringify(all_decks))
	return bool(JavaScriptBridge.eval("try{localStorage.setItem('%s',new TextDecoder().decode(Uint8Array.from(atob('%s'),c=>c.charCodeAt(0))));true}catch(e){false}" % [_ls_storage_key(),encoded]))

static func _account_decks() -> Dictionary:
	var raw := str(JavaScriptBridge.eval("JSON.stringify(typeof window.ewReadDecks==='function'?window.ewReadDecks():window.ewDecks||{})"))
	var decoded: Variant = JSON.parse_string(raw)
	return decoded if decoded is Dictionary else {}

static func _mutate_account_decks(replacements: Dictionary, deletions: Array) -> bool:
	var encoded := Marshalls.utf8_to_base64(JSON.stringify([replacements,deletions]))
	return bool(JavaScriptBridge.eval("try{typeof window.ewMutateDecks==='function'&&window.ewMutateDecks(...JSON.parse(new TextDecoder().decode(Uint8Array.from(atob('%s'),c=>c.charCodeAt(0)))))!==false}catch(e){false}" % encoded))

static func _deck_payload(name: String, main: Array, extra: Array, side: Array) -> Dictionary:
	return {"name":name,"version":1,"saved_at":Time.get_datetime_string_from_system(true),"main":main,"extra":extra,"side":side}

static func _deck_info(raw: Variant, safe_name: String) -> Dictionary:
	if not raw is Dictionary or not raw.get("main") is Array or not raw.get("extra",[]) is Array or not raw.get("side",[]) is Array:
		return {"success":false,"error":"卡组文件不存在"}
	return {"success":true,"deck_name":str(raw.get("name",safe_name)),"main":raw.main,"extra":raw.get("extra",[]),"side":raw.get("side",[]),"saved_at":str(raw.get("saved_at",""))}

## 调用方传入的是卡组名。磁盘文件的扩展名只在枚举文件时剥去一次。
static func _safe_deck_name(deck_name: String) -> String:
	var s: String = deck_name.replace("/", "_").replace("\\", "_").replace(":", "_").strip_edges()
	return s if not s.is_empty() else "未命名卡组"

static func save_deck_to_file(deck_name: String, main_ids: Array, extra_ids: Array, side_ids: Array = []) -> bool:
	var safe_name := _safe_deck_name(deck_name)
	var display_name := deck_name.strip_edges()
	var payload := _deck_payload(display_name if not display_name.is_empty() else safe_name,main_ids,extra_ids,side_ids)
	if _has_web_account() and not safe_name.begins_with("__"):
		return _mutate_account_decks({safe_name:payload},[])
	var ls_ok := false
	if OS.has_feature("web"):
		var all_ls := _ls_read_all()
		all_ls[safe_name] = payload
		ls_ok = _ls_write_all(all_ls)

	# 确保 user://decks 目录存在
	if not DirAccess.dir_exists_absolute(_decks_dir()):
		DirAccess.make_dir_recursive_absolute(_decks_dir())
	
	var file_path: String = _decks_dir() + safe_name + ".json"
	var tmp_path: String = file_path + ".tmp"
	var json_str: String = JSON.stringify(payload, "\t")
	
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return ls_ok
	file.store_string(json_str)
	file.close()
	
	# 原子重命名
	var dir := DirAccess.open(_decks_dir())
	if dir != null:
		if dir.file_exists(safe_name + ".json"):
			dir.remove(safe_name + ".json")
		var ren_err: Error = dir.rename(safe_name + ".json.tmp", safe_name + ".json")
		return ren_err == OK or ls_ok
	
	return ls_ok

## 密语账号的正式卡组统一读账号视图，内部出战快照和离线存档保留本机读取。
static func load_deck_from_file(deck_name: String) -> Dictionary:
	var safe_name := _safe_deck_name(deck_name)
	if _has_web_account() and not safe_name.begins_with("__"):
		return _deck_info(_account_decks().get(safe_name),safe_name)
	return _load_local(safe_name,_ls_read_all())

static func _load_local(safe_name: String, local_storage: Dictionary) -> Dictionary:
	var file_path := _decks_dir() + safe_name + ".json"
	if FileAccess.file_exists(file_path):
		var file := FileAccess.open(file_path,FileAccess.READ)
		if file:
			var result := _deck_info(JSON.parse_string(file.get_as_text()),safe_name)
			if result.success: return result
	return _deck_info(local_storage.get(safe_name),safe_name)

## 旧版仅存本机的卡组在管理界面可主动载入副本，避免自动上传已从账号删除的卡组。
static func recoverable_local_decks() -> Dictionary:
	if not _has_web_account(): return {}
	var local := _ls_read_all()
	var account := _account_decks()
	var out := {}
	for name: String in _local_recovery_names(account,local,_local_deck_files()):
		var info := _load_local(name,local)
		if info.success: out[name] = info
	return out

static func _local_recovery_names(account: Dictionary, local: Dictionary, files: Array[String]) -> Array[String]:
	var names := _deck_names(local,files)
	return names.filter(func(name: String) -> bool: return not account.has(name))

## 大厅和对战入口都按构筑器的完整清单判定，备牌不洗入主卡组。
static func is_playable_save(info: Dictionary) -> bool:
	if not info.get("success", false): return false
	if not info.get("main") is Array or not info.get("extra") is Array or not info.get("side", []) is Array:
		return false
	return validate_deck(info.main, info.extra, info.get("side", [])).is_legal

## 大厅与构筑器用同一份选择。内部快照不在可选存档中。
static func resolve_saved_deck_name(preferred: String) -> String:
	var saved := list_saved_decks()
	if not preferred.is_empty() and _safe_deck_name(preferred) in saved:
		return preferred
	return saved[0] if not saved.is_empty() else ""

## 枚举正式卡组。账号视图覆盖浏览器旧存档，内部快照不参与枚举。
static func list_saved_decks() -> Array[String]:
	if _has_web_account(): return _deck_names(_account_decks())
	return _deck_names(_ls_read_all(),_local_deck_files())

static func _deck_names(storage: Dictionary, files: Array[String] = []) -> Array[String]:
	var names := files.duplicate()
	for key: Variant in storage:
		var name := str(key)
		if name not in names and not name.begins_with("__"): names.append(name)
	names.sort()
	return names

static func _local_deck_files() -> Array[String]:
	var names: Array[String] = []
	var dir := DirAccess.open(_decks_dir())
	if not dir: return names
	for file: String in dir.get_files():
		if file.ends_with(".json") and not file.begins_with("__"):
			names.append(file.trim_suffix(".json"))
	return names

## 获取所有已存卡组详细信息
static func list_saved_decks_detailed() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for base_name: String in list_saved_decks():
		var info := load_deck_from_file(base_name)
		if info.get("success", false):
			var main_arr: Array = info.get("main", [])
			var extra_arr: Array = info.get("extra", [])
			var side_arr: Array = info.get("side", [])
			var val := validate_deck(main_arr, extra_arr, side_arr)
			list.append({
				"file_key": base_name,
				"name": str(info.get("deck_name", base_name)),
				"main_count": main_arr.size(),
				"extra_count": extra_arr.size(),
				"side_count": side_arr.size(),
				"saved_at": str(info.get("saved_at", "")),
				"is_legal": bool(val.get("is_legal", false)),
			})
	return list

## 重命名已存卡组
static func rename_deck_file(old_name: String, new_name: String) -> bool:
	var clean_new := _safe_deck_name(new_name)
	if clean_new.is_empty() or clean_new.begins_with("__"):
		return false
	var loaded := load_deck_from_file(old_name)
	if not loaded.get("success", false):
		return false
	var clean_old := _safe_deck_name(old_name)
	if _has_web_account() and not clean_old.begins_with("__"):
		var replacement := _deck_payload(clean_new,loaded.main,loaded.extra,loaded.get("side",[]))
		return _mutate_account_decks({clean_new:replacement},[] if clean_old == clean_new else [clean_old])
	if not save_deck_to_file(clean_new, loaded.main, loaded.extra, loaded.get("side", [])):
		return false
	if clean_old != clean_new:
		delete_deck_file(clean_old)
	return true

## 生成不重名的默认卡组名称（如：我的卡组 1、我的卡组 2）
static func next_available_deck_name(prefix: String = "我的卡组") -> String:
	var existing := list_saved_decks()
	var idx := 1
	while idx < 999:
		var cand := "%s %d" % [prefix, idx]
		if not existing.has(_safe_deck_name(cand)):
			return cand
		idx += 1
	return "%s %d" % [prefix, Time.get_unix_time_from_system()]

## 删除已存卡组
static func delete_deck_file(deck_name: String) -> bool:
	var safe_name := _safe_deck_name(deck_name)
	if _has_web_account() and not safe_name.begins_with("__"):
		if not _account_decks().has(safe_name): return false
		return _mutate_account_decks({},[safe_name])
	var ok := false
	if OS.has_feature("web"):
		var all_ls := _ls_read_all()
		if all_ls.has(safe_name):
			all_ls.erase(safe_name)
			ok = _ls_write_all(all_ls)
	var file_name := safe_name + ".json"
	var file_path: String = _decks_dir() + file_name
	if FileAccess.file_exists(file_path):
		var dir := DirAccess.open(_decks_dir())
		if dir != null:
			ok = (dir.remove(file_name) == OK) or ok
	return ok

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
		"M8 · 星武装机": _m8_morph_pack(),
		"M8 · 轩辕变幻": _m8_sers_pack(),
		"M8 · 天机": _m8_fantasy_pack(),
		"S12 · 迪亚比露（项目试玩）": { "main": _s12_diabiel_main(), "extra": [] },
		"S11-A · 天马骑士团": _list_pack(["S11-A01","S11-A02","S11-A03","S11-A04","S11-A05","S11-A06","S11-A07","S11-A08","S11-A09","S11-A10","S11-A11","S11-A12","S11-A13","S11-A14","S11-A15","S11-A16","S11-A17"]),
		"S11-B · 斯罗战团": _list_pack(["S11-B01","S11-B02","S11-B03","S11-B04","S11-B05","S11-B06","S11-B07","S11-B08","S11-B09","S11-B10","S11-B11","S11-B12","S11-B13","S11-B14","S11-B15","S11-B16","S11-B17"]),
		"S11-C · 符文学院": _list_pack(["S11-C-20","S11-C00","S11-C01","S11-C02","S11-C03","S11-C04","S11-C05","S11-C06","S11-C07","S11-C08","S11-C09","S11-C10","S11-C11","S11-C13","S11-C14","S11-C15","S11-C16"]),
		"S11-D · 女武神英灵": _list_pack(["S11-D01","S11-D02","S11-D03","S11-D04","S11-D05","S11-D06","S11-D07","S11-D08","S11-D09","S11-D10","S11-D11","S11-D12","S11-D13","S11-D14","S11-D15","S11-D16","S11-D17"]),
		"C1 · 血族联动": _c1_pack(),
		"G1 · 升龙柏骥": _g1_pack(),
		"G2 · 火光精选": _g2_pack(),
		"M13 · 赤炎精选": _m13_pack(),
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

static func _m8_morph_pack() -> Dictionary:
	# 严格合法的纯 M8 星武装机/变形师主题（移除带『昼夜行者』与『S·E·R·S』限定的冲突卡）
	var p := _m_series_pack("M8", [11,12,13,14,15,16,17,28,32,33,43,44,45,46,47,48,55])
	p.extra = ["M8-23","M8-67","M8-68","M8-80"]
	return p

static func _m8_sers_pack() -> Dictionary:
	# 严格合法的纯 S·E·R·S 限定主题
	var p := _m_series_pack("M8", [1,2,3,4,5,6,29,30,31,40,41,42,52,53,54,71,74])
	p.extra = ["M8-67","M8-68","M8-80"]
	return p

static func _m8_fantasy_pack() -> Dictionary:
	# 严格合法的纯 幻典战灵 限定主题（Fantasy Device 魔法严格不超过 6 张上限）
	var p := _m_series_pack("M8", [18,19,20,21,22,34,35,36,37,38,56,58,59,60,74,79,100])
	p.extra = ["M8-23","M8-67","M8-68","M8-80"]
	return p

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

static func _g1_pack() -> Dictionary:
	var ids: Array[String] = []
	for num in [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17]:
		for copy in 3:
			ids.append("G1-%02d" % num)
	return {"main": ids, "extra": []}

static func _g2_pack() -> Dictionary:
	var ids: Array[String] = []
	for num in [1,2,4,5,6,7,8,9,10,100,101,102,103,109,110,114,117]:
		for copy in 3:
			ids.append("G2-%02d" % num if num < 100 else "G2-%d" % num)
	return {"main": ids, "extra": []}

static func _c1_pack() -> Dictionary:
	# C1-06 血腥夜愿·VII·战车 为【额外构筑】，依白皮书 924.2 置入额外卡组；主卡组补 C1-16 头翅。
	var main_pack := _list_pack(["C1-01","C1-02","C1-03","C1-04","C1-05","C1-16","C1-07","C1-08","C1-09","C1-10","C1-11","C1-12","C1-13","C1-14","C1-15","C1-17","C1-18"])
	main_pack.extra = ["C1-06","C1-06","C1-06"]
	return main_pack

static func _m13_pack() -> Dictionary:
	# M13-03 / M13-05 为【额外构筑】，依白皮书 924.2 置入额外卡组；主卡组补 M13-18 / M13-19。
	var main_pack := _m_series_pack("M13", [1,2,4,6,7,8,9,10,11,12,13,14,15,16,17,18,19])
	main_pack.extra = ["M13-03","M13-03","M13-03","M13-05","M13-05","M13-05"]
	return main_pack

static func _m_series_pack(series: String, numbers: Array) -> Dictionary:
	var ids: Array[String] = []
	for num: int in numbers:
		for copy in 3:
			ids.append("%s-%02d" % [series, num])
	return {"main": ids, "extra": []}

static func _list_pack(card_ids: Array) -> Dictionary:
	var ids: Array[String] = []
	for cid: String in card_ids:
		for copy in 3:
			ids.append(cid)
	return {"main": ids, "extra": []}
