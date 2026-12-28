extends SceneTree
## 用原卡数值验证读入后的战斗对象。业务规则只由 core/ 的现有接口执行。

const Groups := preload("res://core/VehicleGroups.gd")
const Shift := preload("res://core/PrintShift.gd")
const F := Enums.Element.FIRE
const W := Enums.Element.WATER
const D := Enums.Element.DARK
const L := Enums.Element.LIGHT
const N := Enums.Element.NEUTRAL

func card(n: int) -> CardData:
	var c := CardDatabase.get_card("G2-%02d" % n)
	assert(c != null)
	return c

func _init() -> void:
	CardDatabase.initialize()
	var s := GameState.new()
	s.print_mode = true
	# 原始印刷与牌表的三处截断。
	assert("『炎狱火海』" in card(5).effect_text)
	assert(card(9).effect_text.count("破坏时") == 3)
	assert("不能受到神圣伤害" in card(73).effect_text)
	assert(card(27).effect_text.contains("起动1"))
	assert(card(85).attack_power == 6 and card(85).defense_power == 5)
	assert(card(141).card_name == "蛮牙狂暴者" and "蛮牙" in card(141).subtypes)
	assert(card(49).card_name == "希露德·达克尔")
	for i: int in [49,85,187]:
		assert(CardDatabase.canonical_id(card(i)) == {49:"M1-21",85:"M1-42",187:"M1-103"}[i])
	var submarine := UnitInstance.new(card(26))
	assert(Groups.matches(submarine,card(18)) and Groups.matches(submarine,card(46)))
	assert(not Groups.matches(submarine,card(28)))
	var flagship := UnitInstance.new(card(38))
	for i in 7:
		assert(not Groups.matches(flagship,card(18)))
		assert(Groups.matches(flagship,card(30)))
		flagship.mounted_spirits.append(card(30))
	assert(flagship.card_data.boarding_capacity >= 50)
	assert(card(50).boarding_capacity >= 50)
	assert(Groups.matches(UnitInstance.new(card(50)),card(1)))
	assert(Groups.matches(UnitInstance.new(card(54)),card(28)))
	assert(not Groups.matches(UnitInstance.new(card(54)),card(18)))
	for code: int in [55,56,57]:
		var vessel := UnitInstance.new(card(code))
		assert(Groups.matches(vessel,card(53)))
		assert(not Groups.matches(vessel,card(28)))
		assert(not Groups.matches(vessel,card(102)))
	for code: int in [80,90,94]:
		var u := UnitInstance.new(card(code))
		var times := 5 if code == 80 else 2
		assert(Groups.own_defenses(u) == times)
		u.defenses_this_turn = times-1
		assert(u.can_defend())
		u.defenses_this_turn += 1
		assert(not u.can_defend())
	assert(Shift._shift_threshold(card(150),[L,L,D,D]))
	assert(not Shift._shift_threshold(card(150),[N,N,D,D]))
	assert(card(150).element_cost == {D:2} and card(150).total_cost == 4)
	s.mana_zone[0] = [D,D,F,W]
	for n: int in [167,235]:
		var c := card(n)
		var x := 4 if n == 167 else 2
		assert(c.variable_cost)
		assert(s.hand_total(0,c,x) == 4 and s.can_pay_hand(0,c,x))
		assert(not s.can_pay_hand(0,c,x+1))
		assert(s.hand_total(0,c,0) == 4-x)
	s.mana_zone[0] = [D,F,F,W]
	assert(not s.can_pay_hand(0,card(235),1))
	var ark := card(50)
	assert(s.hand_total(0,ark) == 9)
	assert(s.boards[0].place_unit(UnitInstance.new(card(49)),Enums.ZoneType.DEFENSE_ZONE,0))
	assert(s.hand_total(0,ark) == 6)
	print("G2_PRINT_RULES_OK")
	quit()
