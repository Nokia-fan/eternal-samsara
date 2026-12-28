extends RefCounted
## 以实例和效果编号分开登记次数。战魂在本次对局中的控制者和回合玩家可能不同。
const Runes := preload("res://core/PrintRunes.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const GRAVE_ENCHANTS := {"KS-113":"KS-96","KS-45":"KS-96","MR-26":"QX-83","QX-36":"QX-86"}
const Field := preload("res://core/PrintS12.gd")
const IDS := ["FH-81","SX-02","ST3-08","M4-68","FH-62","ST2-17","MR-18","FH-22","AS-107","AS-66","SP-151","P3-X20","M13-44","PN-04","WD-59","KS-32","MR-31","MR-32","ST2-14"]

static func _valid(s: GameState,u: UnitInstance,own: bool) -> bool:
	var p := u.owner_id
	return (s.active_player_id == p) == own and u in s.boards[p].face_up_units() and not u.effects_suppressed_this_turn

static func commands(s: GameState,u: UnitInstance,raw: Dictionary,own: bool = true,effect: String = "1",ready: Callable = Callable()) -> Dictionary:
	var key := "turn_unit:%d:%s" % [u.get_instance_id(),effect]
	if not s.has_priority(u.owner_id) or not _valid(s,u,own) or s.used.has(key): return {}
	if not ready.is_valid(): ready = _valid.bind(s,u,own)
	for label: String in raw:
		raw[label] = Runes.Activation.new(s,u.owner_id,u.card_data,key,ready,raw[label],u).command()
	return raw

static func name_at(u: UnitInstance) -> String:
	return "%s%d · %s" % ["攻" if u.current_zone == ATK else "防",u.slot_index+1,u.card_data.card_name]

static func spirit(s: GameState,p: int,u: UnitInstance,c: CardData) -> bool:
	return u in s.boards[u.owner_id].face_up_units() and u.card_data.card_type == SPIRIT and u.allows_effect(p,c) and (u.owner_id == p or not u.immune_to_opponent_battle_spirit_effects())

static func options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var q := 1-p
	var c := u.card_data
	var out := {}
	var own := (p == s.active_player_id) if c.id == "MR-32" else c.id not in ["M13-44","ST2-14","MR-31"]
	if c.id == "AS-107":
		# 第一条起动不限回合，第二条起动才要求我方回合。
		for ally: UnitInstance in s.boards[p].face_up_units():
			if ally.card_data.card_name.replace("—","-") == "天使之剑-Durandal" and spirit(s,p,ally,c) and not ally.blocks_effect_move():
				out["回手 · "+name_at(ally)] = s.leave_field.bind(ally,s.hand[p])
		out = commands(s,u,out,p == s.active_player_id)
		out.merge(commands(s,u,{"双方本回合不能使用魔法":_silence.bind(s)},true,"2"))
		return out
	if (s.active_player_id == p) != own: return {}
	if c.id in GRAVE_ENCHANTS:
		for magic: CardData in s.graveyard[p]:
			if magic.id != GRAVE_ENCHANTS[c.id] or not _can_equip(s,u,magic): continue
			out["墓地结界 · "+magic.card_name] = _equip.bind(s,p,u,magic)
			return commands(s,u,out,true,"equip",_can_equip.bind(s,u,magic))
		return {}
	match c.id:
		"FH-81": return _blood_moves(s,u)
		"SX-02":
			if u.horn_counters < 1: return {}
			for target: UnitInstance in s.boards[p].face_up_units():
				if spirit(s,p,target,c):
					out["转移一个角指示物 · "+name_at(target)] = _give_horn.bind(s,p,u,target)
			return commands(s,u,out,true,"horn",_horn_ready.bind(s,u))
		"ST3-08": out["本回合防守区变更为攻击区"] = s.boards[p].convert_defense
		"M4-68": return _mage(s,u)
		"FH-62": return _valkyrie_options(s,u)
		"ST2-17":
			if _dedicated_ready(s,u):
				out["阿托里斯 · 从手牌选择专用战魂结界"] = _dedicated_choices.bind(s,p,u)
				return commands(s,u,out,true,"dedicated",_dedicated_ready.bind(s,u))
		"MR-18":
			if chariot_ready(s,u):
				var target := s.battle_defender
				out["黄金战车 · 移至对方法力区 · "+name_at(target)] = _chariot.bind(s,u,target)
				return commands(s,u,out,true,"chariot",chariot_ready.bind(s,u))
		"FH-22":
			for pirate: CardData in s.hand[p]:
				if not _pirate_ready(s,p,pirate): continue
				for label: String in PrintDuel.placement_options(s,p,pirate,s.hand[p]):
					out["海盗 · "+label] = _sail.bind(s,p,pirate,label)
		"AS-66":
			if not s.player_immune_to(q,p): out["铠战士 · 对方受到最多2点神圣伤害"] = _armor.bind(s,p)
		"SP-151":
			if s.available_mana(p).count(Enums.Element.DARK) >= 2:
				for count in range(1,mini(2,s.hand[q].size())+1):
					out["随机舍弃对方%d张手牌 · 不触发其他效果" % count] = _silent_discard.bind(s,q,count)
		"M13-44":
			if s.available_mana(p).count(Enums.Element.DARK) >= 2 and not s.hand[q].is_empty() and (null in s.boards[p].attack_slots or null in s.boards[p].defense_slots):
				out["检视对方手牌，选择一张战魂放置"] = _inspect.bind(s,u,true)
		"PN-04":
			if not s.hand[q].is_empty(): out["破坏自身 · 检视对方手牌并弃一张"] = _inspect.bind(s,u,false)
		"P3-X20":
			for victim: UnitInstance in s.boards[q].face_up_units():
				if spirit(s,p,victim,c): out["自然伤害 · "+name_at(victim)] = _amount.bind(s,u,victim)
		"WD-59":
			if not s.deck[p].is_empty(): out["展示卡组顶一张"] = _merlin.bind(s,p)
		"KS-32":
			for zone: String in ["hand","graveyard"]:
				if zone == "graveyard" and not s.can_exile_grave(p): continue
				var src := s.hand[p] if zone == "hand" else s.graveyard[p]
				for cost: CardData in src:
					if "咏恩" in cost.card_name:
						out["移出%s的%s · 抽卡组底一张" % ["手牌" if zone == "hand" else "墓地",cost.card_name]] = _bottom.bind(s,p,cost,zone)
		"MR-31": out["得到两个诅咒指示物并抽一张"] = _greed.bind(s,p)
		"MR-32":
			if s.curse_counters[p] >= 2: out["移除两个诅咒指示物，对方得到一个"] = _curse.bind(s,p)
		"ST2-14":
			for link: Dictionary in s.effect_chain.items:
				if link.controller == p and link.source_zone == "hand" and not link.face_down and link.card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and "计" in link.card.subtypes:
					out["无效并回手 · 连锁%d · %s" % [link.chain_index,link.card.card_name]] = _cancel.bind(s,p,link)
	return commands(s,u,out,own)

static func _light_arm(s: GameState,p: int,host: UnitInstance,arm: CardData) -> bool:
	return arm in s.graveyard[p] and arm.primary_element == Enums.Element.LIGHT and arm.card_type == SPIRIT \
		and PrintDuel.Arms.can_equip(s,p,host,arm) and s.meets_mana(p,arm)

static func _valkyrie_ready(s: GameState,u: UnitInstance,arm: CardData) -> bool:
	return _valid(s,u,true) and _light_arm(s,u.owner_id,u,arm)

static func _valkyrie_options(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var key := "turn_unit:%d:valkyrie" % u.get_instance_id()
	if s.used.has(key) or not s.has_priority(p) or not _valid(s,u,true): return {}
	var out := {}
	for arm: CardData in s.graveyard[p]:
		if not _light_arm(s,p,u,arm): continue
		for cost: CardData in s.hand[p]:
			var label := "舍弃%s (%s) · 结界%s (%s)" % [cost.card_name,cost.id,arm.card_name,arm.id]
			var act := Runes.Activation.new(s,p,u.card_data,key,_valkyrie_ready.bind(s,u,arm),_valkyrie_attach.bind(s,p,u,arm),u)
			act.pay_cost = s.discard_card.bind(p,cost)
			out[label] = act.command()
	return out

static func _valkyrie_attach(s: GameState,p: int,u: UnitInstance,arm: CardData) -> void:
	# 通常费用写在箭头后，在实际结界时支付。结界失败不退起动代价。
	var host := u.current_target()
	if not _light_arm(s,p,host,arm): return
	s.graveyard[p].erase(arm)
	PrintDuel.attach_arm(host,arm,-1,null,s)

# ST2-17 为战魂卡文的起动1。303.4 结算时才从手牌选牌，不执行 830.2 的通常付费直装。
static func _dedicated_ready(s: GameState,u: UnitInstance) -> bool:
	return _valid(s,u,true) and not _dedicated_choices(s,u.owner_id,u).is_empty()

static func _dedicated_choices(s: GameState,p: int,u: UnitInstance) -> Dictionary:
	var out := {}
	var host := u.current_target()
	for arm: CardData in s.hand[p]:
		if PrintDuel.Arms.dedicated(host,arm) and PrintDuel.Arms.can_equip(s,p,host,arm):
			out["专用结界 · "+arm.card_name+" · "+arm.id] = _dedicated_attach.bind(s,p,host,arm)
	return out

static func _dedicated_attach(s: GameState,p: int,host: UnitInstance,arm: CardData) -> void:
	if arm not in s.hand[p] or not PrintDuel.Arms.dedicated(host,arm) or not PrintDuel.Arms.can_equip(s,p,host,arm): return
	s.hand[p].erase(arm)
	PrintDuel.attach_arm(host,arm,-1,null,s)

static func _can_equip(s: GameState,u: UnitInstance,magic: CardData) -> bool:
	var p := u.owner_id
	var board := s.boards[p]
	return _valid(s,u,true) and magic in s.graveyard[p] and board.next_magic_slot() >= 0 \
		and not board.has_magic_named(magic.card_name) and u.allows_enchant(p,magic) \
		and CardEffectRuntime.enchant_host_matches(magic,u)

static func _equip(s: GameState,p: int,u: UnitInstance,magic: CardData) -> Dictionary:
	# 804.5 变幻继承对象，按结算时的战魂重检属性和特征。
	return CardEffectRuntime._execute_enchant(s,p,magic,u.current_target(),CardEffectRuntime._enchant_stat_bonus(magic),true)

static func _silence(s: GameState) -> void:
	for p in 2: s.used["silence%d" % p] = true

static func _armor(s: GameState,p: int) -> void:
	var n := 0
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.card_type == SPIRIT and "铠战士" in u.card_data.subtypes: n += 1
	s.apply_damage_to_player(1-p,mini(n,2),false,p)

static func _silent_discard(s: GameState,q: int,count: int) -> void:
	# SP-151 明文排除舍弃触发。
	for i in mini(count,s.hand[q].size()):
		s.graveyard[q].append(s.hand[q].pop_at(randi_range(0,s.hand[q].size()-1)))

static func _inspect(s: GameState,u: UnitInstance,place: bool) -> Dictionary:
	var p := u.owner_id
	var hand := s.hand[1-p]
	if not place and u in s.boards[p].face_up_units(): s.leave_field(u,s.graveyard[p],null,false,true)
	var shown: PackedStringArray = []
	var options := {}
	for card: CardData in hand: shown.append(card.card_name)
	for card: CardData in hand:
		if place and card.card_type != SPIRIT: continue
		var label := "检视 · %s · %s%s" % ["、".join(shown),"放置" if place else "舍弃",card.card_name]
		if not place: options[label] = s.discard_card.bind(1-p,card)
		elif not PrintDuel.placement_options(s,p,card,hand).is_empty():
			options[label] = PrintDuel.placement_options.bind(s,p,card,hand)
	if place and options.is_empty() and not shown.is_empty():
		options["检视 · %s · 无可放置的战魂" % "、".join(shown)] = func() -> void: pass
	return options

static func _amount(s: GameState,u: UnitInstance,victim: UnitInstance) -> Dictionary:
	var out := {}
	for n in range(11,0,-1): out["%d点自然伤害" % n] = _natural.bind(s,u,victim,n)
	return out

static func _natural(s: GameState,u: UnitInstance,victim: UnitInstance,n: int) -> void:
	if spirit(s,u.owner_id,victim,u.card_data) and DamageResolver.deal_natural(s,victim,n,u):
		s.leave_field(victim,s.graveyard[victim.owner_id],u,false,true)

static func _merlin(s: GameState,p: int) -> Dictionary:
	if s.deck[p].is_empty(): return {}
	var top: CardData = s.deck[p].pop_front()
	var knight := top.card_type == SPIRIT and "圆桌骑士" in top.subtypes
	if knight: s.hand[p].append(top)
	else: s.deck[p].append(top)
	return {"展示%s · %s" % [top.card_name,"加入手牌" if knight else "放至卡组底"]:func() -> void: pass}

static func _bottom(s: GameState,p: int,cost: CardData,zone: String) -> void:
	if not s.move_card_to_removed(p,cost,zone): return
	if not s.deck[p].is_empty(): s.deck[p].push_front(s.deck[p].pop_back())
	s.draw_card(p)

static func _greed(s: GameState,p: int) -> void:
	s.curse_counters[p] += 2
	s.draw_card(p)

static func _curse(s: GameState,p: int) -> void:
	if s.curse_counters[p] < 2: return
	s.curse_counters[p] -= 2
	s.curse_counters[1-p] += 1

static func _cancel(s: GameState,p: int,target: Dictionary) -> void:
	for i in s.effect_chain.items.size():
		if is_same(target,s.effect_chain.items[i]):
			s.effect_chain.items.remove_at(i)
			s.hand[p].append(target.card)
			return

static func _pirate_ready(s: GameState,p: int,c: CardData) -> bool:
	return c in s.hand[p] and c.card_type == SPIRIT and "海盗" in c.subtypes and s.meets_mana(p,c)

static func _sail(s: GameState,p: int,c: CardData,label: String) -> Dictionary:
	if not _pirate_ready(s,p,c): return {}
	var opts := PrintDuel.placement_options(s,p,c,s.hand[p])
	return PrintDuel.resolve(opts[label]) if opts.has(label) else {}

# 赋予的起动由得到能力的战魂发动。次数按战魂实例、效果分别记录。
const GENERALS := ["DF-10","GT-11"]

static func _other_mermaid(s: GameState,u: UnitInstance) -> bool:
	for board: BoardState in s.boards:
		for other: UnitInstance in board.face_up_units():
			if other != u and other.card_data.card_type == SPIRIT and "人鱼" in other.card_data.subtypes: return true
	return false

static func _granted_by(s: GameState,u: UnitInstance,ids: Array) -> bool:
	if not _valid(s,u,true) or u.card_data.card_type != SPIRIT: return false
	for source: UnitInstance in s.boards[u.owner_id].face_up_units():
		if source.card_data.id not in ids or source.effects_suppressed_this_turn: continue
		if preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,source): continue
		if source != u and not spirit(s,u.owner_id,u,source.card_data): continue
		return true
	return false

static func _mermaid_ready(s: GameState,u: UnitInstance) -> bool:
	return _granted_by(s,u,["DF-22"]) and _other_mermaid(s,u)

static func granted(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var choices := {}
	if s.active_player_id != p or u.card_data.card_type != SPIRIT: return choices
	if "棋魂" in u.card_data.card_name and _granted_by(s,u,GENERALS):
		var n := 1 if u.card_data.total_cost <= 4 else 2
		var fire := {}
		if not s.player_immune_to(1-p,p):
			fire["棋魂 · 对方玩家 · %d点火焰伤害" % n] = _fire.bind(s,u,null,n)
		for side: int in [1-p,p]:
			for target: UnitInstance in s.boards[side].face_up_units(true):
				if not spirit(s,p,target,u.card_data): continue
				fire["棋魂 · %s%s · %d点火焰伤害" % ["我方" if side == p else "对方",name_at(target),n]] = _fire.bind(s,u,target,n)
		choices.merge(commands(s,u,fire,true,"chess",_granted_by.bind(s,u,GENERALS)))
	if "人鱼" in u.card_data.subtypes and _mermaid_ready(s,u):
		var moves := {}
		for target: UnitInstance in s.boards[p].face_up_units(true):
			if target == u or target.blocks_effect_move() or not spirit(s,p,target,u.card_data): continue
			var zone := DEF if target.current_zone == ATK else ATK
			for i in 3:
				if s.boards[p].is_slot_empty(zone,i):
					moves["人鱼 · %s → %s区%d" % [name_at(target),"防守" if zone == DEF else "攻击",i+1]] = _transfer.bind(s,u,target,zone,i)
		choices.merge(commands(s,u,moves,true,"mermaid",_mermaid_ready.bind(s,u)))
	return choices

static func _fire(s: GameState,u: UnitInstance,target: UnitInstance,n: int) -> void:
	var p := u.owner_id
	if not target:
		if not s.player_immune_to(1-p,p): s.apply_damage_to_player(1-p,n,false,p)
		return
	target = target.current_target()
	if spirit(s,p,target,u.card_data) and DamageResolver.deal(s,target,n,u):
		s.leave_field(target,s.graveyard[target.owner_id],u,false,true)

static func _transfer(s: GameState,u: UnitInstance,target: UnitInstance,zone: Enums.ZoneType,i: int) -> void:
	target = target.current_target()
	var p := u.owner_id
	if target.owner_id != p or target == u.current_target() or target.blocks_effect_move(): return
	if spirit(s,p,target,u.card_data): s.boards[p].move_between_zones(target,zone,i)

static func chariot_ready(s: GameState,u: UnitInstance) -> bool:
	if not u or u.card_data.id != "MR-18" or u != s.battle_attacker or u.mounted_spirits.is_empty(): return false
	if not _valid(s,u,true) or s.used.has("turn_unit:%d:chariot" % u.get_instance_id()): return false
	if preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,u): return false
	return _chariot_target(s,u,s.battle_defender)

static func _chariot_target(s: GameState,u: UnitInstance,target: UnitInstance) -> bool:
	if not target or target != s.battle_defender or target.owner_id == u.owner_id or not s.has_valid_combat_target(): return false
	return target.card_data.card_type == SPIRIT and target.card_data.total_cost <= 5 and not target.face_down and not target.blocks_effect_move() and target.allows_effect(u.owner_id,u.card_data)

static func _chariot(s: GameState,u: UnitInstance,target: UnitInstance) -> void:
	var victim := target.current_target()
	if _chariot_target(s,u,victim): s.leave_field(victim,s.stones[victim.owner_id])

# 303.2、303.4、826。起动时固定破坏对象，结算时才选手牌，舍弃不属于箭头前费用。
static func _mage_target(s: GameState,p: int,c: CardData,item: Dictionary) -> bool:
	if item.kind == "unit":
		var target: UnitInstance = item.unit.current_target()
		return target in s.boards[target.owner_id].face_up_units() and target.card_data.total_cost <= 5 \
			and target.allows_effect(p,c) and (target.owner_id == p or not target.immune_to_opponent_battle_spirit_effects())
	if not Field._target_is_on_field(s,item): return false
	if item.kind == "formation": return s.boards[item.owner].formation_generation == item.generation
	# 206.6.d 法力石的原卡费用已经失去，不能按原战魂的费用筛选。
	return item.kind == "stone" or item.card.total_cost <= 5

static func _mage_ready(s: GameState,u: UnitInstance,item: Dictionary) -> bool:
	var p := u.owner_id
	return _valid(s,u,true) and s.mana_count(p,Enums.Element.DARK) >= 2 and s.hand[p].size() >= 2 and _mage_target(s,p,u.card_data,item)

static func _mage(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var out := {}
	if s.hand[p].size() < 2 or s.mana_count(p,Enums.Element.DARK) < 2: return out
	for item: Dictionary in Field._field_targets(s,p,true,true,true,true,u):
		if item.kind == "formation": item.generation = s.boards[item.owner].formation_generation
		if not _mage_target(s,p,u.card_data,item): continue
		var label := "舍弃两张手牌 · 破坏"+Field._target_label(item,p)
		out.merge(commands(s,u,{label:_mage_discard.bind(s,p,u,item,null)},true,"mage",_mage_ready.bind(s,u,item)))
	return out

static func _mage_discard(s: GameState,p: int,u: UnitInstance,item: Dictionary,first: CardData) -> Dictionary:
	if not _mage_target(s,p,u.card_data,item): return {}
	var pool := s.hand[p].duplicate()
	if first:
		if first not in pool: return {}
		pool.erase(first)
	var out := {}
	for card: CardData in pool:
		var label := "舍弃第%d张 · %s · %s" % [2 if first else 1,card.card_name,card.id]
		out[label] = _mage_destroy.bind(s,p,u,item,first,card) if first else _mage_discard.bind(s,p,u,item,card)
	if first and pool.is_empty(): s.discard_card(p,first)
	return out

static func _mage_destroy(s: GameState,p: int,u: UnitInstance,item: Dictionary,first: CardData,second: CardData) -> void:
	if not s.discard_card(p,first) or not s.discard_card(p,second) or not _mage_target(s,p,u.card_data,item): return
	match item.kind:
		"unit":
			var target: UnitInstance = item.unit.current_target()
			s.leave_field(target,s.graveyard[target.owner_id],u,false,true)
		"formation": Field._remove_field_card(s,item,true)
		_: Field._remove_field_card(s,item,false)

static func _horn_ready(s: GameState,u: UnitInstance) -> bool:
	return _valid(s,u,true) and u.horn_counters > 0

static func _give_horn(s: GameState,p: int,u: UnitInstance,target: UnitInstance) -> void:
	var source := u.current_target()
	target = target.current_target()
	if source not in s.boards[p].face_up_units() or source.horn_counters < 1 or target.owner_id != p or not spirit(s,p,target,u.card_data): return
	source.horn_counters -= 1
	target.horn_counters += 1
	if source.is_destroyed(): s.leave_field(source,s.graveyard[p])

static func horn_trigger(s: GameState,u: UnitInstance,other: UnitInstance,preview: bool) -> int:
	if u.card_data.id != "SX-02" or u.effects_suppressed_this_turn or other.face_down or other.card_data.card_type != SPIRIT: return 0
	var key := "horn_battle:%d" % u.get_instance_id()
	if s.used.has(key): return 0
	if preview: return u.horn_strength() if u.horn_counters == 0 else 0
	s.used[key] = true
	u.horn_counters += 1
	return 0

# FH-81 两份卡表均记为「起动194」。计次按本实体的本回合起动次数，移动必须有目的战位。
const BLOOD_LIMIT := 194

static func _blood_target(s: GameState,p: int,c: CardData,target: UnitInstance,slot: int) -> bool:
	var board := s.boards[target.owner_id]
	return target.current_zone == ATK and not board.defense_is_attack and board.is_slot_empty(DEF,slot) \
		and spirit(s,p,target,c) and not s.blocks_effect_move(target,p)

static func _blood_ready(s: GameState,u: UnitInstance,target: UnitInstance,slot: int) -> bool:
	return _valid(s,u,true) and _blood_target(s,u.owner_id,u.card_data,target,slot)

static func _blood_moves(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var step := 1
	while step <= BLOOD_LIMIT and s.used.has("turn_unit:%d:blood%d" % [u.get_instance_id(),step]): step += 1
	if step > BLOOD_LIMIT: return {}
	var out := {}
	for side in 2:
		for target: UnitInstance in s.boards[side].get_attack_units(false):
			for slot in 3:
				if not _blood_target(s,p,u.card_data,target,slot): continue
				var label := "鲜血 · %s%s → 防%d" % ["我方" if side == p else "对方",name_at(target),slot+1]
				var action := _blood_move.bind(s,p,u.card_data,target,slot)
				out.merge(commands(s,u,{label:action},true,"blood%d" % step,_blood_ready.bind(s,u,target,slot)))
	return out

static func _blood_move(s: GameState,p: int,c: CardData,target: UnitInstance,slot: int) -> void:
	target = target.current_target()
	if _blood_target(s,p,c,target,slot) and s.move_unit(target,DEF,slot): target.blood_counters += 1

# 只在攻击宣言时触发，重新选攻击对象或战斗恢复时不再加一次。
static func blood_attack(s: GameState,attacker: UnitInstance) -> int:
	if not attacker.blood_counters or attacker.card_data.card_type != SPIRIT or not attacker.can_receive_stat_modifiers(): return 0
	var bonus := 0
	for source: UnitInstance in s.boards[1-attacker.owner_id].face_up_units():
		if source.card_data.id != "FH-81" or source.effects_suppressed_this_turn: continue
		if spirit(s,source.owner_id,attacker,source.card_data): bonus += 2
	return bonus
