extends RefCounted

const P3 := preload("res://core/PrintP3.gd")
const Runes := preload("res://core/PrintRunes.gd")
const Draw := preload("res://core/PrintDraw.gd")
const RIVALS := ["P1-83","S8-90","QX-74","SP-40"]
const TimedMagic := preload("res://core/PrintTimedMagic.gd")
const MENU := TimedMagic.PLACED + ["SP-166","M12-54","M4-69","M12-66"] + RIVALS + P3.SPELLS + Draw.IDS + Runes.PLACED + Runes.ATTACHED + ["M5-89","G2-200","M1-106","M1-122","M1-135","M1-140","M8-69","M8-72","SP-119","G2-187","WD-77","P3-X30","M13-71","M12-55"]
const Damage = preload("res://core/DamageResolver.gd")
const G1G2 = preload("res://core/PrintG1G2.gd")
const StoneEntry = preload("res://core/PrintStoneEntry.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func legal(s: GameState,p: int,c: CardData) -> bool:
	return s.permits_card(p,c) and s.has_spell_source(p,c)

## 只兜底通常使用。结界须指定宿主，额外构筑须由对应规则授权。
static func ordinary_continuous(c: CardData) -> bool:
	return c.card_type == Enums.CardType.CONTINUOUS_SPELL and not c.is_enchant and not c.is_extra_deck and CardData.is_print_id(c.id)

static func choices(s: GameState,p: int,c: CardData,include_rules: bool = true,preferred: UnitInstance = null) -> Dictionary:
	if c.id == PrintDuel.ThenGenerals.RIDE: return PrintDuel.ThenGenerals.ride_choices(s,p,c)
	if c.id == "SP-166": return preload("res://core/DiyLuBu.gd").cast_choices(s,p,c)
	if PrintDuel.M1Spells.handles(c): return PrintDuel.M1Spells.choices(s,p,c,preferred)
	if PrintDuel.M23Spells.handles(c): return PrintDuel.M23Spells.choices(s,p,c,preferred)
	if PrintDuel.EarlySpells.handles(c): return PrintDuel.EarlySpells.choices(s,p,c)
	if c.id in Draw.IDS: return Draw.choices(s,p,c)
	if c.id in P3.SPELLS: return P3.choices(s,p,c,preferred)
	var options := {}
	if not legal(s,p,c): return options
	var cid := CardDatabase.canonical_id(c)
	if c.id == "M12-66":
		for i in s.stones[p].size():
			var serial := s.stone_id(p,i)
			if not s.can_target_stone(p,serial,p): continue
			var label := "法力石%d · %s移回手牌，检视卡组顶六张" % [i+1,s.stones[p][i].card_name]
			options[label] = _play.bind(s,p,c,_mountain.bind(s,p,serial))
		return options
	if c.id == "M12-54":
		for u: UnitInstance in s.boards[1-p].face_up_units(true):
			if preferred and preferred != u: continue
			if not _bowl_target(s,p,c,u): continue
			for zone: Enums.ZoneType in [ATK,DEF]:
				for i in 3:
					if not s.boards[p].is_slot_empty(zone,i): continue
					var label := "对方%s%d · %s移到我方%s区%d" % ["攻" if u.current_zone == ATK else "防",u.slot_index+1,u.card_data.card_name,"攻击" if zone == ATK else "防守",i+1]
					options[label] = _bowl.bind(s,p,c,u,zone,i)
		return options
	if c.id in RIVALS:
		for u: UnitInstance in s.boards[p].face_up_units(true):
			if preferred and u != preferred: continue
			if not _rival_target(s,p,c,u): continue
			var label := "%s区%d · %s移到法力区" % ["攻击" if u.current_zone == ATK else "防守",u.slot_index+1,u.card_data.card_name]
			options[label] = _rivals.bind(s,p,c,u)
		return options
	if c.id in ["G2-187","WD-77"]:
		if PrintDuel.M1Spells.Quick.player(s,p,c,1-p):
			options["对手受 2 点伤害，本回合禁用魔法"] = PrintDuel.M1Spells.Quick._silence.bind(s,p,c)
		return options
	if c.id in Runes.ATTACHED: return Runes.enchant_choices(s,p,c,preferred)
	if cid in ["M5-89","G2-200","M1-106","M1-135","M1-140"]:
		for slot in s.boards[p].magic_destinations():
			if ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,slot) == Enums.ActionResult.SUCCESS:
				options["部署%s · 魔法区 %d" % [c.card_name,slot+1]] = _place_continuous.bind(s,p,c,slot)
		return options
	if c.id in TimedMagic.PLACED or c.id in Runes.PLACED or cid in ["SP-119","M4-69","P3-X30","M13-71","M12-55"] or c.id in G1G2.RAINBOW or StoneEntry.is_device(c):
		var slot := s.boards[p].next_magic_slot()
		if ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,slot) == Enums.ActionResult.SUCCESS:
			options["部署%s · 魔法区" % c.card_name] = _place_continuous.bind(s,p,c)
		return options
	match cid:
		"M8-69","M8-72":
			var board := s.boards[p]
			if include_rules: options = shift_choices(s,p,c)
			if board.next_magic_slot() >= 0:
				options["部署持续魔法 · %s" % c.card_name] = _play_day_night.bind(s,p,c)
		"M1-122":
			options["破坏全部阵型，抽一张牌"] = _play.bind(s,p,c,_quake.bind(s,p))
	if options.is_empty() and ordinary_continuous(c) and cid not in MENU and c.id not in MENU:
		for slot in s.boards[p].magic_destinations():
			if ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,slot) == Enums.ActionResult.SUCCESS:
				options["部署%s · 魔法区 %d" % [c.card_name,slot+1]] = _place_continuous.bind(s,p,c,slot)
		return options
	if options.is_empty() and G1G2.is_g1g2(c):
		return G1G2.spell_choices(s,p,c)
	return options

static func _place_continuous(s: GameState,p: int,c: CardData,preferred: int = -1) -> Dictionary:
	var slot := s.boards[p].placement_slot(preferred)
	if not legal(s,p,c) or ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,slot) != Enums.ActionResult.SUCCESS: return {}
	if s.boards[p].place_magic(c,slot):
		s.consume_play_source(p,c)
		if c.is_round_unique: s.used["ru_%d_%s" % [p,c.card_name]] = true
		if StoneEntry.is_device(c): return StoneEntry.choices(s,p,c,true)
	return {}

## 913.1。昼夜及刀刃变幻从独立规则入口取得选择。
static func shift_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if PrintDuel.M23Spells.Enchants.blade(c): return PrintDuel.M23Spells.Enchants.shift_options(s,p,c)
	if c.card_type != Enums.CardType.CONTINUOUS_SPELL: return {}
	return preload("res://core/PrintShift.gd").choices(s,p,c)

## 601.8、601.9 仅正常使用进入魔法区触发检索。
static func _play_day_night(s: GameState,p: int,c: CardData) -> Dictionary:
	if not legal(s,p,c): return {}
	var board := s.boards[p]
	var slot := board.next_magic_slot()
	if not board.place_magic(c,slot): return {}
	s.consume_play_source(p,c)
	var wanted := "M8-72" if c.id == "M8-69" else "M8-69"
	var options := {}
	for found: CardData in s.deck[p]:
		if found.id == wanted:
			options["检索并展示「%s」· 加入手牌" % found.card_name] = _search_day_night.bind(s,p,found)
	if options.is_empty(): s.deck[p].shuffle()
	return options

static func _search_day_night(s: GameState,p: int,found: CardData) -> void:
	if found in s.deck[p]:
		s.deck[p].erase(found)
		s.hand[p].append(found)
	s.deck[p].shuffle()

static func _play(s: GameState,p: int,c: CardData,effect: Callable) -> Dictionary:
	if not legal(s,p,c): return {}
	s.consume_play_source(p,c)
	return Draw._finish(s,p,c,PrintDuel.resolve(effect))

static func _mountain(s: GameState,p: int,serial: int) -> Dictionary:
	if not s.can_target_stone(p,serial,p): return {}
	if not s.move_stone_out(p,s.stone_index(p,serial),"hand"): return {}
	var eligible := func(card: CardData) -> bool: return "虚华" in card.subtypes or "空暝" in card.subtypes
	return preload("res://core/M23Look.gd").begin(s,p,6,eligible,1,1,"bottom","stone")

static func _quake(s: GameState,p: int) -> Dictionary:
	for owner in 2:
		preload("res://core/Formations.gd").move_by_effect(s,owner,p,true)
	s.draw_card(p)
	return {}

static func _recover(s: GameState,p: int,serial: int) -> Dictionary:
	return PrintDuel.M1Spells.Ground.recover(s,p,serial)

## 只读的手牌操作提示，优先报告实际阻止使用的条件。
static func hint(s: GameState, p: int, c: CardData) -> String:
	if s.used.has("silence%d" % p): return "本回合不能使用魔法"
	if s.used.has("no_hand:%d" % p): return "当前不能使用手牌"
	if not s.can_pay_hand(p,c): return "法力总数或属性未满足门槛"
	if PrintDuel.EarlySpells.handles(c):
		return PrintDuel.EarlySpells.blocked_hint(s,p,c) if PrintDuel.EarlySpells.choices(s,p,c).is_empty() else ""
	if not ordinary_continuous(c) and c.id not in Runes.PLACED and c.id not in Runes.ATTACHED and c.id not in Draw.IDS: return ""
	if c.id in Draw.IDS: return Draw.blocked(s,p,c)
	if s.sea_blocks_card(p,c): return "命运之海已替代魔法区，无法放置此卡"
	if c.is_sanctuary and s.boards[p].has_sanctuary(): return "我方场上已有圣域"
	if c.card_name in s.boards[p].forbidden_names: return "此卡受到进场限制"
	if c.is_unique_on_field and Runes.Magic.has_named(s,p,c.card_name): return "场上唯一 · 已有同名魔法"
	if c.id in Runes.ATTACHED:
		if Runes.enchant_choices(s,p,c).is_empty(): return "需要一张可结界的战魂（双方均可）"
		return ""
	return ""

static func _rival_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u in s.boards[p].face_up_units() and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and PrintDuel.M1Units.targetable(s,p,c,u,true)

static func _rivals(s: GameState,p: int,c: CardData,u: UnitInstance) -> void:
	u = u.current_target()
	if not legal(s,p,c) or not _rival_target(s,p,c,u): return
	s.consume_play_source(p,c)
	s.send_spell_to_grave(p,c)
	var n := s.stones[p].size()
	if not s.leave_field(u,s.stones[p]) or s.stones[p].size() <= n: return
	# 追踪这次进区的序号。同一实卡换区后再放回，或另一张同名牌，均不替代它。
	if not s.used.has("rival_returns"): s.used.rival_returns = []
	s.used.rival_returns.append({"player":p,"serial":s.stone_id(p,n)})

static func _bowl_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	var b := s.boards[1-p]
	return u in b.face_up_units() and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT \
		and PrintDuel.M1Units.targetable(s,p,c,u,true) and s.boards[p].allows_unit(u.card_data)

static func _transfer(s: GameState,u: UnitInstance,p: int,zone: Enums.ZoneType,slot: int) -> bool:
	var dest := s.boards[p]
	var origin := s.boards[u.owner_id]
	if u not in origin.face_up_units() or not dest.allows_unit(u.card_data) or not dest.is_slot_empty(zone,slot): return false
	var source_row := origin.attack_slots if u.current_zone == ATK else origin.defense_slots
	var target_row := dest.attack_slots if zone == ATK else dest.defense_slots
	# 连续效果读取布局时，单位所在战位与控制者必须一起更新。
	source_row[u.slot_index] = null
	target_row[slot] = u
	if u.original_owner_id < 0: u.original_owner_id = u.owner_id
	u.owner_id = p
	u.current_zone = zone
	u.slot_index = slot
	origin.layout_changed.emit()
	dest.layout_changed.emit()
	return true

static func _bowl(s: GameState,p: int,c: CardData,u: UnitInstance,zone: Enums.ZoneType,slot: int) -> void:
	u = u.current_target()
	if not legal(s,p,c) or not _bowl_target(s,p,c,u): return
	var entry := {"unit":u,"zone":u.current_zone,"slot":u.slot_index,"owner":u.owner_id}
	if not _transfer(s,u,p,zone,slot): return
	s.consume_play_source(p,c)
	s.send_spell_to_grave(p,c)
	u.apply_effect_flag(&"temporary_own_immunity",p)
	if not s.used.has("bowl_returns"): s.used.bowl_returns = []
	s.used.bowl_returns.append(entry)

static func finish_turn(s: GameState) -> void:
	PrintDuel.WesternDestruction.finish_turn(s)
	preload("res://core/JourneyRelics.gd").end_turn(s)
	for transfer: Dictionary in s.used.get("bowl_returns",[]):
		var u: UnitInstance = transfer.unit.current_target()
		var q: int = transfer.owner
		if u.owner_id == q or u not in s.boards[1-q].face_up_units(): continue
		if _transfer(s,u,q,transfer.zone,transfer.slot): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			var slots := s.boards[q].attack_slots if zone == ATK else s.boards[q].defense_slots
			var i := slots.find(null)
			if i >= 0 and _transfer(s,u,q,zone,i): break
	s.used.erase("bowl_returns")
	for entry: Dictionary in s.used.get("rival_returns",[]):
		var p: int = entry.player
		var index := s.stone_index(p,entry.serial)
		if index < 0: continue
		var card: CardData = s.stones[p][index]
		var owner := s.stone_owner(p,index)
		if card.is_extra_deck:
			s.removed[owner].append(s.take_stone(p,index))
			s.queue_banish_trigger(owner,card,"mana")
		else:
			s.hand[owner].append(s.take_stone(p,index))
		if not s.draw_card(p): return
	s.used.erase("rival_returns")
