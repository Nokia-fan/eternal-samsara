extends SceneTree
## 防止无效的具体时段与承受者。印刷在其他起动段内的“本回合”不能污染常驻自动效果。

const Self := [
	"M1-71","M1-75","M8-23","M8-89","G2-102","G2-122","M2-17","M2-44","M4-49","M10-01",
	"M10-52","S12-A01","S8-115","AS-40","DF-55","DF-56","FH-05","FH-13","FH-61",
	"P2-01","P3-X01","P3-X23","P3-X35","QX-02","QX-47","SP-118","WD-100"
]
const Other := [
	"G1-23","G2-81","G2-95","M6-78","M7-21","M10-41","M10-57","S9-37","DF-24","DF-89",
	"P1-14","QX-86","GT-117","GT-59","S7-71"
]

func _init() -> void:
	CardDatabase.initialize()
	for code: String in Self + Other:
		var card := CardDatabase.get_card(code)
		assert(card and card.damage_unpreventable == (code in Self),code)
	var s := GameState.new()
	s.print_mode = true
	var shield := UnitInstance.new(CardDatabase.get_card("G2-71"),1)
	assert(s.boards[1].place_unit(shield,Enums.ZoneType.DEFENSE_ZONE,0))
	for code: String in ["G2-81","G2-95","G1-23","G2-102","G2-122","M10-01","P1-14"]:
		var attacker := UnitInstance.new(CardDatabase.get_card(code))
		var before := DamageResolver.hit(s,shield,4,attacker,true)
		assert(before.amount == (4 if code in ["G2-102","G2-122"] else 1),code)
		if code == "M10-01":
			s.mana_zone[0] = [Enums.Element.FIRE]
			assert(DamageResolver.hit(s,shield,4,attacker,true).amount == 4)
			s.mana_zone[0].clear()
		if code in ["G2-81","G2-95"]:
			attacker.temporary_unpreventable = true
			assert(DamageResolver.hit(s,shield,4,attacker,true).amount == 4)
			attacker.clear_stone_effects()
			assert(DamageResolver.hit(s,shield,4,attacker,true).amount == 1)
	print("G2_PREVENTION_OK")
	quit()
