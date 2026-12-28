extends VBoxContainer
## 战报栏里的独立同行位。战场只负责转交指令，结算结果取自 StarBattle。
signal command_requested(option: Dictionary)
signal aid_requested(choice: String)
signal leave_requested(index: int)
signal retry_requested

const UI := preload("res://scenes/StarUI.gd")
const Campaign := preload("res://core/StarCampaign.gd")
const Battle := preload("res://core/StarBattle.gd")
const Progress := preload("res://core/StarProgress.gd")
const PANEL := "StarPanel"
var battle: Battle
var _host: Control
var _progress := Progress.new()
var _target := 72.0
var _summary: Label
var _companion: Button
var _picture: TextureRect
var _stats: Label
var _action: Label
var _voice: Label
var _aid: Button
var _end_shown := false
var _shown_aid := false
var _saved := true
var _last_photo := ""
var _ended := false

func install(host: Control, run: Battle, target: float) -> void:
	_host = host
	UI.handle_pause(host)
	battle = run
	name = "StarDock"
	UI.Palette.apply_to(self,"mecha")
	add_theme_constant_override("separation",10)
	_summary = UI.label(self,"",24,UI.ICE)
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_companion = UI.button(self,"Companion","",orders,target)
	_companion.size_flags_vertical = SIZE_EXPAND_FILL
	var group := UI.column(_companion,6)
	group.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	group.offset_left = 10
	group.offset_right = -10
	group.offset_top = 9
	group.offset_bottom = -9
	group.mouse_filter = MOUSE_FILTER_IGNORE
	var line := UI.row(group,12)
	line.size_flags_vertical = SIZE_EXPAND_FILL
	line.mouse_filter = MOUSE_FILTER_IGNORE
	_picture = UI.scan(line,run.image_id(),126,true)
	_last_photo = run.image_id()
	var details := UI.column(line,4)
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.mouse_filter = MOUSE_FILTER_IGNORE
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	_stats = UI.label(details,"",25,UI.WHITE)
	_action = UI.label(details,"",24,UI.ICE)
	_voice = UI.label(group,"",21,UI.GOLD,true)
	_voice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voice.max_lines_visible = 2
	_aid = UI.button(self,"Aid","",aid_panel,target)
	configure(target)
	_saved = _progress.record(battle.setup,false)

func configure(target: float) -> void:
	if not _companion: return
	_target = target
	var compact := target > 94
	_voice.visible = not compact
	for b: Button in [_companion,_aid]: b.custom_minimum_size.y = target
	_picture.custom_minimum_size.x = 134
	_summary.add_theme_font_size_override("font_size",29 if compact else 23)
	_stats.add_theme_font_size_override("font_size",30 if compact else 24)
	_action.add_theme_font_size_override("font_size",29 if compact else 23)
	_aid.add_theme_font_size_override("font_size",28 if compact else 23)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and battle and not _saved:
		_saved = _progress.record(battle.setup,battle.state.is_game_over and battle.state.winner_id == 0)

func _brief() -> String:
	var s := battle.state
	var turn := ceili(s.current_turn * 0.5)
	match battle.stage.key:
		"coffee": return "抢先压到 24    ·    对方 %d" % s.player_hp[1]
		"descent": return "我的回合 %d / 4    ·    拦截 %d / 2" % [turn,battle.intercepted]
		_: return "我方 %d / 6    ·    对方 %d    目标 18" % [turn,s.player_hp[1]]

func _line() -> String:
	var call: String = battle.setup.name
	if battle.engaged_round == battle.round_no: return "「拦住了！通路留给他们。」"
	if battle.covered_round == battle.round_no: return "「这一次攻击，由我来挡下！」"
	if battle.rest_round == battle.round_no: return "「%s，我得缓一下，拜托你了。」" % call
	if battle.state.active_player_id == 1 and not battle.last_alarm.is_empty(): return battle.last_alarm
	match battle.form:
		"student": return "「%s，我来帮你开路。」" % call
		"tiankui":
			if battle.stage.key == "descent": return "「%s，我来守路口。」" % call
			if battle.aid and battle.stage.key == "pages": return "「你看，小黄把书翻开了！」"
			return "「%s，天魁准备好了。」" % call
		"baize": return "「小黄，把白泽图借给我！」"
		"kunpeng": return "「展开光翼。我们走，%s！」" % call
		_: return "「这张椅子……有人坐吗？」" if battle.stage.key == "coffee" else "「%s，先把路留出来。」" % call

func guide(fallback: String) -> String:
	if not battle.state.is_game_over and battle.state.current_phase == Enums.Phase.ACTION and battle.state.active_player_id == 0:
		if battle.stage.key == "descent":
			if battle.round_no == 1: return "撤离演练。下回合开始警报，先充能或部署防守牌。"
			if battle.covered_round == battle.round_no: return "这轮警报交给星轮了。普通战斗仍会受伤。"
			if battle.engaged_round == battle.round_no: return "已迎击寡宿！即使天魁被击破，本轮也能拦截。"
			if battle.state.boards[0].has_guard_units(): return "守住防守区直到回合末，即可拦截。本轮最多算一次。"
			if battle.can_sortie():
				return "已充能。点同行位，选寡宿迎击，或用防守牌拦截。" if battle.state.has_placed_mana_this_turn else "放牌防守，或本回合先充能再让天魁迎击寡宿。"
			return "防守区为空！请部署防守牌或打出「由我来挡」。" if battle.aid else "防守区为空！请在防守区部署一张牌。"
		if battle.aid: return "收到「%s」。点亮起的援助牌，可立即使用或留到下回合。" % battle.aid.card_name
		if not battle.charged: return "点手牌再选「手牌充能」，也可拖到左侧法力区。"
		if battle.stage.key == "pages" and battle.last_sortie < 0:
			return "已充能。下一回合让天魁出击，小黄就能帮忙。" if battle.round_no == 1 else "点同行位让天魁出击，获得小黄的援助牌。"
		if battle.round_no == 1: return "先手第一回合不能攻击。部署好后，点「结束回合」。"
		if battle.can_sortie(): return "点同行位选择目标。对方防守区有牌时，先打护卫。"
	return fallback

func refresh() -> void:
	var s := battle.state
	_summary.text = _brief()
	if s.is_game_over:
		if not _ended:
			_ended = true
			if s.winner_id == 0: _saved = _progress.record(battle.setup,true)
			_result.call_deferred()
		return
	_voice.text = _line()
	if _last_photo != battle.image_id():
		_last_photo = battle.image_id()
		UI.Prints.render_card(_picture,_last_photo,true)
		UI.reveal(_picture)
	var value := battle.stats()
	var pilot := battle.companion_name()
	_stats.text = "同行位  ·  " + pilot
	var instruction := "点按出击"
	if battle.form.is_empty():
		instruction = "等待邀请" if battle.stage.key == "coffee" else "通讯中断"
	elif s.active_player_id == 1: instruction = "对方回合"
	elif battle.round_no == 1: instruction = "首回合待命"
	elif battle.round_no == battle.rest_round: instruction = "本回合休整"
	elif battle.last_sortie == battle.round_no:
		instruction = "下回合休整" if battle.rest_round == battle.round_no + 1 else "本回合已出击"
	elif not battle.idle(): instruction = "等待结算"
	_action.text = instruction if not value.x else "%d / %d%s%s" % [value.x,value.y,"   " if _target > 94 else "\n",instruction]
	_companion.accessibility_name = _stats.text + "   " + _action.text
	_companion.tooltip_text = _companion.accessibility_name
	_action.add_theme_color_override("font_color",UI.ICE if battle.can_sortie() else UI.SOFT)
	var accent := UI.ICE if battle.can_sortie() else Color("547083")
	_companion.add_theme_stylebox_override("normal",UI.Palette._box(Color("102c40e8"),accent,2,6))
	_aid.text = ("援助  ·  " + battle.aid.card_name) if battle.aid else ("援助已用" if battle.aid_spent else "援助条件")
	if battle.aid and not _shown_aid and battle.idle():
		_shown_aid = true
		UI.decorate(_aid,true)
		UI.reveal(_aid)
	elif battle.aid_spent:
		UI.decorate(_aid,false)
		_aid.text = "已掩护本轮" if battle.covered_round == battle.round_no else "援助已用"

func _open(title: String, image: String) -> VBoxContainer:
	return UI.modal(_host,PANEL,title,image)

func _close() -> void:
	UI.dismiss(_host,PANEL)

func handles_input(event: InputEvent) -> bool:
	if not _host.has_node(PANEL): return false
	if not _end_shown and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
	return true

func details() -> void:
	if _host.has_node(PANEL) or battle.state.is_game_over: return
	var stage := battle.stage
	var col := _open(stage.title,stage.cards[0])
	UI.label(col,"对手    " + Campaign.opponent(stage).name + "    /    " + stage.formation,26,UI.ICE,true)
	UI.label(col,stage.goal,30,UI.WHITE,true)
	UI.label(col,"援助    " + stage.condition,27,UI.GOLD,true)
	UI.label(col,"同行位攻防为剧情设定。每个己方回合可出击一次，首回合待命。优先打护卫，被反击击破后休整一个己方回合。",26,UI.SOFT,true)
	if not _saved: UI.label(col,"本地进度写入失败。仍能继续本次试演。",24,UI.GOLD,true)
	var row := UI.row(col)
	UI.button(row,"BackToStages","返回选关",_leave.bind(false),_target).size_flags_horizontal = SIZE_EXPAND_FILL
	UI.button(row,"CloseDetails","继续对局",_close,_target,true).size_flags_horizontal = SIZE_EXPAND_FILL

func aid_panel() -> void:
	if _host.has_node(PANEL) or battle.state.is_game_over: return
	var item := battle.stage
	var col := _open("援助  /  " + item.aid_title,item.aid_image)
	var active := battle.aid != null and battle.idle()
	var message := item.aid_line if battle.aid else ("本局已使用这张援助牌。" if battle.aid_spent else item.condition)
	if battle.engaged_round == battle.round_no:
		active = false
		message = "天魁已替你迎击寡宿。这一轮已经安全。" + ("掩护可以留到下一次。" if battle.aid else "")
	UI.label(col,message.replace("{name}",battle.setup.name),30,UI.GOLD,true)
	UI.label(col,item.aid_effect,29,UI.WHITE,true)
	UI.label(col,"剧情专用  ·  图示为关联实卡。本局一次，不占手牌与部署次数。",24,UI.SOFT,true)
	if active:
		var choices := UI.row(col)
		if item.key == "pages":
			_form_button(choices,"baize","剑战  ·  高攻击")
			_form_button(choices,"kunpeng","空战  ·  耐反击")
		else:
			var label := "请星轮入座" if item.key == "coffee" else "掩护这一轮"
			UI.button(choices,"UseAid",label,_play.bind(""),_target,true).size_flags_horizontal = SIZE_EXPAND_FILL
	UI.button(col,"CloseAid","留到稍后" if active else "返回对局",_close,_target)

func _form_button(choices: HBoxContainer, key: String, trait_text: String) -> void:
	var data: Array = Battle.FORMS[key]
	var choice := UI.button(choices,key.capitalize(),"",_play.bind(key),maxf(_target,168.0))
	choice.size_flags_horizontal = SIZE_EXPAND_FILL
	var line := UI.row(choice,22)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var scan := UI.scan(line,data[1],100,true)
	scan.custom_minimum_size.y = 140
	var description := UI.column(line,7)
	description.mouse_filter = MOUSE_FILTER_IGNORE
	description.alignment = BoxContainer.ALIGNMENT_CENTER
	var stats := "%s   %d / %d" % [data[0],data[2],data[3]]
	UI.label(description,stats,33,UI.ICE)
	UI.label(description,trait_text,26,UI.WHITE)
	choice.accessibility_name = stats + "  " + trait_text

func _play(choice: String) -> void:
	_close()
	aid_requested.emit(choice)

func orders() -> void:
	if _host.has_node(PANEL) or battle.state.is_game_over: return
	if not battle.can_sortie():
		if battle.form.is_empty() or battle.aid: aid_panel()
		else: details()
		return
	var stats := battle.stats()
	var title := "%s出击     %d / %d" % [battle.companion_name(),stats.x,stats.y]
	var col := _open(title,battle.image_id())
	var options := battle.targets()
	var hint := "请选择攻击目标。预估可能因防守拦截和响应改变。"
	if options.is_empty(): hint = "当前没有合法目标，可先处理对方的防守牌。"
	elif battle.state.boards[1].has_guard_units(): hint = "对方有护卫。先击破防守区，才能直击对方。"
	UI.label(col,hint,26,UI.SOFT,true)
	var grid := GridContainer.new()
	grid.columns = 2 if options.size() > 2 else 1
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	col.add_child(grid)
	for i in options.size():
		var option: Dictionary = options[i]
		var select := UI.button(grid,"Target%d" % i,_describe(option),_attack.bind(option),maxf(_target,116))
		select.size_flags_horizontal = SIZE_EXPAND_FILL
		select.add_theme_font_size_override("font_size",24)
		select.clip_text = true
		select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		select.tooltip_text = select.text
	UI.button(col,"CloseOrders","先等一下",_close,_target)

func _describe(option: Dictionary) -> String:
	var forecast: Dictionary = option.preview
	if option.kind == Battle.PLAYER:
		return "直击 · %s\n%s" % [battle.stage.opponent_label, "可能被拦截" if option.redirect else "预计 %d 点伤害" % forecast.damage_dealt]
	var target: UnitInstance = option.unit
	var zone := "防守" if option.kind == Battle.DEF else "攻击"
	var unit := "盖放卡牌" if target.face_down else target.card_data.card_name
	var caption := "%s %d · %s" % [zone,option.slot+1,unit]
	if battle.can_intercept(target) and not option.redirect: caption += "   可拦截"
	if target.face_down: return caption + "\n交战时翻开"
	if option.redirect: return caption + "\n可能被拦截"
	return caption + "\n造成 %d   反击 %d%s" % [forecast.damage_to_defender,forecast.counter_damage_to_attacker,"   需休整" if forecast.attacker_destroyed else ""]

func _attack(option: Dictionary) -> void:
	_close()
	command_requested.emit(option)

func _leave(next: bool) -> void:
	if not _end_shown: _close()
	var index := Campaign.STAGES.find(battle.stage)
	leave_requested.emit(index + (1 if next else 0))

func _result() -> void:
	if not is_inside_tree() or _end_shown: return
	if _host.has_node(PANEL): _close()
	_end_shown = true
	var won := battle.state.winner_id == 0
	var item := battle.stage
	var col := _open(("试演通过   /   " if won else "再试一次   /   ") + item.title,battle.image_id())
	UI.label(col,battle.state.game_over_reason,27,UI.ICE,true)
	UI.label(col,battle.epilogue() if won else item.retry_tip,29,UI.WHITE,true)
	var status := "试演已过 %d / %d    ·    %s" % [_progress.completed.size(),Campaign.STAGES.size(),battle.setup.deck_label]
	if not _saved: status = "未能保存本地进度。本次结果仍然有效。"
	UI.label(col,status,25,UI.GOLD,true)
	var actions := UI.row(col)
	UI.button(actions,"ChooseStage","返回选关",_leave.bind(false),_target).size_flags_horizontal = SIZE_EXPAND_FILL
	UI.button(actions,"Retry","再来一局",retry_requested.emit,_target,not won).size_flags_horizontal = SIZE_EXPAND_FILL
	if won and item != Campaign.STAGES.back():
		UI.button(actions,"NextStage","下一场试演",_leave.bind(true),_target,true).size_flags_horizontal = SIZE_EXPAND_FILL
