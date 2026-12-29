extends RefCounted
## 800、801、824、903。战伤、转移后的实际承受者、击破和组群分别判定。
const R := preload("res://core/EarlyRules.gd")
const Targets := preload("res://core/EarlyTargets.gd")
const Auras := preload("res://core/EarlyAuras.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const Units := preload("res://core/M1Units.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")

static func battle_bonus(s: GameState,u: UnitInstance) -> int:
	if not s.print_mode or not u or u.face_down or not u.can_receive_stat_modifiers(): return 0
	if u.has_skill("G1-32"): return 2
	if u.has_skill("S2-01") and u.current_zone == R.DEF and not s.used.has(_guard_key(u)): return 1
	return 0

static func _guard_key(u: UnitInstance) -> String:
	return "S2-01:%d" % u.get_instance_id()

static func thorn(s: GameState,attacker: UnitInstance,defender: UnitInstance) -> bool:
	return s.print_mode and defender.has_skill("G1-33") and attacker.card_data.card_type == R.SPIRIT and Fantasy.has_piercing(s,attacker)

static func fox_penalty(s: GameState,fox: UnitInstance,other: UnitInstance) -> int:
	if not s.print_mode or not fox.has_skill("FH-19") or other.card_data.card_type != R.SPIRIT: return 0
	if "人类" not in other.card_data.subtypes or not other.can_receive_stat_modifiers(): return 0
	return -2 if other.allows_effect(fox.owner_id,fox.card_data,false,"trigger") else 0

static func begin(s: GameState,attacker: UnitInstance,defender: UnitInstance) -> void:
	for u: UnitInstance in [attacker,defender]:
		var bonus := battle_bonus(s,u)
		if bonus == 0: continue
		if u.has_skill("S2-01"): s.used[_guard_key(u)] = true
		R.buff(s,u,bonus,bonus)
	for u: UnitInstance in [attacker,defender]:
		var against := defender if u == attacker else attacker
		var penalty := fox_penalty(s,against,u)
		if penalty: R.buff(s,u,0,penalty)
	if thorn(s,attacker,defender): special(s,defender,defender.owner_id,3)

static func amount(s: GameState,u: UnitInstance,n: int) -> int:
	if not s.print_mode or u.card_data.card_type != R.SPIRIT: return n
	var p := u.owner_id
	for enemy: UnitInstance in s.boards[1-p].face_up_units():
		if enemy.has_skill("G1-05") and u.allows_effect(1-p,enemy.card_data): n += 2
	return maxi(0,n)

static func reduction(s: GameState,u: UnitInstance,combat: bool) -> int:
	if combat or not s.print_mode or u.card_data.card_type != R.SPIRIT or "鸟" not in u.card_data.subtypes: return 0
	var value := 0
	for bird: UnitInstance in s.boards[u.owner_id].face_up_units():
		if bird.has_skill("S1-03") and u.allows_effect(u.owner_id,bird.card_data): value += 1
	return value

static func protected_side(s: GameState,p: int,c: CardData,controller: int) -> bool:
	if not s.print_mode or not c or controller != 1-p or c.card_type != R.SPIRIT: return false
	for ally: UnitInstance in s.boards[p].face_up_units():
		if ally.has_skill("G1-42"): return true
	return false

static func stops(s: GameState,target: Variant,source: UnitInstance,combat: bool,controller: int = -1) -> bool:
	if not s.print_mode: return false
	if target is UnitInstance:
		var u: UnitInstance = target
		if u.prevent_all_damage: return true
		if combat or u.card_data.card_type != R.SPIRIT: return false
		if u.has_skill("G1-30"): return true
		if "王" in u.card_data.subtypes:
			for ally: UnitInstance in s.boards[u.owner_id].face_up_units():
				if ally.has_skill("G1-59"): return true
	if combat:
		return target is int and preload("res://core/RevisedContinuous.gd").prevents_flight_damage(s,target,source)
	var p: int = target if target is int else target.owner_id
	if controller < 0: controller = source.owner_id if source else s.current_effect_controller
	return protected_side(s,p,source.card_data if source else s.current_effect_card,controller)

## 结界起动的伤害来源是该魔法，组群触发另取仍在场上的基础卡。
static func enchant_host(s: GameState,item: Dictionary) -> UnitInstance:
	if item.get("zone") != "enchant": return null
	if not R.Magic.present(s,item.attachment.owner_id,item): return null
	return item.host.current_target()

static func replaces(s: GameState,u: UnitInstance,source: UnitInstance) -> bool:
	if not s.print_mode or not source or u.card_data.card_type != R.SPIRIT or not u.accepts_counters(): return false
	for wolf: UnitInstance in Units.instances(Auras.base_of(s,source)):
		if wolf.has_skill("G1-57") and u.allows_effect(wolf.owner_id,wolf.card_data,false,"trigger"): return true
	return false

static func regeneration(u: UnitInstance) -> int:
	if not u.card_data or u.effects_suppressed_this_turn: return 0
	var n := u.card_data.regeneration_value + u.enchanted_regeneration
	if u.petrify_bonus() > 0: n += 2
	for model: CardData in u.acquired_effects: n += model.regeneration_value
	if not u.copied_kings.is_empty() and u.has_skill("M1-86"): n += 3
	return n

static func special(s: GameState,source: UnitInstance,p: int,n: int) -> void:
	if s.is_game_over or n < 1 or s.player_immune_to(p,source.owner_id): return
	var hit := DamageResolver.hit(s,p,n,source,false,true)
	DamageResolver.apply_hit(s,p,hit,source)

static func hurt_player(s: GameState,p: int) -> void:
	if not s.print_mode or s.is_game_over: return
	for ally: UnitInstance in Units.all_units(s.boards[p]):
		if ally.has_skill("G1-63"): s.queue_card_event(p,ally.card_data,_offer,{"unit":ally})

static func hurt_unit(s: GameState,u: UnitInstance,source: UnitInstance,item: Dictionary = {}) -> void:
	if not s.print_mode or not u.has_skill("G1-62"): return
	if not item.is_empty():
		s.queue_card_event(u.owner_id,u.card_data,_offer,{"unit":u,"item":item})
	elif source and (source != u or not u.is_destroyed()):
		s.queue_card_event(u.owner_id,u.card_data,_offer,{"unit":u,"source":source})

static func dealt(s: GameState,source: UnitInstance,victim: Variant,spent: Dictionary) -> void:
	if not s.print_mode or not source or source.face_down or s.is_game_over: return
	# 突袭溢出不重复计相同组群的战斗伤害时点。仅对玩家触发者单独判断。
	var p := source.owner_id
	var mark := "early:dealt:%d" % source.get_instance_id()
	var general := not spent.has(mark)
	spent[mark] = true
	var player := victim is int and not spent.has(mark+":player")
	if player: spent[mark+":player"] = true
	if not general and not player: return
	var members: Array[UnitInstance] = [source]
	for i in source.mounted_spirits.size(): members.append(Groups.passenger(source,i))
	for member: UnitInstance in members:
		if player:
			if member.has_skill("G1-13") or member.has_skill("G1-14"): s.queue_card_event(p,member.card_data,_offer)
			if member.has_skill("S3-01") and victim != p and R.count(s,p,Enums.Element.LIGHT,3,5):
				s.queue_card_event(p,member.card_data,_offer)
		if not general: continue
		if member.has_skill("G1-36"): s.queue_card_event(p,member.card_data,_offer)
		if member == source and source.has_skill("G1-61") and s.hand[p].size() <= 2:
			s.queue_card_event(p,member.card_data,_offer,{"unit":source,"power":maxi(0,Fantasy.combat_stats(s,source).x)})
	if general and not R.Cost.muted(s):
		for member: UnitInstance in members:
			for entry: Dictionary in member.attached_enchantments:
				if entry.card.id == "G1-37": s.queue_card_event(entry.owner_id,entry.card,_offer)

static func destroyed(s: GameState,u: UnitInstance,source: UnitInstance,combat: bool) -> void:
	if not s.print_mode or not source or source == u or u.face_down or u.card_data.card_type != R.SPIRIT: return
	var p := source.owner_id
	if source.has_skill("G1-02") or (combat and source.has_skill("G1-03")):
		var n := 5 if source.has_skill("G1-02") else maxi(0,Fantasy.combat_stats(s,source).x)
		s.queue_card_event(p,source.card_data,_offer,{"unit":source,"power":n})
	group_destroyed(s,u,source)

static func group_destroyed(s: GameState,u: UnitInstance,source: UnitInstance) -> void:
	if not source or u.face_down or u.card_data.card_type != R.SPIRIT: return
	for member: UnitInstance in Units.instances(Auras.base_of(s,source)):
		if member.has_skill("G1-58") and R.count(s,member.owner_id,Enums.Element.DARK,2,4):
			member.temporary_max_attacks_per_turn = member.get_max_attacks_per_turn()+1
			member.has_attacked_this_turn = member.attacks_performed_this_turn >= member.get_max_attacks_per_turn()
		for entry: Dictionary in member.attached_enchantments:
			if entry.card.id == "G1-79" and R.magic_active(s,entry.card): s.queue_card_event(entry.owner_id,entry.card,_offer)

static func _offer(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	var out := {}
	match c.id:
		"G1-02","G1-03":
			var n: int = event.power
			for side: int in [1-p,p]:
				if not s.player_immune_to(side,p):
					out[("对方" if side != p else "己方")+"玩家 · %d点火焰伤害" % n] = special.bind(s,event.unit,side,n)
			if c.id == "G1-03":
				for target: UnitInstance in R.field_units(s,p,c,[1-p,p]):
					out["%s · %d点火焰伤害" % [R.label(p,target),n]] = _fire.bind(s,event.unit,target,n)
			return R.optional(out,"不造成伤害")
		"G1-13","G1-37","G1-79": out[c.card_name+" · 抽1张"] = R.draw.bind(s,p)
		"G1-14": return Targets.destroy_magic(s,p,c)
		"G1-36": return R.optional(Targets.movement(s,p,c),"不移动")
		"G1-61":
			out["对方玩家 · %d点物理伤害" % event.power] = special.bind(s,event.unit,1-p,event.power)
		"G1-62":
			if event.has("item"):
				var item: Dictionary = event.item
				var owner: int = item.attachment.owner_id
				if R.Magic.present(s,owner,item,c,p != owner):
					out["破坏伤害来源 · "+item.label] = R.Magic.destroy_target.bind(s,owner,item,p,c)
				return R.optional(out,"保留来源")
			var card: UnitInstance = event.source.current_target()
			if R.target(s,p,c,card,false,false):
				out["破坏伤害来源 · "+R.label(p,card)] = _retaliate.bind(s,event.unit,card)
			return R.optional(out,"保留来源")
		"G1-63":
			if Units.active(s,event.unit) and event.unit.accepts_counters():
				out["烈爪狼人 · 放置+1/+0指示物"] = _counter.bind(s,event.unit)
			return R.optional(out,"不放指示物")
		"S3-01":
			var minimum := 2147483647
			for target: UnitInstance in Units.all_units(s.boards[1-p]):
				if target.card_data.card_type == R.SPIRIT: minimum = mini(minimum,target.field_total_cost())
			for target: UnitInstance in R.field_units(s,p,c,[1-p],true):
				if target.field_total_cost() == minimum and not target.has_skill("G2-73"):
					out["最低费用%d · %s → 卡组底" % [minimum,R.label(p,target)]] = R.move.bind(s,p,c,target,s.deck[1-p])
			return R.optional(out,"不移回卡组")
	return out

static func _counter(s: GameState,u: UnitInstance) -> void:
	if Units.active(s,u): u.adjust_counters(1,0)

static func _retaliate(s: GameState,unit: UnitInstance,old: UnitInstance) -> void:
	var source := old.current_target()
	if R.target(s,unit.owner_id,unit.card_data,source,false,false):
		Units.leave(s,source,s.graveyard[source.owner_id],unit,true)

static func _fire(s: GameState,source: UnitInstance,old: UnitInstance,n: int) -> void:
	var victim := old.current_target()
	if R.target(s,source.owner_id,source.card_data,victim): R.damage(s,victim,n,source)
