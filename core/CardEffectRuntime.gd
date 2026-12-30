class_name CardEffectRuntime
extends RefCounted
## Unified atomic DSL runtime backed by res://data/cards/compiled_effects.json.
## Interprets compiled operations for cards across
## G1, G2, M1-M14, S1-S13, classic sets, and promo sets.
## Hand-crafted rules in PrintDuel / PrintSpells / PrintS12 / PrintG1G2 always take priority.

const P3 := preload("res://core/PrintP3.gd")
const Damage := preload("res://core/DamageResolver.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const FieldMagic := preload("res://core/FieldMagic.gd")
const Runes := preload("res://core/PrintRunes.gd")
const Activated := preload("res://core/ActivatedEffect.gd")
const GraveChoice := preload("res://core/GraveReferences.gd").GraveChoice
const COMBAT_MAGIC := ["SP-119","M10-91"]

static var _loaded: bool = false
static var _rules_by_id: Dictionary = {}

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var path := "res://data/cards/compiled_effects.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		_rules_by_id = parsed

static func get_rules(card: CardData) -> Array:
	# 专用效果覆盖自动编译的单体伤害、移出目标等错误指令。三国演义移出的是自身。
	if card == null or card.id in P3.SPELLS or card.id in ["SP-133","M14-70","AS-22","AS-33","DF-83","FH-108","MR-53","MR-64","M12-57","SP-55","WD-67","GT-131"]:
		return []
	# 蓝海豚只在载具破坏时按乘员快照回收。星夜宁静监听结界破坏。复刻也不能叠加旧的离场事件。
	if CardDatabase.canonical_id(card) in ["M1-28","M1-104"]: return []
	# M1 沙怒四张与异印、复刻均走有真实离场原因的事件。旧编译表无法区分转石与离场。
	if CardDatabase.canonical_id(card) in ["M1-34","M1-35","M1-36","M1-37"]: return []
	if preload("res://core/G2Effects.gd").handles(card): return []
	# 早期扩展的专用离场事件含目的地、伤害原因和操控者。不可再叠发旧表的 ON_LEAVE。
	if preload("res://core/M23Effects.gd").handles(card):
		_ensure_loaded()
		return (_rules_by_id.get(card.id,[]) as Array).filter(func(rule: Dictionary) -> bool: return rule.get("trigger") != "ON_LEAVE")
	_ensure_loaded()
	return _rules_by_id.get(card.id, [])

static func has_card_rules(card: CardData) -> bool:
	return not get_rules(card).is_empty()

static func rules_for_trigger(card: CardData, trigger: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Variant in get_rules(card):
		if raw is Dictionary and str(raw.get("trigger", "")) == trigger:
			var ops: Variant = raw.get("ops", [])
			if ops is Array and not ops.is_empty():
				out.append(raw)
	return out

static func has_spell_rule(card: CardData) -> bool:
	if card == null or card.card_type != Enums.CardType.SPELL or card.is_enchant:
		return false
	return card.id in P3.SPELLS or not rules_for_trigger(card, "SPELL").is_empty()

static func has_enchant_rule(card: CardData) -> bool:
	if card == null:
		return false
	return card.is_enchant and card.card_type == Enums.CardType.CONTINUOUS_SPELL

# 只读首次附着指令。后续起动或墓地效果可能指定不同阵营及特征。
static func _host_clause(c: CardData) -> String:
	var text := c.effect_text
	if text.is_empty():
		var original := CardDatabase.get_card(CardDatabase.canonical_id(c))
		if original: text = original.effect_text
	return text.get_slice("结界于",1).get_slice("。",0).get_slice("\n",0).replace("「","『").replace("」","』").replace("【","『").replace("】","』")

static func _host_sides(p: int,c: CardData) -> Array:
	var clause := _host_clause(c)
	if "对方" in clause: return [1-p]
	if "我方" in clause or clause.is_empty(): return [p]
	return [p,1-p]

static func _cast_condition(s: GameState,p: int,c: CardData) -> bool:
	if c.id not in ["P3-X31","P3-X32"]: return true
	for ally: UnitInstance in s.boards[p].face_up_units(true):
		if ally.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "西游" in ally.card_data.subtypes: return true
	return false

static func _enchant_stat_bonus(card: CardData) -> Vector2i:
	if card.id in ["KS-96","S11-A03","SP-146"]: return Vector2i.ZERO
	if card.id == "QX-83": return Vector2i(1,1)
	if card.id == "QX-86": return Vector2i(1,0)
	for rule: Dictionary in rules_for_trigger(card, "CONTINUOUS"):
		for raw: Variant in rule.get("ops", []):
			if raw is Dictionary and str(raw.get("op", "")) in ["BUFF_SELF", "BUFF_UNIT"]:
				return Vector2i(int(raw.get("ap", 0)), int(raw.get("dp", 0)))
	return Vector2i.ZERO

static func enchant_host_matches(c: CardData,u: UnitInstance) -> bool:
	if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	var clause := _host_clause(c)
	if "光属性" in clause:
		var color := u.temporary_element if u.temporary_element >= 0 else int(u.card_data.primary_element)
		if color != Enums.Element.LIGHT: return false
	if "合计法力费用5以上" in clause and u.field_total_cost() < 5: return false
	var names := clause.split("『")
	if names.size() < 2: return true
	var first := names[1].get_slice("』",0)
	if "名称" in names[0]: return first in u.card_data.card_name
	var start := 1
	if "特征" not in names[0]:
		if first == u.card_data.card_name: return true
		if "或特征" not in clause: return false
		start = 2
	var require_all := "』和『" in clause
	for i in range(start,names.size()):
		var matches := names[i].get_slice("』",0) in u.card_data.subtypes
		if matches != require_all: return matches
	return require_all

static func enchant_choices(s: GameState, p: int, c: CardData, preferred: UnitInstance = null) -> Dictionary:
	if c and c.id == "SP-164": return PrintDuel.M23Spells.Enchants.choices(s,p,c)
	if PrintDuel.M1Spells.Enchants.handles(c): return PrintDuel.M1Spells.choices(s,p,c)
	if PrintDuel.M23Spells.R.is_enchant(c): return PrintDuel.M23Spells.Enchants.choices(s,p,c)
	if c and c.id in Runes.ATTACHED: return Runes.enchant_choices(s,p,c,preferred)
	var options := {}
	if not has_enchant_rule(c):
		return options
	if not s.has_spell_source(p,c):
		return options
	var board := s.boards[p]
	if c.card_name in board.forbidden_names:
		return options
	if c.is_round_unique and s.used.has("ru_%d_%s" % [p, c.card_name]):
		return options
	if c.is_unique_on_field and FieldMagic.has_named(s,p,c.card_name):
		return options
	if c.is_sanctuary and board.has_sanctuary():
		return options
	if not c.unique_group.is_empty() and board.has_card_name_containing(c.unique_group, true):
		return options
	var bonus := _enchant_stat_bonus(c)
	if not _cast_condition(s,p,c): return options
	for side: int in _host_sides(p,c):
		for u: UnitInstance in s.boards[side].face_up_units(true):
			if preferred and preferred != u: continue
			if not u.allows_enchant(p,c) or not enchant_host_matches(c,u): continue
			var zname := "攻" if u.current_zone == ATK else "防"
			var btxt := " (%+d/%+d)" % [bonus.x, bonus.y] if bonus != Vector2i.ZERO else ""
			options["结界于%s %s · %s%d%s" % ["我方" if side == p else "对方",u.card_data.card_name,zname,u.slot_index+1,btxt]] = _execute_enchant.bind(s,p,c,u,bonus)
	return options

static func _execute_enchant(s: GameState, p: int, c: CardData, target: UnitInstance, bonus: Vector2i, from_grave: bool = false, grave_index: int = -1) -> Dictionary:
	if target: target = target.current_target()
	if not target or not target.allows_enchant(p,c) or not enchant_host_matches(c,target): return {}
	var board := s.boards[p]
	if target.owner_id not in _host_sides(p,c) or target not in s.boards[target.owner_id].face_up_units(true): return {}
	if not from_grave and not _cast_condition(s,p,c): return {}
	if c.is_unique_on_field and FieldMagic.has_named(s,p,c.card_name): return {}
	if from_grave:
		if c not in s.graveyard[p]: return {}
		if grave_index >= 0 and (grave_index >= s.graveyard[p].size() or s.graveyard[p][grave_index] != c): return {}
	elif not s.has_spell_source(p,c): return {}
	if c.card_name in board.forbidden_names or s.sea_blocks_card(p,c): return {}
	# 翼甲始终放在战魂下。命运之海下的通用结界也走相同的附着、离场流程。
	# 保留其他旧卡在普通场地使用的槽位索引，供其专属起动与触发读取。
	var attach_to_host := c.id == "SP-146" or board.sea_replaces_magic
	var slot := -1
	if not attach_to_host:
		slot = board.next_magic_slot()
		if slot < 0 or not board.place_magic(c,slot): return {}
	if from_grave:
		if grave_index >= 0: s.graveyard[p].remove_at(grave_index)
		else: s.graveyard[p].erase(c)
	else:
		s.consume_play_source(p,c)
		if c.is_round_unique:
			s.used["ru_%d_%s" % [p, c.card_name]] = true
	var applies_stats := target.can_receive_stat_modifiers() and (bonus.x != 0 or bonus.y != 0)
	if applies_stats:
		target.current_ap += bonus.x
		target.current_dp += bonus.y
		target.max_dp += bonus.y
	if attach_to_host:
		PrintDuel.M23Spells.Enchants.attach(s,p,c,target,bonus if applies_stats else Vector2i.ZERO)
	else:
		board.shield_targets[slot] = target
		board.shield_stat_applied[slot] = applies_stats
		board.enchant_bonuses[slot] = bonus
		if c.id == "S11-A03": s.refresh_print_effects()
	## 结界的防守由 VehicleGroups 按在场副本计算，不能再叠一份临时防守。
	if c.first_strike and c.id != "SP-146":
		target.temporary_first_strike = true
	if c.has_piercing and c.id not in ["QX-83","QX-86"]:
		target.temporary_piercing = true
	if c.has_advance:
		target.temporary_attack_from_defense = true
	if target.is_destroyed(): preload("res://core/M1Units.gd").leave(s,target,s.graveyard[target.owner_id],null,true)
	return {}

# 回合归属独立于当前优先权。只匹配当前效果行，不把「此效果」扩大到整张牌。
static func allows_turn_text(line: String,own: bool) -> bool:
	var side := "对方" if own else "我方"
	var text := line.replace(" ","").replace("　","").replace("的回合","回合").replace("回合中","回合").replace("回合内","回合")
	for prefix: String in ["只能在","只可在","只能","仅可在"]:
		var key := prefix + side + "回合"
		if key not in text: continue
		for verb: String in ["使用","起动","启动","发动","触发"]:
			if key + verb in text: return false
	return true

static func permits_timing(s: GameState,p: int,c: CardData,kind: String,idx: int = 0) -> bool:
	if not c or "回合" not in c.effect_text: return true
	var lines: PackedStringArray = []
	for raw: String in c.effect_text.split("\n"):
		var line := raw.strip_edges().replace("启动","起动")
		match kind:
			"ACTIVATE":
				if line.begins_with("起动") or line.begins_with("瞬间 起动") or "（起动" in line or "(起动" in line:
					lines.append(line)
			"ON_ENTER":
				if line.begins_with("触发") and ("进场时" in line or "进入战区时" in line): lines.append(line)
			"RULE":
				if line.begins_with("规则"): lines.append(line)
			"PLAY":
				if "此卡只能在" in line or "此卡只可在" in line: lines.append(line)
	# 太平要术仅编译了第二条起动。其他缺少尾行的旧卡仍按原序号对齐。
	if c.id == "MR-97" and kind == "ACTIVATE" and lines.size() == 2 and rules_for_trigger(c,kind).size() == 1: idx = 1
	return idx >= lines.size() or allows_turn_text(lines[idx],s.active_player_id == p)

static func magic_activation_options(s: GameState, p: int, slot: int, c: CardData) -> Dictionary:
	var out := s.with_effect_scope("activation",p,_magic_abilities.bind(s,p,slot,c))
	return preload("res://core/M23Denial.gd").record_slot(s,p,slot,c,out)

static func _magic_abilities(s: GameState, p: int, slot: int, c: CardData) -> Dictionary:
	if not preload("res://core/EarlyRules.gd").magic_active(s,c): return {}
	if preload("res://core/JourneyCharacters.gd").slot_muted(s,p,slot): return {}
	if c.id == "P2-86": return preload("res://core/JourneyRelics.gd").furnace(s,p,c,slot)
	if c.id in preload("res://core/JourneyRelics.gd").ATTACHED: return preload("res://core/JourneyRelics.gd").slot(s,p,c,slot)
	if c.id == "SP-166": return preload("res://core/DiyLuBu.gd").magic_options(s,p,slot,c)
	if PrintDuel.M1Units.key(c) in PrintDuel.M1Spells.Field.ACTIVE:
		return PrintDuel.M1Spells.Field.abilities(s,p,slot,c)
	if PrintDuel.M23Spells.Continuous.handles(c):
		return PrintDuel.M23Spells.Continuous.abilities(s,p,slot,c)
	if c and c.id == "G2-200": return preload("res://core/G2Sand.gd").nest(s,p,slot,c)
	if c and c.id == "G2-186": return preload("res://core/G2Enchants.gd").activate(s,p,slot,c)
	if c and c.id == "G2-232": return preload("res://core/G2Seals.gd").activate(s,p,slot,c)
	# 303.2、303.4：孵化先指定场上的战魂，卡组中的卡在结算时选。
	if c and c.id in preload("res://core/PrintTimedMagic.gd").PLACED:
		return preload("res://core/PrintTimedMagic.gd").choices(s,p,slot,c)
	if c and (c.id in PrintDuel.EarlySpells.PLACED or c.id in PrintDuel.EarlyMagic.SLOT_ACTIVATIONS or c.id == "G1-79"):
		return PrintDuel.EarlyMagic.slot(s,p,slot,c)
	if c and CardDatabase.canonical_id(c) == "M1-106": return preload("res://core/M1Relics.gd").magic_activation(s,p,slot,c)
	const Martial := preload("res://core/MartialReveal.gd")
	if CardDatabase.canonical_id(c) in Martial.MANUALS: return Martial.manuals(s,p,slot,c)
	if c and c.id in Runes.ACTIVATED: return Runes.magic_options(s,p,slot,c)
	if c and c.id in ["M8-80","M10-74"]: return preload("res://core/FantasyActions.gd").magic_options(s,p,slot,c)
	var options := {}
	if c == null or not s.has_priority(p) or slot < 0 or slot >= s.boards[p].magic_slots.size() or s.boards[p].magic_slots[slot] != c:
		return options
	if c.id == "P3-X34": return preload("res://core/PilgrimEffects.gd").gate(s,p,slot,c)
	if c.id in COMBAT_MAGIC:
		var target := _combat_magic_target(s,p,slot,c)
		if not target: return {}
		var action := "对方攻击中的战魂 · 3 点火焰伤害" if c.id == "SP-119" else "破坏与我方艾伦交战的对方卡牌"
		var label := _unit_option_label(action,p,target)
		return {label:_resolve_combat_magic.bind(s,p,c,s.pending_combat,target,_combat_use_key(s,p,slot))}
	var rules := rules_for_trigger(c, "ACTIVATE")
	for idx in rules.size():
		if not permits_timing(s,p,c,"ACTIVATE",idx): continue
		var rule: Dictionary = rules[idx]
		var cost: Dictionary = rule.get("cost", {})
		var ops: Array = rule.get("ops", [])
		var limit := int(cost.get("max_per_turn", 1))
		var generation := s.boards[p].magic_generation[slot]
		var use_key := "dsl_m_%d_%d_%d_%d" % [p, slot, generation, idx]
		if int(s.used.get(use_key, 0)) >= limit:
			continue
		if not _can_pay_cost(s, p, null, c, cost):
			continue
		if ops.size() == 1 and ops[0].get("op") == "REVIVE_GRAVE":
			var revival: Dictionary = ops[0]
			if _find_empty_slot(s,p,str(revival.get("zone",""))).is_empty(): continue
			var dead := _find_all_matching_cards(s.graveyard[p],revival,true,null)
			if not dead.any(func(target: CardData) -> bool: return s.can_move_grave(p,target) and _can_enter_board(s,p,target)): continue
		var description := "对方玩家及其所有战魂各受3点神圣伤害" if c.id == "M12-73" else _describe_ops(ops)
		var label := "魔法起动 #%d · %s" % [slot + 1, description]
		options[label] = _execute_magic_activate.bind(s,p,slot,generation,c,cost,ops,use_key)
	return options

## 交战时的起动与规则效果。手牌瞬间由 PrintResponse 按双方实际候选统一检查。
static func has_combat_activation(s: GameState) -> bool:
	if preload("res://core/FantasyBattleActions.gd").has_combat_activation(s): return true
	for player in 2:
		if Runes.has_combat_action(s,player): return true
		for slot in s.boards[player].magic_slots.size():
			var card: CardData = s.boards[player].magic_slots[slot]
			if card and card.id in COMBAT_MAGIC and _combat_magic_target(s,player,slot,card):
				return true
	return false

## 可以先响应使用瞬间持续魔法。在它进场、连锁结算完毕后才能另行起动。
static func can_deploy_combat_magic(s: GameState,p: int,c: CardData) -> bool:
	if c.id != "SP-119" or not s.has_instant(p,c) or not _combat_target(s,p,c): return false
	if s.boards[p].sea_replaces_magic or s.boards[p].has_magic_named(c.card_name): return false
	return s.has_spell_source(p,c)

static func _combat_use_key(s: GameState,p: int,slot: int) -> String:
	return "combat_magic_%d_%d_%d" % [p,slot,s.boards[p].magic_generation[slot]]

static func _combat_magic_target(s: GameState,p: int,slot: int,c: CardData) -> UnitInstance:
	if s.boards[p].magic_slots[slot] != c or s.used.has(_combat_use_key(s,p,slot)): return null
	if c.id == "M10-91" and (s.mana_count(p) < 3 or s.available_mana(p).count(Enums.Element.EARTH) < 2): return null
	return _combat_target(s,p,c)

static func _combat_target(s: GameState,p: int,c: CardData) -> UnitInstance:
	if not s.has_attacking_unit(): return null
	var attacker: UnitInstance = s.pending_combat.attacker
	var defender: UnitInstance = s.pending_combat.defender
	var target := attacker
	if c.id == "SP-119":
		if attacker.owner_id == p or attacker.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return null
	elif c.id == "M10-91":
		if not defender or defender not in s.boards[defender.owner_id].face_up_units(): return null
		var ally := attacker if attacker.owner_id == p else defender
		if ally.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or "艾伦" not in ally.card_data.card_name: return null
		target = defender if ally == attacker else attacker
	else:
		return null
	if not s.boards[target.owner_id].accepts_effect(target,1-p if c.id == "SP-119" else p,c): return null
	return target

static func _resolve_combat_magic(s: GameState,p: int,c: CardData,combat: Dictionary,target: UnitInstance,key: String) -> void:
	if not s.can_resolve_effect_for(p) or s.used.has(key) or not is_same(s.pending_combat,combat): return
	# 209.3.d、304.1.g 来源离场或费用变化不取消已起动的效果。丢失对象仍消耗次数。
	s.used[key] = true
	if _combat_target(s,p,c) != target: return
	var owner := target.owner_id
	if c.id == "M10-91":
		s.leave_field(target,s.graveyard[owner],null,false,true)
		return
	if s.boards[owner].prevents_special_damage(target): return
	# 阴阳二气瓶视为攻击方效果。按防伤、代受后的实际伤害决定失效与延迟破坏。
	var hit := Damage.hit(s,target,3,null,false,true)
	Damage.apply_hit(s,target,hit,null,false,owner,_finish_bottle.bind(s,target,hit))

static func _finish_bottle(destroyed: bool,s: GameState,target: UnitInstance,hit: DamageResolver.Hit) -> void:
	if s.is_game_over or hit.received_by(target) <= 0: return
	var owner := target.owner_id
	target.suppress_effects_this_turn()
	if destroyed or target.is_destroyed():
		s.leave_field(target,s.graveyard[owner],null,false,true)
	else:
		# 与埋伏的延迟破坏共用回合末处理，换到同一格的其他单位不会继承。
		s.used["destroy_at_end_%d" % target.get_instance_id()] = true

static func _execute_magic_activate(s: GameState, p: int, slot: int, generation: int, c: CardData, cost: Dictionary, ops: Array, use_key: String) -> Dictionary:
	if not s.boards[p].matches_magic(slot,c,generation) or not _can_pay_cost(s, p, null, c, cost):
		return {}
	s.used[use_key] = int(s.used.get(use_key, 0)) + 1
	if cost.get("destroy_self", false):
		var removed_m := s.boards[p].remove_magic(slot)
		if removed_m:
			s.graveyard[p].append(removed_m)
	_pay_cost(s, p, null, c, cost)
	var host: UnitInstance = s.boards[p].shield_targets.get(slot)
	return _apply_ops(s, p, host, c, _activation_ops(ops))

static func stone_enter_options(s: GameState, p: int, c: CardData) -> Dictionary:
	if not s or s.pending_leave_triggers.is_empty(): return {}
	var event: Dictionary = s.pending_leave_triggers[0]
	if event.get("kind") != "stone_enter" or event.card != c or event.owner_id != p: return {}
	return PrintDuel.leave_trigger_options(s)

static func compiled_stone_entry(s: GameState, p: int, c: CardData) -> Dictionary:
	var options := {}
	if c == null or s == null or s.is_game_over:
		return options
	var rules := rules_for_trigger(c, "STONE_ENTER")
	for idx in rules.size():
		var rule: Dictionary = rules[idx]
		var ops: Array = rule.get("ops", [])
		var cost: Dictionary = rule.get("cost", {})
		if ops.is_empty() or not _can_pay_cost(s, p, null, c, cost):
			continue
		var label := "灵石触发 · " + _describe_ops(ops)
		if options.has(label):
			label += " (%d)" % (idx + 1)
		options[label] = _execute_unit_rule.bind(s, p, null, c, cost, ops, "")
	return options

static func stone_activate_options(s: GameState, p: int, stone_idx: int, c: CardData) -> Dictionary:
	if not s or not c or stone_idx < 0: return {}
	return PrintDuel.zone_activation_options(s,p,c,"mana",stone_idx)

static func has_trigger(card: CardData, trigger: String) -> bool:
	return not rules_for_trigger(card, trigger).is_empty()

static func rule_summary(card: CardData) -> String:
	if preload("res://core/G2Effects.gd").handles(card): return preload("res://core/G2Effects.gd").summary(card)
	var rules := get_rules(card)
	if rules.is_empty():
		return ""
	var tags: Array[String] = []
	for raw: Variant in rules:
		if not (raw is Dictionary):
			continue
		var tr := str(raw.get("trigger", ""))
		match tr:
			"SPELL": tags.append("原子魔法")
			"ON_ENTER": tags.append("进场触发")
			"ON_LEAVE": tags.append("离场触发")
			"ACTIVATE": tags.append("起动技能")
			"ON_COMBAT_DMG": tags.append("战伤触发")
			"ON_BATTLE_KILL": tags.append("战破触发")
			"HAND_DISCARD": tags.append("弃牌发动")
	var unique: Array[String] = []
	for t: String in tags:
		if t not in unique:
			unique.append(t)
	return " · ".join(unique)

# --- Trigger Entrypoints ---

static func spell_choices(s: GameState, p: int, c: CardData) -> Dictionary:
	if c and c.id in P3.SPELLS: return P3.choices(s,p,c)
	var options := {}
	if c == null or c.card_type != Enums.CardType.SPELL:
		return options
	if not s.has_spell_source(p,c):
		return options
	var rules := rules_for_trigger(c, "SPELL")
	if rules.is_empty():
		return options
	var ops: Array = rules[0].get("ops", [])
	var cost: Dictionary = rules[0].get("cost", {})
	if not _can_pay_cost(s, p, null, c, cost):
		return options
	var label := _describe_ops(ops)
	options[label] = _execute_spell.bind(s, p, c, cost, ops)
	return options

static func entry_options(s: GameState, u: UnitInstance) -> Dictionary:
	var options := {}
	if u == null or u.face_down or u.card_data == null or u.effects_suppressed_this_turn or preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u):
		return options
	var p := u.owner_id
	var c := u.card_data
	if c.id in ["GT-04","M6-03"]:
		for target: UnitInstance in _all_units_by_scope(s,p,"ANY",c):
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
			options[_unit_option_label("展示武侠 · 3点火焰伤害",p,target)] = _runtime_wuxia.bind(s,p,u,c,target)
		if _find_matching_card(s.hand[p],{"trait":"武侠"},true) == null: return {}
		return options
	if c.id == "M4-03":
		for item: Dictionary in FieldMagic.entries(s,1-p,true,c,true):
			if item.card.is_sanctuary: continue
			var label := "破坏魔法 · 抽一张 · " + FieldMagic.target_label(p,1-p,item)
			options[label] = _runtime_destroy_magic.bind(s,p,c,item)
		return options
	var rules := rules_for_trigger(u.card_data, "ON_ENTER")
	for idx in rules.size():
		if not permits_timing(s,u.owner_id,u.card_data,"ON_ENTER",idx): continue
		var rule: Dictionary = rules[idx]
		var ops: Array = rule.get("ops", [])
		var cost: Dictionary = rule.get("cost", {})
		if not _can_pay_cost(s, u.owner_id, u, u.card_data, cost):
			continue
		var label := "进场 · " + _describe_ops(ops)
		if options.has(label):
			label += " (%d)" % (idx + 1)
		options[label] = _execute_unit_rule.bind(s, u.owner_id, u, u.card_data, cost, ops, "")
	return options

static func _runtime_wuxia(s: GameState,p: int,u: UnitInstance,c: CardData,target: UnitInstance) -> Dictionary:
	var out := {}
	for picked: CardData in _find_all_matching_cards(s.hand[p],{"trait":"武侠"},true):
		out["展示 · "+picked.card_name] = _runtime_wuxia_damage.bind(s,p,u,c,target,picked)
	return out

static func _runtime_wuxia_damage(s: GameState,p: int,u: UnitInstance,c: CardData,target: UnitInstance,picked: CardData) -> void:
	target = target.current_target()
	if not target or not _accepts(s,p,c,target) or not picked in s.hand[p]: return
	s.card_revealed.emit(p,picked)
	preload("res://core/M23Actions.gd").revealed(s,p,picked)
	var hit := Damage.hit(s,target,3,u,false,true,false,{},true,false,{},p)
	Damage.apply_hit(s,target,hit,u,false,p,_runtime_wuxia_hit.bind(s,p,u,target))

static func _runtime_wuxia_hit(destroyed: bool,s: GameState,p: int,u: UnitInstance,target: UnitInstance) -> void:
	if destroyed:
		preload("res://core/M1Units.gd").leave(s,target,s.graveyard[target.owner_id],u,true,false,p)

static func _runtime_destroy_magic(s: GameState,p: int,c: CardData,item: Dictionary) -> void:
	FieldMagic.destroy_target(s,1-p,item,p,c,false,s.draw_batch.bind(p,1))

static func leave_options(s: GameState, card: CardData, p: int) -> Dictionary:
	var options := {}
	var rules := rules_for_trigger(card, "ON_LEAVE")
	for idx in rules.size():
		var rule: Dictionary = rules[idx]
		var ops: Array = rule.get("ops", [])
		var label := "离场 · " + _describe_ops(ops)
		if options.has(label):
			label += " (%d)" % (idx + 1)
		options[label] = _execute_leave_rule.bind(s, p, card, ops)
	return options

static func activation_options(s: GameState, u: UnitInstance, model: CardData = null, waive_color: bool = false) -> Dictionary:
	var options := {}
	if u == null or u.face_down or u.card_data == null or u.effects_suppressed_this_turn or preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u):
		return options
	var p := u.owner_id
	if not s.has_priority(p):
		return options
	if u.card_data.id == "M5-06": return _runtime_rune_options(s,p,u)
	var printed := model if model else u.card_data
	var rules := rules_for_trigger(printed, "ACTIVATE")
	for idx in rules.size():
		if not permits_timing(s,p,printed,"ACTIVATE",idx): continue
		var rule: Dictionary = rules[idx]
		var cost: Dictionary = rule.get("cost", {})
		if waive_color and cost.has("mana"):
			var total := 0
			for amount: int in cost.mana.values(): total += amount
			cost = cost.merged({"mana":{"无":total}},true)
		var ops: Array = rule.get("ops", [])
		var limit := int(cost.get("max_per_turn", 1))
		var use_key := "dsl_%d_%d" % [u.get_instance_id(), idx]
		if model: use_key += ":" + model.id
		if int(s.used.get(use_key, 0)) >= limit:
			continue
		if u.card_data.id == "M4-67":
			return _nurse_options(s,u,use_key,ops)
		if not _can_pay_cost(s, p, u, u.card_data, cost):
			continue
		var label := "起动 · " + _describe_ops(ops)
		if options.has(label):
			label += " (%d)" % (idx + 1)
		options[label] = _execute_unit_rule.bind(s, p, u, u.card_data, cost, ops, use_key)
		if model: options[label] = _execute_absorbed_rule.bind(s,p,u,model,options[label])
	return options

static func _execute_absorbed_rule(s: GameState,p: int,u: UnitInstance,model: CardData,action: Callable) -> Dictionary:
	if u.owner_id != p or not preload("res://core/M23Actions.gd").active(s,u): return {}
	if preload("res://core/WesternForms.gd").jade_model(u) != model: return {}
	return PrintDuel.resolve(action)

static func _runtime_rune_options(s: GameState,p: int,u: UnitInstance) -> Dictionary:
	var c := u.card_data
	var choices := {}
	for rune: UnitInstance in _all_units_by_scope(s,p,"ALLY",c):
		if not "符文" in rune.card_data.subtypes or s.blocks_effect_move(rune,p,c): continue
		if _runtime_rune_targets(s,p,u,rune).is_empty(): continue
		choices[_unit_option_label("符文回手",p,rune)] = EffectChain.preselect(_runtime_rune_targets.bind(s,p,u,rune))
	return preload("res://core/ActivatedEffect.gd").wrap(s,p,"dsl_%d_0" % u.get_instance_id(),choices,1,Callable(),Callable(),u)

static func _runtime_rune_targets(s: GameState,p: int,u: UnitInstance,rune: UnitInstance) -> Dictionary:
	var choices := {}
	for target: UnitInstance in _all_units_by_scope(s,p,"ENEMY",u.card_data):
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
		choices[_unit_option_label("造成2点火焰伤害",p,target)] = _runtime_rune_hit.bind(s,p,u,rune,target)
	return choices

static func _runtime_rune_hit(s: GameState,p: int,u: UnitInstance,rune: UnitInstance,target: UnitInstance) -> void:
	var c := u.card_data
	rune = rune.current_target()
	target = target.current_target()
	if not rune or rune.owner_id != p or not "符文" in rune.card_data.subtypes or s.blocks_effect_move(rune,p,c): return
	if not target or target.owner_id == p or not _accepts(s,p,c,target): return
	var hand := s.hand[rune.true_owner()]
	var count := hand.count(rune.card_data)
	if not preload("res://core/M1Units.gd").leave(s,rune,hand) or hand.count(rune.card_data) <= count: return
	var hit := Damage.hit(s,target,2,u,false,true,false,{},true,false,{},p)
	Damage.apply_hit(s,target,hit,u,false,p,_runtime_wuxia_hit.bind(s,p,u,target))

static func _nurse_options(s: GameState,u: UnitInstance,use_key: String,ops: Array) -> Dictionary:
	var p := u.owner_id
	var options := {}
	if not s.can_exile_grave(p,p): return options
	for i in s.graveyard[p].size():
		var card: CardData = s.graveyard[p][i]
		if card.card_type != Enums.CardType.BATTLE_SPIRIT or not s.can_move_grave(p,card,"removed",p): continue
		var target := GraveChoice.new()
		target.owner = p
		target.index = i
		target.card = card
		var declaration := Activated.Declaration.new()
		declaration.validate = target.present.bind(s)
		declaration.prepare = target.declare.bind(s)
		declaration.action = _nurse_exile.bind(s,p,u,ops,target)
		options["移出己方墓地战魂 · 墓地%d · %s" % [i+1,card.card_name]] = declaration.perform.bind(declaration)
	return Activated.wrap(s,p,use_key,options,1,Callable(),Callable(),u)

static func _nurse_exile(s: GameState,p: int,u: UnitInstance,ops: Array,target: GraveChoice) -> Dictionary:
	var card: CardData = target.reference if target.reference else target.card
	var index: int = s.graveyard[p].find(card) if target.reference else target.index
	if index < 0 or not s.move_card_to_removed(p,card,"graveyard",index): return {}
	var actor := u.current_target()
	if not actor or actor.face_down or actor not in s.boards[actor.owner_id].face_up_units(true): return {}
	return _apply_ops(s,p,actor,u.card_data,ops)

static func combat_damage_options(s: GameState, u: UnitInstance) -> Dictionary:
	var options := {}
	if u == null or u.face_down or u.card_data == null or u.effects_suppressed_this_turn or preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u):
		return options
	for rule: Dictionary in rules_for_trigger(u.card_data, "ON_COMBAT_DMG"):
		var ops: Array = rule.get("ops", [])
		options["战伤 · " + _describe_ops(ops)] = _execute_unit_rule.bind(s, u.owner_id, u, u.card_data, {}, ops, "")
	return options

static func battle_kill_options(s: GameState, u: UnitInstance) -> Dictionary:
	var options := {}
	if u == null or u.face_down or u.card_data == null or u.effects_suppressed_this_turn or preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u):
		return options
	for rule: Dictionary in rules_for_trigger(u.card_data, "ON_BATTLE_KILL"):
		var ops: Array = rule.get("ops", [])
		options["战破 · " + _describe_ops(ops)] = _execute_unit_rule.bind(s, u.owner_id, u, u.card_data, {}, ops, "")
	return options

static func trigger_on_attack(s: GameState, u: UnitInstance) -> void:
	if u and u.face_down: return
	if u == null or u.face_down or u.card_data == null or u.effects_suppressed_this_turn or preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u):
		return
	for rule: Dictionary in rules_for_trigger(u.card_data, "ON_ATTACK"):
		var ops: Array = rule.get("ops", [])
		if not ops.is_empty():
			_apply_ops(s, u.owner_id, u, u.card_data, ops)

static func hand_discard_options(s: GameState, p: int, c: CardData) -> Dictionary:
	var options := {}
	if c == null or not s.has_priority(p) or not s.hand[p].has(c):
		return options
	# 卡表的 HAND_DISCARD 只表示舍弃方式，不能代替「送墓时」「受伤时」「进场时」事件。
	if c.id in ["M13-62","M13-73","P2-65"]: return {}
	if c.id in ["G1-22","G1-23","G1-70"]: return PrintDuel.EarlyActions.hand(s,p,c)
	if c.id in ["G1-12","GT-34","SF-00"]:
		return _counter_activation_options(s,p,c)
	if c.id == "AS-10":
		var found := false
		for board: BoardState in s.boards:
			for u: UnitInstance in board.face_up_units(true):
				if u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "飞马" in u.card_data.subtypes: found = true
		if not found: return {}
	for rule: Dictionary in rules_for_trigger(c, "HAND_DISCARD"):
		# 舍弃自身有时仅记录在触发类型中，不能漏付，也不修改共享卡表。
		var cost: Dictionary = rule.get("cost", {}).duplicate()
		cost["discard_self"] = true
		var ops: Array = rule.get("ops", [])
		if not _can_pay_cost(s, p, null, c, cost):
			continue
		options["舍弃发动 · " + _describe_ops(ops)] = _execute_hand_discard.bind(s, p, c, cost, ops)
	return options

## 209.3.d、209.5.d、304.2。无效的是被选中的未结算起动，不要求它是最后一环。
## 先保留实例身份，不能从同名另一张推断来源。以自身离场付费时只执行前段。
static func _counter_activation_options(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not _can_counter(s,p,c): return out
	for link: Dictionary in s.effect_chain.items:
		if not _counterable(s,p,c,link): continue
		var unit: UnitInstance = _counter_source(s,link)
		var label := "水3 · 舍弃此卡，无效%s「%s」的起动并破坏该战魂 · 连锁%d" % ["对方" if link.controller != p else "己方",link.card.card_name,link.chain_index]
		if unit and unit in preload("res://core/M1Units.gd").all_units(s.boards[unit.owner_id]):
			label += " · "+preload("res://core/M1Units.gd").label(p,unit)
		out[label] = preload("res://core/EarlyRules.gd").instant(_counter_activation.bind(s,p,c,link))
	return out

static func _can_counter(s: GameState,p: int,c: CardData) -> bool:
	return s.has_priority(p) and c in s.hand[p] and not s.effect_chain.items.is_empty() and GameState.Packs.M23.meets(s,p,{Enums.Element.WATER:3})

static func _counter_source(s: GameState,link: Dictionary) -> UnitInstance:
	var unit: UnitInstance = link.get("source_unit")
	if unit: return unit.current_target()
	# 兼容尚未传实例的旧式宣言。无法唯一还原时不破坏替身。
	for u: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[link.controller]):
		if u.card_data != link.card: continue
		if unit: return null
		unit = u
	return unit

static func _counterable(s: GameState,p: int,c: CardData,link: Dictionary) -> bool:
	if link.source_zone != "field" or link.card.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	var method: StringName = (link.effect as Callable).get_method()
	if method in [&"_equip_soul_arm_field",&"_liberate_soul_arm",&"_unmount_spirit"]: return false
	var unit := _counter_source(s,link)
	if not unit: return false
	if unit not in preload("res://core/M1Units.gd").all_units(s.boards[unit.owner_id]): return true
	return unit.allows_effect(p,c,false,"rule")

static func _counter_activation(s: GameState,p: int,c: CardData,link: Dictionary) -> void:
	if not _can_counter(s,p,c): return
	for i in s.effect_chain.items.size():
		if not is_same(s.effect_chain.items[i],link): continue
		if not _counterable(s,p,c,link): return
		var unit := _counter_source(s,link)
		if not s.discard_card(p,c): return
		s.effect_chain.items.remove_at(i)
		if unit in s.boards[unit.owner_id].face_up_units():
			s.leave_field(unit,s.graveyard[unit.owner_id],null,false,true,p)
		elif unit in preload("res://core/M1Units.gd").all_units(s.boards[unit.owner_id]):
			preload("res://core/M1Units.gd").leave(s,unit,s.graveyard[unit.owner_id],null,true)
		s.rule_action_resolved(p)
		return

# --- Cost Checks & Payment ---

static func _can_pay_cost(s: GameState, p: int, u: UnitInstance, c: CardData, cost: Dictionary) -> bool:
	if cost.is_empty():
		return true
	if cost.has("mana"):
		var req: Dictionary = cost.mana
		var total_req := 0
		var elem_map := {"火":Enums.Element.FIRE,"水":Enums.Element.WATER,"风":Enums.Element.WIND,"地":Enums.Element.EARTH,"光":Enums.Element.LIGHT,"暗":Enums.Element.DARK,"无":Enums.Element.NEUTRAL}
		for k: String in req:
			var n := int(req[k])
			total_req += n
			if k != "无" and elem_map.has(k) and s.mana_count(p,elem_map[k],int(req.get("水",0))) < n:
				return false
		if s.mana_count(p) < total_req:
			return false
	if cost.get("discard_self", false) and not s.hand[p].has(c):
		return false
	if int(cost.get("discard_hand", 0)) > 0:
		# 使用中或场上的来源已经不在手牌中，同名副本可以独立支付费用。
		var avail := s.hand[p].size() - int(cost.get("discard_self",false))
		if avail < int(cost.get("discard_hand", 0)):
			return false
	if cost.get("banish_grave", false) and s.graveyard[p].is_empty():
		return false
	if int(cost.get("mill_top", 0)) > 0 and s.deck[p].size() < int(cost.get("mill_top", 0)):
		return false
	if (cost.get("destroy_self", false) or cost.get("bounce_self", false) or cost.get("banish_self", false) or cost.get("self_to_mana", false)) and u == null:
		return false
	return true

static func _pay_cost(s: GameState, p: int, u: UnitInstance, c: CardData, cost: Dictionary) -> void:
	if cost.is_empty():
		return
	if cost.get("discard_self", false) and s.hand[p].has(c):
		s.discard_card(p, c, "hand")
	for i in int(cost.get("discard_hand", 0)):
		if not s.hand[p].is_empty():
			s.discard_card(p, s.hand[p][0], "hand")
	if cost.get("banish_grave", false):
		var want_trait := str(cost.get("banish_grave_trait", ""))
		var want_type := str(cost.get("banish_grave_type", ""))
		for cand: CardData in s.graveyard[p]:
			if not want_trait.is_empty() and want_trait not in cand.subtypes:
				continue
			if want_type == "魔法" and cand.card_type not in [Enums.CardType.SPELL, Enums.CardType.CONTINUOUS_SPELL]:
				continue
			if want_type == "战魂" and cand.card_type != Enums.CardType.BATTLE_SPIRIT:
				continue
			s.move_card_to_removed(p, cand, "graveyard")
			break
	for i in int(cost.get("mill_top", 0)):
		if not s.deck[p].is_empty():
			s.outside_to_grave(p,s.deck[p].pop_front())
	if u != null:
		if cost.get("destroy_self", false):
			s.leave_field(u, s.graveyard[p])
		elif cost.get("bounce_self", false):
			s.leave_field(u, s.hand[p])
		elif cost.get("banish_self", false):
			s.leave_field(u, s.removed[p])
		elif cost.get("self_to_mana", false):
			s.leave_field(u, s.stones[p])

# --- Execution Wrappers ---

static func _execute_spell(s: GameState, p: int, c: CardData, cost: Dictionary, ops: Array) -> Dictionary:
	if not s.has_spell_source(p,c):
		return {}
	if not _can_pay_cost(s, p, null, c, cost):
		return {}
	s.consume_play_source(p,c)
	s.graveyard[p].append(c)
	if c.is_round_unique:
		s.used["ru_%d_%s" % [p, c.card_name]] = true
	_pay_cost(s, p, null, c, cost)
	if c.id in ["P3-S36","P3-S43"]: return _kingdoms_places(s,p,c)
	return _apply_ops(s, p, null, c, ops)

## 多步选择会切片传递剩余操作。把起动来源只标在本次破坏上，不改共享卡牌数据。
static func _activation_ops(ops: Array) -> Array:
	var result := ops.duplicate()
	for i in result.size():
		if result[i].get("op") == "DESTROY_MAGIC":
			result[i] = result[i].merged({"by_activation":true})
	return result

static func _execute_unit_rule(s: GameState, p: int, u: UnitInstance, c: CardData, cost: Dictionary, ops: Array, use_key: String) -> Dictionary:
	if u and u.face_down: return {}
	if not _can_pay_cost(s, p, u, c, cost):
		return {}
	if not use_key.is_empty():
		s.used[use_key] = int(s.used.get(use_key, 0)) + 1
	if not use_key.is_empty():
		match c.id:
			"P3-S02":
				return _kingdoms_places(s,p,c)
			"M5-15":
				return _runtime_aria(s,p,u,c)
			"DF-19","DF-72":
				var pair := CardDatabase.get_card("DF-72" if c.id == "DF-19" else "DF-19")
				return _runtime_destroy_then(s,p,u,c,_runtime_named_places.bind(s.graveyard[p],pair.card_name,DEF))
			"KS-50","KS-51","KS-52":
				var pair_id: String = {"KS-50":"KS-51","KS-51":"KS-52","KS-52":"KS-50"}[c.id]
				var pair := CardDatabase.get_card(pair_id)
				var resolving := {"immediate":true}
				var places := _runtime_named_places.bind(s.hand[p],pair.card_name,ATK)
				var hit := Damage.hit(s,p,2,u,false,true,false,{},true,false,{},p)
				Damage.apply_hit(s,p,hit,u,false,p,_runtime_machine_finish.bind(s,p,c,hit,resolving,places))
				resolving.immediate = false
				return resolving.get("choices",{})
	_pay_cost(s, p, u, c, cost)
	return _apply_ops(s, p, u, c, ops if use_key.is_empty() else _activation_ops(ops))

static func _kingdoms_places(s: GameState,p: int,source: CardData) -> Dictionary:
	var out := {}
	var hand := s.hand[p]
	var colors := s.mana_zone[p].slice(0,s.stones[p].size())
	for index in hand.size():
		var card: CardData = hand[index]
		if not _kingdoms_material(source.id,card,colors): continue
		var after := _kingdoms_after_place.bind(s,p,source,card)
		var choices := PrintDuel.placement_options(s,p,card,hand,false,after,index)
		if not choices.is_empty():
			out["选择手牌%d · %s" % [index+1,card.card_name]] = choices
	if out.size() == 1: return out.values()[0]
	var menu := {}
	for label: String in out:
		var choices: Dictionary = out[label]
		menu[label] = func() -> Dictionary: return choices
	return menu

static func _kingdoms_material(id: String,card: CardData,colors: Array) -> bool:
	if card.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	match id:
		"P3-S02":
			return card.total_cost <= 4 and card.army_limit > 0
		"P3-S36":
			return card.total_cost <= 6 and "三国" in card.subtypes
		"P3-S43":
			if card.attack_power != 4 or not "三国" in card.subtypes: return false
			for color: int in Enums.Element.values():
				if card.has_element(color) and colors.count(color) >= 2: return true
	return false

static func _kingdoms_after_place(s: GameState,p: int,source: CardData,card: CardData) -> Dictionary:
	if source.id != "P3-S36":
		s.draw_batch(p,1)
		return {}
	var targets: Array[UnitInstance] = []
	var members := preload("res://core/M1Units.gd")
	for unit: UnitInstance in members.all_units(s.boards[1-p]):
		if unit.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and members.targetable(s,p,source,unit):
			targets.append(unit)
	for unit: UnitInstance in targets:
		unit.suppress_effects_this_turn()
	if not "关羽" in card.card_name: return {}
	return {"抽二张牌":s.draw_batch.bind(p,2),"不抽牌":func() -> void: pass}

static func _runtime_aria(s: GameState,p: int,u: UnitInstance,c: CardData) -> Dictionary:
	return _runtime_destroy_then(s,p,u,c,_runtime_aria_places)

static func _runtime_destroy_then(s: GameState,p: int,u: UnitInstance,c: CardData,places: Callable) -> Dictionary:
	u = u.current_target()
	if not u or u.face_down: return {}
	var resolving := {"immediate":true}
	var followup := _runtime_follow_placement.bind(s,p,c,resolving,places)
	preload("res://core/M1Units.gd").leave(s,u,s.graveyard[u.owner_id],u,true,false,p,false,true,followup)
	resolving.immediate = false
	return resolving.get("choices",{})

static func _runtime_follow_placement(s: GameState,p: int,c: CardData,resolving: Dictionary,places: Callable) -> void:
	if resolving.immediate:
		resolving.choices = places.call(s,{"owner_id":p})
	else:
		s.queue_card_event(p,c,places,{"effect_kind":"activation"})

static func _runtime_aria_places(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var out := {}
	for pick: CardData in s.hand[p]:
		if pick.card_type == Enums.CardType.BATTLE_SPIRIT and pick.attack_power == 0 and pick.has_element(Enums.Element.WATER):
			out.merge(PrintDuel.placement_options(s,p,pick,s.hand[p]))
	return out

static func _runtime_machine_finish(_destroyed: bool,s: GameState,p: int,c: CardData,hit: Damage.Hit,resolving: Dictionary,places: Callable) -> void:
	if not hit.completed(p,2) or s.is_game_over: return
	_runtime_follow_placement(s,p,c,resolving,places)

static func _runtime_named_places(s: GameState,event: Dictionary,source: Array,card_name: String,zone: Enums.ZoneType) -> Dictionary:
	var p: int = event.owner_id
	var out := {}
	for i in source.size():
		var card: CardData = source[i]
		if card.card_name != card_name or card.card_type != Enums.CardType.BATTLE_SPIRIT: continue
		var options := PrintDuel.placement_options(s,p,card,source,false,Callable(),i)
		for slot in 3:
			var label := PrintDuel.placement_label(card,zone,slot)
			if options.has(label):
				out["%s · 第%d张" % [label,i+1]] = options[label]
	return out

static func _execute_leave_rule(s: GameState, p: int, card: CardData, ops: Array) -> Dictionary:
	if not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0].card == card:
		s.pending_leave_triggers.pop_front()
	return _apply_ops(s, p, null, card, ops)

static func _execute_hand_discard(s: GameState, p: int, c: CardData, cost: Dictionary, ops: Array) -> Dictionary:
	if not s.has_priority(p) or not s.hand[p].has(c) or not _can_pay_cost(s, p, null, c, cost):
		return {}
	_pay_cost(s, p, null, c, cost)
	s.rule_action_resolved(p)
	return _apply_ops(s, p, null, c, ops)

# --- Atomic Operation Interpreter ---

static func _card_option_label(prefix: String, c: CardData) -> String:
	var stats := " 攻%d/防%d" % [c.attack_power, c.defense_power] if c.card_type in [Enums.CardType.BATTLE_SPIRIT, Enums.CardType.VEHICLE] else ""
	return "%s · %s (%d费%s)" % [prefix, c.card_name, c.total_cost, stats]

static func _unit_option_label(prefix: String, p: int, u: UnitInstance) -> String:
	var side_s := "己方" if u.owner_id == p else "敌方"
	var z_s := "攻" if u.current_zone == ATK else "防"
	return "%s · %s %s%d · %s (%d/%d)" % [prefix, side_s, z_s, u.slot_index + 1, u.card_data.card_name, u.current_ap, u.current_dp]

static func _accepts(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	var controller := 1-p if c and c.id in ["M7-76","M11-61","M12-44","P3-X02","P3-S39","QX-68","SP-130","M8-59"] else p
	return s.boards[u.owner_id].accepts_effect(u,controller,c)

static func _apply_unit_target_op(s: GameState, p: int, self_unit: UnitInstance, source_card: CardData, kind: String, op: Dictionary, tgt_u: UnitInstance) -> void:
	if not tgt_u or not _accepts(s,p,source_card,tgt_u) or tgt_u not in s.boards[tgt_u.owner_id].face_up_units():
		return
	match kind:
		"HEAL_UNIT":
			tgt_u.current_dp = mini(tgt_u.max_dp, tgt_u.current_dp + int(op.get("amount", 1)))
		"DAMAGE_UNIT", "DAMAGE_UNIT_OR_PLAYER":
			if Damage.deal(s, tgt_u, int(op.get("amount", 1)), self_unit):
				s.leave_field(tgt_u, s.graveyard[tgt_u.owner_id], self_unit, false, true)
		"DESTROY_UNIT":
			s.leave_field(tgt_u,s.graveyard[tgt_u.owner_id],self_unit,false,true,p)
		"SILENCE_UNIT":
			tgt_u.suppress_effects_this_turn()
			s.refresh_colonies()
		"SET_ELEMENT":
			var el_i := "火水风地光暗无".find(str(op.get("element", "光")))
			if el_i >= 0:
				tgt_u.temporary_element = el_i
		"GRANT_KEYWORD":
			var kw := str(op.get("keyword", ""))
			if kw == "先攻":
				tgt_u.temporary_first_strike = true
			elif kw == "防守":
				tgt_u.temporary_defense = true
		"BANISH_UNIT":
			s.leave_field(tgt_u, s.removed[tgt_u.owner_id])
		"BOUNCE_UNIT":
			if not s.blocks_effect_move(tgt_u,p,source_card) and not (source_card and source_card.card_type == Enums.CardType.SPELL and tgt_u.card_data.immune_to_magic_move):
				s.leave_field(tgt_u, s.hand[tgt_u.owner_id])
		"BOUNCE_TO_DECK_BOTTOM":
			s.leave_field(tgt_u, s.deck[tgt_u.owner_id])
		"UNIT_TO_MANA":
			var owner := tgt_u.owner_id
			s.leave_field(tgt_u, s.stones[owner])
		"BUFF_UNIT":
			if tgt_u.can_receive_stat_modifiers():
				var ap_d := int(op.get("ap", 0))
				var dp_d := int(op.get("dp", 0))
				tgt_u.current_ap += ap_d
				tgt_u.current_dp += dp_d
				tgt_u.max_dp += dp_d
				tgt_u.temporary_ap_bonus += ap_d
				tgt_u.temporary_dp_bonus += dp_d
				if tgt_u.current_dp <= 0:
					s.leave_field(tgt_u, s.graveyard[tgt_u.owner_id])
		"PREVENT_UNIT_DMG":
			tgt_u.has_stealth = true
		"MOVE_ZONE":
			if not s.blocks_effect_move(tgt_u,p,source_card) and not (source_card and source_card.card_type == Enums.CardType.SPELL and tgt_u.card_data.immune_to_magic_move):
				var dest_str := str(op.get("dest", ""))
				var dest: Enums.ZoneType = DEF if tgt_u.current_zone == ATK else ATK
				if dest_str == "DEF":
					dest = DEF
				elif dest_str == "ATK":
					dest = ATK
				if tgt_u.current_zone != dest:
					for slot in 3:
						if s.boards[tgt_u.owner_id].is_slot_empty(dest, slot):
							s.move_unit(tgt_u, dest, slot)
							break

static func _finish_pick_unit(s: GameState, p: int, self_unit: UnitInstance, source_card: CardData, kind: String, op: Dictionary, tgt_u: UnitInstance, rest_ops: Array) -> Dictionary:
	_apply_unit_target_op(s, p, self_unit, source_card, kind, op, tgt_u)
	return _apply_ops(s, p, self_unit, source_card, rest_ops) if not rest_ops.is_empty() else {}

static func _finish_damage_player(s: GameState, p: int, self_unit: UnitInstance, source_card: CardData, victim: int, amt: int, rest_ops: Array) -> Dictionary:
	s.apply_damage_to_player(victim, amt, false, p)
	return _apply_ops(s, p, self_unit, source_card, rest_ops) if not rest_ops.is_empty() else {}

static func _offer_or_apply_unit(s: GameState, p: int, self_unit: UnitInstance, source_card: CardData, kind: String, op: Dictionary, prefix: String, targets: Array[UnitInstance], rest_ops: Array) -> Dictionary:
	if targets.is_empty():
		return {}
	if p == 0 and targets.size() > 1:
		var opts := {}
		for u: UnitInstance in targets:
			opts[_unit_option_label(prefix, p, u)] = _finish_pick_unit.bind(s, p, self_unit, source_card, kind, op, u, rest_ops)
		return opts
	_apply_unit_target_op(s, p, self_unit, source_card, kind, op, targets[0])
	return {}

static func _has_both_zones_empty(s: GameState, p: int) -> bool:
	var has_atk := false
	var has_def := false
	for sl in 3:
		if s.boards[p].is_slot_empty(ATK, sl): has_atk = true
		if s.boards[p].is_slot_empty(DEF, sl): has_def = true
	return has_atk and has_def

static func _place_from_outside(s: GameState, p: int, c: CardData, zone: Enums.ZoneType, slot: int) -> bool:
	var unit := UnitInstance.new(c,p,slot,zone)
	unit.entered_turn = s.current_turn
	if not s.boards[p].place_unit(unit,zone,slot): return false
	if PrintDuel.Exchange.is_spirit(c): PrintDuel.queue_placement_entry(s,unit)
	return true

static func _place_picked_card_in_zone(s: GameState, p: int, self_unit: UnitInstance, source_card: CardData, kind: String, op: Dictionary, picked: CardData, zone_pref: String, rest_ops: Array) -> Dictionary:
	var slot_info := _find_empty_slot(s, p, zone_pref)
	match kind:
		"REVIVE_GRAVE":
			if not slot_info.is_empty() and s.can_move_grave(p,picked) and s.graveyard[p].has(picked) and _can_enter_board(s, p, picked):
				var z: Enums.ZoneType = slot_info.zone
				var sl: int = slot_info.slot
				if _place_from_outside(s,p,picked,z,sl):
					s.graveyard[p].erase(picked)
					preload("res://core/ExtraMagicEvents.gd").departed(s,p,picked)
		"SUMMON_FROM_HAND":
			if not slot_info.is_empty() and s.hand[p].has(picked) and _can_enter_board(s, p, picked):
				var z: Enums.ZoneType = slot_info.zone
				var sl: int = slot_info.slot
				if _place_from_outside(s,p,picked,z,sl):
					s.hand[p].erase(picked)
		"SEARCH_DECK":
			var top_n := int(op.get("top", 0))
			if s.deck[p].has(picked):
				s.deck[p].erase(picked)
				if not slot_info.is_empty() and _can_enter_board(s, p, picked) and _place_from_outside(s,p,picked,slot_info.zone,slot_info.slot):
					pass
				else:
					s.hand[p].append(picked)
			if top_n == 0:
				s.deck[p].shuffle()
	return _apply_ops(s, p, self_unit, source_card, rest_ops) if not rest_ops.is_empty() else {}

static func _finish_pick_card(s: GameState, p: int, self_unit: UnitInstance, source_card: CardData, kind: String, op: Dictionary, picked: CardData, rest_ops: Array) -> Dictionary:
	var zone_pref := str(op.get("zone", ""))
	var is_board_summon := (kind in ["REVIVE_GRAVE", "SUMMON_FROM_HAND"]) or (kind == "SEARCH_DECK" and str(op.get("dest", "HAND")) == "BOARD")
	if p == 0 and is_board_summon and zone_pref.is_empty() and _has_both_zones_empty(s, p):
		return {
			"放置进攻击区 · %s" % picked.card_name: _place_picked_card_in_zone.bind(s, p, self_unit, source_card, kind, op, picked, "ATK", rest_ops),
			"放置进防守区 · %s" % picked.card_name: _place_picked_card_in_zone.bind(s, p, self_unit, source_card, kind, op, picked, "DEF", rest_ops),
		}
	if is_board_summon:
		return _place_picked_card_in_zone(s, p, self_unit, source_card, kind, op, picked, zone_pref, rest_ops)
	match kind:
		"RECOVER_GRAVE":
			if s.graveyard[p].has(picked):
				s.graveyard[p].erase(picked)
				s.hand[p].append(picked)
				preload("res://core/ExtraMagicEvents.gd").departed(s,p,picked)
		"SEARCH_DECK":
			var top_n := int(op.get("top", 0))
			var dest := str(op.get("dest", "HAND"))
			if s.deck[p].has(picked):
				s.deck[p].erase(picked)
				if dest == "MANA":
					s.add_stone(p,picked,false,false,"deck")
				elif dest == "GRAVE":
					s.outside_to_grave(p,picked)
				else:
					s.hand[p].append(picked)
			if top_n == 0:
				s.deck[p].shuffle()
	return _apply_ops(s, p, self_unit, source_card, rest_ops) if not rest_ops.is_empty() else {}

static func _apply_ops(s: GameState, p: int, self_unit: UnitInstance, source_card: CardData, ops: Array) -> Dictionary:
	var opp := 1 - p
	for op_idx in ops.size():
		var raw: Variant = ops[op_idx]
		if not (raw is Dictionary):
			continue
		var op: Dictionary = raw
		var kind := str(op.get("op", ""))
		var rest_ops: Array = ops.slice(op_idx + 1)
		match kind:
			"DRAW":
				var amt := int(op.get("amount", 1))
				if op.get("at_end", false):
					s.schedule_end_draw(p,amt)
				else:
					s.draw_batch(p,amt)
			"DRAW_BOTTOM":
				for i in int(op.get("amount", 1)):
					if s.deck[p].is_empty():
						s.trigger_loss(p, "牌库耗尽，无法抽牌 (Deck Out)",true)
						break
					s.hand[p].append(s.deck[p].pop_back())
			"MILL_TOP":
				var target_p := opp if str(op.get("target", "SELF")) == "OPPONENT" else p
				if s.deck_immune_to_effect(target_p,source_card,p): continue
				for i in int(op.get("amount", 1)):
					if s.deck[target_p].is_empty(): break
					s.discard_card(target_p,s.deck[target_p][0],"deck",0)
			"DISCARD_HAND":
				var target_p := opp if str(op.get("target", "OPPONENT")) == "OPPONENT" else p
				for i in int(op.get("amount", 1)):
					if not s.hand[target_p].is_empty():
						s.discard_card(target_p, s.hand[target_p].back(), "hand")
			"HEAL_PLAYER":
				var heal_amt := s.mana_count(p) if str(op.get("scale", "")) == "MANA" else int(op.get("amount", 1))
				if source_card and source_card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
					s.heal_by_magic(p,heal_amt)
				else:
					s.player_hp[p] = mini(30, s.player_hp[p]+heal_amt)
			"HEAL_UNIT":
				var cands := _all_units_by_scope(s, p, "ALLY", source_card, 999, str(op.get("trait", "")))
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "HEAL_UNIT", op, "回复", cands, rest_ops)
				if not ask.is_empty(): return ask
			"DAMAGE_UNIT_BY_ALLY_AP":
				var want_el := "火水风地光暗无".find(str(op.get("element", "光")))
				var attacker: UnitInstance = null
				for ally: UnitInstance in s.boards[p].face_up_units(true):
					if ally.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and not ally.has_attacked_this_turn and (want_el < 0 or ally.card_data.primary_element == want_el):
						attacker = ally
						break
				if attacker:
					attacker.has_attacked_this_turn = true
					attacker.attacks_performed_this_turn = attacker.get_max_attacks_per_turn()
					var dmg_tgt := _pick_enemy_spirit(s, p, source_card)
					if dmg_tgt and Damage.deal(s, dmg_tgt, maxi(0, attacker.current_ap), attacker):
						s.leave_field(dmg_tgt, s.graveyard[dmg_tgt.owner_id], attacker, false, true)
			"DAMAGE_PLAYER":
				var victim := p if str(op.get("target", "OPPONENT")) == "SELF" else opp
				s.apply_damage_to_player(victim, int(op.get("amount", 1)), false, p)
			"DAMAGE_UNIT_OR_PLAYER":
				var amt_dup := int(op.get("amount", 1))
				var cands := _all_units_by_scope(s, p, "ENEMY", source_card)
				if p == 0 and not cands.is_empty():
					var opts := {}
					for u: UnitInstance in cands:
						opts[_unit_option_label("造成%d伤" % amt_dup, p, u)] = _finish_pick_unit.bind(s, p, self_unit, source_card, "DAMAGE_UNIT_OR_PLAYER", op, u, rest_ops)
					opts["造成%d伤 · 敌方玩家 (HP %d)" % [amt_dup, s.player_hp[opp]]] = _finish_damage_player.bind(s, p, self_unit, source_card, opp, amt_dup, rest_ops)
					return opts
				if not cands.is_empty():
					_apply_unit_target_op(s, p, self_unit, source_card, "DAMAGE_UNIT_OR_PLAYER", op, cands[0])
				else:
					s.apply_damage_to_player(opp, amt_dup, false, p)
			"DAMAGE_UNIT":
				var cands := _all_units_by_scope(s, p, str(op.get("scope", "ENEMY")), source_card)
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "DAMAGE_UNIT", op, "造成%d伤" % int(op.get("amount", 1)), cands, rest_ops)
				if not ask.is_empty(): return ask
			"DAMAGE_ALL_ENEMY_UNITS":
				var amt := int(op.get("amount", 1))
				for target: UnitInstance in s.boards[opp].face_up_units(true):
					if target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and _accepts(s,p,source_card,target):
						if Damage.deal(s, target, amt, self_unit):
							s.leave_field(target, s.graveyard[opp], self_unit, false, true)
			"DAMAGE_ALL_UNITS":
				var amt := int(op.get("amount", 1))
				var enemy_only := source_card != null and source_card.id == "M12-73"
				if enemy_only: s.apply_damage_to_player(opp,amt,false,p,false,true)
				for side in 2:
					if enemy_only and side == p: continue
					for target: UnitInstance in s.boards[side].face_up_units(true):
						if target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and _accepts(s,p,source_card,target):
							if Damage.deal(s, target, amt, self_unit):
								s.leave_field(target, s.graveyard[side], self_unit, false, true)
			"DESTROY_UNIT":
				var max_cost := int(op.get("max_cost", 999))
				var cands := _all_units_by_scope(s, p, str(op.get("scope", "ENEMY")), source_card, max_cost)
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "DESTROY_UNIT", op, "破坏", cands, rest_ops)
				if not ask.is_empty(): return ask
			"DESTROY_ALL_ENEMY_UNITS":
				for target: UnitInstance in s.boards[opp].face_up_units(true):
					if target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and _accepts(s,p,source_card,target):
						s.leave_field(target,s.graveyard[opp],self_unit,false,true,p)
			"DESTROY_SELF":
				if self_unit:
					s.leave_field(self_unit,s.graveyard[self_unit.owner_id],self_unit,false,true,p)
			"DESTROY_FORMATION":
				# 白皮书 206.5.f：阵型被卡牌效果移动（破坏）时改为移出游戏
				var f_side := opp if s.boards[opp].formation_slot != null else (p if s.boards[p].formation_slot != null else -1)
				if f_side >= 0:
					preload("res://core/Formations.gd").move_by_effect(s,f_side,p,true)
			"BOUNCE_MAGIC_TO_BOTTOM":
				var b_done := false
				for side: int in [opp, p]:
					if b_done: break
					for slot in s.boards[side].magic_slots.size():
						var magic: CardData = s.boards[side].magic_effect_target(slot,source_card,side != p)
						if magic and not (side != p and magic.is_sanctuary):
							var rem_m := s.boards[side].remove_magic(slot)
							if rem_m:
								# 白皮书 924.3：额外构筑卡移回卡组改为移出游戏
								if rem_m.is_extra_deck or preload("res://core/GalaxyExtra.gd").was_in_extra(s,side,rem_m):
									s.removed[side].append(rem_m)
									s.queue_banish_trigger(side, rem_m, "field")
								else:
									s.deck[side].append(rem_m)
							b_done = true
							break
			"SILENCE_UNIT":
				var cands := _all_units_by_scope(s, p, "ENEMY", source_card)
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "SILENCE_UNIT", op, "压制效果", cands, rest_ops)
				if not ask.is_empty(): return ask
			"PEEK_HAND":
				# Safe informational inspection (no mutation)
				pass
			"SET_ELEMENT":
				var cands := _all_units_by_scope(s, p, "ANY", source_card)
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "SET_ELEMENT", op, "改属(%s)" % str(op.get("element", "光")), cands, rest_ops)
				if not ask.is_empty(): return ask
			"GRANT_KEYWORD":
				var kw := str(op.get("keyword", ""))
				var max_c := int(op.get("max_cost", 999))
				var kw_trait := str(op.get("trait", ""))
				if str(op.get("scope", "ALLY")) == "SELF":
					_apply_unit_target_op(s, p, self_unit, source_card, "GRANT_KEYWORD", op, self_unit)
				else:
					var cands := _all_units_by_scope(s, p, "ALLY", source_card, max_c, kw_trait)
					var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "GRANT_KEYWORD", op, "赋予" + kw, cands, rest_ops)
					if not ask.is_empty(): return ask
			"UNLIMITED_COPIES":
				pass
			"DESTROY_MAGIC":
				var exact_cost := int(op.get("exact_cost", -1))
				var sides: Array[int] = []
				if str(op.get("scope", "ENEMY")) == "ENEMY":
					sides = [opp]
				else:
					sides = [opp, p]
				var done := false
				for side: int in sides:
					if done: break
					for item: Dictionary in FieldMagic.entries(s,side,true,source_card,side != p):
						var magic: CardData = item.card
						if side != p and magic.is_sanctuary: continue
						if exact_cost >= 0 and (magic.variable_cost or magic.total_cost != exact_cost): continue
						done = FieldMagic.destroy(s,side,item,op.get("by_activation",false))
						if done: break
			"BANISH_UNIT":
				var cands := _all_units_by_scope(s, p, str(op.get("scope", "ENEMY")), source_card)
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "BANISH_UNIT", op, "移出", cands, rest_ops)
				if not ask.is_empty(): return ask
			"BANISH_SELF":
				if self_unit:
					s.leave_field(self_unit, s.removed[self_unit.owner_id])
			"BANISH_GRAVE":
				var side := opp if str(op.get("scope", "ANY")) == "OPPONENT" else (opp if not s.graveyard[opp].is_empty() else p)
				if not s.graveyard[side].is_empty():
					s.move_card_to_removed(side, s.graveyard[side].back(), "graveyard", s.graveyard[side].size() - 1)
			"BOUNCE_UNIT":
				var cands := _all_units_by_scope(s, p, str(op.get("scope", "ENEMY")), source_card)
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "BOUNCE_UNIT", op, "弹回手牌", cands, rest_ops)
				if not ask.is_empty(): return ask
			"BOUNCE_ALL_ENEMY_UNITS":
				for target: UnitInstance in s.boards[opp].face_up_units(true):
					if target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and _accepts(s,p,source_card,target):
						s.leave_field(target, s.hand[opp])
			"BOUNCE_SELF":
				if self_unit:
					s.leave_field(self_unit, s.hand[self_unit.owner_id])
			"BOUNCE_TO_DECK_BOTTOM":
				var cands := _all_units_by_scope(s, p, str(op.get("scope", "ENEMY")), source_card)
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "BOUNCE_TO_DECK_BOTTOM", op, "弹回牌库底", cands, rest_ops)
				if not ask.is_empty(): return ask
			"UNIT_TO_MANA":
				var cands := _all_units_by_scope(s, p, str(op.get("scope", "ENEMY")), source_card)
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "UNIT_TO_MANA", op, "转入法力区", cands, rest_ops)
				if not ask.is_empty(): return ask
			"BUFF_SELF":
				if self_unit and self_unit.can_receive_stat_modifiers():
					var ap_d := int(op.get("ap", 0))
					var dp_d := int(op.get("dp", 0))
					self_unit.current_ap += ap_d
					self_unit.current_dp += dp_d
					self_unit.max_dp += dp_d
					self_unit.temporary_ap_bonus += ap_d
					self_unit.temporary_dp_bonus += dp_d
					if self_unit.current_dp <= 0:
						s.leave_field(self_unit, s.graveyard[self_unit.owner_id])
			"BUFF_UNIT":
				var ap_d := int(op.get("ap", 0))
				var dp_d := int(op.get("dp", 0))
				var cands := _all_units_by_scope(s, p, str(op.get("scope", "ALLY")), source_card)
				var lbl := "%+d/%+d" % [ap_d, dp_d]
				var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "BUFF_UNIT", op, lbl, cands, rest_ops)
				if not ask.is_empty(): return ask
			"BUFF_ALL_ALLIES":
				var ap_d := int(op.get("ap", 0))
				var dp_d := int(op.get("dp", 0))
				for ally: UnitInstance in s.boards[p].face_up_units(true):
					if ally.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or not ally.can_receive_stat_modifiers():
						continue
					ally.current_ap += ap_d
					ally.current_dp += dp_d
					ally.max_dp += dp_d
					ally.temporary_ap_bonus += ap_d
					ally.temporary_dp_bonus += dp_d
			"BUFF_ALL_UNITS":
				var ap_d := int(op.get("ap", 0))
				var dp_d := int(op.get("dp", 0))
				for side in 2:
					for unit: UnitInstance in s.boards[side].face_up_units(true):
						if unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or not unit.can_receive_stat_modifiers():
							continue
						unit.current_ap += ap_d
						unit.current_dp += dp_d
						unit.max_dp += dp_d
						unit.temporary_ap_bonus += ap_d
						unit.temporary_dp_bonus += dp_d
						if unit.current_dp <= 0:
							s.leave_field(unit, s.graveyard[side])
			"CLEAR_MODIFIERS":
				for side in 2:
					for unit: UnitInstance in s.boards[side].face_up_units(true):
						if unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
							continue
						unit.current_ap -= unit.temporary_ap_bonus
						unit.current_dp = maxi(1, unit.current_dp - unit.temporary_dp_bonus)
						unit.max_dp = maxi(1, unit.max_dp - unit.temporary_dp_bonus)
						unit.temporary_ap_bonus = 0
						unit.temporary_dp_bonus = 0
			"PREVENT_PLAYER_DMG":
				s.used["prevent_player_dmg%d" % p] = true
			"PREVENT_UNIT_DMG":
				if str(op.get("scope", "ALLY")) == "SELF":
					_apply_unit_target_op(s, p, self_unit, source_card, "PREVENT_UNIT_DMG", op, self_unit)
				else:
					var cands := _all_units_by_scope(s, p, "ALLY", source_card)
					var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "PREVENT_UNIT_DMG", op, "保护", cands, rest_ops)
					if not ask.is_empty(): return ask
			"RECOVER_GRAVE":
				var cands := _find_all_matching_cards(s.graveyard[p], op, false, null)
				if p == 0 and cands.size() > 1:
					var opts := {}
					for cand: CardData in cands:
						opts[_card_option_label("回收", cand)] = _finish_pick_card.bind(s, p, self_unit, source_card, "RECOVER_GRAVE", op, cand, rest_ops)
					return opts
				if not cands.is_empty():
					s.graveyard[p].erase(cands[0])
					s.hand[p].append(cands[0])
					preload("res://core/ExtraMagicEvents.gd").departed(s,p,cands[0])
			"REVIVE_GRAVE":
				var zone_pref := str(op.get("zone", ""))
				var slot_info := _find_empty_slot(s, p, zone_pref)
				if not slot_info.is_empty():
					var raw_cands := _find_all_matching_cards(s.graveyard[p], op, true, null)
					var cands: Array[CardData] = []
					for cand: CardData in raw_cands:
						if s.can_move_grave(p,cand) and _can_enter_board(s, p, cand):
							cands.append(cand)
					if p == 0 and cands.size() > 1:
						var opts := {}
						for cand: CardData in cands:
							opts[_card_option_label("墓地召唤", cand)] = _finish_pick_card.bind(s, p, self_unit, source_card, "REVIVE_GRAVE", op, cand, rest_ops)
						return opts
					if not cands.is_empty():
						if p == 0 and zone_pref.is_empty() and _has_both_zones_empty(s, p):
							return _finish_pick_card(s, p, self_unit, source_card, "REVIVE_GRAVE", op, cands[0], rest_ops)
						var z: Enums.ZoneType = slot_info.zone
						var sl: int = slot_info.slot
						if _place_from_outside(s,p,cands[0],z,sl):
							s.graveyard[p].erase(cands[0])
							preload("res://core/ExtraMagicEvents.gd").departed(s,p,cands[0])
			"SUMMON_FROM_HAND":
				var slot_info := _find_empty_slot(s, p, "")
				if not slot_info.is_empty():
					var raw_cands := _find_all_matching_cards(s.hand[p], op, true, source_card)
					var cands: Array[CardData] = []
					for cand: CardData in raw_cands:
						if _can_enter_board(s, p, cand):
							cands.append(cand)
					if p == 0 and cands.size() > 1:
						var opts := {}
						for cand: CardData in cands:
							opts[_card_option_label("手牌召唤", cand)] = _finish_pick_card.bind(s, p, self_unit, source_card, "SUMMON_FROM_HAND", op, cand, rest_ops)
						return opts
					if not cands.is_empty():
						if p == 0 and _has_both_zones_empty(s, p):
							return _finish_pick_card(s, p, self_unit, source_card, "SUMMON_FROM_HAND", op, cands[0], rest_ops)
						var z: Enums.ZoneType = slot_info.zone
						var sl: int = slot_info.slot
						if _place_from_outside(s,p,cands[0],z,sl):
							s.hand[p].erase(cands[0])
			"SEARCH_DECK":
				var top_n := int(op.get("top", 0))
				var pool: Array = s.deck[p].slice(0, top_n) if top_n > 0 else s.deck[p]
				var dest := str(op.get("dest", "HAND"))
				var raw_cands := _find_all_matching_cards(pool, op, dest == "BOARD", null)
				var cands: Array[CardData] = []
				for cand: CardData in raw_cands:
					if dest != "BOARD" or _can_enter_board(s, p, cand):
						cands.append(cand)
				if p == 0 and cands.size() > 1:
					var prefix := "召唤" if dest == "BOARD" else ("充能" if dest == "MANA" else ("送墓" if dest == "GRAVE" else "检索"))
					var opts := {}
					for cand: CardData in cands:
						opts[_card_option_label(prefix, cand)] = _finish_pick_card.bind(s, p, self_unit, source_card, "SEARCH_DECK", op, cand, rest_ops)
					return opts
				if not cands.is_empty():
					var matched := cands[0]
					s.deck[p].erase(matched)
					if dest == "MANA":
						s.add_stone(p,matched,false,false,"deck")
					elif dest == "GRAVE":
						s.outside_to_grave(p,matched)
					elif dest == "BOARD":
						var slot_info := _find_empty_slot(s, p, "")
						if not slot_info.is_empty() and _can_enter_board(s, p, matched) and _place_from_outside(s,p,matched,slot_info.zone,slot_info.slot):
							pass
						else:
							s.hand[p].append(matched)
					else:
						s.hand[p].append(matched)
				if top_n == 0:
					s.deck[p].shuffle()
			"TOP_TO_MANA":
				if not s.deck[p].is_empty():
					var top_c: CardData = s.deck[p].pop_front()
					s.add_stone(p,top_c,false,false,"deck")
			"MANA_TO_HAND":
				if not s.stones[p].is_empty():
					s.move_stone_out(p,s.stones[p].size()-1,"hand")
			"MANA_TO_BOARD":
				var slot_info := _find_empty_slot(s, p, "")
				if not slot_info.is_empty():
					for idx in s.stones[p].size():
						var st: CardData = s.stones[p][idx]
						if st.card_type == Enums.CardType.BATTLE_SPIRIT and s.boards[p].allows_unit(st):
							var placed := UnitInstance.new(st,p,slot_info.slot,slot_info.zone)
							placed.entered_turn = s.current_turn
							if s.boards[p].place_unit(placed,slot_info.zone,slot_info.slot):
								s.take_stone(p,idx,placed)
							break
			"MOVE_ZONE":
				var mz_scope := str(op.get("scope", "ALLY"))
				var mz_cost := int(op.get("max_cost", 999))
				var mz_trait := str(op.get("trait", ""))
				if mz_scope == "SELF":
					_apply_unit_target_op(s, p, self_unit, source_card, "MOVE_ZONE", op, self_unit)
				else:
					var cands := _all_units_by_scope(s, p, mz_scope, source_card, mz_cost, mz_trait)
					var ask := _offer_or_apply_unit(s, p, self_unit, source_card, "MOVE_ZONE", op, "移动战区", cands, rest_ops)
					if not ask.is_empty(): return ask
			"SPAWN_TOKEN":
				var slot_info := _find_empty_slot(s, p, "")
				if not slot_info.is_empty():
					var el_idx := "火水风地光暗无".find(str(op.get("element", "无")))
					if el_idx < 0: el_idx = 6
					var tok := CardData.new("TOKEN-" + str(op.get("name", "指示物")), str(op.get("name", "指示物")), Enums.CardType.BATTLE_SPIRIT, el_idx as Enums.Element, 0, int(op.get("ap", 1)), int(op.get("dp", 1)))
					var tr := str(op.get("trait", ""))
					if not tr.is_empty():
						tok.subtypes.assign([tr])
					s.boards[p].place_unit(UnitInstance.new(tok, p, slot_info.slot, slot_info.zone), slot_info.zone, slot_info.slot)
	return {}

# --- Selection & Formatting Helpers ---

static func _can_enter_board(s: GameState, p: int, c: CardData) -> bool:
	if c == null or c.card_name in s.boards[p].forbidden_names:
		return false
	var board := s.boards[p]
	if c.is_unique_on_field and board.has_unit_named(c.card_name):
		return false
	if not c.unique_group.is_empty() and board.has_card_name_containing(c.unique_group):
		return false
	if c.is_sanctuary and board.has_sanctuary():
		return false
	return true

static func _pick_enemy_spirit(s: GameState, p: int, source_card: CardData) -> UnitInstance:
	return _pick_unit_by_scope(s, p, "ENEMY", source_card)

static func _all_units_by_scope(s: GameState, p: int, scope: String, source_card: CardData, max_cost: int = 999, trait_filter: String = "") -> Array[UnitInstance]:
	var sides: Array[int] = []
	if scope == "ENEMY":
		sides = [1 - p]
	elif scope == "ALLY":
		sides = [p]
	else:
		sides = [1 - p, p]
	var out: Array[UnitInstance] = []
	for side: int in sides:
		for u: UnitInstance in s.boards[side].face_up_units():
			if not _accepts(s,p,source_card,u): continue
			if u.card_data.card_type not in [Enums.CardType.BATTLE_SPIRIT, Enums.CardType.VEHICLE]:
				continue
			if not u.card_data.variable_cost and u.card_data.total_cost > max_cost:
				continue
			if not trait_filter.is_empty() and trait_filter not in u.card_data.subtypes:
				continue
			out.append(u)
	return out

static func _pick_unit_by_scope(s: GameState, p: int, scope: String, source_card: CardData, max_cost: int = 999, trait_filter: String = "") -> UnitInstance:
	var all_u := _all_units_by_scope(s, p, scope, source_card, max_cost, trait_filter)
	return all_u[0] if not all_u.is_empty() else null

static func _find_all_matching_cards(pool: Array, op: Dictionary, spirits_only: bool = false, exclude: CardData = null) -> Array[CardData]:
	var want_trait := str(op.get("trait", ""))
	var want_name := str(op.get("name_contains", ""))
	var want_type := str(op.get("card_type", ""))
	var want_el := str(op.get("element", ""))
	var max_cost := int(op.get("max_cost", 999))
	var out: Array[CardData] = []
	var seen_names := {}
	for item: Variant in pool:
		if not (item is CardData):
			continue
		var c: CardData = item
		if c == exclude:
			continue
		if spirits_only and c.card_type != Enums.CardType.BATTLE_SPIRIT:
			continue
		if want_type == "战魂" and c.card_type != Enums.CardType.BATTLE_SPIRIT:
			continue
		if want_type == "载具" and c.card_type != Enums.CardType.VEHICLE:
			continue
		if want_type == "魔法" and c.card_type not in [Enums.CardType.SPELL, Enums.CardType.CONTINUOUS_SPELL]:
			continue
		if not want_trait.is_empty() and want_trait not in c.subtypes:
			continue
		var all_traits: Array = op.get("traits_all",[])
		if not all_traits.is_empty() and not all_traits.all(func(tag: String) -> bool: return tag in c.subtypes):
			continue
		if not want_name.is_empty() and not c.card_name.contains(want_name):
			continue
		if not want_el.is_empty():
			var el_idx := "火水风地光暗无".find(want_el)
			if el_idx >= 0 and c.primary_element != el_idx:
				continue
		if max_cost < 999 and (c.variable_cost or c.total_cost > max_cost):
			continue
		if not seen_names.has(c.card_name):
			seen_names[c.card_name] = true
			out.append(c)
	return out

static func _find_matching_card(pool: Array, op: Dictionary, spirits_only: bool = false, exclude: CardData = null) -> CardData:
	var all_cands := _find_all_matching_cards(pool, op, spirits_only, exclude)
	return all_cands[0] if not all_cands.is_empty() else null

static func _find_empty_slot(s: GameState, p: int, pref: String) -> Dictionary:
	var zones: Array[Enums.ZoneType] = []
	if pref == "DEF":
		zones = [DEF, ATK]
	else:
		zones = [ATK, DEF]
	for z: Enums.ZoneType in zones:
		for slot in 3:
			if s.boards[p].is_slot_empty(z, slot):
				return {"zone": z, "slot": slot}
	return {}

static func _describe_ops(ops: Array) -> String:
	var parts: Array[String] = []
	for raw: Variant in ops:
		if not (raw is Dictionary):
			continue
		var op: Dictionary = raw
		match str(op.get("op", "")):
			"DRAW": parts.append("抽%d牌" % int(op.get("amount", 1)))
			"DRAW_BOTTOM": parts.append("底抽%d牌" % int(op.get("amount", 1)))
			"DAMAGE_PLAYER": parts.append("玩家受%d伤" % int(op.get("amount", 1)))
			"DAMAGE_UNIT": parts.append("战魂受%d伤" % int(op.get("amount", 1)))
			"DAMAGE_UNIT_OR_PLAYER": parts.append("目标受%d伤" % int(op.get("amount", 1)))
			"DAMAGE_ALL_ENEMY_UNITS": parts.append("敌全体受%d伤" % int(op.get("amount", 1)))
			"DAMAGE_ALL_UNITS": parts.append("全体战魂受%d伤" % int(op.get("amount", 1)))
			"DESTROY_UNIT": parts.append("破坏战魂")
			"DESTROY_ALL_ENEMY_UNITS": parts.append("破坏敌全体战魂")
			"DESTROY_MAGIC": parts.append("破坏魔法")
			"DESTROY_SELF": parts.append("破坏自身")
			"BANISH_UNIT": parts.append("移出战魂")
			"BANISH_GRAVE": parts.append("移出墓地")
			"BANISH_SELF": parts.append("移出自身")
			"BOUNCE_UNIT": parts.append("战魂回手")
			"BOUNCE_ALL_ENEMY_UNITS": parts.append("敌全体回手")
			"BOUNCE_SELF": parts.append("自身回手")
			"BOUNCE_TO_DECK_BOTTOM": parts.append("移回卡组底")
			"UNIT_TO_MANA": parts.append("置入法力区")
			"BUFF_SELF": parts.append("自身%+d/%+d" % [int(op.get("ap", 0)), int(op.get("dp", 0))])
			"BUFF_UNIT": parts.append("战魂%+d/%+d" % [int(op.get("ap", 0)), int(op.get("dp", 0))])
			"BUFF_ALL_ALLIES": parts.append("全军%+d/%+d" % [int(op.get("ap", 0)), int(op.get("dp", 0))])
			"HEAL_PLAYER": parts.append("回复%d点" % int(op.get("amount", 1)))
			"PREVENT_PLAYER_DMG": parts.append("防止玩家伤害")
			"PREVENT_UNIT_DMG": parts.append("保护战魂")
			"RECOVER_GRAVE": parts.append("墓地回收")
			"REVIVE_GRAVE": parts.append("墓地复活")
			"SUMMON_FROM_HAND": parts.append("手牌置入")
			"SEARCH_DECK": parts.append("卡组检索")
			"TOP_TO_MANA": parts.append("顶牌置石")
			"MANA_TO_HAND": parts.append("法力回手")
			"MANA_TO_BOARD": parts.append("法力进场")
			"MOVE_ZONE": parts.append("移动战区")
			"MILL_TOP": parts.append("弃顶%d牌" % int(op.get("amount", 1)))
			"DISCARD_HAND": parts.append("弃%d手牌" % int(op.get("amount", 1)))
			"SPAWN_TOKEN": parts.append("召唤" + str(op.get("name", "指示物")))
			"CLEAR_MODIFIERS": parts.append("清除战斗修正")
			"SPECIAL_WIN_RULE": parts.append("特殊胜利条件")
			"DESTROY_FORMATION": parts.append("破坏阵型")
			"BOUNCE_MAGIC_TO_BOTTOM": parts.append("魔法回卡组底")
			"SILENCE_UNIT": parts.append("无效战魂效果")
			"PEEK_HAND": parts.append("检视对方手牌")
			"HEAL_UNIT": parts.append("治疗战魂%d点" % int(op.get("amount", 1)))
			"SET_ELEMENT": parts.append("变更为%s属性" % str(op.get("element", "光")))
			"GRANT_KEYWORD": parts.append("赋予%s" % str(op.get("keyword", "")))
			"DAMAGE_UNIT_BY_ALLY_AP": parts.append("以战魂攻击力造成伤害")
			"BUFF_ALL_UNITS": parts.append("全场战魂%+d/%+d" % [int(op.get("ap", 0)), int(op.get("dp", 0))])
			"UNLIMITED_COPIES": parts.append("可投入超过3张")
	return "、".join(parts) if not parts.is_empty() else "执行效果"
static func _parse_enchant_traits(effect_text: String) -> Array[String]:
	var out: Array[String] = []
	for line: String in effect_text.split("\n"):
		if line.contains("结界于"):
			var rx := RegEx.new()
			rx.compile("特征[『「]([^』」]+)[』」]")
			for m: RegExMatch in rx.search_all(line):
				out.append(m.get_string(1).strip_edges())
			var rx_or := RegEx.new()
			rx_or.compile("或[『「]([^』」]+)[』」]")
			for m: RegExMatch in rx_or.search_all(line):
				var tr := m.get_string(1).strip_edges()
				if tr not in out:
					out.append(tr)
			break
	return out
