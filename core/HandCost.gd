extends RefCounted
## 104.3d / 203.5 / 304.1.f。只在手牌宣言时计算，不能改写共享的印刷数值。
const MAGIC := [Enums.CardType.SPELL, Enums.CardType.CONTINUOUS_SPELL]
const DARK := Enums.Element.DARK
const NEUTRAL := Enums.Element.NEUTRAL
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VARIABLE := ["M1-101","M1-115","G2-167","M3-106","G2-235"]

static func supports_x(card: CardData) -> bool:
	return card.id in VARIABLE or card.reprint_of in VARIABLE

static func amounts(s: GameState, p: int, c: CardData, x: int = -1) -> Dictionary:
	var cost := c.element_cost.duplicate()
	var fixed := c.total_cost
	for amount: int in cost.values(): fixed -= amount
	cost[NEUTRAL] = maxi(0,fixed) + (maxi(0,x) if c.variable_cost else 0)
	if not s.print_mode: return cost
	var own := s.boards[p]
	if "梦" in c.card_name:
		for ally: UnitInstance in preload("res://core/M1Units.gd").all_units(own):
			if ally.has_skill("MR-51"): cost[NEUTRAL] -= 1
	match c.id:
		"SP-82":
			for unit: UnitInstance in s.boards[1-p].face_up_units(true):
				if unit.field_total_cost() >= 6: cost[NEUTRAL] = 0
			for magic: Dictionary in preload("res://core/FieldMagic.gd").entries(s,1-p,false):
				if magic.card.total_cost >= 6: cost[NEUTRAL] = 0
		"G1-57","M1-85","G2-137":
			var reduction := 0
			for dead: CardData in s.graveyard[p]:
				if dead.card_type != SPIRIT: continue
				if c.id == "G1-57":
					if "赤月" in dead.subtypes or "烈爪" in dead.subtypes: reduction += 1
				elif "蛮牙" in dead.subtypes: reduction += 1
			cost[DARK] = maxi(0,int(cost.get(DARK,0))-reduction)
		"G1-66":
			# 印刷文字未限定墓地的控制者。
			for pile: Array in s.graveyard:
				for dead: CardData in pile:
					if dead.card_type in MAGIC and dead.total_cost >= 5: cost[NEUTRAL] -= 1
		"G2-50","M1-148":
			for u: UnitInstance in preload("res://core/M1Units.gd").all_units(own):
				if u.card_data.card_type == SPIRIT and "达克尔" in u.card_data.card_name:
					cost[NEUTRAL] -= 3
					break
		"M12-44":
			for removed: CardData in s.removed[p]:
				if removed.card_type == SPIRIT and "恶魔" in removed.subtypes: cost[NEUTRAL] -= 1
	if c.card_type == SPIRIT and "迪亚比露" in c.card_name:
		for magic: CardData in own.magic_slots:
			if magic and magic.id in ["M1-142","G2-236","DF-95"] and not muted(s):
				cost[DARK] = maxi(0,int(cost.get(DARK,0))-1)
	if c.card_type in MAGIC:
		# 两方的「神圣干涉」逐张计算，抵消只影响各自的手牌。
		for owner: int in 2:
			for magic: CardData in s.boards[owner].magic_slots:
				if not magic or magic.id != "S3-05": continue
				if p != owner or throne_count(s,p) < 2: cost[NEUTRAL] += 2
	preload("res://core/M23Effects.gd").modify_hand_cost(s,p,c,cost)
	preload("res://core/DiyLuBu.gd").modify_hand_cost(s,p,c,cost)
	if c.card_type == SPIRIT and "星武装机" in c.subtypes and c in s.hand[p] and s.mana_count(p) >= 4:
		for extra: CardData in s.extra_deck[p]:
			if not extra or extra.id != "SP-92": continue
			for color: int in cost:
				cost[color] -= 3 if color == NEUTRAL else 2
			break
	for color: int in cost: cost[color] = maxi(0,int(cost[color]))
	return cost

static func total(cost: Dictionary) -> int:
	var result := 0
	for amount: int in cost.values(): result += maxi(0,amount)
	return result

static func met(s: GameState,p: int,card: CardData,x: int = -1) -> bool:
	if not card or p not in [0,1] or x < -1: return false
	if card.variable_cost and not supports_x(card): return false
	var cost := amounts(s,p,card,x)
	if s.mana_count(p) < total(cost): return false
	if preload("res://core/M23Effects.gd").rainbow(s,p):
		return preload("res://core/M23Effects.gd").meets(s,p,cost)
	for color: int in cost:
		if color != NEUTRAL and s.mana_count(p,color,int(cost.get(Enums.Element.WATER,0))) < int(cost[color]): return false
	return true

static func throne_count(s: GameState,p: int) -> int:
	var n := 0
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.card_type == SPIRIT and "座天使" in u.card_data.card_name: n += 1
	return n

static func muted(s: GameState) -> bool:
	# 魔法的「不会失去效果」也依赖这个查询，仅在命中施加失效的来源后读取其状态。
	for b: BoardState in s.boards:
		for u: UnitInstance in b.attack_slots + b.defense_slots:
			if u and not u.face_down and u.card_data.id == "S3-01" and not u.is_destroyed() and not u.effects_suppressed_this_turn:
				return true
	return false
