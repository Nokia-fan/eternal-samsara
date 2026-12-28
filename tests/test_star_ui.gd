extends SceneTree
## 运行在独立的 XDG_DATA_HOME。EW_STAR_SHOTS 可指定横屏截图目录。
const Campaign := preload("res://core/StarCampaign.gd")
const Save := preload("res://core/StarProgress.gd")
const Menu := preload("res://scenes/StarOpening.gd")
const CONSTRUCTED := "海风试战"
var arena: DuelArena
var menu: Menu
var _shots := OS.get_environment("EW_STAR_SHOTS")

func _init() -> void:
	_run.call_deferred()

func _frames() -> void:
	await process_frame
	await process_frame

func _capture(key: String) -> void:
	if _shots.is_empty() or DisplayServer.get_name()=="headless": return
	await create_timer(0.55).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(_shots.path_join(key+".png"))==OK)

func _control(id: String) -> Control:
	var item := current_scene.find_child(id,true,false) as Control
	assert(item and item.is_visible_in_tree(),"missing control "+id)
	return item

func _tap(item: Control, cancelled := false) -> void:
	var r := item.get_global_rect()
	assert(r.size.x > 0 and r.size.y > 0 and root.get_visible_rect().has_point(r.get_center()))
	for pressed: bool in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = r.get_center()
		e.pressed = pressed
		e.canceled = cancelled and not pressed
		root.push_input(e,true)

func _pass() -> void:
	var panel := arena.get_node_or_null("InstantResponse")
	if panel and not panel.is_queued_for_deletion():
		var b := panel.find_child("PassPriority",true,false) as Button
		if b and b.is_visible_in_tree(): b.pressed.emit()

func _wait_turn(goal: int) -> void:
	var battle := arena.star_dock.battle
	for i in 1800:
		await process_frame
		if arena.game_state.is_game_over:
			await _frames()
			return
		_pass()
		if battle.round_no == goal and battle.idle() and not arena.ai_busy and not arena.response_window_running and not arena.effect_choice_open:
			await _frames()
			return
	assert(false,"turn timeout "+str(goal))

func _enter() -> void:
	_tap(menu._start)
	await scene_changed
	await _frames()
	arena = current_scene as DuelArena
	assert(arena and arena.star_dock and not has_meta(Campaign.ROUTE))
	assert(arena.star_dock.battle.setup.name=="小禾")
	assert(arena.star_dock.battle.setup.deck_label.contains(CONSTRUCTED))
	assert(arena.game_state.extra_deck[0].size()==8 and arena.ai_opponent_toggle.button_pressed)
	_tap(_control("Keep"))
	await _wait_turn(1)

func _charge(index := 1) -> void:
	var hand := arena.hand_container
	var view := hand.get_child(index) as Control
	_tap(view)
	await _frames()
	assert(arena.btn_hand_to_mana.is_visible_in_tree())
	_tap(arena.btn_hand_to_mana)
	await _wait_turn(arena.star_dock.battle.round_no)
	assert(arena.game_state.has_placed_mana_this_turn)

func _deploy(id: String, slot: int) -> void:
	var s := arena.game_state
	var card := CardDatabase.get_card(id)
	assert(s.hand[0].has(card),id+" missing from draw")
	_tap(arena.hand_container.get_child(s.hand[0].find(card)) as Control)
	await _frames()
	_tap(arena.p0_atk_slots[slot])
	await _wait_turn(arena.star_dock.battle.round_no)
	assert(s.boards[0].attack_slots[slot].card_data.id == id)

func _take_field() -> void:
	var run := arena.star_dock.battle
	var s := arena.game_state
	if run.can_sortie():
		_tap(_control("Companion"))
		await _frames()
		_tap(_control("Target0"))
		await _wait_turn(run.round_no)
	for slot: BoardSlot in arena.p0_atk_slots:
		if s.is_game_over: return
		if not slot.occupying_unit or not slot.occupying_unit.can_attack(): continue
		_tap(slot)
		await _frames()
		if s.boards[1].has_guard_units():
			for enemy: BoardSlot in arena.p1_def_slots:
				if enemy.occupying_unit:
					_tap(enemy)
					break
		else:
			assert(arena.btn_direct_attack.visible)
			_tap(arena.btn_direct_attack)
		await _wait_turn(run.round_no)

func _load_menu(index: int) -> void:
	await scene_changed
	await _frames()
	menu = current_scene as Menu
	assert(menu and menu._selected==index and not has_meta(Campaign.ROUTE))
	assert(menu._nickname.text=="小禾" and menu._deck.text.contains(CONSTRUCTED))

func _coffee() -> void:
	await _enter()
	var run := arena.star_dock.battle
	assert(run.stage.key=="coffee" and run.form.is_empty() and run.state.boards[1].has_guard_units())
	_tap(arena.get_node("SidePanel/Toolbar/BtnBattleLog"))
	assert(not arena.star_dock.visible)
	_tap(arena.get_node("SidePanel/Toolbar/BtnBattleLog"))
	assert(arena.star_dock.visible)
	await _charge()
	assert(run.aid)
	_tap(_control("Aid"))
	await _frames()
	await _capture("邀请")
	_tap(_control("CloseAid"))
	assert(run.aid)
	_tap(_control("Aid"))
	await _frames()
	_tap(_control("UseAid"))
	await _frames()
	assert(run.form=="student" and not run.can_sortie())
	_tap(arena.btn_story_demo)
	await _frames()
	seed(28)
	_tap(_control("ConfirmLeave"))
	await scene_changed
	await _frames()
	arena = current_scene as DuelArena
	assert(arena.opening_panel and not arena.star_dock.battle.aid_spent)
	assert(arena.star_dock.battle.setup == run.setup and arena.game_state.extra_deck[0].size()==8)
	_tap(_control("Keep"))
	await _wait_turn(1)
	await _finish_match(false)
	await _capture("牌桌切磋通过")
	assert(arena.game_state.winner_id==0 and _control("NextStage"))
	_tap(_control("NextStage"))
	await _load_menu(1)

## 固定洗牌，实点卡、战位、同行和结束回合，所有伤害来自实战。
func _finish_match(morph: bool) -> void:
	var run := arena.star_dock.battle
	var s := run.state
	for turn in range(1,7):
		if turn <= 3: await _charge(3)
		if turn == 1 and not morph:
			_tap(_control("Aid"))
			await _frames()
			_tap(_control("UseAid"))
			await _frames()
		if turn in [3,4]: await _deploy("M1-09",turn-3)
		if turn == 3: await _capture("鲲鹏出击" if morph else "星轮入座")
		await _take_field()
		if turn == 2 and morph:
			assert(run.aid)
			_tap(_control("Aid"))
			await _frames()
			_tap(_control("Kunpeng"))
			await _frames()
			assert(run.form=="kunpeng" and not run.can_sortie())
		if s.is_game_over: break
		_tap(arena.btn_end_turn)
		await _wait_turn(turn+1)
		if s.is_game_over: break
	await _frames()
	assert(s.is_game_over and s.winner_id==0 and run.aid_spent)

func _descent() -> void:
	await _capture("迎击演练")
	await _enter()
	var run := arena.star_dock.battle
	assert(run.stage.key=="descent" and run.form.is_empty())
	await _charge()
	_tap(arena.btn_end_turn)
	await _wait_turn(2)
	assert(run.form=="tiankui" and run.aid and arena.turn_label.text.begins_with("第 2"))
	await _charge()
	await _capture("天魁现身")
	_tap(_control("Companion"))
	await _frames()
	assert(_control("Target1"))
	await _capture("迎击寡宿")
	_tap(_control("Target1"))
	await _wait_turn(2)
	assert(run.engaged_round == 2 and run.rest_round == 3)
	_tap(arena.btn_end_turn)
	await _wait_turn(3)
	assert(run.intercepted==1 and not run.can_sortie())
	_tap(_control("Aid"))
	await _frames()
	await _capture("由我来挡")
	_tap(_control("UseAid"))
	await _frames()
	assert(run.covered_round == 3)
	_tap(arena.btn_end_turn)
	await _wait_turn(4)
	assert(arena.game_state.winner_id == 0 and run.intercepted==2)
	await _capture("迎击通过")
	_tap(_control("NextStage"))
	await _load_menu(2)

func _pages() -> void:
	await _capture("两页书")
	await _enter()
	var run := arena.star_dock.battle
	assert(run.stage.key=="pages" and run.form=="tiankui")
	await _charge()
	_tap(arena.btn_end_turn)
	await _wait_turn(2)
	assert(run.targets().size()==2)
	await _capture("同行出击")
	_tap(_control("Companion"))
	await _frames()
	_tap(_control("Target0"))
	await _wait_turn(2)
	assert(run.aid and not run.can_sortie())
	_tap(_control("Aid"))
	await _frames()
	await _capture("拟态选择")
	_tap(_control("Kunpeng"))
	await _frames()
	assert(run.form=="kunpeng" and not run.can_sortie())
	_tap(arena.btn_auto_play)
	await _frames()
	_tap(_control("BackToStages"))
	await _frames()
	_tap(_control("KeepPlaying"))
	await _frames()
	assert(not arena.has_node("LeaveDuelConfirm") and run.form=="kunpeng")
	_tap(arena.btn_auto_play)
	await _frames()
	_tap(_control("BackToStages"))
	await _frames()
	_tap(_control("ConfirmLeave"))
	await _load_menu(2)
	assert(menu.progress.completed==["coffee","descent"])
	seed(28)
	await _enter()
	await _finish_match(true)
	await _capture("拟态演练通过")
	_tap(_control("ChooseStage"))
	await _load_menu(2)
	assert(menu.progress.completed==["coffee","descent","pages"])

func _run() -> void:
	var save := Save.new()
	if FileAccess.file_exists(save._path) or FileAccess.file_exists(save._path+".bak") or not DeckManager.list_saved_decks().is_empty():
		push_error("UI 测试需要空白的 XDG_DATA_HOME，已保护原存档。")
		quit(2)
		return
	seed(27)
	CardDatabase.initialize()
	GameSettings.set_val("active_deck_name",CONSTRUCTED,false)
	GameSettings.set_val("mana_rule_mode",DuelRules.MODERN,false)
	GameSettings.set_val("auto_pass_empty",true,false)
	var main: Array = DeckManager.get_preset_decks()["M1 · 赤炎"].main
	var stones: Array = []
	for i in 8: stones.append("MS-FIRE")
	assert(DeckManager.save_deck_to_file(CONSTRUCTED,main,stones))
	assert(change_scene_to_file("res://scenes/StoryMode.tscn")==OK)
	await scene_changed
	await _frames()
	var chapters := current_scene as StoryMode
	_tap(chapters._chapter_buttons[2])
	_tap(chapters._btn_play)
	await scene_changed
	await _frames()
	menu = current_scene as Menu
	assert(menu and menu._deck.text.contains(CONSTRUCTED))
	_tap(menu._tabs[1],true)
	assert(menu._selected==0)
	menu._nickname.text="小禾"
	menu._nickname.text_changed.emit("小禾")
	assert(menu._invitation.text.contains("小禾"))
	await _capture("还有个空位")
	_tap(_control("ChooseDeck"))
	await _frames()
	assert(_control("Deck0"))
	_tap(_control("Deck0"))
	await _frames()
	_tap(_control("Evidence"))
	await _frames()
	assert(menu.has_node("PrintShowcase"))
	menu.get_node("PrintShowcase").queue_free()
	await _frames()
	await _coffee()
	print("PASS selection, charge, delayed aid, retry, first clear")
	await _descent()
	print("PASS live enemy AI, two actual turns, interception and gift")
	await _pages()
	print("PASS morph, cancel and return, all 3 wins saved")
	_tap(_control("Back"))
	await scene_changed
	await _frames()
	assert((current_scene as StoryMode)._selected_idx==2)
	assert(not has_meta(Campaign.ROUTE) and not has_meta(Campaign.BACK))
	assert(DeckManager.load_deck_from_file(CONSTRUCTED).main==main)
	assert(DeckManager.delete_deck_file(CONSTRUCTED))
	for path: String in [save._path,save._path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("PASS star UI")
	quit(0)
