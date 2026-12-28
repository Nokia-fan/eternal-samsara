class_name DamageResolver
extends RefCounted

const GameState = preload("res://core/GameState.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const Enums = preload("res://core/Enums.gd")

const Fantasy := preload("res://core/FantasyDamage.gd")
const FantasyHits := preload("res://core/FantasyHits.gd")

## 预览和结算共用伤害去向。仅在实际结算时消耗一次性转移、防止和伤害上限。
class Hit:
	var target: Variant
	var amount := 0
	var decided := false
	var self_used := false
	var assumed := 0
	var prevented := 0
	var unpreventable := false
	var combat := false
	var spent: Dictionary

	func received_by(who: Variant) -> int:
		return amount if is_same(target,who) else 0

## 829.2–3：最近的转移优先，互相转移时仍由原对象承受。
static func _receiver(s: GameState, original: Variant, consume: bool, spent: Dictionary) -> Variant:
	var target: Variant = original
	var seen := {}
	while not seen.has(target):
		seen[target] = true
		if target is UnitInstance:
			var unit: UnitInstance = target
			if unit.is_fantasy_reader():
				target = unit.owner_id
				continue
			var next: UnitInstance = s.damage_transfers.get(unit)
			if next and not spent.has(unit) and next in s.boards[unit.owner_id].face_up_units():
				spent[unit] = true
				if consume: s.damage_transfers.erase(unit)
				target = next
				continue
		var other := Fantasy.receiver(s,target)
		if not other: return target
		target = other
	return original

static func hit(s: GameState, target: Variant, amount: int, source: UnitInstance = null,
		combat: bool = false, consume: bool = false, unpreventable: bool = false, spent: Dictionary = {}, allow_transfer: bool = true) -> Hit:
	var result := Hit.new()
	result.target = target
	result.combat = combat
	result.spent = spent
	if amount <= 0 or not Fantasy.can_deal(s,source,combat,spent): return result
	if target is UnitInstance and (target.face_down or target.is_destroyed()): return result
	if target is UnitInstance and Fantasy.forbids_friendly_damage(s,source,target): return result
	if source and source.card_data and not source.effects_suppressed_this_turn:
		var innate := source.card_data.damage_unpreventable and (source.card_data.id != "M10-01" or s.mana_zone[source.owner_id].has(Enums.Element.FIRE))
		unpreventable = unpreventable or source.temporary_unpreventable or innate or preload("res://core/PrintArms.gd").axe(source) != null
	result.unpreventable = unpreventable
	if allow_transfer: result.target = _receiver(s,target,consume,spent)
	if result.target is int:
		if unpreventable or not s.prevents_player_damage(result.target):
			result.amount = Fantasy.player_amount(s,source,amount,consume)
		return result
	var u: UnitInstance = result.target
	if not is_same(u,target) and Fantasy.forbids_friendly_damage(s,source,u): return result
	var modified := amount + Fantasy.group_bonus(source,u,s,spent)
	for enemy: UnitInstance in s.boards[1-u.owner_id].face_up_units(true):
		if not enemy.effects_suppressed_this_turn and enemy.card_data and enemy.card_data.id == "G1-05":
			modified += 2
	result.amount = modified
	if not unpreventable:
		if Fantasy.prevents(s,u,combat,consume,spent):
			result.amount = 0
		else:
			result.amount = maxi(0,modified-s.boards[u.owner_id].shield_value_for(u))
		result.prevented = modified-result.amount
	return result

static func adjusted_amount(s: GameState,u: UnitInstance,amount: int,source: UnitInstance = null,combat: bool = false) -> int:
	if not u or not u.card_data: return maxi(0,amount)
	return hit(s,u,amount,source,combat).received_by(u)

## 非战斗玩家伤害仍经 GameState 入口。岳飞指定的承受者已离场则回到原结算。
static func redirect_player_damage(s: GameState,p: int,amount: int,unpreventable: bool = false,controller: int = -1) -> bool:
	if not Fantasy.receiver(s,p): return false
	var result := hit(s,p,amount,null,false,true,unpreventable)
	if result.target is int: return false
	apply_hit(s,p,result,null,false,controller)
	return true

static func deal_natural(s: GameState,u: UnitInstance,amount: int,source: UnitInstance = null) -> bool:
	return deal(s,u,amount,source,true)

static func deal(s: GameState,u: UnitInstance,amount: int,source: UnitInstance = null,
		natural: bool = false,combat: bool = false,controller: int = -1) -> bool:
	if s.is_game_over or not u or u.face_down: return false
	if amount <= 0 or u.is_destroyed(): return u.is_destroyed()
	return apply_hit(s,u,hit(s,u,amount,source,combat,true),source,natural,controller)

## 只向原受击者的调用者返回击破。代受者的退场在这里处理。
static func _resume_hit(s: GameState, original: Variant, result: Hit, source: UnitInstance, natural: bool, controller: int) -> void:
	if apply_hit(s,original,result,source,natural,controller) and original is UnitInstance:
		s.leave_field(original,s.graveyard[original.owner_id],source,false,true)

static func apply_hit(s: GameState, original: Variant, result: Hit, source: UnitInstance = null, natural: bool = false, controller: int = -1) -> bool:
	if s.is_game_over: return false
	if source: controller = source.owner_id
	elif controller < 0 and s.effect_chain.is_resolving: controller = s.effect_chain.current_controller
	if not result.combat and PrintDuel.DamageWindow.offer(s,result,controller,_resume_hit.bind(original,result,source,natural,controller)):
		return false
	# 829 承受保留原伤害来源，不能算作防止或另一方发动的反击。
	if result.assumed > 0:
		var share := result.assumed
		result.assumed = 0
		s.apply_damage_to_player(controller,share,result.unpreventable,controller)
		if s.is_game_over: return false
	if result.target is int:
		var before := s.player_hp[result.target]
		s.receive_player_damage(result.target,result.amount,result.unpreventable,controller)
		if s.player_hp[result.target] < before:
			FantasyHits.dealt(s,source,result.target,result.combat,result.spent)
		return false
	var u: UnitInstance = result.target
	if not u or u.is_destroyed(): return false
	var applied := result.amount
	var prevented := result.prevented
	if s.print_mode and prevented > 0:
		if u.card_data and u.card_data.id in ["M1-67","M1-68","M1-69"] and not u.effects_suppressed_this_turn:
			s.pending_damage_prevention_triggers.append({"owner_id":u.owner_id,"card_id":u.card_data.id,"source":u,"shield":s.boards[u.owner_id].shield_value_for(u)})
		for ally: UnitInstance in s.boards[u.owner_id].face_up_units():
			if ally.card_data.id == "M1-74" and not ally.effects_suppressed_this_turn:
				s.pending_damage_prevention_triggers.append({"owner_id":u.owner_id,"card_id":"M1-74","source":ally,"prevented_unit":u})
	if applied <= 0: return false
	if s.print_mode: Fantasy.sync_stats(s,u)
	var destroyed := u.take_damage(applied)
	FantasyHits.dealt(s,source,u,result.combat,result.spent)
	FantasyHits.received(s,u,source,applied,result.combat)
	if natural: Fantasy.natural_hit(s,u)
	# 白皮书 916.2–3：再生(X) 在每次受到伤害但未破坏时触发治疗
	if not destroyed and u.card_data != null and not u.effects_suppressed_this_turn and u.card_data.regeneration_value > 0:
		u.current_dp = mini(u.max_dp, u.current_dp + u.card_data.regeneration_value)
	if s.print_mode and u.card_data and u.card_data.id == "M1-03" and not u.effects_suppressed_this_turn:
		s.pending_unit_damage_triggers.append({"owner_id":u.owner_id,"card_name":u.card_data.card_name})
	if destroyed and not is_same(u,original):
		s.leave_field(u,s.graveyard[u.owner_id],source,false,source == null)
		return false
	return destroyed

## Resolves AI-owned triggers and exposes the next human-owned trigger as choices.
## The trigger stays queued until the player chooses a target or declines it.
static func choices(s: GameState,human_player_id: int) -> Dictionary:
	if s.is_game_over:
		s.pending_unit_damage_triggers.clear()
		s.pending_damage_prevention_triggers.clear()
		return {}
	while not s.pending_damage_prevention_triggers.is_empty():
		var trigger: Dictionary = s.pending_damage_prevention_triggers[0]
		var owner := int(trigger.owner_id)
		if owner != human_player_id:
			_resolve_ai_prevention(s,trigger)
			if s.is_game_over:
				s.pending_damage_prevention_triggers.clear()
				return {}
			continue
		return _prevention_options(s,trigger)
	while not s.pending_unit_damage_triggers.is_empty():
		var trigger: Dictionary = s.pending_unit_damage_triggers[0]
		var owner := int(trigger.owner_id)
		if owner != human_player_id:
			s.pending_unit_damage_triggers.pop_front()
			s.apply_damage_to_player(1-owner,1,false,owner)
			if s.is_game_over:
				s.pending_unit_damage_triggers.clear()
				return {}
			continue
		var source_name := str(trigger.card_name)
		return {
			"对手玩家 · %s 造成 1 点火焰伤害" % source_name: _resolve.bind(s,human_player_id,1-owner),
			"己方玩家 · %s 造成 1 点火焰伤害" % source_name: _resolve.bind(s,human_player_id,owner),
			"不发动 · %s 受伤触发" % source_name: _resolve.bind(s,human_player_id,-1)
		}
	return {}

static func _prevention_options(s: GameState,trigger: Dictionary) -> Dictionary:
	var owner := int(trigger.owner_id)
	var card_id := str(trigger.card_id)
	var source: UnitInstance = trigger.source
	var options := {}
	match card_id:
		"M1-67":
			var amount := int(trigger.shield)
			options["不发动 · 妒恨天使防止伤害"] = _skip_prevention.bind(s,trigger)
			options["神圣伤害 %d · 对方玩家" % amount] = _m1_67_damage_player.bind(s,trigger,1-owner,amount)
			options["神圣伤害 %d · 己方玩家" % amount] = _m1_67_damage_player.bind(s,trigger,owner,amount)
			for target_owner: int in [1-owner,owner]:
				for target: UnitInstance in s.boards[target_owner].face_up_units():
					if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
					if target_owner != owner and target.immune_to_opponent_battle_spirit_effects(): continue
					if s.boards[target_owner].prevents_special_damage(target): continue
					var zone := "攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
					options["神圣伤害 %d · %s%s%d · %s" % [amount,"敌方" if target_owner != owner else "己方",zone,target.slot_index+1,target.card_data.card_name]] = _m1_67_damage_unit.bind(s,trigger,target,amount)
		"M1-68":
			options["不发动 · 盲怒天使防止伤害"] = _skip_prevention.bind(s,trigger)
			if not s.deck[owner].is_empty():
				options["移出卡组顶端最多 %d 张牌" % mini(int(trigger.shield),s.deck[owner].size())] = _m1_68_exile.bind(s,trigger)
		"M1-69":
			options["不发动 · 菲薄天使防止伤害"] = _skip_prevention.bind(s,trigger)
			var board := s.boards[owner]
			for card: CardData in s.hand[owner]:
				if card.card_type != Enums.CardType.BATTLE_SPIRIT or card.total_cost > 4 or "虚华" not in card.subtypes: continue
				if card.is_unique_on_field and board.has_unit_named(card.card_name): continue
				for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
					for slot in 3:
						if board.is_slot_empty(zone,slot):
							options["放置虚华战魂 %s · %s区%d，然后抽一张牌" % [card.card_name,"攻" if zone == Enums.ZoneType.ATTACK_ZONE else "防",slot+1]] = _m1_69_place.bind(s,trigger,card,zone,slot)
		"M1-74":
			return {"自动 · 鲁西菲尔德触发抽二张牌":_m1_74_draw.bind(s,trigger)}
	return options

static func _pop_prevention(s: GameState,trigger: Dictionary) -> bool:
	if s.pending_damage_prevention_triggers.is_empty() or s.pending_damage_prevention_triggers[0] != trigger: return false
	s.pending_damage_prevention_triggers.pop_front()
	return true

static func _skip_prevention(s: GameState,trigger: Dictionary) -> void:
	_pop_prevention(s,trigger)

static func _m1_67_damage_player(s: GameState,trigger: Dictionary,target: int,amount: int) -> void:
	if not _pop_prevention(s,trigger): return
	s.apply_damage_to_player(target,amount,false,trigger.owner_id)

static func _m1_67_damage_unit(s: GameState,trigger: Dictionary,target: UnitInstance,amount: int) -> Dictionary:
	if not _pop_prevention(s,trigger): return {}
	if target and target in s.boards[target.owner_id].attack_slots+s.boards[target.owner_id].defense_slots and not s.boards[target.owner_id].prevents_special_damage(target):
		var destroyed := deal(s,target,amount)
		if destroyed: s.leave_field(target,s.graveyard[target.owner_id],null,false,true)
	return choices(s,0)

static func _m1_68_exile(s: GameState,trigger: Dictionary) -> void:
	if not _pop_prevention(s,trigger): return
	var owner := int(trigger.owner_id)
	for i in mini(int(trigger.shield),s.deck[owner].size()): s.removed[owner].append(s.deck[owner].pop_front())

static func _m1_69_place(s: GameState,trigger: Dictionary,card: CardData,zone: Enums.ZoneType,slot: int) -> Dictionary:
	if not _pop_prevention(s,trigger): return {}
	var owner := int(trigger.owner_id)
	if card not in s.hand[owner] or card.card_type != Enums.CardType.BATTLE_SPIRIT or card.total_cost > 4 or "虚华" not in card.subtypes: return choices(s,0)
	var board := s.boards[owner]
	if not board.place_unit(UnitInstance.new(card,owner,slot,zone),zone,slot): return choices(s,0)
	s.hand[owner].erase(card)
	s.draw_card(owner)
	return choices(s,0)

static func _m1_74_draw(s: GameState,trigger: Dictionary) -> void:
	if not _pop_prevention(s,trigger): return
	var owner := int(trigger.owner_id)
	for i in 2:
		if not s.draw_card(owner): break

static func _resolve_ai_prevention(s: GameState,trigger: Dictionary) -> void:
	var options := _prevention_options(s,trigger)
	if options.is_empty():
		_pop_prevention(s,trigger)
		return
	var selected := ""
	for label: String in options:
		if not label.begins_with("不发动"):
			selected = label
			break
	if selected.is_empty(): selected = str(options.keys()[0])
	var action: Callable = options[selected]
	action.call()

static func _resolve(s: GameState,human_player_id: int,target_player: int) -> Dictionary:
	if s.pending_unit_damage_triggers.is_empty(): return {}
	var trigger: Dictionary = s.pending_unit_damage_triggers.pop_front()
	if target_player >= 0: s.apply_damage_to_player(target_player,1,false,trigger.owner_id)
	return choices(s,human_player_id)
