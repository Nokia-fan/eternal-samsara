extends "res://tests/pack_review/checks.gd"

## 交叉复测。每个场面都建立一场独立的实卡对局。预期由白皮书和对应卡号给出。
const EC := preload("res://core/EarlyCombat.gd")
const Auras := preload("res://core/EarlyAuras.gd")

func run() -> void:
	seed(823)
	CardDatabase.initialize()
	changing_damage()
	claw_groups()
	prevent_special()
	global_spells()
	counter_links()
	crystals()
	no_hand()
	boarding()
	var failed := 0
	for item: Dictionary in audits:
		if not item.ok:
			print("FAIL ",item.id," ",item.test," | ",item.want," | ",item.got)
			failed += 1
	F.dump("interactions",{"checks":audits,"engine":Engine.get_version_info().string})
	print("INTERACTIONS_COMPLETE checks=",audits.size()," deviations=",failed)
	quit(1 if failed else 0)

func changing_damage() -> void:
	var s := setup("G1-57","a=* D=42,39,11")
	var wolf: UnitInstance = s.boards[0].attack_slots[0]
	var guard: UnitInstance = s.boards[1].defense_slots[0]
	var protected: UnitInstance = s.boards[1].defense_slots[1]
	var normal: UnitInstance = s.boards[1].defense_slots[2]
	var attack := DMG.hit(s,guard,5,wolf,true)
	check("护盾三先防止，只有剩余两点转为指示物",[3,0,2],[attack.prevented,attack.amount,attack.minus_ap_counters],"伤害","824.5、915.2")
	check("预览不改变受击战魂",[4,5],stats(guard))
	DMG.deal(s,guard,5,wolf,false,true)
	check("结算只降两攻，防御未受损",[2,5],stats(guard))
	check("两枚负修正指示物可以分别移除",2,guard.counter_list().size(),"指示物","828.7")
	if guard.counter_list().size() == 2:
		guard.remove_counter(guard.counter_list()[0].serial)
		check("移除一枚恢复一点攻击力",[3,5],stats(guard))
	attack = DMG.hit(s,protected,2,wolf,true)
	check("对方战魂免疫使指示物效果不适用，保留战伤",[2,0],[attack.amount,attack.minus_ap_counters],"伤害","831.1")
	attack = DMG.hit(s,normal,2,wolf,false)
	check("天启·不破完全防止特殊伤害，不能转出指示物",[2,0,0],[attack.prevented,attack.amount,attack.minus_ap_counters],"伤害","824.5")
	attack = DMG.hit(s,normal,2,wolf,true)
	check("同一战魂正常承受组群的战斗伤害替代",[0,2],[attack.amount,attack.minus_ap_counters])
	s = setup("G1-57","a=* D=M1-67")
	wolf = s.boards[0].attack_slots[0]
	guard = s.boards[1].defense_slots[0]
	DMG.deal(s,guard,2,wolf,false,true)
	check("妒恨天使完全防止仍派发防止事件",true,not s.pending_leave_triggers.is_empty() or not s.pending_damage_prevention_triggers.is_empty(),"触发","824.5")
	s = setup("G1-17","h=* A=57")
	cast(s)
	var token: UnitInstance = s.boards[0].face_up_units()[0]
	attack = DMG.hit(s,token,2,s.boards[1].attack_slots[0],true)
	check("替代指示物不再承载减攻指示物",0,attack.minus_ap_counters,"伤害","828.8.3")

func claw_groups() -> void:
	var s := setup("G1-79","h=* a=58 D=07 t=24,21 f=5500")
	cast(s)
	var wolf: UnitInstance = s.boards[0].attack_slots[0]
	check("宿主本有一次攻击",1,wolf.get_max_attacks_per_turn())
	activate(s,"萤火虫")
	drain(s)
	check("结界亲自击破，组群获得追加攻击且抽一张",[2,["G1-24"],["G1-07"]],[wolf.get_max_attacks_per_turn(),F.ids(s.hand[0]),F.ids(s.graveyard[1])],"组群","803.1")
	s = setup("G1-79","h=* a=57 D=11,42")
	cast(s)
	activate(s,"絮飞")
	drain(s)
	check("由魔法起动，天启·不破不会挡住，组群改为减攻",[0,4],stats(s.boards[1].defense_slots[0]),"组群","803.1、805.1")
	s = setup("G1-79","h=* a=63,62 A=62")
	cast(s)
	wolf = s.boards[0].attack_slots[0]
	var opts := PrintDuel.activation_options(s,wolf)
	check("对方达尔文德有魔法抗性三，不出现在对象里",false,contains_choice(opts,"对方攻1"),"对象","917.2")
	activate(s,"己方攻2")
	var offers := PrintDuel.leave_trigger_options(s)
	check("己方达尔文德可反破坏实际造成伤害的结界",true,contains_choice(offers,"愤怒的爪痕"),"来源","805.1")
	drain(s,"破坏伤害来源")
	check("只破坏爪痕，宿主留场",[true,[],["G1-79"]],[wolf == s.boards[0].attack_slots[0],F.ids(wolf.attached_enchantments),F.ids(s.graveyard[0])],"结界","802.5")

func _fixed_damage(s: GameState,event: Dictionary) -> Dictionary:
	return {"对方玩家":s.apply_damage_to_player.bind(1-event.owner_id,2,false,event.owner_id)}

func prevent_special() -> void:
	var s := setup("G1-42","a=* A=M1-67")
	s.queue_card_event(1,F.data("M1-67"),_fixed_damage)
	drain(s)
	check("未入连锁的战魂触发同样防止",30,s.player_hp[0],"来源","805.1")
	s.queue_card_event(1,F.data("74"),_fixed_damage)
	drain(s)
	check("来源换成魔法，防止不适用",28,s.player_hp[0],"来源","805.1")
	check("结算后不遗留临时控制者",-1,s.current_effect_controller)
	s = setup("G1-74","h=* a=64 A=42")
	cast(s)
	s.record_grave(1,F.data("79"),"magic",true)
	drain(s,"对方玩家")
	check("龙人凭依的实际送墓触发可穿过只防战魂的保护",28,s.player_hp[1],"来源","805.1")

func global_spells() -> void:
	var s := setup("G1-75","h=* a=07 A=03,12,07 f=55555555")
	cast(s)
	check("五费毁灭之光不能作用于对方魔法抗性五",[["G1-03"],[]],[s.boards[1].face_up_units().map(func(unit: UnitInstance) -> String: return unit.card_data.id),s.boards[0].face_up_units()],"全体","303.3、917.2")
	s = setup("G1-75","h=* a=M3-16 A=12 f=000000")
	cast(s)
	check("水莲使六枚火石产生的法力可视为暗属性，X足够破坏六费",true,s.graveyard[1].has(F.data("12")),"费用","818")
	s = setup("S1-06","t=*,21 a=01,07 A=M1-74,11 D=07 f=222000")
	s.start_turn()
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	cast(s)
	check("回手不会移动柏骥和受鲁西菲尔德保护的全体战魂",[["G1-07"],[],3],[F.ids(s.hand[0]),F.ids(s.hand[1]),s.boards[1].face_up_units().size()],"全体","303.3、831.1")
	s = setup("S2-04","h=* a=S2-02 A=M1-74,11 D=07")
	cast(s)
	check("泥石流会破坏己方岩石，不伤受魔法免疫保护的战魂",[1,3,4],[s.graveyard[0].count(F.data("S2-02")),s.boards[1].face_up_units().size(),s.boards[1].attack_slots[1].current_dp],"全体","303.3、831.1")

func _skill(s: GameState,u: UnitInstance,part: String = "") -> bool:
	var options := PrintDuel.activation_options(s,u)
	for label: String in options:
		if part.is_empty() or part in label: return s.queue_chain_effect(u.owner_id,u.card_data,"field",label,options[label],s.effect_chain.is_open,u)
	return false

func _counter(s: GameState) -> Dictionary:
	return PrintDuel.zone_activation_options(s,1,F.data("12"),"hand")

func counter_links() -> void:
	var s := setup("G1-12","a=69 H=*,07 F=111")
	var unit: UnitInstance = s.boards[0].attack_slots[0]
	check("自毁作为费用即刻进墓",true,_skill(s,unit) and s.graveyard[0].has(unit.card_data))
	var actions := _counter(s)
	check("离场来源仍留待结算的起动",1,actions.size(),"连锁","209.3.d")
	choose(actions)
	check("无效已付费起动，不再破坏离场牌",[0,["G1-12"],["G1-69"],["G1-07"],true],[s.effect_chain.items.size(),F.ids(s.graveyard[1]),F.ids(s.graveyard[0]),F.ids(s.hand[1]),s.has_priority(1)],"规则","209.5.d")
	s = setup(code,"a=65,S1-03 H=*,* F=111")
	var first: UnitInstance = s.boards[0].attack_slots[0]
	var second: UnitInstance = s.boards[0].attack_slots[1]
	check("首个战魂起动在链上",true,_skill(s,first))
	s.pass_response_priority(1)
	check("第二个战魂起动进入同一连锁",true,_skill(s,second))
	actions = _counter(s)
	check("可单独选择栈底和栈顶起动",2,actions.size(),"连锁","304.2")
	var stale := actions.duplicate()
	choose(actions,"尼采特")
	choose(stale,"尼采特")
	check("无效指定的旧环，重选过期动作不多弃牌",[["G1-65"],1,1],[F.ids(s.graveyard[0]),s.effect_chain.items.size(),s.hand[1].size()])
	if s.effect_chain.items.size() == 1:
		check("另一个实例的效果仍等待结算",second.get_instance_id(),s.effect_chain.items[0].source_unit.get_instance_id())
		settle(s)
		check("神速之鹰的攻击修正仍生效",3,second.current_ap)
	s = setup(code,"a=65 H=* F=111")
	unit = s.boards[0].attack_slots[0]
	unit.temporary_opponent_immunity = true
	check("战魂处于对方效果免疫时起动合法",true,_skill(s,unit))
	check("不能指定受完整免疫保护的来源",true,_counter(s).is_empty(),"对象","831.1")
	settle(s)
	s = setup(code,"a=47,47 g=47 A=11 H=* F=111")
	second = s.boards[0].attack_slots[1]
	check("同名第二个实例起动",true,_skill(s,second))
	choose(_counter(s))
	check("只处置第二个同名实例",[true,true],[s.boards[0].attack_slots[0]!=null,s.boards[0].attack_slots[1]==null],"对象","303.2")
	for id: String in ["G1-55","G1-56"]:
		s = setup(id,"h=M8-69 H=* f=0 F=4444")
		check("对方圣域宣言成功",true,declare(s))
		check("对方使用中的圣域也不能被反制",false,Response.options(s,1).has(F.data(id)),"圣域","911.3")
		settle(s)


func crystals() -> void:
	var s := setup("G1-18","m=*,* t=07,13,21,24,32")
	var c := F.data(code)
	var a := CardEffectRuntime.magic_activation_options(s,0,0,c)
	check("第一枚冰晶宣言",true,not a.is_empty() and s.queue_chain_effect(0,c,"magic",a.keys()[0],a.values()[0]))
	s.pass_response_priority(1)
	var available := Response.activated_effect_options(s,0)
	check("同名魔法只剩第二个槽位可用",1,available.size(),"连锁","209.3")
	if available.size() == 1:
		var selected: Dictionary = available[0].options
		check("第二枚冰晶可独立入链",true,s.queue_chain_effect(0,c,"magic",selected.keys()[0],selected.values()[0]))
		settle(s)
		check("两枚各结算一次，独立进墓并合计抽四张",[2,4,1,[]],[s.graveyard[0].count(c),s.hand[0].size(),s.deck[0].size(),F.ids(s.boards[0].magic_slots)])
		check("过期动作不能重复消费",false,s.queue_chain_effect(0,c,"magic",a.keys()[0],a.values()[0]))

func no_hand() -> void:
	var s := setup("G1-70","a=03 h=* f=55000")
	s.boards[0].attack_slots[0].lose_traits_for_turn()
	check("临时失去特征仍按本来特征龙",false,PrintDuel.zone_activation_options(s,0,F.data(code),"hand").is_empty(),"本来特征")
	s = setup(code,"a=* H=07 f=555000")
	var u: UnitInstance = s.boards[0].attack_slots[0]
	s.exile_on_leave[u] = true
	activate(s)
	check("破坏后改为移出仍启动禁令",true,s.used.has("no_hand:1"))
	s.active_player_id = 1
	var c := F.data("07")
	check("手牌不能作法力石，手牌和置石次数保持原样",[false,false,1,false],[s.mana_placement(1,c).is_valid(),s.place_card_as_mana(1,c),s.hand[1].size(),s.has_placed_mana_this_turn],"置石","206.6.c")

func boarding() -> void:
	var s := setup("G1-15","a=*,13,14")
	var ship_unit: UnitInstance = s.boards[0].attack_slots[0]
	var passenger: UnitInstance = s.boards[0].attack_slots[1]
	check("搭载进入连锁",true,_skill(s,ship_unit,"攻2"),"起动","919.3")
	s.leave_field(passenger,s.hand[0])
	settle(s)
	check("失去搭载目标后本回合次数已用，不再允许改选",[0,false],[ship_unit.mounted_spirits.size(),contains_choice(PrintDuel.activation_options(s,ship_unit),"搭载战魂")],"起动","209.3.e、305.8")
