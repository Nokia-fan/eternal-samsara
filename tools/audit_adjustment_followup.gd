extends "res://tools/audit_priority_rules.gd"

## 旧表第二批，只检验本文件明确构造的场景。差异返回 1，缺项返回 2。
func run() -> void:
	CardDatabase.initialize()
	seed(201375)
	for p in 2:
		bounce(p)
		magic_targets(p)
		formations(p)
		entry(p)
		continuous(p)
		field(p)
		air(p)
		more_spells(p)
		more_spirits(p)
		ships(p)
	limits()
	print("FOLLOWUP ",checked," 差异 ",failed)
	quit(2 if checked != 168 else (1 if failed else 0))

func cast(s: GameState,p: int,id: String,response: bool = false) -> bool:
	s.hand[p].append(c(id))
	if response: assert(s.begin_priority_window(p))
	var opts: Dictionary = Responses.options(s,p,not response).get(c(id),{})
	if not queue(s,p,id,opts): return false
	settle(s)
	return true

func bounce(p: int) -> void:
	for id: String in ["SA-100","G1-29","GT-131"]:
		for target: String in ["M1-65","M1-44","M1-07"]:
			for response in [false,true]:
				var s := state(1-p if response else p)
				var u := unit(s,1-p,target)
				var cost := u.field_total_cost()
				assert(cost == {"M1-65":2,"M1-44":3,"M1-07":4}[target])
				var allowed := cost <= 3
				var used := cast(s,p,id,response)
				var moved: bool = s.hand[1-p] == [c(target)] if id == "SA-100" else s.deck[1-p].back() == c(target)
				var remains := u in s.boards[1-p].face_up_units()
				var ok := used == allowed and moved == allowed and remains != allowed
				if not allowed: ok = ok and c(id) in s.hand[p]
				var label := ("L105 " if id == "SA-100" else "L201 ")+id
				check(p,label+" "+target+(" 响应" if response else " 主动"),ok,[cost,used,moved,remains])

func magic_targets(p: int) -> void:
	for id: String in ["WD-80","ST2-42"]:
		for side: int in [p,1-p]:
			for response in [false,true]:
				var s := state(1-p if response else p)
				assert(s.boards[side].add_magic(c("M1-140")))
				var used := cast(s,p,id,response)
				var moved: bool = s.deck[side].front() == c("M1-140") and c("M1-140") not in s.boards[side].magic_slots
				var stays: bool = c("M1-140") in s.boards[side].magic_slots
				# 调整页只列 WD、S7。另验 ST2-42 牌面「场上一张魔法」的双方目标。
				var allowed := side != p or id == "ST2-42"
				check(p,"L149 "+id+(" 己方" if side == p else " 敌方")+(" 响应" if response else " 主动"),
					used == allowed and moved == allowed and stays != allowed,[used,moved,stays])
	for id: String in ["M1-113","G2-192"]:
		var s := state(p)
		unit(s,1-p,"M1-65")
		var used := cast(s,p,id)
		var moved: bool = s.deck[1-p].front() == c("M1-65") and s.deck[1-p].back() == c("M1-04")
		check(p,"L209 "+id+" 回顶",used and moved and s.boards[1-p].face_up_units().is_empty(),[used,moved])
	for id: String in ["M1-21","M1-28"]:
		for response in [false,true]:
			var s := state(1-p if response else p)
			unit(s,p,id)
			var used := cast(s,p,"S9-37",response)
			check(p,"L572 S9-37 "+id+(" 响应" if response else " 主动"),used and c("S9-37") in s.graveyard[p],used)
	var ward := state(1-p)
	unit(ward,1-p,"M1-65")
	var ward_used := cast(ward,p,"P1-92",true)
	check(p,"L013 P1-92 对方回合结界",ward_used and c("M1-65") in ward.graveyard[1-p],ward_used)

func from_zone(s: GameState,p: int,id: String,source: String) -> Dictionary:
	for row: Dictionary in Responses.activated_effect_options(s,p,true):
		if row.card == c(id) and row.source == source: return row.options
	return {}

func formations(p: int) -> void:
	for id: String in ["KS-109","ST1-60","WD-98"]:
		var birds := id == "KS-109"
		var ids := ["M1-18","M1-18","M1-63"] if birds else ["M1-16","M1-17"]
		for short in [true,false]:
			var s := state(p)
			s.extra_deck[p] = [c(id)]
			for i in ids.size()-int(short):
				var u := unit(s,p,ids[i],i)
				assert(u in s.boards[p].face_up_units())
				assert("鸟" in u.card_data.subtypes if birds else u.field_total_cost() >= 4 and u.card_data.has_element(Enums.Element.WATER))
			var options := from_zone(s,p,id,"extra")
			var used := false
			if not options.is_empty():
				used = s.queue_chain_effect(p,c(id),"extra_formation",options.keys()[0],options.values()[0])
				if used: settle(s)
			var deployed := s.boards[p].formation_slot == c(id)
			check(p,("L079 " if birds else "L523 ")+id+(" 少一张" if short else " 满足条件"),
				options.is_empty() == short and used != short and deployed != short,[options.size(),deployed])

func entry(p: int) -> void:
	for side: int in [-1,p,1-p]:
		var s := state(p)
		while not s.stones[p].is_empty(): s.take_stone(p,0)
		for i in 3: s.add_stone(p,c("MS-FIRE"))
		if side >= 0: unit(s,side,"M1-04")
		s.hand[p] = [c("SF-02")]
		var options := from_zone(s,p,"SF-02","hand")
		check(p,"L143 SF-02 三火 "+("空场" if side < 0 else ("己方火" if side == p else "对方火")),options.is_empty() == (side < 0),options.keys())
	var dream := state(p)
	unit(dream,p,"M1-96")
	dream.hand[p] = [c("MR-51")]
	var available := from_zone(dream,p,"MR-51","hand")
	check(p,"L560 MR-51 梦战魂在场的手牌规则",not available.is_empty(),available.keys())
	var gun := state(p)
	gun.extra_deck[p] = [c("M9-23")]
	gun.graveyard[p] = [c("M7-68"),c("M7-69"),c("M5-85")]
	var fire := from_zone(gun,p,"M9-23","extra")
	check(p,"L329 M9-23 特征及额外放置","元素" in c("M9-23").subtypes and not fire.is_empty(),[c("M9-23").subtypes,fire.keys()])

func continuous(p: int) -> void:
	for count in [3,4]:
		var s := state(p)
		while not s.stones[p].is_empty(): s.take_stone(p,0)
		for i in count: s.add_stone(p,c("MS-FIRE"))
		s.hand[p] = [c("MR-98")]
		var paid := s.can_pay_hand(p,c("MR-98"))
		check(p,"L095 MR-98 支付 "+str(count),paid == (count == 4),paid)
	var terror := state(p)
	unit(terror,1-p,"M1-65")
	assert(terror.boards[p].add_magic(c("FH-108")))
	var opts := from_zone(terror,p,"FH-108","magic")
	check(p,"L556 FH-108 非战斗时不应起动",opts.is_empty(),opts.keys())
	var school := state(p)
	var mage := unit(school,p,"M1-05")
	school.hand[p] = [c("M1-04")]
	var used := cast(school,p,"MR-64")
	var options := PrintDuel.activation_options(school,mage)
	var stays: bool = c("MR-64") in school.boards[p].magic_slots
	check(p,"L565 MR-64 施放后尚未起动",used and stays and school.player_hp[1-p] == 30 and not options.is_empty(),
		[used,stays,school.player_hp[1-p],options.keys()])
	var home := state(1-p)
	var ok := cast(home,p,"GT-127",true)
	check(p,"L367 GT-127 瞬间持续",ok and c("GT-127") in home.boards[p].magic_slots and c("GT-127").is_unique_on_field,ok)

func field(p: int) -> void:
	var wind := state(p)
	var girl := unit(wind,p,"SF-10")
	unit(wind,p,"M1-65",1)
	wind.graveyard[p] = [c("M1-08"),c("M1-04")]
	var options := PrintDuel.activation_options(wind,girl)
	check(p,"L514 SF-10 卡名唯一及起动",girl.card_data.card_name == "风车少女" and girl.card_data.is_unique_on_field and not options.is_empty(),
		[girl.card_data.card_name,girl.card_data.is_unique_on_field,options.keys()])
	for n in [1,2]:
		var s := state(p)
		while not s.stones[p].is_empty(): s.take_stone(p,0)
		for i in 4: s.add_stone(p,c("MS-EARTH" if i < n else "MS-WATER"))
		var bull := unit(s,p,"M10-42")
		s.refresh_print_effects()
		var diff := bull.current_ap-bull.card_data.attack_power
		check(p,"L447 M10-42 四石含地 "+str(n),diff == (5 if n == 2 else 0),diff)
	for id: String in ["AS-33","AS-22"]:
		var s := state(p)
		var arm := unit(s,p,id)
		var foe := unit(s,1-p,"M1-07")
		s.player_hp[p] = 23
		var choices := PrintDuel.activation_options(s,arm)
		var taken := activate(s,arm,choices)
		var stayed := arm in s.boards[p].face_up_units()
		var value := s.player_hp[p]-23 if id == "AS-33" else foe.max_dp-foe.current_dp
		check(p,("L469 " if id == "AS-33" else "L505 ")+id+" 独立在场",taken and stayed and value == 2,[choices.keys(),stayed,value])

func air(p: int) -> void:
	for enabled in [true,false]:
		var s := state(p)
		var flyer := unit(s,p,"M1-44")
		unit(s,1-p,"M1-65",0,DEF)
		if enabled: assert(s.boards[1-p].add_magic(c("DF-76")))
		s.refresh_print_effects()
		var allowed: bool = CombatResolver.preview_attack(s,flyer,FACE,-1).success
		var hit := strike(s,flyer)
		check(p,"L375 DF-76 "+("有持续" if enabled else "无持续"),allowed != enabled and hit != enabled and (s.player_hp[1-p] < 30) != enabled,[allowed,hit,s.player_hp[1-p]])

func more_spells(p: int) -> void:
	for id: String in ["M1-123","G2-206"]:
		for target: String in ["M1-35","M1-65"]:
			var s := state(1-p)
			unit(s,p,target)
			var used := cast(s,p,id,true)
			var stoned := c(target) in s.stones[p]
			if used: TurnSteps.end_turn(s)
			var back: bool = s.hand[p] == [c(target),c("M1-04")]
			var ok := used and stoned and back if target == "M1-35" else not used and not stoned
			check(p,"L071 "+id+" 响应 "+target,ok,[used,stoned,back])
	for id: String in ["G1-61","M1-65"]:
		var s := state(p)
		unit(s,p,id)
		var used := cast(s,p,"G1-74")
		check(p,"L237 G1-74 银鬃目标 "+id,used == (id == "G1-61"),used)
	var gold := state(p)
	var ally := unit(gold,p,"M1-21")
	var enemy := unit(gold,1-p,"M1-65")
	var fired := cast(gold,p,"WD-67")
	var safe := not PrintDuel.M1Units.targetable(gold,1-p,c("G1-29"),ally)
	var intact := enemy in gold.boards[1-p].face_up_units()
	check(p,"L349 WD-67 保护己方且不移动敌人",fired and safe and intact,[fired,safe,intact])
	var shield := state(1-p)
	var host := unit(shield,p,"M1-21")
	var bird := unit(shield,1-p,"M1-44")
	var applied := cast(shield,p,"M12-57",true)
	var attacked := strike(shield,bird)
	check(p,"L533 M12-57 机械与飞翔伤害",applied and attacked and not host.can_lose_effects() and shield.player_hp[p] == 30,
		[applied,attacked,host.can_lose_effects(),shield.player_hp[p]])
	var ice := state(p)
	unit(ice,p,"M1-16")
	unit(ice,1-p,"M1-65")
	var wall := cast(ice,p,"DF-83")
	var actions := from_zone(ice,p,"DF-83","magic")
	var entered := false
	if not actions.is_empty():
		entered = ice.queue_chain_effect(p,c("DF-83"),"magic",actions.keys()[0],actions.values()[0],false,null,0)
		if entered: settle(ice)
	var returned: bool = ice.deck[p].front() == c("M1-16")
	var exiled := c("DF-83") in ice.removed[p]
	var lost := c("M1-65") in ice.graveyard[1-p]
	check(p,"L085 DF-83 结界后起动",wall and entered and returned and exiled and not lost,[wall,entered,returned,exiled,lost])

func more_spirits(p: int) -> void:
	for present in [false,true]:
		var fairy := state(p)
		fairy.hand[p] = [c("FH-19")]
		if present: unit(fairy,p,"G1-24")
		var instant := fairy.has_instant(p,c("FH-19"))
		check(p,"L121 FH-19 妖精在场 "+str(present),instant == present,instant)
		var stone := state(p)
		stone.hand[p] = [c("FH-19")]
		if present: stone.add_stone(p,c("G1-24"))
		var replace := from_zone(stone,p,"FH-19","hand")
		check(p,"L121 FH-19 妖精作石 "+str(present),replace.is_empty() != present,replace.keys())
		var scorpion := state(p)
		scorpion.hand[p] = [c("M8-50")]
		if present: scorpion.hand[p].append(c("M8-11"))
		var put := from_zone(scorpion,p,"M8-50","hand")
		check(p,"L255 M8-50 另一张变形师 "+str(present),put.is_empty() != present,put.keys())
		var throne := state(1-p)
		var king := unit(throne,p,"M10-35")
		if present: unit(throne,p,"M10-36",1)
		throne.refresh_print_effects()
		var magic := PrintDuel.M1Units.targetable(throne,1-p,c("M1-113"),king)
		var spirit := PrintDuel.M1Units.targetable(throne,1-p,c("M1-04"),king)
		check(p,"L404 M10-35 另有童话 "+str(present),magic != present and spirit != present,[magic,spirit])
	var doom := state(p)
	var calamity := unit(doom,p,"M10-52")
	var choices := PrintDuel.activation_options(doom,calamity)
	check(p,"L395 M10-52 尚未造成伤害时的回底规则",not choices.is_empty(),choices.keys())
	var pumpkin := state(p)
	pumpkin.graveyard[p] = [c("M1-65")]
	pumpkin.add_stone(p,c("SP-71"))
	var second := unit(pumpkin,p,"SP-71")
	var opts := PrintDuel.entry_options(pumpkin,second)
	check(p,"L465 SP-71 灵石标记与同名进场","灵石" in c("SP-71").effect_text and not opts.is_empty(),["灵石" in c("SP-71").effect_text,opts.keys()])
	var friday := state(p)
	friday.graveyard[p] = [c("M6-23"),c("M7-87")]
	var hero := unit(friday,p,"SP-55")
	var pick := PrintDuel.entry_options(friday,hero)
	var follow := pick
	var steps := 0
	for i in 5:
		var selected := ""
		for title: String in follow:
			if not title.begins_with("不发动") and "结束" not in title and "取消" not in title:
				selected = title
				break
		if selected.is_empty() or friday.hand[p].size() == 2: break
		follow = PrintDuel.resolve(follow[selected])
		steps += 1
	check(p,"L383 SP-55 两张星期战魂",friday.hand[p].size() == 2 and friday.graveyard[p].is_empty(),[steps,friday.hand[p].size(),follow.keys()])
	for id: String in ["M1-90","M1-65"]:
		var s := state(p)
		s.deck[p] = [c(id)]
		var used := cast(s,p,"MR-53")
		var discarded := c(id) in s.graveyard[p]
		check(p,"L023 MR-53 仅有 "+id,used and discarded == (id == "M1-90"),[used,discarded])
	var rule := c("M9-64").effect_text
	check(p,"L316 M9-64 两处效果类别",rule.count("规则") >= 2,[rule.count("规则"),rule.count("触发")])

func ships(p: int) -> void:
	const Groups := preload("res://core/VehicleGroups.gd")
	for id: String in ["M2-15","G2-54","GT-30"]:
		var s := state(p)
		var ship := unit(s,p,id)
		var mounted := Groups.attach(s,ship,c("M1-21"))
		assert(mounted and ship in s.boards[p].face_up_units())
		var enemy := unit(s,1-p,"M1-07")
		var opts := PrintDuel.activation_options(s,ship)
		var used := false
		for title: String in opts:
			if enemy.card_data.card_name in title:
				used = activate(s,ship,{title:opts[title]})
				break
		if id == "GT-30":
			# GT-30 的原名和费用均不同。用它检查不会把另一张载具的伤害起动串给旧版。
			var distinct := ship.card_data.card_name == "奋进号" and ship.card_data.total_cost == 4 \
				and ship.card_data.boarding_capacity == 2 and ship.card_data.boarding_trait == "海盗"
			var intact := enemy in s.boards[1-p].face_up_units() and enemy.current_dp == enemy.max_dp
			check(p,"L437 GT-30 奋进号不继承突击奋进号的起动",mounted and distinct and not used and intact,[distinct,used,intact])
		else:
			check(p,"L437 "+id+" 搭载海盗后起动",mounted and used and c("M1-07") in s.graveyard[1-p],[mounted,used,opts.keys()])

func limits() -> void:
	for n: int in [3,4,50,51]:
		var deck: Array[String] = []
		for i in n: deck.append("KS-08")
		while deck.size() < 50: deck.append("P2-53")
		var legal: bool = DeckManager.validate_deck(deck,[]).is_legal
		check(0,"L113 KS-08 魏兵 "+str(n)+" 张",legal == (n <= 50),[legal,DeckManager.copy_limit(c("KS-08"))])
