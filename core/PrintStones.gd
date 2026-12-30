extends RefCounted

## 206.6、209.3、918。实体牌提供带「起动 灵石」或明确写有法力石状态有效的效果。
## 选择项持有实卡进区编号。连锁中更靠前的法力石离场时，槽位会变化。
const StoneAction = preload("res://core/StoneAction.gd")
const Attachments = preload("res://core/StoneAttachments.gd")
const Legacy = preload("res://core/LegacyStoneActions.gd")
const Rules = preload("res://core/StoneRules.gd")
const Sand := preload("res://core/M1Earth.gd")
const Units := preload("res://core/M1Units.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE
const FieldMagic := preload("res://core/FieldMagic.gd")
const MAGIC := [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]
const WATER := Enums.Element.WATER
const EARTH := Enums.Element.EARTH
const LIGHT := Enums.Element.LIGHT
const WIND := Enums.Element.WIND
const FIRE := Enums.Element.FIRE
const MOVE_TO_FIELD := ["M1-41","G2-86","M1-42","G2-85","M4-39","P2-52","M6-37","M3-112","M4-41","M5-68"]
const REPLACE_STONE := ["M1-127","G2-202","GG2014-07","GG2014-07v2"]
const SWAP := ["M3-54","G2-92","M10-35","M8-36"]

static func _key(p: int, serial: int, c: CardData) -> String:
	if c.id in ["SP-111","M9-18","5TH-02"]: return "stone_%d_%s" % [p,c.id]
	return "stone_%d_%d" % [p,serial]

static func _count_trait(cards: Array, tag: String) -> int:
	var count := 0
	for card: CardData in cards:
		if tag in card.subtypes: count += 1
	return count

static func _available(s: GameState, p: int, i: int) -> bool:
	return s.print_mode and s.has_priority(p) and i >= 0 and i < s.stones[p].size() and i < s.mana_zone[p].size()

static func has_activation(c: CardData) -> bool:
	if c.id in Legacy.IDS: return true
	for line: String in c.effect_text.split("\n"):
		if line.begins_with("起动") and "灵石" in line: return true
	return false

static func actions(s: GameState, p: int, i: int) -> Dictionary:
	if not _available(s,p,i): return {}
	var c: CardData = s.stones[p][i]
	if not c: return {}
	var serial := s.stone_id(p,i)
	var key := _key(p,serial,c)
	var options := {}
	if Rules.supported(c):
		options = Rules.choices(s,p,serial,c)
	if c.id in Legacy.IDS:
		if not s.used.has(key):
			_append_actions(options,s,p,serial,c,key,Legacy.choices(s,p,serial,c))
		if c.id == "FH-114" and not s.used.has(key+"_battle"):
			_append_actions(options,s,p,serial,c,key+"_battle",Legacy.battle_choices(s,p,serial,c))
	if not s.used.has(key) and "灵石" in c.effect_text:
		if c.id == "S9-84":
			options = _roar_targets(s,p,serial,c,[])
		else:
			_append_actions(options,s,p,serial,c,key,_actions(s,p,serial,c))
	if c.id in ["M8-40","M9-18"]:
		# 实验体的移动为同效果共一次，自身修正为每张牌独立一次。
		var self_key := "stone_self_%d" % serial
		if not s.used.has(self_key):
			var choices := {}
			for cost: CardData in s.hand_for_stone(p):
				if c.id == "M8-40" and (cost.card_type != SPIRIT or "星武装机" not in cost.subtypes): continue
				var grant := "+5/+5，免疫对方效果" if c.id == "M8-40" else "+0/+6"
				choices["%s 回卡组底 · 此卡本回合%s" % [cost.card_name,grant]] = _self_boost.bind(s,p,serial,c,cost)
			_append_actions(options,s,p,serial,c,self_key,choices)
	var b := s.boards[p]
	if serial in b.shield_stones.values() and s.mana_count(p) >= 6 and b.allows_unit(c):
		var slot := b.shield_stones.find_key(serial) as int
		var heart: CardData = b.magic_slots[slot]
		var heart_key := "heart_%d_%d" % [p,serial]
		if not s.used.has(heart_key):
			var moves := {}
			for z: Enums.ZoneType in [ATK,DEF]:
				for pos in 3:
					if b.is_slot_empty(z,pos):
						var label := "传承之心 · 移到%s区%d" % ["攻击" if z == ATK else "防守",pos+1]
						moves[label] = _move.bind(s,p,serial,c,z,pos,heart)
			_append_actions(options,s,p,serial,c,heart_key,moves)
	return options

static func _append_actions(out: Dictionary, s: GameState, p: int, serial: int, card: CardData, key: String, choices: Dictionary) -> void:
	for label: String in choices:
		if EffectChain.awaiting_targets(choices[label]):
			out[label] = choices[label]
			continue
		var command := StoneAction.new(s,p,serial,card,key,choices[label])
		if card.id == "ST3-07": command.pay_cost = _destroy.bind(s,p,serial)
		out[label] = command.as_callable()

static func hint(s: GameState, p: int, i: int) -> String:
	if i < 0 or i >= s.stones[p].size(): return ""
	var c: CardData = s.stones[p][i]
	if not _available(s,p,i): return "当前没有起动优先权。"
	if s.used.has("stone_self_%d" % s.stone_id(p,i)): return "本回合已起动自身修正。"
	if s.used.has(_key(p,s.stone_id(p,i),c)): return "本回合已起动。"
	if c.id in ["M1-41","G2-86"]: return "需要墓地至少 2 张「甲系」卡、一个空战区格和场上的战魂目标。"
	if c.id in ["M1-42","G2-85"]: return "需要墓地至少 3 张「沙怒」卡和一个空战区格。"
	if c.id == "P1-26": return "需要墓地有一张「三国」载具。"
	if c.id == "P3-S34": return "需要己方战区有一张「策士」战魂。"
	if c.id == "P2-48": return "需要 2 点光法力和一张可展示的「军团」战魂手牌。"
	if c.id == "M5-68": return "需要 2 点暗法力、合计 5 点、己方有「妖精」战魂及一个空战位。"
	if c.id == "S9-84": return "需要己方场上有「角斗士」战魂及可回手的战魂。"
	if c.id == "KS-19": return "需要 2 点水法力及己方攻击区载具。"
	if c.id == "FH-60": return "只能对正在攻击的战魂起动。"
	if Rules.supported(c): return Rules.hint(s,p,c)
	if has_activation(c): return "暂无可起动选项，请核对卡文条件与目标。"
	if not preload("res://core/PrintStoneEntry.gd").entry_line(c,true).is_empty():
		return "进场时触发，不能在法力区重复起动。"
	return "这张牌没有可手动起动的灵石效果。"

static func _actions(s: GameState, p: int, serial: int, c: CardData) -> Dictionary:
	var out := {}
	var m := s.available_mana(p)
	var b := s.boards[p]
	if c.id in MOVE_TO_FIELD:
		if not _move_ready(s,p,c): return {}
		var sand := Units.key(c) in ["M1-41","M1-42"]
		if c.id == "M3-112" and _pull_targets(s,p,[]).is_empty(): return {}
		if sand and Units.key(c) == "M1-41" and _sand_candidates(s,p,c).is_empty(): return {}
		for z: Enums.ZoneType in [ATK,DEF]:
			if c.id == "M4-41" and z != DEF: continue
			for slot in 3:
				if b.is_slot_empty(z,slot):
					var label := "%s区  %d" % ["攻击" if z == ATK else "防守",slot+1]
					if sand: out[label] = EffectChain.preselect(_sand_targets.bind(s,p,serial,c,z,slot,label))
					elif c.id == "M3-112":
						out[label] = EffectChain.preselect(_pull.bind(s,p,serial,c,z,slot,[]))
					else: out[label] = _move.bind(s,p,serial,c,z,slot)
	elif c.id in REPLACE_STONE:
		if m.count(EARTH) >= 2 and PrintDuel.M1Spells.Field.can_search(s,p):
			out["破坏此石 · 检索战魂或载具放进法力区"] = _replace.bind(s,p,serial)
	elif c.id in SWAP:
		var carriage := c.id == "M10-35"
		if c.id == "M8-36":
			if s.mana_count(p,WIND) < 2: return {}
		elif s.mana_count(p,WIND if carriage else EARTH) < 2 or s.mana_count(p) < (4 if carriage else 3): return {}
		for u: UnitInstance in b.face_up_units():
			if not _can_swap(b,p,c,u): continue
			out["替换 · " + _label(p,u)] = _swap.bind(s,p,serial,c,u)
	else:
		match c.id:
			"M5-41":
				out["破坏此石 · 己方童话战魂本回合获得飞翔"] = _beans.bind(s,p,serial)
			"M9-16","M9-21","S8-07","S8-73","S8-73v1":
				return Attachments.choices(s,p,serial,c)
			"M7-21","GT-59","M8-35","P2-72":
				if c.id in ["M7-21","GT-59"] and (m.count(EARTH) < 2 or s.mana_count(p) < 3): return {}
				if c.id == "M8-35" and s.mana_count(p,WIND) < 2: return {}
				for side: int in [p,1-p]:
					for target: UnitInstance in s.boards[side].face_up_units():
						var bonus := _grant_label(c,p,target)
						if not bonus.is_empty():
							out[_label(p,target)+" · "+bonus] = _grant.bind(s,p,c,target)
			"S12-A04":
				if s.mana_count(p) >= 4 and not s.deck[p].is_empty():
					out["移出牌库顶 1 张 · 若为魔法，大力神本回合变为 12/12"] = _lion.bind(s,p)
			"M6-16":
				if _count_trait(s.stones[p],"遗迹兽") < 3: return {}
				for z: Enums.ZoneType in [ATK,DEF]:
					for slot in 3:
						if b.is_slot_empty(z,slot):
							out["放置碎片 1/2 · %s区%d" % ["攻击" if z == ATK else "防守",slot+1]] = _fragment.bind(s,p,z,slot)
			"P2-48":
				if m.count(LIGHT) >= 2 and not _army_options(s,p).is_empty():
					out["展示一张军团战魂回卡组底，抽一张牌并保护手牌"] = _army_options.bind(s,p)
			"M7-32":
				if m.count(LIGHT) < 2: return {}
				for cost: CardData in s.hand_for_stone(p):
					if cost.card_type == SPIRIT and "睡美人" in cost.card_name:
						out["舍弃 %s · 展示牌库顶 8 张" % cost.card_name] = _fairy_tale.bind(s,p,c,cost)
			"M14-35":
				return _star_options(s,p,false)
			"P2-03":
				if s.player_hp[p] <= 15 and (b.attack_slots.has(null) or b.defense_slots.has(null)):
					out["破坏己方全部法力石 · 检索齐天大圣，补充 5 张法力石"] = _monkey.bind(s,p)
			"5TH-02":
				for slot in b.magic_slots.size():
					var magic: CardData = b.magic_slots[slot]
					if magic and magic.card_type in MAGIC and magic.dedicated_target_name == "天机":
						out["破坏己方魔法%d · %s" % [slot+1,magic.card_name]] = _last_stand.bind(s,p,slot,magic)
			"P1-26","M4-70":
				var sun := c.id == "P1-26"
				if not sun and (m.count(FIRE) < 2 or PrintDuel.damage_options(s,p,3,false,true,false).is_empty()): return {}
				for dead: CardData in s.graveyard[p]:
					if dead.card_type != (VEHICLE if sun else SPIRIT): continue
					if ("三国" if sun else "妖精") not in dead.subtypes: continue
					out["%s 回卡组底 · %s" % [dead.card_name,"抽一张牌" if sun else "对敌方战魂造成 3 点伤害"]] = _bottom.bind(s,p,dead,sun)
			"P3-S34","M9-15":
				var strategist := c.id == "P3-S34"
				if not strategist and m.count(WATER) < 2: return {}
				for u: UnitInstance in b.face_up_units():
					if u.card_data.card_type != SPIRIT: continue
					if ("策士" if strategist else "遗迹兽") not in u.card_data.subtypes: continue
					if not strategist and u.card_data.total_cost > 5: continue
					out["破坏"+_label(p,u)] = _sacrifice.bind(s,p,u,strategist,c)
			"M4-73":
				if m.count(LIGHT) < 1: return {}
				for side: int in [1-p,p]:
					for u: UnitInstance in s.boards[side].face_up_units():
						if not u.allows_effect(p,c,true) or s.boards[side].prevents_special_damage(u): continue
						out["破坏此石 · %s 受 3 点伤害" % _label(p,u)] = _thunder.bind(s,p,serial,u)
			"M5-42":
				if _count_trait(s.stones[p],"遗迹兽") < 2: return {}
				for side: int in [1-p,p]:
					for u: UnitInstance in s.boards[side].face_up_units():
						if u.card_data.card_type == SPIRIT and u.can_receive_stat_modifiers() and u.allows_effect(p,c,true):
							out[_label(p,u)+" · 本回合 -2/+0"] = PrintDuel._m1_apply_temp_stats.bind(s,u,-2,0)
			"M3-82","G2-189":
				return PrintDuel.M23Spells.Continuous.passengers(s,p,c)
			"P1-27","P1-30":
				if c.id == "P1-27" and (m.count(WATER) < 2 or s.mana_count(p) < 4): return {}
				for host: UnitInstance in b.face_up_units():
					if host.card_data.card_type != VEHICLE: continue
					if _can_board(host,c): out["搭载至"+_label(p,host)] = _board.bind(s,p,serial,c,host)
			"SP-111","GG2015-06":
				if m.count(WATER) < 2 or s.mana_count(p) < 4: return {}
				if c.id == "GG2015-06" and s.mana_count(p,WIND,2) < 2: return {}
				for ally: UnitInstance in b.face_up_units():
					if ally.card_data.card_type != SPIRIT or not ally.can_receive_stat_modifiers() or not ally.allows_effect(p,c,true): continue
					if c.id == "SP-111" and ally.card_data.total_cost >= 5 and "武将" in ally.card_data.subtypes:
						out[_label(p,ally)+" · 本回合 12/12"] = _set_stats.bind(s,ally,12)
					elif c.id == "GG2015-06" and ally.card_data.total_cost <= 3:
						out[_label(p,ally)+" · 10/10、先攻、进击"] = _set_stats.bind(s,ally,10)
			"S12-B04":
				if _buff_options(s,p,2).is_empty(): return {}
				for zone: String in ["hand","graveyard"]:
					for cost: CardData in (s.hand_for_stone(p) if zone == "hand" else s.graveyard[p]):
						if cost.card_type == SPIRIT and "狂战士" in cost.subtypes:
							out["移出%s · %s" % ["手牌" if zone == "hand" else "墓地",cost.card_name]] = _exile_buff.bind(s,p,cost,zone)
			"M9-18":
				for side: int in [1-p,p]:
					for u: UnitInstance in s.boards[side].face_up_units():
						if not u.allows_effect(p,c,true): continue
						if u.card_data.card_type != SPIRIT or u not in s.boards[side].shield_targets.values(): continue
						if side != p and u.cannot_be_moved_by_card_effect_this_turn: continue
						var zone := ATK if u.current_zone == DEF else DEF
						for slot in 3:
							if s.boards[side].is_slot_empty(zone,slot):
								out["%s · 移至%s区%d" % [_label(p,u),"攻击" if zone == ATK else "防守",slot+1]] = s.move_unit.bind(u,zone,slot)
	return out

static func _label(p: int, u: UnitInstance) -> String:
	return "%s%s%d · %s" % ["己方" if p == u.owner_id else "敌方","攻" if u.current_zone == ATK else "防",u.slot_index+1,u.card_data.card_name]

static func _move_ready(s: GameState, p: int, c: CardData) -> bool:
	if not s.boards[p].allows_unit(c): return false
	var m := s.available_mana(p)
	match c.id:
		"M4-41": return _count_trait(s.stones[p],"遗迹兽") >= 2
		"M1-41","G2-86": return _count_trait(s.graveyard[p],"甲系") >= 2
		"M1-42","G2-85": return _count_trait(s.graveyard[p],"沙怒") >= 3
		"M4-39": return m.count(EARTH) >= 2 and s.hand[p].size() <= 1
		"M3-112": return m.count(EARTH) >= 2 and s.mana_count(p) >= 3
		"M5-68": return m.count(Enums.Element.DARK) >= 2 and s.mana_count(p) >= 5 and _has_fairy(s,p)
		"P2-52": return m.count(LIGHT) >= 2 and s.mana_count(p) >= 4 and s.player_hp[p] <= 15
		"M6-37":
			if s.mana_count(p,WIND) < 2 or s.mana_count(p) < 5: return false
			for ally: UnitInstance in s.boards[p].face_up_units():
				if ally.card_data.card_type == SPIRIT and ally.card_data.total_cost >= 5 and "童话" in ally.card_data.subtypes:
					return true
	return false

static func _sand_candidates(s: GameState, p: int, c: CardData) -> Array[UnitInstance]:
	var eligible: Array[UnitInstance] = []
	for side: int in [1-p,p]:
		for target: UnitInstance in Units.all_units(s.boards[side]):
			if Sand.fits(s,p,c,target): eligible.append(target)
	return eligible

## 303.2.b、826.3。选位不支付次数，伤害对象选定后才交出可以入链的灵石命令。
static func _sand_targets(s: GameState, p: int, serial: int, c: CardData, zone: Enums.ZoneType, slot: int, label: String) -> Dictionary:
	if not _available(s,p,s.stone_index(p,serial)) or s.used.has(_key(p,serial,c)): return {}
	if not _move_ready(s,p,c) or not s.boards[p].is_slot_empty(zone,slot): return {}
	var choices := {}
	var big := Units.key(c) == "M1-42"
	for target: UnitInstance in _sand_candidates(s,p,c):
		var title := "%s · %d点物理伤害 · %s" % [_label(p,target),30 if big else 3,label]
		if choices.has(title): title += " · 乘员%d" % choices.size()
		choices[title] = _move.bind(s,p,serial,c,zone,slot,null,target)
	if big: choices["不造成伤害 · "+label] = _move.bind(s,p,serial,c,zone,slot)
	var out := {}
	_append_actions(out,s,p,serial,c,_key(p,serial,c),choices)
	return out

static func _move(s: GameState, p: int, serial: int, c: CardData, zone: Enums.ZoneType, slot: int, heart: CardData = null, victim: UnitInstance = null) -> Dictionary:
	var i := s.stone_index(p,serial)
	if i < 0 or s.stones[p][i] != c or not s.boards[p].allows_unit(c): return {}
	if victim:
		victim = victim.current_target()
		if not Sand.fits(s,p,c,victim): return {}
	if not heart and c.id in ["M5-68","KS-59"] and not _has_fairy(s,p,c.id == "KS-59"): return {}
	var u := s.stone_to_unit(p,serial,zone,slot)
	if not u: return {}
	if heart:
		if heart.id == "M8-99": PrintDuel._put_top_into_mana(s,p)
		return {}
	match c.id:
		"M4-41":
			s.returning_stones.append(u)
		"M1-41","G2-86","M1-42","G2-85":
			return Sand.strike(s,u,victim)
		"M4-39","P2-52":
			if not s.deck[p].is_empty(): s.add_stone(p,s.deck[p].pop_front(),false,false,"deck")
		"M5-68":
			return {"检视牌库 · 舍弃一张战魂":_discard_options.bind(s,p,1), "不检视":_skip}
		"KS-59":
			s.apply_damage_to_player(p,4,false,p)
			if not s.is_game_over: return _discard_options(s,p,2)
	return {}

static func _skip() -> void:
	pass

static func _has_fairy(s: GameState, p: int, allow_rock: bool = false) -> bool:
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.card_type != SPIRIT: continue
		if "妖精" in u.card_data.subtypes or (allow_rock and "岩石" in u.card_data.subtypes): return true
	return false

static func _discard_options(s: GameState, p: int, left: int) -> Dictionary:
	var out := {}
	if left > 0:
		for unit: CardData in s.deck[p]:
			if unit.card_type == SPIRIT:
				out["舍弃战魂 · %s · %s" % [unit.card_name,unit.id]] = _discard_spirit.bind(s,p,unit,left)
	if out.is_empty(): s.deck[p].shuffle()
	return out

static func _discard_spirit(s: GameState, p: int, unit: CardData, left: int) -> Dictionary:
	if not s.discard_card(p,unit,"deck"): return {}
	var more := _discard_options(s,p,left-1)
	if not more.is_empty(): more["结束检视并洗牌"] = s.deck[p].shuffle
	return more

## 手牌是非公开区域，按 303.4 在效果结算时才选择其中的牌。
static func _army_options(s: GameState, p: int) -> Dictionary:
	var out := {}
	for cost: CardData in s.hand_for_stone(p):
		if cost.card_type == SPIRIT and cost.army_limit > 0:
			out["展示并放回卡组底 · " + cost.card_name] = _protect_hand.bind(s,p,cost)
	return out

static func _protect_hand(s: GameState, p: int, cost: CardData) -> void:
	if cost not in s.hand_for_stone(p): return
	s.card_revealed.emit(p,cost)
	s.hand[p].erase(cost)
	s.deck[p].append(cost)
	s.draw_card(p)
	s.used["stone_hand_immunity_%d" % p] = true

## 反抗的怒吼。只展开玩家本次选中的分支，最多 X 个不同的目标，声明前可取消。
static func _roar_targets(s: GameState, p: int, serial: int, c: CardData, selected: Array) -> Dictionary:
	var limit := 0
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.card_type == SPIRIT and "角斗士" in u.card_data.subtypes: limit += 1
	var out := {}
	if limit == 0: return out
	var key := _key(p,serial,c)
	if not selected.is_empty():
		var names := PackedStringArray()
		for target: UnitInstance in selected: names.append(_label(p,target))
		var confirm := StoneAction.new(s,p,serial,c,key,_roar.bind(s,p,serial,selected))
		out["确认回手 · " + "、".join(names)] = confirm.as_callable()
	if selected.size() >= limit: return out
	for side: int in [1-p,p]:
		for target: UnitInstance in s.boards[side].face_up_units():
			if target in selected or target.card_data.card_type != SPIRIT or not target.allows_effect(p,c,true): continue
			var targets := selected + [target]
			var command := StoneAction.new(s,p,serial,c,key,_roar.bind(s,p,serial,targets))
			if limit > 1: command.extend_targets = _roar_targets.bind(s,p,serial,c,targets)
			out["破坏此石 · 回手 %d/%d · %s" % [targets.size(),limit,_label(p,target)]] = command.as_callable()
	return out

static func _roar(s: GameState, p: int, serial: int, selected: Array) -> void:
	var valid: Array[UnitInstance] = []
	for target: UnitInstance in selected:
		if target in s.boards[target.owner_id].face_up_units() and target.card_data.card_type == SPIRIT and target.allows_effect(p,null,true):
			valid.append(target)
	if valid.is_empty() or not _destroy(s,p,serial): return
	for target: UnitInstance in valid: s.leave_field(target,s.hand[target.owner_id])

## 303.2、826.3、832。最多二张至少需有一张可移动的战魂。先预选，再以同一灵石命令入链。
static func _pull_targets(s: GameState,p: int,chosen: Array) -> Dictionary:
	var options := {}
	var board := s.boards[1-p]
	for u: UnitInstance in board.get_attack_units(false):
		if u.card_data.card_type != SPIRIT or s.blocks_effect_move(u,p) or not u.allows_effect(p,null,true): continue
		if chosen.any(func(item: Dictionary) -> bool: return item.unit == u): continue
		for slot in 3:
			if not board.is_slot_empty(DEF,slot): continue
			if chosen.any(func(item: Dictionary) -> bool: return item.slot == slot): continue
			options[_label(p,u)+" → 防守区%d"%(slot+1)] = {"unit":u,"slot":slot}
	return options

static func _pull(s: GameState,p: int,serial: int,c: CardData,zone: Enums.ZoneType,slot: int,chosen: Array) -> Dictionary:
	var i := s.stone_index(p,serial)
	if not _available(s,p,i) or s.stones[p][i] != c or s.used.has(_key(p,serial,c)): return {}
	if not _move_ready(s,p,c) or not s.boards[p].is_slot_empty(zone,slot): return {}
	var options := {}
	var targets := _pull_targets(s,p,chosen)
	if chosen.size() == 1: options["停止移动 · 确认一张"] = _shark.bind(s,p,serial,c,zone,slot,chosen)
	for label: String in targets:
		var next := chosen+[targets[label]]
		if next.size() == 2 or _pull_targets(s,p,next).is_empty():
			options[label] = _shark.bind(s,p,serial,c,zone,slot,next)
		else:
			options[label] = EffectChain.preselect(_pull.bind(s,p,serial,c,zone,slot,next))
	var out := {}
	_append_actions(out,s,p,serial,c,_key(p,serial,c),options)
	return out

static func _shark(s: GameState,p: int,serial: int,c: CardData,zone: Enums.ZoneType,slot: int,chosen: Array) -> void:
	var i := s.stone_index(p,serial)
	if i < 0 or s.stones[p][i] != c: return
	var valid := []
	var targets := _pull_targets(s,p,[]).values()
	for item: Dictionary in chosen:
		var move := {"unit":item.unit.current_target(),"slot":item.slot}
		if move in targets: valid.append(move)
	if valid.is_empty() or not s.stone_to_unit(p,serial,zone,slot): return
	for move: Dictionary in valid:
		if move in _pull_targets(s,p,[]).values(): s.move_unit(move.unit,DEF,move.slot)

static func _destroy(s: GameState, p: int, serial: int) -> bool:
	return s.move_stone_out(p,s.stone_index(p,serial),"grave") != null

static func _replace(s: GameState, p: int, serial: int) -> Dictionary:
	if not _destroy(s,p,serial): return {}
	return renew_search(s,p)

static func renew_search(s: GameState,p: int) -> Dictionary:
	if not PrintDuel.M1Spells.Field.can_search(s,p): return {}
	var opts := {}
	for card: CardData in s.deck[p]:
		if card.card_type in [SPIRIT,VEHICLE]:
			opts["放进法力区 · %s · %s" % [card.card_name,card.id]] = _deck_stone.bind(s,p,card)
	if opts.is_empty(): s.deck[p].shuffle()
	return opts

static func _deck_stone(s: GameState, p: int, card: CardData) -> void:
	if card not in s.deck[p]: return
	s.deck[p].erase(card)
	s.add_stone(p,card,false,false,"deck")
	s.deck[p].shuffle()

static func _can_swap(b: BoardState, p: int, card: CardData, u: UnitInstance) -> bool:
	if not u.allows_effect(p,card,true) or u.card_data.card_type != SPIRIT: return false
	if card.card_name == u.card_data.card_name or u.card_data.id.begins_with("TOKEN-"): return false
	for other: UnitInstance in b.face_up_units():
		if u == other: continue
		if card.is_unique_on_field and card.card_name == other.card_data.card_name: return false
		if not card.unique_group.is_empty() and card.unique_group in other.card_data.card_name: return false
	for slot: int in b.shield_targets:
		if b.shield_targets[slot] == u and b.magic_slots[slot].id == "M4-97": return false
	match card.id:
		"M10-35": return "童话" in u.card_data.subtypes and "战车" in u.card_data.card_name
		"M8-36": return "幻典战灵" in u.card_data.subtypes
	return "虫人" in u.card_data.subtypes

## 804.2–8 替换沿用战区实例。保留受伤、攻击次数、已结算的修正和连锁中的对象。
static func _swap(s: GameState, p: int, serial: int, card: CardData, target: UnitInstance) -> void:
	var i := s.stone_index(p,serial)
	var board := s.boards[p]
	if i < 0 or s.stones[p][i] != card or target not in board.face_up_units() or not _can_swap(board,p,card,target): return
	if not s.swap_stone_unit(p,serial,target): return
	if card.id == "M8-36":
		target.temporary_immunity_cost = 6
		s.used["M8-36:activate:%d" % target.get_instance_id()] = true
	if target.is_destroyed(): s.leave_field(target,s.graveyard[p])
	s.check_arm_hosts(p)

## 804.2–8。两张场上卡互换时均先替换，再统一检查受伤后的击破。
static func replace_print(s: GameState, target: UnitInstance, card: CardData) -> void:
	var p := target.owner_id
	var board := s.boards[p]
	var old := target.card_data
	target.card_data = card
	target.current_ap += card.attack_power-old.attack_power
	target.max_dp += card.defense_power-old.defense_power
	target.current_dp += card.defense_power-old.defense_power
	for slot: int in board.shield_targets.keys():
		if board.shield_targets[slot] != target: continue
		var traits := CardEffectRuntime._parse_enchant_traits(board.magic_slots[slot].effect_text)
		if not traits.is_empty() and not traits.any(func(tag: String) -> bool: return tag in card.subtypes):
			s.send_magic_to_grave(p,board.remove_magic(slot),false,false)
	if not target.attached_enchantments.is_empty():
		var prior := target.attached_enchantments
		target.attached_enchantments = []
		GameState.Packs.inherit_enchants(s,target,prior)
	target.has_attacked_this_turn = target.attacks_performed_this_turn >= target.get_max_attacks_per_turn()

static func _bottom(s: GameState, p: int, dead: CardData, draw: bool) -> Dictionary:
	if dead not in s.graveyard[p]: return {}
	s.graveyard[p].erase(dead)
	s.deck[p].append(dead)
	if draw:
		s.draw_card(p)
		return {}
	return PrintDuel.damage_options(s,p,3,false,true,false)

static func _thunder(s: GameState, p: int, serial: int, target: UnitInstance) -> void:
	if not target.allows_effect(p,null,true) or target not in s.boards[target.owner_id].face_up_units() or not _destroy(s,p,serial): return
	PrintDuel._hit(s,target,3,false)

static func _sacrifice(s: GameState, p: int, target: UnitInstance, strategist: bool, source: CardData) -> Dictionary:
	if target not in s.boards[p].face_up_units(): return {}
	s.leave_field(target,s.graveyard[p],null,false,true)
	if not strategist: return _buff_options(s,p,3)
	var opts := {}
	for item: Dictionary in FieldMagic.entries(s,1-p,true,source,true):
		if item.card.magic_resist > 0: continue
		opts["破坏对方魔法 · "+item.label] = FieldMagic.destroy_target.bind(s,1-p,item,p,source,true)
	if not opts.is_empty(): opts["不破坏对方魔法"] = func() -> void: pass
	return opts

static func _destroy_magic(s: GameState, p: int, i: int, c: CardData) -> void:
	if s.boards[p].magic_effect_target(i,null,true) == c:
		s.send_magic_to_grave(p,s.boards[p].remove_magic(i),true)

static func _buff_options(s: GameState, p: int, amount: int) -> Dictionary:
	var opts := {}
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.card_type == SPIRIT and u.can_receive_stat_modifiers() and u.allows_effect(p,null,true):
			opts["%s · 本回合 +%d/+%d" % [_label(p,u),amount,amount]] = PrintDuel._m1_apply_temp_stats.bind(s,u,amount,amount)
	return opts

static func _exile_buff(s: GameState, p: int, c: CardData, zone: String) -> Dictionary:
	if zone == "hand" and c not in s.hand_for_stone(p): return {}
	if not s.move_card_to_removed(p,c,zone): return {}
	return _buff_options(s,p,2)

static func _can_board(host: UnitInstance, c: CardData) -> bool:
	return preload("res://core/VehicleGroups.gd").matches(host,c)

static func _beans(s: GameState, p: int, serial: int) -> void:
	if not _destroy(s,p,serial): return
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.card_type == SPIRIT and "童话" in u.card_data.subtypes and u.allows_effect(p,null,true):
			u.temporary_flying = true

static func _self_boost(s: GameState, p: int, serial: int, c: CardData, cost: CardData) -> void:
	if cost not in s.hand_for_stone(p): return
	s.hand[p].erase(cost)
	s.deck[p].append(cost)
	if s.stone_index(p,serial) < 0: return
	var xiang := c.id == "M8-40"
	s.stone_modifiers[serial] = {"ap":5 if xiang else 0,"dp":5 if xiang else 6,"immune":xiang}

static func _board(s: GameState, p: int, serial: int, c: CardData, host: UnitInstance) -> void:
	if host not in s.boards[p].face_up_units() or not _can_board(host,c): return
	var i := s.stone_index(p,serial)
	if i >= 0 and s.stones[p][i] == c:
		if Units.Groups.attach(s,host,c,null,s.stone_owner(p,i)):
			s.take_stone(p,i,Units.Groups.passenger(host,host.mounted_spirits.size()-1))

static func _set_stats(s: GameState, u: UnitInstance, value: int) -> void:
	if u not in s.boards[u.owner_id].face_up_units() or not u.can_receive_stat_modifiers(): return
	PrintDuel._m1_apply_temp_stats(s,u,value-u.current_ap,value-u.max_dp)
	if value == 10:
		u.temporary_first_strike = true
		u.temporary_attack_from_defense = true

static func _lion(s: GameState, p: int) -> void:
	if s.deck[p].is_empty(): return
	var top: CardData = s.deck[p][0]
	if not s.move_card_to_removed(p,top,"deck") or top.card_type not in MAGIC: return
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.id == "S12-A01": _set_stats(s,u,12)

static func _fragment(s: GameState, p: int, zone: Enums.ZoneType, slot: int) -> void:
	var token := CardData.new("TOKEN-碎片","碎片",SPIRIT,WATER,0,1,2)
	token.subtypes.append("遗迹兽")
	var unit := UnitInstance.new(token,p,slot,zone)
	unit.entered_turn = s.current_turn
	s.boards[p].place_unit(unit,zone,slot)

static func _fairy_tale(s: GameState, p: int, source: CardData, cost: CardData) -> Dictionary:
	if cost not in s.hand_for_stone(p) or not s.discard_card(p,cost): return {}
	return PrintDuel.StoneEntry._start_search(s,p,source,8)

static func _star_options(s: GameState, p: int, more: bool) -> Dictionary:
	var options := {}
	for zone: String in ["hand","graveyard"]:
		for card: CardData in (s.hand_for_stone(p) if zone == "hand" else s.graveyard[p]):
			var skill := "星武技" in card.subtypes
			if not skill and (more or "星武装机" not in card.subtypes): continue
			var label := "移出%s · %s" % ["手牌" if zone == "hand" else "墓地",card.card_name]
			options[label] = _star_exile.bind(s,p,zone,card,skill)
	if more and not options.is_empty(): options["结束移出"] = func() -> void: pass
	return options

static func _star_exile(s: GameState, p: int, zone: String, card: CardData, skill: bool) -> Dictionary:
	if zone == "hand" and card not in s.hand_for_stone(p): return {}
	if not s.move_card_to_removed(p,card,zone): return {}
	if card.card_name in ["廉贞","贯索","天同","地劫"]: s.draw_card(p)
	return _star_options(s,p,true) if skill and not s.is_game_over else {}

static func _monkey(s: GameState, p: int) -> Dictionary:
	for i in range(s.stones[p].size()-1,-1,-1):
		s.move_stone_out(p,i,"grave")
	for card: CardData in s.deck[p]:
		if card.id != "P2-01" and card.card_name != "齐天大圣—孙悟空": continue
		var options := PrintDuel.placement_options(s,p,card,s.deck[p],false,_rebuild.bind(s,p))
		if not options.is_empty(): return options
	return {}

static func _rebuild(s: GameState, p: int) -> void:
	s.deck[p].shuffle()
	for i in mini(5,s.deck[p].size()): s.add_stone(p,s.deck[p].pop_front(),false,false,"deck")

static func _last_stand(s: GameState, p: int, slot: int, magic: CardData) -> Dictionary:
	if s.boards[p].magic_slots[slot] != magic: return {}
	_destroy_magic(s,p,slot,magic)
	s.apply_damage_to_player(1-p,6,false,p)
	if s.is_game_over: return {}
	var options := {}
	for u: UnitInstance in s.boards[1-p].face_up_units():
		options["破坏"+_label(p,u)] = s.leave_field.bind(u,s.graveyard[1-p],null,false,true)
	return options

static func _grant_label(source: CardData, p: int, u: UnitInstance) -> String:
	if not u.allows_effect(p,source,true): return ""
	if source.id != "M8-35" and u.card_data.card_type != SPIRIT: return ""
	var traits := u.card_data.subtypes
	match source.id:
		"M7-21","GT-59":
			var element := u.temporary_element if u.temporary_element >= 0 else int(u.card_data.primary_element)
			if element == EARTH and "机械" in traits:
				return "+2/+2、对玩家伤害不可防止、免疫法力石"
		"M8-35":
			if p == u.owner_id and "幻典战灵" in traits: return "战斗命中时治疗 2 点，可破坏受伤卡牌"
		"P2-72":
			if p == u.owner_id and "西游" in traits: return "进击、免疫己方效果"
	return ""

static func _grant(s: GameState, p: int, source: CardData, u: UnitInstance) -> void:
	if u not in s.boards[u.owner_id].face_up_units() or _grant_label(source,p,u).is_empty(): return
	match source.id:
		"M7-21","GT-59":
			PrintDuel._m1_apply_temp_stats(s,u,2,2)
			u.temporary_stone_immunity = true
			u.temporary_unpreventable = true
		"M8-35": u.temporary_heal_on_hit = true
		"P2-72":
			u.temporary_attack_from_defense = true
			u.temporary_own_immunity = true

static func record_hit(s: GameState, u: UnitInstance, victim: UnitInstance, damage: int) -> void:
	if damage <= 0 or not u.temporary_heal_on_hit or preload("res://core/FantasyEvents.gd").triggers_blocked(s,u): return
	s.pending_leave_triggers.append({"kind":"stone_hit","owner_id":u.owner_id,"card":u.card_data,"target":victim})

static func hit_choices(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var victim: UnitInstance = event.target
	var choices := {}
	var heal := true
	if event.card.card_type == SPIRIT and "幻典战灵" in event.card.subtypes:
		for extra: CardData in s.extra_deck[p]:
			if extra.id == "SP-105": heal = false
	if victim in s.boards[victim.owner_id].face_up_units() and victim.allows_effect(p,event.card):
		var label := ("治疗 2 点并破坏" if heal else "破坏") + _label(p,victim)
		choices[label] = _heal_hit.bind(s,p,victim,heal)
	choices["仅治疗 2 点" if heal else "不破坏"] = _heal_hit.bind(s,p,null,heal)
	return choices

static func _heal_hit(s: GameState, p: int, target: UnitInstance, heal: bool) -> void:
	if heal: s.player_hp[p] = mini(30,s.player_hp[p]+2)
	if target: s.leave_field(target,s.graveyard[target.owner_id],null,false,true)
