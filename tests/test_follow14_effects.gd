extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Fantasy := preload("res://core/FantasyDamage.gd")
const ATTACK := Enums.ZoneType.ATTACK_ZONE
const GUARD := Enums.ZoneType.DEFENSE_ZONE
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	CardDatabase.initialize()
	seed(5863)
	for p in 2:
		feather(p)
		ice_wall(p)
		golden_finger(p)
		terror(p)
		academy(p)
		sunfire(p)
		azure(p)
		king(p)
		yu_ji(p)
		friday(p)
		arms(p)
	print("FOLLOW14 EFFECTS · 双席边界 · ",failures," 项失败")
	quit(1 if failures else 0)

func expect(ok: bool,message: String) -> bool:
	if not ok:
		failures += 1
		push_error(message)
	return ok

func card(id: String) -> CardData:
	return CardDatabase.get_card(id)

func state(player: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 8+player
	s.active_player_id = player
	for p in 2:
		for id: String in ["MS-FIRE","MS-WATER","MS-WIND","MS-EARTH","MS-LIGHT","MS-DARK"]:
			for _copy in 3: s.add_stone(p,card(id))
		for _i in 12: s.deck[p].append(card("M1-04"))
	return s

func unit(s: GameState,p: int,id: String,slot: int = 0,zone: Enums.ZoneType = ATTACK) -> UnitInstance:
	var u := UnitInstance.new(card(id),p,slot,zone)
	expect(s.boards[p].place_unit(u,zone,slot),"测试卡进入指定战位 · "+id)
	return u

func first_containing(options: Dictionary,word: String) -> String:
	for title: String in options:
		if word.is_empty() or word in title: return title
	return ""

func choose(options: Dictionary,word: String) -> Dictionary:
	var title := first_containing(options,word)
	return PrintDuel.resolve(options[title]) if expect(not title.is_empty(),"缺少选项 · "+word) else {}

func queue(s: GameState,p: int,c: CardData,zone: String,options: Dictionary,word: String = "",u: UnitInstance = null) -> bool:
	var title := first_containing(options,word)
	var slot := s.boards[p].magic_slots.find(c) if zone == "magic" else -1
	return not title.is_empty() and s.queue_chain_effect(p,c,zone,title,options[title],s.response_player >= 0,u,slot)

func start_resolution(s: GameState) -> Dictionary:
	if not expect(not s.pass_response_priority(s.response_player),"第一次让过要交给另一方"): return {}
	if not expect(s.pass_response_priority(s.response_player),"连续两次让过要开始结算"): return {}
	var link := s.pop_chain_effect()
	return PrintDuel.resolve(link.effect) if expect(not link.is_empty(),"连锁应含待结算效果") else {}

func cast(s: GameState,p: int,id: String,word: String = "",preferred: UnitInstance = null) -> bool:
	var c := card(id)
	s.hand[p].append(c)
	var options: Dictionary = PrintDuel.player_choices(s,p,c,preferred) if preferred else Responses.options(s,p,s.response_player < 0).get(c,{})
	if not queue(s,p,c,"hand",options,word): return false
	var follow := start_resolution(s)
	while not follow.is_empty(): follow = PrintDuel.resolve(follow.values()[0])
	s.finish_chain_resolution()
	return true

func magic_options(s: GameState,p: int,c: CardData) -> Dictionary:
	return PrintDuel.EffectRuntime.magic_activation_options(s,p,s.boards[p].magic_slots.find(c),c)

func feather(p: int) -> void:
	for style in [false,true]:
		for i in 3:
			var s := state(1-p if style else p)
			var target := unit(s,1-p,["M1-65","M1-44","M1-07"][i])
			var friendly := unit(s,p,"M1-65")
			if style: expect(s.begin_priority_window(p),"羽毛响应开窗")
			var c := card("GT-131")
			s.hand[p].append(c)
			var options: Dictionary = Responses.options(s,p,not style).get(c,{})
			expect(options.size() == (1 if i < 2 else 0),"L201 GT 羽毛只允许对方二费或三费")
			if i >= 2: continue
			if not expect(queue(s,p,c,"hand",options),"L201 GT 羽毛可以入链"): continue
			start_resolution(s)
			s.finish_chain_resolution()
			expect(s.deck[1-p].back() == target.card_data and friendly in s.boards[p].face_up_units(),"L201 GT 羽毛仅将目标回底")

func ice_wall(p: int) -> void:
	var s := state(p)
	var host := unit(s,p,"M1-65")
	var water := unit(s,p,"M1-16",1)
	var enemy := unit(s,1-p,"M1-21")
	var c := card("DF-83")
	if not expect(cast(s,p,c.id,"",host),"L085 可以结界己方非水战魂"): return
	var options := magic_options(s,p,c)
	if not expect(options.size() == 1 and queue(s,p,c,"magic",options,water.card_data.card_name),"L085 只可选己方水战魂"): return
	start_resolution(s)
	s.finish_chain_resolution()
	expect(s.deck[p].front() == water.card_data and c in s.removed[p],"L085 先移出护封壁，再把选中的水战魂回顶")
	expect(host in s.boards[p].face_up_units() and enemy in s.boards[1-p].face_up_units(),"L085 非水宿主与敌人留场")

func golden_finger(p: int) -> void:
	var s := state(p)
	var ally := unit(s,p,"M1-65")
	var enemy := unit(s,1-p,"M1-65")
	if not expect(cast(s,p,"WD-67"),"L349 黄金手指可以施放"): return
	expect(not ally.allows_effect(1-p,card("G1-29")) and ally.allows_effect(1-p,card("M1-04")) and ally.allows_effect(p,card("G1-29")),"L349 仅免疫对方魔法")
	expect(enemy in s.boards[1-p].face_up_units(),"L349 不移动敌人")
	TurnSteps.end_turn(s)
	expect(ally.allows_effect(1-p,card("G1-29")),"L349 回合结束恢复成为对方魔法对象")

func terror(p: int) -> void:
	for attacking in [false,true]:
		var s := state(p if attacking else 1-p)
		var a := unit(s,s.active_player_id,"M1-04")
		var d := unit(s,1-s.active_player_id,"M1-65",0,GUARD)
		var idle := unit(s,1-p,"M1-07",1)
		var c := card("FH-108")
		expect(s.boards[p].add_magic(c),"恐惧准备入场")
		expect(magic_options(s,p,c).is_empty(),"L556 无交战时无可选目标")
		var battle := CombatResolver.resolve_combat(s,a,Enums.TargetType.DEFENSE_ZONE,0,null,false,true)
		if not expect(battle.get("awaiting_response",false),"L556 恐惧可开启交战响应"): continue
		if not attacking: s.pass_response_priority(1-p)
		var target := d if attacking else a
		var options := magic_options(s,p,c)
		if not expect(options.size() == 1 and queue(s,p,c,"magic",options,target.card_data.card_name),"L556 只能选对方交战的战魂"): continue
		start_resolution(s)
		s.finish_chain_resolution()
		expect(c in s.graveyard[p] and target.card_data in s.hand[1-p] and idle in s.boards[1-p].face_up_units(),"L556 恐惧破坏、敌方交战战魂回手、旁观者留场")
		if attacking:
			expect(CombatResolver.resume_combat(s).has("retarget"),"L556 防守者退场应改选攻击目标")
		else:
			expect(CombatResolver.resume_combat(s).get("battle_cancelled",false),"L556 攻击者退场应终止战斗")

func academy(p: int) -> void:
	var s := state(p)
	var mage := unit(s,p,"M1-05")
	var human := unit(s,p,"GT-18",1)
	var second_mage := unit(s,p,"M1-08",2)
	var fuel := card("M1-04")
	var light := card("M1-65")
	s.hand[p] = [fuel,light]
	s.graveyard[p] = [fuel,light]
	if not expect(cast(s,p,"MR-64"),"L565 学院作为圣域持续魔法施放"): return
	var academy_card := card("MR-64")
	expect(s.player_hp[1-p] == 30 and academy_card in s.boards[p].magic_slots and academy_card.is_sanctuary,"L565 施放不直接造成伤害")
	expect(first_containing(PrintDuel.activation_options(s,human),"学院").is_empty(),"L565 火属性人类不自动获得魔法师")
	var options := PrintDuel.activation_options(s,mage)
	if not expect(queue(s,p,mage.card_data,"field",options,"舍弃一张",mage),"L565 魔法师起动弃手牌"): return
	var pick := start_resolution(s)
	expect(s.player_hp[1-p] == 30 and pick.size() == 1,"L565 结算时才选择火属性手牌")
	choose(pick,fuel.card_name)
	s.finish_chain_resolution()
	expect(s.hand[p] == [light] and s.player_hp[1-p] == 29,"L565 弃火牌后造成一点伤害")
	expect(first_containing(PrintDuel.activation_options(s,mage),"学院").is_empty(),"L565 单个魔法师起动1")
	options = PrintDuel.activation_options(s,second_mage)
	if not expect(queue(s,p,second_mage.card_data,"field",options,"移出墓地",second_mage),"L565 另一魔法师可选择移出火属性墓地卡"): return
	start_resolution(s)
	s.finish_chain_resolution()
	expect(s.removed[p] == [fuel] and s.graveyard[p].count(light) == 1 and s.player_hp[1-p] == 28,"L565 移出指定墓地卡后才造成伤害")

func sunfire(p: int) -> void:
	var s := state(p)
	var flyer := unit(s,p,"M1-44")
	var piercing := unit(s,p,"M1-77",1)
	unit(s,1-p,"M1-65",0,GUARD)
	expect(flyer.flies() and Fantasy.has_piercing(s,piercing),"烈日火炎启用前有飞翔和突袭")
	if not expect(cast(s,p,"DF-76"),"L375 烈日火炎留场"): return
	expect(not flyer.flies() and not Fantasy.has_piercing(s,piercing) and piercing.strikes_first(),"L375 仅飞翔、突袭消失，先攻照常")
	expect(ActionValidator.can_declare_attack(s,flyer,Enums.TargetType.PLAYER,-1) == Enums.ActionResult.FAIL_GUARD_BLOCKED,"L375 有护卫时不能直击")
	expect(Magic.destroy(s,p,Magic.entries(s,p)[0]),"烈日火炎离场")
	expect(flyer.flies() and Fantasy.has_piercing(s,piercing),"L375 离场即恢复两项能力")

func azure(p: int) -> void:
	var s := state(1-p)
	var host := unit(s,p,"M1-21")
	var other := unit(s,p,"M1-65",1)
	var flyer := unit(s,1-p,"M1-44")
	expect(s.begin_priority_window(p),"飒露紫瞬间响应窗口")
	if not expect(cast(s,p,"M12-57","",host),"L533 飒露紫可结界己方机械"): return
	expect(not host.can_lose_effects() and other.can_lose_effects(),"L533 保护限于结界组群")
	expect(DamageResolver.hit(s,p,2,flyer,true).amount == 0 and DamageResolver.hit(s,p,2,flyer,false).amount == 2,"L533 飞翔仅防战斗伤害")
	var emperor := unit(s,1-p,"M10-11",1)
	expect(s.boards[1-p].add_magic(card("M2-79")),"万物归元阵准备入场")
	expect(s.boards[1-p].add_magic(card("DF-76")),"烈日火炎准备入场")
	s.refresh_print_effects()
	var marks := Fantasy.napoleon_marks(s,emperor,host)
	expect(not marks.is_empty() and not Fantasy.non_keyword_suppressed(s,host,marks),"L533 保留拿破仑将削去的非关键词效果")
	expect(host.strikes_first() and Fantasy.has_piercing(s,host),"L533 保留阵型和火炎将削去的特殊能力")
	for i in range(s.mana_zone[p].size()-1,-1,-1):
		if s.mana_zone[p][i] == Enums.Element.WATER: s.take_stone(p,i)
	expect(host.can_lose_effects() and Fantasy.non_keyword_suppressed(s,host,marks),"L533 不满一水时开始适用拿破仑")
	expect(not host.strikes_first() and not Fantasy.has_piercing(s,host),"L533 不满一水时其特殊能力可被移除")
	var fire := Magic.entries(s,1-p).filter(func(row: Dictionary) -> bool: return row.card.id == "DF-76")[0] as Dictionary
	expect(Magic.destroy(s,1-p,fire),"移走烈日火炎以复测飞翔伤害")
	expect(DamageResolver.hit(s,p,2,flyer,true).amount == 2,"L533 不满一水不防止飞翔战伤")
	s.add_stone(p,card("MS-WATER"))
	var available := card("M1-77")
	var outside := card("M12-81")
	s.deck[p][0] = available
	s.deck[p][10] = outside
	var item := Magic.entries(s,p).filter(func(row: Dictionary) -> bool: return row.card.id == "M12-57")[0] as Dictionary
	expect(Magic.destroy(s,p,item),"飒露紫送墓")
	var look := choose(PrintDuel.leave_trigger_options(s),"检视卡组顶十张")
	var selected := choose(look,"继续")
	expect(selected.size() == 1,"L533 只列顶十张且符合特征者")
	choose(selected,available.card_name)
	expect(s.hand[p] == [available] and outside in s.deck[p] and host.can_lose_effects(),"L533 选中者入手，牌组外的未取，离场失去保护")

func king(p: int) -> void:
	var s := state(1-p)
	var ruler := unit(s,p,"M10-35",0,GUARD)
	unit(s,p,"M10-36",1,GUARD)
	var attacker := unit(s,1-p,"M1-04")
	expect(not ruler.allows_effect(1-p,card("G1-29")) and not ruler.allows_effect(p,card("M1-04")),"L404 有童话伙伴免疫双方卡牌效果")
	expect(ActionValidator.can_declare_attack(s,attacker,Enums.TargetType.DEFENSE_ZONE,0) == Enums.ActionResult.SUCCESS,"L404 免疫不挡正常战斗")
	expect(ruler.allows_effect(p,card("M10-36"),false,"defense"),"L404 防守可作用")
	s.boards[p].remove_unit(GUARD,1)
	expect(ruler.allows_effect(1-p,card("G1-29")),"L404 无童话伙伴恢复成为效果对象")

func yu_ji(p: int) -> void:
	var s := state(p)
	var human := unit(s,1-p,"M8-12")
	unit(s,1-p,"M1-07",1)
	s.deck[p] = [card("M1-65"),card("M1-90")]
	if not expect(cast(s,p,"MR-53"),"L023 于吉正常使用进场"): return
	expect(s.graveyard[p] == [card("M1-90")] and s.deck[p] == [card("M1-65")],"L023 只能检索舍弃暗属性")
	var u := s.boards[p].face_up_units()[0] as UnitInstance
	human.current_dp += 4
	human.max_dp += 4
	var initial_dp := human.current_dp
	expect(s.leave_field(u,s.hand[p],null,false,false,1-p),"L023 被对方移回手牌")
	var choices := PrintDuel.leave_trigger_options(s)
	expect(choices.size() == 2,"L023 仅一张对方人类与不发动")
	choose(choices,human.card_data.card_name)
	expect(human.current_dp == initial_dp-4 and human.counter_list().size() == 1,"L023 放置 +0/-4 指示物并保留未被击破的目标")
	var own := unit(s,p,"MR-53")
	expect(s.leave_field(own,s.graveyard[p],null,false,true,p) and s.pending_leave_triggers.is_empty(),"L023 因我方效果离场不触发")

func friday(p: int) -> void:
	for wanted in 3:
		var s := state(p)
		var a := card("M6-23")
		var b := card("M7-87")
		var excluded := card("SP-55")
		s.graveyard[p] = [a,b,excluded]
		var u := unit(s,p,excluded.id)
		var choices := PrintDuel.entry_options(s,u,false)
		expect(choices.size() == 3,"L383 有两个非地目标和不发动")
		choices = choose(choices,a.card_name if wanted else "不发动")
		if wanted > 0: choose(choices,b.card_name if wanted == 2 else "结束选择")
		expect(s.hand[p].size() == wanted and s.graveyard[p].size() == 3-wanted and excluded in s.graveyard[p],"L383 可取零、一、两张并保留地属性卡")

func arms(p: int) -> void:
	var s := state(p)
	var sword := card("AS-33")
	var bow := card("AS-22")
	var host := unit(s,p,"DF-06")
	var ally := unit(s,p,"M1-65",1)
	var enemy := unit(s,1-p,"M1-77")
	PrintDuel.attach_arm(host,sword,p,null,s)
	PrintDuel.attach_arm(host,bow,p,null,s)
	ally.current_dp -= 2
	s.player_hp[p] = 25
	var options := PrintDuel.activation_options(s,host)
	if not expect(queue(s,p,host.card_data,"field",options,"治疗 "+PrintDuel.M1Units.label(p,ally),host),"L469 装备的高洁之剑可治疗己方战魂"): return
	start_resolution(s)
	s.finish_chain_resolution()
	expect(ally.current_dp == ally.max_dp and s.player_hp[p] == 25 and host.attached_arms[0].card == sword,"L469 治疗两点并保留武装")
	options = PrintDuel.activation_options(s,host)
	if not expect(queue(s,p,host.card_data,"field",options,"2 点火焰",host),"L505 专用组群仍可起动第一条"): return
	start_resolution(s)
	s.finish_chain_resolution()
	expect(enemy.max_dp-enemy.current_dp == 2 and host.attached_arms.size() == 2,"L505 第一条对敌方战魂造成两点，弓仍在")
	options = PrintDuel.activation_options(s,host)
	if not expect(queue(s,p,host.card_data,"field",options,"对方玩家受 3",host),"L505 后羿专用时可起动第二条"): return
	start_resolution(s)
	s.finish_chain_resolution()
	expect(s.player_hp[1-p] == 27 and bow in s.graveyard[p] and host.attached_arms.size() == 1 and host.attached_arms[0].card == sword,"L505 第二条只破坏射日弓")
	var free_bow := unit(s,p,"AS-22",2)
	expect(first_containing(PrintDuel.activation_options(s,free_bow),"破坏射日弓").is_empty(),"L505 独立在场无专用起动")
