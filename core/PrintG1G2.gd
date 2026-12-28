extends RefCounted
## Playable rule handlers for G1 and G2 series cards:
## - Signature custom effects for iconic G1/G2 cards
## - Data-driven resolution for common damage, draw, heal, destroy, bounce, and buff texts

const Magic := preload("res://core/FieldMagic.gd")
const Early := preload("res://core/EarlyRules.gd")
const Damage := preload("res://core/DamageResolver.gd")
const Runtime := preload("res://core/CardEffectRuntime.gd")
# 同文异版按编号识别。其他版本的「贝壳精灵」有不同的送墓触发。
const DRAW_AT_END := ["G1-07","S7-33","S8-17","S9-13","S13-A12","SA-38","ST-07","SA-50"]
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT_COUNTERS := ["G1-54","S8-108","S9-104","GT-147","WD-69"]
const COUNTER_SPELLS := SPIRIT_COUNTERS + ["G1-55","S8-110","S9-105","S11-D16","ST-52","SA-97","G1-56","ST-48"]
const EXILE_COUNTERS := ["G1-56","ST-48"]
const RAINBOW := ["G2-194","M2-87","S8-81"]

static func is_g1g2(c: CardData) -> bool:
	return c != null and c.art_source == "archive" and CardData.is_print_id(c.id)

static func has_spell_menu(c: CardData) -> bool:
	if PrintDuel.EarlySpells.handles(c): return true
	if c and c.id in PrintDuel.Spells.Draw.IDS: return true
	if not is_g1g2(c):
		return false
	if c.id in COUNTER_SPELLS: return true
	if c.is_enchant:
		return Runtime.has_enchant_rule(c)
	if c.card_type != Enums.CardType.SPELL:
		return false
	if c.id in ["G1-08", "S7-43", "SA-112", "G1-09", "G1-10", "G1-10-SP37", "G1-17"]:
		return true
	if Runtime.has_spell_rule(c):
		return true
	var t := c.effect_text
	return (
		t.contains("造成")
		or t.contains("抽")
		or t.contains("治疗")
		or t.contains("回复")
		or t.contains("破坏")
		or t.contains("移回")
		or _parse_buff(t).size() == 2
	)

## 使用中的魔法只在未结算的手牌使用项中。场上的魔法起动、置石及盖放不是使用魔法。
static func _pending_magic(s: GameState, p: int, link: Dictionary) -> bool:
	if link.source_zone != "hand" or link.face_down: return false
	var card: CardData = link.card
	if not card or card.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: return false
	if link.controller != p:
		if card.is_sanctuary or card.id in ["S11-C00","M2-111","G2-255"]: return false
		if not preload("res://core/HandCost.gd").muted(s):
			for magic: CardData in s.boards[link.controller].magic_slots:
				if magic and magic.id in RAINBOW: return false
	return true

static func _counter_target(s: GameState,p: int,c: CardData,link: Dictionary) -> bool:
	if c.id not in SPIRIT_COUNTERS: return _pending_magic(s,p,link)
	return PrintDuel.EarlySpells._pending_spirit(link)

static func _counter_options(s: GameState, p: int, c: CardData) -> Dictionary:
	var options := {}
	if not s.permits_card(p,c) or s.effect_chain.is_resolving: return options
	var verb := "移出" if c.id in EXILE_COUNTERS else "破坏"
	for link: Dictionary in s.effect_chain.items:
		if not _counter_target(s,p,c,link): continue
		var side := "对方" if link.controller != p else "己方"
		var kind := "战魂" if c.id in SPIRIT_COUNTERS else "魔法"
		var label := "%s%s使用中的%s · 连锁 %d · %s" % [verb,side,kind,link.chain_index,link.card.card_name]
		options[label] = _counter.bind(s,p,c,link)
	return options

static func _counter(s: GameState, p: int, c: CardData, target: Dictionary) -> void:
	if not s.effect_chain.is_resolving or not s.permits_card(p,c) or not s.has_spell_source(p,c): return
	if not _counter_target(s,p,c,target): return
	if not s.cancel_hand_link(target,"removed" if c.id in EXILE_COUNTERS else "grave"): return
	s.consume_play_source(p,c)
	s.send_spell_to_grave(p,c)

static func spell_choices(s: GameState, p: int, c: CardData) -> Dictionary:
	if PrintDuel.EarlySpells.handles(c): return PrintDuel.EarlySpells.choices(s,p,c)
	if c and c.id in PrintDuel.Spells.Draw.IDS: return PrintDuel.Spells.Draw.choices(s,p,c)
	var options := {}
	if not is_g1g2(c):
		return options
	if c.is_enchant:
		return Runtime.enchant_choices(s, p, c)
	if c.card_type != Enums.CardType.SPELL:
		return options
	if not s.has_spell_source(p,c):
		return options
	if c.id in COUNTER_SPELLS: return _counter_options(s,p,c)

	match c.id:
		"G1-08", "S7-43", "SA-112":
			# 命运的相会：把手牌一张合计法力费用 4 以下的战魂放置进场
			for cand: CardData in s.hand[p]:
				if cand == c or cand.card_type != Enums.CardType.BATTLE_SPIRIT:
					continue
				if cand.variable_cost or cand.total_cost > 4:
					continue
				if cand.is_unique_on_field and s.boards[p].has_unit_named(cand.card_name):
					continue
				for zone: Enums.ZoneType in [ATK, DEF]:
					for slot in 3:
						if s.boards[p].is_slot_empty(zone, slot):
							var zname := "攻击" if zone == ATK else "防守"
							options["置入 %s · %s区 %d" % [cand.card_name, zname, slot + 1]] = _play_spell.bind(s, p, c, _g1_08_summon.bind(s, p, cand, zone, slot))
			return options
		"G1-09":
			# 结界崩坏：破坏对方场上一张合计法力费用 2 的魔法。然后，抽一张牌。
			for item: Dictionary in Magic.entries(s,1-p,true,c,true):
				if item.card.total_cost != 2 or item.card.is_sanctuary: continue
				options["破坏魔法 · %s 并抽1牌" % item.label] = _play_spell.bind(s,p,c,_destroy_magic_and_draw.bind(s,1-p,item,c,p,1),_breakable.bind(s,p,c,item))
			return options
		"G1-10", "G1-10-SP37":
			# 火种：对场上的一张战魂或者对方玩家造成1点火焰伤害，抽一张牌。
			if not s.player_immune_to(1-p,p):
				options["对对方玩家造成 1 点火焰伤害，抽 1 张牌"] = _play_spell.bind(s,p,c,_damage_player_and_draw.bind(s,1-p,1,p,1),_player_target.bind(s,p))
			for owner: int in [1-p,p]:
				for u: UnitInstance in Early.Members.all_units(s.boards[owner],true):
					if not Early.target(s,p,c,u): continue
					var label := "对 %s 造成 1 点火焰伤害，抽 1 牌" % Early.Members.label(p,u)
					options[label] = _play_spell.bind(s,p,c,_damage_unit_and_draw.bind(s,u,1,p,1,c),_unit_target.bind(s,p,c,u))
			return options

		"G1-17":
			# 激流术·瀑白龙：放置一个水龙指示物（战魂、水、4/4、特征：龙）进我方战区
			for zone: Enums.ZoneType in [ATK, DEF]:
				for slot in 3:
					if s.boards[p].is_slot_empty(zone, slot):
						var zname := "攻击" if zone == ATK else "防守"
						options["召唤水龙指示物(4/4) · %s区 %d" % [zname, slot + 1]] = _play_spell.bind(s,p,c,_spawn_water_dragon_token.bind(s,p,zone,slot),s.boards[p].is_slot_empty.bind(zone,slot))
			return options

	# Compiled atomic DSL takes priority over legacy regex fallback
	var dsl_spell := Runtime.spell_choices(s, p, c)
	if not dsl_spell.is_empty() or c.id in Runtime.P3.SPELLS:
		return dsl_spell

	# Generic data-driven spell resolver for other G1/G2 spells
	var text := c.effect_text
	var draw_n := _parse_draw_count(text)
	var heal_n := _parse_heal_amount(text)
	var dmg_n := _parse_damage_amount(text)
	var buff := _parse_buff(text)

	if dmg_n > 0:
		if text.contains("对方") and (text.contains("所有战魂") or text.contains("全体战魂")):
			options["对对方全体战魂各造成 %d 点伤害%s" % [dmg_n, ("，抽 %d 牌" % draw_n) if draw_n > 0 else ""]] = _play_spell.bind(s, p, c, _damage_all_enemy_units.bind(s, p, dmg_n, draw_n))
		if text.contains("玩家") or text.contains("对手"):
			options["对对方玩家造成 %d 点伤害%s" % [dmg_n, ("，抽 %d 牌" % draw_n) if draw_n > 0 else ""]] = _play_spell.bind(s, p, c, _damage_player_and_draw.bind(s, 1 - p, dmg_n, p, draw_n))
		if text.contains("战魂"):
			for owner: int in [1 - p, p]:
				if owner == p and text.contains("对方") and not text.contains("场上的一张"):
					continue
				for u: UnitInstance in s.boards[owner].face_up_units(true):
					if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
						continue
					if not u.allows_effect(p,c) or (owner != p and s.boards[owner].immune_to_opponent_magic_effects(u,c)):
						continue
					var label := "对 %s · %s%s%d 造成 %d 点伤害" % [u.card_data.card_name, "己" if owner == p else "敌", "攻" if u.current_zone == ATK else "防", u.slot_index + 1, dmg_n]
					options[label] = _play_spell.bind(s, p, c, _damage_unit_and_draw.bind(s, u, dmg_n, p, draw_n, c))

	if options.is_empty() and buff.size() == 2:
		var ap_b: int = buff[0]
		var dp_b: int = buff[1]
		for u: UnitInstance in s.boards[p].face_up_units(true):
			if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
				continue
			var label := "强化 %s (+%d/+%d)%s" % [u.card_data.card_name, ap_b, dp_b, ("，抽 %d 牌" % draw_n) if draw_n > 0 else ""]
			options[label] = _play_spell.bind(s, p, c, _buff_unit_and_draw.bind(s, u, ap_b, dp_b, p, draw_n))

	if options.is_empty() and text.contains("破坏"):
		if text.contains("魔法"):
			for item: Dictionary in Magic.entries(s,1-p,true,c,true):
				if not item.card.is_sanctuary:
					options["破坏魔法 · "+item.label] = _play_spell.bind(s,p,c,_destroy_magic_and_draw.bind(s,1-p,item,c,p,draw_n))
		if text.contains("战魂"):
			for u: UnitInstance in s.boards[1 - p].face_up_units(true):
				if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
					continue
				if s.boards[1 - p].immune_to_opponent_magic_effects(u,c):
					continue
				var label := "破坏 %s · 敌%s%d" % [u.card_data.card_name, "攻" if u.current_zone == ATK else "防", u.slot_index + 1]
				options[label] = _play_spell.bind(s, p, c, _destroy_unit_and_draw.bind(s, u, p, draw_n))

	if options.is_empty() and text.contains("移回") and text.contains("手牌"):
		for u: UnitInstance in s.boards[1 - p].face_up_units(true):
			if u.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
				continue
			if s.boards[1 - p].immune_to_opponent_magic_effects(u,c):
				continue
			var label := "移回手牌 · %s (敌%s%d)" % [u.card_data.card_name, "攻" if u.current_zone == ATK else "防", u.slot_index + 1]
			options[label] = _play_spell.bind(s, p, c, _bounce_unit_and_draw.bind(s, u, p, draw_n))

	if options.is_empty() and heal_n > 0:
		options["回复我方玩家 %d 点生命%s" % [heal_n, ("，抽 %d 牌" % draw_n) if draw_n > 0 else ""]] = _play_spell.bind(s, p, c, _heal_and_draw.bind(s, p, heal_n, draw_n, true))

	if options.is_empty() and draw_n > 0:
		options["抽 %d 张牌" % draw_n] = _play_spell.bind(s, p, c, _draw_only.bind(s, p, draw_n))

	return options

static func entry_options(s: GameState, u: UnitInstance) -> Dictionary:
	var c := u.card_data
	var p := u.owner_id
	var options := {}
	if not is_g1g2(c):
		return options

	match c.id:
		"G1-01","G1-04","G1-11","G1-20","G1-21":
			return PrintDuel.EarlyEntry.choices(s,u,true)

		"G2-05":
			return PrintDuel.M23Entry.options(s,u,true)

	# Compiled atomic DSL takes priority over legacy regex fallback
	var dsl_entry := Runtime.entry_options(s, u)
	if not dsl_entry.is_empty():
		return dsl_entry

	# Generic entry trigger for G1/G2 spirits whose text starts with "触发 此卡进场时" / "若此卡进场"
	var text := c.effect_text
	if not (text.contains("此卡进场时") or text.contains("若此卡进场")):
		return options
	var trigger_line := ""
	for line: String in text.split("\n"):
		if line.contains("此卡进场时") or line.contains("若此卡进场"):
			trigger_line = line
			break
	if trigger_line.is_empty():
		return options

	var draw_n := _parse_draw_count(trigger_line)
	var heal_n := _parse_heal_amount(trigger_line)
	var dmg_n := _parse_damage_amount(trigger_line)

	if dmg_n > 0:
		if trigger_line.contains("玩家") or trigger_line.contains("对手"):
			options["对对方玩家造成 %d 点伤害" % dmg_n] = _damage_player_and_draw.bind(s, 1 - p, dmg_n, p, draw_n)
		if trigger_line.contains("战魂"):
			for target: UnitInstance in s.boards[1 - p].face_up_units(true):
				if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
					continue
				if s.boards[1 - p].immune_to_opponent_magic_effects(target):
					continue
				options["对 %s 造成 %d 点伤害" % [target.card_data.card_name, dmg_n]] = _damage_unit_and_draw.bind(s, target, dmg_n, p, draw_n)
	elif trigger_line.contains("破坏") and trigger_line.contains("战魂"):
		for target: UnitInstance in s.boards[1 - p].face_up_units(true):
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
				continue
			if s.boards[1 - p].immune_to_opponent_magic_effects(target):
				continue
			options["破坏 %s" % target.card_data.card_name] = _destroy_unit_and_draw.bind(s, target, p, draw_n)
	elif trigger_line.contains("移回") and trigger_line.contains("手牌"):
		for target: UnitInstance in s.boards[1 - p].face_up_units(true):
			if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
				continue
			if s.boards[1 - p].immune_to_opponent_magic_effects(target):
				continue
			options["移回手牌 · %s" % target.card_data.card_name] = _bounce_unit_and_draw.bind(s, target, p, draw_n)
	elif heal_n > 0:
		options["回复我方玩家 %d 点生命" % heal_n] = _heal_and_draw.bind(s, p, heal_n, draw_n)
	elif draw_n > 0:
		options["抽 %d 张牌" % draw_n] = _draw_only.bind(s, p, draw_n)

	return options

static func activation_options(s: GameState, u: UnitInstance) -> Dictionary:
	if not u or not is_g1g2(u.card_data) or not s.has_priority(u.owner_id): return {}
	if u.card_data.id in ["G2-01","G2-02","G2-10"]: return PrintDuel.M23Units.abilities(s,u)
	if u.card_data.id in ["G2-100","G2-101"]: return preload("res://core/G2Effects.gd").abilities(s,u)
	return Runtime.activation_options(s,u)

static func support_tags(c: CardData) -> Array[String]:
	var tags: Array[String] = []
	if not is_g1g2(c):
		return tags
	var t := c.effect_text
	if "变幻" in t.get_slice("\n", 0):
		tags.append("变幻")
	if c.id in ["G1-08", "S7-43", "SA-112", "G1-09", "G1-10", "G1-10-SP37", "G1-17"]:
		tags.append("专属魔法")
	elif c.card_type == Enums.CardType.SPELL and has_spell_menu(c):
		tags.append("可施放魔法")
	if c.id in ["G1-01", "G1-04", "G1-07", "G1-11", "G1-20", "G1-21", "G2-05"]:
		tags.append("进场触发")
	elif t.contains("此卡进场时") or t.contains("若此卡进场"):
		tags.append("进场触发")
	if c.id in ["G2-01", "G2-02", "G2-10", "G2-100", "G2-101"]:
		tags.append("起动技能")
	var dsl_sum := Runtime.rule_summary(c)
	if not dsl_sum.is_empty():
		for part: String in dsl_sum.split(" · ", false):
			if part not in tags:
				tags.append(part)
	return tags

# --- Helpers ---

static func _breakable(s: GameState,p: int,c: CardData,item: Dictionary) -> bool:
	return Magic.present(s,1-p,item,c,true) and item.card.total_cost == 2

static func _player_target(s: GameState,p: int) -> bool:
	return not s.player_immune_to(1-p,p)

static func _unit_target(s: GameState,p: int,c: CardData,old: UnitInstance) -> bool:
	return Early.target(s,p,c,old.current_target())

## 303.5、305.7。目标失效或战位已被占时让连锁将卡送墓，不派发“成功使用”。
static func _play_spell(s: GameState, p: int, c: CardData, action: Callable, valid: Callable = Callable()) -> Dictionary:
	if not s.has_spell_source(p,c) or (valid.is_valid() and valid.call() != true):
		return {}
	s.consume_play_source(p,c)
	if c.is_round_unique:
		s.used["ru_%d_%s" % [p, c.card_name]] = true
	action.call()
	s.send_spell_to_grave(p,c)
	return {}

static func _g1_08_summon(s: GameState, p: int, cand: CardData, zone: Enums.ZoneType, slot: int) -> void:
	if not s.hand[p].has(cand) or not s.boards[p].is_slot_empty(zone, slot):
		return
	var u := UnitInstance.new(cand, p, slot, zone)
	if s.boards[p].place_unit(u, zone, slot):
		s.hand[p].erase(cand)
		s.used["banish_at_end_%d" % u.get_instance_id()] = true
		if PrintDuel.Exchange.is_spirit(cand): PrintDuel.queue_placement_entry(s,u)

static func _destroy_magic_and_draw(s: GameState, owner: int, item: Dictionary, source: CardData, drawer: int, draw_n: int) -> void:
	if not Magic.present(s,owner,item,source,drawer != owner): return
	Magic.destroy(s,owner,item,false,drawer,true,_draw_only.bind(s,drawer,draw_n))

static func _damage_player_and_draw(s: GameState, victim: int, amount: int, drawer: int, draw_n: int) -> void:
	if not s.used.has("prevent_player_dmg%d" % victim):
		s.apply_damage_to_player(victim,amount,false,drawer,false,false,_draw_only.bind(s,drawer,draw_n))
	else:
		_draw_only(s,drawer,draw_n)

static func _damage_unit_and_draw(s: GameState, target: UnitInstance, amount: int, drawer: int, draw_n: int, spell: CardData = null) -> void:
	if spell:
		if target: target = target.current_target()
		if not Early.target(s,drawer,spell,target): return
	if target and not target.is_destroyed():
		Damage.deal(s,target,amount,null,false,false,drawer,_finish_unit_hit.bind(s,drawer,target,_draw_only.bind(s,drawer,draw_n)))
	else:
		_draw_only(s,drawer,draw_n)

static func _damage_all_enemy_units(s: GameState, p: int, amount: int, draw_n: int) -> void:
	var targets := s.boards[1 - p].face_up_units(true)
	_damage_next(s,p,amount,draw_n,targets,0)

static func _damage_next(s: GameState,p: int,amount: int,draw_n: int,targets: Array,index: int) -> void:
	if s.is_game_over: return
	for i in range(index,targets.size()):
		var target: UnitInstance = targets[i]
		if target in s.boards[1-p].face_up_units(true) and target.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and not s.boards[1-p].immune_to_opponent_magic_effects(target):
			var next := _damage_next.bind(s,p,amount,draw_n,targets,i+1)
			Damage.deal(s,target,amount,null,false,false,p,_finish_unit_hit.bind(s,p,target,next))
			return
	_draw_only(s,p,draw_n)

static func _finish_unit_hit(destroyed: bool,s: GameState,p: int,target: UnitInstance,after: Callable) -> void:
	if destroyed: Early.Members.leave(s,target,s.graveyard[target.owner_id],null,true,false,p)
	after.call()

static func _destroy_unit_and_draw(s: GameState, target: UnitInstance, drawer: int, draw_n: int) -> void:
	if target:
		s.leave_field(target, s.graveyard[target.owner_id],null,false,true)
	for i in draw_n:
		s.draw_card(drawer)

static func _bounce_unit_and_draw(s: GameState, target: UnitInstance, drawer: int, draw_n: int) -> void:
	if target:
		s.leave_field(target, s.hand[target.owner_id])
	for i in draw_n:
		s.draw_card(drawer)

static func _buff_unit_and_draw(s: GameState, target: UnitInstance, ap_b: int, dp_b: int, drawer: int, draw_n: int) -> void:
	if target and target.can_receive_stat_modifiers():
		target.current_ap += ap_b
		target.current_dp += dp_b
		target.max_dp += dp_b
		target.temporary_ap_bonus += ap_b
		target.temporary_dp_bonus += dp_b
	for i in draw_n:
		s.draw_card(drawer)

static func _heal_and_draw(s: GameState, p: int, amount: int, draw_n: int, magic: bool = false) -> void:
	if magic: s.heal_by_magic(p,amount)
	else: s.player_hp[p] = mini(30,s.player_hp[p]+amount)
	for i in draw_n:
		s.draw_card(p)

static func _draw_only(s: GameState, p: int, draw_n: int) -> void:
	for i in draw_n:
		s.draw_card(p)

static func _recover_grave_card(s: GameState, p: int, card: CardData) -> void:
	if s.graveyard[p].has(card):
		s.graveyard[p].erase(card)
		s.hand[p].append(card)

static func _recover_grave_and_draw(s: GameState, p: int, card: CardData, draw_n: int) -> void:
	_recover_grave_card(s, p, card)
	for i in draw_n:
		s.draw_card(p)

static func _g1_04_add_elders(s: GameState, p: int, found_elders: Array[CardData]) -> void:
	for card: CardData in found_elders:
		if s.deck[p].has(card):
			s.deck[p].erase(card)
			s.hand[p].append(card)
	s.deck[p].shuffle()

static func _spawn_water_dragon_token(s: GameState, p: int, zone: Enums.ZoneType, slot: int) -> void:
	if not s.boards[p].is_slot_empty(zone, slot):
		return
	var token := CardData.new("TOKEN-WATER-DRAGON", "水龙指示物", Enums.CardType.BATTLE_SPIRIT, Enums.Element.WATER, 0, 4, 4)
	token.subtypes.assign(["龙"])
	var u := UnitInstance.new(token,p,slot,zone)
	u.entered_turn = s.current_turn
	if s.boards[p].place_unit(u,zone,slot): PrintDuel.queue_placement_entry(s,u)

static func _move_ally_zone(s: GameState, ally: UnitInstance, dest: Enums.ZoneType, slot: int) -> void:
	if ally and s.boards[ally.owner_id].is_slot_empty(dest, slot):
		s.move_unit(ally, dest, slot)

# --- Text parsers ---

static func _chinese_num(token: String) -> int:
	var map := {"一":1,"二":2,"两":2,"三":3,"四":4,"五":5,"六":6,"七":7,"八":8,"九":9,"十":10}
	if map.has(token):
		return map[token]
	if token.is_valid_int():
		return int(token)
	return 0

static func _parse_draw_count(text: String) -> int:
	var rx := RegEx.new()
	rx.compile("抽([一二两三四五六七八九十\\d]+)张牌")
	var m := rx.search(text)
	return _chinese_num(m.get_string(1)) if m else 0

static func _parse_heal_amount(text: String) -> int:
	var rx := RegEx.new()
	rx.compile("(?:治疗|回复).*?([\\d]+)点")
	var m := rx.search(text)
	return int(m.get_string(1)) if m else 0

static func _parse_damage_amount(text: String) -> int:
	var rx := RegEx.new()
	rx.compile("造成([\\d]+)点")
	var m := rx.search(text)
	return int(m.get_string(1)) if m else 0

static func _parse_buff(text: String) -> Array[int]:
	var rx := RegEx.new()
	rx.compile("得到\\+(\\d+)/\\+(\\d+)")
	var m := rx.search(text)
	if m:
		return [int(m.get_string(1)), int(m.get_string(2))]
	return []
