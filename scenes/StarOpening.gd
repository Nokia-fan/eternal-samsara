extends Control
## 从选章页进入的三段自由试演。卡面出处可直接翻看，试写不编正式章号。
const UI := preload("res://scenes/StarUI.gd")
const Campaign := preload("res://core/StarCampaign.gd")
const Stage := preload("res://core/StarStage.gd")
const Theatre := preload("res://scenes/StarTheatre.gd")
const Progress := preload("res://core/StarProgress.gd")
const Illustration := preload("res://scenes/Illustration.gd")
const Settings := preload("res://core/GameSettings.gd")
var progress := Progress.new()
var _art := TextureRect.new()
var _nickname := LineEdit.new()
var _deck: Button
var _start: Button
var _tabs: Array[Button] = []
var _prints: Array[TextureRect] = []
var _place: Label
var _chapter: Label
var _scene: Label
var _invitation: Label
var _goal: Label
var _gift: Label
var _read: Button
var _facts: Button
var _rival: Button
var _status: Label
var _target := 78.0
var _selected := -1
var _deck_index := 0
var _entries: Array[Dictionary] = []
var _changing := false

func _ready() -> void:
	preload("res://scenes/WebTouchCancel.gd").install(self)
	UI.handle_pause(self)
	Settings.load_settings()
	CardDatabase.initialize()
	UI.Palette.apply_to(self,"mecha")
	_target = maxf(_target,UI.SafeFrame.touch_target(get_viewport()))
	_entries = Campaign.decks()
	var index := progress.suggested_index()
	var previous := progress.deck_id
	if get_tree().has_meta(Campaign.BACK):
		var back: Dictionary = get_tree().get_meta(Campaign.BACK)
		get_tree().remove_meta(Campaign.BACK)
		index = clampi(int(back.index),0,Campaign.STAGES.size()-1)
		previous = back.deck_id
		_nickname.text = back.name
	else:
		_nickname.text = progress.nickname
	for i in _entries.size():
		if _entries[i].id == previous: _deck_index = i
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.mouse_filter = MOUSE_FILTER_IGNORE
	UI.fill(self,_art)
	_gradient(Vector2.RIGHT,[0.0,0.37,0.55,0.68,1.0],[0.94,0.76,0.54,0.10,0.06])
	_gradient(Vector2.DOWN,[0.0,0.24,0.5,0.76,1.0],[0.78,0.0,0.16,0.83,0.99])
	var safe := UI.SafeFrame.new()
	add_child(safe)
	var layout := UI.column(safe,18)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout.offset_left = 70
	layout.offset_right = -70
	layout.offset_top = 32
	layout.offset_bottom = -42
	_header(layout)
	var body := UI.row(layout,46)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	_scene_text(body)
	_sources(body)
	_status = UI.label(layout,"",23,UI.GOLD)
	_status.hide()
	var tabs := UI.row(layout,18)
	for i in Campaign.STAGES.size():
		var part: Stage = Campaign.STAGES[i]
		var caption := "%02d     %s" % [i+1,part.title]
		if part.key in progress.completed: caption += "   已过"
		var button := UI.button(tabs,"Part%d" % i,caption,_pick.bind(i),maxf(_target,112))
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",27)
		_tabs.append(button)
	_start = UI.button(tabs,"StartStage","进入对局   ›",_launch,maxf(_target,112),true)
	_start.custom_minimum_size.x = 330
	_start.add_theme_font_size_override("font_size",34)
	_show_deck()
	_pick(index)
	_start.grab_focus()

func _gradient(axis: Vector2, stops: Array, alpha: Array) -> void:
	var texture := GradientTexture2D.new()
	texture.fill_to = axis
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array(stops)
	var colors := PackedColorArray()
	for a: float in alpha: colors.append(Color(0.012,0.041,0.084,a))
	texture.gradient.colors = colors
	var filter := TextureRect.new()
	filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	filter.texture = texture
	filter.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.fill(self,filter)

func _header(layout: Control) -> void:
	var head := UI.row(layout,25)
	UI.button(head,"Back","‹   返回选章",_back,_target).custom_minimum_size.x = 207
	var heading := UI.label(head,"星武装机    已过 %d / %d" % [progress.completed.size(),Campaign.STAGES.size()],28,UI.ICE)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.size_flags_vertical = SIZE_FILL
	_read = UI.button(head,"ReadTheatre","读剧情  /  剧场手记",_read_story,_target,true)
	_read.custom_minimum_size.x = 284
	_read.accessibility_description = "阅读星武装机剧场手记，内含下回预告、实卡后续和独立战术通信"
	UI.label(head,"称呼",24,UI.SOFT)
	_nickname.name = "Nickname"
	_nickname.placeholder_text = "搭档"
	_nickname.max_length = 10
	_nickname.accessibility_name = "剧情中同伴对你的称呼"
	_nickname.custom_minimum_size = Vector2(258,_target)
	_nickname.add_theme_font_size_override("font_size",27)
	_nickname.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nickname.text_changed.connect(func(_text: String) -> void: _quote())
	_nickname.text_submitted.connect(func(_text: String) -> void: _nickname.release_focus())
	head.add_child(_nickname)
	_deck = UI.button(head,"ChooseDeck","",_deck_picker,_target)
	_deck.custom_minimum_size.x = 458
	_deck.clip_text = true
	_deck.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _scene_text(body: Control) -> void:
	var text := UI.column(body,17)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_stretch_ratio = 1.46
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	_place = UI.label(text,"",25,UI.ICE)
	_chapter = UI.label(text,"",76,UI.WHITE)
	_scene = UI.label(text,"",29,UI.SOFT,true)
	_invitation = UI.label(text,"",31,UI.GOLD,true)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 14
	text.add_child(spacer)
	var line := ColorRect.new()
	line.color = Color("739bb480")
	line.custom_minimum_size.y = 2
	text.add_child(line)
	_goal = UI.label(text,"",28,UI.WHITE,true)
	_gift = UI.label(text,"",25,UI.ICE,true)
	if _target > 94:
		text.add_theme_constant_override("separation",11)
		_chapter.add_theme_font_size_override("font_size",69)
		_scene.add_theme_font_size_override("font_size",32)
		_goal.add_theme_font_size_override("font_size",32)
		_gift.add_theme_font_size_override("font_size",30)

func _sources(body: Control) -> void:
	var side := UI.column(body,20)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_END
	var fan := UI.row(side,16)
	fan.alignment = BoxContainer.ALIGNMENT_END
	for i in 3:
		var b := UI.button(fan,"Print%d" % i,"",_evidence.bind(i),_target)
		b.custom_minimum_size = Vector2(154,213)
		var picture := UI.scan(b,"",0.0,true)
		picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		picture.offset_top = 6
		picture.offset_bottom = -6
		_prints.append(picture)
	_facts = UI.button(side,"Evidence","",_evidence.bind(0),_target)
	_facts.custom_minimum_size.x = 546
	_facts.size_flags_horizontal = SIZE_SHRINK_END
	_rival = UI.button(side,"Rival","",_show_rival,_target)
	_rival.custom_minimum_size.x = 546
	_rival.size_flags_horizontal = SIZE_SHRINK_END

func _pick(index: int) -> void:
	if _selected == index or _changing: return
	_selected = index
	var item: Stage = Campaign.STAGES[index]
	_place.text = "试演  %02d      /      %s" % [index+1,item.place]
	_chapter.text = item.title
	_scene.text = item.scene
	_quote()
	_goal.text = "目标    " + item.goal
	_gift.text = "援助    " + item.condition
	for i in _tabs.size():
		var selected := i == index
		var color := UI.ICE if selected else Color("507184")
		var style := UI.Palette._box(Color("123a51f0" if selected else "071729e0"),color,1,5)
		style.border_width_bottom = 6 if selected else 1
		_tabs[i].add_theme_stylebox_override("normal",style)
		_tabs[i].add_theme_color_override("font_color", UI.ICE if selected else UI.SOFT)
		_tabs[i].accessibility_description = "当前片段" if selected else Campaign.STAGES[i].place
	_facts.text = "查看本关依据   /   %d 张实卡" % item.cards.size()
	var prefix := "模拟对手    " if item.key == "descent" else "对手    "
	_rival.text = prefix + Campaign.opponent(item).name + "   ›"
	for i in _prints.size():
		_prints[i].get_parent().accessibility_name = "查看 " + UI.Prints.printed_title(item.cards[i])
		UI.Prints.render_card(_prints[i],item.cards[i],true)
	Illustration.show_on(_art,item.art,func(_tex: Texture2D) -> void: UI.reveal(_art))
	UI.reveal(_chapter)

func _quote() -> void:
	if _selected < 0: return
	var item: Stage = Campaign.STAGES[_selected]
	_invitation.text = item.speaker + "    " + item.invitation.replace("{name}",Campaign.clean_name(_nickname.text))

func _read_story() -> void:
	if _changing or has_node("Theatre") or has_node("PrintShowcase") or has_node("DeckPicker"): return
	var panel := UI.modal(self,"Theatre","")
	var reader := Theatre.new()
	reader.button_height = _target
	reader.close_requested.connect(_close_story)
	panel.add_child(reader)

func _close_story() -> void:
	UI.dismiss(self,"Theatre")
	_read.grab_focus()

func _evidence(index: int) -> void:
	if has_node("PrintShowcase"): return
	var item: Stage = Campaign.STAGES[_selected]
	UI.Prints.open(self,item.cards[index],item.cards,item.evidence)

func _show_rival() -> void:
	if has_node("PrintShowcase"): return
	var deck := Campaign.opponent(Campaign.STAGES[_selected])
	var ids: Array = deck.main + deck.extra
	var stage: Stage = Campaign.STAGES[_selected]
	var initial: Array = stage.guards + stage.attackers
	UI.Prints.open(self,initial[0],initial + ids,"本关专属牌组 · %s。主卡组 %d 张，额外 %d 张。相同编号只展示一次。%s" % [deck.name,deck.main.size(),deck.extra.size(),stage.formation])

func _show_deck() -> void:
	if _entries.is_empty():
		_status.text = "没有可用的实卡组，请在卡组构筑中检查。"
		_status.show()
		_deck.disabled = true
		_start.disabled = true
		return
	_deck.text = "换牌组    " + str(_entries[_deck_index].label)
	_deck.tooltip_text = _deck.text

func _deck_picker() -> void:
	if has_node("DeckPicker"): return
	var col := UI.modal(self,"DeckPicker","带哪一套牌？")
	UI.label(col,"优先显示已保存的合法实卡组。这里的选择只用于剧情。",26,UI.SOFT,true)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(scroll)
	var list := UI.column(scroll,10)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		var caption := "%s     /     主卡 %d    额外 %d" % [entry.label,entry.deck.main.size(),entry.deck.extra.size()]
		if entry.id == "preset/M1 · 赤炎": caption += "    入门推荐"
		var pick := UI.button(list,"Deck%d" % i,caption,_select_deck.bind(i),_target,i == _deck_index)
		pick.clip_text = true
		pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pick.tooltip_text = caption
		if i == _deck_index: pick.grab_focus()
	UI.button(col,"CancelDeck","返回",_select_deck.bind(_deck_index),_target)

func _select_deck(index: int) -> void:
	_deck_index = index
	_show_deck()
	UI.dismiss(self,"DeckPicker")
	_deck.grab_focus()

func _launch() -> void:
	if _changing or _entries.is_empty(): return
	var setup := Campaign.prepare(Campaign.STAGES[_selected],_nickname.text,_entries[_deck_index])
	if not setup.is_empty():
		_changing = true
		_start.disabled = true
		if Campaign.launch(get_tree(),setup) == OK: return
		_changing = false
		_start.disabled = false
	_status.text = "无法开始这场试演，请检查双方牌组和关卡文件。"
	_status.show()

func _back() -> void:
	if _changing: return
	get_tree().set_meta("back_to_mecha",true)
	get_tree().change_scene_to_file("res://scenes/StoryMode.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or has_node("PrintShowcase"): return
	get_viewport().set_input_as_handled()
	if has_node("Theatre"): _close_story()
	elif has_node("DeckPicker"): _select_deck(_deck_index)
	elif _nickname.has_focus(): _nickname.release_focus()
	else: _back()
