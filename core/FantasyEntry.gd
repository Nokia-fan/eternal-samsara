extends RefCounted

const DamageRules := preload("res://core/FantasyDamage.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const MAGIC := [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]
const SUPPORT := {
	"M11-15":"进场时可以放置额外卡组的前鬼",
	"M12-44":"手牌中按已移出的恶魔减无属性费用，暗2进场破坏并封锁同名",
	"M9-31":"进场触发 · 暗2无1，可破坏敌方具有防守或魔法抗性的战魂",
	"M9-32":"进场触发 · 可移出己方额外卡组中两张名称含凯撒的战魂",
	"M10-17":"进场触发 · 风2，可破坏场上至多两张不具有魔法抗性的魔法",
	"M14-54":"进场触发 · 暗2，抽1张，然后可对对方玩家造成4点黑暗伤害",
}

static func handles(c: CardData) -> bool:
	return c != null and c.id in SUPPORT

static func support(c: CardData) -> String:
	return SUPPORT.get(c.id,"") if c else ""

static func entry_options(s: GameState, u: UnitInstance) -> Dictionary:
	if s.is_game_over or not u or not handles(u.card_data) or u.effects_suppressed_this_turn: return {}
	var p := u.owner_id
	if u not in s.boards[p].face_up_units(): return {}
	var mana := s.mana_zone[p]
	var choices := {}
	match u.card_data.id:
		"M11-15":
			for other: CardData in s.extra_deck[p]:
				if other.id == "M11-14": choices.merge(PrintDuel.placement_options(s,p,other,s.extra_deck[p]))
		"M12-44":
			if mana.count(Enums.Element.DARK) < 2: return {}
			for target: UnitInstance in s.boards[1-p].face_up_units():
				if not _baal_target(s,u,target): continue
				var side := "攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
				choices["破坏并封锁同名 · %s%d %s" % [side,target.slot_index+1,target.card_data.card_name]] = _baal.bind(s,u,target)
		"M9-31":
			if mana.count(Enums.Element.DARK) < 2 or mana.size() < 3: return {}
			for target: UnitInstance in s.boards[1-p].face_up_units():
				if not _can_destroy_spirit(s,p,target): continue
				var side := "攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
				choices["破坏敌方%s%d · %s" % [side,target.slot_index+1,target.card_data.card_name]] = _destroy_spirit.bind(s,p,target)
		"M9-32":
			var eligible: Array[CardData] = []
			for card: CardData in s.extra_deck[p]:
				if card.card_type != SPIRIT or "凯撒" not in card.card_name: continue
				for other: CardData in eligible:
					choices["移出额外战魂 · %s（%s）、%s（%s）" % [other.card_name,other.id,card.card_name,card.id]] = _caesar.bind(s,p,other,card)
				eligible.append(card)
		"M10-17":
			if s.mana_count(p,Enums.Element.WIND) < 2: return {}
			choices = _magic_choices(s,p)
		"M14-54":
			if mana.count(Enums.Element.DARK) < 2: return {}
			# 抽牌为必做动作。只有抽牌成功，才向玩家询问是否造成伤害。
			return {"进场 · 抽1张牌":_balor.bind(s,p)}
	if not choices.is_empty():
		choices["不发动 · "+u.card_data.card_name] = func() -> void: pass
	return choices

static func _can_destroy_spirit(s: GameState, p: int, target: UnitInstance) -> bool:
	if target not in s.boards[1-p].face_up_units() or target.card_data.card_type != SPIRIT: return false
	if target.effects_suppressed_this_turn or target.immune_to_opponent_battle_spirit_effects(): return false
	if not target.allows_effect(p,CardDatabase.get_card("M9-31")): return false
	# 已经防守过的战魂仍具有防守。只检查特殊能力，不检查当前能否宣告防守。
	if target.card_data.has_defense or target.temporary_defense or "S12-C03" in target.s12_copied_effects: return true
	return DamageRules.hannibal_applies(s,target) or maxi(target.card_data.magic_resist,target.temporary_magic_resist) > 0

static func _destroy_spirit(s: GameState, p: int, target: UnitInstance) -> void:
	if _can_destroy_spirit(s,p,target):
		s.leave_field(target,s.graveyard[1-p],null,false,true)

static func _caesar(s: GameState, p: int, a: CardData, b: CardData) -> void:
	if a not in s.extra_deck[p] or b not in s.extra_deck[p]: return
	if a == b and s.extra_deck[p].count(a) < 2: return
	for card: CardData in [a,b]:
		s.extra_deck[p].erase(card)
		s.removed[p].append(card)
		s.queue_banish_trigger(p,card,"extra_deck")

static func _baal_target(s: GameState, u: UnitInstance, target: UnitInstance) -> bool:
	var c := target.card_data
	return target in s.boards[1-u.owner_id].face_up_units() and c.card_type == SPIRIT and not c.variable_cost and c.total_cost <= 5 and target.allows_effect(target.owner_id,u.card_data)

static func _baal(s: GameState, u: UnitInstance, target: UnitInstance) -> void:
	if not _baal_target(s,u,target): return
	var owner := target.owner_id
	var name := target.card_data.card_name
	s.leave_field(target,s.graveyard[owner],null,false,true,true,_forbid_name.bind(s.boards[owner],name))

static func _forbid_name(board: BoardState, name: String) -> void:
	board.forbidden_names[name] = true

static func _magic_choices(s: GameState, p: int, wolf: bool = false, enemy_only: bool = false) -> Dictionary:
	# 最多两张。一次指定单张或一对，避免第一张离场后把新入场的牌纳入原效果。
	var options := {}
	var prior: Array[Dictionary] = []
	for side: int in [1-p,p]:
		if (wolf or enemy_only) and side == p: continue
		var board := s.boards[side]
		for slot in board.magic_slots.size():
			var card: CardData = board.magic_effect_target(slot)
			if not card or card.card_type not in MAGIC or card.magic_resist > 0: continue
			var title := "%s魔法%d · %s" % ["己方" if side == p else "对方",slot+1,card.card_name]
			var item := {"side":side,"slot":slot,"index":slot,"zone":"magic","controller":p,"generation":board.magic_generation[slot],"card":card,"title":title}
			options["破坏"+title] = _destroy_magic.bind(s,[item])
			for first: Dictionary in prior:
				options["破坏%s、%s" % [first.title,title]] = _destroy_magic.bind(s,[first,item])
			prior.append(item)
	if wolf and prior.size() == 3: options["破坏对方三张没有魔法抗性的魔法"] = _destroy_magic.bind(s,prior)
	return options

static func _destroy_magic(s: GameState, selected: Array) -> void:
	for item: Dictionary in selected:
		var board := s.boards[item.side]
		if board.magic_generation[item.slot] != item.generation or board.magic_slots[item.slot] != item.card: continue
		if item.card.magic_resist > 0: continue
		preload("res://core/FieldMagic.gd").destroy(s,item.side,item,false,item.controller)

static func _balor(s: GameState, p: int) -> Dictionary:
	if not s.draw_card(p) or s.is_game_over: return {}
	return {"对方玩家 · 4点黑暗伤害":s.apply_damage_to_player.bind(1-p,4,false,p),"不造成伤害":func() -> void: pass}
