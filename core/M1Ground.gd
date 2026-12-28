extends RefCounted

## 法力区进出、替换与墓地放置。两方同卡号可以有多份，公开选择绑定原战位、石序号和墓地副本。
const Units := preload("res://core/M1Units.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const IDS := ["M1-123","M1-124","M1-132","M1-133"]

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	match Units.key(c):
		"M1-123": return _burrow_options(s,p,c,preferred)
		"M1-124": return _swap_options(s,p,c)
		"M1-132": return _rebels(s,p,c)
		"M1-133": return _relics(s,p,c)
	return {}

## 官网调整为回手。「甲系」法力石已经没有特征（206.6.d）。乘员不能单独在场上换区（802.6）。
static func _can_burrow(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u and u in s.boards[p].face_up_units() and "甲系" in u.card_data.subtypes and not u.card_data.id.begins_with("TOKEN-") and Units.targetable(s,p,c,u,true)

static func _burrow_options(s: GameState,p: int,c: CardData,preferred: UnitInstance) -> Dictionary:
	var out := {}
	for u: UnitInstance in s.boards[p].face_up_units():
		if preferred and preferred != u: continue
		if _can_burrow(s,p,c,u):
			var label := "潜地 · %s移到法力区，回合末回手并抽一张牌" % Units.label(p,u)
			out[label] = PrintDuel.M1Spells.cast.bind(s,p,c,_burrow.bind(s,p,c,u))
	return out

static func _burrow(s: GameState,p: int,c: CardData,original: UnitInstance) -> void:
	var target := original.current_target()
	if not _can_burrow(s,p,c,target) or not s.leave_field(target,s.stones[p],null,false,false,p): return
	var serial := s.stone_id(p,s.stones[p].size()-1)
	s.used["return_at_end_stone:%d" % serial] = p
	var draw := "burrow_draw:%d" % p
	s.used[draw] = int(s.used.get(draw,0))+1

## 303.2、303.4、826.3。宣言选择法力石、战魂与空战位。手牌中的甲系卡待结算时指定。
static func _swap_options(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if Units.movement(s,p,c).is_empty(): return out
	for i in s.stones[p].size():
		var serial := s.stone_id(p,i)
		if not Units.can_exchange(s,p,serial,"甲系"): continue
		var label := "替换法力石%d · %s" % [i+1,s.stones[p][i].card_name]
		out[label] = EffectChain.preselect(_move_options.bind(s,p,c,serial,label))
	return out

static func _move_options(s: GameState,p: int,c: CardData,serial: int,title: String) -> Dictionary:
	if not Units.can_exchange(s,p,serial,"甲系") or not PrintDuel.Spells.legal(s,p,c): return {}
	var candidates := Units.movement(s,p,c)
	var out := {}
	for name: String in candidates:
		var action := Units.exchange_hand.bind(s,p,serial,"甲系",_move_and_draw.bind(s,p,candidates[name]))
		out[title+" · "+name] = PrintDuel.M1Spells.cast.bind(s,p,c,action)
	return out

## 「移动战区，并抽一张牌」是替换成功后并列的动作。战魂已丢失时仍执行抽牌。
static func _move_and_draw(s: GameState,p: int,action: Callable) -> void:
	PrintDuel.resolve(action)
	s.draw_card(p)

static func _rebel(s: GameState,p: int,serial: int) -> bool:
	var i := s.stone_index(p,serial)
	return i >= 0 and i < s.mana_zone[p].size() and s.can_target_stone(p,serial,p) and "反抗军" in s.stones[p][i].subtypes

static func _rebels(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for i in s.stones[p].size():
		var serial := s.stone_id(p,i)
		if not _rebel(s,p,serial): continue
		var title := "回手 · 法力石%d · %s" % [i+1,s.stones[p][i].card_name]
		out[title] = PrintDuel.M1Spells.cast.bind(s,p,c,recover.bind(s,p,serial))
	return out

static func recover(s: GameState,p: int,serial: int) -> Dictionary:
	if not _rebel(s,p,serial): return {}
	var i := s.stone_index(p,serial)
	var owner := s.stone_owner(p,i)
	var stone: CardData = s.stones[p][i]
	var before := s.hand[owner].count(stone)
	if not s.move_stone_out(p,i,"hand") or s.hand[owner].count(stone) <= before: return {}
	return s.draw_then(p,2,_place_from_hand.bind(s,p))

static func _place_from_hand(s: GameState,p: int) -> Dictionary:
	var out := {}
	for i in s.hand[p].size():
		var card: CardData = s.hand[p][i]
		out["放入法力区 · 手牌%d · %s" % [i+1,card.card_name]] = _place_stone.bind(s,p,card,i)
	return out

static func _place_stone(s: GameState,p: int,card: CardData,i: int) -> void:
	if i >= s.hand[p].size() or s.hand[p][i] != card: return
	s.hand[p].remove_at(i)
	s.add_stone(p,card,false,false,"hand")

static func _relics(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for i in s.graveyard[p].size():
		var relic: CardData = s.graveyard[p][i]
		if "圣骸" not in relic.subtypes or relic.card_type != Enums.CardType.BATTLE_SPIRIT: continue
		if not s.can_move_grave(p,relic,"field",p) or not s.boards[p].allows_unit(relic): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var title := "%s · %s区 %d · 墓地%d" % [relic.card_name,"攻击" if zone==ATK else "防守",slot+1,i+1]
				out[title] = PrintDuel.M1Spells.cast.bind(s,p,c,_revive.bind(s,p,relic,i,zone,slot))
	return out

static func _revive(s: GameState,p: int,card: CardData,index: int,zone: Enums.ZoneType,slot: int) -> Dictionary:
	var i := Units.index_of(s.graveyard[p],card,index)
	if i < 0: return {}
	return PrintDuel._place_by_effect(s,p,card,s.graveyard[p],zone,slot,false,s.draw_card.bind(p),-1,i)
