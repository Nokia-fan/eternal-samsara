extends SceneTree
## 只读预期来自同号实拍的人工抄读。与客户端实际读入的 CardData 独立比较。

const VEHICLES := [3,22,23,24,25,26,27,32,33,34,35,36,37,38,50,52,54,55,56,57,66,83,85]
const CONTINUOUS := [
	166,168,169,172,181,182,183,186,188,189,190,191,193,194,199,200,201,202,203,204,205,
	211,212,213,214,220,221,222,223,224,225,226,227,228,229,230,231,232,234,236,237,238,241,242,244
]
const ATTACHMENTS := [168,169,172,181,182,183,190,193,204,211,212,213,214,222,234,237,238]
const EXTRA := [39,40,93,94,113,151,172,186,225,226,227,228,229,230,231,232]
const SECONDARY := {16:5,17:5,58:0,59:0,60:0,172:0,190:0,191:0,199:3}

func _element(n: int) -> int:
	if n <= 17 or (n >= 166 and n <= 171): return Enums.Element.FIRE
	if n <= 60 or (n >= 172 and n <= 191): return Enums.Element.WATER
	if n <= 74 or (n >= 192 and n <= 199): return Enums.Element.WIND
	if n <= 96 or (n >= 200 and n <= 208): return Enums.Element.EARTH
	if n <= 135 or (n >= 209 and n <= 232): return Enums.Element.LIGHT
	return Enums.Element.DARK if n <= 254 else Enums.Element.NEUTRAL

func _kind(n: int) -> int:
	if n in VEHICLES: return Enums.CardType.VEHICLE
	if n <= 165: return Enums.CardType.BATTLE_SPIRIT
	if n in CONTINUOUS: return Enums.CardType.CONTINUOUS_SPELL
	if n <= 255: return Enums.CardType.SPELL
	return Enums.CardType.FORMATION

func card(n: int) -> CardData:
	return CardDatabase.get_card("G2-%02d" % n)

func _init() -> void:
	CardDatabase.initialize()
	var f := FileAccess.open("res://tests/g2_review/reading.psv",FileAccess.READ)
	assert(f != null and f.get_line().begins_with("编号|"))
	for n: int in range(1,262):
		var row := f.get_line().split("|")
		assert(row.size() == 4 and int(row[0]) == n and not row[3].is_empty())
		var c := card(n)
		assert(c and c.id == "G2-"+row[0] and not c.card_name.is_empty())
		assert(c.card_type == _kind(n),c.id+" 类型")
		assert(c.is_extra_deck == (n in EXTRA or n >= 256),c.id+" 额外")
		if n >= 166:
			assert(c.is_enchant == (n in ATTACHMENTS),c.id+" 结界")
		if n <= 165:
			assert(row[2] == "%d/%d" % [c.attack_power,c.defense_power],c.id+" 攻防")
		else:
			assert(row[2] == "-" and c.attack_power == 0 and c.defense_power == 0,c.id)
		assert(c.primary_element == _element(n),c.id+" 主属性")
		assert(c.secondary_element == SECONDARY.get(n,-1),c.id+" 副属性")
		var emblem: int = Enums.Element.FIRE if n == 172 else _element(n)
		if n in [104,219] or n >= 256: emblem = -1
		assert(c.produced_mana() == emblem,c.id+" 石徽")
		var cost := {}
		var total := 0
		if row[1] != "-":
			for i: int in range(0,row[1].length(),2):
				var color := "火水风地光暗无".find(row[1][i])
				assert(color >= 0)
				var count := row[1][i+1].to_int()
				if color != Enums.Element.NEUTRAL: cost[color] = count
				total += count
		assert(c.variable_cost == row[1].contains("X"),c.id+" X")
		assert(c.total_cost == total and c.element_cost == cost,c.id+" 费用")
	assert(f.get_as_text().strip_edges().split("\n").size() == 262)
	f.close()
	assert(card(38).card_name == "最强·最恶·无敌旗舰—真·海煞号")
	assert(card(125).card_name == "真理太阳—塔尔纳西亚")
	assert("此效果不会触发其他效果" in card(184).effect_text)
	for n in range(256,262):
		assert(card(n).is_instant == (n in [256,258,259]))
	assert("所有特征『机械』的战魂" in card(258).effect_text)
	assert("童话" in card(176).subtypes and "童话" not in CardDatabase.get_card("M1-109").subtypes)
	assert("混乱" in card(240).subtypes)
	assert(card(249).card_name == "Moon Moves" and card(250).card_name == "WAKE UP！")
	assert(card(232).effect_text.contains("起动2") and card(257).effect_text.contains("起动2"))
	var s := GameState.new()
	s.print_mode = true
	s.add_stone(0,card(104))
	s.add_stone(0,card(219))
	s.add_stone(0,card(255))
	assert(s.stones[0].size() == 3 and s.mana_count(0) == 1)
	assert(s.can_pay_hand(0,card(167),1) and not s.can_pay_hand(0,card(167),2))
	assert(not s.can_pay_hand(0,card(119)))
	assert(s.take_stone(0,1) == card(219) and s.mana_zone[0] == [-1,Enums.Element.NEUTRAL])
	print("G2_FACES_OK 261")
	quit()
