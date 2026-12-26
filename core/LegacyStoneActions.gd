extends RefCounted

## 旧卡未使用「灵石」标记，逐编号核对「处于法力石状态」等限定。
## 不用复刻关联代替本版卡文，如 KS-59 与 M5-68、AS-04 与 S8-73。
const IDS := ["AS-04","AS-72","FH-105","FH-114","FH-60","KS-18","KS-19","KS-20","KS-40","KS-59","MR-12","QX-65","SA-22","ST3-07","ST3-18"]
const DEF := Enums.ZoneType.DEFENSE_ZONE
const ATK := Enums.ZoneType.ATTACK_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE
const WATER := Enums.Element.WATER
const EARTH := Enums.Element.EARTH
const FIRE := Enums.Element.FIRE
const LIGHT := Enums.Element.LIGHT
const DARK := Enums.Element.DARK
const COLORS := ["火","水","风","地","光","暗"]

static func choices(s: GameState, p: int, serial: int, c: CardData) -> Dictionary:
	var board := s.boards[p]
	var mana := s.mana_zone[p]
	var out := {}
	match c.id:
		"AS-04": return PrintDuel.Stones.Attachments.choices(s,p,serial,c)
		"SA-22","ST3-18","KS-59":
			if not board.allows_unit(c): return {}
			if c.id == "KS-59":
				if mana.size() < 5 or mana.count(DARK) < 2 or not PrintDuel.Stones._has_fairy(s,p,true): return {}
			elif mana.count(EARTH) < 3: return {}
			for zone: Enums.ZoneType in [DEF,ATK]:
				if zone == ATK and c.id != "KS-59": continue
				for slot in 3:
					if board.is_slot_empty(zone,slot):
						var label := "移动至%s区%d" % ["攻击" if zone == ATK else "防守",slot+1]
						if c.id == "KS-59": label += " · 自身受 4 点伤害，检视牌库"
						out[label] = PrintDuel.Stones._move.bind(s,p,serial,c,zone,slot)
		"QX-65","FH-105":
			if c.id == "FH-105" and p != s.active_player_id: return {}
			for color in COLORS.size():
				if c.id == "QX-65" and color != FIRE: continue
				out["此石本回合产生%s属性法力" % COLORS[color]] = s.change_stone_color.bind(p,serial,color)
		"KS-20":
			out["放回卡组底 · 保护周瑜并抽一张牌"] = _protect_zhou.bind(s,p,serial)
		"KS-40":
			for ally: UnitInstance in board.face_up_units():
				if not _valid(s,p,ally) or not ("植物" in ally.card_data.subtypes or "精灵" in ally.card_data.subtypes): continue
				for other: UnitInstance in board.face_up_units():
					if not _valid(s,p,other) or not _can_transfer(s,ally,other): continue
					var label := "%s 的下一次伤害由 %s 承受" % [PrintDuel.Stones._label(p,ally),PrintDuel.Stones._label(p,other)]
					out[label] = _transfer.bind(s,p,ally,other)
		"FH-60": return battle_choices(s,p,serial,c)
		"AS-72","KS-18","KS-19","ST3-07","MR-12","FH-114":
			if c.id == "AS-72" and mana.count(EARTH) < 2: return {}
			if c.id == "KS-19" and (s.active_player_id == p or s.current_phase != Enums.Phase.DRAW): return {}
			if c.id == "FH-114" and (FIRE not in mana or LIGHT not in mana): return {}
			if c.id == "MR-12" and _songs(s,p).is_empty(): return {}
			for side: int in [1-p,p]:
				for target: UnitInstance in s.boards[side].face_up_units():
					var effect := _target_effect(s,p,target,c)
					if effect.is_empty(): continue
					out[PrintDuel.Stones._label(p,target)+" · "+effect] = _apply.bind(s,p,serial,c,target)
	return out

static func _valid(s: GameState, p: int, u: UnitInstance, kind: int = SPIRIT) -> bool:
	return u != null and u in s.boards[u.owner_id].face_up_units() and u.card_data.card_type == kind and u.allows_effect(p,null,true)

static func _target_effect(s: GameState, p: int, u: UnitInstance, c: CardData) -> String:
	if not _valid(s,p,u,VEHICLE if c.id == "KS-19" else SPIRIT): return ""
	var color := u.temporary_element if u.temporary_element >= 0 else int(u.card_data.primary_element)
	match c.id:
		"AS-72":
			if u.can_receive_stat_modifiers(): return "破坏此石，放置攻击力 -1 指示物"
		"KS-18":
			if u.owner_id == p and color == WATER and "豪杰" in u.card_data.subtypes: return "本回合获得防守"
		"KS-19":
			if color == WATER: return "本回合不能被攻击"
		"ST3-07":
			if u.owner_id == p and color == FIRE and "豪杰" in u.card_data.subtypes and u.can_receive_stat_modifiers():
				return "破坏此石，本回合 +2/+2"
		"MR-12": return "舍弃一张歌魔法，令其失去效果"
		"FH-114":
			if u.card_data.total_cost <= 5 and not s.boards[u.owner_id].prevents_special_damage(u): return "破坏此石，造成 3 点火焰伤害"
	return ""

static func _apply(s: GameState, p: int, serial: int, c: CardData, u: UnitInstance) -> Dictionary:
	if _target_effect(s,p,u,c).is_empty(): return {}
	match c.id:
		"AS-72":
			if PrintDuel.Stones._destroy(s,p,serial): u.current_ap -= 1
		"KS-18": u.temporary_defense = true
		"KS-19": u.has_stealth = true
		"ST3-07": PrintDuel._m1_apply_temp_stats(s,u,2,2)
		"FH-114": PrintDuel.Stones._thunder(s,p,serial,u)
		"MR-12":
			var options := {}
			for song: CardData in _songs(s,p):
				options["舍弃 · " + song.card_name] = _silence.bind(s,p,u,song)
			return options
	return {}

static func _songs(s: GameState, p: int) -> Array[CardData]:
	var out: Array[CardData] = []
	for card: CardData in s.hand_for_stone(p):
		if card.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: continue
		# KS、MR、ST 的部分特征字段保留了旧表的法力色附注。
		for tag: String in card.subtypes:
			if tag == "歌" or tag.begins_with("特征:歌(法力色:"):
				out.append(card)
				break
	return out

static func _silence(s: GameState, p: int, target: UnitInstance, song: CardData) -> void:
	if _valid(s,p,target) and song in _songs(s,p) and s.discard_card(p,song):
		target.suppress_effects_this_turn()
		if target.is_destroyed(): s.leave_field(target,s.graveyard[target.owner_id])

static func _protect_zhou(s: GameState, p: int, serial: int) -> void:
	var card := s.take_stone(p,s.stone_index(p,serial))
	if not card: return
	s.deck[p].append(card)
	for ally: UnitInstance in s.boards[p].face_up_units():
		if _valid(s,p,ally) and "周瑜" in ally.card_data.card_name: ally.has_stealth = true
	s.draw_card(p)

static func _can_transfer(s: GameState, target: UnitInstance, receiver: UnitInstance) -> bool:
	var next := receiver
	while next and next != target: next = s.damage_transfers.get(next)
	return next == null

static func _transfer(s: GameState, p: int, ally: UnitInstance, other: UnitInstance) -> void:
	if not _valid(s,p,ally) or not _valid(s,p,other) or not _can_transfer(s,ally,other): return
	if "植物" in ally.card_data.subtypes or "精灵" in ally.card_data.subtypes:
		s.damage_transfers[ally] = other

## 仅有攻击声明后的实际战斗对象可被魔导地雷或撼天雷的第二个效果选取。
static func battle_choices(s: GameState, p: int, serial: int, c: CardData) -> Dictionary:
	if not s.battle_attacker: return {}
	var out := {}
	if c.id == "FH-114":
		if s.mana_zone[p].count(LIGHT) < 2 or FIRE not in s.mana_zone[p]: return {}
		if not s.boards[p].has_card_name_containing("宙斯",true): return {}
	for u: UnitInstance in [s.battle_attacker,s.battle_defender]:
		if not _valid(s,p,u): continue
		var label := PrintDuel.Stones._label(p,u)
		if c.id == "FH-60":
			if u == s.battle_attacker and not s.boards[u.owner_id].prevents_special_damage(u):
				out[label+" · 破坏此石，对攻击战魂造成 2 点伤害"] = _battle_hit.bind(s,p,serial,u,false)
		elif c.id == "FH-114" and u.card_data.total_cost <= 5:
			out[label+" · 破坏此石，破坏战斗中的战魂"] = _battle_hit.bind(s,p,serial,u,true)
	return out

static func _battle_hit(s: GameState, p: int, serial: int, u: UnitInstance, destroy: bool) -> void:
	if not _valid(s,p,u) or u not in [s.battle_attacker,s.battle_defender]: return
	if destroy and u.card_data.total_cost > 5: return
	if not destroy and (s.battle_attacker != u or s.boards[u.owner_id].prevents_special_damage(u)): return
	if not PrintDuel.Stones._destroy(s,p,serial): return
	if destroy: s.leave_field(u,s.graveyard[u.owner_id],null,false,true)
	else: PrintDuel._hit(s,u,2,false)

## 保存实际攻守双方供战斗限定的灵石查询。没有合法选项时不增加响应步骤。
static func begin_battle(s: GameState, attacker: UnitInstance, kind: Enums.TargetType, slot: int, interceptor: UnitInstance = null, automatic: bool = true) -> bool:
	if not s.print_mode or s.battle_attacker or not attacker: return false
	var has_card := false
	for p in 2:
		for stone: CardData in s.stones[p]:
			if stone.id in ["FH-60","FH-114"]:
				has_card = true
				break
	if not has_card or ActionValidator.can_declare_attack(s,attacker,kind,slot) != Enums.ActionResult.SUCCESS: return false
	s.battle_attacker = attacker
	s.battle_defender = CombatResolver.defense_redirect(s,attacker,kind,slot) if automatic else interceptor
	if not s.battle_defender and kind != Enums.TargetType.PLAYER:
		var enemy := s.boards[1-attacker.owner_id]
		s.battle_defender = enemy.defense_slots[slot] if kind == Enums.TargetType.DEFENSE_ZONE else enemy.attack_slots[slot]
	for p in 2:
		for i in s.stones[p].size():
			var stone: CardData = s.stones[p][i]
			if stone.id not in ["FH-60","FH-114"]: continue
			var serial := s.stone_id(p,i)
			var key := PrintDuel.Stones._key(p,serial,stone) + ("_battle" if stone.id == "FH-114" else "")
			if not s.used.has(key) and not battle_choices(s,p,serial,stone).is_empty(): return true
	s.battle_attacker = null
	s.battle_defender = null
	return false

static func end_battle(s: GameState, kind: Enums.TargetType, slot: int, original: UnitInstance) -> bool:
	var attacker := s.battle_attacker
	var defender := s.battle_defender
	s.battle_attacker = null
	s.battle_defender = null
	if s.is_game_over or not attacker or attacker not in s.boards[attacker.owner_id].face_up_units(): return false
	var enemy := s.boards[1-attacker.owner_id]
	var valid := ActionValidator.can_declare_attack(s,attacker,kind,slot) == Enums.ActionResult.SUCCESS
	if kind != Enums.TargetType.PLAYER:
		var row := enemy.defense_slots if kind == Enums.TargetType.DEFENSE_ZONE else enemy.attack_slots
		valid = valid and row[slot] == original
	if defender and defender not in enemy.get_guard_units() + enemy.get_attack_units(): valid = false
	if not valid: attacker.record_attack()
	return valid
