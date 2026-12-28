extends RefCounted

## 虚华。824.4 对一次伤害只记录一次防止，915.4 的 X 是此时全部护盾的合计。
const Units := preload("res://core/M1Units.gd")
const Triggers := preload("res://core/FantasyEvents.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")
const Effects := preload("res://core/M1Effects.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func _aura_applies(u: UnitInstance, source: UnitInstance) -> bool:
	return not Fantasy.non_keyword_suppressed(source.duel_state(),source) and u.allows_effect(source.owner_id,source.card_data,false,"automatic")

static func shield_bonus(board: BoardState, u: UnitInstance) -> int:
	var amount := 0
	for ally: UnitInstance in Units.all_units(board):
		var key := Units.key(ally.card_data)
		if key in ["M1-70","M1-73"] and _aura_applies(u,ally):
			amount += 1 if key == "M1-70" else 2
	return amount

static func magic_immune(board: BoardState, u: UnitInstance) -> bool:
	for ally: UnitInstance in Units.all_units(board):
		if Units.key(ally.card_data) == "M1-74" and _aura_applies(u,ally): return true
	return false

## 209.4.f–g。进统一事件队列，保存实际防止时的来源和护盾量，即使随后离场仍能结算。
static func prevented(s: GameState, u: UnitInstance) -> void:
	if not u.card_data or u.card_data.card_type != SPIRIT: return
	var p := u.owner_id
	if Units.key(u.card_data) in ["M1-67","M1-68","M1-69"] and not Triggers.triggers_blocked(s,u):
		s.queue_card_event(p,u.card_data,_choices,{"source":u,"shield":s.boards[p].shield_value_for(u)})
	for ally: UnitInstance in Units.all_units(s.boards[p]):
		if Units.key(ally.card_data) == "M1-74" and not Triggers.triggers_blocked(s,ally):
			s.queue_card_event(p,ally.card_data,_draw_two)

static func _draw_two(s: GameState, event: Dictionary) -> Dictionary:
	return {"鲁西菲尔德 · 我方战魂防止伤害，抽二张牌":_draw.bind(s,event.owner_id)}

static func _draw(s: GameState, p: int) -> void:
	s.draw_batch(p,2)

static func _choices(s: GameState, event: Dictionary) -> Dictionary:
	var source: UnitInstance = event.source
	var p: int = event.owner_id
	var amount: int = event.shield
	var choices := {}
	match Units.key(event.card):
		"M1-67":
			for q: int in [1-p,p]:
				if not DamageResolver.player_target(s,q,source): continue
				var label := "神圣伤害 %d · %s玩家" % [amount,"对方" if q!=p else "己方"]
				choices[label] = DamageResolver.from_unit_to_player.bind(s,q,amount,source)
			for q: int in [1-p,p]:
				for target: UnitInstance in _spirits(s,p,event.card,q):
					var label := "神圣伤害 %d · %s" % [amount,Units.label(p,target)]
					choices[label] = PrintDuel._hit.bind(s,target,amount,false,source)
		"M1-68":
			for q: int in [1-p,p]:
				if s.deck[q].is_empty() or (q!=p and Triggers.protects_player_and_deck(s,q,event.card)): continue
				var label := "移出%s卡组顶端 %d 张牌" % ["对方" if q!=p else "己方",amount]
				choices[label] = _exile.bind(s,p,q,event.card,amount)
		"M1-69":
			for i in s.hand[p].size():
				var c: CardData = s.hand[p][i]
				if not _fits_hand(s,p,c) or not s.boards[p].allows_unit(c): continue
				for z: Enums.ZoneType in [ATK,DEF]:
					for slot in 3:
						if not s.boards[p].is_slot_empty(z,slot): continue
						var label := "放置虚华战魂 %s · 手牌%d · %s区%d，然后抽一张牌" % [c.card_name,i+1,"攻击" if z==ATK else "防守",slot+1]
						choices[label] = _place.bind(s,p,c,i,z,slot)
	if not choices.is_empty(): choices["不发动 · "+event.card.card_name] = Effects.skip
	return choices

static func _spirits(s: GameState, p: int, c: CardData, side: int) -> Array[UnitInstance]:
	var targets: Array[UnitInstance] = []
	for target: UnitInstance in Units.all_units(s.boards[side]):
		if target.card_data.card_type == SPIRIT and Units.targetable(s,p,c,target):
			targets.append(target)
	return targets

static func _exile(s: GameState, p: int, q: int, c: CardData, amount: int) -> void:
	if q!=p and Triggers.protects_player_and_deck(s,q,c): return
	for i in mini(amount,s.deck[q].size()):
		if not s.move_card_to_removed(q,s.deck[q][0],"deck",0): break

static func _fits_hand(s: GameState, p: int, c: CardData) -> bool:
	return c.card_type == SPIRIT and "虚华" in c.subtypes and s.hand_total(p,c) <= 4

static func _place(s: GameState, p: int, c: CardData, i: int, z: Enums.ZoneType, slot: int) -> Dictionary:
	if not _fits_hand(s,p,c): return {}
	return PrintDuel._place_by_effect(s,p,c,s.hand[p],z,slot,false,s.draw_card.bind(p),-1,i)

## 天堂信标。818.1 X 可为0。303.2、826.3 先指定全部墓地卡及敌方战魂，入链不会提前移牌。
static func activation(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var board := s.boards[p]
	var choices := {}
	if not _spirits(s,p,u.card_data,1-p).is_empty():
		var count := 0
		for c: CardData in s.graveyard[p]:
			if s.can_move_grave(p,c,"deck",p): count += 1
		for n in range(count+1):
			var label := "起动 · 返底 %d 张墓地卡并造成 %d 点神圣伤害" % [n,n]
			choices[label] = EffectChain.preselect(_select.bind(s,u,n,[]))
	var out := Units.activation(s,u,"grave",choices)
	var sentry := CardDatabase.get_card("M1-66")
	if not s.deck_immune_to_activation(p) and not s.deck[p].is_empty() and (null in board.attack_slots or null in board.defense_slots) and board.allows_unit(sentry) and s.can_enter_from(p,sentry,"deck"):
		var search := {"起动 · 检视卡组，检索灵光戒卫并放置进战区":_search.bind(s,p)}
		out.merge(Units.activation(s,u,"search",search))
	return out

static func _select(s: GameState, u: UnitInstance, count: int, picked: Array) -> Dictionary:
	return s.with_effect_scope("activation",u.owner_id,_targets.bind(s,u,count,picked))

static func _targets(s: GameState, u: UnitInstance, count: int, picked: Array) -> Dictionary:
	var p := u.owner_id
	var choices := {}
	var positions := PackedStringArray()
	for item: Dictionary in picked: positions.append(str(item.i+1))
	if picked.size() == count:
		var detail := "墓地顺序 "+",".join(positions) if count else "返底0张"
		for target: UnitInstance in _spirits(s,p,u.card_data,1-p):
			var label := "神圣伤害 %d · %s · %s" % [count,Units.label(p,target),detail]
			choices[label] = _settle.bind(s,u,picked,target)
		return choices
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if str(i+1) in positions or not s.can_move_grave(p,c,"deck",p): continue
		var label := "返底第%d张 · 墓地%d · %s" % [picked.size()+1,i+1,c.card_name]
		choices[label] = EffectChain.preselect(_select.bind(s,u,count,picked+[{"i":i,"card":c}]))
	return choices

static func _settle(s: GameState, u: UnitInstance, picked: Array, target: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var valid: Array[int] = []
	var returned: Array[CardData] = []
	for item: Dictionary in picked:
		var i := Units.index_of(s.graveyard[p],item.card,item.i)
		if i < 0 or i in valid or not s.can_move_grave(p,item.card,"deck",p): continue
		valid.append(i)
		returned.append(item.card)
	valid.sort()
	valid.reverse()
	for i: int in valid: s.graveyard[p].remove_at(i)
	s.deck[p].append_array(returned)
	s.refresh_print_effects()
	# 303.5、826.2 前段即使丢失部分对象，仍使其余对象返底，但不造成伤害。
	if returned.size() != picked.size(): return {}
	target = target.current_target()
	if not target or target not in _spirits(s,p,u.card_data,1-p): return {}
	return PrintDuel._hit(s,target,picked.size(),true,u)

## 303.4。进场位置在检视时选择。没有命中时仍必须洗牌。
static func _search(s: GameState, p: int) -> Dictionary:
	var choices := {}
	if s.deck_immune_to_activation(p): return choices
	for i in s.deck[p].size():
		var c: CardData = s.deck[p][i]
		if c.card_name != "灵光戒卫" or c.card_type != SPIRIT or not s.can_enter_from(p,c,"deck"): continue
		if not s.boards[p].allows_unit(c): continue
		for z: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(z,slot): continue
				var label := "灵光戒卫 · %s · 放置进%s区%d" % [c.id,"攻击" if z==ATK else "防守",slot+1]
				choices[label] = PrintDuel._place_by_effect.bind(s,p,c,s.deck[p],z,slot,false,_shuffle.bind(s,p),-1,i)
	if choices.is_empty(): _shuffle(s,p)
	return choices

static func _shuffle(s: GameState, p: int) -> void:
	s.deck[p].shuffle()
