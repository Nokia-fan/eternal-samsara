extends RefCounted

## 斯罗两版及真破苍雷。伤害处理只取实际承受者，落空、代受和防止均不伪造命中。
const Targets := preload("res://core/G2Targets.gd")
const Units := preload("res://core/M1Units.gd")
const Costs := preload("res://core/M23Effects.gd")
const EARTH := Enums.Element.EARTH
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

static func abilities(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var choices := {}
	match u.card_data.id:
		"G2-95":
			if not Costs.meets(s,p,{EARTH:2}) or not Targets.expensive(s,1-p,6): return {}
			choices["十字骷髅 · 变更为14/14"] = _crossbones.bind(s,p,u)
			return Units.activation(s,u,"十字骷髅",choices,2)
		"G2-96":
			for t: UnitInstance in Targets.units(s,p,u.card_data,1-p,-1):
				if t.card_data.card_type not in [SPIRIT,Targets.VEHICLE]: continue
				choices["双重准星 · 3点火焰伤害 · "+Targets.label(s,p,t)] = _shoot.bind(s,p,u,t,false)
			return Units.activation(s,u,"双重准星",choices,2)
		"G2-105":
			for t: UnitInstance in Targets.units(s,p,u.card_data):
				if t.current_dp != t.max_dp: continue
				choices["真破苍雷 · 神圣伤害 · "+Targets.label(s,p,t)] = _shoot.bind(s,p,u,t,true)
			return Units.activation(s,u,"真破苍雷",choices)
	return {}

static func _crossbones(s: GameState, p: int, u: UnitInstance) -> void:
	u = u.current_target()
	if not Targets.present(s,u) or not Targets.expensive(s,1-p,6): return
	u.temporary_spirit_magic_immunity = true
	u.temporary_untransferable = true
	u.temporary_unpreventable = true
	u.temporary_stat_value = 14
	u.temporary_stat_defense = 14
	s.used["g2_stat_change"] = true
	s.refresh_print_effects()

## 811.4。自动式修正刷新后再核变更，保留已有的受伤量。回合终了由临时攻防统一回退。
static func stat_changes(s: GameState) -> void:
	if not s.used.has("g2_stat_change"): return
	for board: BoardState in s.boards:
		for u: UnitInstance in Units.all_units(board):
			var value := u.temporary_stat_value
			var defense := u.temporary_stat_defense if u.temporary_stat_defense >= 0 else value
			if value >= 0 and (u.current_ap != value or u.max_dp != defense):
				PrintDuel._m1_apply_temp_stats(s,u,value-u.current_ap,defense-u.max_dp)

static func _shoot(s: GameState, p: int, u: UnitInstance, target: UnitInstance, divine: bool) -> void:
	var t := target.current_target()
	if not Targets.present(s,t) or not Units.targetable(s,p,u.card_data,t): return
	if divine:
		if t.current_dp != t.max_dp or t.card_data.card_type != SPIRIT: return
	elif t.owner_id == p or t.card_data.card_type not in [SPIRIT,Targets.VEHICLE]: return
	if s.boards[t.owner_id].prevents_special_damage(t): return
	var damage := maxi(0,t.max_dp-1) if divine else 3
	var hit := DamageResolver.hit(s,t,damage,u,false,true,false,{},true,divine)
	var complete := _after_shot.bind(s,p,u,t,hit,divine,damage)
	DamageResolver.apply_hit(s,t,hit,u,false,p,complete)

static func _after_shot(destroyed: bool, s: GameState, p: int, u: UnitInstance, t: UnitInstance,
		hit: DamageResolver.Hit, divine: bool, damage: int) -> void:
	if destroyed:
		Units.leave(s,t,s.graveyard[t.owner_id],u,true)
	if s.is_game_over or hit.applied <= 0: return
	if divine:
		var hit_unit: UnitInstance = hit.target if hit.target is UnitInstance else null
		if hit_unit and Targets.present(s,hit_unit):
			hit_unit.temporary_immunity_cost = maxi(6,hit_unit.temporary_immunity_cost)
	elif is_same(hit.target,t) and hit.applied >= damage:
		if Targets.present(s,t): t.temporary_activation_immunity = true
		_protect(s,p,u)

## 303.3.b。起动式效果在结算时确定范围，不给之后新进场的卡牌追补本回合保护。
static func _protect(s: GameState, p: int, source: UnitInstance) -> void:
	s.used["g2_aim:%d" % p] = true
	var board := s.boards[p]
	for u: UnitInstance in Units.all_units(board):
		if u == source or Units.targetable(s,p,source.card_data,u):
			u.temporary_activation_immunity = true
		for arm: Dictionary in u.attached_arms:
			arm.g2_aim_turn = s.current_turn
	for item: Dictionary in Targets.Magic.entries(s,p,true,source.card_data,false):
		if item.zone == "enchant":
			item.attachment.g2_aim_turn = s.current_turn
		else:
			s.used[_magic_key(p,item.index,item.generation)] = true
	for i in s.stones[p].size():
		s.used["g2_aim_stone:%d" % s.stone_id(p,i)] = true
	if board.formation_slot:
		s.used["g2_aim_formation:%d:%d" % [p,board.formation_generation]] = true

static func _magic_key(p: int, slot: int, generation: int) -> String:
	return "g2_aim_magic:%d:%d:%d" % [p,slot,generation]

static func magic_protected(board: BoardState, slot: int) -> bool:
	if not board.duel_ref: return false
	var s: GameState = board.duel_ref.get_ref()
	if not s or s.current_effect_kind != "activation": return false
	return s.used.has(_magic_key(s.boards.find(board),slot,board.magic_generation[slot]))

static func formation_protected(s: GameState, p: int) -> bool:
	if s.current_effect_kind != "activation": return false
	return s.used.has("g2_aim_formation:%d:%d" % [p,s.boards[p].formation_generation])

static func attachment_protected(s: GameState, item: Dictionary) -> bool:
	return s.current_effect_kind == "activation" and item.get("g2_aim_turn",-1) == s.current_turn
