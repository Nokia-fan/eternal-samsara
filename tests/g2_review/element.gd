extends SceneTree

const F := Enums.Element.FIRE
const W := Enums.Element.WATER
const D := Enums.Element.DARK
const E := Enums.Element.EARTH
const V := Enums.Element.WIND

func _init() -> void:
	CardDatabase.initialize()
	for n: int in [16,17,58,59,60,172,190,191,199]:
		var c := CardDatabase.get_card("G2-%02d" % n)
		var first: int = F if n < 18 else V if n == 199 else W
		var second: int = D if n < 18 else E if n == 199 else F
		var stone: int = F if n == 172 else first
		assert(c.has_element(first) and c.has_element(second) and not c.has_element(-1), c.id)
		assert(c.stone_element() == stone and not c.has_element(Enums.Element.LIGHT), c.id)
		var u := UnitInstance.new(c)
		assert(u.has_element(first) and u.has_element(second))
		u.temporary_element = Enums.Element.LIGHT
		assert(not u.has_element(first) and not u.has_element(second) and u.has_element(Enums.Element.LIGHT))
		u.temporary_element = -1
		assert(u.has_element(first) and u.has_element(second))
		u.face_down = true
		assert(not u.has_element(first) and not u.has_element(second))
		var s := GameState.new()
		s.print_mode = true
		s.add_stone(0,c)
		assert(s.mana_zone[0].size() == 1 and s.mana_zone[0][0] == stone)
		assert(s.take_stone(0,0) == c and s.mana_zone[0].is_empty())
	var plain := CardDatabase.get_card("G2-01")
	assert(plain.has_element(F) and not plain.has_element(-1) and not plain.has_element(W))
	assert(plain.stone_element() == F)
	var neutral := CardData.new("T","自测",Enums.CardType.SPELL,Enums.Element.NEUTRAL)
	assert(neutral.has_element(Enums.Element.NEUTRAL) and neutral.stone_element() == Enums.Element.NEUTRAL)
	print("G2_ELEMENT_OK")
	quit()
