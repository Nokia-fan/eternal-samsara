extends RefCounted

const Command := preload("res://core/StoneRules.gd").Command
const Zones := preload("res://core/G2Zones.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const FUSIONS := {
	"M9-45": ["石像鬼莱娜", Enums.Element.EARTH, 2],
	"M9-46": ["蔷薇女妖洛莉", Enums.Element.EARTH, 2],
	"M10-25": ["无头骑士璐", Enums.Element.WIND, 2],
	"M10-27": ["鸦天狗朱美", Enums.Element.WIND, 2],
	"M10-30": ["翼虫战士达拉", Enums.Element.WIND, 2],
	"M10-43": ["牛头人美乐桃", Enums.Element.EARTH, 2],
	"M10-57": ["僵尸郑樱", Enums.Element.DARK, 4],
	"M10-59": ["木乃伊尼斯", Enums.Element.DARK, 4],
	"M10-61": ["骷髅兵舒帕", Enums.Element.DARK, 4],
	"M11-19": ["镰鼬遥希", Enums.Element.WIND, 2],
	"M11-36": ["夜曲精灵—艾伦", Enums.Element.LIGHT, 2],
	"M11-38": ["镜魔伊须", Enums.Element.LIGHT, 2],
	"M11-40": ["堕天使优拉姆", Enums.Element.LIGHT, 2],
	"M11-42": ["圣剑修女莎蕾丝", Enums.Element.LIGHT, 2],
	"M11-59": ["暗夜小丑瑟科丝", Enums.Element.DARK, 4],
	"M12-13": ["八触雅欣", Enums.Element.WATER, 2],
	"M12-14": ["史莱姆蒂蔻", Enums.Element.WATER, 2],
	"M12-15": ["美人鱼茵泰丝", Enums.Element.WATER, 2],
	"M12-16": ["雪女凛香", Enums.Element.WATER, 2],
	"M14-07": ["地狱萌犬之王—卡姆", Enums.Element.FIRE, 2],
	"M14-09": ["神灯魔女—桑赫莱扎德", Enums.Element.FIRE, 2],
	"M14-11": ["陶娃娃—玖玖", Enums.Element.FIRE, 2],
	"SP-152": ["火精灵—法尔", Enums.Element.FIRE, 2],
	"SP-53": ["勇者熊绅士", Enums.Element.EARTH, 2],
	"SP-72": ["南瓜人偶美美", Enums.Element.DARK, 4],
	"SP-80": ["死神薛莎", Enums.Element.DARK, 4],
	"SP-81": ["鹰身女妖玛姬", Enums.Element.WIND, 2],
	"SP-96": ["圣骑熊绅士", Enums.Element.LIGHT, 2],
}
const SHIPS := {
	"M10-14": ["R00—潜龙", 4],
	"M10-15": ["J81R—银影", 3],
}

static func handles(card: CardData) -> bool:
	return card != null and (FUSIONS.has(card.id) or SHIPS.has(card.id) or card.id in ["M11-46","M9-23"])

static func options(s: GameState, p: int, card: CardData) -> Dictionary:
	if card and card.id == "M11-46": return preload("res://core/Sinfi.gd").extra_options(s,p,card)
	if card and card.id == "M9-23": return preload("res://core/ElementAndWind.gd").extra_options(s,p,card)
	if not _available(s,p,card): return {}
	if SHIPS.has(card.id): return _ship_options(s,p,card)
	return _fusion_options(s,p,card)

static func _available(s: GameState, p: int, card: CardData) -> bool:
	if not handles(card) or not s.has_priority(p) or card not in s.extra_deck[p]: return false
	if not s.can_enter_from(p,card,"extra") or not s.boards[p].allows_unit(card): return false
	if SHIPS.has(card.id):
		return s.active_player_id != p and s.mana_count(p) >= int(SHIPS[card.id][1]) and s.mana_count(p,Enums.Element.WATER) >= 2
	if s.boards[p].has_card_name_containing("夜月共鸣"): return false
	return s.mana_count(p) >= 4 and s.mana_count(p,FUSIONS[card.id][1]) >= int(FUSIONS[card.id][2])

static func _can_return(s: GameState, p: int, card: CardData, unit: UnitInstance) -> bool:
	return unit in s.boards[p].face_up_units() and unit.card_data.card_type == SPIRIT \
		and not unit.card_data.is_extra_deck and not s.exile_on_leave.has(unit) and not unit.is_destroyed() \
		and unit.allows_effect(p,card,false,"rule") and not s.blocks_effect_move(unit,p,card) \
		and not Zones.blocks_return(s,unit,s.deck[p])

static func _fusion_options(s: GameState, p: int, card: CardData) -> Dictionary:
	var out := {}
	var board := s.boards[p]
	for base: UnitInstance in board.face_up_units():
		if not _can_return(s,p,card,base) or "菲斯特" not in base.card_data.card_name: continue
		for partner: UnitInstance in board.face_up_units():
			if base == partner or partner.card_data.card_name != FUSIONS[card.id][0] or not _can_return(s,p,card,partner): continue
			for zone: Enums.ZoneType in [DEF,ATK]:
				for slot in 3:
					if not _slot_available(board,zone,slot,base,partner): continue
					var label := "用 %s、%s · %s" % [_material(base),_material(partner),PrintDuel.placement_label(card,zone,slot)]
					out[label] = Command.new(_place_fusion.bind(s,p,card,base,partner,zone,slot,s.current_turn)).as_callable()
	return out

static func _slot_available(board: BoardState, zone: Enums.ZoneType, slot: int, first: UnitInstance, second: UnitInstance) -> bool:
	var occupant: UnitInstance = (board.attack_slots if zone == ATK else board.defense_slots)[slot]
	return occupant == null or occupant in [first,second]

static func _material(unit: UnitInstance) -> String:
	return "%s（%s%d）" % [unit.card_data.card_name,"攻" if unit.current_zone == ATK else "防",unit.slot_index+1]

static func _place_fusion(s: GameState, p: int, card: CardData, base: UnitInstance, partner: UnitInstance, zone: Enums.ZoneType, slot: int, turn: int) -> void:
	if turn != s.current_turn or not _available(s,p,card): return
	if not _can_return(s,p,card,base) or not _can_return(s,p,card,partner): return
	if "菲斯特" not in base.card_data.card_name or partner.card_data.card_name != FUSIONS[card.id][0]: return
	if not _slot_available(s.boards[p],zone,slot,base,partner): return
	if not s.leave_field(base,s.deck[p],null,false,false,p): return
	if not s.leave_field(partner,s.deck[p],null,false,false,p): return
	_place(s,p,card,zone,slot)

static func _ship_options(s: GameState, p: int, card: CardData) -> Dictionary:
	var out := {}
	for source: String in ["hand","graveyard"]:
		var pile := s.hand[p] if source == "hand" else s.graveyard[p]
		for material: CardData in pile:
			if not _ship_material(s,p,card,material,source): continue
			for zone: Enums.ZoneType in [DEF,ATK]:
				for slot in 3:
					if not s.boards[p].is_slot_empty(zone,slot): continue
					var label := "移出%s · %s（%s） · %s" % ["手牌" if source == "hand" else "墓地",material.card_name,material.id,PrintDuel.placement_label(card,zone,slot)]
					out[label] = Command.new(_place_ship.bind(s,p,card,material,source,zone,slot,s.current_turn)).as_callable()
	return out

static func _ship_material(s: GameState, p: int, card: CardData, material: CardData, source: String) -> bool:
	if material.card_type != Enums.CardType.VEHICLE or material.card_name != SHIPS[card.id][0]: return false
	if source == "hand": return material in s.hand[p]
	return material in s.graveyard[p] and s.can_exile_grave(p,p) and s.can_move_grave(p,material,"removed",p)

static func _place_ship(s: GameState, p: int, card: CardData, material: CardData, source: String, zone: Enums.ZoneType, slot: int, turn: int) -> void:
	if turn != s.current_turn or not _available(s,p,card): return
	if not s.boards[p].is_slot_empty(zone,slot) or not _ship_material(s,p,card,material,source): return
	if s.move_card_to_removed(p,material,source): _place(s,p,card,zone,slot)

static func _place(s: GameState, p: int, card: CardData, zone: Enums.ZoneType, slot: int) -> void:
	PrintDuel._place_by_effect(s,p,card,s.extra_deck[p],zone,slot,false,s.rule_action_resolved.bind(p))
