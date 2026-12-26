extends RefCounted
## 将安全区分成独立的牌桌与战报。只在视口尺寸或显示模式变化时排版。

static func area(control: Control, pos: Vector2, extent: Vector2) -> void:
	control.position = pos.round()
	control.size = extent.round()

static func playable_rect(arena: Control) -> Rect2:
	var bounds := Rect2(Vector2.ZERO,arena.size)
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		var screen := Rect2(DisplayServer.get_display_safe_area())
		var safe := bounds.intersection(arena.get_viewport().get_final_transform().affine_inverse()*screen)
		if safe.has_area():
			return safe
	return bounds

const SideZones := preload("res://scenes/duel/SideZones.gd")

static func arrange(arena: DuelArena) -> void:
	var safe := playable_rect(arena)
	if minf(safe.size.x,safe.size.y) < 1: return
	var target := touch_span(arena)
	var compact := target > 94.0
	var height := minf(safe.size.y,safe.size.x*0.84)
	var origin := safe.position+Vector2(0,(safe.size.y-height)*0.5)
	var rail := maxf(target*4+64,roundf(clampf(safe.size.x*0.222,404,520)))
	var width := safe.size.x-rail
	var hand_h := clampf(height*0.25,270,370)
	var head := roundf(clampf(height*0.074,68,120))
	# 行列等宽，四排画面与卡面取景比例保持接近，留出抬起手牌的净空。
	var board_h := floorf((height-hand_h-head-36-94)/4)*4+94
	# 桌面两翼对齐，战场中线不随手牌、战报和对局状态移动。
	var gap := 14.0 if compact else 26.0
	var side_pad := 12.0 if compact else 18.0
	var wing_w := maxf(target*2+8,clampf(roundf(width*0.154),210,268))
	# 3 列都取偶数逻辑宽度，让战位与大图的中心采样对齐。
	var board_w := floorf(minf(width-2*(wing_w+gap+side_pad),board_h*1.48)/6)*6
	var board_x := roundf((width-board_w)*0.5)
	var board := Rect2(origin+Vector2(board_x,head),Vector2(board_w,board_h))
	area(arena.battlefield,board.position,board.size)
	var right := arena.get_node("MainBattlefield/RightWing") as SideZones
	var left := arena.get_node("MainBattlefield/LeftWing") as Control
	# 与牌桌四排对齐，生命条和计数均落在牌桌外沿，不横跨下方分隔。
	var height_wing := board_h+head*2+12
	var top := origin.y+6
	if compact:
		height_wing = height-hand_h-12
		wing_w = minf(350,board_x-gap-side_pad)
	area(right,Vector2(board.end.x+gap,top),Vector2(wing_w,height_wing))
	right.configure(target,head)
	area(left,Vector2(board.position.x-gap-wing_w,top),Vector2(wing_w,height_wing))
	var space := floorf((height_wing-66)*0.5)
	var hp_h := maxf(target,roundf(space*0.4)) if compact else maxf(target,head)
	var mana_h := space-hp_h-8 if compact else roundf((space-hp_h-14)*0.5)
	for p in 2:
		var upper := p==1
		var player := left.get_node("P%dInfo" % p) as Control
		var deck := left.get_node("P%dFormationPanel" % p) as Control
		var mana := left.get_node("P%dManaPanel" % p) as Control
		var hp_y := 0.0 if upper else height_wing-hp_h
		var hp_w := (wing_w-6)*0.5 if compact else wing_w
		area(player,Vector2(0,hp_y),Vector2(hp_w,hp_h))
		if compact:
			area(deck,Vector2(hp_w+6,hp_y),Vector2(hp_w,hp_h))
		else:
			var deck_h := space-hp_h-mana_h-14
			area(deck,Vector2(0,hp_h+7 if upper else hp_y-deck_h-7),Vector2(wing_w,deck_h))
		area(mana,Vector2(0,space-mana_h if upper else height_wing-space),Vector2(wing_w,mana_h))
		mana.get_child(0).add_theme_font_size_override("font_size",28 if compact else 22)
		mana.get_child(1).add_theme_font_size_override("font_size",26 if compact else 19)
	var footer := arena.get_node("FooterTools") as VBoxContainer
	var btn_h := maxf(76,target)
	var inset := left.position.x-origin.x+wing_w+gap*0.5
	if compact:
		# 短横屏也能并列七张起手牌，按钮只收窄横向余量，保留完整高度。
		inset = minf(inset,maxf(218,width-7*144-48))
	var hand_top := origin.y+height-hand_h
	var footer_offset := head-18 if compact else head-8
	var tools_w := minf(wing_w,inset-(left.position.x-origin.x)-gap*0.5)
	area(footer,Vector2(left.position.x,hand_top+footer_offset),Vector2(tools_w,hand_h-footer_offset-10))
	var hand := arena.get_node("BottomArea") as Control
	# 手机右侧的计数止于手牌上沿，手牌多时可用满下方空位。
	area(hand,Vector2(origin.x+inset,hand_top),Vector2(width-2*inset,hand_h-4))
	arena.get_node("BottomArea").configure(target,width-2*inset,inset-12 if compact else 0.0)
	var side := arena.get_node("SidePanel") as Control
	var controls := arena.get_node("ActionControls") as Control
	var column := origin+Vector2(width+22,16)
	var actions_h := maxf(96,target)+maxf(76,target)+12
	if arena.game_state and not arena.game_state.print_mode:
		actions_h += maxf(76,target)+12
	arena.btn_end_turn.custom_minimum_size.y = maxf(96,target)
	arena.get_node("FooterTools/BtnFreeMana").custom_minimum_size.y = btn_h
	for button: Button in [arena.btn_auto_play,arena.btn_story_demo,arena.btn_charge_mana,arena.btn_hand_to_mana,arena.btn_direct_attack,arena.legacy_draw,arena.get_node("FooterTools/BtnFreeMana")]:
		button.add_theme_font_size_override("font_size",30 if compact else 21)
	if compact and tools_w < 226:
		arena.get_node("FooterTools/BtnFreeMana").add_theme_font_size_override("font_size",26)
	arena.btn_end_turn.add_theme_font_size_override("font_size",34 if compact else 27)
	arena.hand_hint.add_theme_font_size_override("font_size",29 if compact else 21)
	arena.turn_label.add_theme_font_size_override("font_size",26 if compact else 23)
	area(side,column,Vector2(rail-44,height-actions_h-65))
	area(controls,column+Vector2(0,height-actions_h-40),Vector2(rail-44,actions_h))
	arena.get_node("SidePanel").configure(target)
	var response := arena.get_node_or_null("InstantResponse") as PanelContainer
	if response:
		position_response(arena,response)
	arena.arena_mat.arrange(Rect2(origin,Vector2(width,height)),board)
	# 调度在敌方空场中部。手牌、两翼与右侧卡文始终可见。
	var opening := arena.get_node("OpeningHand") as CenterContainer
	var opening_h := minf(board_h*0.405,(board_h-94)/4+142)
	area(opening,board.position,Vector2(board_w,opening_h))
	for btn: Button in opening.find_children("*","Button",true,false):
		btn.custom_minimum_size.y = maxf(78,target)
		btn.add_theme_font_size_override("font_size",29 if compact else 24)
	for btn: Button in arena.get_node("DuelMenu").find_children("*","Button",true,false):
		btn.custom_minimum_size.y = maxf(78,target)
		btn.add_theme_font_size_override("font_size",31 if compact else 23)
	if arena._tilt_progress > 0.0:
		arena.call_deferred("_apply_tilt_frame",arena._tilt_progress)

static func position_response(arena: DuelArena, panel: PanelContainer) -> void:
	# 响应取代手牌区，右栏和法力石仍可查看。内容超高时向上扩展。
	var hand := arena.get_node("BottomArea") as Control
	var rail := arena.get_node("SidePanel") as Control
	var left := hand.position.x-4
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	area(panel,Vector2(left,hand.position.y),Vector2(rail.position.x-22-left,hand.size.y))

static func touch_span(arena: Control) -> float:
	var screen := Vector2(arena.get_window().size)
	var scale := minf(screen.x/maxf(arena.size.x,1),screen.y/maxf(arena.size.y,1))
	if OS.has_feature("web"):
		var css: Variant = JavaScriptBridge.eval("document.querySelector('canvas')?.clientWidth || 0")
		if css and arena.size.x > 0: scale = float(css)/arena.size.x
	return clampf(ceilf(48.0/maxf(scale,0.1)),72,144)
