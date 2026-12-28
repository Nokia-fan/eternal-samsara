extends "res://tests/m1_review/law.gd"

func run() -> void:
	_potion()
	_armor()
	_order()

func _potion() -> void:
	var id := "M5-89"
	var s := state([id],"光光火")
	var source := put(s,1)
	var target := put(s,6,0,1)
	check(id,"药剂未进场时特殊伤害保持二点",Damage.hit(s,target,2,source).amount == 2)
	play(s,id)
	check(id,"持续魔法经连锁结算进入魔法区",s.boards[0].magic_slots[0] == card(id))
	check(id,"预览增加敌方战魂及玩家的特殊伤害",Damage.hit(s,target,2,source).amount == 3 and Damage.hit(s,1,2,source).amount == 3)
	check(id,"不增加敌方战魂的战斗伤害或己方特殊伤害",Damage.hit(s,target,2,source,true).amount == 2 and Damage.hit(s,source,2).amount == 2)
	check(id,"免疫卡牌效果的战魂不受药剂加伤",Damage.special_damage_bonus(s,put(s,"M8-18",1,1)) == 0)
	check(id,"载具不适用药剂加伤",Damage.hit(s,put(s,"M2-24",2,1),2,source).amount == 2)
	var before := target.current_dp
	check(id,"实际造成三点特殊伤害并破坏三防战魂",before == 3 and Damage.deal(s,target,2,source))
	Damage.from_unit_to_player(s,1,2,source)
	check(id,"战魂起动伤害玩家时只增加一次",s.player_hp[1] == 27)
	s.apply_damage_to_player(1,2,false,0)
	check(id,"直接伤害玩家时只增加一次",s.player_hp[1] == 24)
	s.used["M1-106:1"] = 2
	s.apply_damage_to_player(1,2,false,0)
	check(id,"加伤后才扣除防止量",s.player_hp[1] == 23 and not s.used.has("M1-106:1"))
	s.boards[0].remove_magic(0)
	check(id,"魔法药剂离场后立即停止加伤",Damage.hit(s,1,2,source).amount == 2)

func _armor() -> void:
	var id := "P1-60"
	var s := state()
	var source := put(s,1)
	var armor := put(s,id,0,1)
	check(id,"两点战斗伤害减为零，减伤不计作防止",Damage.hit(s,armor,2,source,true).amount == 0 and Damage.hit(s,armor,2,source,true).prevented == 0)
	Damage.deal(s,armor,2,source,false,true)
	check(id,"实际结算战斗伤害，三防保持不变",armor.current_dp == 3)
	var hit := Damage.hit(s,armor,2,source)
	check(id,"两点特殊伤害变为四点",hit.amount == 4)
	check(id,"实际结算四点特殊伤害，战魂被破坏",Damage.deal(s,armor,2,source))
	var suppressed := put(s,id,1,1)
	suppressed.suppress_effects_this_turn()
	check(id,"失去效果后两种伤害均保持二点",Damage.hit(s,suppressed,2,source).amount == 2 and Damage.hit(s,suppressed,2,source,true).amount == 2)

func _order() -> void:
	var id := "P1-60"
	var s := state()
	var source := put(s,1)
	var armor := put(s,id,0,1)
	var wolf := put(s,"G1-57",1)
	armor.enchanted_shield = 3
	var hit := Damage.hit(s,armor,2,source,true)
	check(id,"优先防止两点，减伤不占用防止量",hit.amount == 0 and hit.prevented == 2)
	hit = Damage.hit(s,armor,3,source,true,false,true)
	check(id,"不可防止绕过护盾，仍受到藤甲兵减伤",hit.amount == 1 and hit.prevented == 0)
	hit = Damage.hit(s,armor,5,wolf,true)
	check(id,"先由护盾防止三点，余下两点变更为指示物",hit.prevented == 3 and hit.amount == 0 and hit.minus_ap_counters == 2,[hit.prevented,hit.amount,hit.minus_ap_counters])
	hit = Damage.hit(s,armor,5,wolf,true,false,true)
	check(id,"不可防止的伤害仍能变更为指示物",hit.prevented == 0 and hit.amount == 0 and hit.minus_ap_counters == 5)
	var before := armor.current_ap
	Damage.deal(s,armor,5,wolf,false,true)
	check(id,"实际结算只放两枚指示物，防御不减",armor.current_ap == before-2 and armor.current_dp == 3,[before,armor.current_ap,armor.current_dp])
