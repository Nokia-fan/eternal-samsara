extends SceneTree
## 可选 EW_DUEL_SHOTS 指向已有目录时保存原分辨率画面。无头模式仍测控件和碰撞。

const ATTACK := Enums.ZoneType.ATTACK_ZONE
const GUARD := Enums.ZoneType.DEFENSE_ZONE
var arena: DuelArena
var directory := OS.get_environment("EW_DUEL_SHOTS")

func _init() -> void:
	run.call_deferred()

func wait_layout() -> void:
	for i in 4:
		await process_frame

func capture(label: String) -> void:
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(0.52).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(label+".png")) == OK)

func click(control: Control, touch: bool = false) -> void:
	assert(control and control.is_visible_in_tree(),"missing control")
	await press_at(control.get_global_transform()*(control.size*0.5),touch)

func press_at(where: Vector2, touch: bool) -> void:
	for down: bool in [true,false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.position = where
			finger.pressed = down
			root.push_input(finger,true)
		else:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = where
			mouse.global_position = where
			mouse.pressed = down
			root.push_input(mouse,true)
		await process_frame
	await wait_layout()

func check_layout() -> void:
	var bounds := Rect2(Vector2.ZERO,arena.size).grow(1)
	var side := arena.get_node("SidePanel") as Control
	var controls := arena.get_node("ActionControls") as Control
	var hand := arena.get_node("BottomArea") as Control
	var layout: Array[Control] = [side,controls,hand,arena.battlefield,arena.p0_mana_panel,arena._hero_target_btn,arena.btn_end_turn]
	for item: Control in layout:
		assert(bounds.encloses(item.get_global_rect()),"offscreen: "+str(item.name))
	assert(not controls.get_global_rect().intersects(side.get_global_rect()))
	assert(not hand.get_global_rect().intersects(arena.battlefield.get_global_rect()))
	for slot: BoardSlot in arena.p0_def_slots+arena.p0_atk_slots+arena.p1_atk_slots+arena.p1_def_slots:
		assert(not slot.get_global_rect().intersects(side.get_global_rect()))
		assert(not slot.get_global_rect().intersects(arena.p0_mana_panel.get_global_rect()))
		assert(slot.size.x >= 172 and slot.size.y >= 108)
	for btn: Button in arena.pile_buttons:
		assert(bounds.encloses(btn.get_global_rect()))
		assert(btn.size.x >= 72 and btn.size.y >= 72)
		assert(not btn.get_global_rect().intersects(arena.battlefield.get_global_rect()))
	assert(not arena.has_node("ViewAngle"))
	for p in 2:
		var deck := arena.foundations[p].get_node("FieldPreview") as Button
		var magic := arena.magic_zones[p]
		var extra := arena.pile_buttons[3*p+2]
		assert(deck.get_global_rect().end.x < arena.battlefield.position.x)
		assert(magic.get_global_rect().position.x > arena.battlefield.get_global_rect().end.x)
		assert(not extra.get_global_rect().intersects(magic.get_global_rect()))
		assert(not arena.pile_buttons[3*p].get_global_rect().intersects(extra.get_global_rect()))
		assert(arena.pile_buttons[3*p].get_global_rect().position.y == arena.pile_buttons[3*p+1].get_global_rect().position.y)
	var scale := float(root.size.x)/arena.size.x
	if DisplayServer.get_name() != "headless":
		for button: Control in [arena.btn_end_turn,arena.get_node("SidePanel/Toolbar/BtnMenu"),arena._free_mana_btn,arena._hero_target_btn,arena.p0_mana_panel,arena.magic_zones[0],arena.foundations[0].get_node("FieldPreview")]+arena.pile_buttons:
			assert(minf(button.size.x,button.size.y)*scale >= 47.5,"%s touch size %s" % [button.name,button.size*scale])
		assert(not arena.battlefield.get_global_rect().intersects(arena.get_node("MainBattlefield/RightWing").get_global_rect()))

func arrange_board() -> void:
	var s := arena.game_state
	s.active_player_id = 0
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 7
	s.player_hp[0] = 24
	s.player_hp[1] = 19
	s.mana_zone[0] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.WATER,Enums.Element.WIND]
	s.mana_zone[1] = [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.LIGHT]
	s.hand[0].clear()
	for id: String in ["M1-03","M1-23","M1-80","M1-77","M1-14"]:
		s.hand[0].append(CardDatabase.get_card(id))
	s.hand[1].resize(4)
	for i in 2:
		s.deck[i].resize(38+i)
		s.graveyard[i] = [CardDatabase.get_card("M1-06")]
	for data: Array in [[0,0,ATTACK,"M1-149"],[0,1,ATTACK,"M1-07"],[0,2,GUARD,"M1-03"],
		[1,0,GUARD,"M1-14"],[1,2,GUARD,"M1-77"],[1,1,ATTACK,"M1-06"],[1,2,ATTACK,"M8-04"]]:
		var unit := UnitInstance.new(CardDatabase.get_card(data[3]),data[0],data[1],data[2])
		assert(s.boards[data[0]].place_unit(unit,data[2],data[1]))
	arena._refresh_ui()
	await wait_layout()

func check_popups() -> void:
	var picked := arena.selected_hand_card
	await click(arena.btn_draw_card,true)
	var zoom := arena.get_node("CardZoom") as Button
	assert(zoom.icon != null and picked != null)
	await capture("zoom")
	await click(zoom,true)
	assert(not arena.has_node("CardZoom") and arena.selected_hand_card == picked)
	var button := arena.get_node("SidePanel/Toolbar/BtnBattleLog") as Button
	await click(button)
	assert(not picked.marked and arena.log_text.visible)
	var height := arena.log_text.size.y
	await click(button)
	assert(arena.log_text.size.y > height and button.text == "收起")
	await click(button,true)
	assert(arena.log_text.size.y == height and button.text == "战报")

func check_turn_and_legacy() -> void:
	var s := arena.game_state
	# 从公开单位转为埋伏时，辅助阅读和卡名都不能泄漏上次的内容。
	var guard := arena.p1_def_slots[0]
	var hidden_name := guard.occupying_unit.card_data.card_name
	assert(hidden_name in guard.accessibility_name)
	guard.occupying_unit.face_down = true
	arena._refresh_ui()
	assert("埋伏" in guard.accessibility_name and hidden_name not in guard.accessibility_name)
	assert(guard._caption.text.is_empty() and not guard.badge.visible)
	assert(not guard._attribute.visible and guard._attribute.texture == null)
	assert(guard.art.texture == preload("res://assets/ui/back.png"))
	await capture("covered")
	for i in 3:
		s.boards[1].defense_slots[i] = null
	s.hand[1] = [CardDatabase.get_card("M1-04")]
	s.mana_zone[1] = [Enums.Element.FIRE,Enums.Element.FIRE,Enums.Element.FIRE]
	arena._refresh_ui()
	await wait_layout()
	var unit := arena.p0_atk_slots[1]
	await click(unit,true)
	assert(not arena._hero_target_btn.disabled)
	var hp := s.player_hp[1]
	await capture("direct")
	arena.ai_opponent_toggle.button_pressed = false
	await click(arena._hero_target_btn,true)
	# 手牌里有可用的瞬间战魂，确保伤害前也要经过双方的优先权。
	for stage: String in ["before","first","second"]:
		for p in 2:
			assert(not s.pending_combat.is_empty() and s.pending_combat.get("stage","second") == stage)
			assert(s.current_phase == (Enums.Phase.ACTION if stage == "before" else Enums.Phase.COMBAT_SUB))
			assert(s.has_priority(p) and s.player_hp[1] == hp)
			await click(arena.get_node("InstantResponse").find_child("PassPriority",true,false),true)
	assert(s.player_hp[1] < hp and not unit.ready_to_attack)
	assert(unit.art.modulate == Color.WHITE)
	s.active_player_id = 1
	s.hand[0] = [CardDatabase.get_card("M1-04"),CardDatabase.get_card("M1-01")]
	s.mana_zone[0] = [0,0,2,2]
	assert(s.begin_priority_window(0))
	arena._refresh_ui()
	arena._response_window("对方即将攻击")
	await wait_layout()
	var response := arena.get_node("InstantResponse") as Control
	assert(not response.get_global_rect().intersects(arena.get_node("ActionControls").get_global_rect()))
	assert(response.get_global_rect().end.y <= arena.size.y)
	await capture("response")
	for i in 2:
		await click(arena.get_node("InstantResponse").find_child("PassPriority", true, false),true)
	assert(not arena.response_window_running and not arena.has_node("InstantResponse"))
	# 大手牌可横滚，最右一张可单独点选。
	s.active_player_id = 0
	for i in 11: s.hand[0].append(CardDatabase.get_card("M1-03"))
	arena._refresh_ui()
	await wait_layout()
	var scroll := arena.get_node("BottomArea/HandScroll") as ScrollContainer
	assert(scroll.clip_contents and scroll.get_h_scroll_bar().max_value > scroll.size.x)
	var next := arena.get_node("BottomArea/Next") as Button
	assert(next.visible and not next.disabled)
	for i in 8:
		if next.disabled: break
		await click(next,true)
		await create_timer(0.25).timeout
	assert(scroll.scroll_horizontal > 0 and next.disabled)
	await wait_layout()
	await click(arena.hand_container.get_child(-1))
	assert(arena.selected_hand_card == arena.hand_container.get_child(-1))
	await capture("long-hand")
	# 确认旧版演示仍能使用抽牌、代打，且按钮不覆盖战报。
	arena.is_running_story = true
	arena._init_new_game()
	await wait_layout()
	assert(not arena.game_state.print_mode and arena.legacy_draw.is_visible_in_tree())
	assert(arena.btn_story_demo.is_visible_in_tree() and arena.btn_auto_play.is_visible_in_tree())
	assert(not arena.btn_draw_card.visible)
	if scroll.size.x >= arena.hand_container.get_combined_minimum_size().x:
		assert(not scroll.clip_contents)
	check_layout()
	var before: int = arena.game_state.hand[0].size()
	await click(arena.legacy_draw)
	assert(arena.game_state.hand[0].size() == before+1)
	await capture("legacy")

func check_zones() -> void:
	var s := arena.game_state
	s.boards[0].magic_slots = [CardDatabase.get_card("M1-100"),null,CardDatabase.get_card("M1-104")]
	s.boards[1].magic_slots = [null,CardDatabase.get_card("M1-125"),null]
	arena._refresh_wing_panels()
	await wait_layout()
	var zone := arena.magic_zones[0]
	assert(zone._faces[0].texture and zone._faces[1].texture and not zone._faces[2].visible)
	await capture("magic")
	await click(zone._faces[0],true)
	var layer := arena.get_node("PileView")
	assert((layer.find_child("PileCard2",true,false) as Button).button_pressed)
	assert(not layer.find_child("PileCard1",true,false))
	assert("#3" in (layer.find_child("PileCardTitle",true,false) as Label).text)
	await capture("magic-detail")
	await click(layer.find_child("ClosePile",true,false))
	await click_exposed(zone,1)
	layer = arena.get_node("PileView")
	assert((layer.find_child("PileCard0",true,false) as Button).button_pressed)
	await click(layer.find_child("ClosePile",true,false))
	s.boards[0].magic_slots = [null,null,null]
	s.boards[1].magic_slots = [null,null,null]
	arena._refresh_wing_panels()
	await wait_layout()
	assert(not zone._faces[0].texture and zone._faces[0].get_meta("scan") == "")
	await click(zone,true)
	layer = arena.get_node("PileView")
	assert(not layer.find_child("PileCard0",true,false))
	await click(layer.find_child("ClosePile",true,false),true)
	for k in 3:
		await click(arena.pile_buttons[k],true)
		layer = arena.get_node("PileView")
		assert(layer)
		if k == 1: await capture("empty-removed")
		await click(layer.find_child("ClosePile",true,false))

func check_fields() -> void:
	for p in 2:
		var deck := arena.foundations[p].get_node("FieldPreview") as Button
		await click(deck,true)
		assert(arena.arena_mat.requested[p] != null and arena.game_state.boards[p].formation_slot == null)
	await click(arena.foundations[1].get_node("FieldPreview"),true)
	await capture("fields")
	for p in 2:
		for i in arena.FIELD_ART.size()-arena.field_samples[p]:
			await click(arena.foundations[p].get_node("FieldPreview"),true)
		assert(arena.arena_mat.requested[p] == null)

func click_exposed(zone: Control, depth: int) -> void:
	var card: Rect2 = zone._faces[depth].get_global_rect()
	if depth > 0:
		var edge: float = zone._faces[depth-1].get_global_rect().end.x
		card = Rect2(edge,card.position.y,card.end.x-edge,card.size.y)
	assert(card.has_area())
	await press_at(card.get_center(),true)

func check_magic_sources() -> void:
	# 第一格和第三格使用同一份卡牌资源。只允许从所点的那一格起动。
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 4
	var card := CardDatabase.get_card("G1-79")
	for i in [0,2]: assert(s.boards[0].place_magic(card,i))
	assert(s.boards[1].place_magic(card,1))
	var victim := UnitInstance.new(CardDatabase.get_card("M1-07"),1,0,ATTACK)
	assert(s.boards[1].place_unit(victim,ATTACK,0))
	var before := victim.current_dp
	arena.ai_opponent_toggle.button_pressed = false
	arena.game_state = s
	arena._refresh_ui()
	await wait_layout()
	var zone := arena.magic_zones[0]
	await click(arena.magic_zones[1],true)
	var layer := arena.get_node("PileView")
	assert(not layer.find_child("ActivateMagic",true,false))
	await click(layer.find_child("ClosePile",true,false))
	# 按下按钮前同一格的卡已被另一张同名卡替换，旧按钮必须失效。
	await click(zone._faces[0],true)
	layer = arena.get_node("PileView")
	assert(s.boards[0].remove_magic(2) == card and s.boards[0].place_magic(card,2))
	await click(layer.find_child("ActivateMagic",true,false),true)
	assert(not arena.has_node("EffectPicker") and not s.effect_chain.is_open)
	# 通过详情内的第一张换到第三格，取消后仍保留响应优先权。
	assert(s.begin_priority_window(0))
	arena._response_window("对手即将攻击")
	await wait_layout()
	for cancel: bool in [true,false]:
		await click_exposed(zone,1 if cancel else 0)
		layer = arena.get_node("PileView")
		if cancel: await click(layer.find_child("PileCard2",true,false),true)
		assert("#3" in (layer.find_child("PileCardTitle",true,false) as Label).text)
		await click(layer.find_child("ActivateMagic",true,false),true)
		var picker := arena.get_node("EffectPicker")
		var scroll := picker.find_child("EffectScroll",true,false)
		var targets := scroll.find_children("*","Button",true,false).filter(func(entry: Node) -> bool:
			return (entry as Button).text != "放弃")
		var declines := picker.find_children("*","Button",true,false).filter(func(entry: Node) -> bool:
			return (entry as Button).text == "放弃")
		assert(targets.size() == 1 and "#3" in targets[0].text and victim.card_data.card_name in targets[0].text)
		assert(declines.size() == 1)
		await click(declines[0] if cancel else targets[0],true)
		if cancel:
			assert(s.response_player == 0 and s.effect_chain.items.is_empty() and arena.has_node("InstantResponse"))
	assert(s.response_player == 1 and s.effect_chain.items.size() == 1)
	assert(s.effect_chain.items[0].source_zone == "magic" and victim.current_dp == before)
	for i in 2:
		await click(arena.get_node("InstantResponse").find_child("PassPriority", true, false),true)
	assert(not arena.has_node("EffectPicker"))
	assert(victim.current_dp == before-2 and not s.effect_chain.is_open and not arena.response_window_running)
	assert(arena._zone_activation_options(card,"magic",0,2).is_empty())
	assert(not arena._zone_activation_options(card,"magic",0,0).is_empty())

func check_small_screen(width: int) -> void:
	var s := arena.game_state
	var prior := s.hand[0].duplicate()
	var mana := s.mana_zone[0].duplicate()
	s.hand[0].append(CardDatabase.get_card("M1-104"))
	s.hand[0].append(CardDatabase.get_card("M1-42"))
	s.mana_zone[0] = [0,1,2,3,4,5,6]
	s.boards[0].magic_slots = [CardDatabase.get_card("M1-100"),CardDatabase.get_card("M1-104"),CardDatabase.get_card("M1-125")]
	arena._refresh_ui()
	await wait_layout()
	var bar := arena.get_node("BottomArea/HandScroll") as ScrollContainer
	assert(not bar.clip_contents and bar.get_h_scroll_bar().value == 0)
	var last := arena.hand_container.get_child(-1) as CardView
	assert(not last.get_global_rect().intersects(arena.get_node("ActionControls").get_global_rect()))
	assert(not arena._free_mana_btn.get_global_rect().intersects(bar.get_global_rect()))
	await capture("seven-%d" % width)
	await click(last,true)
	assert(last == arena.selected_hand_card)
	await click(arena.get_node("SidePanel/Toolbar/BtnBattleLog"))
	var zone := arena.magic_zones[0]
	for i in 3:
		await click_exposed(zone,2-i)
		var pile := arena.get_node("PileView")
		var picked := pile.find_child("PileCard%d" % i,true,false) as Button
		assert(picked.button_pressed and picked.size.y*float(root.size.x)/arena.size.x >= 47.5)
		if i == 2: await capture("magic-%d" % width)
		await click(pile.find_child("ClosePile",true,false))
	s.hand[0] = prior
	s.mana_zone[0] = mana
	s.boards[0].magic_slots = [null,null,null]
	arena._refresh_ui()
	await wait_layout()

func switch_angle(enabled: bool) -> void:
	await click(arena.get_node("SidePanel/Toolbar/BtnSettings"))
	var dialog := arena.get_node("SettingsDialogOverlay")
	var tabs := dialog.find_children("*","TabContainer",true,false)[0] as TabContainer
	var bar := tabs.get_tab_bar()
	await press_at(bar.get_global_transform()*bar.get_tab_rect(1).get_center(),false)
	assert(tabs.current_tab == 1)
	var angle := dialog.find_child("duel_tilt",true,false) as CheckButton
	assert(angle.is_visible_in_tree() and angle.button_pressed != enabled)
	# 只有显式指定独立用户目录的验收进程会真实写盘，日常测试不改玩家偏好。
	if OS.get_environment("EW_DUEL_PREF_TEST") == "1":
		var style := dialog.find_child("FullCards" if enabled else "SlotArtwork",true,false) as Button
		assert(not style.button_pressed)
		await click(style,true)
		assert(style.button_pressed and GameSettings.get_val("duel_full_cards") == enabled)
		await click(angle,true)
		var saved := ConfigFile.new()
		assert(saved.load(GameSettings.CONFIG_PATH)==OK and saved.get_value("prefs","duel_tilt")==enabled)
		assert(saved.get_value("prefs","duel_full_cards")==enabled)
		GameSettings._loaded = false
		GameSettings._data.duel_full_cards = not enabled
		assert(GameSettings.get_val("duel_full_cards") == enabled)
	else:
		GameSettings.set_val("duel_tilt",enabled,false)
		angle.set_pressed_no_signal(enabled)
	if enabled: await capture("settings")
	await click(dialog.find_child("Dismiss",true,false))
	await create_timer(0.45).timeout
	assert(absf(arena._tilt_progress-float(enabled)) < 0.01)

func check_spell_controls() -> void:
	var s := arena.game_state
	s.hand[0][2] = CardDatabase.get_card("M1-98")
	arena._refresh_ui()
	await wait_layout()
	await click(arena.hand_container.get_child(2),true)
	assert(arena.btn_direct_attack.is_visible_in_tree() and arena.btn_direct_attack.text == "施放魔法")
	assert(arena.btn_hand_to_mana.is_visible_in_tree())
	assert(not arena.btn_charge_mana.is_visible_in_tree())
	assert(arena.activation_panel.find_children("*","Button",true,false).is_empty())
	await capture("cast")
	await click(arena.btn_direct_attack,true)
	assert(arena.effect_choice_open)
	var decline := arena.find_children("*","Button",true,false).filter(func(entry: Node) -> bool:
		return entry.is_visible_in_tree() and (entry as Button).text == "放弃")
	assert(not decline.is_empty())
	await click(decline[0],true)
	assert(not arena.effect_choice_open and s.hand[0].size() == 5)

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	seed(1026)
	var old_aspect := root.content_scale_aspect
	var old_size := root.size
	GameSettings.set_val("duel_tilt",false,false)
	GameSettings.set_val("show_combat_preview",true,false)
	GameSettings.set_val("mana_rule_mode","free_mana",false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await wait_layout()
	check_layout()
	await capture("opening")
	await click(arena.opening_panel.find_child("Keep",true,false),true)
	TurnSteps.pass_start_ui(arena)
	await wait_layout()
	assert(not arena.game_state.can_mulligan())
	await capture("empty")
	await click(arena._free_mana_btn)
	var chooser := arena.get_node("FreeManaPickerOverlay")
	for e in 6:
		var option := (chooser.get("_grid") as GridContainer).get_child(e) as Button
		assert(option.icon == preload("res://scenes/duel/DuelStyle.gd").attribute(e))
	await capture("attributes")
	await click(chooser.find_child("Cancel",true,false))
	await arrange_board()
	check_layout()
	await capture("board")
	var source := arena.p0_atk_slots[1]
	var base_rect := source.get_global_rect()
	await click(source)
	assert(arena.selected_attacker_slot == source)
	assert(arena.preview.visible and not arena.log_text.visible)
	assert(arena._hero_target_btn.disabled and not arena.btn_direct_attack.visible)
	assert(source.get_global_rect() == base_rect)
	assert(source.status_label.get_global_rect().get_center().x > base_rect.get_center().x)
	assert(base_rect.encloses(source.status_label.get_global_rect()))
	await capture("attack")
	var guard := arena.p1_def_slots[0]
	var forecast := guard.status_label.text
	assert(forecast and forecast != "可攻击")
	GameSettings.set_val("show_combat_preview",false,false)
	assert(guard.status_label.text == "可攻击" and arena._hero_target_btn.disabled)
	GameSettings.set_val("show_combat_preview",true,false)
	assert(guard.status_label.text == forecast and arena.selected_attacker_slot == source)
	for full: bool in [true,false]:
		GameSettings.set_val("duel_full_cards",full,false)
		assert(guard.status_label.text == forecast and arena.selected_attacker_slot == source)
	await click(arena.get_node("SidePanel/Toolbar/BtnBattleLog"),true)
	assert(arena.log_text.visible and arena.selected_attacker_slot == null)
	await click(arena.hand_container.get_child(0))
	assert(arena.inspected_zone == "hand" and arena.selected_hand_card != null)
	await capture("hand")
	await check_popups()
	await check_zones()
	await check_fields()
	await switch_angle(true)
	await capture("tilt")
	await switch_angle(false)
	await click(arena.get_node("SidePanel/Toolbar/BtnMenu"))
	assert(arena.get_node("DuelMenu").visible)
	await capture("menu")
	await click(arena.get_node("DuelMenu/Center/Plate/Rows/BtnClose"))
	assert(not arena.get_node("DuelMenu").visible)
	await click(arena.get_node("SidePanel/Toolbar/BtnMenu"),true)
	await click(arena.p0_mana_panel,true)
	assert(not arena.get_node("DuelMenu").visible and not arena.has_node("PileView"))
	if DisplayServer.get_name() != "headless":
		for res: Vector2i in [Vector2i(1280,889),Vector2i(1366,768),Vector2i(1024,768),Vector2i(844,390),Vector2i(640,360)]:
			root.size = res
			await create_timer(0.25).timeout
			await wait_layout()
			print("Duel viewport ",res," canvas ",arena.size)
			check_layout()
			await capture("board-%d" % res.x)
			await click(source,true)
			assert(arena.inspected_card == source.occupying_unit.card_data)
			await capture("attack-%d" % res.x)
			await click(arena.get_node("SidePanel/Toolbar/BtnBattleLog"))
			if res.x <= 844:
				await check_small_screen(res.x)
		root.size = old_size
		await create_timer(0.25).timeout
		await wait_layout()
	await check_spell_controls()
	await check_turn_and_legacy()
	arena.queue_free()
	await wait_layout()
	assert(root.content_scale_aspect == old_aspect)
	GameSettings.set_val("duel_tilt",true,false)
	GameSettings.set_val("reduce_motion",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await wait_layout()
	assert(arena._tilt_progress==1.0 and arena._tilt_tween == null)
	GameSettings.set_val("duel_tilt",false,false)
	assert(arena._tilt_progress==0.0)
	TurnSteps.keep_opening(arena)
	await wait_layout()
	await check_magic_sources()
	if OS.get_environment("EW_DUEL_PREF_TEST") == "1":
		GameSettings.set_val("duel_tilt",true,false)
		GameSettings.set_val("duel_full_cards",true,false)
		GameSettings.reset_defaults()
		assert(not GameSettings.get_val("duel_full_cards"))
		assert(not GameSettings.get_val("duel_tilt"))
	arena.queue_free()
	await wait_layout()
	print("PASS duel layout, stable targets, toolbar, touch, angle, hand and aspect restoration")
	quit()
