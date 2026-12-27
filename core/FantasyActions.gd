extends RefCounted

## 实卡起动。公开对象在宣言时指定，手牌中的具体卡在结算时选择（303.2、303.4）。
const DamageRules := preload("res://core/FantasyDamage.gd")
const Rules := preload("res://core/StoneRules.gd")
const Stones := preload("res://core/PrintStones.gd")
const StoneEntry := preload("res://core/PrintStoneEntry.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WATER := Enums.Element.WATER
const LIGHT := Enums.Element.LIGHT
const FIRE := Enums.Element.FIRE
const SUPPORT := {
	"M8-19":"起动 · 水2无1，破坏岳飞，由敌方战魂承受本回合伤害",
	"M8-20":"起动 · 水2无2，舍弃对方卡组顶，命中战魂可再起动、再攻击并获免疫",
	"M8-22":"起动 · 水2无2，与墓地的幻典战灵替换，成功后治疗10点",
	"M8-35":"起动 · 风2，赋予己方幻典战灵战斗伤害后治疗及可选破坏",
	"M8-36":"起动 · 风2，与己方另一张幻典战灵战魂替换并免疫六费以下效果",
	"M8-37":"起动 · 将额外卡组的三板斧公寓结界于程咬金",
	"M8-38":"对方回合起动 · 在己方战区放置0攻8防的防护墙",
	"M8-57":"对方回合起动 · 暗2无2，落后免门槛，随机弃对方手牌并按费用伤害敌方战魂",
	"M8-80":"起动3 · 舍弃对方卡组顶，命中战魂则造成7点物理伤害，本回合不能重复指定同一战魂",
	"M9-06":"起动 · 火2无2，破坏自身并从额外放置徐长今，成功后治疗6点并抽1张",
	"M9-07":"起动 · 舍弃己方卡组顶，奇数攻战魂使友军+6/+6，否则对敌方战魂造成6点物理伤害",
	"M9-09":"进场触发 · 火1，可抽2张，再放回1张至卡组顶或底",
	"M9-10":"起动 · 火2无2，舍弃己方卡组顶，奇数攻战魂加10攻，否则免疫对方战魂效果",
	"M9-14":"起动 · 无4，舍弃对方卡组顶，命中战魂则本回合下一次战斗伤害+10",
	"M9-55":"起动3 · 光2，将额外卡组中名称含π的魔法结界于场上一张战魂",
	"M10-74":"规则放置 · 有薛西斯时从额外放置。起动 · 水2无2，鞭策己方6费以下战魂",
	"M12-30":"对方回合起动 · 地2，比拼两张战魂的攻击力，平手一起破坏",
	"M12-35":"起动 · 光2，己方5攻战魂可攻击两次，攻击力改变后失效",
	"M12-36":"起动 · 光2，防止己方战魂本回合下一次伤害",
	"M13-37":"起动 · 光2，展示战魂增加攻防，本回合对玩家伤害上限15点",
}

## M9-06 的「破坏此卡」在箭头前。宣言成功才支付，徐长今入场仍需等待结算。
class ChangjinCost:
	extends RefCounted
	var state: GameState
	var unit: UnitInstance
	var target: CardData
	var turn: int
	var check: Callable
	var reward: Callable
	var declared := false
	var completed := false

	func _init(s: GameState, u: UnitInstance, card: CardData, validate: Callable, after: Callable) -> void:
		state = s
		unit = u
		target = card
		turn = s.current_turn
		check = validate
		reward = after

	func declare(player: int, card: CardData, source_unit: UnitInstance = null) -> bool:
		if declared or completed or state.current_turn != turn or player != unit.owner_id: return false
		if (source_unit and source_unit != unit) or card != unit.card_data or card.id != "M9-06": return false
		if not check.call(): return false
		if not state.leave_field(unit,state.graveyard[player],null,false,true): return false
		declared = true
		return true

	func execute(_self: RefCounted) -> Dictionary:
		var p := unit.owner_id
		if completed or state.current_turn != turn or not state.can_resolve_effect_for(p): return {}
		if not declared and not declare(p,unit.card_data,unit): return {}
		completed = true
		return PrintDuel.placement_options(state,p,target,state.extra_deck[p],false,reward)

static func handles(c: CardData) -> bool:
	return c != null and c.id in SUPPORT

static func support(c: CardData) -> String:
	return SUPPORT.get(c.id,"") if c else ""

static func _key(u: UnitInstance, id: String) -> String:
	return "%s:activate:%d" % [id,u.get_instance_id()]

static func activation_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not u or not handles(u.card_data) or u.effects_suppressed_this_turn: return {}
	var p := u.owner_id
	var c := u.card_data
	if not s.has_priority(p) or u not in s.boards[p].face_up_units(): return {}
	if s.used.has(_key(u,c.id)) or s.effect_chain.has_pending(c,"",p,"field",u): return {}
	var mana := s.mana_zone[p]
	var out := {}
	match c.id:
		"M8-19":
			if mana.count(WATER) < 2 or mana.size() < 3: return {}
			for receiver: UnitInstance in s.boards[1-p].face_up_units():
				if not _spirit_target(s,p,c,receiver,1-p): continue
				var dest := "由敌方%s承受" % _position(receiver)
				out["破坏岳飞 · 我方玩家本回合的伤害"+dest] = _yuefei.bind(s,u,p,receiver)
				for ally: UnitInstance in s.boards[p].face_up_units():
					if ally == u or not _spirit_target(s,p,c,ally,p): continue
					out["破坏岳飞 · 我方%s本回合的伤害%s" % [_position(ally),dest]] = _yuefei.bind(s,u,ally,receiver)
		"M8-20":
			if mana.count(WATER) >= 2 and mana.size() >= 4 and not s.deck[1-p].is_empty():
				out["舍弃对方卡组顶1张 · 若为战魂则免疫、起动及攻击次数各+1"] = _lanling.bind(s,u)
		"M8-22":
			if mana.count(WATER) < 2 or mana.size() < 4: return {}
			for card: CardData in s.graveyard[p]:
				if _can_swap(s,u,card):
					out["替换 · %s（%s）" % [card.card_name,card.id]] = _bianque.bind(s,u,card)
		"M8-35","M8-36":
			if s.mana_count(p,Enums.Element.WIND) < 2: return {}
			for target: UnitInstance in s.boards[p].face_up_units():
				if not _field_target(s,u,target,c): continue
				var action := "赋予命中治疗及可选破坏" if c.id == "M8-35" else "替换并免疫六费以下效果"
				out[action+" · "+_position(target)] = _field_stone.bind(s,u,target,c)
		"M8-37","M9-55":
			return _enchant_options(s,u)
		"M8-38":
			if p == s.active_player_id: return {}
			for zone: Enums.ZoneType in [Enums.ZoneType.DEFENSE_ZONE,Enums.ZoneType.ATTACK_ZONE]:
				for slot in 3:
					if not s.boards[p].is_slot_empty(zone,slot): continue
					var side := "防守" if zone == Enums.ZoneType.DEFENSE_ZONE else "攻击"
					out["放置防护墙 · %s区%d" % [side,slot+1]] = _wall.bind(s,u,zone,slot)
		"M8-57":
			if p == s.active_player_id or s.hand[1-p].is_empty(): return {}
			if mana.size() >= s.mana_zone[1-p].size() and (mana.size() < 4 or mana.count(Enums.Element.DARK) < 2): return {}
			for target: UnitInstance in s.boards[1-p].face_up_units():
				if _spirit_target(s,p,c,target,1-p):
					out["随机舍弃对方手牌1张 · 火焰伤害 → 敌方"+_position(target)] = _tank.bind(s,u,target)
		"M9-06":
			for target: CardData in s.extra_deck[p]:
				if _can_promote(s,u,target):
					var cost := ChangjinCost.new(s,u,target,_can_promote.bind(s,u,target),_reward.bind(s,p))
					out["破坏此卡 · 从额外放置"+target.card_name] = cost.execute.bind(cost)
		"M9-07":
			if not s.deck[p].is_empty():
				out["舍弃我方卡组顶1张 · 依据牌面选择战魂"] = _discard_own.bind(s,u,c)
		"M9-10":
			if mana.count(FIRE) >= 2 and mana.size() >= 4 and not s.deck[p].is_empty():
				out["舍弃我方卡组顶1张 · 加10攻或免疫对方战魂效果"] = _discard_own.bind(s,u,c)
		"M9-14":
			if mana.size() >= 4 and not s.deck[1-p].is_empty():
				out["舍弃对方卡组顶1张 · 若为战魂则下次战斗伤害+10"] = _lanling.bind(s,u,c.id)
		"M12-30":
			if p == s.active_player_id or mana.count(Enums.Element.EARTH) < 2: return {}
			var eligible: Array[UnitInstance] = []
			for owner in [1-p,p]:
				for spirit: UnitInstance in s.boards[owner].face_up_units():
					if not _spirit_target(s,p,c,spirit,owner): continue
					for other: UnitInstance in eligible:
						out["比拼攻击力 · P%d %s 与 P%d %s" % [other.owner_id+1,_position(other),owner+1,_position(spirit)]] = _compare.bind(s,u,other,spirit)
					eligible.append(spirit)
		"M12-35","M12-36":
			if mana.count(LIGHT) < 2: return {}
			# 先列友军，再列起动者自身。自动选择首项时优先支援其他战魂。
			var allies := s.boards[p].face_up_units()
			allies.erase(u)
			allies.append(u)
			for ally: UnitInstance in allies:
				if not _spirit_target(s,p,c,ally,p): continue
				if c.id == "M12-35":
					if ally.current_ap == 5:
						out["本回合攻击两次 · "+_position(ally)] = _grant.bind(s,u,c,ally)
				else:
					out["防止下一次伤害 · "+_position(ally)] = _grant.bind(s,u,c,ally)
		"M13-37":
			if mana.count(LIGHT) < 2: return {}
			for card: CardData in s.hand[p]:
				if card.card_type == SPIRIT:
					out["1+1=2 · 展示手牌中的战魂"] = _xiaoming.bind(s,u,null)
					break
			for ally: UnitInstance in s.boards[p].face_up_units():
				if _spirit_target(s,p,c,ally,p):
					out["1+1=2 · 展示我方"+_position(ally)] = _xiaoming.bind(s,u,ally)
	return out

static func _position(u: UnitInstance) -> String:
	return "%s%d · %s" % ["攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",u.slot_index+1,u.card_data.card_name]

static func _spirit_target(s: GameState, p: int, card: CardData, target: UnitInstance, owner: int) -> bool:
	if target not in s.boards[owner].face_up_units() or target.card_data.card_type != SPIRIT: return false
	if not target.allows_effect(p,card): return false
	return p == owner or card.card_type != SPIRIT or not target.immune_to_opponent_battle_spirit_effects()

## 209.3、304.1.g。响应导致的费用变化不阻止结算，丢失对象也消耗本次起动。
static func _use(s: GameState, u: UnitInstance, id: String) -> bool:
	var key := _key(u,id)
	if not s.can_resolve_effect_for(u.owner_id) or s.used.has(key): return false
	if not s.effect_chain.is_resolving and (u.card_data.id != id or activation_options(s,u).is_empty()): return false
	s.used[key] = true
	return true

static func _yuefei(s: GameState, u: UnitInstance, protected: Variant, receiver: UnitInstance) -> void:
	if not _use(s,u,"M8-19"): return
	var p := u.owner_id
	var c := CardDatabase.get_card("M8-19")
	var valid_receiver := _spirit_target(s,p,c,receiver,1-p)
	var valid_protected := protected is int or _spirit_target(s,p,c,protected,p)
	if not valid_receiver and not valid_protected: return
	# 826。破坏自身在结算时发生，若未能破坏，后续承受效果不成立。
	if not s.leave_field(u,s.graveyard[p],null,false,true): return
	if valid_protected and valid_receiver:
		DamageRules.redirect(s,protected,receiver)

static func _lanling(s: GameState, u: UnitInstance, id: String = "M8-20") -> void:
	if not _use(s,u,id): return
	var opponent := 1-u.owner_id
	if s.deck[opponent].is_empty(): return
	var card: CardData = s.deck[opponent][0]
	if not s.discard_card(opponent,card,"deck") or card.card_type != SPIRIT: return
	if u not in s.boards[u.owner_id].face_up_units(): return
	if id == "M9-14":
		s.used["M9-14:bonus:%d" % u.get_instance_id()] = true
		return
	u.temporary_own_immunity = true
	u.temporary_opponent_immunity = true
	u.temporary_max_attacks_per_turn = u.get_max_attacks_per_turn()+1
	u.has_attacked_this_turn = u.attacks_performed_this_turn >= u.get_max_attacks_per_turn()
	# 每次命中恰好补回这一次起动，遇到非战魂则用尽。
	s.used.erase(_key(u,"M8-20"))

static func _can_swap(s: GameState, u: UnitInstance, card: CardData) -> bool:
	var b := s.boards[u.owner_id]
	if u not in b.face_up_units() or "幻典战灵" not in card.subtypes: return false
	if card.card_name == u.card_data.card_name or card.id == "M8-22": return false
	if not b.allows_unit(card): return false
	for slot: int in b.shield_targets:
		if b.shield_targets[slot] == u and b.magic_slots[slot].id == "M4-97": return false
	return true

static func _bianque(s: GameState, u: UnitInstance, card: CardData) -> void:
	if not _use(s,u,"M8-22"): return
	var p := u.owner_id
	if card not in s.graveyard[p] or not _can_swap(s,u,card): return
	# 804。交换卡牌，战位实例保留伤害、战斗状态、已结算修正和待结算的对象。
	var old := u.card_data
	s.graveyard[p][s.graveyard[p].find(card)] = old
	Stones.replace_print(s,u,card)
	if u.is_destroyed(): s.leave_field(u,s.graveyard[p])
	_heal(s,p,10)

## 918.1。灵石标注的技能在战区也能起动。战区来源不按法力石判免疫。
static func _field_target(s: GameState, u: UnitInstance, target: UnitInstance, c: CardData) -> bool:
	var p := u.owner_id
	var b := s.boards[p]
	if target not in b.face_up_units() or "幻典战灵" not in target.card_data.subtypes or not target.allows_effect(p,c): return false
	if c.id == "M8-35": return true
	if u not in b.face_up_units() or u.card_data != c or not u.allows_effect(p,c): return false
	if target.card_data.card_type != SPIRIT or c.card_name == target.card_data.card_name: return false
	for slot: int in b.shield_targets:
		if b.shield_targets[slot] in [u,target] and b.magic_slots[slot].id == "M4-97": return false
	return true

static func _field_stone(s: GameState, u: UnitInstance, target: UnitInstance, c: CardData) -> void:
	if not _use(s,u,c.id) or not _field_target(s,u,target,c): return
	if c.id == "M8-35":
		target.temporary_heal_on_hit = true
		return
	Stones.replace_print(s,u,target.card_data)
	Stones.replace_print(s,target,c)
	target.temporary_immunity_cost = 6
	s.used[_key(target,c.id)] = true
	for unit: UnitInstance in [u,target]:
		if unit.is_destroyed(): s.leave_field(unit,s.graveyard[unit.owner_id])

static func _heal(s: GameState, p: int, amount: int) -> void:
	for extra: CardData in s.extra_deck[p]:
		if extra.id == "SP-105": return
	s.player_hp[p] = mini(30,s.player_hp[p]+amount)

static func _wall(s: GameState, u: UnitInstance, zone: Enums.ZoneType, slot: int) -> void:
	if not _use(s,u,"M8-38") or not s.boards[u.owner_id].is_slot_empty(zone,slot): return
	var token := CardData.new("TOKEN-防护墙","防护墙",SPIRIT,Enums.Element.NEUTRAL,0,0,8)
	var wall := UnitInstance.new(token,u.owner_id,slot,zone)
	wall.entered_turn = s.current_turn
	s.boards[u.owner_id].place_unit(wall,zone,slot)

static func _tank(s: GameState, u: UnitInstance, target: UnitInstance) -> void:
	if not _use(s,u,"M8-57"): return
	var opponent := 1-u.owner_id
	if s.hand[opponent].is_empty(): return
	var discarded: CardData = s.hand[opponent].pick_random()
	if not s.discard_card(opponent,discarded): return
	if _spirit_target(s,u.owner_id,CardDatabase.get_card("M8-57"),target,opponent):
		PrintDuel._hit(s,target,discarded.total_cost,false,true,u)

static func _can_promote(s: GameState, u: UnitInstance, card: CardData) -> bool:
	var p := u.owner_id
	if not s.has_priority(p) or u.effects_suppressed_this_turn or u not in s.boards[p].face_up_units(): return false
	if s.mana_zone[p].count(FIRE) < 2 or s.mana_zone[p].size() < 4: return false
	if card not in s.extra_deck[p] or card.card_type != SPIRIT or "徐长今" not in card.card_name: return false
	# 破坏本体会腾出一个战位并解除原本的名称唯一限制。
	for other: UnitInstance in s.boards[p].face_up_units():
		if other != u and "徐长今" in other.card_data.card_name: return false
	return true

static func _reward(s: GameState, p: int) -> void:
	_heal(s,p,6)
	s.draw_card(p)

static func _discard_own(s: GameState, u: UnitInstance, c: CardData) -> Dictionary:
	var p := u.owner_id
	if not _use(s,u,c.id) or s.deck[p].is_empty(): return {}
	var top: CardData = s.deck[p][0]
	if not s.discard_card(p,top,"deck"): return {}
	var odd := top.card_type == SPIRIT and top.attack_power % 2 == 1
	if c.id == "M9-10":
		if u not in s.boards[p].face_up_units(): return {}
		if odd: PrintDuel._m1_apply_temp_stats(s,u,10,0)
		else: u.temporary_enemy_spirit_immunity = true
		return {}
	# 不在起动菜单泄露牌库顶。舍弃后才知道适用的分支。
	var options := {}
	var owner := p if odd else 1-p
	for target: UnitInstance in s.boards[owner].face_up_units():
		if not _spirit_target(s,p,c,target,owner): continue
		if odd:
			options["我方战魂本回合+6/+6 · "+_position(target)] = PrintDuel._m1_apply_temp_stats.bind(s,target,6,6)
		else:
			options["对敌方战魂造成6点物理伤害 · "+_position(target)] = PrintDuel._hit.bind(s,target,6,false,false,u)
	return options

static func entry_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not u or u.card_data.id != "M9-09" or u.effects_suppressed_this_turn: return {}
	var p := u.owner_id
	if FIRE not in s.mana_zone[p] or u not in s.boards[p].face_up_units(): return {}
	return {"抽2张，再把1张手牌放回卡组顶或底":_mozart.bind(s,p),"不发动 · 莫扎特":func() -> void: pass}

static func _mozart(s: GameState, p: int) -> Dictionary:
	if not s.draw_card(p) or not s.draw_card(p): return {}
	var options := {}
	for card: CardData in s.hand[p]:
		for top: bool in [true,false]:
			var destination := "卡组顶" if top else "卡组底"
			options["放回%s · %s（%s）" % [destination,card.card_name,card.id]] = _put_back.bind(s,p,card,top)
	return options

static func _put_back(s: GameState, p: int, card: CardData, top: bool) -> void:
	if card not in s.hand[p]: return
	s.hand[p].erase(card)
	if top: s.deck[p].push_front(card)
	else: s.deck[p].append(card)

static func _compare(s: GameState, u: UnitInstance, a: UnitInstance, b: UnitInstance) -> void:
	if not _use(s,u,"M12-30"): return
	var card := CardDatabase.get_card("M12-30")
	if not _spirit_target(s,u.owner_id,card,a,a.owner_id) or not _spirit_target(s,u.owner_id,card,b,b.owner_id): return
	var left := maxi(0,a.current_ap)
	var right := maxi(0,b.current_ap)
	if left <= right: s.leave_field(a,s.graveyard[a.owner_id],null,false,true)
	if right <= left: s.leave_field(b,s.graveyard[b.owner_id],null,false,true)

static func _grant(s: GameState, u: UnitInstance, c: CardData, target: UnitInstance) -> void:
	if not _use(s,u,c.id) or not _spirit_target(s,u.owner_id,c,target,u.owner_id): return
	if c.id == "M12-36":
		DamageRules.protect_next(s,target)
	elif target.current_ap == 5:
		target.odin_double_attack = true
		target.has_attacked_this_turn = target.attacks_performed_this_turn >= target.get_max_attacks_per_turn()

static func _xiaoming(s: GameState, u: UnitInstance, ally: UnitInstance) -> Dictionary:
	if not _use(s,u,"M13-37"): return {}
	var p := u.owner_id
	if ally:
		if not _spirit_target(s,p,CardDatabase.get_card("M13-37"),ally,p): return {}
		# 800.3。已受伤害不降低被展示战魂的防御力。
		_boost(s,u,ally.current_ap,ally.max_dp)
		return {}
	var options := {}
	for card: CardData in s.hand[p]:
		if card.card_type == SPIRIT:
			options["展示 %s（%s） · +%d/+%d" % [card.card_name,card.id,card.attack_power,card.defense_power]] = _show.bind(s,u,card)
	return options

static func _show(s: GameState, u: UnitInstance, card: CardData) -> Dictionary:
	if card not in s.hand[u.owner_id] or not s.can_resolve_effect_for(u.owner_id): return {}
	_boost(s,u,card.attack_power,card.defense_power)
	return PrintDuel._shown_card_rules(s,u.owner_id,card)

static func _boost(s: GameState, u: UnitInstance, ap: int, dp: int) -> void:
	PrintDuel._m1_apply_temp_stats(s,u,maxi(0,ap),maxi(0,dp))
	DamageRules.limit_xiaoming(s,u.owner_id)

## 薛西斯主帅的美鞭。直接放置是规则式效果，魔法区的起动才需要入链。
static func _can_place_whip(s: GameState, p: int, c: CardData) -> bool:
	if not c or c.id != "M10-74" or not s.has_priority(p) or c not in s.extra_deck[p]: return false
	var b := s.boards[p]
	if b.has_magic_named(c.card_name): return false
	for u: UnitInstance in b.face_up_units():
		if u.card_data.card_type == SPIRIT and "薛西斯" in u.card_data.card_name: return true
	return false

static func extra_options(s: GameState, p: int, c: CardData) -> Dictionary:
	var options := {}
	if not _can_place_whip(s,p,c): return options
	for slot in s.boards[p].magic_slots.size():
		if not s.boards[p].magic_slots[slot]:
			var command := Rules.Command.new(_place_whip.bind(s,p,c,slot))
			options["规则 · 放置进魔法区%d" % (slot+1)] = command.as_callable()
	return options

static func _place_whip(s: GameState, p: int, c: CardData, slot: int) -> void:
	if _can_place_whip(s,p,c) and s.boards[p].place_magic(c,slot):
		s.extra_deck[p].erase(c)

static func _whip_target(s: GameState, p: int, c: CardData, target: UnitInstance) -> bool:
	return _spirit_target(s,p,c,target,p) and target.card_data.total_cost <= 6

static func _can_enchant(s: GameState, u: UnitInstance, source: CardData, c: CardData, target: UnitInstance) -> bool:
	var p := u.owner_id
	if not _spirit_target(s,p,source,target,target.owner_id) or not target.allows_enchant(p,c): return false
	if source.id == "M8-37":
		return target == u and u.card_data.id == source.id and not s.boards[p].has_magic_named(c.card_name)
	return p == target.owner_id or not s.boards[target.owner_id].immune_to_opponent_magic_effects(target,c)

static func _enchant_options(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var source := u.card_data
	if not s.boards[p].magic_slots.has(null): return {}
	if source.id == "M9-55":
		if s.mana_zone[p].count(LIGHT) < 2 or int(s.used.get(_key(u,source.id)+":count",0)) >= 3: return {}
	var options := {}
	for c: CardData in s.extra_deck[p]:
		if source.id == "M8-37":
			if c.id != "M8-80": continue
		elif c.card_type not in StoneEntry.MAGIC or "π" not in c.card_name: continue
		for side in [p,1-p]:
			for target: UnitInstance in s.boards[side].face_up_units():
				if not _can_enchant(s,u,source,c,target): continue
				var label := "%s · 结界于%s%s" % [c.card_name,"我方" if side == p else "对方",_position(target)]
				options[label] = _enchant.bind(s,u,source,c,target)
	return options

static func _enchant(s: GameState, u: UnitInstance, source: CardData, c: CardData, target: UnitInstance) -> void:
	var p := u.owner_id
	var b := s.boards[p]
	if source.id == "M8-37":
		if not _use(s,u,source.id): return
	else:
		var key := _key(u,source.id)+":count"
		if not s.can_resolve_effect_for(p) or int(s.used.get(key,0)) >= 3: return
		if not s.effect_chain.is_resolving and (u.card_data != source or activation_options(s,u).is_empty()): return
		s.used[key] = int(s.used.get(key,0))+1
	if c not in s.extra_deck[p] or not _can_enchant(s,u,source,c,target): return
	var slot := b.magic_slots.find(null)
	if not b.place_magic(c,slot): return
	s.extra_deck[p].erase(c)
	b.shield_targets[slot] = target
	b.shield_stat_applied[slot] = false
	b.enchant_bonuses[slot] = Vector2i.ZERO
	if c.id == "M9-97":
		target.add_pi_seal()
		if target.is_destroyed(): s.leave_field(target,s.graveyard[target.owner_id])

static func _apartment_options(s: GameState, p: int, slot: int, c: CardData) -> Dictionary:
	var b := s.boards[p]
	var host: UnitInstance = b.shield_targets.get(slot)
	if host not in b.face_up_units() or host.card_data.id != "M8-37": return {}
	if s.deck[1-p].is_empty() or StoneEntry.deck_immune_to_magic_and_stones(s,1-p): return {}
	if s.effect_chain.has_pending(c,"",p,"magic"): return {}
	var key := "M8-80:%d:%d:%d" % [p,slot,b.magic_generation[slot]]
	var seen: Array = s.used.get(key,[])
	if seen.size() >= 3: return {}
	var options := {}
	for target: UnitInstance in s.boards[1-p].face_up_units():
		if target in seen or target.card_data.card_type != SPIRIT: continue
		if s.boards[1-p].immune_to_opponent_magic_effects(target,c): continue
		options["舍弃对方卡组顶 · 若为战魂则物理伤害7点 → "+_position(target)] = _apartment.bind(s,p,c,slot,key,target)
	return options

static func _apartment(s: GameState, p: int, c: CardData, slot: int, key: String, target: UnitInstance) -> void:
	var seen: Array = s.used.get(key,[])
	if not s.can_resolve_effect_for(p) or seen.size() >= 3 or target in seen: return
	if not s.effect_chain.is_resolving:
		if key != "M8-80:%d:%d:%d" % [p,slot,s.boards[p].magic_generation[slot]] or magic_options(s,p,slot,c).is_empty(): return
	# 起动即计入本回合的对象，即使对方卡组顶并非战魂。
	seen.append(target)
	s.used[key] = seen
	if s.deck[1-p].is_empty() or StoneEntry.deck_immune_to_magic_and_stones(s,1-p): return
	var top: CardData = s.deck[1-p][0]
	if not s.discard_card(1-p,top,"deck") or top.card_type != SPIRIT: return
	if not _spirit_target(s,p,c,target,1-p) or s.boards[1-p].immune_to_opponent_magic_effects(target,c): return
	PrintDuel._hit(s,target,7,false,false)

static func magic_options(s: GameState, p: int, slot: int, c: CardData) -> Dictionary:
	if not c or not s.has_priority(p): return {}
	var b := s.boards[p]
	if slot < 0 or slot >= b.magic_slots.size() or b.magic_slots[slot] != c: return {}
	if c.id == "M8-80": return _apartment_options(s,p,slot,c)
	if c.id != "M10-74": return {}
	if s.mana_zone[p].count(WATER) < 2 or s.mana_zone[p].size() < 4: return {}
	var key := "M10-74:%d:%d:%d" % [p,slot,b.magic_generation[slot]]
	if s.used.has(key) or s.effect_chain.has_pending(c,"",p,"magic"): return {}
	var options := {}
	for target: UnitInstance in b.face_up_units():
		if _whip_target(s,p,c,target):
			options["自然伤害1点 · "+_position(target)] = _whip.bind(s,p,c,slot,key,target)
	return options

static func _whip(s: GameState, p: int, c: CardData, slot: int, key: String, target: UnitInstance) -> void:
	if not s.can_resolve_effect_for(p) or s.used.has(key): return
	if not s.effect_chain.is_resolving and magic_options(s,p,slot,c).is_empty(): return
	s.used[key] = true
	if not _whip_target(s,p,c,target) or s.boards[p].prevents_special_damage(target): return
	# 再生可以立即回满防御。按实际伤害包判断命中，不比较结算前后的剩余防御。
	var hit := DamageResolver.hit(s,target,1,null,false,true)
	if DamageResolver.apply_hit(s,target,hit,null,true):
		s.leave_field(target,s.graveyard[p],null,false,true)
	if hit.amount <= 0 or not hit.target is UnitInstance: return
	var receiver: UnitInstance = hit.target
	if receiver not in s.boards[receiver.owner_id].face_up_units() or receiver.card_data.card_type != SPIRIT: return
	receiver.temporary_piercing = true
	receiver.temporary_attack_from_defense = true
	receiver.temporary_max_attacks_per_turn = maxi(2,receiver.get_max_attacks_per_turn())
	receiver.has_attacked_this_turn = receiver.attacks_performed_this_turn >= receiver.get_max_attacks_per_turn()
