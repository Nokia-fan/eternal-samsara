extends SceneTree

## 独立于战场点击的对照试验。卡面转录为期望值，失败项照常写出，脚本异常交给运行器处理。
const F := preload("res://tests/g1_review/fixture.gd")
const Shift := preload("res://core/PrintShift.gd")
const Response := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const MAGIC := Enums.ZoneType.MAGIC_ZONE
const OK_PLAY := Enums.ActionResult.SUCCESS
const PLAYER := Enums.TargetType.PLAYER
const COLOR := "火水风地光暗无"
const SHIFTS := {
	"01":["02","000","柏骥"],"02":["01","000","柏骥"],"03":["01","00000","柏骥"],
	"04":["05","00000","辰轩"],"05":["04","00000","辰轩"],
	"34":["35","3300","阿蛮"],"35":["34","3300","阿蛮"],
	"42":["39","44000","天启"],"43":["41","44000","天启"],"49":["31","44","铃兰"],
	"57":["58","55000","烈爪狼王"],"58":["57","55000","烈爪狼王"],
	"59":["57","5500","烈爪狼王"],"60":["57","5500","烈爪狼王"],
	"61":["62","00000","达尔文德"],"62":["61","00000","达尔文德"],
	"63":["57","50","烈爪"],"69":["G2-165","550","艾伦"],
	"71":["AS-61","5500","骷髅"],"81":["M3-114","4400","晨曦"],"83":["","000","摩根"]
}
var audits: Array[Dictionary] = []
var listings: Dictionary = {}
var code := ""

func _init() -> void:
	run.call_deferred()

func run() -> void:
	seed(1227)
	CardDatabase.initialize()
	var all_ids: Array[String] = []
	for c: CardData in CardDatabase.get_all_cards():
		if c.id.begins_with("G1-"): all_ids.append(c.id)
	for row: PackedStringArray in F.rows("prints"):
		code = row[0]
		var c := F.data(code)
		assert(c.id in all_ids and not listings.has(code))
		all_ids.erase(c.id)
		inspect_print(c,row)
		if SHIFTS.has(code): test_shift(c)
	assert(all_ids.is_empty() and listings.size() == 84,"G1 编号与核对底表不一致")
	test_entry()
	test_spells()
	test_units()
	test_magic()
	test_more()
	var failed := 0
	for item: Dictionary in audits:
		if not item.ok: failed += 1
	F.dump("rules",{"checks":audits,"cards":listings,"engine":Engine.get_version_info().string,
		"legacy_target":[F.data("M2-93").card_name,F.data("M2-93").total_cost]})
	print("G1_RULES_COMPLETE cards=",listings.size()," checks=",audits.size()," deviations=",failed)
	quit(0)

func check(label: String, want: Variant, got: Variant, topic: String = "规则", ref: String = "") -> void:
	audits.append({"id":code,"test":label,"want":want,"got":got,"topic":topic,"ref":ref,"ok":want == got})

func keywords(c: CardData) -> Array[String]:
	var out: Array[String] = []
	if c.is_unique_on_field: out.append("唯一")
	if c.is_instant: out.append("瞬间")
	if c.has_flash: out.append("闪现")
	if c.has_piercing: out.append("突袭")
	if c.first_strike: out.append("先攻")
	if c.has_defense: out.append("防守")
	if c.has_advance: out.append("进击")
	if c.has_flying: out.append("飞翔")
	if c.is_extra_deck: out.append("额外")
	if c.magic_resist: out.append("抗"+str(c.magic_resist))
	if c.regeneration_value: out.append("再生"+str(c.regeneration_value))
	if c.shield_value: out.append("盾"+str(c.shield_value))
	if c.army_limit: out.append("军团"+str(c.army_limit))
	if c.boarding_capacity: out.append("载具"+str(c.boarding_capacity))
	out.sort()
	return out

func cost_text(c: CardData) -> String:
	var result := ""
	var rest := c.total_cost
	for i in 6:
		if c.element_cost.has(i):
			result += COLOR[i]+str(c.element_cost[i])
			rest -= c.element_cost[i]
	if rest != 0: result += "无"+str(rest)
	return result if result else "0"

func mana_for(value: String) -> Array:
	var result := []
	for i in range(0,value.length(),2):
		var element := COLOR.find(value[i])
		for j in int(value[i+1]):
			result.append(element if element != 6 else (COLOR.find(value[0])+1)%6)
	return result

func inspect_print(c: CardData, row: PackedStringArray) -> void:
	var typed := ["战魂","载具","魔法","持续魔法","阵型","法力石"]
	var want_kind := row[3] if "/" not in row[3] else ("载具" if code == "15" else "战魂")
	var kw := Array(row[4].split(" ",false))
	kw.sort()
	var traits := Array(row[5].split(" ",false))
	var actual := Array(c.subtypes).duplicate()
	traits.sort()
	actual.sort()
	var stats := "%d/%d" % [c.attack_power,c.defense_power]
	listings[code] = {"id":c.id,"name":c.card_name,"kind":typed[c.card_type],"cost":cost_text(c),
		"element":COLOR[c.primary_element],"keywords":keywords(c),"traits":Array(c.subtypes).duplicate(),
		"stats":stats,"text":c.effect_text,"art":c.art_path,"canonical":CardDatabase.canonical_id(c)}
	check("名称",row[1],c.card_name,"卡面")
	check("卡类",want_kind,typed[c.card_type],"卡面")
	check("法力费用",row[2],cost_text(c),"卡面")
	if row[8] != "待核": check("属性（按版式核对）",row[8],COLOR[c.primary_element],"卡面","203.3")
	if "/" in row[3]: check("本来攻击力 / 防御力",row[3],stats,"卡面")
	check("特征"," ".join(traits)," ".join(actual),"卡面")
	check("关键词（变幻另测）"," ".join(kw)," ".join(keywords(c)),"卡面")
	match code:
		"35": check("战场卡文写5以上",true,"5以上" in c.effect_text,"版本","G1-35 同号实拍")
		"40": check("战场卡文写最多二张",true,"最多二张" in c.effect_text or "最多两张" in c.effect_text,"卡面","G1-40 同号实拍、832.1")
		"59","60": check("卡文同时保留变幻和烈爪狼王",true,"变幻" in c.effect_text and "烈爪狼王" in c.effect_text,"卡面","同号实拍")
		"67": check("战场卡文写4以上",true,"4以上" in c.effect_text,"版本","G1-67 同号实拍")
	if code == "15": check("搭载特征","海底人",c.boarding_trait,"卡面","919.2")
	var mana := mana_for(row[2])
	check("按图凑足门槛，通用位用异色",true,ActionValidator.check_mana_threshold(c,mana),"门槛")
	check("比图示总数少一颗时是否达标",false,ActionValidator.check_mana_threshold(c,mana.slice(0,-1)),"门槛")
	if "无" != row[2][0]:
		var wrong := mana.duplicate()
		wrong[0] = (int(wrong[0])+1)%6
		check("总量足但少一颗指定色时是否达标",false,ActionValidator.check_mana_threshold(c,wrong),"门槛")
	if want_kind not in ["战魂","载具"] or code == "44": return
	var s := F.scene(code,"h=* f=-")
	s.mana_zone[0] = mana.duplicate()
	var deployed := PrintDuel.deploy(s,0,c,ATK,0,true)
	check("空场按图费用普通部署成功，石数不减",true,deployed and s.mana_zone[0]==mana,"门槛")
	var u: UnitInstance = s.boards[0].attack_slots[0]
	if not u: return
	if "唯一" in kw:
		s.hand[0] = [c]
		s.has_summoned_spirit_this_turn = false
		check("己方已有同名时禁止再部署",true,Enums.ActionResult.FAIL_UNIQUE_RESTRICTION==ActionValidator.can_play_card(s,0,c,ATK,1),"规则","907.2")
	var response := F.scene(code,"H=*")
	response.mana_zone[1] = mana.duplicate()
	response.begin_priority_window(1)
	check("对方回合持优先权，能否从手牌瞬间部署","瞬间" in kw,Response.options(response,1).has(c),"时点","901")
	response.finish_chain_resolution()
	var second := F.scene(code,"h=* f=-")
	second.mana_zone[0] = mana.duplicate()
	if want_kind == "载具": second.used["vehicle_0"] = true
	else: second.has_summoned_spirit_this_turn = true
	check("同类通常名额已用，能否再使用","闪现" in kw,ActionValidator.can_play_card(second,0,c,ATK,0)==OK_PLAY,"时点","902.2")
	var defense := F.scene(code,"d=*")
	var guard: UnitInstance = defense.boards[0].defense_slots[0]
	check("能否从防守区宣言直击","进击" in kw,ActionValidator.can_declare_attack(defense,guard,PLAYER,-1)==OK_PLAY,"战斗","920.2")
	var wall := F.scene(code,"a=* D=07")
	var attacker: UnitInstance = wall.boards[0].attack_slots[0]
	check("对方有防守区护卫，能否直接攻击玩家","飞翔" in kw,ActionValidator.can_declare_attack(wall,attacker,PLAYER,-1)==OK_PLAY,"战斗","904.2")
	if "防守" in kw:
		var def := F.scene(code,"a=07 A=*")
		var candidate: UnitInstance = def.boards[1].attack_slots[0]
		check("敌方直击时攻击区可发动防守",true,candidate in CombatResolver.defense_candidates(def,def.boards[0].attack_slots[0],PLAYER,-1),"战斗","906")
	if "抗3" in kw or "抗5" in kw:
		var limit := 3 if "抗3" in kw else 5
		var border := F.data("27" if limit==3 else "75")
		check("抗性挡住等费的敌方魔法",true,s.boards[0].immune_to_opponent_magic_effects(u,border),"规则","917.2")

func test_shift(c: CardData) -> void:
	var spec: Array = SHIFTS[code]
	check("变幻名称标记",spec[2],Shift._marker(c.effect_text),"卡面","913")
	if spec[0] == "": return
	var state := F.scene(code,"a="+str(spec[0])+" h=* f="+str(spec[1]))
	var old: UnitInstance = state.boards[0].attack_slots[0]
	if old.current_dp>1 and c.defense_power>1: old.current_dp -= 1
	var injury := old.max_dp-old.current_dp
	old.attacks_performed_this_turn = 1
	old.has_attacked_this_turn = true
	var options := Shift.choices(state,0,c)
	var scene_description := "以 "+old.card_data.id+" 为原形，用"+str(spec[1]).replace("0","火").replace("1","水").replace("2","风").replace("3","地").replace("4","光").replace("5","暗")+"变幻"
	check(scene_description,true,options.size()==1,"变幻","913.2")
	if not options.is_empty():
		PrintDuel.resolve(options.values()[0])
		var now: UnitInstance = state.boards[0].attack_slots[0]
		check("原位替换，旧形回手，标记本回合变幻",true,now!=null and now.card_data==c and old.card_data in state.hand[0] and state.shift_used(0),"变幻","804.1、913.3")
		if now:
			check("继承已攻击次数和所受伤害",[1,injury],[now.attacks_performed_this_turn,now.max_dp-now.current_dp],"变幻","804.2–3")
	var short := F.scene(code,"a="+str(spec[0])+" h=* f="+str(spec[1]).left(-1))
	check("变幻少一颗法力不能进入选择",true,Shift.choices(short,0,c).is_empty(),"变幻","913")

func trial(id: String, setup: String) -> GameState:
	code = id
	return F.scene(id,setup)

func events(s: GameState, desired: String = "") -> Array:
	var options := PrintDuel.leave_trigger_options(s)
	var labels := options.keys()
	if not desired.is_empty(): choose(options,desired)
	return labels

func choose(options: Dictionary, prefer: String = "") -> Array:
	var offered := []
	for depth in 12:
		if options.is_empty(): return offered
		offered.append(options.keys())
		var selected := ""
		for label: String in options:
			if not prefer.is_empty() and prefer in label:
				selected = label
				break
			if selected.is_empty() and not label.begins_with("不发动"): selected = label
		if selected.is_empty(): return offered
		options = PrintDuel.resolve(options[selected])
	assert(false,"选择循环 "+code)
	return offered

func menu(s: GameState, p: int = 0) -> Dictionary:
	return PrintDuel.player_choices(s,p,s.hand[p][0],null)

func declare(s: GameState, part: String = "") -> bool:
	var options := menu(s)
	for label: String in options:
		if part.is_empty() or part in label: return s.queue_chain_effect(0,s.hand[0][0],"hand",label,options[label])
	return false

func settle(s: GameState, preferred: String = "") -> Array:
	var trace := []
	if s.effect_chain.items.is_empty(): return trace
	s.pass_response_priority(s.response_player)
	s.pass_response_priority(s.response_player)
	assert(s.effect_chain.is_resolving)
	while not s.effect_chain.items.is_empty():
		var link := s.pop_chain_effect()
		trace.append_array(choose(PrintDuel.resolve(link.effect),preferred))
		trace.append_array(choose(PrintDuel.complete_link_options(s),preferred))
	s.finish_chain_resolution()
	return trace

func cast(s: GameState, prefer: String = "") -> Array:
	var ok := declare(s,prefer)
	if not ok and not prefer.is_empty(): ok = declare(s)
	return settle(s,prefer) if ok else []

func test_entry() -> void:
	var s := trial("01","a=* g=07,13")
	check("墓地没有玄兵时无回收抽牌选项",true,PrintDuel.entry_options(s,s.boards[0].attack_slots[0]).is_empty())
	for n: String in ["01","02"]:
		s = trial(n,"h=27 A=*")
		cast(s)
		check("敌方只有此卡，上升气流不能使其回手",true,F.data(n) not in s.hand[1] and s.boards[1].attack_slots[0]!=null,"规则","600.1")
	s = trial("03","h=10 A=*")
	check("火种能否选中有抗5的敌方战魂",false,"升龙" in str(menu(s).keys()),"规则","917.2")
	s = trial("04","a=* t=07,13,05,24,11,19,30,32,33,34,G2-08")
	choose(PrintDuel.entry_options(s,s.boards[0].attack_slots[0]))
	check("长老只在第十一张，不得加入手牌",true,s.hand[0].is_empty())
	s = trial("05","a=*,13 A=12")
	var friend: UnitInstance = s.boards[0].attack_slots[1]
	var foe: UnitInstance = s.boards[1].attack_slots[0]
	var lord: UnitInstance = s.boards[0].attack_slots[0]
	check("己方受1点特殊伤害不增加",1,DamageResolver.hit(s,friend,1,foe).amount)
	check("对方玩家受1点伤害不增加",1,DamageResolver.hit(s,1,1,friend).amount)
	check("对方战魂受1点战斗伤害加至3",3,DamageResolver.hit(s,foe,1,friend,true).amount)
	s.leave_field(lord,s.hand[0])
	check("升龙离场后对方战魂恢复原伤害",1,DamageResolver.hit(s,foe,1,friend).amount)
	s = trial("06","h=* t=01,02,07")
	var sent := s.discard_card(0,F.data("06"))
	var options := events(s,"战龙变")
	check("从手牌舍弃并送墓，出现柏骥检索",true,sent and F.data("06") in s.graveyard[0] and "柏骥" in str(options),"规则","825.1")
	s = trial("06","a=* t=01,02,07")
	s.leave_field(s.boards[0].attack_slots[0],s.hand[0])
	check("仅从场上回手时，是否也提供检索柏骥",false,"柏骥" in str(events(s)),"规则","602.1")
	s = trial("07","h=*")
	var placed := PrintDuel.deploy(s,0,F.data("07"),ATK,0,true)
	check("使用进场并未立即抽牌",true,placed and s.hand[0].is_empty())
	s.leave_field(s.boards[0].attack_slots[0],s.graveyard[0])
	TurnSteps.end_turn(s)
	check("使用进场后提前离场，已登记的回合末抽牌仍执行",1,s.hand[0].size(),"时点","209.4")
	s = trial("08","h=*,01,21,15")
	var labels := str(menu(s).keys())
	check("4费战魂可放置，5费战魂和载具排除",true,"柏骥" in labels and "且风" not in labels and "必沉号" not in labels)
	s = trial("08","h=*,01 a=01")
	check("己方已有同名唯一战魂，禁止再放置",true,menu(s).is_empty(),"规则","601.3")
	s = trial("08","h=*,01")
	var declared := declare(s)
	F.place(s,"01",0,ATK,2)
	settle(s)
	check("宣言后另一张同名唯一战魂进场，结算重新检查",true,declared and s.boards[0].face_up_units().size()==1 and F.data("01") in s.hand[0],"规则","601.3")
	s = trial("08","h=*,07")
	cast(s)
	var placed_in: UnitInstance = s.boards[0].attack_slots[0]
	check("效果放置回合不能主动换区",true,placed_in!=null and not s.voluntary_move_error(0,placed_in,DEF,0).is_empty(),"时点","603.2.e")
	if placed_in:
		s.leave_field(placed_in,s.hand[0])
		var replayed := PrintDuel.deploy(s,0,F.data("07"),ATK,0,true)
		TurnSteps.end_turn(s)
		check("原实例回手后重新使用，同名新实例不会被移出",true,replayed and s.boards[0].attack_slots[0]!=null and s.removed[0].is_empty(),"时点","602.2")
	s = trial("11","h=*")
	PrintDuel.deploy(s,0,F.data("11"),ATK,0,false)
	s.apply_damage_to_player(0,3)
	s.apply_damage_to_player(0,1)
	check("普通使用后可连续防止两次伤害",30,s.player_hp[0])
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	s.apply_damage_to_player(0,3)
	check("絮飞的保护在下一回合失效",27,s.player_hp[0],"时点","209.4.c")
	s = trial("12","h=* f=111")
	check("没有战魂起动时公主不能舍弃无效",true,PrintDuel.zone_activation_options(s,0,F.data("12"),"hand").is_empty())
	s = trial("20","a=*,07")
	var ally: UnitInstance = s.boards[0].attack_slots[1]
	choose(PrintDuel.entry_options(s,s.boards[0].attack_slots[0]),"萤火虫")
	check("较早进场的萤火虫被效果换区后仍有主动移动次数",true,ally.current_zone==DEF and s.voluntary_move_error(0,ally,ATK,1).is_empty(),"规则","603.2")
	s = trial("24","h=*")
	s.discard_card(0,F.data("24"))
	check("从手牌舍弃小妖精时不抽牌",true,events(s).is_empty() and s.hand[0].is_empty())
	s = trial("24","a=*")
	s.leave_field(s.boards[0].attack_slots[0],s.removed[0])
	check("从场上移出游戏时是否也触发送墓抽牌",false,"抽" in str(events(s)))
	s = trial("31","a=* g=13")
	choose(PrintDuel.entry_options(s,s.boards[0].attack_slots[0],false))
	check("效果放置铃兰圣女不能回收墓地战魂",true,s.hand[0].is_empty() and F.data("13") in s.graveyard[0],"时点","601.8–9")

func test_spells() -> void:
	var s := trial("09","h=* m=38")
	check("己方有2费魔法，对方没有，不能施放",true,menu(s).is_empty())
	s = trial("09","h=* M=DF-85")
	check("对方仅有1费魔法，不能施放",true,menu(s).is_empty(),"规则","G1-09 原图")
	s = trial("09","h=* M=G2-200")
	check("对方只有一个2费圣域时不能使用",true,menu(s).is_empty(),"规则","911.4")
	s = trial("09","h=* M=38")
	var declared := declare(s)
	var removed := s.boards[1].remove_magic(0)
	s.send_magic_to_grave(1,removed)
	settle(s)
	check("连锁中唯一目标离场，不能再抽一",true,declared and s.hand[0].is_empty(),"连锁","303.5、826.1")
	s = trial("09","h=* M=38")
	declared = declare(s)
	removed = s.boards[1].remove_magic(0)
	s.send_magic_to_grave(1,removed)
	s.boards[1].place_magic(F.data("18"),0)
	settle(s)
	check("原目标离场，原格新放3费魔法，不能破坏新牌",true,declared and s.boards[1].magic_slots[0]==F.data("18"),"连锁","303.5、602.2")
	for n: String in ["10","10-SP37"]:
		s = trial(n,"h=* f=00 a=07 A=13,15")
		var labels := str(menu(s).keys())
		check("火种列出敌我战魂、对方玩家，排除载具和己方玩家",true,"萤火虫" in labels and "杰克" in labels and "对方玩家" in labels and "必沉号" not in labels and "己方玩家" not in labels)
		declared = declare(s,"杰克")
		s.leave_field(s.boards[1].attack_slots[0],s.hand[1])
		settle(s)
		check("连锁中指定战魂离场，火种结算失败不抽牌",true,declared and s.hand[0].is_empty() and F.data(n) in s.graveyard[0],"连锁","303.5")
		s = trial(n,"h=* f=00 A=07")
		cast(s,"萤火虫")
		check("1点伤害击破防1战魂并只抽一张",true,s.graveyard[1]==[F.data("07")] and s.hand[0]==[F.data("07")])
	s = trial("17","h=* a=07,07,07 d=07,07,07")
	check("战区六格占满时不能放置指示物",true,menu(s).is_empty(),"规则","601.7")
	s = trial("17","h=*")
	check("空场六个战位都可选择",6,menu(s).size())
	s = trial("27","h=* A=15")
	cast(s)
	check("仅有载具时不将其当战魂回手",true,F.data("15") not in s.hand[1])
	s = trial("28","h=*")
	check("双方空场时不能施放并无条件抽一",true,menu(s).is_empty(),"规则","303.1.d")
	s = trial("29","h=* A=15")
	cast(s)
	check("即使费用合格也不能将载具移到卡组底",true,s.boards[1].attack_slots[0]!=null)
	s = trial("52","h=* t=07,24,13,11,30")
	var shown := cast(s,"小妖精")
	check("检视顶三时不得选第四张絮飞",true,"絮飞" not in str(shown) and "小妖精" in str(shown))
	s = trial("53","h=* g=07,13,24,31,48 l=20")
	cast(s)
	check("空场时五张墓地战魂仍应全部返回卡组底",true,s.graveyard[0]==[F.data("53")] and s.deck[0].size()==17)
	for n: String in ["55","56"]:
		s = trial(n,"h=*")
		check("没有使用中魔法时不能发动",true,menu(s).is_empty(),"连锁","304")
		s = trial(n,"h=10,* f=0444")
		declared = declare(s,"对方玩家")
		s.pass_response_priority(1)
		var replies := Response.options(s,0)
		check("优先权回到己方时可指定己方使用中的魔法",true,declared and replies.has(F.data(n)),"连锁","304")
		settle(s)
	s = trial("75","h=* f=55500 a=11,21 A=13,14")
	var group_targets := cast(s)
	check("群体破坏无须手动选择单个战魂",true,group_targets.is_empty(),"规则","303.3")
	s = trial("76","h=* g=07")
	check("墓地没有亡灵战魂时不能使用",true,menu(s).is_empty(),"规则","303.1.d")
	s = trial("76","h=* g=AS-59 a=07,07,07")
	cast(s)
	check("攻击区满时不能改放防守区",true,F.data("AS-59") in s.graveyard[0] and s.boards[0].get_guard_units().is_empty(),"规则","601.7")
	s = trial("77","h=* l=3")
	cast(s)
	check("己方仅3血时自伤触发对方获胜",true,s.is_game_over and s.winner_id==1,"胜负","生命归零")
	s = trial("77","h=* t=13")
	cast(s)
	check("牌库只剩1张，要求抽二时判负",true,s.is_game_over and s.winner_id==1,"胜负","牌库抽空")
	s = trial("78","h=* t=07,13")
	cast(s)
	check("牌库仅两张，先舍弃再抽会因抽空判负",true,s.is_game_over and s.winner_id==1,"胜负","牌库抽空")

func activate(s: GameState, prefer: String = "", slot: int = 0) -> Array:
	var unit: UnitInstance = s.boards[0].attack_slots[slot]
	var options := PrintDuel.activation_options(s,unit)
	if options.is_empty(): return []
	var name: String = options.keys()[0]
	for label: String in options:
		if not prefer.is_empty() and prefer in label:
			name = label
			break
	var queued := s.queue_chain_effect(0,unit.card_data,"field",name,options[name],false,unit)
	assert(queued,"起动无法进入连锁 "+code)
	return settle(s,prefer)

func test_units() -> void:
	var s := trial("15","a=*,13,07 d=14")
	var ship: UnitInstance = s.boards[0].attack_slots[0]
	var boarding := str(PrintDuel.activation_options(s,ship).keys())
	check("搭载可选杰克、戈娜，排除昆虫",true,"杰克" in boarding and "戈娜" in boarding and "萤火虫" not in boarding,"规则","919.2")
	activate(s,"杰克")
	check("一次起动已搭载，能否在同一回合再次搭载",false,"搭载战魂" in str(PrintDuel.activation_options(s,ship).keys()),"规则","919.3")
	s = trial("15","a=*,13")
	ship = s.boards[0].attack_slots[0]
	ship.mounted_spirits.assign([F.data("13"),F.data("14")])
	check("满员时是否还提供搭载",false,"搭载战魂" in str(PrintDuel.activation_options(s,ship).keys()),"规则","919.2")
	s = trial("15","a=* l=20")
	s.leave_field(s.boards[0].attack_slots[0],s.hand[0])
	events(s,"回复")
	check("未被破坏，单纯回手不能治疗",20,s.player_hp[0],"规则","801.4–5")
	s = trial("22","h=* a=20")
	choose(PrintDuel.zone_activation_options(s,0,F.data("22"),"hand"))
	var protected: UnitInstance = s.boards[0].attack_slots[0]
	check("舍弃后天行者的战斗伤害也须归零",0,DamageResolver.hit(s,protected,2,null,true).amount,"战斗","800.5")
	s = trial("23","h=* a=07 f=2")
	check("仅一风不能发动舍弃效果",true,PrintDuel.zone_activation_options(s,0,F.data("23"),"hand").is_empty(),"门槛")
	s = trial("30","a=*")
	var bug: UnitInstance = s.boards[0].attack_slots[0]
	check("特殊防止不拦截正常战斗伤害",1,DamageResolver.hit(s,bug,1,null,true).amount,"战斗","800.5")
	s = trial("33","a=*")
	var leaf: UnitInstance = s.boards[0].attack_slots[0]
	DamageResolver.deal(s,leaf,5)
	check("受5点非致命伤害后再生5",6,leaf.current_dp,"战斗","916.2")
	check("受致命伤害不会因再生存活",true,DamageResolver.deal(s,leaf,6) and leaf.is_destroyed(),"战斗","916.3")
	s = trial("34","a=* f=330")
	var aman: UnitInstance = s.boards[0].attack_slots[0]
	check("地2总量3，维持3/1",Vector2i(3,1),F.Stats.combat_stats(s,aman),"门槛")
	s.add_stone(0,F.data("MS-FIRE"))
	check("补到地2总量4，无需重新进场即为4/4",Vector2i(4,4),F.Stats.combat_stats(s,aman),"门槛")
	s.take_stone(0,0)
	check("再移走一颗地法力石后恢复3/1",Vector2i(3,1),F.Stats.combat_stats(s,aman),"门槛")
	s = trial("35","h=10 a=21 A=*")
	cast(s,"剑战虎")
	check("对方恰好有5费战魂时，火种不能伤害受保护的阿蛮",7,s.boards[1].attack_slots[0].current_dp,"规则","817.1")
	s = trial("36","d=* D=07")
	check("有护卫时进击能否越过护卫直击",false,CombatResolver.preview_attack(s,s.boards[0].defense_slots[0],PLAYER,-1).success,"战斗","项目护卫规则")
	for n: String in ["39","41","48"]:
		s = trial(n,"h=10 A=*")
		check("免疫战魂效果并不妨碍普通火种将其列为目标",true,F.data(n).card_name in str(menu(s).keys()),"规则","206.1")
	s = trial("42","a=*,11 A=M1-06")
	var protector: UnitInstance = s.boards[0].attack_slots[0]
	var damaging: UnitInstance = s.boards[1].attack_slots[0]
	check("防止对方战魂对己方玩家的3点特殊伤害",0,DamageResolver.hit(s,0,3,damaging,false).amount,"规则","800.6")
	check("不阻止对玩家的战斗伤害",3,DamageResolver.hit(s,0,3,damaging,true).amount,"战斗","800.5")
	check("盾3防止战斗伤害中的3点",1,DamageResolver.hit(s,protector,4,damaging,true).amount,"战斗","915.2")
	s = trial("43","a=* A=42")
	activate(s)
	check("盾3不能防止16伤，目标须离场",true,F.data("42") in s.graveyard[1],"规则","824")
	s = trial("44","a=*")
	var angel: UnitInstance = s.boards[0].attack_slots[0]
	check("防守区可依进击攻击",true,ActionValidator.has_advance(s,angel),"战斗","920.2")
	check("旧日模式的盾10挡住10点",0,DamageResolver.hit(s,angel,10).amount,"战斗","915.2")
	DamageResolver.deal(s,angel,16)
	check("受16点可防止伤害，扣盾后再生10",10,angel.current_dp,"战斗","915、916")
	s.leave_field(angel,s.hand[0])
	check("额外卡回手改为移出游戏",true,F.data("44") in s.removed[0] and s.hand[0].is_empty(),"规则","924.3")
	s = trial("47","a=* A=13")
	var actions := PrintDuel.activation_options(s,s.boards[0].attack_slots[0])
	check("墓地没有军团姬时不能起动",true,actions.is_empty(),"规则","302")
	s = trial("47","a=* g=07 A=13")
	activate(s)
	check("不能以墓地其他战魂代替军团姬支付",true,s.removed[0].is_empty() and s.hand[1].is_empty(),"规则","302")
	s = trial("47","a=* g=47,47,07")
	check("己墓两张同名，攻防应为3/3",Vector2i(3,3),F.Stats.combat_stats(s,s.boards[0].attack_slots[0]))
	s = trial("48","a=* A=48")
	check("己方只有自身，敌方同名不计，应为2/2",Vector2i(2,2),F.Stats.combat_stats(s,s.boards[0].attack_slots[0]))
	s = trial("49","a=* h=27 t=07,47,13,24")
	cast(s)
	events(s,"军团姬")
	check("因己方上升气流回手是否检索到军团姬",false,F.data("47") in s.hand[0])
	s = trial("51","a=* A=21")
	activate(s)
	check("起动1本回合不能重复减攻防",true,PrintDuel.activation_options(s,s.boards[0].attack_slots[0]).is_empty(),"时点","209.3.a")
	s = trial("57","h=* g=63,68 f=0000")
	check("墓地两张合格战魂，四颗异色足够部署",true,ActionValidator.can_play_card(s,0,F.data("57"),ATK,0)==OK_PLAY,"门槛")
	s = trial("57","h=* g=63 f=0000")
	check("同一张兼有两特征的牌能否抵两暗",false,ActionValidator.can_play_card(s,0,F.data("57"),ATK,0)==OK_PLAY,"门槛")
	s = trial("59","a=*,05 A=07")
	check("王仍会受到战斗伤害",1,DamageResolver.hit(s,s.boards[0].attack_slots[1],1,s.boards[1].attack_slots[0],true).amount,"战斗","800.5")
	s = trial("61","a=*")
	var wolf: UnitInstance = s.boards[0].attack_slots[0]
	DamageResolver.deal(s,wolf,3)
	check("非致命伤害后再生3恢复满防",4,wolf.current_dp,"战斗","916.2")
	s = trial("62","a=* A=M1-06")
	var evolved: UnitInstance = s.boards[0].attack_slots[0]
	DamageResolver.deal(s,evolved,2,s.boards[1].attack_slots[0])
	var follow := PrintDuel.damage_trigger_options(s,0)
	follow.merge(PrintDuel.leave_trigger_options(s))
	check("战魂造成特殊伤害后出现可选的破坏来源操作",true,not follow.is_empty(),"规则","800.6")
	s = trial("64","a=*")
	activate(s)
	check("回到手牌后无从手牌重复起动",true,PrintDuel.zone_activation_options(s,0,F.data("64"),"hand").is_empty() and s.hand[0]==[F.data("64")],"规则","209.3.c")
	s = trial("65","a=*")
	activate(s)
	check("起动一次后本回合不能再次起动",true,PrintDuel.activation_options(s,s.boards[0].attack_slots[0]).is_empty(),"时点","209.3.a")
	s = trial("66","a=*,07,07 d=07,07,07")
	check("满场时不能发动放置指示物的起动",true,PrintDuel.activation_options(s,s.boards[0].attack_slots[0]).is_empty(),"规则","601.7")
	s = trial("66","h=* g=53 f=550000")
	check("墓地仅有4费魔法时能否少一无部署",false,ActionValidator.can_play_card(s,0,F.data("66"),ATK,0)==OK_PLAY,"门槛")
	s = trial("67","a=* g=13")
	choose(PrintDuel.entry_options(s,s.boards[0].attack_slots[0]))
	check("墓地只有战魂，无论版本都不可回收",true,s.hand[0].is_empty())
	s = trial("69","A=* h=13,24")
	s.begin_priority_window(1)
	check("对方回合持权也不能起动侍女艾伦",true,PrintDuel.activation_options(s,s.boards[1].attack_slots[0]).is_empty(),"时点","209.3")
	s.finish_chain_resolution()
	s = trial("70","a=* f=550000")
	check("暗2总量6不能支付暗3无3起动",true,PrintDuel.activation_options(s,s.boards[0].attack_slots[0]).is_empty(),"门槛")
	s = trial("71","h=* g=AS-59")
	s.discard_card(0,F.data("71"))
	check("从手牌送墓也应可放置墓中亡灵",true,not events(s).is_empty(),"规则","825.1")
	s = trial("71","a=* g=AS-59")
	s.leave_field(s.boards[0].attack_slots[0],s.hand[0])
	check("只回手没有送墓时不可复活",true,events(s).is_empty(),"规则","602.1")
	for n: String in ["68","81"]:
		s = trial(n,"a=* A=21")
		var host: UnitInstance = s.boards[1].attack_slots[0]
		PrintDuel.attach_arm(host,F.data("AS-06"))
		if n=="68": choose(PrintDuel.entry_options(s,s.boards[0].attack_slots[0]),"流刃")
		else: activate(s,"流刃")
		var area := s.graveyard[1] if n=="68" else s.hand[1]
		check("5费且风上有2费流刃，只处理灵魂武装并保留宿主",true,F.data("AS-06") in area and s.boards[1].attack_slots[0]==host,"规则","802.5、830")
	s = trial("83","a=* t=07,13,24,30,32,41,06")
	s.leave_field(s.boards[0].attack_slots[0],s.hand[0])
	events(s,"墨灵")
	check("顶六无精灵时是否能检索第七张",false,F.data("06") in s.hand[0])

func test_magic() -> void:
	var attached := {"19":"13","37":"21","72":"64","73":"64","74":"64","79":"63"}
	for n: String in attached:
		var base: String = attached[n]
		var s := trial(n,"h=* a="+base+",07")
		var labels := str(menu(s).keys())
		check("可选合格宿主，排除无关的萤火虫",true,F.data(base).card_name in labels and "萤火虫" not in labels,"结界","802.8")
		cast(s,F.data(base).card_name)
		var host: UnitInstance = s.boards[0].attack_slots[0]
		var bound: bool = s.boards[0].shield_targets.get(0)==host and s.boards[0].magic_slots[0]==F.data(n)
		check("使用后魔法与选定基底建立关联",true,bound,"结界","802.1–3")
		if not bound: continue
		s.leave_field(host,s.hand[0])
		check("基础卡回手，结界一同回手",true,F.data(base) in s.hand[0] and F.data(n) in s.hand[0],"结界","802.4")
		s = trial(n,"h=* a="+base)
		cast(s)
		host = s.boards[0].attack_slots[0]
		s.leave_field(host,s.graveyard[0],null,false,true)
		check("基础卡被破坏时结界也入墓且不占魔法位",true,F.data(n) in s.graveyard[0] and F.data(base) in s.graveyard[0] and s.boards[0].magic_slots[0]==null,"结界","802.4")
		s = trial(n,"h=* a="+base+" m=18,26,38")
		check("三格魔法区满时不继续放置",true,menu(s).is_empty(),"结界","项目魔法位限制")
		if F.data(n).is_unique_on_field:
			s = trial(n,"h=* a="+base+" m=*")
			check("有同名唯一结界时禁止再施放",true,menu(s).is_empty(),"结界","907.3")
	for n: String in ["37","73"]:
		var s := trial(n,"h=* a="+str(attached[n]))
		cast(s)
		var host: UnitInstance = s.boards[0].attack_slots[0]
		var before := host.temporary_piercing if n=="37" else host.strikes_first()
		TurnSteps.end_turn(s)
		TurnSteps.pass_start(s)
		var after := host.temporary_piercing if n=="37" else host.strikes_first()
		var key := "突袭" if n=="37" else "先攻"
		check("结界仍在，跨回合保留"+key,true,before and s.boards[0].magic_slots[0]==F.data(n) and after,"结界","803.1、900")
		s = trial(n,"h=* a="+str(attached[n]))
		cast(s)
		host = s.boards[0].attack_slots[0]
		s.send_magic_to_grave(0,s.boards[0].remove_magic(0))
		check("单独移走结界后是否仍保有"+key,false,host.temporary_piercing if n=="37" else host.strikes_first(),"结界","802.5")
		check("单独移走结界立即撤销攻防加值",true,host.current_ap==host.card_data.attack_power and host.current_dp==host.card_data.defense_power,"结界","802.5")
	var s := trial("19","h=* a=13 H=10 F=00")
	cast(s)
	s.begin_priority_window(1)
	var options: Dictionary = Response.options(s,1).get(F.data("10"),{})
	check("对方火种能否指定被迷彩保护的杰克",false,"杰克" in str(options.keys()),"结界","G1-19")
	s.finish_chain_resolution()
	s = trial("19","h=* a=13 H=M1-06")
	cast(s)
	var src := F.place(s,"M1-06",1)
	check("对方4费战魂的进场效果能否指定被保护的杰克",false,"杰克" in str(PrintDuel.entry_options(s,src).keys()),"结界","817.1")
	s = trial("38","m=* f=-")
	s.add_stone(0,F.data("MS-EARTH"))
	events(s,"抽")
	check("既有魔力种子，效果放置法力石也抽一",1,s.hand[0].size(),"结界","601.1")
	s = trial("38","m=* f=-")
	s.add_stone(1,F.data("MS-EARTH"))
	events(s,"抽")
	check("对方法力石进场不抽牌",0,s.hand[0].size(),"结界","G1-38")
	s = trial("74","h=* a=64 S=P2-03 L=15")
	cast(s)
	s.active_player_id = 1
	var stone_opts := PrintDuel.stone_options(s,1,0)
	assert(not stone_opts.is_empty(),"P2-03 对照局需可起动")
	choose(stone_opts,"全部法力石")
	check("对方用P2-03破坏其法力石，出现选择玩家的2伤触发",true,F.data("P2-03") in s.graveyard[1] and (not events(s).is_empty() or s.player_hp!=[30,15]),"结界","G1-74")
	s = trial("79","h=* a=63 A=11")
	cast(s)
	var command := PrintDuel.EffectRuntime.magic_activation_options(s,0,0,F.data("79"))
	choose(command,"絮飞")
	check("一次起动结算后，魔法位本回合不再可起动",true,not command.is_empty() and PrintDuel.EffectRuntime.magic_activation_options(s,0,0,F.data("79")).is_empty(),"时点","209.3.a")
	s = trial("80","m=* a=48 H=10 F=00")
	var holy := PrintDuel.EffectRuntime.magic_activation_options(s,0,0,F.data("80"))
	choose(holy)
	s.begin_priority_window(1)
	options = Response.options(s,1).get(F.data("10"),{})
	check("起动后英灵能否成为对方火种目标",false,"英战灵" in str(options.keys()),"结界","G1-80")
	s.finish_chain_resolution()

func test_more() -> void:
	for n: String in ["47","48","63"]:
		code = n
		var cap := 30 if n=="63" else 50
		var main := []
		for i in cap: main.append("G1-"+n)
		while main.size()<50: main.append("G1-%02d"%(main.size()-29))
		check("军团按图示上限可加入合法主卡组",true,DeckManager.validate_deck(main,[]).is_legal,"构筑","921.2")
		main.append("G1-"+n)
		check("军团超上限一张时构筑是否合法",false,DeckManager.validate_deck(main,[]).is_legal,"构筑","921.2")
	code = "44"
	var zones := DeckManager.card_zone_permission(F.data("44"),[])
	check("构筑只能放入额外卡组",true,zones.can_extra and not zones.can_main,"构筑","924.2")
	var s := trial("44","e=* a=G2-121,G2-123")
	check("仅两张合格虚华时无额外放置",true,PrintDuel.zone_activation_options(s,0,F.data("44"),"extra").is_empty(),"规则","G1-44")
	s = trial("44","e=* a=G2-121,G2-123,G2-124")
	check("三张各6费以上虚华时额外可放置",true,not PrintDuel.zone_activation_options(s,0,F.data("44"),"extra").is_empty(),"规则","G1-44")
	s = trial("10-SP37","h=* f=-")
	check("零法力不能施放SP火种",true,menu(s).is_empty(),"门槛")
	s = trial("60","h=* f=-")
	check("零法力时能否在攻1使用",false,ActionValidator.can_play_card(s,0,F.data("60"),ATK,0)==OK_PLAY,"门槛")
	s = trial("60","a=* D=07")
	CombatResolver.resolve_combat(s,s.boards[0].attack_slots[0],Enums.TargetType.DEFENSE_ZONE,0)
	check("6攻击破1防应有5点突袭伤害",25,s.player_hp[1],"战斗","903.2")
	s = trial("40","a=* t=07,13,24,30,34,51,43")
	choose(PrintDuel.entry_options(s,s.boards[0].attack_slots[0]),"业火")
	check("顶六没有天启，第七张天启不可入手",true,s.hand[0].is_empty())
	s = trial("68","a=* A=11,13")
	var options := PrintDuel.entry_options(s,s.boards[0].attack_slots[0])
	var labels := choose(options,"杰克")
	check("同一局中两个合规战魂均可选择",true,"杰克" in str(labels) and "絮飞" in str(labels))
	s = trial("83","a=* t=07,13,24,30,32,41,06,82")
	s.leave_field(s.boards[0].attack_slots[0],s.graveyard[0],null,false,true)
	events(s,"墨灵")
	check("顶六没有精灵时不能把无关战魂加入手牌",true,s.hand[0].is_empty())
