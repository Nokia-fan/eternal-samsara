extends "res://tools/audit_adjustment_followup.gd"

## 调整表第三批。每个场景独立建局，分别由两席持有待查卡。
const Timing := preload("res://core/BattleTiming.gd")

func run() -> void:
	CardDatabase.initialize()
	seed(201376)
	for p in 2:
		spell_graves(p)
		stone_defense(p)
		demon(p)
		two_attacks(p)
		belt(p)
		attack_windows(p)
		riders(p)
		extras(p)
		enchantments(p)
		old_spells(p)
		versions(p)
		candidates(p)
	catalog()
	deck_checks()
	print("CLOSING ",checked," 差异 ",failed)
	quit(2 if checked != 143 else (1 if failed else 0))

func choose_key(opts: Dictionary,clue: String = "") -> Dictionary:
	for key: String in opts:
		if (clue.is_empty() or clue in key) and "不发动" not in key and "放弃" not in key:
			return PrintDuel.resolve(opts[key])
	return {}

func reset_mana(s: GameState,p: int,n: int,total: int,color: String = "MS-DARK") -> void:
	while not s.stones[p].is_empty(): s.take_stone(p,0)
	for i in total: s.add_stone(p,c(color if i < n else "MS-WIND"))

func spell_graves(p: int) -> void:
	var q := 1-p
	for row: Array in [["L053","M2-67"],["L133","KS-19"],["L582","M3-33"],["L582","G2-64"]]:
		var id: String = row[1]
		for case_n in 3:
			var s := state(p)
			unit(s,p,id)
			var owner := q if case_n == 2 else p
			var spell := "M1-113" if case_n == 1 else "M3-99"
			s.send_spell_to_grave(owner,c(spell))
			var opts := PrintDuel.leave_trigger_options(s)
			choose_key(opts)
			var fires := case_n == 0 or (id == "M2-67" and case_n == 1)
			var count := (5 if row[0] == "L582" else 2) if fires else 0
			var moved := s.removed[q].count(c("M1-04")) if row[0] == "L582" else s.graveyard[q].count(c("M1-04"))
			var ok: bool = c(spell) in s.graveyard[owner] and moved == count and s.deck[q].size() == 10-count
			check(p,row[0]+" "+id+" "+["己方计","己方非计","对方计"][case_n]+" 送墓",ok,[moved,s.deck[q].size(),opts.keys()])
	var heal := state(p)
	heal.player_hp[p] = 15
	var hit := strike(heal,unit(heal,p,"M2-67"))
	choose_key(PrintDuel.leave_trigger_options(heal),"治疗")
	check(p,"L053 M2-67 战斗伤害回复",hit and heal.player_hp[p] == 19 and heal.player_hp[q] == 26,heal.player_hp)
	for odd in [false,true]:
		var s := state(q)
		s.add_stone(p,c("M9-08"))
		unit(s,q,"M2-67")
		var first := c("M1-65" if odd else "M1-07")
		assert((first.attack_power % 2 == 1) == odd)
		s.deck[p][0] = first
		s.deck[p][1] = c("M1-07")
		s.send_spell_to_grave(q,c("M3-99"))
		var next := choose_key(PrintDuel.leave_trigger_options(s),"舍弃")
		if next.is_empty(): next = PrintDuel.leave_trigger_options(s)
		var discarded: bool = first in s.graveyard[p] and s.deck[p].size() == 8
		choose_key(next)
		var returned: bool = s.deck[p].back() == first
		check(p,"L341 M9-08 "+first.card_name+" 回底",discarded and returned == odd,[first.attack_power,discarded,next.keys(),returned])

func stone_defense(p: int) -> void:
	for n in 3:
		var s := state(p)
		for i in n: s.add_stone(p,c("M5-43"))
		var hero := unit(s,p,"M7-44")
		assert(s.leave_field(hero,s.graveyard[p]))
		var opts := PrintDuel.leave_trigger_options(s)
		choose_key(opts)
		s.apply_damage_to_player(p,3,false,1-p)
		check(p,"L183 M7-44 遗迹兽石数 "+str(n),s.player_hp[p] == (30 if n == 2 else 27),[s.player_hp[p],opts.keys()])
	for enemy_turn in [false,true]:
		for variant in 3:
			var s := state(1-p if enemy_turn else p)
			s.add_stone(p,c("KS-19"))
			unit(s,1-p if variant == 2 else p,"P1-31",0,DEF if variant == 1 else ATK)
			if enemy_turn:
				s.current_phase = Enums.Phase.DRAW
				assert(s.begin_priority_window(p))
			var opts := PrintDuel.stone_options(s,p,s.stones[p].size()-1)
			var label: String = "L133 KS-19 "+("对方抽牌阶段" if enemy_turn else "己方行动阶段")+["己攻","己防","敌攻"][variant]
			check(p,label,(not opts.is_empty()) == (variant == 0),opts.keys())

func demon(p: int) -> void:
	for dark in [2,3,4]:
		var s := state(p)
		reset_mana(s,p,dark,7)
		var hero := unit(s,p,"S12-C09")
		unit(s,p,"M1-90",1)
		unit(s,1-p,"M1-65")
		unit(s,1-p,"M1-07",1)
		var opts := PrintDuel.attack_trigger_options(s,hero)
		var initial := opts.size()
		var immune := not hero.allows_effect(1-p,c("M1-113"))
		for target: String in ["沉寂噬咬","神眷骑士","爆锤力士"]:
			if opts.is_empty(): break
			opts = choose_key(opts,target)
		var count := s.removed[0].size()+s.removed[1].size()
		check(p,"L294 S12-C09 七费 "+str(dark)+"暗",count == (3 if dark >= 3 else 0) and immune,[initial,count,immune])

func attack_windows(p: int) -> void:
	var q := 1-p
	for field in [false,true]:
		var s := state(q)
		var a := unit(s,q,"M1-07")
		var hp := a.current_dp
		var mine := c("FH-60")
		var source: UnitInstance
		if field: source = unit(s,p,mine.id)
		else: s.add_stone(p,mine)
		var hit := CombatResolver.resolve_combat(s,a,ATTACK if field else FACE,0,null,true,true)
		assert(hit.awaiting_response)
		s.pass_response_priority(q)
		var opts := PrintDuel.leave_trigger_options(s)
		if not opts.is_empty(): choose_key(opts)
		else:
			for row: Dictionary in Responses.activated_effect_options(s,p):
				if row.card == mine: opts = row.options
			if not opts.is_empty() and s.queue_chain_effect(p,mine,"field" if field else "mana","地雷",opts.values()[0],true,source):
				settle(s)
		check(p,"L487 FH-60 "+("被攻击" if field else "灵石响应"),mine in s.removed[p] and hp-a.current_dp == 2,
			[opts.keys(),hp-a.current_dp,mine in s.graveyard[p],mine in s.removed[p]])

func riders(p: int) -> void:
	for solo in [false,true]:
		for owner: int in [p,1-p]:
			var s := state(p)
			var ship := unit(s,p,"P1-32")
			assert(PrintDuel.Groups.attach(s,ship,c("P1-39")))
			var source := unit(s,owner,"M1-65",1)
			if solo:
				var rider := PrintDuel.Groups.passenger(ship,0)
				assert(PrintDuel.M1Units.leave(s,rider,s.graveyard[p],source,true,false,owner))
				assert(ship in s.boards[p].face_up_units())
			else:
				assert(s.leave_field(ship,s.graveyard[p],source,false,true,owner))
			var opts := PrintDuel.leave_trigger_options(s)
			choose_key(opts)
			var bounced: bool = c("P1-39") in s.hand[p]
			var buried: bool = c("P1-39") in s.graveyard[p]
			check(p,"L157 P1-32 "+("己方" if p == owner else "对方")+"效果破坏"+("单独乘员" if solo else "组群"),bounced == (owner != p) and buried != bounced,[opts.keys(),bounced,buried])
	var s := state(p)
	var host := unit(s,p,"M1-07")
	PrintDuel.attach_arm(host,c("DF-16"),p,null,s)
	assert(host.attached_arms.size() == 1 and host.attached_arms[0].card == c("DF-16"))
	for id: String in ["M1-65","M1-04"]:
		var allowed := PrintDuel.M1Units.targetable(s,1-p,c(id),host)
		check(p,"L495 DF-16 "+id+" 选组群",allowed == (id == "M1-04"),allowed)
	for n in [1,2]:
		var t := state(1-p)
		reset_mana(t,p,n,4,"MS-FIRE")
		t.hand[p] = [c("DF-16")]
		var a := unit(t,1-p,"M1-07")
		unit(t,p,"M1-65")
		assert(Timing.begin(t,a,ATTACK,0).success)
		var hit := pass_window(t)
		var labels: Array = []
		for i in 2:
			assert(hit.get("awaiting_response",false))
			t.pass_response_priority(1-p)
			var rules := PrintDuel.zone_activation_options(t,p,c("DF-16"),"hand")
			labels.append_array(rules.keys())
			for row: Dictionary in Responses.activated_effect_options(t,p):
				if row.card == c("DF-16"): labels.append_array(row.options.keys())
			t.pass_response_priority(p)
			hit = CombatResolver.resume_combat(t)
		check(p,"L495 DF-16 "+str(n)+"火战斗中手牌规则入口",labels.is_empty() == (n == 1),labels)

func extras(p: int) -> void:
	for n in 3:
		var s := state(p)
		for i in n: s.add_stone(1-p,c("MS-WATER"))
		for i in 7: s.deck[p].push_front(c("M8-57"))
		var card := c("M8-91")
		s.hand[p] = [card]
		assert(s.queue_chain_effect(p,card,"hand_stone","充能",s.mana_placement(p,card),false))
		settle(s)
		var opts := choose_key(PrintDuel.leave_trigger_options(s),"检视牌库顶 10 张")
		for i in 7:
			if opts.is_empty(): break
			opts = choose_key(opts,"展示并加入手牌")
		var count := 4 if n == 2 else 2
		var ok: bool = s.hand[p].count(c("M8-57")) == count and s.deck[p].size() == 17-count
		check(p,"L267 M8-91 我方19石 对方"+str(18+n)+"石",ok,[s.hand[p].size(),s.deck[p].size()])
	for duplicate in [false,true]:
		var s := state(1-p)
		reset_mana(s,p,0,0)
		s.extra_deck[p] = [c("M9-100")]
		if duplicate: assert(s.boards[p].add_magic(c("M9-100")))
		for i in 4: s.deck[p][i] = c("M5-43")
		s.hand[1-p] = [c("M11-06")]
		choose_key(PrintDuel.placement_options(s,1-p,c("M11-06"),s.hand[1-p]),"攻击区1")
		assert(s.boards[1-p].attack_slots[0] != null)
		var opts := PrintDuel.leave_trigger_options(s)
		var choices := choose_key(opts,"检视牌库顶")
		for i in 3: choices = choose_key(choices,"第1张")
		var transferred := s.boards[p].magic_slots.count(c("M9-100")) == 1 and s.extra_deck[p].size() == int(duplicate)
		check(p,"L326 M9-100 "+("已有同名" if duplicate else "首次进场"),transferred and opts.is_empty() == duplicate and s.stones[p].size() == (0 if duplicate else 3),[opts.keys(),transferred,s.stones[p].size()])
	for grave in [false,true]:
		var s := state(p)
		s.extra_deck[p] = [c("M11-63")]
		var target := unit(s,1-p,"M11-47")
		if grave:
			s.graveyard[p].append(c("M11-06"))
			assert(s.move_card_to_removed(p,c("M11-06"),"graveyard"))
		else:
			assert(s.leave_field(unit(s,p,"M11-06"),s.graveyard[p]))
		var opts := PrintDuel.leave_trigger_options(s)
		choose_key(opts,"结界于对方")
		var ok: bool = s.extra_deck[p].is_empty() and s.boards[p].magic_slots[0] == c("M11-63") and s.boards[p].shield_targets.get(0) == target
		check(p,"L483 M11-63 法里顿"+("墓地移出" if grave else "战区入墓"),ok,opts.keys())

func deck_checks() -> void:
	for row: Array in [["L417","M10-15"],["L421","M10-98"],["L605","SP-144"]]:
		var deck: Array[String] = []
		deck.assign(["M10-54","M2-13","M3-59","M9-05"])
		for n in range(98,115):
			for i in 3:
				if deck.size() < 50: deck.append("M1-%d" % n)
		assert(DeckManager.validate_deck(deck,[]).is_legal)
		var extra: Array[String] = [row[1]]
		var legal: bool = DeckManager.validate_deck(deck,extra).is_legal
		deck.append(row[1])
		var main: bool = DeckManager.validate_deck(deck,[]).is_legal
		check(0,row[0]+" "+row[1]+" 主卡组和额外卡组",not main and legal,[main,legal])

func end_options(s: GameState) -> Dictionary:
	var p := s.active_player_id
	s.next_turn()
	assert(s.current_phase == Enums.Phase.END)
	s.pass_response_priority(p)
	s.pass_response_priority(1-p)
	return PrintDuel.leave_trigger_options(s)

func enchantments(p: int) -> void:
	for n in [1,2]:
		var s := state(1-p)
		var target := unit(s,1-p,"M1-65")
		var used := cast(s,p,"M1-141",true)
		var weak := target.current_ap == 0 and target.current_dp == 2
		var idx := target.attached_enchantments.size()
		if idx > 0:
			reset_mana(s,p,n,5)
			s.clear_attached_enchantments(target)
		var opts := end_options(s)
		choose_key(opts,"移回手牌")
		var back: bool = c("M1-141") in s.hand[p]
		check(p,"L425 M1-141 响应并于"+str(n)+"暗送墓",used and weak and idx > 0 and c("M1-141") in (s.hand[p] if back else s.graveyard[p]) and back == (n == 2),[used,weak,idx,opts.keys(),back])
	var s := state(p)
	var hero := unit(s,p,"S12-C04")
	var played := cast(s,p,"M6-92")
	var enemy := unit(s,1-p,"S12-C05")
	s.hand[1-p] = [c("S12-C03")]
	assert(s.begin_priority_window(1-p))
	var choices := PrintDuel.activation_options(s,enemy)
	choose_key(choices,"猛牛")
	choose_key(PrintDuel.leave_trigger_options(s),"抽2")
	choose_key(PrintDuel.leave_trigger_options(s),"攻1")
	var shield := hero.immune_to_opponent_battle_spirit_effects()
	var spell := hero.allows_effect(1-p,c("S11-C02"))
	check(p,"L477 M6-92 起动破坏后免疫对方战魂效果",played and shield and spell,[played,shield,spell])

func old_spells(p: int) -> void:
	var s := state(p)
	reset_mana(s,p,2,4,"MS-WATER")
	var hero := unit(s,p,"P1-39")
	hero.attacks_performed_this_turn = 1
	hero.current_ap = 2
	s.hand[p] = [c("M13-19")]
	var low := PrintDuel.zone_activation_options(s,p,c("M13-19"),"hand")
	hero.current_ap = 3
	var high := PrintDuel.zone_activation_options(s,p,c("M13-19"),"hand")
	choose_key(high)
	var swapped: bool = hero == s.boards[p].attack_slots[0] and hero.card_data == c("M13-19") and s.hand[p] == [c("P1-39")]
	s.hand[p].append(c("M13-19"))
	var again := PrintDuel.zone_activation_options(s,p,c("M13-19"),"hand")
	check(p,"L609 M13-19 二攻和三攻替换",low.is_empty() and swapped and hero.attacks_performed_this_turn == 1 and again.is_empty(),
		[low.size(),high.size(),swapped,hero.attacks_performed_this_turn,again.size()])
	for id: String in ["M2-77","G2-184"]:
		for target: String in ["M1-36","M1-07"]:
			var t := state(1-p)
			unit(t,p,target)
			var used := cast(t,p,id,true)
			# 踏浪履为移出区的这张卡建立独立实例，按印号和唯一区位核验。
			var moved: bool = t.removed[p].size() == 1 and t.removed[p][0].id == target and t.hand[p].is_empty() and t.pending_leave_triggers.is_empty()
			var opts := end_options(t)
			choose_key(opts,"防守区2")
			var back: UnitInstance = t.boards[p].defense_slots[1]
			var ok: bool = back != null and back.card_data.id == target and t.removed[p].is_empty() and t.pending_leave_triggers.is_empty() and t.player_hp[1-p] == 30
			check(p,"L615 "+id+" 响应移出"+target+" 并回防",used and moved and ok,[used,moved,opts.size(),ok])


## 项目裁定。暗影魔龙按印号分别核验，共同的手牌放置条件仍须满足。
func versions(p: int) -> void:
	for id: String in ["ST3-27","G1-70"]:
		for i in 3:
			var s := state(p)
			reset_mana(s,p,1 if i == 1 else 2,5)
			unit(s,p,"M1-65" if i == 2 else "M1-13")
			s.hand[p] = [c(id)]
			var opts := PrintDuel.zone_activation_options(s,p,c(id),"hand")
			choose_key(opts,"攻击区2")
			var target: UnitInstance = s.boards[p].attack_slots[1]
			var entered: bool = target and target.card_data == c(id) and s.hand[p].is_empty()
			var ok: bool = entered if i == 0 else opts.is_empty() and not target and s.hand[p] == [c(id)]
			check(p,"L043 "+id+" "+["二暗三无有龙","一暗四无有龙","二暗三无无龙"][i],ok,[opts.size(),entered])
	# ST3 只能在对方抽卡阶段起动，代价移出自身，不能移出对方战魂。
	for draw in [false,true]:
		var s := state(1-p if draw else p)
		reset_mana(s,p,3,6)
		var hero := unit(s,p,"ST3-27")
		unit(s,p,"M1-13",1)
		var rival := unit(s,1-p,"M1-65")
		if draw:
			s.current_phase = Enums.Phase.DRAW
			assert(s.begin_priority_window(p))
		var opts := PrintDuel.activation_options(s,hero)
		var used := activate(s,hero,opts)
		var removed: bool = c("ST3-27") in s.removed[p]
		var safe := rival in s.boards[1-p].face_up_units()
		var ok := safe and not s.used.has("no_hand:%d" % (1-p))
		ok = ok and (used and removed if draw else opts.is_empty() and not used and not removed)
		check(p,"L043 ST3-27 "+("对方抽卡阶段" if draw else "我方行动阶段"),ok,[opts.keys(),used,removed,safe])
	# G1 破坏自身并封锁手牌，另由 L599 实际结算额外下石。
	for dark in [2,3]:
		var t := state(p)
		reset_mana(t,p,dark,6)
		var hero := unit(t,p,"G1-70")
		var opts := PrintDuel.activation_options(t,hero)
		var used := activate(t,hero,opts)
		var died: bool = c("G1-70") in t.graveyard[p]
		var locked := t.used.has("no_hand:%d" % (1-p))
		var ok := (used and died and locked) if dark == 3 else (opts.is_empty() and not used and not died and not locked)
		check(p,"L043 G1-70 六费"+str(dark)+"暗起动",ok,[used,died,locked])
	for id: String in ["QX-74","S8-90"]:
		var s := state(p)
		unit(s,p,"M1-65")
		var n := s.stones[p].size()
		var used := cast(s,p,id)
		var charged: bool = s.stones[p].size() == n+1 and s.stones[p].back() == c("M1-65")
		TurnSteps.end_turn(s)
		var back := s.hand[p] == [c("M1-65"),c("M1-04")] and s.stones[p].size() == n
		check(p,"L601 "+id+" 置石后回手并抽牌",used and charged and back,[used,charged,back])

func review(code: String,p: int,note: String) -> void:
	print("REVIEW ",code," ",("P"+str(p) if p >= 0 else "目录")," ",note)

func catalog() -> void:
	var materials: Array[String] = []
	var knights: Array[String] = []
	var goddess: Array[String] = []
	var prints: Array[String] = []
	for card: CardData in CardDatabase.get_all_playable_cards():
		if card.card_type == Enums.CardType.BATTLE_SPIRIT and "魔装" in card.subtypes: materials.append(card.id)
		if "法华利亚" in card.card_name: knights.append(card.id)
		if "赤炎女神" in card.card_name: goddess.append(card.id+" "+card.card_name+" "+str(card.subtypes))
		if "兰摧玉折" in card.card_name or "司马狂" in card.card_name or "封印解除60%" in card.card_name or card.card_name == "迷梦":
			prints.append(card.id)
	review("L033",-1,"ST2-30 可用的魔装特征战魂印号 "+str(materials))
	review("L165",-1,"可玩卡名含法华利亚的印号 "+str(knights))
	review("L239",-1,"已定位 "+c("G1-49").card_name+"、"+c("G1-21").card_name+"，调整表未附新注释。")
	review("L391",-1,"赤炎女神的名称与特征 "+str(goddess))
	print("候选印号 ",prints)

func candidates(p: int) -> void:
	var s := state(1-p)
	assert(s.boards[p].add_magic(c("JX-14")))
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	review("L171",p,"JX-14 在魔法区，己方回合开始至行动阶段对方生命 30 → "+str(s.player_hp[1-p]))
	s = state(p)
	var hero := unit(s,p,"JX-02")
	s.hand[p] = [c("JX-03")]
	var played := activate(s,hero,PrintDuel.activation_options(s,hero))
	review("L191",p,"JX-02 起动、JX-03 仍在手牌、抽牌数 "+str([played,c("JX-03") in s.hand[p],10-s.deck[p].size()]))
	for id: String in ["AS-106","S12-C06"]:
		s = state(p)
		hero = unit(s,p,id)
		var ally := unit(s,p,"M1-07",1)
		var foe := unit(s,1-p,"M1-07")
		var hp := ally.current_dp
		played = activate(s,hero,PrintDuel.activation_options(s,hero))
		review("L275",p,id+" 起动、己方和对方爆锤力士各受伤害 "+str([played,hp-ally.current_dp,hp-foe.current_dp]))
	s = state(p)
	reset_mana(s,p,2,2)
	s.hand[p] = [c("FH-106")]
	review("L312",p,"FH-106 只有两暗时通过支付检查 "+str(s.can_pay_hand(p,c("FH-106"))))


func pass_window(s: GameState) -> Dictionary:
	assert(s.effect_chain.is_open and s.effect_chain.items.is_empty())
	s.pass_response_priority(s.response_player)
	s.pass_response_priority(s.response_player)
	assert(not s.effect_chain.is_open)
	return CombatResolver.resume_combat(s)

func two_attacks(p: int) -> void:
	var s := state(p)
	s.add_stone(p,c("MS-DARK"))
	var hero := unit(s,p,"S12-C09")
	s.hand[p] = [c("M5-29")]
	assert(PrintDuel.deploy(s,p,c("M5-29"),DEF,0,true))
	var pan: UnitInstance = s.boards[p].defense_slots[0]
	var opts := PrintDuel.entry_options(s,pan)
	for i in 4:
		if opts.is_empty(): break
		var selected: Callable = opts.values()[0]
		for k: String in opts:
			if hero.card_data.card_name in k: selected = opts[k]
		opts = PrintDuel.resolve(selected)
	assert(hero.get_max_attacks_per_turn() == 2)
	for n in 2:
		assert(Timing.begin(s,hero,FACE,0).success)
		var hit := pass_window(s)
		opts = hit.get("declaration",{})
		var offered := not opts.is_empty()
		if offered:
			for i in 3: opts = choose_key(opts,"对方法力石")
			assert(opts.is_empty())
			hit = CombatResolver.resume_combat(s)
		for i in 3:
			if not hit.get("awaiting_response",false): break
			hit = pass_window(s)
		assert(hit.success and hero.attacks_performed_this_turn == n+1)
		check(p,"L294 S12-C09 潘恩赋予二次攻击 第"+str(n+1)+"次",offered == (n == 0) and s.removed[1-p].size() == 3,
			[offered,s.removed[1-p].size(),s.player_hp[1-p]])

func belt(p: int) -> void:
	var q := 1-p
	for id: String in ["M1-07","P1-32"]:
		for placed in [false,true]:
			var s := state(q)
			s.add_stone(p,c("S12-B05"))
			if placed: assert(s.boards[p].add_magic(c("S12-B05")))
			unit(s,p,"M1-65")
			s.deck[p] = [c("S12-B01"),c("S12-B02"),c("M1-04"),c("M1-65"),c("M1-07")]
			var attacker := unit(s,q,id)
			if id == "P1-32": assert(PrintDuel.Groups.attach(s,attacker,c("P1-39")))
			assert(Timing.begin(s,attacker,ATTACK,0).success)
			var hit := pass_window(s)
			var offered := not (hit.get("declaration",{}) as Dictionary).is_empty()
			var menus: Array = []
			for i in 2:
				if not hit.get("awaiting_response",false): break
				s.pass_response_priority(q)
				var events := PrintDuel.leave_trigger_options(s)
				var choices := PrintDuel.stone_options(s,p,s.stones[p].size()-1)
				menus.append([events.keys(),choices.keys()])
				if "展示" in str(events.keys()) or "展示" in str(choices.keys()): offered = true
				if offered: break
				s.pass_response_priority(p)
				hit = CombatResolver.resume_combat(s)
			check(p,"L304 S12-B05 "+id+"攻击"+(" 另有魔法区副本" if placed else " 仅灵石"),offered,
				[menus,s.removed[p].size(),attacker.attacks_performed_this_turn])

