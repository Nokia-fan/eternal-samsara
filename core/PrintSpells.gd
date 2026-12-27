extends RefCounted

const P3 := preload("res://core/PrintP3.gd")
const Runes := preload("res://core/PrintRunes.gd")
const Draw := preload("res://core/PrintDraw.gd")
const RIVALS := ["P1-83","S8-90","QX-74","SP-40"]
const TimedMagic := preload("res://core/PrintTimedMagic.gd")
const MENU := TimedMagic.PLACED + ["M12-54","M4-69"] + RIVALS + P3.IDS + Draw.IDS + Runes.PLACED + Runes.ATTACHED + ["M2-93","G2-213","M2-94","G2-211","M1-102","M1-103","G2-187","WD-77","M1-109","M1-110","M1-111","M1-117","M1-122","M1-132","M1-133","M1-140","M8-69","M8-72","SP-119","P3-X30","M13-71","M12-55"]
const Damage = preload("res://core/DamageResolver.gd")
const G1G2 = preload("res://core/PrintG1G2.gd")
const StoneEntry = preload("res://core/PrintStoneEntry.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func legal(s: GameState,p: int,c: CardData) -> bool:
	return s.permits_card(p,c) and s.has_spell_source(p,c)

static func choices(s: GameState,p: int,c: CardData,include_rules: bool = true,preferred: UnitInstance = null) -> Dictionary:
	if c.id in Draw.IDS: return Draw.choices(s,p,c)
	if c.id in P3.IDS: return P3.choices(s,p,c,preferred)
	var options := {}
	if not legal(s,p,c): return options
	var cid := CardDatabase.canonical_id(c)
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
	if c.id in Runes.ATTACHED: return Runes.enchant_choices(s,p,c,preferred)
	if c.id in TimedMagic.PLACED or c.id in Runes.PLACED or cid in ["M1-140","SP-119","M4-69","P3-X30","M13-71","M12-55"] or c.id in G1G2.RAINBOW or StoneEntry.is_device(c):
		var slot := s.boards[p].next_magic_slot()
		if ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,slot) == Enums.ActionResult.SUCCESS:
			options["部署%s · 魔法区" % c.card_name] = _place_continuous.bind(s,p,c)
		return options
	match cid:
		"M8-69","M8-72":
			var board := s.boards[p]
			if include_rules: options = shift_choices(s,p,c)
			if board.next_magic_slot() >= 0:
				options["部署持续魔法 · %s" % c.card_name] = _play_day_night.bind(s,p,c,-1,false)
		"M2-93","G2-213","M2-94","G2-211":
			var board := s.boards[p]
			if board.sea_replaces_magic: return {}
			for u: UnitInstance in board.face_up_units(true):
				if _can_enchant(u) and u.allows_enchant(p,c):
					var zone := "攻击" if u.current_zone == ATK else "防守"
					options["结界 · %s区 %d · %s" % [zone,u.slot_index+1,u.card_data.card_name]] = _shield.bind(s,p,c,u)
		"M1-102":
			for owner: int in [1-p,p]:
				for zone: Enums.ZoneType in [ATK,DEF]:
					var row := s.boards[owner].get_attack_units(false) if zone == ATK else s.boards[owner].get_guard_units(false)
					if row.is_empty(): continue
					var label := "%s%s区 · %d 张各受 3 点伤害" % ["己方" if owner == p else "对方","攻击" if zone == ATK else "防守",row.size()]
					options[label] = _play.bind(s,p,c,_burn.bind(s,p,owner,row))
		"M1-103","G2-187","WD-77":
			options["对手受 2 点伤害，本回合禁用魔法"] = _play.bind(s,p,c,_silence.bind(s,p))
		"M1-109":
			for unit: UnitInstance in s.boards[p].face_up_units(true):
				if _is_seafolk_vehicle(unit) and not unit.has_stealth:
					options["保护 · %s · %s区 %d，抽一张牌" % [unit.card_data.card_name,"攻击" if unit.current_zone==ATK else "防守",unit.slot_index+1]] = _play.bind(s,p,c,_protect_vehicle.bind(s,p,unit))
		"M1-110":
			if not _has_seafolk_vehicle(s,p): return {}
			for owner: int in 2:
				for u: UnitInstance in s.boards[owner].face_up_units(true):
					if not u.allows_effect(p,c) or (owner != p and s.boards[owner].immune_to_opponent_magic_effects(u,c)): continue
					var zone := "攻击" if u.current_zone == ATK else "防守"
					options["移回手牌 · %s · %s%s区 %d" % [u.card_data.card_name,"己方" if owner==p else "对方",zone,u.slot_index+1]] = _play.bind(s,p,c,_bounce_draw.bind(s,p,owner,u))
		"M1-111":
			for carrier: UnitInstance in s.boards[p].face_up_units(true):
				if not _is_seafolk_vehicle(carrier): continue
				for owner: int in 2:
					for u: UnitInstance in s.boards[owner].face_up_units(true):
						if u == carrier: continue
						if not u.allows_effect(p,c) or (owner != p and s.boards[owner].immune_to_opponent_magic_effects(u,c)): continue
						var prefix := "收回 %s%d · " % [carrier.card_data.card_name,carrier.slot_index+1]
						options[prefix+"对 %s · %s%s%d 伤害 4" % [u.card_data.card_name,"己方" if owner==p else "对方","攻" if u.current_zone==ATK else "防",u.slot_index+1]] = _play.bind(s,p,c,_carrier_damage.bind(s,p,carrier,owner,u))
		"M1-117":
			for owner: int in 2:
				var board := s.boards[owner]
				for slot: int in board.magic_slots.size():
					var magic: CardData = board.magic_effect_target(slot)
					if magic:
						var effect := _bottom_magic.bind(s,owner,slot,board.magic_generation[slot])
						options["移回卡组底 · %s%d · %s" % ["己方" if owner==p else "对方",slot+1,magic.card_name]] = _play.bind(s,p,c,effect)
		"M1-122":
			options["破坏全部阵型，抽一张牌"] = _play.bind(s,p,c,_quake.bind(s,p))
		"M1-132":
			for i in s.stones[p].size():
				var stone: CardData = s.stones[p][i]
				if "反抗军" in stone.subtypes:
					options["回手 · 法力石%d · %s" % [i+1,stone.card_name]] = _play.bind(s,p,c,_recover.bind(s,p,s.stone_id(p,i)))
		"M1-133":
			for relic: CardData in s.graveyard[p]:
				if "圣骸" not in relic.subtypes or relic.card_type != Enums.CardType.BATTLE_SPIRIT: continue
				if relic.is_unique_on_field and s.boards[p].has_unit_named(relic.card_name): continue
				for zone: Enums.ZoneType in [ATK,DEF]:
					for i in 3:
						if s.boards[p].is_slot_empty(zone,i):
							var label := "%s · %s区 %d" % [relic.card_name,"攻击" if zone == ATK else "防守",i+1]
							options[label] = _play.bind(s,p,c,_revive.bind(s,p,relic,zone,i))
	if options.is_empty() and G1G2.is_g1g2(c):
		return G1G2.spell_choices(s,p,c)
	return options

static func _place_continuous(s: GameState,p: int,c: CardData) -> Dictionary:
	var slot := s.boards[p].next_magic_slot()
	if not legal(s,p,c) or ActionValidator.can_play_card(s,p,c,Enums.ZoneType.MAGIC_ZONE,slot) != Enums.ActionResult.SUCCESS: return {}
	if s.boards[p].place_magic(c,slot):
		s.consume_play_source(p,c)
		if StoneEntry.is_device(c): return StoneEntry.choices(s,p,c,true)
	return {}

## 昼夜变幻是规则效果，只检查变幻门槛，不开放普通持续魔法部署。
static func shift_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if c.id not in ["M8-69","M8-72"] or not s.has_priority(p) or c not in s.hand[p]: return {}
	if s.shift_used(p) or not _m8_shift_legal(s,p,c): return {}
	var old_id := "M8-72" if c.id == "M8-69" else "M8-69"
	var options := {}
	for slot in s.boards[p].magic_slots.size():
		var old: CardData = s.boards[p].magic_slots[slot]
		if old and old.id == old_id:
			options["变幻 · %s → %s · 魔法区%d" % [old.card_name,c.card_name,slot+1]] = _play_day_night.bind(s,p,c,slot,true)
	return options

static func _m8_shift_legal(s: GameState,p: int,c: CardData) -> bool:
	var required := Enums.Element.WATER if c.id == "M8-69" else Enums.Element.FIRE
	return s.mana_zone[p].count(required) >= 1

static func _play_day_night(s: GameState,p: int,c: CardData,slot: int,shifting: bool) -> Dictionary:
	if not shifting and not legal(s,p,c): return {}
	var board := s.boards[p]
	if shifting:
		if board.sea_replaces_magic or slot < 0 or slot >= board.magic_slots.size(): return {}
		if not s.can_resolve_effect_for(p) or c not in s.hand[p] or s.shift_used(p) or not _m8_shift_legal(s,p,c): return {}
		var old: CardData = board.magic_slots[slot]
		var expected := "M8-72" if c.id == "M8-69" else "M8-69"
		if not old or old.id != expected: return {}
		board.remove_magic(slot)
		s.hand[p].append(old)
		s.record_shift(p)
	else:
		slot = board.next_magic_slot()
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
	s.graveyard[p].append(c)
	return effect.call()

static func _burn(s: GameState,source_owner: int,owner: int,row: Array) -> Dictionary:
	for u: UnitInstance in row:
		if u.immune_to_card_effects() or (owner != source_owner and s.boards[owner].immune_to_opponent_magic_effects(u)): continue
		if s.boards[owner].prevents_special_damage(u): continue
		if Damage.deal(s,u,3):
			s.leave_field(u,s.graveyard[owner],null,false,true)
	return Damage.choices(s,0)

static func _silence(s: GameState,p: int) -> Dictionary:
	s.apply_damage_to_player(1-p,2,false,p)
	s.used["silence%d" % (1-p)] = true
	return {}

static func _protect_vehicle(s: GameState,p: int,unit: UnitInstance) -> Dictionary:
	if unit not in s.boards[p].face_up_units(true) or not _is_seafolk_vehicle(unit): return {}
	unit.has_stealth = true
	s.draw_card(p)
	return {}

static func _has_seafolk_vehicle(s: GameState,p: int) -> bool:
	for u: UnitInstance in s.boards[p].face_up_units(true):
		if _is_seafolk_vehicle(u): return true
	return false

static func _is_seafolk_vehicle(u: UnitInstance) -> bool:
	return u.card_data.card_type == Enums.CardType.VEHICLE and "海底人" in u.card_data.subtypes

static func _bounce_draw(s: GameState,p: int,owner: int,u: UnitInstance) -> Dictionary:
	if s.blocks_effect_move(u,p) or u not in s.boards[owner].face_up_units(true): return {}
	s.leave_field(u,s.hand[owner])
	s.draw_card(p)
	return {}

static func _carrier_damage(s: GameState,p: int,carrier: UnitInstance,owner: int,u: UnitInstance) -> Dictionary:
	if not _is_seafolk_vehicle(carrier) or carrier not in s.boards[p].face_up_units(true): return {}
	if not u.allows_effect(p) or (owner != p and s.boards[owner].immune_to_opponent_magic_effects(u)): return {}
	s.leave_field(carrier,s.hand[p])
	if u in s.boards[owner].face_up_units(true) and not s.boards[owner].prevents_special_damage(u) and Damage.deal(s,u,4):
		s.leave_field(u,s.graveyard[owner],null,false,true)
	return Damage.choices(s,0)

static func _bottom_magic(s: GameState,owner: int,slot: int,generation: int) -> Dictionary:
	var host: UnitInstance = s.boards[owner].shield_targets.get(slot)
	if not s.boards[owner].magic_effect_target(slot) or s.boards[owner].magic_generation[slot] != generation: return {}
	var removed := s.boards[owner].remove_magic(slot)
	if host and host.is_destroyed(): s.leave_field(host,s.graveyard[owner],null,false,true)
	if removed: s.deck[owner].push_back(removed)
	return {}

static func _quake(s: GameState,p: int) -> Dictionary:
	for owner in 2:
		var board := s.boards[owner]
		if board.formation_slot:
			# 白皮书 206.5.f：阵型被卡牌效果移动（破坏）时移出游戏
			s.removed[owner].append(board.formation_slot)
			board.formation_slot = null
	s.draw_card(p)
	return {}

static func _revive(s: GameState,p: int,c: CardData,zone: Enums.ZoneType,i: int) -> Dictionary:
	s.boards[p].place_unit(UnitInstance.new(c,p,i,zone),zone,i)
	s.graveyard[p].erase(c)
	s.draw_card(p)
	return {}

static func _recover(s: GameState,p: int,serial: int) -> Dictionary:
	var c := s.take_stone(p,s.stone_index(p,serial))
	if not c: return {}
	s.hand[p].append(c)
	for draw in 2:
		if not s.draw_card(p): return {}
	var options := {}
	for card: CardData in s.hand[p]:
		options["放入法力区 · " + card.card_name] = _replace.bind(s,p,card)
	return options

static func _replace(s: GameState,p: int,c: CardData) -> void:
	if not s.hand[p].has(c): return
	s.hand[p].erase(c)
	s.add_stone(p,c)

static func _can_enchant(u: UnitInstance) -> bool:
	return u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "神眷" in u.card_data.subtypes

static func _shield(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	var board := s.boards[p]
	if not legal(s,p,c) or not _can_enchant(u) or not u.allows_enchant(p,c) or u not in board.face_up_units(true): return {}
	var slot := board.next_magic_slot()
	if not board.place_magic(c,slot): return {}
	s.consume_play_source(p,c)
	board.shield_targets[slot] = u
	var applies_stats := u.can_receive_stat_modifiers()
	board.shield_stat_applied[slot] = applies_stats
	if applies_stats:
		u.current_ap += 1
		u.current_dp += 1
		u.max_dp += 1
	return {}

## 只读的手牌操作提示，优先报告实际阻止使用的条件。
static func hint(s: GameState, p: int, c: CardData) -> String:
	if c.id not in Runes.PLACED and c.id not in Runes.ATTACHED and c.id not in Draw.IDS: return ""
	if s.used.has("silence%d" % p): return "本回合不能使用魔法"
	if not ActionValidator.check_mana_threshold(c,s.mana_zone[p]): return "法力总数或属性未满足门槛"
	if c.id in Draw.IDS: return Draw.blocked(s,p,c)
	if s.boards[p].sea_replaces_magic: return "命运之海限制使用持续魔法"
	if c.card_name in s.boards[p].forbidden_names: return "此卡受到进场限制"
	if c.is_unique_on_field and Runes.Magic.has_named(s,p,c.card_name): return "场上唯一 · 已有同名魔法"
	if c.id in Runes.ATTACHED:
		if Runes.enchant_choices(s,p,c).is_empty(): return "需要一张可结界的战魂（双方均可）"
		return ""
	return ""

static func _rival_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u in s.boards[p].face_up_units() and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and not u.blocks_effect_move() and u.allows_effect(p,c)

static func _rivals(s: GameState,p: int,c: CardData,u: UnitInstance) -> void:
	if not legal(s,p,c) or not _rival_target(s,p,c,u): return
	s.consume_play_source(p,c)
	s.graveyard[p].append(c)
	var n := s.stones[p].size()
	if not s.leave_field(u,s.stones[p]) or s.stones[p].size() <= n: return
	# 追踪这次进区的序号。同一实卡换区后再放回，或另一张同名牌，均不替代它。
	if not s.used.has("rival_returns"): s.used.rival_returns = []
	s.used.rival_returns.append({"player":p,"serial":s.stone_id(p,n),"defense":c.id == "QX-74"})

static func _bowl_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	var b := s.boards[1-p]
	return u in b.face_up_units() and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and not u.blocks_effect_move() and not b.immune_to_opponent_magic_effects(u,c) and s.boards[p].allows_unit(u.card_data)

static func _transfer(s: GameState,u: UnitInstance,p: int,zone: Enums.ZoneType,slot: int) -> bool:
	var dest := s.boards[p]
	var origin := s.boards[u.owner_id]
	if u not in origin.face_up_units() or not dest.allows_unit(u.card_data) or not dest.is_slot_empty(zone,slot): return false
	var old_zone := u.current_zone
	var old_slot := u.slot_index
	if not dest.place_unit(u,zone,slot): return false
	origin.remove_unit(old_zone,old_slot)
	if u.original_owner_id < 0: u.original_owner_id = u.owner_id
	u.owner_id = p
	return true

static func _bowl(s: GameState,p: int,c: CardData,u: UnitInstance,zone: Enums.ZoneType,slot: int) -> void:
	if not legal(s,p,c) or not _bowl_target(s,p,c,u): return
	var entry := {"unit":u,"zone":u.current_zone,"slot":u.slot_index,"owner":u.owner_id}
	if not _transfer(s,u,p,zone,slot): return
	s.consume_play_source(p,c)
	s.graveyard[p].append(c)
	u.temporary_own_immunity = true
	if not s.used.has("bowl_returns"): s.used.bowl_returns = []
	s.used.bowl_returns.append(entry)

static func finish_turn(s: GameState) -> void:
	for transfer: Dictionary in s.used.get("bowl_returns",[]):
		var u: UnitInstance = transfer.unit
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
		if entry.defense:
			var b := s.boards[p]
			var slot := b.defense_slots.find(null)
			if slot < 0 or not b.allows_unit(card): continue
			var returned := UnitInstance.new(card,p,slot,DEF)
			if not b.place_unit(returned,DEF,slot): continue
			s.take_stone(p,index,returned)
		elif card.is_extra_deck:
			s.removed[p].append(s.take_stone(p,index))
			s.queue_banish_trigger(p,card,"mana")
		else:
			s.hand[p].append(s.take_stone(p,index))
		if not s.draw_card(p): return
	s.used.erase("rival_returns")
