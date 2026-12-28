extends RefCounted

## 实卡 AI 只决定宣言，卡牌的目标、费用和结算由正常玩家入口提供。
## 实机让对手响应。双 AI 无界面演练沿用双方让过，但同样经过手牌入链和成功事件。
const Duel := preload("res://core/PrintDuel.gd")
const Response := preload("res://core/PrintResponse.gd")
const M1 := preload("res://core/M1Units.gd")
const R := preload("res://core/M23Effects.gd")
const SETS := ["G1","G2","S1","S2","S3","M1","M2","M3"]
const SKILLS := ["M1-01","M1-13","M1-15","M1-17","M1-25","M1-26","M1-38","M1-45","M1-46",
	"M1-47","M1-48","M1-56","M1-72","M2-66"]
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func reviewed(c: CardData) -> bool:
	return c and c.id.get_slice("-",0) in SETS

static func key(c: CardData) -> String:
	return R.sid(c) if R.handles(c) else M1.key(c)

static func deployment(s: GameState,p: int,c: CardData,guard: bool) -> Dictionary:
	var hidden := c.has_ambush and not s.can_pay_hand(p,c)
	for i in 6:
		var zone := ATK if (i < 3) != (hidden or guard) else DEF
		if ActionValidator.can_play_card(s,p,c,zone,i%3,hidden) != Enums.ActionResult.SUCCESS: continue
		var action := Response._deploy.bind(s,p,c,zone,i%3,hidden)
		var title := ("埋伏盖放 · " if hidden else "部署")+("攻击区" if zone == ATK else "防守区")+str(i%3+1)
		return {"label":title,"effect":EffectChain.covered(action) if hidden else action}
	return {}

static func spell(s: GameState,p: int,c: CardData,level: int) -> Dictionary:
	var selected: UnitInstance
	var cid := key(c)
	if cid in Duel.SPELLS or c.id in Duel.SPELLS:
		var enemies := M1.all_units(s.boards[1-p]).filter(func(t: UnitInstance) -> bool: return Duel.valid_cast_target(s,p,c,t))
		if level == 2:
			var damage := 5 if cid == "M1-99" else 3
			enemies.sort_custom(func(a: UnitInstance,b: UnitInstance) -> bool:
				if cid in [Duel.FIRE,"M1-99","M1-105"] and (a.current_dp <= damage) != (b.current_dp <= damage):
					return a.current_dp <= damage
				return a.current_ap > b.current_ap)
			if cid == Duel.FIRE and s.player_hp[1-p] <= 3: enemies.clear()
		if not enemies.is_empty(): selected = enemies[0]
		elif cid != Duel.FIRE: return {}
	var options := Duel.player_choices(s,p,c,selected)
	var selected_action := BattleAI.choose_resolution_option(p,options)
	if selected_action.is_empty(): return {}
	var label: String = selected_action.label
	if label.begins_with("自己") or label.begins_with("不发动"): return {}
	return selected_action

static func skill(s: GameState,p: int,u: UnitInstance,level: int) -> Dictionary:
	if not u or u.owner_id != p or u not in s.boards[p].face_up_units(): return {}
	var cid := key(u.card_data)
	if cid not in Duel.PILOTS and (cid not in SKILLS or (level == 0 and cid not in ["M1-01","M1-17"])): return {}
	if cid == "M2-66" and not s.boards[1-p].has_guard_units(): return {}
	if cid == "M1-47" and s.hand[p].size() >= 3: return {}
	var candidates := Duel.activation_options(s,u)
	var options := {}
	for label: String in candidates:
		if cid in Duel.PILOTS:
			var slot := "%s区%d"%["攻击" if u.current_zone == ATK else "防守",u.slot_index+1]
			if not label.begins_with("换装") or not label.ends_with(slot): continue
		match cid:
			"M1-17":
				if "对手受到" not in label: continue
			"M1-26":
				var self_label := "破坏己方%s%d · %s"%["攻" if u.current_zone == ATK else "防",u.slot_index+1,u.card_data.card_name]
				if "然后对敌方" not in label or label.begins_with(self_label): continue
			"M1-45","M1-46":
				var marker := label.get_slice(" · ",1)
				if marker.length() < 2 or not marker.substr(1,1).is_valid_int(): continue
				var i := int(marker.substr(1,1))-1
				if i < 0 or i > 2: continue
				var target: UnitInstance = (s.boards[p].defense_slots if marker.begins_with("防") else s.boards[p].attack_slots)[i]
				if not target or (cid == "M1-45" and target.current_dp <= 2): continue
			"M1-56":
				if u.card_data.card_name not in label: return {"label":label,"effect":candidates[label]}
			"M1-72":
				if "检索灵光戒卫" in label: return {"label":label,"effect":candidates[label]}
		options[label] = candidates[label]
	return BattleAI.choose_resolution_option(p,options)

static func _finish_targets(p: int,selection: Dictionary) -> Dictionary:
	for depth in EffectChain.MAX_ITEMS:
		if selection.is_empty() or not EffectChain.awaiting_targets(selection.effect): return selection
		selection = BattleAI.choose_resolution_option(p,EffectChain.additional_choices(selection.effect))
	return {}

static func _resolve(s: GameState,p: int,options: Dictionary) -> void:
	var depth := 0
	while not s.is_game_over and not options.is_empty() and depth < EffectChain.MAX_ITEMS:
		var action := BattleAI.choose_resolution_option(s.choice_player(options,p),options)
		if action.is_empty(): break
		options = Duel.resolve(action.effect)
		depth += 1

static func declare(s: GameState,p: int,c: CardData,choice: Dictionary,logs: Array[String],
		window: Callable,unit: UnitInstance = null) -> bool:
	var action := _finish_targets(p,choice)
	if action.is_empty() or not s.has_priority(p): return false
	var effect: Callable = action.effect
	var label: String = action.label
	if EffectChain.is_immediate_rule(effect): return false
	if not s.queue_chain_effect(p,c,"field" if unit else "hand",label,effect,false,unit): return false
	var name := EffectChain.public_name(c,label)
	var verb := "起动" if unit else "施放" if c.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] else "部署"
	logs.append(verb+" "+name+" · "+EffectChain.public_label(label))
	if window.is_valid():
		await window.call("响应 · "+name)
		return true
	s.pass_response_priority(1-p)
	if s.pass_response_priority(p):
		var item := s.pop_chain_effect()
		_resolve(s,p,Duel.resolve(item.effect))
		_resolve(s,p,Duel.complete_link_options(s))
		s.finish_chain_resolution()
		Duel.resolve_ai_leave_triggers(s,1-p)
	return true
