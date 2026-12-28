extends RefCounted

const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WATER := Enums.Element.WATER
const Rules := preload("res://core/StoneRules.gd")
const Damage := preload("res://core/FantasyDamage.gd")
const SUPPORT := {
	"SP-77":"规则 · 水1，有拿破仑时从额外放置。起动 · 水2，自毁并弃一张，对敌方攻击战魂造成5点火焰伤害并抽两张",
	"M10-12":"对方回合起动2 · 水2，破坏己方战魂，保护场上单位、己方法力石或己方玩家",
	"M11-29":"起动 · 此卡与对方战区中一张卡本回合均免疫卡牌效果",
	"M12-29":"起动 · 移出己方墓地一张地属性魔法，然后对战斗中的战魂造成7点火焰伤害",
	"SP-95":"起动 · 水2，战斗中的战魂或载具受4点火焰伤害。水2无1，对方有至少三种属性且无殖民指示物时殖民一张法力石",
}

static func handles(c: CardData) -> bool:
	return c != null and c.id in SUPPORT

static func support(c: CardData) -> String:
	return SUPPORT.get(c.id,"") if c else ""

static func _key(u: UnitInstance, action: String) -> String:
	return "%s:%s:%d" % [u.card_data.id,action,u.get_instance_id()]

## 此时刚选定攻击对象，尚未分配优先权。只有战斗专用起动可单独开启响应窗口。
static func has_combat_activation(s: GameState) -> bool:
	for board: BoardState in s.boards:
		for unit: UnitInstance in board.face_up_units():
			if handles(unit.card_data) and not Damage.non_keyword_suppressed(s,unit) and not _fire_options(s,unit).is_empty():
				return true
	return false

static func activation_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not u or not handles(u.card_data) or Damage.non_keyword_suppressed(s,u): return {}
	var p := u.owner_id
	if not s.has_priority(p) or u not in s.boards[p].face_up_units(): return {}
	if s.effect_chain.has_pending(u.card_data,"",p,"field",u): return {}
	if u.card_data.id == "M10-12": return _xerxes_options(s,u)
	if u.card_data.id == "M11-29": return _queen_options(s,u)
	var out := _fire_options(s,u)
	if u.card_data.id != "SP-95" or s.used.has(_key(u,"colony")): return out
	if s.available_mana(p).count(WATER) < 2 or s.mana_count(p) < 3 or not _can_colonize(s,1-p): return out
	for i in s.stones[1-p].size():
		var serial := s.stone_id(1-p,i)
		if not s.can_target_stone(1-p,serial,p): continue
		var stone: CardData = s.stones[1-p][i]
		out["殖民 · 对方法力石%d · %s" % [i+1,stone.card_name]] = _colonize.bind(s,u,serial)
	return out

static func _fire_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not s.battle_attacker or s.used.has(_key(u,"fire")): return {}
	var p := u.owner_id
	if u.card_data.id == "SP-77":
		if s.available_mana(p).count(WATER) < 2 or s.hand[p].is_empty() or not _attacker(s,u,s.battle_attacker): return {}
		return {"破坏亲卫队并弃一张手牌 · 5点火焰伤害 → "+s.battle_attacker.card_data.card_name+"，抽两张":_choose_discard.bind(s,u,s.battle_attacker)}
	if u.card_data.id not in ["SP-95","M12-29"]: return {}
	if u.card_data.id == "M12-29" and not s.can_exile_grave(p): return {}
	var victoria := u.card_data.id == "SP-95"
	if victoria and s.available_mana(p).count(WATER) < 2: return {}
	var out := {}
	# 303.2.b、813.1。两个公开对象都在宣言时选定，己方参战单位也可选。
	for target: UnitInstance in [s.battle_attacker,s.battle_defender]:
		if not _battle_target(s,u,target): continue
		var dest := ("己方" if target.owner_id == p else "敌方") + target.card_data.card_name
		if victoria:
			out["4点火焰伤害 → "+dest] = _fire.bind(s,u,s.pending_combat,target,null)
		else:
			for card: CardData in s.graveyard[p]:
				if card.primary_element != Enums.Element.EARTH: continue
				if card.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: continue
				out["移出%s · 7点火焰伤害 → %s" % [card.card_name,dest]] = _fire.bind(s,u,s.pending_combat,target,card)
	return out

static func _battle_target(s: GameState, u: UnitInstance, target: UnitInstance) -> bool:
	if not target or s.current_phase != Enums.Phase.COMBAT_SUB: return false
	if target not in [s.battle_attacker,s.battle_defender] or target not in s.boards[target.owner_id].face_up_units(): return false
	if not target.allows_effect(u.owner_id,u.card_data): return false
	if u.card_data.id == "SP-95": return target.card_data.card_type in [SPIRIT,Enums.CardType.VEHICLE]
	return target.card_data.card_type == SPIRIT and (target.owner_id == u.owner_id or not target.immune_to_opponent_battle_spirit_effects())

static func _use(s: GameState, u: UnitInstance, action: String) -> bool:
	var key := _key(u,action)
	if not s.can_resolve_effect_for(u.owner_id) or s.used.has(key): return false
	if not s.effect_chain.is_resolving and activation_options(s,u).is_empty(): return false
	s.used[key] = true
	return true

static func _fire(s: GameState, u: UnitInstance, combat: Dictionary, target: UnitInstance, spell: CardData) -> void:
	if not is_same(s.pending_combat,combat) or not _use(s,u,"fire"): return
	# 826.1。移出是效果的前半段，成功后才处理原指定的参战对象。
	if spell and not s.move_card_to_removed(u.owner_id,spell,"graveyard"): return
	if _battle_target(s,u,target): PrintDuel._hit(s,target,7 if spell else 4,false,u)

static func _can_colonize(s: GameState, enemy: int) -> bool:
	var colors := {}
	for i in s.stones[enemy].size():
		if s.colony_stones.has(s.stone_id(enemy,i)): return false
		var color: int = s.mana_zone[enemy][i]
		if color != Enums.Element.NEUTRAL: colors[color] = true
	return colors.size() >= 3

static func _colonize(s: GameState, u: UnitInstance, serial: int) -> void:
	if not _use(s,u,"colony"): return
	var enemy := 1-u.owner_id
	if not s.can_target_stone(enemy,serial,u.owner_id) or not _can_colonize(s,enemy): return
	s.colony_stones[serial] = -1
	refresh_colonies(s)

## 828.2。指示物随石离场。维多利亚离场或失效只停用产水效果。
static func refresh_colonies(s: GameState) -> void:
	if s.colony_stones.is_empty(): return
	var active := false
	for board: BoardState in s.boards:
		for unit: UnitInstance in board.face_up_units():
			if unit.card_data.id == "SP-95" and not unit.effects_suppressed_this_turn: active = true
	for serial: int in s.colony_stones:
		for p in 2:
			var index := s.stone_index(p,serial)
			if index < 0: continue
			var saved: int = s.colony_stones[serial]
			if active:
				# 石在殖民期间临时变色时，回合末恢复的应是原色，不能永久留下水属性。
				if saved >= 0 and s.prior_stone_colors.get(serial,-1) == WATER:
					s.prior_stone_colors[serial] = s.stones[p][index].produced_mana()
				if saved < 0 or s.mana_zone[p][index] != WATER: s.colony_stones[serial] = s.mana_zone[p][index]
				s.mana_zone[p][index] = WATER
			elif saved >= 0:
				s.mana_zone[p][index] = saved if s.prior_stone_colors.has(serial) else s.stones[p][index].produced_mana()
				s.colony_stones[serial] = -1

static func _can_place_guard(s: GameState, p: int, c: CardData) -> bool:
	if not c or c.id != "SP-77" or not s.has_priority(p) or c not in s.extra_deck[p]: return false
	if WATER not in s.available_mana(p): return false
	for ally: UnitInstance in s.boards[p].face_up_units():
		if ally.card_data.card_type == SPIRIT and "拿破仑" in ally.card_data.card_name: return true
	return false

static func extra_options(s: GameState, p: int, c: CardData) -> Dictionary:
	if not _can_place_guard(s,p,c): return {}
	var choices := PrintDuel.placement_options(s,p,c,s.extra_deck[p])
	for label: String in choices:
		var place := _place_guard.bind(s,p,c,choices[label],s.current_turn)
		choices[label] = Rules.Command.new(place).as_callable()
	return choices

static func _place_guard(s: GameState, p: int, c: CardData, place: Callable, turn: int) -> Dictionary:
	if turn != s.current_turn or not _can_place_guard(s,p,c): return {}
	return PrintDuel.resolve(place)

static func _attacker(s: GameState, u: UnitInstance, target: UnitInstance) -> bool:
	return target == s.battle_attacker and target.owner_id != u.owner_id and s.has_attacking_unit() and _battle_target(s,u,target)

## 303.4、826。弃牌在结算时选择。破坏和弃牌均须成功才处理伤害与抽牌。
static func _choose_discard(s: GameState, u: UnitInstance, target: UnitInstance) -> Dictionary:
	if not _use(s,u,"fire") or not _attacker(s,u,target): return {}
	var p := u.owner_id
	var destroyed := s.leave_field(u,s.graveyard[p],null,false,true)
	var out := {}
	for card: CardData in s.hand[p]:
		out["舍弃 · %s（%s）" % [card.card_name,card.id]] = _guard_shot.bind(s,u,target,card,destroyed)
	return out

static func _guard_shot(s: GameState, u: UnitInstance, target: UnitInstance, card: CardData, destroyed: bool) -> void:
	var p := u.owner_id
	var key := _key(u,"discard")
	if not s.can_resolve_effect_for(p) or s.used.has(key) or not s.discard_card(p,card): return
	s.used[key] = true
	if not destroyed or not _attacker(s,u,target): return
	PrintDuel._hit(s,target,5,false,u)
	for i in 2:
		if not s.draw_card(p): break

static func _position(u: UnitInstance) -> String:
	return "%s%d · %s" % ["攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",u.slot_index+1,u.card_data.card_name]

static func _unit_target(s: GameState, u: UnitInstance, target: UnitInstance) -> bool:
	if not target or target not in s.boards[target.owner_id].face_up_units(): return false
	if not target.allows_effect(u.owner_id,u.card_data): return false
	return u.owner_id == target.owner_id or not target.immune_to_opponent_battle_spirit_effects()

static func _queen_options(s: GameState, u: UnitInstance) -> Dictionary:
	if s.used.has(_key(u,"duel")): return {}
	var out := {}
	for target: UnitInstance in s.boards[1-u.owner_id].face_up_units():
		if _unit_target(s,u,target):
			out["双方免疫卡牌效果 · 对方"+_position(target)] = _duel.bind(s,u,target)
	return out

static func _duel(s: GameState, u: UnitInstance, target: UnitInstance) -> void:
	if not _use(s,u,"duel") or not _unit_target(s,u,target): return
	for unit: UnitInstance in [u,target]:
		if unit not in s.boards[unit.owner_id].face_up_units(): continue
		unit.temporary_own_immunity = true
		unit.temporary_opponent_immunity = true

static func _xerxes_options(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if p == s.active_player_id or s.available_mana(p).count(WATER) < 2: return {}
	if int(s.used.get(_key(u,"shield"),0)) >= 2: return {}
	var out := {}
	for ally: UnitInstance in s.boards[p].face_up_units():
		if ally.card_data.card_type != SPIRIT or not _unit_target(s,u,ally): continue
		var prefix := "破坏我方"+_position(ally)+" → "
		out[prefix+"我方玩家免疫对方效果"] = _shield.bind(s,u,ally,null,-1)
		for side: int in [p,1-p]:
			for target: UnitInstance in s.boards[side].face_up_units():
				if target == ally or not _unit_target(s,u,target): continue
				out[prefix+("我方" if side == p else "对方")+_position(target)] = _shield.bind(s,u,ally,target,-1)
		for i in s.stones[p].size():
			var serial := s.stone_id(p,i)
			out[prefix+"我方法力石%d" % (i+1)] = _shield.bind(s,u,ally,null,serial)
	return out

static func _shield(s: GameState, u: UnitInstance, ally: UnitInstance, target: UnitInstance, serial: int) -> void:
	var p := u.owner_id
	var key := _key(u,"shield")
	var used := int(s.used.get(key,0))
	if used >= 2 or not s.can_resolve_effect_for(p): return
	if not s.effect_chain.is_resolving and activation_options(s,u).is_empty(): return
	s.used[key] = used+1
	if not _unit_target(s,u,ally): return
	s.leave_field(ally,s.graveyard[p],null,false,true,p,false,true,_grant_immunity.bind(s,u,p,target,serial))

static func _grant_immunity(s: GameState, u: UnitInstance, p: int, target: UnitInstance, serial: int) -> void:
	if target:
		if not _unit_target(s,u,target): return
		if target.owner_id == p: target.temporary_opponent_immunity = true
		else: target.temporary_own_immunity = true
	elif serial >= 0:
		if s.stone_index(p,serial) < 0: return
		var mods: Dictionary = s.stone_modifiers.get(serial,{"ap":0,"dp":0})
		mods["immune"] = true
		s.stone_modifiers[serial] = mods
	else:
		s.used["player_opponent_immunity_%d" % p] = true
