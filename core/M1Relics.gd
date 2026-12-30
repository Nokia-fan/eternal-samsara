extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

## 业火的两行起动式效果各有一次额度。第一行只能选择玩家和对方战魂。
static func fire(s: GameState, u: UnitInstance) -> Dictionary:
	var out := {}
	var p := u.owner_id
	for q: int in [1-p,p]:
		if DamageResolver.player_target(s,q,u):
			out[("己方玩家" if q == p else "对方玩家")+" · 2点物理伤害"] = _fire.bind(s,u,q)
	var i := 0
	for target: UnitInstance in Units.all_units(s.boards[1-p]):
		if target.card_data.card_type != SPIRIT or not Units.targetable(s,p,u.card_data,target): continue
		i += 1
		out[Units.label(p,target)+" · %d · 2点物理伤害" % i] = _fire.bind(s,u,target)
	out = Units.activation(s,u,"fire",out)
	if not s.blocks_effect_move(u,p):
		out.merge(Units.activation(s,u,"retreat",{"业火 · 移出游戏，回合结束时放置进我方战区":_retreat.bind(s,u)}))
	return out

static func _fire(s: GameState, u: UnitInstance, target: Variant) -> void:
	var p := u.owner_id
	if target is int:
		DamageResolver.from_unit_to_player(s,target,2,u)
		return
	var victim: UnitInstance = target.current_target()
	if victim not in Units.all_units(s.boards[1-p]) or victim.card_data.card_type != SPIRIT: return
	if not Units.targetable(s,p,u.card_data,victim): return
	if DamageResolver.deal(s,victim,2,u):
		Units.leave(s,victim,s.graveyard[victim.owner_id],u,true)

static func _retreat(s: GameState, u: UnitInstance) -> void:
	var p := u.owner_id
	var current := u.current_target()
	if current not in Units.all_units(s.boards[p]) or s.blocks_effect_move(current,p): return
	# 牌库里相同编号通常共用资源。待机效果只跟踪本次移出的这一张。
	if current.card_data in s.removed[p]: current.card_data = current.card_data.duplicate() as CardData
	if not Units.leave(s,current,s.removed[p]) or current.card_data not in s.removed[p]: return
	var key := "M1-79:end:%d" % p
	if not s.used.has(key): s.used[key] = []
	s.used[key].append(current.card_data)

## 601.4。先移动驾驶员才有空位。法力石按实例编号指定，同号的不同石不能替代。
static func pilot(s: GameState, u: UnitInstance) -> Dictionary:
	return s.with_effect_scope("activation",u.owner_id,_pilot_options.bind(s,u),false,u.card_data)

static func _pilot_options(s: GameState, u: UnitInstance) -> Dictionary:
	var choices := {}
	var p := u.owner_id
	var board := s.boards[p]
	# 802.6。乘员不能单独在场上各区域间移动。
	if s.blocks_effect_move(u,p) or u not in board.face_up_units(): return choices
	for i in mini(s.stones[p].size(),s.mana_zone[p].size()):
		var relic: CardData = s.stones[p][i]
		if "圣骸" not in relic.subtypes or not board.allows_unit(relic): continue
		var serial := s.stone_id(p,i)
		if not s.can_target_stone(p,serial,p): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not board.is_slot_empty(zone,slot) and (slot != u.slot_index or zone != u.current_zone): continue
				var label := "换装 · 法力石%d %s → %s区%d" % [i+1,relic.card_name,"攻击" if zone == ATK else "防守",slot+1]
				choices[label] = _pilot.bind(s,u,serial,relic,zone,slot)
	return Units.activation(s,u,"pilot",choices)

static func _pilot(s: GameState, u: UnitInstance, serial: int, relic: CardData, zone: Enums.ZoneType, slot: int) -> void:
	var p := u.owner_id
	var current := u.current_target()
	var board := s.boards[p]
	var index := s.stone_index(p,serial)
	if index < 0 or s.stones[p][index] != relic or not s.can_target_stone(p,serial,p) or not board.allows_unit(relic): return
	if current not in board.face_up_units() or s.blocks_effect_move(current,p): return
	if not board.is_slot_empty(zone,slot) and (current.current_zone != zone or current.slot_index != slot): return
	if not s.leave_field(current,s.stones[p]): return
	index = s.stone_index(p,serial)
	if index < 0 or s.stones[p][index] != relic or not s.can_target_stone(p,serial,p) or not board.allows_unit(relic): return
	var replacement := UnitInstance.new(relic,p,slot,zone)
	if board.place_unit(replacement,zone,slot): s.take_stone(p,index,replacement)

## 303.4。手牌和卡组里的具体牌在结算时选择。先决定是否检视，再显示可放入的圣骸。
static func researcher(s: GameState, p: int) -> Dictionary:
	# 印刷条件比较法力石张数，未要求这些石能提供法力。
	if s.stones[p].size() >= s.stones[1-p].size() or s.deck[p].is_empty(): return {}
	return {
		"伊娃 · 检视卡组并将一张圣骸战魂放进法力区":_find_relic.bind(s,p),
		"不发动 · 保持卡组顺序":preload("res://core/M1Effects.gd").skip
	}

static func _find_relic(s: GameState, p: int) -> Dictionary:
	var out := {}
	for c: CardData in s.deck[p]:
		if "圣骸" in c.subtypes and c.card_type == SPIRIT:
			out["放进法力区 · %s · %s" % [c.card_name,c.id]] = PrintDuel._stone.bind(s,p,c)
	if out.is_empty(): s.deck[p].shuffle()
	return out

static func magic_activation(s: GameState, p: int, slot: int, c: CardData) -> Dictionary:
	var board := s.boards[p]
	if slot < 0 or slot >= board.magic_slots.size() or board.magic_slots[slot] != c: return {}
	if _wuxia(s,p).is_empty(): return {}
	var serial := board.magic_generation[slot]
	var key := "M1-106:activate:%d:%d:%d" % [p,slot,serial]
	var choices := {"甲骨真经 · 展示武侠战魂，防止我方玩家本回合3点伤害":_wuxia.bind(s,p)}
	return Act.wrap(s,p,key,choices,1,_present.bind(board,slot,c,serial))

static func _present(board: BoardState, slot: int, c: CardData, serial: int) -> bool:
	return board.magic_slots[slot] == c and board.magic_generation[slot] == serial

static func _wuxia(s: GameState, p: int) -> Dictionary:
	var out := {}
	for c: CardData in s.hand[p]:
		if c.card_type == SPIRIT and "武侠" in c.subtypes:
			out["展示 · %s · %s" % [c.card_name,c.id]] = _protect.bind(s,p,c)
	return out

static func _protect(s: GameState, p: int, c: CardData) -> Dictionary:
	if c not in s.hand[p] or c.card_type != SPIRIT or "武侠" not in c.subtypes: return {}
	s.card_revealed.emit(p,c)
	var key := "M1-106:%d" % p
	s.used[key] = int(s.used.get(key,0))+3
	return PrintDuel._shown_card_rules(s,p,c)
