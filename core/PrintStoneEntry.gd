extends RefCounted

## 只处理“此卡进场”与“此卡使用进场”。其他灵石时点不在放石时抢跑。
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const MAGIC := [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]
const EARTH := Enums.Element.EARTH
const WIND := Enums.Element.WIND
const FIRE := Enums.Element.FIRE
const DARK := Enums.Element.DARK
const FANTASY_ELEMENTS := {
	"G2-224":"光","GG2015-04":"全部","GG2015-04v2":"全部","GG2015-09":"全部","GG2015-09v2":"全部",
	"M8-74":"水","M8-79":"风","M8-91":"暗","M9-70":"火","M9-83":"地","M9-95":"光",
	"M10-64":"火风","M10-73":"暗水","SP-101":"光暗","SP-102":"水地","SP-137":"光火","SP-91":"暗风",
	"SP-90":"地火","SP-136":"火暗",
}
const SEARCH_TOP := {
	"P1-103":8,"M8-01":10,"M8-02":10,"M9-12":10,"M9-17":10,"M9-47":10,
	"M5-66":7,"M5-66v1":7,"P2-22":0,"SP-127":0,"SP-52":0,"SP-50":0,"M7-15":0,
	"SP-17":0,"P3-X21":0,"M9-01":0,"G2-81":0,"P2-34":10,
}

static func entry_line(c: CardData, played: bool) -> String:
	if not c or "灵石" not in c.effect_text: return ""
	for line: String in c.effect_text.split("\n"):
		if "灵石" not in line: continue
		if "此卡进场时" in line or (played and "此卡使用进场时" in line):
			return line
	return ""

static func is_device(c: CardData) -> bool:
	return c != null and c.id in FANTASY_ELEMENTS

static func has_search(c: CardData) -> bool:
	return c.id in SEARCH_TOP or is_device(c)

## 沙和尚保护的是对方卡组。魔法区使用和法力区使用均不能绕过此免疫。
static func deck_immune_to_magic_and_stones(s: GameState, p: int) -> bool:
	for u: UnitInstance in s.boards[1-p].face_up_units():
		if u.card_data.id == "P2-16" and not u.effects_suppressed_this_turn: return true
	return false

static func choices(s: GameState, p: int, c: CardData, played: bool, from_stone: bool = false) -> Dictionary:
	if not c or s.is_game_over: return {}
	var line := entry_line(c,played)
	if line.is_empty(): return {}
	var options := {}
	var m := s.available_mana(p)
	var hand := s.hand_for_stone(p) if from_stone else s.hand[p]
	var magic_entry := not from_stone and is_device(c)
	if has_search(c):
		if (from_stone or c.card_type in MAGIC) and deck_immune_to_magic_and_stones(s,p): return {}
		if c.id == "G2-81" and not preload("res://core/M23Effects.gd").meets(s,p,{EARTH:2}): return {}
		if c.id in ["SP-52","P2-34"] and m.count(EARTH) < 2: return {}
		if c.id == "P2-34" and s.mana_count(p) < 3: return {}
		if c.id in ["P2-34","G2-81"] and s.boards[p].sea_replaces_magic: return {}
		var top := int(SEARCH_TOP.get(c.id,10))
		var label := "检视牌库顶 %d 张" % top if top else "检视牌库"
		if c.id == "P1-103": label += " · 水属性「三国」「武将」战魂"
		var prefix := "魔法触发 · " if magic_entry else "灵石触发 · "
		options[prefix + label] = _start_search.bind(s,p,c,top,from_stone)
	elif c.id == "M8-63":
		for cost: CardData in hand:
			if cost.card_type in MAGIC and "魔法剑" in cost.subtypes:
				options["舍弃 %s · 抽一张牌" % cost.card_name] = _discard_draw.bind(s,p,cost)
	elif c.id in ["M11-24","P2-96","GG2015-06"]:
		if c.id == "GG2015-06" and (s.mana_count(p,Enums.Element.WIND) < 2 or s.available_mana(p).count(Enums.Element.DARK) < 2): return {}
		var count := 1 if c.id == "M11-24" else (2 if c.id == "P2-96" else 3)
		options["灵石进场 · 抽 %d 张牌" % count] = _draw.bind(s,p,count)
	elif c.id in ["P3-S04","P1-06"]:
		if s.mana_count(p) < 4 or m.count(FIRE) < 2: return {}
		for ally: CardData in hand:
			if ally.card_type != SPIRIT: continue
			if c.id == "P3-S04" and "策士" not in ally.subtypes: continue
			if c.id == "P1-06" and ("三国" not in ally.subtypes or ally.defense_power > 4): continue
			options.merge(PrintDuel.placement_options(s,p,ally,s.hand[p],false,s.draw_card.bind(p)))
			if c.id == "P3-S04" and ally.has_ambush:
				options.merge(PrintDuel.placement_options(s,p,ally,s.hand[p],true,s.draw_card.bind(p)))
	elif c.id in ["M5-52","M14-46"]:
		if m.count(EARTH) < 2 or s.mana_count(p) < (5 if c.id == "M5-52" else 4): return {}
		options = _revive(s,p,c.id == "M5-52",false)
	elif c.id == "P2-17":
		for dead: CardData in s.graveyard[p]:
			if dead.card_type == SPIRIT and "行者" in dead.subtypes:
				options["移回手牌 · 墓地 · "+dead.card_name] = _recover.bind(s,p,dead)
		for ally: UnitInstance in s.boards[p].face_up_units():
			if ally.card_data != c and ally.card_data.card_type == SPIRIT and "行者" in ally.card_data.subtypes:
				options["移回手牌 · "+PrintDuel.Stones._label(p,ally)] = s.leave_field.bind(ally,s.hand[p])
	elif c.id == "M8-42":
		for cost: CardData in hand:
			if cost.card_type in MAGIC and "星武技" in cost.subtypes:
				options["展示并放到卡组底 · "+cost.card_name] = _return_and_search.bind(s,p,c,cost)
	elif c.id == "P2-33":
		if s.mana_count(p) < 3 or m.count(EARTH) < 2: return {}
		options = _magic_options(s,p,c,hand)
	elif c.id == "M7-22":
		if m.count(DARK) < 2 or m.count(EARTH) < 2: return {}
		var count := 0
		for ally: UnitInstance in s.boards[p].face_up_units():
			if ally.card_data.card_type == SPIRIT and "红心" in ally.card_data.card_name and ally.max_dp >= 3: count += 1
		for dead: CardData in s.graveyard[p]:
			if dead.card_type == SPIRIT and "红心" in dead.card_name and dead.defense_power >= 3: count += 1
		options = _destroy_options(s,p,c,count)
	elif c.id == "M9-20":
		if s.mana_count(p,WIND) < 2 or PrintDuel.Stones._count_trait(s.stones[p],"遗迹兽") < 2: return {}
		options = _destroy_options(s,p,c,1)
	elif c.id == "S12-A02":
		for i in s.stones[p].size():
			var stone: CardData = s.stones[p][i]
			options["破坏法力石%d · %s" % [i+1,stone.card_name]] = _replace_stone.bind(s,p,s.stone_id(p,i))
	else:
		options = CardEffectRuntime.compiled_stone_entry(s,p,c)
	if not options.is_empty() and "可以" in line:
		options["不发动 · 魔法进场" if magic_entry else "不发动 · 灵石进场"] = func() -> void: pass
	return options

static func _draw(s: GameState, p: int, count: int) -> void:
	s.draw_batch(p,count)

static func _discard_draw(s: GameState, p: int, c: CardData) -> void:
	if s.discard_card(p,c): s.draw_card(p)

static func _start_search(s: GameState, p: int, c: CardData, top: int, from_stone: bool = true) -> Dictionary:
	if (from_stone or c.card_type in MAGIC) and deck_immune_to_magic_and_stones(s,p): return {}
	var pool := s.deck[p].slice(0,top) if top > 0 else s.deck[p].duplicate()
	if c.id in ["P2-34","G2-81"]:
		var land := _magic_options(s,p,c,pool)
		if land.is_empty() and c.id == "G2-81": s.deck[p].shuffle()
		return land
	var limit := 1
	if is_device(c):
		limit = 3 if c.id in ["SP-90","SP-101","SP-102","SP-136"] else 2
		if s.mana_zone[p].size() < s.mana_zone[1-p].size():
			limit = 6 if c.id in ["GG2015-04","GG2015-04v2"] else 4
	elif c.id in ["M5-66","M5-66v1"]: limit = 7
	elif c.id == "SP-50": limit = 6
	elif c.id == "SP-17": limit = 4
	elif c.id == "M7-15": limit = 3
	elif c.id == "M7-32": limit = 2
	return _pick(s,p,c,pool,limit)

static func _matches(source: CardData, candidate: CardData) -> bool:
	var name := candidate.card_name
	var traits := candidate.subtypes
	var kind := candidate.card_type
	match source.id:
		"P1-103": return kind == SPIRIT and candidate.has_element(Enums.Element.WATER) and "三国" in traits and "武将" in traits
		"M8-01": return "河图" in traits
		"M8-02": return "星继者" in traits and "轩辕星轮" not in name
		"M9-12": return "星武技" in traits or "诸葛静" in name
		"M9-17": return "河图" in traits or "星轮" in name
		"M9-47": return "星武技" in traits or "轩辕" in name
		"M5-66","M5-66v1": return kind == SPIRIT and "矮人" in traits
		"P2-22": return name == "龙宫"
		"SP-52": return name == "传承之心"
		"SP-127": return kind == SPIRIT and ("星武装机" in traits or "爆裂星武" in traits)
		"SP-50": return kind in MAGIC and "贯索" in candidate.dedicated_target_name
		"M7-15": return kind in MAGIC and candidate.has_element(Enums.Element.WATER) and "魔法剑" in traits
		"M7-32": return "童话" in traits
		"M8-42": return kind in MAGIC and "星武技" in traits
		"M9-01": return kind in MAGIC and "星武技" in traits and candidate.has_element(FIRE)
		"P3-X21": return kind in MAGIC and "西游" in traits and candidate.is_sanctuary
		"SP-17": return kind == SPIRIT and "四灵" in traits
	if not is_device(source): return false
	var colors: String = FANTASY_ELEMENTS[source.id]
	# SP-136 印刷为「幻具战灵」，在确认官方勘误前按原文匹配。
	var tag := "幻具战灵" if source.id == "SP-136" else "幻典战灵"
	if tag not in traits: return false
	if colors == "全部": return true
	for color in 7:
		if "火水风地光暗无"[color] in colors and candidate.has_element(color): return true
	return false

static func _pick(s: GameState, p: int, source: CardData, pool: Array, left: int, names: Array = []) -> Dictionary:
	var options := {}
	if left > 0:
		for candidate: CardData in pool:
			if not _matches(source,candidate): continue
			if source.id == "SP-17" and candidate.card_name in names and names.size()+left <= 3: continue
			var label := "展示并加入手牌 · %s · %s" % [candidate.card_name,candidate.id]
			options[label] = _choose.bind(s,p,source,pool,left,candidate,names)
	if options.is_empty():
		_finish(s,p,source)
		if source.id == "M9-01" and left == 0:
			options = _destroy_options(s,p,source,1)
			if not options.is_empty(): options["不破坏对方卡牌"] = func() -> void: pass
	# 832、833。「可以」在开始前决定，开始检视且有合法对象时至少选一张。
	elif not names.is_empty() and (is_device(source) or source.id in ["M5-66","M5-66v1","SP-50","M7-32"]):
		options["结束检视并洗牌"] = _finish.bind(s,p,source)
	return preload("res://core/M23Actions.gd").once(options) if is_device(source) else options

static func _choose(s: GameState, p: int, source: CardData, pool: Array, left: int, picked: CardData, names: Array) -> Dictionary:
	if picked not in pool or picked not in s.deck[p] or left < 1: return {}
	s.deck[p].erase(picked)
	s.hand[p].append(picked)
	s.card_revealed.emit(p,picked)
	pool.erase(picked)
	if source.id == "M7-15":
		pool = pool.filter(func(other: CardData) -> bool: return other.card_name != picked.card_name)
	if picked.card_name not in names: names.append(picked.card_name)
	return _pick(s,p,source,pool,left-1,names)

static func _finish(s: GameState, p: int, source: CardData) -> void:
	s.deck[p].shuffle()
	if source.id == "M8-02": s.player_hp[p] = mini(30,s.player_hp[p]+4)

static func _revive(s: GameState, p: int, plants: bool, second: bool) -> Dictionary:
	var out := {}
	var after := _revive.bind(s,p,true,true) if plants and not second else Callable()
	for dead: CardData in s.graveyard[p]:
		if dead.card_type != SPIRIT: continue
		if plants and "植物" not in dead.subtypes: continue
		if not plants and (dead.total_cost > 4 or ("岩石" not in dead.subtypes and "遗迹兽" not in dead.subtypes)): continue
		out.merge(PrintDuel.placement_options(s,p,dead,s.graveyard[p],false,after))
	if second and not out.is_empty(): out["结束放置"] = func() -> void: pass
	return out

static func _recover(s: GameState, p: int, card: CardData) -> void:
	if card not in s.graveyard[p]: return
	s.graveyard[p].erase(card)
	s.hand[p].append(card)

static func _return_and_search(s: GameState, p: int, source: CardData, cost: CardData) -> Dictionary:
	if cost not in s.hand[p]: return {}
	s.hand[p].erase(cost)
	s.deck[p].append(cost)
	var pool := s.deck[p].filter(func(candidate: CardData) -> bool: return candidate.total_cost != cost.total_cost)
	return _pick(s,p,source,pool,2)

static func _magic_options(s: GameState, p: int, source: CardData, pool: Array) -> Dictionary:
	var out := {}
	var board := s.boards[p]
	if board.sea_replaces_magic: return out
	for spell: CardData in pool:
		if spell.card_type not in MAGIC: continue
		if source.id == "G2-81":
			if spell.card_name != "末地虫巢": continue
		elif "西游" not in spell.subtypes or spell.primary_element != EARTH: continue
		if source.id != "P2-33" and not s.can_enter_from(p,spell,"deck"): continue
		if spell.is_sanctuary and not board.sanctuary_available(): continue
		if spell.is_unique_on_field and board.has_magic_named(spell.card_name): continue
		if not spell.unique_group.is_empty() and board.has_card_name_containing(spell.unique_group,true): continue
		out["放进魔法区 · "+spell.card_name] = _place_magic.bind(s,p,source,spell)
	return out

static func _place_magic(s: GameState, p: int, source: CardData, spell: CardData) -> void:
	var pile := s.hand[p] if source.id == "P2-33" else s.deck[p]
	var board := s.boards[p]
	if spell not in pile or _magic_options(s,p,source,[spell]).is_empty() or not board.add_magic(spell):
		if source.id == "G2-81": pile.shuffle()
		return
	pile.erase(spell)
	if source.id == "G2-81": pile.shuffle()
	if source.id == "P2-33": _draw(s,p,2)

static func _destroy_options(s: GameState, p: int, source: CardData, left: int) -> Dictionary:
	var out := {}
	if left < 1: return out
	var board := s.boards[1-p]
	for target: UnitInstance in board.face_up_units():
		if target.card_data.card_type != SPIRIT: continue
		if source.id == "M9-01" and target.card_data.total_cost > 2: continue
		if source.id == "M9-20" and target.current_ap == target.card_data.attack_power and target.max_dp == target.card_data.defense_power: continue
		out["破坏 · " + PrintDuel.Stones._label(p,target)] = _destroy_unit.bind(s,p,source,target,left)
	if source.id == "M9-01":
		for i in board.magic_slots.size():
			var spell: CardData = board.magic_slots[i]
			if spell and not spell.is_sanctuary and spell.total_cost <= 2:
				out["破坏 · 对方魔法%d · %s" % [i+1,spell.card_name]] = PrintDuel.Stones._destroy_magic.bind(s,1-p,i,spell)
	return out

static func _destroy_unit(s: GameState, p: int, source: CardData, target: UnitInstance, left: int) -> Dictionary:
	if target not in s.boards[1-p].face_up_units(): return {}
	s.leave_field(target,s.graveyard[1-p],null,false,true)
	if source.id == "M9-20": _draw(s,p,2)
	var more := _destroy_options(s,p,source,left-1)
	if not more.is_empty(): more["结束破坏"] = func() -> void: pass
	return more

static func _replace_stone(s: GameState, p: int, serial: int) -> Dictionary:
	if not PrintDuel.Stones._destroy(s,p,serial): return {}
	var out := {}
	for spell: CardData in s.deck[p]:
		if spell.card_type in MAGIC and "十二功绩" in spell.subtypes:
			out["放进法力区 · "+spell.card_name] = PrintDuel.Stones._deck_stone.bind(s,p,spell)
	if out.is_empty(): s.deck[p].shuffle()
	return out
