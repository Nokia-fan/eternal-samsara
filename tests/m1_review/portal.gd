extends "res://tests/m1_review/law.gd"

const Portal := preload("res://core/M1Portal.gd")
const Magic := preload("res://core/FieldMagic.gd")

func run() -> void:
	_control()
	for id: Variant in [128,"G2-223"]:
		_portal(id)
		_turn(id)
		_multiple(id)
		_after(id)

func _start_draw(s: GameState) -> void:
	s.start_turn()
	assert(s.current_phase==Enums.Phase.TURN_START and s.has_priority(0))
	s.pass_response_priority(0)
	s.pass_response_priority(1)

func _control() -> void:
	var s:=state()
	s.deck[0]=[]
	s.removed[0]=cards([7,8])
	_start_draw(s)
	check(128,"对照：没有传送器，空牌库实际抽牌立即判负，移出牌不动",s.is_game_over and s.winner_id==1 and s.removed[0]==cards([7,8]))
	s=state()
	s.deck[0]=cards([8])
	_start_draw(s)
	check(128,"对照：抽到最后一张时正常进入行动阶段",not s.is_game_over and s.hand[0]==cards([8]) and s.current_phase==Enums.Phase.ACTION and s.has_priority(0))

func _setup(id: Variant,removed: Array) -> GameState:
	var s:=state([],"光光风风风暗")
	s.deck[0]=[]
	s.removed[0]=cards(removed)
	assert(s.boards[0].place_magic(card(id),0))
	return s

func _portal(id: Variant) -> void:
	var s:=state([id],"光光暗暗暗暗")
	s.deck[0]=cards([7,"M2-60","M2-60","S6-03",8])
	s.removed[0]=cards([44])
	play(s,id)
	check(id,"进场触发尚未选时不提前清空",s.deck[0].size()==5 and s.pending_leave_triggers.size()==1)
	event(s,"移出全部")
	check(id,"牌库依序移出，保留此前的移出卡和三张独立触发",s.deck[0].is_empty() and s.removed[0]==cards([44,7,"M2-60","M2-60","S6-03",8]) and s.pending_leave_triggers.size()==3)
	event(s,"移回手牌")
	event(s,"不发动")
	event(s,"抽1张")
	check(id,"两个同名副本分别决定，第三张移出后抽牌也换为自选",s.pending_leave_triggers.size()==1 and s.hand[0]==cards(["M2-60"]))
	event(s,"移出区1")
	check(id,"可以取回原先就在移出区的牌，移出事件队列排空",s.hand[0]==cards(["M2-60",44]) and s.removed[0]==cards([7,"M2-60","S6-03",8]) and s.pending_leave_triggers.is_empty())
	assert(Magic.destroy(s,0,Magic.entries(s,0)[0]))
	s.draw_card(0)
	check(id,"传送器离场后恢复普通抽牌，空牌库判负",s.is_game_over and s.winner_id==1)

func _turn(id: Variant) -> void:
	var s:=_setup(id,[7,8,"S1-06"])
	_start_draw(s)
	check(id,"有多个候选时停在抽牌步骤，禁止双方行动",not s.is_game_over and s.current_phase==Enums.Phase.DRAW and not s.has_priority(0) and not s.has_priority(1) and s.hand[0].is_empty())
	var menu:=PrintDuel.leave_trigger_options(s)
	var action:=option(menu,"撼地暴风")
	PrintDuel.resolve(action)
	PrintDuel.resolve(action)
	check(id,"改取限抽牌阶段使用的撼地暴风，同一选择不可重复执行",s.hand[0]==cards(["S1-06"]) and s.removed[0]==cards([7,8]) and s.after_draw_window and s.has_priority(0))
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	check(id,"再让过一次，正常进入行动阶段且只取得一张",s.current_phase==Enums.Phase.ACTION and s.has_priority(0) and s.hand[0].size()==1)
	s=_setup(id,[44])
	s.deck[0]=cards([55])
	_start_draw(s)
	check(id,"唯一候选直接取回，后来回到卡组的牌不被抽走",s.hand[0]==cards([44]) and s.deck[0]==cards([55]) and s.current_phase==Enums.Phase.ACTION)
	s=_setup(id,[])
	_start_draw(s)
	check(id,"待核暂定：无可取牌时替代空结算，不判通常抽空或卡住优先权",not s.is_game_over and s.current_phase==Enums.Phase.ACTION and s.has_priority(0) and s.hand[0].is_empty())
	s=_setup(id,["MS-LIGHT",7])
	_start_draw(s)
	check(id,"额外牌不能移回手牌，普通牌可取",s.hand[0]==cards([7]) and s.removed[0]==cards(["MS-LIGHT"]))

func _multiple(id: Variant) -> void:
	var s:=_setup(id,[1,2,3,4])
	s.draw_batch(0,2)
	var next:=event(s,"移出区4")
	check(id,"多张抽牌逐次选取，后续只能选剩余牌",next.size()==3 and s.hand[0]==cards([4]) and s.removed[0]==cards([1,2,3]))
	choose(next,"移出区2")
	check(id,"自定顺序取得两张，无空抽判负",s.hand[0]==cards([4,2]) and s.removed[0]==cards([1,3]) and not s.is_game_over)
	s=_setup(id,[])
	for i in 53: s.removed[0].append(card(i+1))
	s.draw_card(0)
	var pages:=PrintDuel.leave_trigger_options(s)
	check(id,"五十三张分为七页，初始选单可见七个区间",pages.size()==7)
	var page:=choose(pages,"移出区49–53")
	check(id,"末页五张另有重选入口",page.size()==6)
	page=choose(choose(page,"重选"),"移出区9–16")
	choose(page,"移出区11 ")
	check(id,"重选页后仍只取得第十一张，牌组没有被重排",s.hand[0]==cards([11]) and s.removed[0].size()==52 and s.removed[0][10]==card(12))

func _after(id: Variant) -> void:
	var s:=_setup(id,[7,8,89])
	s.hand[0]=cards([132])
	s.add_stone(0,card(149))
	var next:=play(s,132,"萨卡")
	next=consume(s,next,"移出区3")
	next=consume(s,next,"移出区1")
	check(id,"被深埋的力量先替代抽二，随后可选刚入手的狼人石",next.size()==3 and s.hand[0]==cards([149,89,7]) and s.removed[0]==cards([8]))
	consume(s,next,"屠夫")
	check(id,"所选狼人进石，其余留手，魔法最后送墓",s.stones[0].back()==card(89) and s.hand[0]==cards([149,7]) and s.graveyard[0]==cards([132]))
	s=_setup(id,[7,8,89])
	s.schedule_end_draw(0,2)
	end(s)
	check(id,"回合末抽二先等待选择而未交接回合",s.current_phase==Enums.Phase.END_EFFECTS and s.active_player_id==0)
	choose(event(s,"移出区2"),"移出区2")
	s.complete_end_effects()
	check(id,"选完两张后正常交接，不再多摸",s.hand[0]==cards([8,89]) and s.active_player_id==1)
