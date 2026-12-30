class_name DamageResolver
extends RefCounted

const GameState = preload("res://core/GameState.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const Enums = preload("res://core/Enums.gd")

const Protect := preload("res://core/M23Protection.gd")
const M23Combat := preload("res://core/M23Combat.gd")
const EarlyBattle := preload("res://core/EarlyCombat.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")
const FantasyHits := preload("res://core/FantasyHits.gd")
const Units := preload("res://core/M1Units.gd")
const Rules := preload("res://core/EarlyRules.gd")

## 预览和结算共用伤害去向。仅在实际结算时消耗一次性转移、防止和伤害上限。
class Hit:
	var target: Variant
	var amount := 0
	var applied := 0
	var divine := false
	var replaced := false
	var decided := false
	var self_used := false
	var assumed := 0
	var prevented := 0
	var minus_ap_counters := 0
	var unpreventable := false
	var combat := false
	var spent: Dictionary
	var magic_item: Dictionary
	var source: UnitInstance

	func received_by(who: Variant) -> int:
		return amount if is_same(target,who) else 0

	func completed(who: Variant,requested: int) -> bool:
		return not replaced and is_same(target,who) and applied >= requested

## 玩家伤害仍沿用无参继续动作。只有依赖前段的效果需要读取本次命中。
class PlayerFollowup extends RefCounted:
	var action: Callable
	var hit: Hit

	func finish(_keep: RefCounted) -> void:
		action.call(hit)

static func observe_player(action: Callable) -> Callable:
	var followup := PlayerFollowup.new()
	followup.action = action
	return followup.finish.bind(followup)

static func set_redirect(s: GameState, protected: Variant, receiver: UnitInstance) -> void:
	Protect.new_transfer(s,protected)
	if protected is UnitInstance: protected.redirect_next_to_owner = false
	s.damage_transfers[protected] = receiver

static func set_redirect_to_owner(s: GameState, target: UnitInstance) -> void:
	Protect.new_transfer(s,target)
	s.damage_transfers.erase(target)
	target.redirect_next_to_owner = true

## 829.2–3。最近的转移优先，互相转移时仍由原对象承受。
static func _receiver(s: GameState, original: Variant, consume: bool, spent: Dictionary,
		source: UnitInstance = null,combat: bool = false) -> Variant:
	var target: Variant = source.owner_id if combat and Protect.to_owner(s,source,original) else original
	var seen := {}
	while not seen.has(target):
		seen[target] = true
		var special := Protect.special_receiver(s,target) if not combat else null
		if special and not spent.has(target):
			spent[target] = true
			if consume: Protect.consume_special(s,target)
			target = special
			continue
		var next: UnitInstance = s.damage_transfers.get(target)
		if next and not spent.has(target) and next in Units.all_units(s.boards[next.owner_id]):
			spent[target] = true
			if consume: s.damage_transfers.erase(target)
			target = next
			continue
		if target is UnitInstance:
			var unit: UnitInstance = target
			if unit.redirect_next_to_owner and not spent.has(unit):
				spent[unit] = true
				if consume: unit.redirect_next_to_owner = false
				target = unit.owner_id
				continue
			if unit.is_fantasy_reader():
				target = unit.owner_id
				continue
		var other := Fantasy.receiver(s,target)
		if not other: return target
		target = other
	return original

## 魔法药剂修改实际承受者的特殊伤害。先确定伤害去向，随后计算防止。
static func special_damage_bonus(s: GameState, target: Variant) -> int:
	if not s.print_mode: return 0
	var unit: UnitInstance = target if target is UnitInstance else null
	if unit and unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return 0
	var owner: int = unit.owner_id if unit else target
	if not unit and s.used.has("player_opponent_immunity_%d" % owner): return 0
	var bonus := 0
	for potion: CardData in s.boards[1-owner].magic_slots:
		if not potion or potion.id != "M5-89" or not Rules.magic_active(s,potion): continue
		if unit and (Rules.shielded(s,1-owner,potion,unit) or not unit.allows_effect(1-owner,potion,false,"automatic")): continue
		bonus += 1
	return bonus

## 824.2。甲骨真经的防止量跨次累积。先预估同一场交战的多次命中，只有结算会扣减。
static func player_amount(s: GameState, p: int, amount: int, unpreventable: bool, consume: bool, spent: Dictionary = {}, combat: bool = false) -> int:
	if amount <= 0 or unpreventable: return amount
	if s.prevents_player_damage(p) or (combat and s.used.has("P2-54:combat:%d" % p)): return 0
	amount = maxi(0,amount - int(s.used.get("M6-01:damage:%d" % p,0)))
	if amount == 0: return 0
	if not combat and s.print_mode and preload("res://core/G2Fleet.gd").protects_player(s,p): return 0
	var key := "M13-27:next:%d" % p
	if s.used.has(key) and not spent.has(key):
		spent[key] = true
		if consume: s.used.erase(key)
		return 0
	key = "M1-106:%d" % p
	var left := int(spent.get(key,s.used.get(key,0)))
	if left <= 0: return amount
	var blocked := mini(left,amount)
	left -= blocked
	spent[key] = left
	if consume:
		if left > 0: s.used[key] = left
		else: s.used.erase(key)
	return amount-blocked

static func hit(s: GameState, target: Variant, amount: int, source: UnitInstance = null,
		combat: bool = false, consume: bool = false, unpreventable: bool = false, spent: Dictionary = {}, allow_transfer: bool = true,
		divine: bool = false, magic_item: Dictionary = {}, controller: int = -1) -> Hit:
	if target != null and s.used.has(preload("res://core/JourneyRelics.gd").prevention_key(target)): unpreventable = true
	var result := Hit.new()
	result.target = target
	result.combat = combat
	result.spent = spent
	result.magic_item = magic_item
	result.source = source
	result.divine = not combat and (divine or preload("res://core/G2Divine.gd").identify(s,source))
	if amount <= 0 or not Fantasy.can_deal(s,source,combat,spent): return result
	if target is UnitInstance and (target.face_down or target.is_destroyed()): return result
	if target is UnitInstance and Fantasy.forbids_friendly_damage(s,source,target): return result
	if not combat: amount += preload("res://core/M23Auras.gd").additional_damage(s,source)
	if source and source.get_meta("m23_unpreventable",false): unpreventable = true
	if source and source.card_data and not source.effects_suppressed_this_turn:
		var innate := source.card_data.damage_unpreventable and (source.card_data.id != "M10-01" or s.available_mana(source.owner_id).has(Enums.Element.FIRE))
		unpreventable = unpreventable or source.temporary_unpreventable or innate or preload("res://core/PrintArms.gd").axe(source) != null
		unpreventable = unpreventable or (combat and source.has_skill("G2-105"))
	if source and source.temporary_untransferable: allow_transfer = false
	result.unpreventable = unpreventable
	if allow_transfer: result.target = _receiver(s,target,consume,spent,source,combat)
	if not combat: amount += special_damage_bonus(s,result.target)
	if result.target is int:
		if result.divine and preload("res://core/G2Divine.gd").forbidden(s,result.target):
			return result
		var limited := Fantasy.player_amount(s,source,amount,false)
		if not unpreventable and (EarlyBattle.stops(s,result.target,source,combat,controller) or (combat and Protect.stops_player_hit(s,result.target,source))):
			result.prevented = limited
			return result
		result.amount = player_amount(s,result.target,limited,unpreventable,consume,spent,combat)
		if consume and result.amount > 0: Fantasy.player_amount(s,source,result.amount,true)
		result.prevented = limited-result.amount
		return result
	var u: UnitInstance = result.target
	if not is_same(u,target) and Fantasy.forbids_friendly_damage(s,source,u): return result
	var active_armor := s.print_mode and u.has_skill("P1-60") and not Fantasy.non_keyword_suppressed(s,u,spent)
	if active_armor and not combat: amount += 2
	if not combat:
		var armor_count := preload("res://core/P3EnchantLimits.gd").combat_armor(u)
		if armor_count > 0:
			amount += 14 * armor_count
			unpreventable = true
			result.unpreventable = true
	var modified := EarlyBattle.amount(s,u,amount+Fantasy.group_bonus(source,u,s,spent))
	result.amount = modified
	if not unpreventable and modified > 0:
		if EarlyBattle.stops(s,u,source,combat,controller) or Fantasy.prevents(s,u,combat,consume,spent):
			result.amount = 0
		else:
			result.amount = maxi(0,modified-s.boards[u.owner_id].shield_value_for(u))
			result.amount = Protect.absorb(s,u,result.amount,consume,spent)
		result.prevented = modified-result.amount
	# 824.5、915.2。先防止，只把本可造成的部分改为指示物。
	if result.amount > 0 and EarlyBattle.replaces(s,u,source if source else EarlyBattle.enchant_host(s,magic_item)):
		result.minus_ap_counters = result.amount
		result.amount = 0
	elif result.amount > 0:
		var reduction := EarlyBattle.reduction(s,u,combat)
		if active_armor and combat: reduction += 2
		result.amount = maxi(0,result.amount-reduction)

	return result

static func adjusted_amount(s: GameState,u: UnitInstance,amount: int,source: UnitInstance = null,combat: bool = false) -> int:
	if not u or not u.card_data: return maxi(0,amount)
	return hit(s,u,amount,source,combat).received_by(u)

## 指定玩家的战魂效果保留来源。转移、防止和造成伤害的触发都看到实际来源。
static func player_target(s: GameState, p: int, source: UnitInstance) -> bool:
	if s.deck_immune_to_activation(p): return false
	if not source or p == source.owner_id: return true
	return not preload("res://core/FantasyEvents.gd").protects_player_and_deck(s,p,source.card_data)

static func from_unit_to_player(s: GameState, p: int, amount: int, source: UnitInstance) -> void:
	if not player_target(s,p,source): return
	apply_hit(s,p,hit(s,p,amount,source,false,true),source)

## 非战斗玩家伤害仍经 GameState 入口。岳飞指定的承受者已离场则回到原结算。
static func redirect_player_damage(s: GameState,p: int,amount: int,unpreventable: bool = false,source_owner: int = -1,divine: bool = false,after: Callable = Callable()) -> bool:
	if not s.damage_transfers.has(p) and not Fantasy.receiver(s,p) and not Protect.special_receiver(s,p): return false
	var result := hit(s,p,amount,null,false,true,unpreventable,{},true,divine)
	var complete := _finish_player.bind(result,after) if after.is_valid() else Callable()
	apply_hit(s,p,result,null,false,source_owner,complete)
	return true

static func _finish_player(_destroyed: bool, result: Hit, after: Callable) -> void:
	var followup := after.get_object() as PlayerFollowup
	if followup: followup.hit = result
	after.call()

static func deal_natural(s: GameState,u: UnitInstance,amount: int,source: UnitInstance = null) -> bool:
	return deal(s,u,amount,source,true)

static func deal(s: GameState,u: UnitInstance,amount: int,source: UnitInstance = null,
		natural: bool = false,combat: bool = false,controller: int = -1,after: Callable = Callable()) -> bool:
	if s.is_game_over or not u or u.face_down:
		if after.is_valid(): after.call(false)
		return false
	if amount <= 0 or u.is_destroyed():
		var destroyed := u.is_destroyed()
		if after.is_valid(): after.call(destroyed)
		return destroyed
	return apply_hit(s,u,hit(s,u,amount,source,combat,true,false,{},true,false,{},controller),source,natural,controller,after)

## 只向原受击者的调用者返回击破。代受者的退场在这里处理。
static func _resume_hit(s: GameState, original: Variant, result: Hit, source: UnitInstance, natural: bool, controller: int, after: Callable, kind: String, card: CardData, effect_unit: UnitInstance) -> void:
	# 防止选择的上下文属于保护者。伤害继续时恢复原先的来源。
	s.with_effect_scope(kind,controller,_resume_in_scope.bind(s,original,result,source,natural,controller,after),false,card,effect_unit)

static func _resume_in_scope(s: GameState, original: Variant, result: Hit, source: UnitInstance, natural: bool, controller: int, after: Callable) -> Dictionary:
	var completed := after if after.is_valid() else _send_destroyed_to_grave.bind(s,original,source,controller)
	apply_hit(s,original,result,source,natural,controller,completed)
	return {}

static func _send_destroyed_to_grave(destroyed: bool,s: GameState,original: Variant,source: UnitInstance,controller: int) -> void:
	if destroyed and original is UnitInstance:
		preload("res://core/M1Units.gd").leave(s,original,s.graveyard[original.owner_id],source,true,false,controller)

## 提供继续动作时，击破去向与随后的效果由该动作负责。
static func apply_hit(s: GameState, original: Variant, result: Hit, source: UnitInstance = null, natural: bool = false, controller: int = -1, after: Callable = Callable()) -> bool:
	# 入链的效果可以保留发动者，同时用实体记录伤害来源。
	if controller < 0: controller = source.owner_id if source else s.current_effect_controller
	if not s.is_game_over and not result.combat:
		var kind := s.current_effect_kind
		# 确保已离开连锁的无类别伤害仍可覆盖防止选项的来源。
		if kind.is_empty(): kind = "damage"
		var resume := _resume_hit.bind(original,result,source,natural,controller,after,kind,s.current_effect_card,s._scope_unit)
		if PrintDuel.DamageWindow.offer(s,result,controller,resume): return false
	var destroyed := _apply_resolved_hit(s,original,result,source,natural,controller)
	if after.is_valid(): after.call(destroyed)
	return destroyed

static func _apply_resolved_hit(s: GameState, original: Variant, result: Hit, source: UnitInstance, natural: bool, controller: int) -> bool:
	if s.is_game_over: return false
	# 829 承受保留原伤害来源，不能算作防止或另一方发动的反击。
	if result.assumed > 0:
		var share := result.assumed
		result.assumed = 0
		var before := s.player_hp[controller]
		s.apply_damage_to_player(controller,player_amount(s,controller,share,result.unpreventable,true,result.spent,result.combat),result.unpreventable,controller,true)
		if s.player_hp[controller] < before:
			preload("res://core/OfficialDamageRules.gd").player_hit(s,source,result.combat,result.spent)
		if s.is_game_over: return false
	if result.target is int:
		var before := s.player_hp[result.target]
		s.apply_damage_to_player(result.target,result.amount,result.unpreventable,controller,true)
		result.applied = maxi(0,before-s.player_hp[result.target])
		if result.applied > 0:
			preload("res://core/OfficialDamageRules.gd").player_hit(s,source,result.combat,result.spent)
			preload("res://core/M1Dark.gd").drain(s,source,before-s.player_hp[result.target])
			if result.combat:
				EarlyBattle.dealt(s,source,result.target,result.spent)
				preload("res://core/M1Units.gd").dealt(s,source,result.spent)
			FantasyHits.dealt(s,source,result.target,result.combat,result.spent)
			M23Combat.on_damage(s,source,result.target,before-s.player_hp[result.target],result.combat,result.spent)
			preload("res://core/G2Effects.gd").on_damage(s,source,result.target,before-s.player_hp[result.target],result.combat,result.spent)
		return false
	var u: UnitInstance = result.target
	if not u or u.is_destroyed(): return false
	var applied := result.amount
	var prevented := result.prevented
	if s.print_mode and prevented > 0:
		M23Combat.prevented(s,u,result.combat)
		preload("res://core/G2Angels.gd").prevented(s,u,result.combat)
		preload("res://core/M1Light.gd").prevented(s,u)
	if result.minus_ap_counters > 0:
		u.adjust_counters(-1,0,result.minus_ap_counters)
		return false
	if applied <= 0: return false
	if s.print_mode: Fantasy.sync_stats(s,u)
	var destroyed := u.take_damage(applied,result.combat)
	result.applied = applied
	if result.combat: preload("res://core/JourneyRelics.gd").combat_hit(s,source,u)
	preload("res://core/OfficialDamageRules.gd").unit_hit(s,source,u,result.combat,result.spent)
	if result.combat: preload("res://core/M1Field.gd").hurt(s,u)
	EarlyBattle.hurt_unit(s,u,source,result.magic_item)
	if result.combat: EarlyBattle.dealt(s,source,u,result.spent)
	if result.combat: preload("res://core/M1Units.gd").dealt(s,source,result.spent)
	FantasyHits.dealt(s,source,u,result.combat,result.spent)
	M23Combat.on_damage(s,source,u,applied,result.combat,result.spent)
	preload("res://core/G2Effects.gd").on_damage(s,source,u,applied,result.combat,result.spent)
	FantasyHits.received(s,u,source,applied,result.combat)
	if u.card_data.id == "SP-163": preload("res://core/DiyCao.gd").received(s,u,applied,result.combat)
	if natural: Fantasy.natural_hit(s,u)
	# 白皮书 916.2–3：再生(X) 在每次受到伤害但未破坏时触发治疗
	if not destroyed and EarlyBattle.regeneration(u) > 0:
		u.current_dp = mini(u.max_dp,u.current_dp+EarlyBattle.regeneration(u))
	if s.print_mode and u.card_data and Units.key(u.card_data) == "M1-03" and not u.effects_suppressed_this_turn:
		s.pending_unit_damage_triggers.append({"owner_id":u.owner_id,"card_name":u.card_data.card_name,"source":u})
	if destroyed and not result.magic_item.is_empty():
		EarlyBattle.group_destroyed(s,u,EarlyBattle.enchant_host(s,result.magic_item))
	if destroyed and not is_same(u,original):
		if result.combat and M23Combat.remove_hit(s,source,result): return false
		if not result.combat or not preload("res://core/G2Effects.gd").defer_combat_destroy(s,u,source):
			Units.leave(s,u,s.graveyard[u.owner_id],source,true,false,-1,result.combat)
		return false
	return destroyed

## Resolves AI-owned triggers and exposes the next human-owned trigger as choices.
## The trigger stays queued until the player chooses a target or declines it.
static func choices(s: GameState,human_player_id: int, dispatch: bool = false) -> Dictionary:
	if s.manual_damage_queue and not dispatch: return {}
	if s.is_game_over:
		s.pending_unit_damage_triggers.clear()
		s.pending_damage_prevention_triggers.clear()
		return {}
	while not s.pending_unit_damage_triggers.is_empty():
		var trigger: Dictionary = s.pending_unit_damage_triggers[0]
		var owner := int(trigger.owner_id)
		if owner != human_player_id:
			s.pending_unit_damage_triggers.pop_front()
			from_unit_to_player(s,1-owner,1,trigger.get("source"))
			if s.is_game_over:
				s.pending_unit_damage_triggers.clear()
				return {}
			continue
		var source_name := str(trigger.card_name)
		var offers := {}
		if player_target(s,1-owner,trigger.get("source")):
			offers["对手玩家 · %s 造成 1 点火焰伤害" % source_name] = _resolve.bind(s,human_player_id,1-owner)
		offers["己方玩家 · %s 造成 1 点火焰伤害" % source_name] = _resolve.bind(s,human_player_id,owner)
		offers["不发动 · %s 受伤触发" % source_name] = _resolve.bind(s,human_player_id,-1)
		return offers
	return {}

static func _resolve(s: GameState,human_player_id: int,target_player: int) -> Dictionary:
	if s.pending_unit_damage_triggers.is_empty(): return {}
	var trigger: Dictionary = s.pending_unit_damage_triggers.pop_front()
	if target_player >= 0: from_unit_to_player(s,target_player,1,trigger.get("source"))
	return choices(s,human_player_id)
