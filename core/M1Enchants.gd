extends RefCounted

## 802.8、804.6。施放、其他卡放置、基础卡替换共用印刷的结界条件。
const Units := preload("res://core/M1Units.gd")
const Costs := preload("res://core/HandCost.gd")
const Magic := preload("res://core/FieldMagic.gd")
const A := preload("res://core/M23Actions.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ATK := Enums.ZoneType.ATTACK_ZONE
const IDS := ["M1-114","M1-120","M1-121","M1-126","M1-131","M1-139","M1-141"]

static func handles(c: CardData) -> bool:
	return c and Units.key(c) in IDS

static func valid_host(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if not u or not u.card_data or u.card_data.card_type != SPIRIT: return false
	if not u.allows_enchant(p,c) or not Units.targetable(s,p,c,u): return false
	match Units.key(c):
		"M1-114": return u.owner_id == p and "羽系" in u.card_data.subtypes
		"M1-120","M1-121": return u.owner_id == p
		"M1-126": return true
		# M1-131 限我方。另版 S9-107、S11-D19 印「场上」。
		"M1-131": return u.owner_id == p or c.id in ["S9-107","S11-D19"]
		"M1-139": return u.owner_id == p and "吸血鬼" in u.card_data.subtypes
		"M1-141": return u.owner_id != p
	return false

static func arrived(s: GameState,p: int,c: CardData) -> void:
	if Costs.muted(s): return
	match Units.key(c):
		"M1-114": s.queue_card_event(p,c,_draw)
		"M1-120","M1-121":
			if not Units.movement(s,p,c,p).is_empty(): s.queue_card_event(p,c,_move)

static func _draw(s: GameState,e: Dictionary) -> Dictionary:
	return {e.card.card_name+" · 抽一张牌":s.draw_card.bind(e.owner_id)}

static func _move(s: GameState,e: Dictionary) -> Dictionary:
	return A.optional(Units.movement(s,e.owner_id,e.card,e.owner_id),"保留原战区")

## 209.6.d、914.2、915.2–4。失去魔法效果、失去战魂效果、失去修正各自检定。
## 护盾与虔诚授予战魂，禁攻与防止特殊伤害直接来自结界本身。
static func aura(s: GameState,u: UnitInstance,muted: bool) -> Vector2i:
	u.enchanted_shield = 0
	u.devout_by_magic = false
	u.rooted_by_magic = false
	u.enchanted_special_ward = false
	var bonus := Vector2i.ZERO
	if muted or u.card_data.card_type != SPIRIT: return bonus
	bonus.x += preload("res://core/M1Field.gd").nightmare(s,u)
	for e: Dictionary in u.attached_enchantments:
		var c: CardData = e.card
		if not handles(c) or not Units.targetable(s,e.owner_id,c,u): continue
		match Units.key(c):
			"M1-114": u.enchanted_special_ward = true
			"M1-120": bonus.x += 2
			"M1-121": bonus.y += 2
			"M1-126":
				bonus.y += 3
				u.rooted_by_magic = true
			"M1-131":
				u.devout_by_magic = true
				u.enchanted_shield += 2
			"M1-141": bonus -= Vector2i.ONE
	return bonus

## 星夜宁静看双方的破坏，不要求被破坏的结界属于我方，也不因该卡入墓后失效而漏掉。
static func destroyed(s: GameState,c: CardData) -> void:
	if "结界" not in c.subtypes or not Magic.is_spell(c) or Costs.muted(s): return
	for p: int in [s.active_player_id,1-s.active_player_id]:
		for m: CardData in s.boards[p].magic_slots:
			if m and Units.key(m) == "M1-104": s.queue_card_event(p,m,_draw)

static func grave(s: GameState,p: int,c: CardData) -> void:
	if Costs.muted(s): return
	match Units.key(c):
		"M1-139": s.queue_card_event(p,c,_bat)
		"M1-141":
			if not GameState.Packs.M23.meets(s,p,{Enums.Element.DARK:2}): return
			var mark := "M1-141:end:%d" % p
			if not s.used.has(mark): s.used[mark] = []
			s.used[mark].append(c)

static func _bat(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	var choices := {}
	for side: int in [1-p,p]:
		for u: UnitInstance in Units.all_units(s.boards[side],true):
			if u.current_zone == ATK and A.affects(s,p,e.card,u,SPIRIT,true):
				choices["血蝠噬夜 · 破坏"+Units.label(p,u)] = _kill.bind(s,p,e.card,u)
	return A.optional(choices,"血蝠噬夜")

static func _kill(s: GameState,p: int,c: CardData,target: UnitInstance) -> void:
	var u := target.current_target()
	if u.current_zone == ATK and A.affects(s,p,c,u,SPIRIT,true):
		Units.leave(s,u,s.graveyard[u.owner_id],null,true,false,p)

## 官网 M1 调整和 305.6。暗二在送墓时核验，回合结束时仍须是送墓的那份。
static func on_end(s: GameState,p: int) -> void:
	var mark := "M1-141:end:%d" % p
	for c: CardData in s.used.get(mark,[]):
		if c in s.graveyard[p] and s.can_move_grave(p,c):
			s.queue_card_event(p,c,_recall)
	s.used.erase(mark)

static func _recall(s: GameState,e: Dictionary) -> Dictionary:
	var p: int = e.owner_id
	if e.card not in s.graveyard[p] or not s.can_move_grave(p,e.card): return {}
	return A.optional({"本回合结束 · 心灵绞杀移回手牌":_take.bind(s,p,e.card)},"保留在墓地")

static func _take(s: GameState,p: int,c: CardData) -> void:
	if c not in s.graveyard[p] or not s.can_move_grave(p,c): return
	s.graveyard[p].erase(c)
	s.hand[p].append(c)
