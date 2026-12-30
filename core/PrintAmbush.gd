extends RefCounted

## 白皮书 925。是否盖放属于单位实例，不修改同名卡共用的 CardData。
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const MAGIC := [Enums.CardType.SPELL, Enums.CardType.CONTINUOUS_SPELL]

static func can_flip(s: GameState, u: UnitInstance, resolving: bool = false) -> bool:
	if not s.print_mode or s.is_game_over or not u or not u.face_down: return false
	if u.owner_id != s.active_player_id or s.current_phase != Enums.Phase.ACTION: return false
	if u.entered_turn >= s.current_turn or u.last_flip_turn == s.current_turn: return false
	var b := s.boards[u.owner_id]
	if u not in b.get_attack_units() + b.get_guard_units(): return false
	if resolving and s.effect_chain.is_resolving:
		return s.can_resolve_effect_for(u.owner_id) and not s.effect_chain.current_is_response_action
	return s.response_player < 0 and not s.effect_chain.is_open and not s.effect_chain.is_resolving

static func actions(s: GameState, u: UnitInstance) -> Dictionary:
	if not u or not s.has_priority(u.owner_id): return {}
	if can_flip(s,u):
		return {"翻开埋伏":flip.bind(s,u)}
	if u.card_data.id in ["P3-S28","M13-14"] and _can_cover(s,u):
		return {"起动 · 重新盖放":cover.bind(s,u)}
	return {}

static func flip(s: GameState, u: UnitInstance) -> void:
	if not can_flip(s,u,true): return
	u.last_flip_turn = s.current_turn
	reveal(s,u)

## 战斗、主动与效果翻开共用，不视为再次进场。触发在伤害计算完成后处理。
static func reveal(s: GameState, u: UnitInstance) -> void:
	if not u or not u.face_down or s.is_game_over: return
	var board := s.boards[u.owner_id]
	if u not in board.attack_slots + board.defense_slots: return
	u.face_down = false
	# 三国演义只看翻开的身份，不依赖自身是否有翻开效果、满足法力或已有目标。
	PrintDuel.ExtraRules.on_reveal(s,u)
	if u.card_data.id != "M14-18" and "翻开" in u.card_data.effect_text:
		s.pending_leave_triggers.append({"kind":"flip","owner_id":u.owner_id,"card":u.card_data,"unit":u})

static func _can_cover(s: GameState, u: UnitInstance) -> bool:
	return not u.face_down and not u.effects_suppressed_this_turn and u.last_cover_turn != s.current_turn and u in s.boards[u.owner_id].face_up_units()

static func cover(s: GameState, u: UnitInstance) -> void:
	if not s.can_resolve_effect_for(u.owner_id) or not _can_cover(s,u) or u.card_data.id not in ["P3-S28","M13-14"]: return
	u.last_cover_turn = s.current_turn
	_reset_and_cover(s,u)

static func _reset_and_cover(s: GameState, u: UnitInstance) -> void:
	var p := u.owner_id
	s.clear_attached_enchantments(u)
	for side in 2:
		var board := s.boards[side]
		for slot: int in board.shield_targets.keys():
			if board.shield_targets[slot] == u: s.send_magic_to_grave(side,board.remove_magic(slot))
	for arm: Dictionary in u.attached_arms:
		if arm.get("card"): preload("res://core/PrintArms.gd").leave(s,u,arm.card,null,arm.get("owner_id",u.true_owner()),true)
	u.attached_arms.clear()
	u.s12_copied_effects.clear()
	s.exile_on_leave.erase(u)
	s.clear_damage_transfer(u)
	u.suppress_effects_this_turn()
	u.reset_covered_stats()
	u.temporary_element = -1
	u.is_frozen = false
	u.has_stealth = false
	u.cannot_be_moved_by_card_effect_this_turn = false
	u.temporary_enemy_move_protection = false
	u.face_down = true

## 仅在翻开事件中询问。盖放时忽略的颜色不豁免卡文写明的触发门槛。
static func flip_options(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	var opts := {}
	var mana := s.available_mana(p)
	var earth := mana.count(Enums.Element.EARTH)
	var optional := true
	match c.id:
		"P3-S01","P3-S13":
			var color := Enums.Element.FIRE if c.id == "P3-S01" else Enums.Element.WIND
			if s.mana_count(p) >= 4 and s.mana_count(p,color) >= 2:
				opts = _reinforcements(s,p,c,2)
		"P3-S07":
			if s.mana_count(p) >= 4 and mana.count(Enums.Element.WATER) >= 2:
				for vehicle: CardData in s.hand[p]:
					if vehicle.card_type == Enums.CardType.VEHICLE and "三国" in vehicle.subtypes:
						opts.merge(PrintDuel.placement_options(s,p,vehicle,s.hand[p],false,_fleet.bind(s,p)))
		"P3-S08":
			if s.mana_count(p) >= 3 and mana.count(Enums.Element.WATER) >= 2 and not s.deck[1-p].is_empty():
				opts["舍弃对方牌库顶三张 · 每张战魂可造成 5 点火焰伤害"] = _burn_deck.bind(s,p,c)
		"M13-31":
			if not s.hand[1-p].is_empty():
				return {"翻开 · 随机舍弃对方一张手牌":_discard_matching.bind(s,p,c)}
		"P3-S33":
			return {"翻开 · 抽一张牌":s.draw_card.bind(p)}
		"P3-S29":
			if earth >= 1:
				return PrintDuel.damage_options(s,p,6,true,true,true,false,true,event.unit)
		"SP-160":
			if earth >= 2: opts["翻开 · 对手受 3 点伤害，抽一张牌"] = _burn_draw.bind(s,p)
		"SP-139":
			if earth >= 1:
				for side: int in [1-p,p]:
					for dead: CardData in s.graveyard[side]:
						opts["移出%s墓地 · %s" % ["己方" if side == p else "对方",dead.card_name]] = _banish_draw.bind(s,p,side,dead)
		"P3-S05":
			if mana.count(Enums.Element.FIRE) >= 2:
				for spell: CardData in s.graveyard[p]:
					if spell.card_type in MAGIC and "计谋" in spell.subtypes:
						opts["收回 %s · 抽一张牌" % spell.card_name] = _return_draw.bind(s,p,spell)
		"P3-S28":
			if earth >= 2 and s.mana_count(p) >= 4:
				for dead: CardData in s.graveyard[p]:
					if dead.card_type == SPIRIT and dead.attack_power >= 4 and "三国" in dead.subtypes:
						opts.merge(PrintDuel.placement_options(s,p,dead,s.graveyard[p]))
		"P3-S14":
			if s.mana_count(p,Enums.Element.WIND) >= 2 and s.mana_count(p) >= 4:
				for extra: CardData in s.extra_deck[p]:
					if "机械" in extra.subtypes and s.mana_count(p,extra.primary_element) > 0:
						opts.merge(PrintDuel.placement_options(s,p,extra,s.extra_deck[p]))
		"P3-S15":
			for source: Array in [s.hand[p],s.graveyard[p]]:
				var zone := "手牌" if is_same(source,s.hand[p]) else "墓地"
				for spell: CardData in source:
					if spell.card_type not in MAGIC or "结界" not in spell.subtypes: continue
					for target: UnitInstance in s.boards[1-p].face_up_units():
						if not _can_enchant_enemy(s,p,c,spell,target): continue
						var label := "%s %s · 结界于对方%s · 抽二张牌" % [zone,spell.card_name,_unit_label(target)]
						opts[label] = _enchant_enemy.bind(s,p,c,source,spell,target)
		"P3-X06","P3-X07":
			if mana.count(Enums.Element.WATER) >= 2:
				var other := "P3-X07" if c.id == "P3-X06" else "P3-X06"
				opts["检索并盖放同伴"] = _find_partner.bind(s,p,other)
		"P3-X16":
			opts["检视牌库顶十张 · 盖放西游战魂"] = _spider_options.bind(s,p,s.deck[p].slice(0,10))
		"P3-X18":
			opts = _remove_magic_options(s,p,3)
		"P3-X19":
			opts = preload("res://core/WesternForms.gd").jade_choices(s,event.unit)
		"GG2015-05":
			opts = _bounce_options(s,p,2)
		"SP-112":
			for side: int in [1-p,p]:
				var b := s.boards[side]
				var who := "己方" if side == p else "对方"
				for target: UnitInstance in b.face_up_units():
					if target.card_data.card_type != SPIRIT: continue
					if side != p and target.immune_to_opponent_battle_spirit_effects(): continue
					opts["破坏%s%s" % [who,_unit_label(target)]] = s.leave_field.bind(target,s.graveyard[side],null,false,true)
				for slot in b.magic_slots.size():
					var spell: CardData = b.magic_effect_target(slot,c,side != p)
					if spell: opts["破坏%s魔法%d · %s" % [who,slot+1,spell.card_name]] = _destroy_magic.bind(s,side,slot,spell,p,c,b.magic_generation[slot])
		"M14-45":
			if earth >= 2:
				for target: UnitInstance in s.boards[p].face_up_units():
					if target.card_data.has_ambush and target.card_data.id != c.id and "西游" in target.card_data.subtypes:
						opts["盖放后翻开 · " + _unit_label(target)] = _reveal_again.bind(s,target)
		"P3-X17":
			optional = false
			for target: UnitInstance in s.boards[1-p].face_up_units():
				if target.card_data.card_type == SPIRIT and not target.immune_to_opponent_battle_spirit_effects():
					opts["失去效果 · "+_unit_label(target)+" · 治疗 6 点"] = _suppress.bind(s,p,target)
	if optional and not opts.is_empty(): opts["不发动 · 翻开效果"] = _pass
	return opts

static func _pass() -> void:
	pass

static func _unit_label(u: UnitInstance) -> String:
	return "%s%d · %s" % ["攻" if u.current_zone == ATK else "防",u.slot_index+1,u.card_data.card_name]

## 802.8 庞统直接结界，不是从手牌施放魔法。仍须满足基础卡种类、特征与保护。
static func _can_enchant_enemy(s: GameState, p: int, c: CardData, spell: CardData, target: UnitInstance) -> bool:
	var enemy := s.boards[1-p]
	if target not in enemy.face_up_units() or target.card_data.card_type != SPIRIT: return false
	if target.immune_to_opponent_battle_spirit_effects() or not target.allows_effect(p,c): return false
	if not target.allows_enchant(p,spell) or enemy.immune_to_opponent_magic_effects(target,spell): return false
	if spell.is_unique_on_field and preload("res://core/FieldMagic.gd").has_named(s,p,spell.card_name): return false
	for line: String in spell.effect_text.split("\n"):
		if "结界于" not in line: continue
		var clause := line.get_slice("结界于",1).get_slice("。",0)
		if "我方" in clause or "战魂" not in clause: return false
		var traits := CardEffectRuntime._parse_enchant_traits("结界于"+clause)
		return traits.is_empty() or traits.any(func(tag: String) -> bool: return tag in target.card_data.subtypes)
	return false

static func _enchant_enemy(s: GameState, p: int, c: CardData, source: Array, spell: CardData, target: UnitInstance) -> void:
	if spell not in source or not _can_enchant_enemy(s,p,c,spell,target): return
	source.erase(spell)
	target.attached_enchantments.append({"owner_id":p,"card":spell})
	if target.can_receive_stat_modifiers():
		var bonus := CardEffectRuntime._enchant_stat_bonus(spell)
		target.attached_enchantments.back()["applied_bonus"] = bonus
		target.current_ap += bonus.x
		target.current_dp += bonus.y
		target.max_dp += bonus.y
	if target.is_destroyed(): s.leave_field(target,s.graveyard[1-p],null,false,true)
	for i in 2:
		if not s.draw_card(p): break

static func _burn_draw(s: GameState, p: int) -> void:
	s.apply_damage_to_player(1-p,3,false,p)
	s.draw_card(p)

static func _return_draw(s: GameState, p: int, c: CardData) -> void:
	if c not in s.graveyard[p]: return
	s.graveyard[p].erase(c)
	s.hand[p].append(c)
	s.draw_card(p)

static func _banish_draw(s: GameState, p: int, side: int, c: CardData) -> void:
	if s.move_card_to_removed(side,c,"graveyard"): s.draw_card(p)

static func _destroy_magic(s: GameState, side: int, slot: int, c: CardData, actor: int, source: CardData, generation: int) -> void:
	if s.boards[side].magic_generation[slot] != generation: return
	if s.boards[side].magic_effect_target(slot,source,actor != side) == c:
		s.send_magic_to_grave(side,s.boards[side].remove_magic(slot))

static func _reveal_again(s: GameState, target: UnitInstance) -> void:
	if target not in s.boards[target.owner_id].face_up_units(): return
	_reset_and_cover(s,target)
	reveal(s,target)

static func _suppress(s: GameState, p: int, target: UnitInstance) -> void:
	if target not in s.boards[1-p].face_up_units(): return
	target.suppress_effects_this_turn()
	s.player_hp[p] = mini(30,s.player_hp[p]+6)
	s.used["destroy_at_end_%d" % target.get_instance_id()] = true

static func _bounce_options(s: GameState, p: int, left: int) -> Dictionary:
	var opts := {}
	if left <= 0: return opts
	for target: UnitInstance in s.boards[1-p].face_up_units():
		if target.card_data.card_type != SPIRIT or target.immune_to_opponent_battle_spirit_effects(): continue
		opts["移回手牌 · " + _unit_label(target)] = _bounce.bind(s,p,target,left)
	if left < 2 and not opts.is_empty(): opts["停止回手"] = _pass
	return opts

static func _bounce(s: GameState, p: int, target: UnitInstance, left: int) -> Dictionary:
	s.leave_field(target,s.hand[1-p])
	return _bounce_options(s,p,left-1)

static func _remove_magic_options(s: GameState, p: int, left: int) -> Dictionary:
	var opts := {}
	if left <= 0: return opts
	for side: int in [1-p,p]:
		var who := "己方" if side == p else "对方"
		for slot in s.boards[side].magic_slots.size():
			var magic: CardData = s.boards[side].magic_effect_target(slot,null,side != p)
			if magic and magic.card_type in MAGIC:
				opts["移出%s魔法%d · %s" % [who,slot+1,magic.card_name]] = _remove_magic.bind(s,p,side,slot,magic,left)
		for spell: CardData in s.graveyard[side]:
			if spell.card_type in MAGIC:
				opts["移出%s墓地 · %s" % [who,spell.card_name]] = _remove_magic.bind(s,p,side,-1,spell,left)
	if left < 3 and not opts.is_empty(): opts["停止移出"] = _pass
	return opts

static func _remove_magic(s: GameState, p: int, side: int, slot: int, c: CardData, left: int) -> Dictionary:
	if slot < 0:
		if not s.move_card_to_removed(side,c,"graveyard"): return {}
	else:
		if s.boards[side].magic_effect_target(slot,null,side != p) != c: return {}
		s.removed[side].append(s.boards[side].remove_magic(slot))
		s.queue_banish_trigger(side,c,"field")
	s.draw_card(p)
	return _remove_magic_options(s,p,left-1)

static func _find_partner(s: GameState, p: int, other: String) -> Dictionary:
	var opts := {}
	for candidate: CardData in s.deck[p]:
		if candidate.id == other:
			opts.merge(PrintDuel.placement_options(s,p,candidate,s.deck[p],true,_shuffle.bind(s,p)))
			break
	if opts.is_empty(): s.deck[p].shuffle()
	return opts

static func _spider_options(s: GameState, p: int, pool: Array, placed: bool = false) -> Dictionary:
	var opts := {}
	for candidate: CardData in pool:
		if candidate.card_type == SPIRIT and candidate.has_ambush and "西游" in candidate.subtypes:
			opts.merge(PrintDuel.placement_options(s,p,candidate,s.deck[p],true,_next_spider.bind(s,p,pool,candidate)))
	if opts.is_empty(): s.deck[p].shuffle()
	elif placed: opts["结束检视并洗牌"] = _shuffle.bind(s,p)
	return opts

static func _shuffle(s: GameState, p: int) -> void:
	s.deck[p].shuffle()

static func _next_spider(s: GameState, p: int, pool: Array, card: CardData) -> Dictionary:
	pool.erase(card)
	return _spider_options(s,p,pool,true)

## 司马懿、诸葛亮。第二名战魂可省，之后的可选效果另作决定。
static func _reinforcements(s: GameState, p: int, source: CardData, left: int) -> Dictionary:
	var opts := {}
	if left > 0:
		for ally: CardData in s.hand[p]:
			if ally.card_type != SPIRIT or "三国" not in ally.subtypes or s.mana_count(p,ally.primary_element) < 2: continue
			var next := _reinforcements.bind(s,p,source,left-1)
			opts.merge(PrintDuel.placement_options(s,p,ally,s.hand[p],false,next))
	if left == 2: return opts
	if not opts.is_empty():
		opts["结束放置"] = _reinforcements.bind(s,p,source,0)
		return opts
	if source.id == "P3-S01":
		opts["移出对方场上魔法和墓地战魂"] = _banish_opposing_cards.bind(s,1-p)
	else:
		opts["破坏对方场上所有战魂"] = _destroy_spirits.bind(s,p,source)
	opts["不发动后续效果"] = _pass
	return opts

static func _banish_opposing_cards(s: GameState, side: int) -> void:
	var b := s.boards[side]
	for slot in b.magic_slots.size():
		var spell: CardData = b.magic_effect_target(slot,null,true)
		if spell and spell.card_type in MAGIC:
			s.removed[side].append(b.remove_magic(slot))
			s.queue_banish_trigger(side,spell,"field")
	for dead: CardData in s.graveyard[side].duplicate():
		if dead.card_type == SPIRIT: s.move_card_to_removed(side,dead,"graveyard")

static func _destroy_spirits(s: GameState, p: int, source: CardData) -> void:
	for enemy: UnitInstance in s.boards[1-p].face_up_units():
		if enemy.card_data.card_type != SPIRIT or not enemy.allows_effect(p,source): continue
		if not enemy.immune_to_opponent_battle_spirit_effects(): s.leave_field(enemy,s.graveyard[1-p],null,false,true)

## 周瑜。检视范围固定，取出第一张之后不能将第十一张补入候选。
static func _fleet(s: GameState, p: int) -> Dictionary:
	return _fleet_targets(s,p,s.deck[p].slice(0,10),2)

static func _fleet_targets(s: GameState, p: int, pool: Array, left: int) -> Dictionary:
	var out := {}
	if left > 0:
		for card: CardData in pool:
			if card.card_type != SPIRIT or "武将" not in card.subtypes or s.mana_count(p,card.primary_element) < 2: continue
			var next := _fleet_next.bind(s,p,pool,left,card)
			out.merge(PrintDuel.placement_options(s,p,card,s.deck[p],false,next))
			for host: UnitInstance in s.boards[p].face_up_units():
				if host.card_data.card_type != Enums.CardType.VEHICLE or not PrintDuel.Stones._can_board(host,card): continue
				out["%s 搭载至%s" % [card.card_name,_unit_label(host)]] = _fleet_board.bind(s,p,card,host,next)
	if out.is_empty(): s.deck[p].shuffle()
	elif left < 2: out["结束检视并洗牌"] = _shuffle.bind(s,p)
	return out

static func _fleet_board(s: GameState, p: int, card: CardData, host: UnitInstance, after: Callable) -> Dictionary:
	if card not in s.deck[p] or host not in s.boards[p].face_up_units() or not PrintDuel.Stones._can_board(host,card): return {}
	if not preload("res://core/VehicleGroups.gd").attach(s,host,card): return {}
	s.deck[p].erase(card)
	return PrintDuel.resolve(after)

static func _fleet_next(s: GameState, p: int, pool: Array, left: int, card: CardData) -> Dictionary:
	pool.erase(card)
	return _fleet_targets(s,p,pool,left-1)

static func _burn_deck(s: GameState, p: int, source: CardData) -> Dictionary:
	var hits := 0
	for i in mini(3,s.deck[1-p].size()):
		var card: CardData = s.deck[1-p][0]
		if card.card_type == SPIRIT: hits += 1
		s.discard_card(1-p,card,"deck")
	return _burn_targets(s,p,source,hits)

static func _burn_targets(s: GameState, p: int, source: CardData, hits: int) -> Dictionary:
	var out := {}
	if hits <= 0: return out
	var board := s.boards[1-p]
	for target: UnitInstance in board.face_up_units():
		if not target.allows_effect(p,source) or target.immune_to_opponent_battle_spirit_effects() or board.prevents_special_damage(target): continue
		out["造成 5 点火焰伤害 · " + _unit_label(target)] = _burn_unit.bind(s,p,source,target,hits)
	if not out.is_empty(): out["不再造成伤害"] = _pass
	return out

static func _burn_unit(s: GameState, p: int, source: CardData, target: UnitInstance, hits: int) -> Dictionary:
	if target not in s.boards[1-p].face_up_units(): return {}
	PrintDuel._hit(s,target,5,false)
	return _burn_targets(s,p,source,hits-1)

static func _discard_matching(s: GameState, p: int, source: CardData) -> Dictionary:
	var side := 1-p
	var out := {}
	if s.hand[side].is_empty(): return out
	var lost: CardData = s.hand[side].pick_random()
	if not s.discard_card(side,lost): return out
	var b := s.boards[side]
	for u: UnitInstance in b.face_up_units():
		if u.card_data.card_type != lost.card_type or not u.allows_effect(p,source) or u.immune_to_opponent_battle_spirit_effects(): continue
		out["破坏 · "+_unit_label(u)] = s.leave_field.bind(u,s.graveyard[side],null,false,true)
	if lost.card_type in MAGIC:
		for i in b.magic_slots.size():
			var spell: CardData = b.magic_effect_target(i,source,true)
			if spell and spell.card_type in MAGIC and not spell.is_sanctuary:
				out["破坏对方魔法%d · %s" % [i+1,spell.card_name]] = _destroy_magic.bind(s,side,i,spell,p,source,b.magic_generation[i])
	elif b.formation_slot and b.formation_slot.card_type == lost.card_type and preload("res://core/Formations.gd").allows_destruction(s,side,1-side):
		out["破坏对方阵型 · "+b.formation_slot.card_name] = _destroy_formation.bind(s,side,b.formation_generation)
	return out

static func _destroy_formation(s: GameState, p: int, generation: int) -> void:
	if s.boards[p].formation_generation == generation:
		preload("res://core/Formations.gd").move_by_effect(s,p,1-p,true)
