extends RefCounted

## 从外部试次表搭局。所有变化仅通过游戏的命令、响应、放置、战斗和阶段推进。
## 与实机共用布置和点击意图，预期为逐号手写的牌区、战斗值、资格与事件检查。
const F := preload("res://tests/g1_review/fixture.gd")
const Response := preload("res://core/PrintResponse.gd")
const Shift := preload("res://core/PrintShift.gd")
const Damage := preload("res://core/DamageResolver.gd")
const Magic := preload("res://core/FieldMagic.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const BASE := "res://tests/m23_review/"

var s: GameState
var code := ""
var trial := ""
var details := ""
var preferences := PackedStringArray()
var trace: Array[Dictionary] = []
var issues: Array[String] = []
var checks: Array[Dictionary] = []
var attempts: Array[bool] = []
var all_options: Array[String] = []
var choices: Array[String] = []
var deployed := []
var deaths := []
var players := []
var actors: Array[String] = []
var link_x: Array[String] = []
var link_cost: Array[String] = []
var labels := []
var original: Dictionary = {}

static func rows(file: String) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	var f := FileAccess.open(BASE+file+".psv",FileAccess.READ)
	assert(f != null,file)
	var n := f.get_line().split("|").size()
	while not f.eof_reached():
		var line := f.get_line()
		if line.is_empty() or line.begins_with("#"): continue
		var row := line.split("|")
		assert(n == row.size() and n == 6,line)
		out.append(row)
	return out

static func setup(card_id: String,layout: String) -> GameState:
	var body := PackedStringArray()
	var extras := PackedStringArray()
	for part: String in layout.replace("*",card_id).split(" ",false):
		if part.get_slice("=",0).to_lower() in ["r","b","v","p","z","j","w","k","month","counter","bonus","mark","stripped"]: extras.append(part)
		else: body.append(part)
	var state := F.scene(card_id," ".join(body))
	for extra: String in extras:
		var key := extra.get_slice("=",0)
		var value := extra.get_slice("=",1)
		var p := owner(key)
		match key.to_lower():
			"r": state.removed[p] = F.cards(value)
			"b": state.boards[p].deploy_formation(F.data(value))
			"v": state.active_player_id = int(value)
			"stripped":
				var u := at(state,value)
				if u and u.has_method("lose_traits_for_turn"): u.call("lose_traits_for_turn")
			"counter":
				var pool: Variant = state.boards[p].get("magic_counters")
				if pool != null: pool[0] = int(value)
			"mark":
				var u := at(state,value.get_slice(":",0))
				if u and u.has_method("add_named_counter"):
					if value.count(":") == 1: u.call("add_named_counter",value.get_slice(":",1))
					else: u.call("adjust_counters",int(value.get_slice(":",1)),int(value.get_slice(":",2)))
			"bonus":
				var u := at(state,value.get_slice(":",0))
				var ap := int(value.get_slice(":",1))
				var dp := int(value.get_slice(":",2))
				u.current_ap += ap
				u.max_dp += dp
				u.current_dp += dp
			"month":
				if state.get("calendar_month") != null: state.set("calendar_month",int(value))
			"p": state.current_turn = int(value)
			"z":
				var u := at(state,value.get_slice(":",0))
				u.current_dp = int(value.get_slice(":",1))
			"j":
				var u := at(state,value.get_slice(":",0))
				PrintDuel.attach_arm(u,F.data(value.get_slice(":",1)))
			"w":
				var u := at(state,value.get_slice(":",0))
				for card: CardData in F.cards(value.get_slice(":",1)): u.mounted_spirits.append(card)
			"k":
				var u := at(state,value.get_slice(":",0))
				for card: CardData in F.cards(value.get_slice(":",1)): u.attached_enchantments.append({"card":card,"owner_id":p})
	if ResourceLoader.exists("res://core/VehicleGroups.gd"):
		var groups: GDScript = load("res://core/VehicleGroups.gd")
		groups.refresh(state)
	elif state.has_method("refresh_print_effects"): state.call("refresh_print_effects")
	return state

static func owner(name: String) -> int:
	return 0 if name.left(1) == name.left(1).to_lower() else 1

static func zone(name: String) -> Enums.ZoneType:
	return ATK if name.left(1).to_lower()=="a" else DEF

static func index(name: String) -> int:
	return int(name.substr(1))-1

static func at(state: GameState,name: String) -> UnitInstance:
	var board := state.boards[owner(name)]
	return (board.attack_slots if zone(name) == ATK else board.defense_slots)[index(name)]

func begin(row: PackedStringArray) -> void:
	trial = row[0]
	code = trial.get_slice(".",0)
	details = row[5]
	preferences = row[3].split(">",false)
	seed(1138+trial.hash())
	s = setup(code,row[1])
	original = F.state(s)

func select(options: Dictionary,kind: String,p: int) -> String:
	if options.is_empty(): return ""
	if s.has_method("choice_player"): p = int(s.call("choice_player",options,p))
	actors.append(str(p))
	var preferred := preferences[0] if not preferences.is_empty() else "?"
	if not preferences.is_empty(): preferences.remove_at(0)
	var label := ""
	for option: String in options:
		all_options.append(option)
		if label.is_empty() and (preferred == "?" or preferred.replace("_"," ") in option): label = option
	trace.append({"actor":p,"kind":kind,"options":options.keys(),"want":preferred,"got":label})
	if label.is_empty():
		issues.append("缺选项 "+preferred+" · 已见 "+" / ".join(options.keys()).left(110))
		return ""
	choices.append(label)
	return label

func follow(options: Dictionary,kind: String,p: int) -> void:
	for step in 64:
		if s.is_game_over or options.is_empty(): return
		var label := select(options,kind,p)
		if label.is_empty(): return
		options = PrintDuel.resolve(options[label])
	issues.append("连续64次选择未结束")

func drain() -> void:
	for _i in 96:
		if s.is_game_over: return
		if not s.pending_leave_triggers.is_empty():
			var event: Dictionary = s.pending_leave_triggers[0]
			var menu := PrintDuel.leave_trigger_options(s)
			if menu.is_empty():
				# 与 DuelArena 的空菜单处理一致，无可执行选项即关闭。
				if not s.pending_leave_triggers.is_empty() and is_same(event,s.pending_leave_triggers[0]): s.pending_leave_triggers.pop_front()
				continue
			players.append(str(event.owner_id))
			labels.append(event.card.id)
			follow(menu,"触发",event.owner_id)
			if not issues.is_empty(): return
			continue
		if not s.pending_unit_damage_triggers.is_empty() or not s.pending_damage_prevention_triggers.is_empty():
			var damage := PrintDuel.damage_trigger_options(s,0)
			if not damage.is_empty():
				follow(damage,"伤害",0)
				continue
		return
	issues.append("事件未排空")

func queue(menu: Dictionary,p: int,c: CardData,source: String,u: UnitInstance = null) -> bool:
	for _i in 64:
		if menu.is_empty(): return false
		var label := select(menu,"宣言",p)
		if label.is_empty(): return false
		var effect: Callable = menu[label]
		var more := EffectChain.additional_choices(effect)
		if not more.is_empty():
			menu = more
			continue
		var success := s.queue_chain_effect(p,c,source,label,effect,false,u)
		if success and not s.effect_chain.items.is_empty():
			var item: Dictionary = s.effect_chain.items.back()
			link_x.append(str(item.get("x",-1)))
			link_cost.append(str(item.get("total_cost",-1)))
		return success
	return false

func resolve_chain() -> void:
	if not s.effect_chain.is_open or s.effect_chain.items.is_empty(): return
	for _i in 2:
		if s.effect_chain.is_resolving: break
		s.pass_response_priority(s.response_player)
	if not s.effect_chain.is_resolving:
		issues.append("连锁在双方让过后未结算")
		return
	while not s.effect_chain.items.is_empty() and not s.is_game_over:
		var item := s.pop_chain_effect()
		follow(PrintDuel.resolve(item.effect),"结算",item.controller)
		drain()
		follow(PrintDuel.complete_link_options(s),"使用后",item.controller)
		drain()
	s.finish_chain_resolution()

func deploy(name: String) -> bool:
	var p := owner(name)
	if s.hand[p].is_empty(): return false
	var c: CardData = s.hand[p][0]
	var z := zone(name)
	var i := index(name)
	if ActionValidator.can_play_card(s,p,c,z,i) != Enums.ActionResult.SUCCESS: return false
	return s.queue_chain_effect(p,c,"hand","部署",Response._deploy.bind(s,p,c,z,i))

func command(text: String) -> bool:
	var op := text.get_slice(".",0)
	var source := text.get_slice(".",1)
	var p := owner(source)
	match op:
		"deploy": return deploy(source)
		"stone":
			if s.hand[p].is_empty(): return false
			var c: CardData = s.hand[p][0]
			var action := s.mana_placement(p,c)
			return action.is_valid() and s.queue_chain_effect(p,c,"hand_stone","法力石",action)
		"set":
			if s.deck[p].is_empty(): return false
			PrintDuel._stone(s,p,s.deck[p][0])
			return true
		"discard":
			var pile := s.hand[p] if source.to_lower() == "h" else s.deck[p]
			return not pile.is_empty() and s.discard_card(p,pile[0],"hand" if source.to_lower() == "h" else "deck")
		"banish":
			var pile := s.hand[p] if source.to_lower() == "h" else s.graveyard[p] if source.to_lower() == "g" else s.deck[p]
			return not pile.is_empty() and s.move_card_to_removed(p,pile[0],{"h":"hand","g":"graveyard","t":"deck"}[source.to_lower()],0)
		"breakstone":
			if s.stones[p].is_empty(): return false
			return preload("res://core/PrintStones.gd")._destroy(s,p,s.stone_id(p,index(source)))
		"breakmagic":
			var list := Magic.entries(s,p,false)
			return not list.is_empty() and Magic.destroy(s,p,list[0])
		"form":
			if s.extra_deck[p].is_empty(): return false
			var c: CardData = s.extra_deck[p][0]
			if s.response_player == p:
				for action: Dictionary in Response.activated_effect_options(s,p):
					if action.card == c and action.source == "extra" and not action.get("immediate",false):
						return queue(action.options,p,c,"extra")
				return false
			return queue(PrintDuel.zone_activation_options(s,p,c,"extra"),p,c,"extra")
		"magic":
			var c: CardData = s.boards[p].magic_slots[index(source)]
			if not c: return false
			var menu := preload("res://core/CardEffectRuntime.gd").magic_activation_options(s,p,index(source),c)
			return queue(menu,p,c,"magic")
		"sskill":
			var i := index(source)
			if i < 0 or i >= s.stones[p].size(): return false
			return queue(PrintDuel.stone_options(s,p,i),p,s.stones[p][i],"mana")
		"release":
			var host := at(s,source)
			var dest := text.get_slice(".",3)
			PrintDuel._unmount_spirit(s,host,int(text.get_slice(".",2))-1,zone(dest),index(dest))
			return at(s,dest) != null
		"invoke":
			var c := s.boards[p].formation_slot
			return c != null and queue(PrintDuel.zone_activation_options(s,p,c,"field"),p,c,"field")
		"reply":
			if s.hand[p].is_empty(): return false
			var c: CardData = s.hand[p][0]
			return queue(Response.options(s,p).get(c,{}),p,c,"hand")
		"place":
			var c := F.data(text.get_slice(".",2) if text.get_slice_count(".")>2 else code)
			var menu := PrintDuel.placement_options(s,p,c,s.graveyard[p])
			var label := PrintDuel.placement_label(c,zone(source),index(source))
			if not menu.has(label): return false
			follow(PrintDuel.resolve(menu[label]),"放置",p)
			return true
		"cast":
			if s.hand[p].is_empty(): return false
			var c: CardData = s.hand[p][0]
			return queue(PrintDuel.player_choices(s,p,c,null),p,c,"hand")
		"hand":
			if s.hand[p].is_empty(): return false
			var c: CardData = s.hand[p][0]
			var menu := PrintDuel.zone_activation_options(s,p,c,"hand")
			if menu.is_empty(): return false
			follow(menu,"手牌规则",p)
			return true
		"skill":
			var u := at(s,source)
			return u != null and queue(PrintDuel.activation_options(s,u),p,u.card_data,"field",u)
		"move":
			var destination := text.get_slice(".",2)
			return s.move_voluntarily(p,at(s,source),zone(destination),index(destination))
		"silence":
			var u := at(s,source)
			if not u: return false
			u.suppress_effects_this_turn()
			if s.has_method("refresh_print_effects"): s.call("refresh_print_effects")
			return true
		"kill": return s.leave_field(at(s,source),s.graveyard[p],null,false,true)
		"back": return s.leave_field(at(s,source),s.hand[p])
		"out": return s.leave_field(at(s,source),s.removed[p])
		"bottom": return s.leave_field(at(s,source),s.deck[p])
		"peak": return s.leave_field(at(s,source),s.deck[p],null,true)
		"injure":
			s.apply_damage_to_player(p,int(text.get_slice(".",2)))
			return true
		"combat_hit","force_hit":
			var victim := at(s,source)
			var actor := at(s,text.get_slice(".",3))
			if not victim or not actor: return false
			var result := Damage.hit(s,victim,int(text.get_slice(".",2)),actor,op=="combat_hit",true,op=="force_hit")
			if Damage.apply_hit(s,victim,result,actor): s.leave_field(victim,s.graveyard[p],actor,false,true)
			return true
		"preview_hit":
			var victim := at(s,source)
			if not victim: return false
			var result := Damage.hit(s,victim,int(text.get_slice(".",2)))
			return result.amount == int(text.get_slice(".",3))
		"hit":
			var u := at(s,source)
			if not u: return false
			if Damage.deal(s,u,int(text.get_slice(".",2))): s.leave_field(u,s.graveyard[p],null,false,true)
			return true
		"ability_hit":
			var u := at(s,source)
			if not u: return false
			var from := at(s,text.get_slice(".",3))
			if Damage.deal(s,u,int(text.get_slice(".",2)),from): s.leave_field(u,s.graveyard[p],from,false,true)
			return true
		"engage","battle":
			var u := at(s,source)
			var to := text.get_slice(".",2)
			if not u: return false
			var target := Enums.TargetType.PLAYER if to == "" else Enums.TargetType.DEFENSE_ZONE if zone(to)==DEF else Enums.TargetType.ATTACK_ZONE
			return CombatResolver.resolve_combat(s,u,target,0 if to == "" else index(to),null,true,op=="engage").success
		"yield":
			if not s.effect_chain.is_open or s.response_player != p: return false
			s.pass_response_priority(p)
			return true
		"resume":
			if s.pending_combat.is_empty(): return false
			for _i in 2:
				if not s.effect_chain.is_open: break
				s.pass_response_priority(s.response_player)
			return CombatResolver.resume_combat(s).success
		"ai":
			var move := BattleAI.choose_attack(s,s.active_player_id,int(source))
			if move.is_empty(): return false
			var logs: Array[String] = []
			return BattleAI.execute_attack(s,move,logs).success
		"end":
			s.next_turn()
			for _i in 2:
				if s.current_phase != Enums.Phase.END: break
				s.pass_response_priority(s.response_player)
			drain()
			if s.current_phase == Enums.Phase.END_EFFECTS: s.complete_end_effects()
			return true
		"draw":
			s.start_turn()
			for _step in 20:
				if s.is_game_over or s.pending_turn_start.is_empty(): break
				var event: Dictionary = s.pending_turn_start[0]
				var menu := s.turn_start_options()
				if menu.is_empty(): return false
				follow(menu,"回合开始",int(event.get("owner_id",s.active_player_id)))
				if not issues.is_empty(): return false
				s.complete_start_effect(event)
				drain()
				s.refresh_start_effects()
			for _step in 4:
				if s.current_phase != Enums.Phase.TURN_START or s.is_game_over: break
				s.pass_response_priority(s.response_player)
			return s.is_game_over or s.current_phase == Enums.Phase.ACTION
		"shift":
			if s.hand[p].is_empty(): return false
			var menu := Shift.choices(s,p,s.hand[p][0])
			follow(menu,"变幻",p)
			return not menu.is_empty()
	issues.append("未知命令 "+text)
	return false

func play(sequence: String) -> void:
	for step: String in sequence.split(" ",false):
		for text: String in step.split("+",false):
			attempts.append(command(text))
		resolve_chain()
		drain()
		if not issues.is_empty() or s.is_game_over: break
	if not preferences.is_empty(): issues.append("尚未执行选择 "+">".join(preferences))

func board_value(token: String) -> String:
	var name := token.get_slice(".",0)
	var part := token.get_slice(".",1) if "." in token else ""
	var p := owner(name)
	var board := s.boards[p]
	var values: Array = []
	match name:
		"ok":
			var result := ""
			for ok in attempts: result += "1" if ok else "0"
			return result
		"over": return str(s.winner_id) if s.is_game_over else "-"
		"phase": return str(Enums.Phase.find_key(s.current_phase))
		"active": return str(s.active_player_id)
		"required":
			var move: Dictionary = s.call("required_attack") if s.has_method("required_attack") else {}
			if move.is_empty(): return "-"
			return move.unit.card_data.id
		"count": return str(choices.size())
		"owner": return ",".join(players)
		"actors": return ",".join(actors)
		"x": return ",".join(link_x)
		"paid": return ",".join(link_cost)
		"events": return ",".join(labels)
		"queue": return str(s.effect_chain.items.size()+s.pending_leave_triggers.size())
		"tally": return str(s.current_turn)
	match name.to_lower():
		"l": return str(s.player_hp[p])
		"h": values = s.hand[p]
		"g": values = s.graveyard[p]
		"t": values = s.deck[p]
		"r": values = s.removed[p]
		"s": values = s.stones[p]
		"mana":
			var colors := ""
			for color: int in s.mana_zone[p]: colors += str(color)
			return colors if colors else "-"
		"m": values = board.magic_slots
		"marks":
			var marks: Variant = board.get("magic_counters")
			return str(marks.get(int(part)-1,0)) if marks != null else "0"
		"crystals":
			var stored: Array = []
			match part.left(1):
				"m":
					if board.get("magic_marks") != null: stored = board.get("magic_marks").get(index(part),[])
				"s":
					if s.get("stone_marks") != null: stored = s.get("stone_marks").get(s.stone_id(p,index(part)),[])
				"b":
					if board.get("formation_marks") != null: stored = board.get("formation_marks")
				"j","k":
					var u := at(s,("a" if p == 0 else "A")+part.substr(1))
					if not u: return "-"
					var attachments := u.attached_arms if part.begins_with("j") else u.attached_enchantments
					if not attachments.is_empty(): stored = attachments[0].get("marks",[])
			var n := 0
			for mark: Dictionary in stored:
				if mark.name == "水晶": n += 1
			return str(n)
		"b": return board.formation_slot.id if board.formation_slot else "-"
		"e": values = s.extra_deck[p]
		"used": return str(int(s.spirit_used(p)))
		"nohand": return str(int(s.used.has("no_hand:%d"%p)))
		"instant": return str(int(not s.hand[p].is_empty() and s.has_instant(p,s.hand[p][0])))
		"protected":
			if not ResourceLoader.exists("res://core/M23Field.gd"): return "-"
			var field: GDScript = load("res://core/M23Field.gd")
			if part == "b": return str(int(not field.formation_can_move(s,1-p,p)))
			if part.begins_with("s"): return str(int(not field.stone_can_move(s,1-p,p,s.stone_id(p,index(part)))))
			var items := Magic.entries(s,p,false)
			if index(part) >= items.size(): return "-"
			var dynamic_magic: GDScript = Magic
			return str(int(not dynamic_magic.can_move(s,p,items[index(part)],1-p)))
		_:
			var u := at(s,name)
			if not u: return "-"
			match part:
				"": return u.card_data.id
				"ap": return str(u.current_ap)
				"dp": return str(u.current_dp)
				"max": return str(u.max_dp)
				"control": return str(u.owner_id)
				"original": return str(u.call("true_owner") if u.has_method("true_owner") else u.owner_id)
				"power": return "%d/%d"%[u.current_ap,u.current_dp]
				"magic": return str(int(u.allows_effect(1-p,F.data("10"))))
				"m2": return str(int(board.immune_to_opponent_magic_effects(u,F.data("10"))))
				"m3": return str(int(board.immune_to_opponent_magic_effects(u,F.data("18"))))
				"m4": return str(int(board.immune_to_opponent_magic_effects(u,F.data("M2-96"))))
				"rider":
					var saved: Variant = u.get("mounted_units")
					if saved == null or saved.is_empty(): return "-"
					return str(int(saved[0].immune_to_opponent_battle_spirit_effects()))
				"spirit": return str(int(u.allows_effect(1-p,F.data("13"))))
				"ally": return str(int(u.allows_effect(p,F.data("13"))))
				"arm": values = u.attached_arms
				"mount": values = u.mounted_spirits
				"enchant": values = u.attached_enchantments
				"def": return str(int(u.can_defend()))
				"guard_count":
					if not ResourceLoader.exists("res://core/VehicleGroups.gd"): return "-"
					var groups: GDScript = load("res://core/VehicleGroups.gd")
					return str(groups.own_defenses(u))
				"attack": return str(int(u.can_attack()))
				"resist": return str(u.temporary_magic_resist)
				"stopped": return str(int(u.get("no_attack_this_turn") == true))
				"enemy_move": return str(int(not s.blocks_effect_move(u,1-p)))
				"ally_move": return str(int(not s.blocks_effect_move(u,p)))
				"silent": return str(int(u.effects_suppressed_this_turn))
				"counters": return str(u.call("counter_list").size()) if u.has_method("counter_list") else "-"
				"has": return str(int(u.has_method("has_skill") and u.call("has_skill",token.get_slice(".",2))))
				"shield": return str(board.call("shield_value_for",u)) if board.has_method("shield_value_for") else "-"
				"trait": return str(int(token.get_slice(".",2) in u.card_data.subtypes))
				"element": return str(u.card_data.primary_element)
				"stealth": return str(int(u.has_stealth))
				"stats_lost": return str(int(u.get("stats_suppressed_this_turn") == true))
				"attacks": return str(u.attacks_performed_this_turn)
				"first": return str(int(u.strikes_first()))
				"cost": return str(u.call("field_total_cost") if u.has_method("field_total_cost") else u.card_data.total_cost)
				"advance": return str(int(ActionValidator.has_advance(s,u)))
				"pierce": return str(int(preload("res://core/FantasyDamage.gd").has_piercing(s,u)))
				"flies": return str(int(u.call("flies") if u.has_method("flies") else u.card_data.has_flying))
				"defend": return str(int(preload("res://core/FantasyDamage.gd").can_defend(s,u)))
				"limit": return str(u.get_max_attacks_per_turn())
				"field":
					var from := at(s,token.get_slice(".",2))
					return str(int(u.allows_effect(from.owner_id,from.card_data)))
				"face":
					var prediction := CombatResolver.preview_attack(s,u,Enums.TargetType.PLAYER,0)
					return str(int(prediction.get("damage_dealt",-1)))
				"counter","forecast":
					var target := token.get_slice(".",2)
					var kind := Enums.TargetType.DEFENSE_ZONE if zone(target)==DEF else Enums.TargetType.ATTACK_ZONE
					var prediction := CombatResolver.preview_attack(s,u,kind,index(target))
					return str(int(prediction.get("counter_damage_to_attacker" if part == "counter" else "damage_to_defender",-1)))
				"overflow":
					var target := token.get_slice(".",2)
					var prediction := CombatResolver.preview_attack(s,u,Enums.TargetType.DEFENSE_ZONE,index(target))
					return str(int(prediction.get("piercing_damage_dealt",-1)))
				"passenger_first": return str(int(preload("res://core/FantasyDamage.gd").strikes_first(s,u)))
				_: return "未知检查 "+part
	var ids := F.ids(values)
	if part == "n": return str(ids.size())
	if part == "sort": ids.sort()
	if part == "top": return ids[0] if not ids.is_empty() else "-"
	if part == "last": return ids.back() if not ids.is_empty() else "-"
	return ",".join(ids) if not ids.is_empty() else "-"

func verify(expected: String) -> void:
	for check: String in expected.replace("*",code).split(" ",false):
		var key := check.get_slice("=",0)
		var wanted := check.substr(key.length()+1)
		var got := ""
		if key.get_slice(".",0) in ["has","absent"]:
			var needle := wanted.replace("_"," ")
			var found := false
			var layer := int(key.get_slice(".",1)) if "." in key else 0
			var seen: Array = all_options if layer == 0 else trace[layer-1].options if layer <= trace.size() else []
			for option in seen:
				if needle in option: found = true
			got = wanted if layer <= trace.size() and found == key.begins_with("has") else "未满足"
		else:
			got = board_value(key)
		checks.append({"test":key,"want":wanted,"got":got,"ok":wanted==got})
		if wanted != got: issues.append("%s 要 %s 实 %s"%[key,wanted,got])

func run(row: PackedStringArray) -> Dictionary:
	begin(row)
	play(row[2])
	verify(row[4])
	return {"id":trial,"reason":details,"setup":row[1],"actions":row[2],"plan":row[3],"expected":row[4],
		"before":original,"after":F.state(s),"trace":trace,"checks":checks,"issues":issues,"ok":issues.is_empty()}
