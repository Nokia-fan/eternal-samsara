extends "res://tests/test_feedback_ui.gd"

## 只由脚本摆局、开始 AI 的出牌阶段。待响应和交给人的选择都经视口点击。
const F := preload("res://tests/g1_review/fixture.gd")
var done := false
var ai_log: Array[String] = []
var n := 0

func scene_for(id: String, opening_cards: String, player: int = 1) -> GameState:
	var s := F.scene(id,opening_cards)
	s.active_player_id = player
	s.has_placed_mana_this_turn = true
	arena.ai_opponent_toggle.button_pressed = true
	arena.game_state = s
	arena.log_text.clear()
	arena._refresh_ui()
	ai_log.clear()
	done = false
	return s

func play_ai(s: GameState) -> void:
	await PrintDuel.prepare(s,1,ai_log,0,arena._ai_declaration_window)
	done = true

func expect(ok: bool, message: String) -> void:
	n += 1
	if not ok:
		printerr("FAIL ",message,"  ",ai_log,"  ",arena.log_text.text)
		quit(1)
		assert(ok,message)

func announce(s: GameState, id: String) -> void:
	play_ai(s)
	await frame()
	expect(not done and s.response_player==0 and arena.has_node("InstantResponse"),id+" 对手获得响应")
	expect(s.effect_chain.items.size()==1 and s.effect_chain.items[0].card.id==id,id+" 先入链")
	expect("杰克" not in arena._effect_chain_summary() and "萤火虫" not in arena._effect_chain_summary(),id+" 宣言不泄露手牌")
	expect(s.hand[0].size() >= 1 and s.boards[1].face_up_units().is_empty() and s.graveyard[1].is_empty(),id+" 尚未结算")

func choose_hand(id: String, setup: String, exile: bool) -> void:
	var s := scene_for(id,setup)
	await announce(s,id)
	await pass_priority(0)
	expect(not done and arena.has_node("EffectPicker"),id+" 对手自己选牌")
	await press(button(arena.get_node("EffectPicker"),"萤火虫"),true)
	await frame()
	expect(done and not arena.effect_choice_open and not arena.response_window_running,id+" 退出选择框")
	expect(F.ids(s.hand[0])==["G1-13"] and F.ids(s.removed[0] if exile else s.graveyard[0])==["G1-07"],id+" 第二张进指定区域")
	expect(s.pending_leave_triggers.is_empty() and s.effect_chain.items.is_empty(),id+" 无悬挂事件")
	if exile:
		expect(s.boards[1].face_up_units()[0].card_data.id==id,id+" 场上保留触发来源")
	else:
		expect(F.ids(s.graveyard[1])==[id],id+" 魔法进墓地")

func ai_picks_own() -> void:
	var s := scene_for("M3-102","h=* H=13,07 F=-",0)
	var c: CardData = s.hand[0][0]
	var choices := PrintDuel.player_choices(s,0,c,null)
	var title: String = choices.keys()[0]
	expect(s.queue_chain_effect(0,c,"hand",title,choices[title]),"人类选择真实的梦境")
	s.pass_response_priority(1)
	expect(s.pass_response_priority(0),"双方让过")
	await arena._resolve_effect_chain()
	expect(not arena.has_node("EffectPicker") and s.hand[1].size()==1 and s.graveyard[1].size()==1,"AI 自选其手牌")
	expect("杰克" not in arena.log_text.text and "萤火虫" not in arena.log_text.text,"对方手牌不进入选择日志")

func pilot() -> void:
	for id: String in ["M1-80","G2-100","G2-109"]:
		var s := scene_for(id,"A=* S=M1-76 h=13 f=-")
		var source: UnitInstance = s.boards[1].attack_slots[0]
		play_ai(s)
		await frame()
		expect(not done and s.response_player==0 and arena.has_node("InstantResponse"),id+" 换装可以响应")
		expect(s.effect_chain.items[0].source_unit==source and s.boards[1].attack_slots[0]==source,id+" 响应前保留驾驶员与法力石")
		await pass_priority(0)
		expect(done and s.boards[1].attack_slots[0].card_data.id=="M1-76" and F.ids(s.stones[1])==[id],id+" 换装保持原战位")

func answer_ice() -> void:
	var s := scene_for("G2-187","H=* h=10 F=110 f=00 t=13,07")
	await announce(s,"G2-187")
	await press(button(arena.get_node("InstantResponse"),"火种"),true)
	await press(button(arena.get_node("EffectPicker"),"对方玩家"),true)
	expect(s.effect_chain.items.size()==2 and s.effect_chain.items.back().card.id=="G1-10","禁用魔法前插入火种")
	expect(s.player_hp==[30,30],"双方让过前不结算")
	await pass_priority(0)
	expect(done and s.player_hp==[28,29] and F.ids(s.hand[0])==["G1-13"],"火种先抽，冰澈弹后封锁")
	expect(F.ids(s.graveyard[0])==["G1-10"] and F.ids(s.graveyard[1])==["G2-187"],"双方来源各自入墓")

func run() -> void:
	seed(1227)
	CardDatabase.initialize()
	GameSettings.set_val("mana_rule_mode","free_mana",false)
	GameSettings.set_val("auto_pass_empty",false,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	TurnSteps.keep_opening(arena)
	await frame()
	GameSettings.set_val("auto_pass_empty",false,false)
	await choose_hand("M3-102","H=* h=13,07 F=55 f=-",false)
	await choose_hand("M3-68","H=* h=13,07 F=55000 f=-",true)
	await choose_hand("G2-159","H=* h=13,07 F=55000 f=-",true)
	await ai_picks_own()
	await answer_ice()
	await pilot()
	arena.queue_free()
	await frame()
	print("PASS AI priority, private hand, rival's own choice, actual response ",n)
	quit()
