extends "res://tests/m1_review/law.gd"

const Forms := preload("res://core/Formations.gd")

func run() -> void:
	_winged()
	_shot()
	_steel()
	_deck()

func _form(s: GameState, id: Variant) -> void:
	var c := card(id)
	queue(s,c,PrintDuel.zone_activation_options(s,0,c,"extra"),"",0,"extra")
	check(id,"从额外卡组使用时先进入连锁，暂未占阵型位",c not in s.extra_deck[0] and s.effect_chain.items.size() == 1 and not s.boards[0].formation_slot)
	begin_resolution(s)
	s.finish_chain_resolution()
	check(id,"双方让过后进入阵型位，原有魔法位仍可用",s.boards[0].formation_slot == c and s.boards[0].magic_slots.count(null) == 3)

func _winged() -> void:
	for id: Variant in [144,"G2-260"]:
		var s := state()
		s.calendar_month = 4
		s.extra_deck[0] = [card(id)]
		var steed := put(s,"M3-32",0,0,DEF)
		var other := put(s,6,1,0,DEF)
		put(s,"M2-25")
		check(id,"两匹飞马加一普通战魂不能满足条件",not Forms.available(s,0,card(id)) and not ActionValidator.has_advance(s,steed))
		var third := put(s,"M6-28",1)
		_form(s,id)
		check(id,"三匹飞马满足，只有飞马在防守区也能攻击",ActionValidator.has_advance(s,steed) and not ActionValidator.has_advance(s,other))
		s.leave_field(third,s.hand[0])
		check(id,"206.5.h 少一飞马，阵型留场但失效",not ActionValidator.has_advance(s,steed) and s.boards[0].formation_slot == card(id))
		choose(PrintDuel.placement_options(s,0,card("M6-28"),s.hand[0]),"攻击区2")
		check(id,"满足条件后自动恢复",ActionValidator.has_advance(s,steed))
		fight(s,steed)
		check(id,"防守区1攻飞马对玩家造成1点战斗伤害",s.player_hp[1] == 29 and steed.has_attacked_this_turn)
		for month: int in [12,1]:
			s = state()
			s.calendar_month = month
			steed = put(s,"M3-32",0,0,DEF)
			put(s,"M2-25")
			put(s,"M6-28",1)
			s.boards[0].deploy_formation(card(id))
			s.refresh_print_effects()
			fight(s,steed)
			check(id,"%d月飞马额外+2，仍能从防守区对玩家造成3点战斗伤害"%month,s.player_hp[1]==27 and steed.has_attacked_this_turn and steed.current_ap==3,s.player_hp[1])

func _shot() -> void:
	for id: Variant in [145,"G2-257"]:
		var s := state()
		s.extra_deck[0] = [card(id)]
		put(s,77)
		put(s,79,0,0,DEF)
		check(id,"前列机械防3不足，后列兼具机械和远程",not Forms.available(s,0,card(id)))
		var valid := put(s,75,1)
		valid.take_damage(2)
		check(id,"防御4受到2点伤害仍符合防御4以上条件",Forms.available(s,0,card(id)))
		var wall := put(s,76,0,1,DEF)
		var ship := put(s,10,0,1)
		_form(s,id)
		var opts := PrintDuel.zone_activation_options(s,0,card(id),"formation")
		check(id,"列双方战魂，不列载具",opts.size()==4 and ship.card_data.card_name not in str(opts.keys()),opts.keys())
		queue(s,card(id),opts,wall.card_data.card_name,0,"formation")
		check(id,"起动时阵型尚未移出",s.removed[0].is_empty() and s.boards[0].formation_slot == card(id))
		begin_resolution(s)
		s.finish_chain_resolution()
		check(id,"先移出自身，5点神圣伤害无视不破护盾",s.removed[0] == [card(id)] and s.boards[0].formation_slot == null and s.graveyard[1] == [card(76)])
		s = state()
		put(s,75)
		put(s,79,0,0,DEF)
		put(s,"G2-73",1)
		wall = put(s,76,0,1)
		Damage.set_redirect_to_owner(s,wall)
		s.boards[0].deploy_formation(card(id))
		choose(PrintDuel.zone_activation_options(s,0,card(id),"formation"),"不破")
		check(id,"伤害转交对方玩家时，雷迪克的禁止神圣伤害仍适用",s.player_hp[1]==30 and wall.current_dp==wall.max_dp and s.removed[0]==[card(id)])
		s = state()
		put(s,75)
		put(s,79,0,0,DEF)
		s.boards[0].deploy_formation(card(id))
		s.active_player_id = 1
		assert(s.begin_priority_window(0))
		check(id,"对方回合拥有优先权仍不允许起动",PrintDuel.zone_activation_options(s,0,card(id),"formation").is_empty())
	var s := state()
	put(s,75)
	put(s,79,0,0,DEF)
	var target := put(s,76,0,1)
	s.boards[0].deploy_formation(card(145))
	queue(s,card(145),PrintDuel.zone_activation_options(s,0,card(145),"formation"),"不破",0,"formation")
	s.boards[0].remove_formation()
	s.boards[0].deploy_formation(card(145))
	begin_resolution(s)
	s.finish_chain_resolution()
	check(145,"826.1 先离场再补同名阵型，旧效果不能移出新阵型或造成伤害",target.current_dp == 5 and s.boards[0].formation_slot == card(145))

func _steel() -> void:
	for id: Variant in [146,"G2-258"]:
		var s := state()
		s.extra_deck[0] = [card(id)]
		var mech := put(s,75)
		var vehicle := put(s,28,1)
		var friend := put(s,4,2)
		check(id,"机械载具不能替代第二张战魂",not Forms.available(s,0,card(id)))
		var second := put(s,79,0,0,DEF)
		_form(s,id)
		check(id,"仅有机械战魂受保护，范围不包括载具及其他战魂",s.blocks_effect_move(mech,1,card(15)) and not s.blocks_effect_move(vehicle,1,card(15)) and not s.blocks_effect_move(friend,1,card(15)))
		check(id,"不妨碍己方效果、对方魔法和对方载具移动",not s.blocks_effect_move(mech,0,card(15)) and not s.blocks_effect_move(mech,1,card(113)) and not s.blocks_effect_move(mech,1,card(25)))
		s.leave_field(second,s.hand[0])
		check(id,"失去条件后机械战魂可被敌战魂移动",not s.blocks_effect_move(mech,1,card(15)))
		s = state()
		s.extra_deck[0] = [card(id)]
		put(s,75)
		put(s,79,1)
		s.active_player_id = 1
		assert(s.begin_priority_window(0))
		var offered := false
		for row: Dictionary in Responses.activated_effect_options(s,0):
			if row.card == card(id) and row.source == "extra": offered = true
		check(id,"瞬间阵型在对方回合的响应窗口可选",card(id).is_instant and offered)

func _deck() -> void:
	var sample: Array = DeckManager.get_preset_decks()["M1 · 赤炎"].main
	var extras: Dictionary = DeckManager.validate_deck(sample,["M1-145","G2-257"])
	check(145,"额外卡组异印同名合并限一", "同名阵型最多携带 1 张" in str(extras.errors))
	var side: Dictionary = DeckManager.validate_deck(sample,[],["M1-145","G2-257","M1-145"])
	check(145,"副卡组异印合计超过二张时明确报错", "零距离射击" in str(side.errors) and "备牌" in str(side.errors))
