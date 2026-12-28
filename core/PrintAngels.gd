extends RefCounted

## 209.5.d、302、601.4。选择三张材料和战位是一次规则放置。
## 选择期间只保留引用，最后一步统一复核。不会提前付费或交换优先权。
const Rule := preload("res://core/StoneRules.gd")
const Magic := preload("res://core/FieldMagic.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const IDS := ["SP-47","SP-48","G1-44"]

static func requirement(c: CardData) -> String:
	if c.id == "G1-44": return "三张本来6费以上的虚华战魂依次回底"
	if c.id == "SP-47": return "暗2 光1 任意1 · 移出手牌、战区或墓地共3张恶魔战魂"
	return "光2 暗1 · 破坏我方场上3张魔法（含结界）"

static func _demon(c: CardData) -> bool:
	return c.card_type == Enums.CardType.BATTLE_SPIRIT and "恶魔" in c.subtypes

static func _materials(s: GameState, p: int, c: CardData) -> Array[Dictionary]:
	if c.id == "SP-48": return Magic.entries(s,p)
	var out: Array[Dictionary] = []
	if c.id == "G1-44":
		for u: UnitInstance in s.boards[p].face_up_units(true):
			if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or u.card_data.total_cost < 6 or "虚华" not in u.card_data.subtypes: continue
			if u.card_data.is_extra_deck or s.exile_on_leave.has(u) or not u.allows_effect(p,c) or s.blocks_effect_move(u,p): continue
			out.append({"zone":"field","unit":u,"card":u.card_data,"label":preload("res://core/EarlyRules.gd").label(p,u)})
		return out
	for zone: String in ["graveyard","hand"]:
		if zone == "graveyard" and not s.can_exile_grave(p,p): continue
		var pile: Array = s.hand[p] if zone == "hand" else s.graveyard[p]
		for i in pile.size():
			var material: CardData = pile[i]
			if not _demon(material): continue
			out.append({"zone":zone,"index":i,"card":material,
				"label":"%s%d · %s" % ["手牌" if zone == "hand" else "墓地",i+1,material.card_name]})
	for unit: UnitInstance in s.boards[p].face_up_units(true):
		if not _demon(unit.card_data) or not unit.allows_effect(p,c) or s.blocks_effect_move(unit,p): continue
		out.append({"zone":"field","unit":unit,"card":unit.card_data,
			"label":"%s%d · %s" % ["攻击区" if unit.current_zone == ATK else "防守区",unit.slot_index+1,unit.card_data.card_name]})
	return out

static func _space(b: BoardState, materials: Array) -> bool:
	if null in b.attack_slots or null in b.defense_slots: return true
	for item: Dictionary in materials:
		if item.zone == "field": return true
	return false

static func _blocked(s: GameState, p: int, c: CardData, materials: Array, check_priority: bool) -> String:
	if s.is_game_over or not s.print_mode or c.id not in IDS or c not in s.extra_deck[p]: return "当前无法放置"
	if check_priority and not s.has_priority(p): return "获得优先权时可放置"
	if s.boards[p].has_unit_named(c.card_name): return "场上唯一 · 已有同名战魂"
	if not s.boards[p].allows_unit(c): return "当前不能进入战区"
	var mana := s.available_mana(p)
	var dark := mana.count(Enums.Element.DARK)
	var light := mana.count(Enums.Element.LIGHT)
	if c.id == "SP-47" and (dark < 2 or light < 1 or s.mana_count(p) < 4): return "需要暗2 光1 任意1"
	if c.id == "SP-48" and (light < 2 or dark < 1): return "需要光2 暗1"
	if materials.size() < 3:
		return "还缺%d张%s" % [3-materials.size(),"可移出的恶魔战魂" if c.id == "SP-47" else ("本来6费以上的虚华战魂" if c.id == "G1-44" else "可破坏的我方魔法")]
	if not _space(s.boards[p],materials): return "战区没有空位"
	return ""

static func hint(s: GameState, p: int, c: CardData) -> String:
	return _blocked(s,p,c,_materials(s,p,c),true)

static func available(s: GameState, p: int, c: CardData, check_priority: bool = true) -> bool:
	return _blocked(s,p,c,_materials(s,p,c),check_priority).is_empty()

static func choices(s: GameState, p: int, c: CardData) -> Dictionary:
	return _next(s,p,c,s.current_turn,[])

## 结界有可能同名同宿主，不能用内容相等判断两张牌为同一张。
static func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.zone != b.zone or a.card != b.card: return false
	match a.zone:
		"enchant": return is_same(a.attachment,b.attachment) and a.host == b.host
		"field": return a.unit == b.unit
		"magic": return a.index == b.index and a.generation == b.generation
		_: return a.index == b.index

static func _remaining(s: GameState, p: int, c: CardData, turn: int, selected: Array) -> Variant:
	if s.current_turn != turn: return null
	var pool := _materials(s,p,c)
	if not _blocked(s,p,c,pool,true).is_empty(): return null
	for item: Dictionary in selected:
		var i := pool.find_custom(func(entry: Dictionary) -> bool: return _same(item,entry))
		if i < 0: return null
		pool.remove_at(i)
	return pool

static func choosing_slot(action: Callable) -> bool:
	var command := action.get_object() as Rule.Command
	return command != null and not command.extend_targets.is_valid()

static func _can_place(b: BoardState, zone: Enums.ZoneType, slot: int, selected: Array) -> bool:
	if b.is_slot_empty(zone,slot): return true
	var occupied: UnitInstance = (b.attack_slots if zone == ATK else b.defense_slots)[slot]
	for item: Dictionary in selected:
		if item.zone == "field" and item.unit == occupied: return true
	return false

static func _next(s: GameState, p: int, c: CardData, turn: int, selected: Array) -> Dictionary:
	var pool: Variant = _remaining(s,p,c,turn,selected)
	if pool == null: return {}
	var out := {}
	var board := s.boards[p]
	if selected.size() < 3:
		for item: Dictionary in pool:
			var next := selected + [item]
			if next.size() == 3 and not _space(board,next): continue
			var label := "%s %d/3 · %s" % ["移出" if c.id == "SP-47" else ("置底" if c.id == "G1-44" else "破坏"),next.size(),item.label]
			out[label] = Rule.Command.new(Callable(),_next.bind(s,p,c,turn,next)).as_callable()
		return out
	for zone: Enums.ZoneType in [ATK,DEF]:
		for slot in 3:
			if not _can_place(board,zone,slot,selected): continue
			var action := _place.bind(s,p,c,turn,selected,zone,slot)
			out[PrintDuel.placement_label(c,zone,slot)] = Rule.Command.new(action).as_callable()
	return out

static func _place(s: GameState, p: int, c: CardData, turn: int, selected: Array, zone: Enums.ZoneType, slot: int) -> void:
	if selected.size() != 3 or _remaining(s,p,c,turn,selected) == null: return
	if not _can_place(s.boards[p],zone,slot,selected): return
	# 先按降序清理手牌、墓地，再处理场上离场附带的卡，保留同名副本和其他牌的顺序。
	var costs := selected.duplicate()
	if c.id != "G1-44": costs.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.get("index",-1) > b.get("index",-1))
	for item: Dictionary in costs:
		match item.zone:
			"magic","enchant": Magic.destroy(s,p,item)
			"field": s.leave_field(item.unit,s.deck[p] if c.id == "G1-44" else s.removed[p],null,false,false,p)
			_: s.move_card_to_removed(p,item.card,item.zone,item.index)
	PrintDuel._place_by_effect(s,p,c,s.extra_deck[p],zone,slot,false,Callable())
	s.rule_action_resolved(p)

static func spell_count(s: GameState, p: int) -> int:
	var n := Magic.entries(s,p,false).size()
	for c: CardData in s.graveyard[p]:
		if Magic.is_spell(c): n += 1
	return n
