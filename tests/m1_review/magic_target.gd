extends "res://tests/m1_review/law.gd"

const BoardMagic := preload("res://core/FieldMagic.gd")

func run() -> void:
	var s := state()
	assert(s.boards[1].place_magic(card(106),0))
	var item := BoardMagic.entries(s,1)[0]
	check(106,"己方战魂可作用于甲骨真经",BoardMagic.present(s,1,item,card(85),false))
	check(106,"对方战魂不能选择甲骨真经",BoardMagic.entries(s,1,true,card(85),true).is_empty())
	check(106,"对方战魂结算时仍需重验免疫",not BoardMagic.present(s,1,item,card(85),true))
	check(106,"对方魔法和载具仍可作用于甲骨真经",BoardMagic.present(s,1,item,card(98),true) and BoardMagic.present(s,1,item,card(10),true))
	check(106,"不限制战场枚举和正常离场",BoardMagic.entries(s,1,false,card(85),true).size() == 1 and BoardMagic.present(s,1,item))
	var host := put(s,"S3-06",0,1)
	host.attached_enchantments.append({"card":card(126),"owner_id":1,"untargetable_magic":true})
	var shield := BoardMagic.entries(s,1)[1]
	check("S3-06","受保护的结界不能被对方魔法指定",not BoardMagic.present(s,1,shield,card(98),true) and BoardMagic.entries(s,1,true,card(98),true).size() == 1)
	check("S3-06","仍能被己方魔法、对方战魂指定",BoardMagic.present(s,1,shield,card(98),false) and BoardMagic.present(s,1,shield,card(85),true))
	check("S3-06","没有效果来源的离场仍能清理",BoardMagic.destroy(s,1,shield) and host.attached_enchantments.is_empty() and s.graveyard[1] == [card(126)])
	_defense_cleared()

func _defense_cleared() -> void:
	const Auras := preload("res://core/EarlyAuras.gd")
	for action: String in ["回手","移出","破坏"]:
		var s := state()
		var host := put(s,59,0,1)
		var spell := card("G1-37")
		assert(Auras.can_attach(s,1,spell,host))
		Auras.attach(s,1,spell,host)
		assert(host.max_dp==5)
		Damage.deal(s,host,4)
		assert(host.current_dp==1)
		var item := BoardMagic.entries(s,1,true,card(53),true)[0]
		match action:
			"回手": assert(BoardMagic.return_to_hand(s,1,item,0,card(53)))
			"移出": assert(BoardMagic.banish(s,1,item))
			"破坏": assert(BoardMagic.destroy_target(s,1,item,0,card(85)))
		check(53,"结界%s后，原宿主撤回防御加成，已有伤害足以令其被破坏" % action,s.graveyard[1].count(card(59))==1 and s.boards[1].attack_slots[0]==null)
		check(53,"结界按指定去向%s，同一物件不得二次操作" % action,(spell in s.hand[1])==(action=="回手") and (spell in s.removed[1])==(action=="移出") and (spell in s.graveyard[1])==(action=="破坏") and not BoardMagic.return_to_hand(s,1,item,0,card(53)))
