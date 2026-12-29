extends RefCounted

## 沙怒离场与木灵起动。选择公开对象时保留实际单位和法力石的本次进区编号。
const Units := preload("res://core/M1Units.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

## 303.4、406.1。捕风先选是否检视，确认后才读取牌顶六张。
static func inspect(s: GameState, p: int) -> Dictionary:
	if s.deck_immune_to_effect(p): return {}
	var choices := {}
	var names := PackedStringArray()
	var top := s.deck[p].slice(0,6)
	for i in top.size():
		var c: CardData = top[i]
		names.append(c.card_name)
		if "沙怒" not in c.subtypes: continue
		choices["第%d张 · %s · 放置进法力区后洗牌" % [i+1,c.card_name]] = _place.bind(s,p,i,c)
	var detail := "检视 · %s" % "、".join(names)
	if choices.is_empty(): return {EffectChain.private_detail("没有沙怒卡，洗牌",detail):_shuffle.bind(s,p)}
	var result := {}
	for title: String in choices: result[EffectChain.private_detail(title,detail)] = choices[title]
	return result

static func _place(s: GameState, p: int, i: int, c: CardData) -> void:
	if s.deck_immune_to_effect(p) or i < 0 or i >= mini(s.deck[p].size(),6) or s.deck[p][i] != c or "沙怒" not in c.subtypes: return
	s.deck[p].remove_at(i)
	s.add_stone(p,c,false,false,"deck")
	_shuffle(s,p)

static func _shuffle(s: GameState, p: int) -> void:
	s.deck[p].shuffle()

## 404.2、918.1。跳雷和沙蚯在法力区起动，法力石来源的免疫须在宣言和结算时检查。
static func fits(s: GameState, p: int, c: CardData, target: UnitInstance) -> bool:
	if not target or target.card_data.card_type != SPIRIT or target not in Units.all_units(s.boards[target.owner_id]): return false
	if Units.key(c) == "M1-42" and target.current_zone != Enums.ZoneType.ATTACK_ZONE: return false
	return target.allows_effect(p,c,true)

static func strike(s: GameState, source: UnitInstance, target: UnitInstance) -> Dictionary:
	if not target: return {}
	var c := source.card_data
	if not fits(s,source.owner_id,c,target): return {}
	if DamageResolver.deal(s,target,30 if Units.key(c) == "M1-42" else 3,source):
		Units.leave(s,target,s.graveyard[target.owner_id],source,true)
	return DamageResolver.choices(s,0)

## 蒲公英公主只认拥有者为我方的场上魔法，不认连锁、手牌或法力区的同名牌。
static func magic(s: GameState, p: int, c: CardData) -> void:
	if not c or c.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] or "木灵" not in c.subtypes: return
	for ally: UnitInstance in Units.all_units(s.boards[p]):
		if Units.key(ally.card_data) != "M1-44" or ally.effects_suppressed_this_turn: continue
		s.queue_card_event(p,c,_wood_magic)

static func _wood_magic(s: GameState, event: Dictionary) -> Dictionary:
	var c: CardData = event.card
	var p: int = event.owner_id
	if c not in s.graveyard[p] or not s.can_move_grave(p,c): return {}
	return {
		"离场触发 · 将木灵魔法 %s 放置进法力区" % c.card_name:_place_wood.bind(s,p,c),
		"不发动 · 木灵魔法留在墓地 · %s" % c.card_name:skip
	}

static func _place_wood(s: GameState, p: int, c: CardData) -> void:
	if c not in s.graveyard[p] or not s.can_move_grave(p,c): return
	s.graveyard[p].erase(c)
	s.add_stone(p,c,false,false,"grave")

static func skip() -> void:
	pass

static func guard(s: GameState, u: UnitInstance) -> Dictionary:
	var choices := {}
	var p := u.owner_id
	var bonus := 2 if Units.key(u.card_data) == "M1-45" else -2
	for target: UnitInstance in Units.all_units(s.boards[p]):
		if target.card_data.card_type != SPIRIT or not target.can_receive_stat_modifiers(): continue
		if not Units.targetable(s,p,u.card_data,target): continue
		var title := "本回合 %+d/%+d · %s" % [bonus,-bonus,Units.label(p,target).trim_prefix("己方")]
		if choices.has(title): title += " · 乘员%d" % choices.size()
		choices[title] = _modify.bind(s,p,u.card_data,target,bonus)
	return Units.activation(s,u,"guard",choices)

static func _modify(s: GameState, p: int, c: CardData, target: UnitInstance, bonus: int) -> void:
	target = target.current_target()
	if target.owner_id != p or target.card_data.card_type != SPIRIT or not Units.targetable(s,p,c,target): return
	PrintDuel._m1_apply_temp_stats(s,target,bonus,-bonus,c)

static func mother(s: GameState, u: UnitInstance) -> Dictionary:
	var choices := {}
	var p := u.owner_id
	for i in mini(s.stones[p].size(),s.mana_zone[p].size()):
		var c: CardData = s.stones[p][i]
		if "木灵" not in c.subtypes: continue
		choices["起动 · 将木灵法力石%d %s 移回手牌" % [i+1,c.card_name]] = _return.bind(s,p,s.stone_id(p,i),c)
	return Units.activation(s,u,"mother",choices,3)

static func _return(s: GameState, p: int, serial: int, c: CardData) -> void:
	var i := s.stone_index(p,serial)
	if i < 0 or s.stones[p][i] != c or "木灵" not in c.subtypes: return
	s.move_stone_out(p,i,"hand")
