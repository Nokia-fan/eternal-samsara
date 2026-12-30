extends RefCounted

## 831.1 的类型和控制者必须分开判断。一般魔法、普通战斗、触发、规则和起动不混用。
const Units := preload("res://core/M1Units.gd")
const Costs := preload("res://core/M23Effects.gd")
const LIGHT := Enums.Element.LIGHT
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

static func _ally(s: GameState, p: int, id: String) -> bool:
	for ally: UnitInstance in Units.all_units(s.boards[p]):
		if ally.has_skill(id): return true
	return false

static func _kevin(s: GameState, p: int) -> bool:
	if _ally(s,p,"G2-101"): return true
	for c: CardData in s.stones[p]:
		if c and c.id == "G2-101": return true
	return false

static func _fifth_seal(s: GameState, p: int) -> bool:
	return preload("res://core/G2Seals.gd").grave_active(s,p,"G2-229")

## 818.2。使用中费用按入链时记录的总费，其他卡牌参照时去除所报的 X。
## 场上起动、触发、自动与规则效果不复用同名手牌的费用。
static func reference_total(s: GameState, p: int, c: CardData, kind: String = "") -> int:
	if not s or not s.print_mode or p not in [0,1]: return c.total_cost
	if kind.is_empty(): kind = s.current_effect_kind
	var chain := s.effect_chain
	if kind == "spell" and chain and chain.is_resolving and chain.current_source_zone == "hand" \
			and chain.current_card == c and chain.current_controller == p and chain.current_total >= 0:
		return maxi(0,chain.current_total-maxi(0,chain.current_x))
	if c.id in ["G2-61","M3-119","M3-67"] and kind in ["activation","automatic","trigger"]:
		for unit: UnitInstance in Units.all_units(s.boards[p]):
			if unit.card_data == c: return unit.field_total_cost()
	return c.total_cost

static func blocks(u: UnitInstance, player: int, source: CardData, from_stone: bool, effect_kind: String) -> bool:
	if not u.card_data: return false
	var s := u.duel_state()
	if not s or not s.print_mode: return false
	if s.east_wind_blocks(u.owner_id,player,source): return true
	var kind := effect_kind if not effect_kind.is_empty() else s.current_effect_kind
	if kind == "activation" and u.temporary_activation_immunity: return true
	if kind == "activation" and (u.has_skill("P1-67") or u.has_skill("P1-68")) \
			and not PrintDuel.FantasyDamage.non_keyword_suppressed(s,u): return true
	if u.g2_dragon_ward and source and not from_stone and kind != "keyword":
		if source.card_type in [SPIRIT,Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
			var value := reference_total(s,player,source,kind)
			if value >= 3 and value <= 6: return true
	if u.temporary_spirit_magic_immunity and source and not from_stone:
		if source.card_type in [SPIRIT,Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: return true
	var p := u.owner_id
	if player == p and u.has_skill("G2-133"): return true
	if player == p and source and not source.has_element(Enums.Element.WATER):
		if preload("res://core/G2Zodiac.gd").blessed(s,u): return true
	if player == p or player < 0: return false
	if kind in ["activation","rule"] and u.temporary_enemy_activation_rule_immunity: return true
	if kind == "trigger" and u.has_skill("G2-74"): return true
	if kind in ["trigger","rule"] and u.get_meta("m23_rule_ward",false): return true
	if kind in ["trigger","activation"] and u.card_data.id == "G2-105" and _kevin(s,p): return true
	if kind in ["trigger","automatic"] and u.card_data.card_type == SPIRIT and "吸血鬼" in u.card_data.subtypes and _ally(s,p,"G2-151"): return true
	if kind in ["activation","automatic"] and "天启" in u.card_data.card_name and _fifth_seal(s,p): return true
	return false
