extends "res://tests/m1_review/law.gd"

const Magic := preload("res://core/FieldMagic.gd")
const FULL := "火火水水风风地地地光光暗暗"

func run() -> void:
	_fire()
	_sky()
	_vines()
	_bloom()
	_moon()
	_shock()
	_night()

func _magic(s: GameState,c: CardData,part: String = "") -> Dictionary:
	var menu := CardEffectRuntime.magic_activation_options(s,0,0,c)
	queue(s,c,menu,part,0,"magic")
	var pending := begin_resolution(s)
	if pending.is_empty(): s.finish_chain_resolution()
	return pending

func _fire() -> void:
	for id: Variant in [100,"G2-166"]:
		var s := state([id,100],FULL)
		play(s,id)
		check(id,"圣域成功占位后不可再放第二张",s.boards[0].magic_slots[0]==card(id) and PrintDuel.player_choices(s,0,card(100),null).is_empty())
		var u := put(s,7,0,1)
		s.leave_field(u,s.graveyard[1])
		s.add_stone(0,card(7))
		s.move_stone_out(0,s.stones[0].size()-1,"grave")
		check(id,"敌方赤炎和作为石的赤炎离场均不触发",s.pending_leave_triggers.is_empty())
		u = put(s,10)
		assert(Groups.attach(s,u,card(7)))
		s.leave_field(u,s.graveyard[0],null,false,true)
		check(id,"己方赤炎载具与乘员一同送墓各自触发",s.pending_leave_triggers.size()==2)
		event(s,"不发动")
		event(s,"对方玩家")
		check(id,"分别拒绝和接受，结算一次火伤和一次抽牌",s.player_hp[1]==29 and s.hand[0]==cards([100,1]) and s.pending_leave_triggers.is_empty())

func _sky() -> void:
	var s := state([119],FULL)
	var own := put(s,59)
	put(s,58,0,1)
	play(s,119)
	var menu := CardEffectRuntime.magic_activation_options(s,0,0,card(119))
	check(119,"只可选己方，三个新战位都可用",menu.size()==3 and "羽翔" not in str(menu.keys()))
	_magic(s,card(119),"防守区2")
	event(s)
	check(119,"对乌云起动一次，移动后触发加三防",s.boards[0].defense_slots[1]==own and own.max_dp==6 and CardEffectRuntime.magic_activation_options(s,0,0,card(119)).is_empty())
	s.graveyard[0] = cards([120,121,111,58])
	s.leave_field(own,s.graveyard[0])
	menu=PrintDuel.leave_trigger_options(s)
	check(119,"只列两种流云魔法及放弃",menu.size()==3 and "烈风刃" in str(menu.keys()) and "凝云盾" in str(menu.keys()),menu.keys())
	choose(menu,"凝云盾")
	check(119,"只收回所选流云魔法",s.hand[0]==cards([121]) and s.graveyard[0]==cards([120,111,58,59]))

func _vines() -> void:
	for id: Variant in [125,"G2-203"]:
		var s := state([id,125],FULL)
		play(s,id)
		var victim := put(s,46,0,0,DEF)
		var enemy := put(s,7,0,1)
		var hit := Damage.hit(s,victim,1,enemy,false,true)
		Damage.apply_hit(s,victim,hit,enemy)
		check(id,"己方回合或非战斗伤害不触发",s.pending_leave_triggers.is_empty())
		s.active_player_id=1
		Damage.apply_hit(s,victim,Damage.hit(s,victim,1,enemy,false,true),enemy)
		check(id,"对方回合的特殊伤害仍不触发",s.pending_leave_triggers.is_empty())
		fight(s,enemy,victim)
		check(id,"战斗破坏后仍有藤蔓触发",s.pending_leave_triggers.size()==1 and card(46) in s.graveyard[0])
		var before := s.player_hp[1]
		event(s,"对方玩家")
		check(id,"残余防御二但防御力为四，按四点处理",s.player_hp[1]==before-4)
		s.active_player_id=0
		assert(Magic.destroy(s,0,Magic.entries(s,0)[0]))
		check(id,"原卡离场后回合唯一仍禁止再次使用同名卡",PrintDuel.player_choices(s,0,card(125),null).is_empty())

func _bloom() -> void:
	for id: Variant in [127,"G2-202"]:
		var c := card(id)
		var s := state([id],FULL)
		s.deck[0]=cards([98,10,7])
		play(s,id)
		var next := _magic(s,c)
		check(id,"魔法位破坏后检视，只选战魂与载具",next.size()==2 and s.graveyard[0]==[c] and s.boards[0].magic_slots[0]==null)
		consume(s,next,"火灵巨像")
		check(id,"补入载具石，不扣三地或占通常放石次数",s.stones[0].back()==card(10) and s.deck[0].size()==2 and s.mana_zone[0].count(Enums.Element.EARTH)==3)
		s=state()
		s.add_stone(0,c)
		check(id,"一地石不足",PrintDuel.stone_options(s,0,0).is_empty())
		s.add_stone(0,card(44))
		s.deck[0]=cards([98,10,7])
		queue(s,c,PrintDuel.stone_options(s,0,0),"",0,"mana")
		next=begin_resolution(s)
		consume(s,next,"爆锤")
		check(id,"作为石也能起动，恰好地二，先破坏再补一石",s.graveyard[0]==[c] and s.stones[0]==cards([44,7]))
		s=state([id],FULL)
		play(s,id)
		queue(s,c,CardEffectRuntime.magic_activation_options(s,0,0,c),"",0,"magic")
		assert(Magic.destroy(s,0,Magic.entries(s,0)[0]))
		assert(s.boards[0].place_magic(c,0))
		next=begin_resolution(s)
		s.finish_chain_resolution()
		check(id,"同格重放不继承原破坏，不能检索",next.is_empty() and s.deck[0].size()==8 and s.boards[0].magic_slots[0]==c)

func _moon() -> void:
	for id: Variant in [137,"G2-244"]:
		for top: int in [85,7]:
			var s:=state([id],FULL)
			var u:=put(s,89)
			var other:=put(s,6,0,1)
			s.deck[0]=cards([top,90])
			play(s,id)
			var next:=_magic(s,card(id))
			check(id,"第一步展示真实卡顶且没有移走",card(top).card_name in str(next.keys()) and s.deck[0]==cards([top,90]))
			consume(s,next)
			check(id,"暗加攻二，非暗加防二，敌方不变",u.current_ap==(6 if top==85 else 4) and u.max_dp==(4 if top==85 else 6) and other.current_ap==4 and other.max_dp==3)
			end(s)
			check(id,"回合末撤销本次加成",u.current_ap==4 and u.max_dp==4)

func _shock() -> void:
	for id: Variant in [142,"G2-236","DF-95"]:
		var s:=state([id],FULL)
		s.player_hp[0]=24
		var target:=put(s,7,0,1)
		put(s,6,1)
		play(s,id)
		var choices:=PrintDuel.leave_trigger_options(s)
		check(id,"M1、G2可选双方，DF版限定敌方",choices.size()==(1 if card(id).id=="DF-95" else 2),choices.keys())
		event(s,"爆锤")
		check(id,"入场减防一并治疗三",s.player_hp[0]==27 and target.max_dp==2 and target.current_dp==2)
		var demon:=card("S12-C02")
		s.hand[0]=[demon]
		s.graveyard[0]=cards([89,87,7])
		check(id,"迪亚比露在手牌暗费减一",s.hand_total(0,demon)==2 and demon.total_cost==3)
		assert(PrintDuel.deploy(s,0,demon,ATK,0))
		var next:=event(s,"墓地1")
		choose(next,"墓地2")
		check(id,"进场后二张暗卡移出，灵魂冲击从场上回手",s.removed[0].size()==2 and s.graveyard[0]==cards([7]) and s.boards[0].magic_slots[0]==null and s.hand[0]==cards([id]) and s.hand_total(0,demon)==3)
		s=state(["S12-C02"],FULL)
		s.graveyard[0]=cards([89,id,87,7])
		assert(PrintDuel.deploy(s,0,demon,ATK,0))
		next=event(s,"墓地1")
		choose(next,"墓地3")
		check(id,"墓地来源不当作自身回收的费用，前张移出仍能找回",s.hand[0]==cards([id]) and s.graveyard[0]==cards([7]) and s.removed[0].size()==2)

func _night() -> void:
	var s:=state([143,97],FULL)
	var own:=put(s,96)
	var enemy:=put(s,96,0,1)
	var other:=put(s,7,1)
	s.graveyard[0]=cards([97,89])
	play(s,143)
	s.refresh_print_effects()
	check(143,"全场减攻一，只有我方名称含梦的战魂豁免，不重复叠加",own.current_ap==3 and enemy.current_ap==2 and other.current_ap==3)
	assert(Magic.destroy(s,0,Magic.entries(s,0)[0]))
	var opts:=PrintDuel.leave_trigger_options(s)
	check(143,"破坏时可从手牌或墓地选择，不含集骨屠夫",enemy.current_ap==3 and other.current_ap==4 and "手牌" in str(opts.keys()) and "墓地" in str(opts.keys()) and "集骨" not in str(opts.keys()),opts.keys())
	choose(opts,"墓地1")
	check(143,"从墓地放置恶梦战马，手牌同名副本保留",s.hand[0]==cards([97]) and s.graveyard[0]==cards([89,143]) and not s.spirit_used(0))
