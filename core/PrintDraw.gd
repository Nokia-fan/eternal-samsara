extends RefCounted

## 卡组和手牌是非公开区域。303.4.b 在连锁结算时才提供选牌，检视与展示分开。
const TRADE_WIND := ["G1-25","WD-88","S11-A18","S8-87","S9-69","ST2-48","S7-86"]
const IDS := ["S11-C00","G1-52","G1-77","G1-78","M3-96","G2-219","S9-111","FH-104"] + TRADE_WIND
const Magic := preload("res://core/FieldMagic.gd")
const LABELS := {
	"G1-25":"抽二张，然后选择舍弃一张手牌",
	"WD-88":"抽二张，然后选择舍弃一张手牌",
	"S11-A18":"抽二张，然后选择舍弃一张手牌",
	"S8-87":"抽二张，然后选择舍弃一张手牌",
	"S9-69":"抽二张，然后选择舍弃一张手牌",
	"ST2-48":"抽二张，然后选择舍弃一张手牌",
	"S7-86":"抽二张，然后选择舍弃一张手牌",
	"S11-C00":"展示四张不同名的符文魔法加入手牌，洗牌",
	"G1-52":"检视顶三张，选一张入手，其余排回卡组底",
	"G1-77":"我方受3点黑暗伤害，抽2张",
	"G1-78":"舍弃卡组顶2张，然后抽1张",
	"M3-96":"结算时手牌不足2张抽2张，否则抽1张",
	"G2-219":"结算时手牌不足2张抽2张，否则抽1张",
	"S9-111":"舍弃其余全部手牌（至少2张），检索一张入手，洗牌",
	"FH-104":"按我方天使数量选择抽牌数，再少弃一张"
}

static func angel_count(s: GameState, p: int) -> int:
	var total := 0
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "天使" in u.card_data.subtypes: total += 1
	return total

static func blocked(s: GameState, p: int, c: CardData) -> String:
	if c.is_round_unique and s.used.has("ru_%d_%s" % [p,c.card_name]): return "本回合已经使用过同名牌"
	if c.id == "FH-104" and angel_count(s,p) == 0: return "需要我方场上有特征为「天使」的战魂"
	return ""

static func choices(s: GameState, p: int, c: CardData) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c) or not blocked(s,p,c).is_empty(): return {}
	return {LABELS[c.id]:_cast.bind(s,p,c)}

static func _cast(s: GameState, p: int, c: CardData) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	if not s.effect_chain.is_resolving and not blocked(s,p,c).is_empty(): return {}
	s.consume_play_source(p,c)
	if c.is_round_unique: s.used["ru_%d_%s" % [p,c.card_name]] = true
	if c.id in TRADE_WIND:
		return _finish(s,p,c,s.draw_then(p,2,_trade_wind_discard.bind(s,p)))
	var follow := {}
	match c.id:
		"G1-77":
			s.apply_damage_to_player(p,3,false,p)
			follow = s.draw_then(p,2)
		"G1-78":
			# 826.1 只有先完整舍弃两张，才执行「然后」的抽牌。
			var discarded := 0
			for i in 2:
				if not s.deck[p].is_empty() and s.discard_card(p,s.deck[p][0],"deck"): discarded += 1
			if discarded == 2: follow = s.draw_then(p,1)
		"M3-96","G2-219":
			follow = s.draw_then(p,1 if s.hand[p].size() >= 2 else 2)
		"S11-C00":
			follow = _search(s,p,{},4)
		"S9-111":
			if s.hand[p].size() >= 2:
				for card: CardData in s.hand[p].duplicate(): s.discard_card(p,card)
				follow = _search(s,p,{},1)
		"G1-52":
			follow = _dream(s,p)
		"FH-104":
			# X 不是费用。按效果结算时仍在场的天使给出可抽数量。
			for x in range(angel_count(s,p),0,-1):
				follow["抽%d张，舍弃%d张手牌" % [x,x-1]] = _grace.bind(s,p,x)
	return _finish(s,p,c,follow)

## 305.2 最后一个选择完成后才送墓。旧按钮不能重复领取后续步骤。
static func _finish(s: GameState, p: int, c: CardData, choices_left: Dictionary) -> Dictionary:
	if choices_left.is_empty() or s.is_game_over:
		s.send_spell_to_grave(p,c)
		return {}
	var out := {}
	for label: String in choices_left:
		out[label] = _step.bind(s,p,c,choices_left,label)
	return out

static func _step(s: GameState, p: int, c: CardData, choices_left: Dictionary, label: String) -> Dictionary:
	if not choices_left.has(label) or s.is_game_over: return {}
	var next: Callable = choices_left[label]
	choices_left.clear()
	return _finish(s,p,c,PrintDuel.resolve(next))

static func _search(s: GameState, p: int, names: Dictionary, count: int) -> Dictionary:
	var out := {}
	if names.size() < count:
		for c: CardData in s.deck[p]:
			if names.has(c.card_name): continue
			if count == 4 and ("符文" not in c.subtypes or not Magic.is_spell(c)): continue
			var verb := "展示符文 %d/4" % (names.size()+1) if count == 4 else "检视 · 加入手牌"
			out["%s · %s  %s" % [verb,c.id,c.card_name]] = _take.bind(s,p,c,names,count)
	if out.is_empty(): s.deck[p].shuffle()
	return out

static func _take(s: GameState, p: int, c: CardData, names: Dictionary, count: int) -> Dictionary:
	if c not in s.deck[p] or names.has(c.card_name): return {}
	s.deck[p].erase(c)
	s.hand[p].append(c)
	if count == 4: s.card_revealed.emit(p,c)
	names[c.card_name] = true
	return _search(s,p,names,count)

static func _dream(s: GameState, p: int) -> Dictionary:
	var out := {}
	var top: Array = s.deck[p].slice(0,3)
	for i in top.size():
		out["检视 · 第%d张入手 · %s" % [i+1,top[i].card_name]] = _take_top.bind(s,p,top,i)
	return out

static func _take_top(s: GameState, p: int, top: Array, index: int) -> Dictionary:
	if s.deck[p].slice(0,3) != top: return {}
	for i in top.size(): s.deck[p].pop_front()
	s.hand[p].append(top.pop_at(index))
	if top.size() < 2 or top[0] == top[1]:
		s.deck[p].append_array(top)
		return {}
	# 同名异号不能互相覆盖。只有会混淆时才补印号。
	var left: String = top[0].card_name
	var right: String = top[1].card_name
	if left == right:
		left += "（%s）" % top[0].id
		right += "（%s）" % top[1].id
	return {
		"检视 · 依次放回底部 · %s → %s" % [left,right]:s.deck[p].append_array.bind(top),
		"检视 · 依次放回底部 · %s → %s" % [right,left]:s.deck[p].append_array.bind([top[1],top[0]])
	}

static func _grace(s: GameState, p: int, x: int) -> Dictionary:
	return s.draw_then(p,x,_discard.bind(s,p,x-1))

static func _trade_wind_discard(s: GameState, p: int) -> Dictionary:
	var choices := {}
	for index in s.hand[p].size():
		var card: CardData = s.hand[p][index]
		var label := EffectChain.private_detail("舍弃一张手牌","手牌%d · %s" % [index+1,card.card_name])
		choices[label] = s.discard_card.bind(p,card,"hand",index)
	return choices

static func _discard(s: GameState, p: int, left: int) -> Dictionary:
	var out := {}
	if left <= 0 or s.is_game_over: return out
	for card: CardData in s.hand[p]:
		out["舍弃手牌（还需%d张） · %s" % [left,card.card_name]] = _discard_one.bind(s,p,card,left)
	return out

static func _discard_one(s: GameState, p: int, card: CardData, left: int) -> Dictionary:
	if not s.discard_card(p,card): return {}
	return _discard(s,p,left-1)
