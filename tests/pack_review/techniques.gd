extends "res://tests/pack_review/checks.gd"

## 先保留宣言时的候选对象，随后改变区域，确认结算没有偷换对象。
const M := preload("res://core/M1Units.gd")

func run() -> void:
	seed(1228)
	CardDatabase.initialize()
	hand_rules()
	piles()
	boarding()
	stones()
	magic_area()
	passenger_auras()
	var failed := 0
	for row: Dictionary in audits:
		if not row.ok:
			print("FAIL ",row.id," ",row.test," | ",row.want," | ",row.got)
			failed += 1
	F.dump("techniques",{"checks":audits,"engine":Engine.get_version_info().string})
	print("TECHNIQUES_COMPLETE checks=",audits.size()," deviations=",failed)
	quit(1 if failed else 0)

func action_in(options: Dictionary,part: String) -> Callable:
	for label: String in options:
		if part in label: return options[label]
	check("能选择"+part,true,false,"入口",str(options.keys()))
	return Callable()

func options_for(s: GameState) -> Dictionary:
	return PrintDuel.zone_activation_options(s,0,F.data(code),"hand")

func use(s: GameState,part: String) -> bool:
	var host: UnitInstance = s.boards[0].attack_slots[0]
	var choices := PrintDuel.activation_options(s,host)
	var action := action_in(choices,part)
	if not action.is_valid(): return false
	return s.queue_chain_effect(0,host.card_data,"field",part,action,false,host)

func step(choices: Dictionary,part: String) -> Dictionary:
	var action := action_in(choices,part)
	return PrintDuel.resolve(action) if action.is_valid() else {}

func hand_rules() -> void:
	for sample: Array in [
		["M2-10","h=* a=M2-05,M2-05,13 f=0500"],
		["M2-10","h=* a=M2-05,M2-05,M2-05 f=0000"],
		["M2-42","h=* s=07 f=-"],
		["M2-43","h=* f=33011"],
		["M2-46","h=* f=4 g=13,07"],
		["M2-63","h=* f=5500 g=M2-104,13"],
		["M2-64","h=* f=5500 g=M3-66,M3-66 a=M9-28"],
		["M2-65","h=* f=55000 a=13,07"],
		["M3-68","h=* a=13 f=500"]
	]:
		var t := setup(sample[0],sample[1])
		check("门槛、特征或材料不足不显示规则入口",true,options_for(t).is_empty(),"规则",sample[1])
		check("不会提前支付",[[sample[0]],false],[F.ids(t.hand[0]),t.spirit_used(0)])
	var s := setup("M2-42","h=* s=07,13 f=-")
	var first := step(options_for(s),"法力石1")
	check("已选石不重复",false,contains_choice(first,"法力石1"))
	var commit := action_in(step(first,"法力石2"),"攻击区2")
	check("确定位置前两石仍在",["G1-07","G1-13"],F.ids(s.stones[0]))
	s.move_stone_out(0,1,"hand")
	s.add_stone(0,F.data("13"),false,true)
	if commit.is_valid(): PrintDuel.resolve(commit)
	check("旧命令不破坏同编号的新石",[2,0,0,true],[s.stones[0].size(),s.graveyard[0].size(),s.boards[0].face_up_units().size(),F.data(code) in s.hand[0]])
	s = setup("M2-10","h=* a=M2-05,M2-05,M2-05 d=07,13,11 f=0500")
	var select := options_for(s)
	for option: String in ["我方攻2","我方攻1","我方攻3"]:
		select = step(select,option)
	check("满场只可选择即将腾空的三格",[3,false],[select.size(),contains_choice(select,"防守区")])
	step(select,"攻击区2")
	check("三张同印材料只支付一次",[["M2-05","M2-05","M2-05"],[],false],[F.ids(s.graveyard[0]),F.ids(s.hand[0]),s.spirit_used(0)])
	var entry: UnitInstance = s.boards[0].attack_slots[1]
	check("占用释放出的原位",true,entry != null and entry.card_data == F.data(code))
	s = setup("M2-64","h=* f=5500 g=M3-66,M3-66 M=M2-91")
	check("安宁树海消除墓地效果，不抹去幽冥特征",false,options_for(s).is_empty())
	select = step(step(options_for(s),"墓地2"),"墓地1")
	step(select,"防守区3")
	check("反序指定的同名卡分别移出",[["M3-66","M3-66"],[],[],false],[F.ids(s.removed[0]),F.ids(s.graveyard[0]),F.ids(s.hand[0]),s.spirit_used(0)])

func piles() -> void:
	var s := setup("M3-06","a=*,13 g=07,24")
	var ally: UnitInstance = s.boards[0].attack_slots[1]
	var original := ally.current_ap
	check("可指定墓地第二张",true,use(s,"墓地2 "+F.data("24").card_name+" · 给我方攻2"))
	s.hand[0].append(s.graveyard[0].pop_front())
	settle(s)
	check("前一张移走，仍移出唯一的原目标",[["G1-24"],[],1],[F.ids(s.removed[0]),F.ids(s.graveyard[0]),ally.current_ap-original])
	s = setup("M3-06","a=* g=24,07")
	check("指定首张",true,use(s,"墓地1"))
	s.hand[0].append(s.graveyard[0].pop_front())
	original = s.boards[0].attack_slots[0].current_ap
	settle(s)
	check("指定牌消失不能拿同下标的另一张支付",[[],["G1-07"],0],[F.ids(s.removed[0]),F.ids(s.graveyard[0]),s.boards[0].attack_slots[0].current_ap-original])
	s = setup("M2-33","a=*")
	s.removed[0] = F.cards("07,M2-29")
	check("指定移出区第二张",true,use(s,"移出区2"))
	s.hand[0].append(s.removed[0].pop_front())
	settle(s)
	check("移出区下标变化，原目标唯一可辨",[[],2],[F.ids(s.removed[0]),s.boards[0].face_up_units().size()])
	s = setup("M2-33","a=*")
	s.removed[0] = F.cards("M2-29,M2-29")
	check("可单独选中第二张同印",true,use(s,"移出区2"))
	s.hand[0].append(s.removed[0].pop_back())
	settle(s)
	check("所选同印离开不能挪用第一张",[["M2-29"],1],[F.ids(s.removed[0]),s.boards[0].face_up_units().size()])

	s = setup("M3-66","a=*")
	s.removed[1] = F.cards("M2-15,M3-66")
	var target: UnitInstance = s.boards[0].attack_slots[0]
	var choices := PrintDuel.activation_options(s,target)
	check("不能变为载具",false,contains_choice(choices,"对方移出区1"))
	s.removed[1].append(F.data("13"))
	check("选择实卡而非格位",true,use(s,"对方移出区3"))
	s.removed[1].remove_at(2)
	settle(s)
	check("移出区目标离开后不改写数值",[0,3],stats(target))
	check("失败仍占起动次数",true,PrintDuel.activation_options(s,target).is_empty())

func boarding() -> void:
	var s := setup("M3-24","a=* h=M2-14,13 g=M1-75,M3-23")
	var host: UnitInstance = s.boards[0].attack_slots[0]
	var options := PrintDuel.activation_options(s,host)
	check("手牌只公开区域，墓地可见；必须同时具备机械和人类",[true,false,false,true],
		[contains_choice(options,"从手牌"),contains_choice(options,"基德"),contains_choice(options,"墓地1"),contains_choice(options,"墓地2")],"规则","303.4")
	check("宣告从手牌结界",true,use(s,"从手牌"))
	s.graveyard[0].append(s.hand[0].pop_front())
	settle(s)
	check("结算时手牌已无法选择，不自动改取墓地",[[],["G1-13"],3],[F.ids(host.mounted_spirits),F.ids(s.hand[0]),s.graveyard[0].size()])
	s = setup("M3-29","a=*,M3-25 g=M3-26,M3-26")
	host = s.boards[0].attack_slots[0]
	options = PrintDuel.activation_options(s,host)
	check("至少选一张才可结束",false,contains_choice(options,"结束选择"))
	var first := action_in(options,"我方攻2")
	var second := EffectChain.additional_choices(first)
	check("首张预选不入链且同一张不复选",[0,false,true],[s.effect_chain.items.size(),contains_choice(second,"我方攻2"),contains_choice(second,"结束选择")])
	var last := EffectChain.additional_choices(action_in(second,"墓地2"))
	var commit := action_in(last,"墓地1")
	check("含两个同号实体，只入链一次",true,s.queue_chain_effect(0,host.card_data,"field","三张黑潮",commit,false,host))
	s.leave_field(s.boards[0].attack_slots[1],s.hand[0])
	settle(s)
	check("战区目标消失，其余两张同名仍各自结界",[["M3-26","M3-26"],["M3-25"],[]],[F.ids(host.mounted_spirits),F.ids(s.hand[0]),F.ids(s.graveyard[0])])

func stones() -> void:
	for all_gone: bool in [false,true]:
		var s := setup("M3-112","s=*,MS-EARTH,MS-EARTH A=13,24")
		var options := PrintDuel.stone_options(s,0,0)
		var next := EffectChain.additional_choices(action_in(options,"攻击区"))
		var last := EffectChain.additional_choices(action_in(next,"攻1"))
		check("选第二张前同一战魂与目标格都不再列出",[false,false,true],[contains_choice(last,"攻1"),contains_choice(last,"防守区1"),contains_choice(last,"停止移动")])
		var commit := action_in(last,"攻2")
		check("两个公开对象只占一层",true,s.queue_chain_effect(0,F.data(code),"mana","独角鲨",commit))
		s.leave_field(s.boards[1].attack_slots[0],s.hand[1])
		if all_gone: s.leave_field(s.boards[1].attack_slots[1],s.hand[1])
		settle(s)
		check("剩余目标仍生效，全失则来源仍为石",[3,0,0] if all_gone else [2,1,1],[s.stones[0].size(),s.boards[0].face_up_units().size(),s.boards[1].get_guard_units().size()])

func magic_area() -> void:
	for spell: String in ["G1-18","S3-04","M1-104","M2-79","G2-200"]:
		var s := setup(spell,"h=* m=G1-38,M1-140,M1-106")
		var options := menu(s)
		check("已有三张持续魔法，仍能宣言第四张",false,options.is_empty())
		if options.is_empty(): continue
		check("宣言有效",true,declare(s))
		check("响应期间其他魔法占据空位",true,s.boards[0].add_magic(F.data("M1-125")))
		settle(s)
		check("依结算顺序放到下一空位",[5,true,[]],[s.boards[0].magic_count(),s.boards[0].magic_slots.back()==F.data(code),F.ids(s.hand[0])])
		s = setup(spell,"h=*")
		s.boards[0].sea_replaces_magic = true
		check("命运之海替换魔法区后不提供正常部署",true,menu(s).is_empty())

func passenger_auras() -> void:
	# 两位同名乘员各有同名结界，位置可能相同，菜单不能覆盖。
	for seat in [1,2]:
		var s := setup("M1-117","h=* a=S3-06,50,50")
		var board := s.boards[0]
		var boat: UnitInstance = board.attack_slots[0]
		var riders: Array[UnitInstance] = [board.attack_slots[1],board.attack_slots[2]]
		for rider: UnitInstance in riders:
			preload("res://core/EarlyAuras.gd").attach(s,0,F.data("M1-121"),rider)
			check("原战位带着凝云盾搭载",true,Veh.attach(s,boat,rider.card_data,rider))
		var choices := menu(s)
		var view: Array = FM.overview(s,0).attached
		check("载具相同，两份同名结界可以分别点选",[2,true,true],
			[choices.size(),contains_choice(choices,"乘员1"),contains_choice(choices,"乘员2")])
		check("清单能区别两份结界的宿主",true,view.size()==2 and view[0].binding!=view[1].binding)
		var queued := declare(s,"乘员%d"%seat)
		check("分别宣言乘员%d的结界"%seat,true,queued)
		if queued:
			settle(s)
			check("只送回已选择的一份盾，乘员本身均留在船上",[0,1,2,"M1-121"],
				[riders[seat-1].attached_enchantments.size(),riders[2-seat].attached_enchantments.size(),
				boat.mounted_spirits.size(),s.deck[0].back().id])
