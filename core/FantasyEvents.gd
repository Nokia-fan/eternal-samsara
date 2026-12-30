extends RefCounted

## 进出战区的任意效果沿用对局的事件队列。强制回合结束效果在轮换和清理之前处理。
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const WATER := Enums.Element.WATER
const WIND := Enums.Element.WIND
const LIGHT := Enums.Element.LIGHT
const DARK := Enums.Element.DARK
const EARTH := Enums.Element.EARTH
const FIRE := Enums.Element.FIRE
const SUPPORT := {
	"M8-58":"暗2无1 · 回合开始时可放置墓地的达芬奇，或结界于己方载具",
	"M13-04":"火2 · 从手牌替换己方幻典战灵，破坏时可移出以放置魔王杜甫并抽1张",
	"M13-06":"火2无1 · 己方幻典战灵被对方破坏时可从手牌进场并抽2张，不能被效果移动",
	"M8-21":"水1 · 己方战魂离场时可移出自身，换入额外卡组的佘太君",
	"M8-23":"伤害不可防止 · 水2，破坏战魂时可按其合计费用伤害对方玩家",
	"M10-18":"风2无2 · 赵云离场换入，送墓可回收武将或龙再出场",
	"M10-20":"风2无1 · 黛玉离场换入，限制对方战魂触发",
	"M11-51":"暗2 · 己方回合结束时随机移出对方手牌至六张",
	"G2-132":"光2 · 每回合结束时对方玩家受2点伤害，阻止对方因魔法治疗",
}

static func triggers_blocked(s: GameState, u: UnitInstance) -> bool:
	if u.effects_suppressed_this_turn or preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u): return true
	if u.card_data.card_type != SPIRIT or u.immune_to_card_effects(): return false
	for other: UnitInstance in s.boards[1-u.owner_id].face_up_units():
		if other.has_skill("M10-20") and u.allows_effect(other.owner_id,other.card_data,false,"automatic"):
			return true
	return false

static func protects_player_and_deck(s: GameState, p: int, source: CardData) -> bool:
	if s.player_immune_to(p,1-p): return true
	if not source or source.primary_element not in [WATER,WIND,EARTH]: return false
	for stone: CardData in s.stones[p]:
		if stone.id == "M11-30": return true
	for unit: UnitInstance in s.boards[p].face_up_units():
		if unit.card_data.id == "M11-30" and not unit.effects_suppressed_this_turn: return true
	return false

static func prevents_magic_healing(s: GameState, p: int) -> bool:
	for unit: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[1-p]):
		if unit.card_data.id == "G2-132" and not unit.effects_suppressed_this_turn: return true
	return false

static func end_turn(s: GameState) -> void:
	for p: int in [s.active_player_id,1-s.active_player_id]:
		preload("res://core/ExtraMagic.gd").end_turn(s,p)
		preload("res://core/P3EnchantLimits.gd").queue_end(s,p)
		var board := s.boards[p]
		for slot in range(board.magic_slots.size()-1,-1,-1):
			var spell: CardData = board.magic_slots[slot]
			if spell and spell.id == "M9-71": s.removed[p].append(board.remove_magic(slot))
			if spell and p == s.active_player_id and spell.id == "M4-76" and preload("res://core/EarlyRules.gd").magic_active(s,spell):
				s.queue_card_event(p,spell,_healing_rune)
		for u: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
			if s.is_game_over: return
			if u.card_data.id == "M12-32" and not triggers_blocked(s,u):
				_event(s,p,u.card_data,"verdandi",u)
			if u.card_data.id not in ["G2-132","M11-51"] or triggers_blocked(s,u): continue
			if u.card_data.id == "G2-132":
				if preload("res://core/M23Effects.gd").meets(s,p,{LIGHT:2}):
					var amount := 3 if preload("res://core/G2Seals.gd").grave_active(s,p,"G2-225") else 2
					DamageResolver.from_unit_to_player(s,1-p,amount,u)
			elif p == s.active_player_id and s.available_mana(p).count(DARK) >= 2:
				var hand := s.hand[1-p]
				while hand.size() > 6:
					if not s.move_card_to_removed(1-p,hand.pick_random(),"hand"): break

static func _event(s: GameState, p: int, card: CardData, action: String, unit: UnitInstance = null, amount: int = 0) -> void:
	s.pending_leave_triggers.append({"kind":"fantasy","owner_id":p,"card":card,"action":action,"unit":unit,"amount":amount})

static func _extra(s: GameState, p: int, id: String) -> CardData:
	for c: CardData in s.extra_deck[p]:
		if c.id == id: return c
	return null

static func _she(s: GameState,p: int) -> CardData:
	for c: CardData in s.extra_deck[p]:
		if c.card_type == SPIRIT and "佘太君" in c.card_name: return c
	return null

## 按离场前身份判定。放置时再次检查该副本、战位与场上唯一。
static func on_entry(s: GameState,u: UnitInstance) -> void:
	if not u.face_down: preload("res://core/JourneyCharacters.gd").entered(s,u.owner_id,u.card_data)
	var c := u.card_data
	if c.card_type != SPIRIT or (c.total_cost < 7 and c.defense_power != 7): return
	var p := 1-u.owner_id
	if s.available_mana(p).count(EARTH) < 2: return
	for card: CardData in s.hand[p]:
		if card.id == "M9-26" and s.boards[p].allows_unit(card):
			_event(s,p,card,"charles")
			break

static func on_leave(s: GameState, u: UnitInstance, source: UnitInstance, to_grave: bool, destroyed: bool, effect_owner: int = -1) -> void:
	if s.is_game_over: return
	var p := u.owner_id
	var c := u.card_data
	if destroyed and source and not source.effects_suppressed_this_turn:
		var actor := source.owner_id
		if source.card_data.id == "M8-23" and c.card_type == SPIRIT and s.available_mana(actor).count(WATER) >= 2 and not triggers_blocked(s,source):
			if c.total_cost > 0 and not c.variable_cost and not protects_player_and_deck(s,1-actor,source.card_data):
				_event(s,actor,source.card_data,"cost_damage",source,c.total_cost)
		if "爱丽丝" in source.card_data.card_name and s.available_mana(actor).count(EARTH) >= 2 and s.mana_count(actor) >= 4:
			var queen := _extra(s,actor,"M11-29")
			if queen: _event(s,actor,queen,"replace",source)
		if "大灰狼" in source.card_data.card_name and s.available_mana(actor).count(FIRE) >= 2 and s.mana_count(actor) >= 4:
			var wolf := _extra(s,actor,"6TH-02")
			if wolf: _event(s,actor,wolf,"replace",source)
	var controller := effect_owner if effect_owner >= 0 else (source.owner_id if source else s.current_effect_controller)
	var opposing := controller == 1-p
	var origin := source.card_data if source else s.current_effect_card
	if destroyed and opposing and s.available_mana(p).count(FIRE) >= 2 and s.boards[p].has_unit_named("死国女王—海拉"):
		var dragon := _extra(s,p,"M13-03")
		if dragon: _event(s,p,dragon,"dragon")
	if c.id == "M12-28" and destroyed and opposing and to_grave and s.available_mana(p).count(EARTH) >= 2 and s.mana_count(p) >= 3 and not triggers_blocked(s,u):
		_event(s,p,c,"horse")
	if c.id == "6TH-01" and to_grave and s.available_mana(p).count(FIRE) >= 2 and not triggers_blocked(s,u):
		_event(s,p,c,"wolf")
	if destroyed and opposing and "幻典战灵" in c.subtypes and s.available_mana(p).count(FIRE) >= 2 and s.mana_count(p) >= 3:
		for captain: CardData in s.hand[p]:
			if captain.id == "M13-06":
				_event(s,p,captain,"captain")
				break
	if c.card_type != SPIRIT: return
	if destroyed and opposing and origin and origin.primary_element in [FIRE,DARK] and not s.hand[1-p].is_empty():
		for caesar: UnitInstance in s.boards[p].face_up_units():
			if caesar.card_data.id == "SP-54" and not triggers_blocked(s,caesar):
				_event(s,p,caesar.card_data,"discard")
	if destroyed and c.id == "M13-04" and to_grave and s.available_mana(p).count(FIRE) >= 2 and _extra(s,p,"M13-05") and not triggers_blocked(s,u):
		_event(s,p,c,"poet")
	if s.available_mana(p).has(WATER) and _she(s,p):
		for ally: UnitInstance in s.boards[p].face_up_units():
			if ally.card_data.id == "M8-21" and not triggers_blocked(s,ally):
				_event(s,p,ally.card_data,"replace",ally)
	if c.id == "M10-18" and to_grave:
		_event(s,p,c,"revive")
	if c.is_extra_deck or s.extra_deck[p].is_empty(): return
	# 禁止利用己方祭品或替换费用触发。没有可辨别来源的非战斗移动不猜测归属。
	if not opposing: return
	var id := ""
	if c.id == "M8-20": id = "M9-14"
	elif "悟空" in c.card_name and c.total_cost >= 6 and s.available_mana(p).count(FIRE) >= 2 and s.mana_count(p) >= 4: id = "M10-02"
	elif s.mana_count(p,WIND) >= 2:
		if "赵云" in c.card_name and s.mana_count(p) >= 4: id = "M10-18"
		elif "黛玉" in c.card_name and s.mana_count(p) >= 3: id = "M10-20"
	if id.is_empty(): return
	var extra := _extra(s,p,id)
	if extra: _event(s,p,extra,"extra")

static func choices(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	var opts := {}
	match event.action:
		"verdandi":
			if event.unit in s.boards[p].face_up_units():
				opts["现在女神移回手牌"] = s.leave_field.bind(event.unit,s.hand[p])
		"wolf":
			opts = preload("res://core/FantasyEntry.gd")._magic_choices(s,p,true)
		"dragon":
			opts = PrintDuel.placement_options(s,p,c,s.extra_deck[p],false,_undead.bind(s,p))
		"charles":
			opts = PrintDuel.placement_options(s,p,c,s.hand[p])
		"horse":
			var mount := _extra(s,p,"M12-29")
			if c not in s.graveyard[p] or not s.can_exile_grave(p) or PrintDuel.placement_options(s,p,mount,s.extra_deck[p]).is_empty(): return {}
			for target: UnitInstance in s.boards[1-p].face_up_units():
				if target.card_data.card_type != SPIRIT or not target.allows_effect(p,c) or s.blocks_effect_move(target,p,c): continue
				var zone := "攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
				opts["移出自身和%s%d %s · 放置狮子骢" % [zone,target.slot_index+1,target.card_data.card_name]] = _horse.bind(s,p,c,target,mount)
		"captain":
			opts = PrintDuel.placement_options(s,p,c,s.hand[p],false,_draw.bind(s,p,2))
		"discard":
			if not s.hand[1-p].is_empty(): opts["随机舍弃对方1张手牌"] = _discard.bind(s,1-p)
		"poet":
			var king := _extra(s,p,"M13-05")
			if c in s.graveyard[p] and s.can_exile_grave(p) and not PrintDuel.placement_options(s,p,king,s.extra_deck[p]).is_empty():
				opts["移出杜甫 · 放置魔王杜甫并抽1张"] = _poet.bind(s,p,c,king)
		"extra":
			opts = PrintDuel.placement_options(s,p,c,s.extra_deck[p])
		"replace":
			var u: UnitInstance = event.unit
			if u not in s.boards[p].face_up_units(): return {}
			var incoming := _she(s,p) if c.id == "M8-21" else c
			if not incoming or incoming not in s.extra_deck[p]: return {}
			opts["移出%s · 放置%s" % [u.card_data.card_name,incoming.card_name]] = _replace.bind(s,p,u,incoming)
		"cost_damage":
			opts["对方玩家受到 %d 点物理伤害" % event.amount] = _cost_damage.bind(s,event.unit,event.amount)
		"revive":
			if PrintDuel.placement_options(s,p,c,s.graveyard[p]).is_empty(): return {}
			for other: CardData in s.graveyard[p]:
				if other.card_type != SPIRIT or not ("龙" in other.subtypes or "武将" in other.subtypes): continue
				if c == other and s.graveyard[p].count(c) < 2: continue
				opts["将%s（%s）移回卡组底并放置赵云" % [other.card_name,other.id]] = _revive.bind(s,p,c,other)
	if not opts.is_empty(): opts["不发动 · "+c.card_name] = func() -> void: pass
	return opts

static func _cost_damage(s: GameState, unit: UnitInstance, amount: int) -> void:
	if protects_player_and_deck(s,1-unit.owner_id,unit.card_data): return
	s.apply_damage_to_player(1-unit.owner_id,amount,true,unit.owner_id)

static func _replace(s: GameState, p: int, unit: UnitInstance, incoming: CardData) -> Dictionary:
	if incoming not in s.extra_deck[p] or unit not in s.boards[p].face_up_units(): return {}
	if not s.leave_field(unit,s.removed[p]): return {}
	return PrintDuel.placement_options(s,p,incoming,s.extra_deck[p])

static func _revive(s: GameState, p: int, card: CardData, other: CardData) -> Dictionary:
	if other not in s.graveyard[p] or card not in s.graveyard[p]: return {}
	if other == card and s.graveyard[p].count(card) < 2: return {}
	if PrintDuel.placement_options(s,p,card,s.graveyard[p]).is_empty(): return {}
	s.graveyard[p].erase(other)
	s.deck[p].append(other)
	return PrintDuel.placement_options(s,p,card,s.graveyard[p])

static func _discard(s: GameState,p: int) -> void:
	if s.hand[p].is_empty(): return
	var card: CardData = s.hand[p].pick_random()
	s.hand[p].erase(card)
	s.outside_to_grave(p,card)

static func _draw(s: GameState, p: int, count: int) -> void:
	for i in count:
		if not s.draw_card(p): break

static func _poet(s: GameState, p: int, c: CardData, king: CardData) -> Dictionary:
	var choices := PrintDuel.placement_options(s,p,king,s.extra_deck[p],false,_draw.bind(s,p,1))
	if choices.is_empty() or not s.move_card_to_removed(p,c,"graveyard"): return {}
	return choices

static func poet_options(s: GameState, p: int, c: CardData) -> Dictionary:
	if not s.has_priority(p) or c not in s.hand[p] or s.available_mana(p).count(FIRE) < 2: return {}
	var opts := {}
	for u: UnitInstance in s.boards[p].face_up_units():
		if not _can_replace(s,p,c,u): continue
		var label := "替换 · %s%d %s" % ["攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",u.slot_index+1,u.card_data.card_name]
		opts[label] = preload("res://core/StoneRules.gd").Command.new(_swap_poet.bind(s,p,c,u)).as_callable()
	return opts

static func _can_replace(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	var b := s.boards[p]
	if u not in b.face_up_units() or u.card_data.card_type != SPIRIT or "幻典战灵" not in u.card_data.subtypes: return false
	if not b.allows_unit(c) or u.card_data.card_name == c.card_name or u.blocks_effect_move() or not u.allows_effect(p,c): return false
	for slot: int in b.shield_targets:
		if b.shield_targets[slot] == u and b.magic_slots[slot].id == "M4-97": return false
	return true

static func _swap_poet(s: GameState,p: int,c: CardData,u: UnitInstance) -> void:
	if not s.has_priority(p) or c not in s.hand[p] or s.available_mana(p).count(FIRE) < 2 or not _can_replace(s,p,c,u): return
	var old := u.card_data
	s.hand[p].erase(c)
	if old.is_extra_deck:
		s.removed[p].append(old)
		s.queue_banish_trigger(p,old,"field")
	else:
		s.hand[p].append(old)
	preload("res://core/PrintStones.gd").replace_print(s,u,c)
	if u.is_destroyed(): s.leave_field(u,s.graveyard[p])

static func _horse(s: GameState,p: int,c: CardData,target: UnitInstance,mount: CardData) -> Dictionary:
	if target not in s.boards[1-p].face_up_units() or not target.allows_effect(p,c) or s.blocks_effect_move(target,p,c): return {}
	var choices := PrintDuel.placement_options(s,p,mount,s.extra_deck[p])
	if choices.is_empty() or not s.move_card_to_removed(p,c,"graveyard"): return {}
	if not s.leave_field(target,s.removed[1-p]): return {}
	return choices

static func _undead(s: GameState,p: int) -> Dictionary:
	var options := {}
	for c: CardData in s.extra_deck[p]:
		if c.card_type == SPIRIT and "亡灵" in c.subtypes:
			options["舍弃额外 · "+c.card_name] = _drop.bind(s,p,s.extra_deck[p],c)
	if not options.is_empty(): options["不舍弃"] = func() -> void: pass
	return options

static func _famine(s: GameState,p: int) -> Dictionary:
	var options := {}
	if s.hand[p].size() <= 4: return {}
	for i in s.hand[p].size():
		var c: CardData = s.hand[p][i]
		options["舍弃 · 手牌%d · %s（%s）" % [i+1,c.card_name,c.id]] = _famine_drop.bind(s,p,c,i)
	return options

static func _famine_drop(s: GameState,p: int,c: CardData,i: int) -> Dictionary:
	if s.hand[p].size() <= 4 or not s.discard_card(p,c,"hand",i): return {}
	return _famine(s,p)

static func _drop(s: GameState,p: int,zone: Array,c: CardData) -> Dictionary:
	if c not in zone: return {}
	zone.erase(c)
	s.outside_to_grave(p,c)
	return {}

static func _healing_rune(s: GameState,event: Dictionary) -> Dictionary:
	return {"痊愈符文 · 治疗我方玩家4点伤害":s.heal_by_magic.bind(event.owner_id,4)}
