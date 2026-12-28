class_name RulesHelpDialog
extends ColorRect
## 《永恒之轮》游戏内规则帮助（依据《规则白皮书 1.22》整理）

const UIThemeRef := preload("res://core/UITheme.gd")
const DialogFrame := preload("res://scenes/DialogFrame.gd")

var _frame := DialogFrame.new()

static func open(parent: Node) -> ColorRect:
	var existing := parent.get_node_or_null("RulesHelpOverlay") as ColorRect
	if existing and not existing.is_queued_for_deletion():
		return existing
	var dlg := new()
	dlg.name = "RulesHelpOverlay"
	parent.add_child(dlg)
	return dlg

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color(0.02, 0.04, 0.07, 0.82)
	z_index = 65
	UIThemeRef.apply_to(self)

	add_child(_frame)
	_frame.close_requested.connect(queue_free)
	var panel := _frame.panel

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	root.add_child(header)
	var title := Label.new()
	title.text = "规则帮助   ·   白皮书 1.22 与项目操作速查"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 32)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.theme_type_variation = "Primary"
	header.add_child(close_btn)

	root.add_child(HSeparator.new())

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(tabs)

	tabs.add_child(_tab_text(
"""[b]胜负条件（103）[/b]
• 双方初始生命值 [b]30 点[/b]，归零判负。
• 需要抽牌（含卡组底抽）而牌库为空时立即判负（Deck Out）。

[b]卡组构筑（100.2 / 206.5 / 924）[/b]
• 主卡组：[b]50 ～ 60 张[/b]；额外卡组：上限 [b]25 张[/b]（可为 0）。
• 主卡组、额外卡组和备牌合计，同名卡通常最多 [b]3 张[/b]。『卡组唯一』限 1 张，『军团（X）』限 X 张。卡文允许超过三张时，按卡文张数和各区域容量构筑。
• 同名阵型在额外卡组最多 [b]1 张[/b]；具 [b]额外构筑[/b] 的卡牌必须放入额外卡组，被移回手牌/卡组时改为移出游戏。

[b]设置 → 对局与操作 → 对局规则[/b]
• 选定后双方使用同一套规则，下一局生效。每人可保留起手，或将整手洗回后等量重抽一次。
• [b]旧规则[/b] 起手 7 张，先手首回合不抽牌，手牌上限 7 张。只能用手牌充能。
• [b]新规则[/b] 起手 5 张，先手首回合抽 1 张，手牌上限 8 张。可用手牌充能，或点「额外下石」放置额外卡组中携带的法力石。
• [b]自由练习[/b] 起手 5 张，先手首回合不抽牌，手牌上限 8 张。可用手牌充能或点「挑选法力」自选属性。

[b]法力充能[/b]
• 每回合通常充能合计一次。纯法力石计入额外卡组 25 张上限。出牌只检查法力门槛，不消耗法力石。
• 黑色/无属性费用可用任意属性法力充抵。
• 点己方法力区，再选中实体卡，按「起动灵石」。进场触发只在对应时点提示，自由法力没有实体卡。
• [b]埋伏（925）[/b] 可明置，或只按法力总数盖放。盖放时不能攻击，仍可挡住直击。可在之后的己方行动阶段空连锁时翻开，被攻击时到战斗伤害结算才翻开。"""
	))
	tabs.set_tab_title(0, "起手与法力规则")

	tabs.add_child(_tab_text(
"""[b]回合流程（500–504）[/b]
1. 抽牌阶段（抽牌前自由时机 → 抽牌 → 抽牌后自由时机）
   回合开始效果结算后，回合玩家先获得优先权。可使用瞬间或发动满足条件的效果。
   双方连续让过时，有连锁先结算，空连锁才按所选规则处理通常抽牌。
   默认开启「无可用响应时自动让过」。对局菜单和响应条都能切换。有可使用的牌或效果时仍会询问。
2. 行动阶段：每回合限部署 [b]1 张非闪现战魂[/b]、[b]1 张载具[/b]、[b]1 次法力充能[/b]、[b]1 张阵型[/b]，以及任意张魔法。
3. 战斗阶段（行动阶段内每单位攻击时独立插入）：
   攻击宣言 → 选择攻击对象 → 自由时机 1（防守拦截/瞬间） → 发生战斗 → 自由时机 2 → 伤害结算。
   先手第 1 回合禁止攻击（503.1）。
4. 结束阶段（504）
   回合玩家先获得优先权。双方可点亮起的牌使用瞬间、起动或规则效果。点灰色牌可查看原因。
   连锁结算后可继续出牌。空连锁上双方连续让过后，处理回合结束效果，再清除伤害和临时修正。
   仅回合玩家调整手牌，旧规则留 [b]7 张[/b]，新规则及自由练习留 [b]8 张[/b]，此次调整不触发舍弃效果。之后才进入下一回合。

[b]攻击锁敌铁律（503.4）[/b]
• 对方防守区有单位时，只能攻击对方防守区（[b]飞翔[/b] 可无视防区直击玩家）。
• 我方防守区有单位且对方防守区为空时，只能攻击对方玩家（503.4.c）。
• 双方防守区均为空时，可攻击对方攻击区单位或玩家本体。

[b]战斗关键词（901–906 / 920）[/b]
• [b]瞬间[/b]：可在双方行动阶段与自由时机响应使用。
• [b]闪现[/b]：完全不计入每回合 1 张战魂/载具限制。
• [b]突袭[/b]：击破单位后的溢出伤害同时给予其控制者。
• [b]飞翔[/b]：可越过对方防守区直接攻击玩家。
• [b]先攻[/b]：仅在[b]主动攻击卡牌[/b]时提前结算伤害；击破目标则不受反击。
• [b]防守[/b]：对方攻击时可拦截转移目标，每单位每回合限 [b]1 次[/b]。
• [b]进击[/b]：在防守区也可主动发起攻击。"""
	))
	tabs.set_tab_title(1, "回合与战斗铁律")

	tabs.add_child(_tab_text(
"""[b]各种唯一规则（907–911 / 922）[/b]
• [b]场上唯一（907）[/b]：己方战区或魔法区同时最多存在 1 张同名卡（法力石不受限制）。
• [b]卡组唯一（908）[/b]：构筑主+额外卡组合共最多 1 张。
• [b]回合唯一（909）[/b]：同一回合内最多使用 1 张同名卡。
• [b]圣域（911）[/b]：己方场上同时最多 1 张圣域卡；己方圣域魔法免疫对方卡牌效果对象。
• [b]『A』唯一（922）[/b]：若己方对应区域已存在名称含有『A』的卡牌，则具『A』唯一的卡牌不能进入或使用。

[b]限定与额外构筑（923 / 924 / 206.5）[/b]
• [b]『A』限定（X）[/b]：标注 X 时，主卡组至少放入 X 张『A』特征战魂；未标 X 时，主卡组与额外卡组所有战魂均须具『A』特征。
• [b]非『A』限定[/b]：主/额外卡组不得放入『A』特征战魂。
• [b]额外构筑[/b]：仅能放入额外卡组；离开战场并移回手牌或卡组时改为移出游戏（924.3）。
• [b]阵型[/b]：置于额外卡组，同名限 1；被卡牌效果破坏/移动时移出游戏（206.5.f）。"""
	))
	tabs.set_tab_title(2, "唯一、限定与额外构筑")

	tabs.add_child(_tab_text(
"""[b]载具与搭载（919 / 842）[/b]
• 具『A』载具(X) 的载具每回合可主动将己方场上最多 X 张『A』特征战魂搭载其上（无『A』则任意战魂）。
• 搭载期间可从载具起动按钮解放至空战区；载具离场时乘员默认送墓（如 M1-28 蓝海豚改为回手并抽 1 牌）。

[b]灵魂武装（830 / 206.7）[/b]
• 卡面攻防以斜杠分隔（战魂值 / 武装修正），[b]每回合共享 1 次[/b]武装行动：① 场上灵魂武装结界到另一张战魂；② 解放已结界武装回战区；③ 手牌『A』专用武装付通常费用直接结界于名称含『A』的己方战魂。
• 每张战魂最多结界 [b]2 张[/b]武装（830.6）；结界期间视为武装，不再是战魂。

[b]命运之海（840）[/b]
• 由『M11-80 生命之泉』（卡组唯一 + 额外构筑）开启的[b]非公开区域[/b]，不视为魔法区。
• 玩家受到对方伤害时随机翻开 1 张尝试入场；若因场上唯一或满场无法入场，则[b]还原盖放且不触发任何效果[/b]（840.3）。

[b]其他关键机制[/b]
• [b]连锁（304）[/b]：双方连续让过后按后发先致（LIFO）结算。
• [b]变幻『A』（913）[/b]：规则效果，不进连锁，每位玩家每回合 1 次，不能在同名卡间变幻。
• [b]虔诚（914）[/b]：攻防免疫一切效果修正。
• [b]护盾(X)（915）[/b]：每次受伤害防止 X 点（可叠加）。
• [b]再生(X)（916）[/b]：每次受伤害且未破坏时治疗 X 点（涵盖战斗与效果伤害）。
• [b]魔法抗性(X)（917）[/b]：免疫对方合计法力费用 X 以下的魔法对象（不叠加）。
• [b]埋伏（925）[/b]：可盖放使用，免属性门槛与场上唯一限制；盖放期间无效果、不可攻击。"""
	))
	tabs.set_tab_title(3, "载具 / 武装 / 命运之海 / 连锁")

	_frame.install(tabs, close_btn, header)


func _tab_text(bbcode: String) -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 22)
	var links := VBoxContainer.new()
	links.custom_minimum_size.x = 332
	links.add_theme_constant_override("separation", 12)
	page.add_child(links)
	var navigation := ButtonGroup.new()

	var scroll := ScrollContainer.new()
	scroll.name = "Sections"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.get_v_scroll_bar().custom_minimum_size.x = 20
	page.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 38)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(margin)
	var sections := VBoxContainer.new()
	sections.add_theme_constant_override("separation", 32)
	sections.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.add_child(sections)
	for block: String in bbcode.split("\n\n", false):
		var section := VBoxContainer.new()
		section.add_theme_constant_override("separation", 12)
		sections.add_child(section)

		# 从既有规则标题提取目录，正文保留原条款和 BBCode。
		var title := block.get_slice("\n", 0).trim_prefix("[b]").trim_suffix("[/b]")
		var heading := Label.new()
		heading.text = title
		heading.add_theme_font_size_override("font_size", 30)
		heading.add_theme_color_override("font_color", UIThemeRef.get_palette().accent_bright)
		section.add_child(heading)
		var text := RichTextLabel.new()
		text.bbcode_enabled = true
		text.fit_content = true
		text.scroll_active = false
		text.mouse_filter = MOUSE_FILTER_IGNORE
		text.add_theme_font_size_override("normal_font_size", 25)
		text.add_theme_font_size_override("bold_font_size", 26)
		text.add_theme_constant_override("line_separation", 8)
		text.add_theme_color_override("default_color", UIThemeRef.get_palette().text)
		text.text = block.substr(block.find("\n") + 1)
		section.add_child(text)

		var link := Button.new()
		link.text = title.get_slice("（", 0)
		link.accessibility_name = title
		link.toggle_mode = true
		link.button_group = navigation
		link.button_pressed = links.get_child_count() == 0
		link.add_theme_font_size_override("font_size", 25)
		link.custom_minimum_size.y = _frame.row_height
		link.pressed.connect(func() -> void:
			scroll.scroll_vertical = roundi(section.position.y)
			# 末两节可能落在同一屏，保留读者主动点选的节题。
			link.button_pressed = true
		)
		links.add_child(link)
	scroll.get_v_scroll_bar().value_changed.connect(func(value: float) -> void:
		var selected := 0
		var bar := scroll.get_v_scroll_bar()
		if value > 0.0 and value >= bar.max_value - bar.page - 1.0:
			selected = sections.get_child_count() - 1
		else:
			for section: Control in sections.get_children():
				if section.position.y > value + 1.0:
					break
				selected = section.get_index()
		if selected >= 0:
			(links.get_child(selected) as Button).button_pressed = true
	)
	return page
