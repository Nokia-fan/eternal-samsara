extends RefCounted

## 幻典战灵的跨区起动。箭头右侧的移出在效果结算时执行（826.4）。
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const Rules := preload("res://core/StoneRules.gd")
const MAGIC := [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]
const SUPPORT := {
	"M9-27":"起动 · 地2无2，从额外放置亚历山大，法力石少于对方时免门槛",
	"M11-13":"起动 · 风2无2，移出己墓两张魔法，从手牌或额外放置有两张同属性法力石的妖精战魂",
	"M11-16":"起动 · 风2无2，移出己墓两张魔法，从额外放置水族战魂",
	"M11-30":"己方回合起动 · 移出对方墓地1张，放置+2/+2指示物",
	"M11-52":"规则 · 有F·R战魂时移出己墓鬼谷子·阳和两张魔法，从额外放置",
	"M12-28":"规则 · 地2无1，舍弃手牌中王战魂，从手牌放置武则天并抽1张",
	"SP-97":"对方回合规则 · 地2无1，将己墓3费以下地战魂移回卡组底，从额外放置",
	"M13-02":"起动 · 火2，复活己墓6攻以上亡灵战魂，须有同属性法力石2张",
	"M13-42":"起动 · 光2无2，移出己墓非额外战魂，从手牌或额外放置有2张同属性法力石的植物战魂",
	"M13-43":"起动 · 暗2，移出手牌或己墓的天使、堕天使或幻典战灵战魂，抽1并可破坏魔法",
}

static func handles(c: CardData) -> bool:
	return c != null and c.id in SUPPORT

static func support(c: CardData) -> String:
	return SUPPORT.get(c.id,"") if c else ""

static func _key(u: UnitInstance, id: String) -> String:
	return "%s:activate:%d" % [id,u.get_instance_id()]

static func _name(c: CardData) -> String:
	return "%s（%s）" % [c.card_name,c.id]

## 规则式放置不入链、不占手牌部署次数。先给出可完成的费用，再选择战位。
static func _can_place(s: GameState, p: int, c: CardData, zone: String) -> bool:
	if not s.has_priority(p) or not s.boards[p].allows_unit(c): return false
	if not s.boards[p].attack_slots.has(null) and not s.boards[p].defense_slots.has(null): return false
	if c.id == "M12-28":
		if zone != "hand" or c not in s.hand[p]: return false
	elif zone not in ["extra","extra_deck"] or c not in s.extra_deck[p]: return false
	if c.id == "M11-52":
		if not s.can_exile_grave(p): return false
		for u: UnitInstance in s.boards[p].face_up_units():
			if u.card_data.card_type == SPIRIT and "F·R" in u.card_data.card_name: return true
		return false
	if c.id == "SP-97" and s.active_player_id == p: return false
	return c.id in ["M12-28","SP-97"] and s.available_mana(p).count(Enums.Element.EARTH) >= 2 and s.mana_count(p) >= 3

static func zone_options(s: GameState, p: int, c: CardData, zone: String) -> Dictionary:
	if not c or not _can_place(s,p,c,zone): return {}
	var costs := {}
	match c.id:
		"M12-28":
			for card: CardData in s.hand[p]:
				if card != c and card.card_type == SPIRIT and "王" in card.subtypes:
					costs["舍弃"+_name(card)+"，放置并抽1张"] = [card]
		"SP-97":
			for card: CardData in s.graveyard[p]:
				if card.card_type == SPIRIT and card.primary_element == Enums.Element.EARTH and card.total_cost <= 3:
					costs["将己墓"+_name(card)+"移回卡组底并放置"] = [card]
		"M11-52":
			for card: CardData in s.graveyard[p]:
				if card.card_name != "鬼谷子·阳": continue
				for pair: Array in _spell_pairs(s,p):
					costs["移出鬼谷子·阳、%s、%s并放置" % [_name(pair[0]),_name(pair[1])]] = [card,pair[0],pair[1]]
	var options := {}
	for label: String in costs:
		var command := Rules.Command.new(_summon.bind(s,p,c,zone,costs[label]))
		options["规则 · "+label] = command.as_callable()
	return options

static func _summon(s: GameState, p: int, c: CardData, zone: String, cost: Array) -> Dictionary:
	if not _can_place(s,p,c,zone): return {}
	var source := s.extra_deck[p]
	var after := Callable()
	match c.id:
		"M12-28":
			if not s.discard_card(p,cost[0]): return {}
			source = s.hand[p]
			after = s.draw_card.bind(p)
		"SP-97":
			if cost[0] not in s.graveyard[p]: return {}
			s.graveyard[p].erase(cost[0])
			s.deck[p].append(cost[0])
		"M11-52":
			for card: CardData in cost:
				if s.graveyard[p].count(card) < cost.count(card): return {}
			for card: CardData in cost:
				if not s.move_card_to_removed(p,card,"graveyard"): return {}
	return PrintDuel.placement_options(s,p,c,source,false,after)

static func activation_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not u or not handles(u.card_data) or u.effects_suppressed_this_turn: return {}
	var p := u.owner_id
	var c := u.card_data
	var b := s.boards[p]
	if not s.has_priority(p) or u not in b.face_up_units(): return {}
	if s.used.has(_key(u,c.id)) or s.effect_chain.has_pending(c,"",p,"field",u): return {}
	var mana := s.available_mana(p)
	var options := {}
	if c.id in ["M11-13","M11-16","M13-42"] and not s.can_exile_grave(p): return {}
	if c.id == "M11-30" and not s.can_exile_grave(1-p,p): return {}
	if c.id in ["M9-27","M11-13","M11-16","M13-02","M13-42"] and not b.attack_slots.has(null) and not b.defense_slots.has(null): return {}
	match c.id:
		"M9-27":
			if s.mana_zone[p].size() >= s.mana_zone[1-p].size() and (mana.count(Enums.Element.EARTH) < 2 or s.mana_count(p) < 4): return {}
			for target: CardData in s.extra_deck[p]:
				if "亚历山大" in target.card_name and b.allows_unit(target):
					options["从额外放置"+_name(target)] = _alexander.bind(s,u,target)
		"M11-13","M11-16":
			if s.mana_count(p,Enums.Element.WIND) < 2 or s.mana_count(p) < 4: return {}
			var targets := {}
			if c.id == "M11-13":
				for card: CardData in s.hand[p]:
					if _matches(s,p,card,"妖精"):
						targets["从手牌放置妖精"] = null
						break
			for target: CardData in s.extra_deck[p]:
				if c.id == "M11-13":
					if not _matches(s,p,target,"妖精"): continue
				elif target.card_type != SPIRIT or "水族" not in target.subtypes or not b.allows_unit(target): continue
				targets["从额外放置"+_name(target)] = target
			if targets.is_empty(): return {}
			for pair: Array in _spell_pairs(s,p):
				for label: String in targets:
					var cost := "移出己墓 %s、%s · " % [_name(pair[0]),_name(pair[1])]
					options[cost+label] = _fisher.bind(s,u,c.id,pair[0],pair[1],targets[label])
		"M11-30":
			if s.active_player_id != p: return {}
			for card: CardData in s.graveyard[1-p]:
				options["移出对方墓地 · "+_name(card)+" · +2/+2指示物"] = _bear.bind(s,u,card)
		"M13-02":
			if mana.count(Enums.Element.FIRE) < 2: return {}
			for card: CardData in s.graveyard[p]:
				if _matches(s,p,card,"亡灵") and card.attack_power >= 6:
					options["从己方墓地放置 · "+_name(card)] = _hela.bind(s,u,card)
		"M13-42":
			if mana.count(Enums.Element.LIGHT) < 2 or s.mana_count(p) < 4: return {}
			var has_hand := false
			for plant: CardData in s.hand[p]:
				if _matches(s,p,plant,"植物"):
					has_hand = true
					break
			for card: CardData in s.graveyard[p]:
				if card.card_type != SPIRIT or card.is_extra_deck: continue
				var label := "移出己墓 "+_name(card)
				if has_hand:
					options[label+" · 从手牌放置植物"] = _plant.bind(s,u,card,null)
				for plant: CardData in s.extra_deck[p]:
					if _matches(s,p,plant,"植物"):
						options[label+" · 从额外放置"+_name(plant)] = _plant.bind(s,u,card,plant)
		"M13-43":
			if mana.count(Enums.Element.DARK) < 2: return {}
			for card: CardData in s.hand[p]:
				if _can_exile(card):
					_lucifer_options(s,u,null,options)
					break
			for card: CardData in s.graveyard[p]:
				if s.can_exile_grave(p) and _can_exile(card): _lucifer_options(s,u,card,options)
	return options

static func _use(s: GameState, u: UnitInstance, id: String) -> bool:
	var key := _key(u,id)
	if not s.can_resolve_effect_for(u.owner_id) or s.used.has(key): return false
	if not s.effect_chain.is_resolving and (u.card_data.id != id or activation_options(s,u).is_empty()): return false
	s.used[key] = true
	return true

static func _matches(s: GameState, p: int, card: CardData, tag: String) -> bool:
	return card.card_type == SPIRIT and tag in card.subtypes and s.available_mana(p).count(card.primary_element) >= 2 and s.boards[p].allows_unit(card)

static func _spell_pairs(s: GameState, p: int) -> Array:
	var spells: Array[CardData] = []
	var pairs := []
	for card: CardData in s.graveyard[p]:
		if card.card_type not in MAGIC: continue
		for first: CardData in spells: pairs.append([first,card])
		spells.append(card)
	return pairs

static func _alexander(s: GameState, u: UnitInstance, target: CardData) -> Dictionary:
	if not _use(s,u,"M9-27"): return {}
	return PrintDuel.placement_options(s,u.owner_id,target,s.extra_deck[u.owner_id])

static func _fisher(s: GameState, u: UnitInstance, id: String, first: CardData, second: CardData, target: CardData) -> Dictionary:
	if not _use(s,u,id): return {}
	var p := u.owner_id
	# 826.2。响应中只剩一张时仍移出它，但不能继续放置。两张同名卡也要各移出一次。
	var a := s.move_card_to_removed(p,first,"graveyard")
	var b := s.move_card_to_removed(p,second,"graveyard")
	if not a or not b: return {}
	if id == "M11-13" and not target:
		var choices := {}
		for card: CardData in s.hand[p]:
			if _matches(s,p,card,"妖精"): choices.merge(PrintDuel.placement_options(s,p,card,s.hand[p]))
		return choices
	if id == "M11-13" and not _matches(s,p,target,"妖精"): return {}
	return PrintDuel.placement_options(s,p,target,s.extra_deck[p])

static func _bear(s: GameState, u: UnitInstance, card: CardData) -> void:
	if not _use(s,u,"M11-30") or not s.move_card_to_removed(1-u.owner_id,card,"graveyard"): return
	if u not in s.boards[u.owner_id].face_up_units(): return
	# 828.7。指示物随在场实例保留，不能计入换回合时扣除的临时修正。
	u.current_ap += 2
	u.current_dp += 2
	u.max_dp += 2

static func _hela(s: GameState, u: UnitInstance, target: CardData) -> Dictionary:
	if not _use(s,u,"M13-02"): return {}
	var p := u.owner_id
	if not _matches(s,p,target,"亡灵") or target.attack_power < 6: return {}
	return PrintDuel.placement_options(s,p,target,s.graveyard[p])

static func _plant(s: GameState, u: UnitInstance, card: CardData, extra: CardData) -> Dictionary:
	if not _use(s,u,"M13-42"): return {}
	var p := u.owner_id
	if not s.move_card_to_removed(p,card,"graveyard"): return {}
	if extra:
		if not _matches(s,p,extra,"植物"): return {}
		return PrintDuel.placement_options(s,p,extra,s.extra_deck[p])
	var out := {}
	for plant: CardData in s.hand[p]:
		if _matches(s,p,plant,"植物"):
			out.merge(PrintDuel.placement_options(s,p,plant,s.hand[p]))
	return out

static func _can_exile(c: CardData) -> bool:
	return c.card_type == SPIRIT and ("天使" in c.subtypes or "堕天使" in c.subtypes or "幻典战灵" in c.subtypes)

## 303.2、303.4。宣言时指定公开的魔法，手牌仅指定区域，在结算中再挑选具体卡牌。
static func _lucifer_options(s: GameState, u: UnitInstance, dead: CardData, out: Dictionary) -> void:
	var p := u.owner_id
	var label := ("移出己墓 "+_name(dead) if dead else "移出1张手牌")+" · 抽1张"
	for owner: int in [1-p,p]:
		var board := s.boards[owner]
		for slot in board.magic_slots.size():
			var magic: CardData = board.magic_effect_target(slot,u.card_data,owner != p)
			if not magic or magic.card_type not in MAGIC: continue
			var action := "并破坏%s魔法%d · %s" % ["己方" if p == owner else "对方",slot+1,magic.card_name]
			out[label+action] = _lucifer.bind(s,u,dead,owner,slot,board.magic_generation[slot])
	out[label+"，不破坏魔法"] = _lucifer.bind(s,u,dead,p,-1,0)

static func _lucifer(s: GameState, u: UnitInstance, dead: CardData, owner: int, slot: int, generation: int) -> Dictionary:
	if not _use(s,u,"M13-43"): return {}
	var p := u.owner_id
	if dead:
		_exile_draw(s,p,dead,"graveyard",owner,slot,generation)
		return {}
	var out := {}
	for card: CardData in s.hand[p]:
		if _can_exile(card):
			out["移出手牌 · "+_name(card)] = _exile_draw.bind(s,p,card,"hand",owner,slot,generation)
	return out

static func _exile_draw(s: GameState, p: int, card: CardData, zone: String, owner: int, slot: int, generation: int) -> void:
	if not s.move_card_to_removed(p,card,zone): return
	if not s.draw_card(p) or slot < 0: return
	var b := s.boards[owner]
	if b.magic_generation[slot] == generation and b.magic_effect_target(slot,null,owner != p):
		s.send_magic_to_grave(owner,b.remove_magic(slot))
