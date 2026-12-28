extends "res://tests/m1_review/law.gd"

const Cost := preload("res://core/HandCost.gd")

func run() -> void:
	var hangar := card("SP-92")
	var machine := card("M8-04")
	var permission := DeckManager.card_zone_permission(hangar,[])
	check(hangar.id,"格纳库可正常编入额外卡组",permission.can_extra and not permission.can_main)
	var s := state([machine.id],"火水水")
	s.extra_deck[0] = [hangar]
	check(hangar.id,"三石未达减费门槛",s.hand_total(0,machine) == 7)
	stones(s,"水")
	check(hangar.id,"火3无4分别降至火1无1",Cost.amounts(s,0,machine) == {Enums.Element.FIRE: 1, Enums.Element.NEUTRAL: 1})
	check(hangar.id,"四石且含火能声明部署",ActionValidator.can_play_card(s,0,machine,ATK,0) == Enums.ActionResult.SUCCESS)
	check(hangar.id,"不影响同一原卡数据的印刷门槛",machine.total_cost == 7 and not s.meets_mana(0,machine))
	var action := Responses._deploy.bind(s,0,machine,ATK,0)
	check(hangar.id,"四石经正常连锁声明部署",s.queue_chain_effect(0,machine,"hand","部署",action))
	if not s.effect_chain.items.is_empty():
		check(hangar.id,"入链记录减费后的合计费用",s.effect_chain.items.back().total_cost == 2)
		begin_resolution(s)
		s.finish_chain_resolution()
		check(hangar.id,"天魁成功进战区且保留四石",s.boards[0].attack_slots[0] != null and s.boards[0].attack_slots[0].card_data == machine and s.mana_count(0) == 4)
	check(hangar.id,"离开手牌后恢复印刷费用",s.hand_total(0,machine) == 7)

	s = state([machine.id,6],"水水水水")
	s.extra_deck[0] = [hangar]
	check(hangar.id,"有四石仍须支付剩余火门槛",not s.can_pay_hand(0,machine))
	check(hangar.id,"普通战魂不减费",s.hand_total(0,card(6)) == card(6).total_cost)
	s = state([machine.id],"火水水水")
	s.extra_deck[1] = [hangar]
	check(hangar.id,"对手的额外区格纳库不减费",not s.can_pay_hand(0,machine))
