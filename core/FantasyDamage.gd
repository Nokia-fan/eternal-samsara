extends RefCounted

## 503.6 拿破仑影响本次实际交战的战魂。状态只绑定实例，不改动共享卡面和特殊能力。
static func _napoleon_key(u: UnitInstance) -> String:
	return "M10-11:%d" % u.get_instance_id()

static func non_keyword_suppressed(s: GameState, u: UnitInstance, preview: Dictionary = {}) -> bool:
	if not u or not u.card_data: return false
	if u.effects_suppressed_this_turn: return true
	if not s: return false
	var key := _napoleon_key(u)
	return (s.used.has(key) or preview.has(key)) and u.can_lose_effects()

static func is_human(s: GameState, u: UnitInstance, preview: Dictionary = {}) -> bool:
	if not u or not u.card_data or u.face_down: return false
	if "人类" in u.card_data.subtypes: return true
	var key := _napoleon_key(u)
	return preview.has(key) or (s != null and s.used.has(key))

static func napoleon_marks(s: GameState, attacker: UnitInstance, defender: UnitInstance) -> Dictionary:
	var marks := {}
	if not s.print_mode or defender.face_down: return marks
	for ally: UnitInstance in [attacker,defender]:
		var target := defender if ally == attacker else attacker
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or target.immune_to_opponent_battle_spirit_effects(): continue
		if "幻典战灵" not in ally.card_data.subtypes and "英灵" not in ally.card_data.subtypes: continue
		if s.available_mana(ally.owner_id).count(Enums.Element.WATER) < 2: continue
		for emperor: UnitInstance in s.boards[ally.owner_id].face_up_units():
			if emperor.card_data.id != "M10-11" or non_keyword_suppressed(s,emperor): continue
			if target.allows_effect(ally.owner_id,emperor.card_data): marks[_napoleon_key(target)] = true
	return marks

## 场上持续修正按当前条件重算。旧修正单独扣除，保留单位已受伤害及其他来源的加减值。
static func combat_stats(s: GameState, u: UnitInstance, preview: Dictionary = {}) -> Vector2i:
	if not u: return Vector2i.ZERO
	var stats := Vector2i(u.current_ap,u.current_dp)
	if not s or not s.print_mode or not u.card_data or u.face_down or u.effects_suppressed_this_turn or u.stats_suppressed(): return stats
	if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return stats
	if u.has_skill("G1-47"):
		stats += (preload("res://core/EarlyAuras.gd").legion(s,u)-u.legion_bonus)*Vector2i.ONE
	var old: Vector2i = s.used.get("continuous:%d" % u.get_instance_id(),Vector2i.ZERO)
	stats -= old
	if not u.can_receive_stat_modifiers(): return stats
	var mana := s.available_mana(u.owner_id)
	if "工程师" in u.card_data.subtypes and s.mana_count(u.owner_id) >= 5 and s.mana_count(u.owner_id,Enums.Element.WIND) >= 2:
		for ally: UnitInstance in s.boards[u.owner_id].face_up_units():
			if ally.card_data.id == "M8-38" and not non_keyword_suppressed(s,ally,preview) and u.allows_effect(u.owner_id,ally.card_data):
				return Vector2i(10,10-(u.max_dp-u.current_dp))
	if non_keyword_suppressed(s,u,preview): return stats
	match u.card_data.id:
		"SP-48":
			if s.mana_count(u.owner_id) >= 4: stats.x += preload("res://core/PrintAngels.gd").spell_count(s,u.owner_id)
		"M9-30":
			for ally: UnitInstance in s.boards[u.owner_id].face_up_units():
				if ally.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "骑兵" in ally.card_data.subtypes: stats.x += 1
		"M9-32":
			if s.mana_count(u.owner_id) >= 4 and mana.count(Enums.Element.EARTH) >= 2:
				var enemy := s.available_mana(1-u.owner_id)
				stats += Vector2i.ONE * 2 * (enemy.count(Enums.Element.EARTH)+enemy.count(Enums.Element.LIGHT))
	return stats

## 落实实战数值时只写差额，回合结束随临时修正一同回收。
static func sync_stats(s: GameState, u: UnitInstance) -> void:
	if not s.print_mode or not u: return
	var key := "continuous:%d" % u.get_instance_id()
	if u.effects_suppressed_this_turn or u.face_down:
		s.used.erase(key)
		return
	if u.has_skill("G1-47"): s.refresh_print_effects()
	var delta := combat_stats(s,u)-Vector2i(u.current_ap,u.current_dp)
	if delta == Vector2i.ZERO: return
	var old: Vector2i = s.used.get(key,Vector2i.ZERO)
	s.used[key] = old+delta
	u.current_ap += delta.x
	u.temporary_ap_bonus += delta.x
	u.current_dp += delta.y
	u.max_dp += delta.y
	u.temporary_dp_bonus += delta.y

static func handles(c: CardData) -> bool:
	return c != null and c.id in ["M9-53","M10-19","6TH-02"]

static func support(c: CardData) -> String:
	if c.id == "6TH-02": return "己回合起动 · 对方战魂-10攻、失去效果。由本卡破坏该战魂后造成10点黑暗伤害"
	if c.id == "M9-53": return "起动 · 光1，1点自然伤害，对人类+5，受伤机械本回合获得先攻、突袭、进击和魔抗4"
	return "起动 · 风1，2点自然伤害，受伤战魂本回合不能被卡牌效果移动"

## 在宣言时指定公开对象，入链后不会因法力石变化重新检查门槛。
static func activation_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not u or not handles(u.card_data) or non_keyword_suppressed(s,u): return {}
	var p := u.owner_id
	if not s.has_priority(p) or u not in s.boards[p].face_up_units(): return {}
	if s.used.has(u) or s.effect_chain.has_pending(u.card_data,"",p,"field",u): return {}
	if u.card_data.id == "6TH-02": return _silver_options(s,u)
	var tesla := u.card_data.id == "M9-53"
	var element := Enums.Element.LIGHT if tesla else Enums.Element.WIND
	if element not in s.available_mana(p): return {}
	var choices := {}
	for side: int in [1-p,p]:
		for target: UnitInstance in s.boards[side].face_up_units():
			if not _legal_target(s,p,u.card_data,target): continue
			var label := "%s%s%d · %s · %d点自然伤害" % ["我方" if side == p else "对方",
				"攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",target.slot_index+1,
				target.card_data.card_name,_natural_amount(s,u.card_data,target)]
			choices[label] = _natural_effect.bind(s,u,u.card_data,target)
	return choices

static func _silver_options(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if s.active_player_id != p: return {}
	var choices := {}
	for target: UnitInstance in s.boards[1-p].face_up_units():
		if not _legal_target(s,p,u.card_data,target): continue
		var label := "变成小女孩 · 对方%s%d · %s" % [
			"攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",target.slot_index+1,target.card_data.card_name]
		choices[label] = _silver_effect.bind(s,u,target)
	return choices

static func _silver_effect(s: GameState, u: UnitInstance, target: UnitInstance) -> void:
	var p := u.owner_id
	if not s.can_resolve_effect_for(p) or s.used.has(u): return
	if not s.effect_chain.is_resolving and activation_options(s,u).is_empty(): return
	s.used[u] = true
	if p == target.owner_id or not _legal_target(s,p,u.card_data,target): return
	target.suppress_effects_this_turn()
	PrintDuel._m1_apply_temp_stats(s,target,-10,0)
	# 绑定本次起动者和实际被变身者，不能由同名卡、同一战位的替代物触发。
	s.used["6TH-02:target:%d" % u.get_instance_id()] = target

static func destruction_damage(s: GameState, source: UnitInstance, target: UnitInstance, consume: bool = false) -> int:
	if source.card_data.id != "6TH-02": return 0
	var key := "6TH-02:target:%d" % source.get_instance_id()
	if not is_same(s.used.get(key),target): return 0
	var p := target.owner_id
	var hit := DamageResolver.hit(s,p,10,source,false,consume)
	if consume:
		s.used.erase(key)
		DamageResolver.apply_hit(s,p,hit,source)
	return hit.received_by(p)

static func on_destroy(s: GameState, source: UnitInstance, target: UnitInstance) -> void:
	if _white_tiger_exiles(source,target) and not non_keyword_suppressed(s,source):
		# leave_field 随后按统一移出流程结算结界、移出区及触发。
		s.exile_on_leave[target] = true
		if not s.is_game_over:
			var p := source.owner_id
			s.player_hp[p] = mini(30,s.player_hp[p]+white_tiger_healing(s,source,target))
		return
	if not s.is_game_over: destruction_damage(s,source,target,true)

static func _white_tiger_exiles(source: UnitInstance, target: UnitInstance) -> bool:
	return source.card_data.id == "SP-76" and not source.effects_suppressed_this_turn and target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT

static func white_tiger_healing(s: GameState, source: UnitInstance, target: UnitInstance, preview: Dictionary = {}) -> int:
	if non_keyword_suppressed(s,source,preview): return 0
	if not _white_tiger_exiles(source,target) or _source_code_active(s,source.owner_id): return 0
	return target.card_data.total_cost

static func _legal_target(s: GameState, p: int, c: CardData, u: UnitInstance) -> bool:
	if u not in s.boards[u.owner_id].face_up_units() or u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	return u.allows_effect(p,c) and (p == u.owner_id or not u.immune_to_opponent_battle_spirit_effects())

static func _natural_amount(s: GameState,c: CardData,u: UnitInstance) -> int:
	if c.id == "M10-19": return 2
	return 6 if is_human(s,u) else 1

static func _natural_effect(s: GameState, source: UnitInstance, c: CardData, target: UnitInstance) -> void:
	var p := source.owner_id
	if not s.can_resolve_effect_for(p) or s.used.has(source): return
	if not s.effect_chain.is_resolving and activation_options(s,source).is_empty(): return
	s.used[source] = true
	if not _legal_target(s,p,c,target): return
	var hit := DamageResolver.hit(s,target,_natural_amount(s,c,target),source,false,true)
	if DamageResolver.apply_hit(s,target,hit,source,true):
		s.leave_field(target,s.graveyard[target.owner_id],source,false,true)
		return
	# 伤害被防止时不授予能力。再生可能补回全部防御，不能通过净防御变化判断。
	if hit.amount <= 0 or not hit.target is UnitInstance: return
	var receiver: UnitInstance = hit.target
	if not _legal_target(s,p,c,receiver): return
	if c.id == "M10-19":
		receiver.cannot_be_moved_by_card_effect_this_turn = true
	elif "机械" in receiver.card_data.subtypes:
		receiver.temporary_first_strike = true
		receiver.temporary_piercing = true
		receiver.temporary_attack_from_defense = true
		receiver.temporary_magic_resist = maxi(receiver.temporary_magic_resist,4)

## 回合内的伤害替代与限制跟随在场实例，和起动记录一同在换回合时清除。
static func redirect(s: GameState, protected: Variant, receiver: UnitInstance) -> void:
	s.damage_transfers.erase(protected)
	if protected is UnitInstance:
		protected.redirect_next_to_owner = false
	s.used[_redirect_key(protected)] = receiver

static func _redirect_key(protected: Variant) -> String:
	if protected is int: return "M8-19:player:%d" % protected
	return "M8-19:unit:%d" % protected.get_instance_id()

static func receiver(s: GameState, target: Variant) -> UnitInstance:
	var other: UnitInstance = s.used.get(_redirect_key(target))
	if other and other in s.boards[other.owner_id].face_up_units(): return other
	return null

static func protect_next(s: GameState, target: UnitInstance) -> void:
	s.used["M12-36:%d" % target.get_instance_id()] = true

## 持续效果只按当前公开战场与法力查询，不改写卡面或临时获得的能力。
static func david_blocks(s: GameState, u: UnitInstance, preview: Dictionary = {}) -> bool:
	if not s.print_mode or u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	if not u.can_lose_effects() or u.immune_to_opponent_battle_spirit_effects(): return false
	for enemy: UnitInstance in s.boards[1-u.owner_id].face_up_units():
		if enemy.card_data.id == "M9-25" and not non_keyword_suppressed(s,enemy,preview) and u.allows_effect(enemy.owner_id,enemy.card_data):
			return true
	return false

static func hannibal_applies(s: GameState, u: UnitInstance, preview: Dictionary = {}) -> bool:
	if not s.print_mode or u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	if u.card_data.id == "G2-133" and not non_keyword_suppressed(s,u,preview): return false # 战争免疫己方卡牌效果
	if s.available_mana(u.owner_id).count(Enums.Element.DARK) < 2: return false
	for ally: UnitInstance in s.boards[u.owner_id].face_up_units():
		if ally.card_data.id == "M10-54" and not non_keyword_suppressed(s,ally,preview) and u.allows_effect(u.owner_id,ally.card_data):
			return true
	return false

static func strikes_first(s: GameState, u: UnitInstance, preview: Dictionary = {}) -> bool:
	if u.face_down or u.effects_suppressed_this_turn or u.get_meta("m23_suppressed_keywords",false): return false
	return (u.strikes_first() or preload("res://core/VehicleGroups.gd").rider_keyword(u,&"first_strike") or hannibal_applies(s,u,preview)) and not david_blocks(s,u,preview)

static func can_defend(s: GameState, u: UnitInstance) -> bool:
	return preload("res://core/VehicleGroups.gd").can_defend(s,u)

## 503.6 实际交战对象确定后才触发。盖放卡在此时仍无公开费用与特征。
static func wusong_bonus(s: GameState, u: UnitInstance, other: UnitInstance) -> int:
	if not s.print_mode or u.card_data.id != "M10-03" or u.face_down or non_keyword_suppressed(s,u): return 0
	if other.face_down or other.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return 0
	if Enums.Element.FIRE not in s.available_mana(u.owner_id) or not u.allows_effect(u.owner_id,u.card_data): return 0
	return 5 if "兽" in other.card_data.subtypes or other.card_data.total_cost >= 6 else 0

# 斯罗两种魔装的交战触发只看实际交战对象。预估和结算使用同一条件，预估不登记次数。
static func armor_battle_triggers(s: GameState,u: UnitInstance,other: UnitInstance) -> bool:
	if not s.print_mode or u.card_data.id not in ["FH-51","KS-36"] or u.face_down or other.face_down: return false
	if other.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or preload("res://core/FantasyEvents.gd").triggers_blocked(s,u): return false
	if other.card_data.id in ["M1-20","SA-03"] and not other.effects_suppressed_this_turn and not u.immune_to_opponent_battle_spirit_effects(): return false
	if u.card_data.id == "FH-51": return u.owner_id == s.active_player_id
	return u.owner_id != s.active_player_id and not s.used.has("KS-36:%d" % u.get_instance_id())

static func wind_modifier(s: GameState,u: UnitInstance,target: UnitInstance) -> int:
	if not target.can_receive_stat_modifiers() or not target.allows_effect(u.owner_id,u.card_data): return 0
	if target == u: return 1
	if not s.boards[target.owner_id].in_attack_zone(target) or target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return 0
	if target.immune_to_opponent_battle_spirit_effects(): return 0
	return -1

static func battle_started(s: GameState, u: UnitInstance, other: UnitInstance) -> void:
	PrintDuel.TurnUnits.horn_trigger(s,u,other,false)
	if u.card_data.id == "KS-36" and armor_battle_triggers(s,u,other):
		s.used["KS-36:%d" % u.get_instance_id()] = true
		for target: UnitInstance in [u] + s.boards[1-u.owner_id].get_attack_units(false):
			var delta := wind_modifier(s,u,target)
			if delta: PrintDuel._m1_apply_temp_stats(s,target,delta,delta)
	var bonus := wusong_bonus(s,u,other)
	if bonus > 0: PrintDuel._m1_apply_temp_stats(s,u,bonus,bonus)

static func alexander_protects(s: GameState, u: UnitInstance, preview: Dictionary = {}) -> bool:
	if not s.print_mode or not s.boards[u.owner_id].in_attack_zone(u) or u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	var mana := s.available_mana(u.owner_id)
	if s.mana_count(u.owner_id) < 3 or mana.count(Enums.Element.DARK) < 2: return false
	for guard: UnitInstance in s.boards[u.owner_id].get_guard_units(false):
		if guard.card_data.id == "M9-29" and not non_keyword_suppressed(s,guard,preview) and u.allows_effect(u.owner_id,guard.card_data): return true
	return false

static func prevents(s: GameState, u: UnitInstance, combat: bool, consume: bool, spent: Dictionary) -> bool:
	if u.temporary_prevent_all_damage: return true
	# 800.6–7。卡牌效果造成的物理伤害也属特殊伤害。按转移后的实际承受者判断。
	if not combat and s.boards[u.owner_id].prevents_special_damage(u): return true
	var key := "M12-36:%d" % u.get_instance_id()
	if s.used.has(key) and not spent.has(key):
		spent[key] = true
		if consume: s.used.erase(key)
		return true
	if u.card_data.id == "SP-29" and not non_keyword_suppressed(s,u,spent) and s.boards[u.owner_id].in_attack_zone(u):
		return true
	if alexander_protects(s,u,spent): return true
	if combat and s.active_player_id == u.owner_id and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT:
		if ("英灵" in u.card_data.subtypes or "瓦尔基莉" in u.card_data.subtypes) and hannibal_applies(s,u,spent): return true
		if combat_stats(s,u,spent).x + int(spent.get("bonus:%d" % u.get_instance_id(),0)) == 5:
			for ally: UnitInstance in s.boards[u.owner_id].face_up_units():
				if ally.card_data.id == "M12-35" and not non_keyword_suppressed(s,ally,spent): return true
	return false

static func natural_hit(s: GameState, u: UnitInstance) -> void:
	if u.card_data.id != "M9-52" or non_keyword_suppressed(s,u): return
	var mana := s.available_mana(u.owner_id)
	if s.mana_count(u.owner_id) >= 4 and mana.count(Enums.Element.LIGHT) >= 2:
		s.used["M9-52:%d" % u.get_instance_id()] = true

static func can_deal(s: GameState, source: UnitInstance, combat: bool, preview: Dictionary = {}) -> bool:
	if not source or not source.card_data: return true
	match source.card_data.id:
		"M9-52":
			# 爱迪生的限制是规则式效果，通常的效果失效不能解除。
			return not combat or s.used.has("M9-52:%d" % source.get_instance_id()) or preview.has(_napoleon_key(source)) or s.used.has(_napoleon_key(source))
		"G2-133":
			return non_keyword_suppressed(s,source,preview) or preload("res://core/G2Targets.gd").expensive(s,1-source.owner_id,5)
	return true

static func forbids_friendly_damage(s: GameState, source: UnitInstance, target: UnitInstance) -> bool:
	if not source or source.owner_id != target.owner_id or not source.card_data: return false
	if source.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or "幻典战灵" not in source.card_data.subtypes: return false
	return _source_code_active(s,source.owner_id)

static func _source_code_active(s: GameState,p: int) -> bool:
	for extra: CardData in s.extra_deck[p]:
		if extra.id == "SP-105": return true
	return false

static func combat_bonus(s: GameState, source: UnitInstance, consume: bool) -> int:
	if source.card_data.id != "M9-14": return 0
	var key := "M9-14:bonus:%d" % source.get_instance_id()
	if not s.used.has(key): return 0
	if consume: s.used.erase(key)
	return 10


static func group_bonus(source: UnitInstance, u: UnitInstance, s: GameState = null, preview: Dictionary = {}) -> int:
	if not source or not source.card_data or non_keyword_suppressed(s,source,preview) or not is_human(s,u,preview): return 0
	if source.card_data.id == "M8-60": return 10
	for rider: CardData in source.mounted_spirits:
		if rider.id == "M8-60": return 10
	return 0

static func has_piercing(s: GameState, u: UnitInstance) -> bool:
	if u.effects_suppressed_this_turn or u.temporary_lost_piercing or u.temporary_keyword_loss: return false
	if preload("res://core/RevisedContinuous.gd").loses_flight_and_piercing(u): return false
	if preload("res://core/ValkyrieGuna.gd").blocks_piercing(s,u): return false
	if u.temporary_piercing or preload("res://core/PrintArms.gd").axe(u): return true
	if preload("res://core/Formations.gd").grants_piercing(s,u): return true
	if preload("res://core/VehicleGroups.gd").rider_keyword(u,&"has_piercing"): return true
	if not u.card_data.has_piercing: return false
	match u.card_data.id:
		"G2-133": return preload("res://core/M23Effects.gd").meets(s,u.owner_id,{Enums.Element.LIGHT:2})
		"M13-37": return s.mana_count(u.owner_id) >= 4
	return true

static func limit_xiaoming(s: GameState, p: int) -> void:
	s.used["M13-37:limit:%d" % p] = true

## 小明的同名上限按玩家、回合累计，重进场或再次起动均不重置。
static func player_amount(s: GameState, source: UnitInstance, amount: int, consume: bool) -> int:
	if not source or not source.card_data: return amount
	if source.temporary_no_player_damage or source.card_data.id in ["M8-20","M8-40"]: return 0
	if source.card_data.id != "M13-37": return amount
	var p := source.owner_id
	var key := "M13-37:damage:%d" % p
	var done := int(s.used.get(key,0))
	if s.used.has("M13-37:limit:%d" % p): amount = mini(amount,maxi(0,15-done))
	if consume and amount > 0: s.used[key] = done+amount
	return amount
