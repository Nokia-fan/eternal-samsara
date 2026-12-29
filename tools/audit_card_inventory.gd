extends "res://tools/audit_priority_rules.gd"

## 在运行时实际读取卡表。专用脚本经常覆盖编译规则，空规则不等于没有实现。
const TYPES := ["战魂","载具","魔法","持续魔法","阵型","法力石"]
const POSITIONS := ["场上","场上","手牌","魔法区","阵型区","法力区"]

func run() -> void:
	CardDatabase.initialize()
	var cards := CardDatabase.get_all_playable_cards()
	var total := 0
	var probes := 0
	for card: CardData in cards:
		var rules: Array[String] = []
		for rule: Variant in CardEffectRuntime.get_rules(card):
			if rule is Dictionary and rule.get("ops") is Array and not rule.ops.is_empty():
				rules.append(str(rule.get("trigger","")))
		var marks: Array[String] = []
		var flags := {"瞬间":card.is_instant,"先攻":card.first_strike,"防守":card.has_defense,
			"突袭":card.has_piercing,"飞翔":card.has_flying,"闪现":card.has_flash,
			"护盾":card.shield_value > 0,"魔法抗性":card.magic_resist > 0,
			"埋伏":card.has_ambush,"结界":card.is_enchant,"军团":card.army_limit > 0,
			"回合唯一":card.is_round_unique,"场上唯一":card.is_unique_on_field,
			"卡组唯一":card.is_deck_unique,"额外构筑":card.is_extra_deck,
			"变幻":not card.transfiguration_name.is_empty(),"灵魂武装":card.has_soul_arm,
			"免疫对方效果":card.immune_to_opponent_effects}
		for label: String in flags:
			if flags[label]: marks.append(label)
		var raw := card.effect_text.strip_edges()
		var tests := {}
		if "起动" in raw or "启动" in raw:
			var positions: Array[String] = [POSITIONS[card.card_type]]
			for origin: String in ["手牌","墓地","额外卡组","移出游戏区"]:
				if origin in raw and origin not in positions: positions.append(origin)
			if "灵石" in raw and "法力区" not in positions: positions.append("法力区")
			for origin: String in positions:
				for opponent in [false,true]:
					var label := origin + ("/对方" if opponent else "/我方")
					tests[label] = [probe(card,origin,0,opponent),probe(card,origin,1,opponent)]
					probes += 2
		print("EW_CARD ",JSON.stringify({"id":card.id,"name":card.card_name,
			"base":CardDatabase.canonical_id(card),"series":card.series_code,"type":TYPES[card.card_type],
			"ap":card.attack_power,"dp":card.defense_power,"traits":card.subtypes,
			"text":raw,"flags":marks,"rules":rules,"probes":tests}))
		total += 1
	print("EW_END ",JSON.stringify({"cards":total,"probes":probes}))
	quit(0 if total == cards.size() and total > 0 else 1)

## 同局面交换座位。只看该卡从指定区域提供的动作，侧重发现两侧差异。
## -1 表示局面未搭成，0 表示该局面没有入口，正数表示可选项数。
func probe(card: CardData,origin: String,p: int,opponent: bool) -> int:
	seed(9467)
	var active := 1-p if opponent else p
	var s := state(active)
	s.current_turn = 8
	unit(s,p,"M1-04" if card.id != "M1-04" else "M1-08",1)
	unit(s,1-p,"M1-04")
	unit(s,1-p,"M1-65",0,DEF)
	for side in 2:
		for id: String in ["M1-65","M1-04","M1-08"]:
			if id != card.id:
				s.hand[side].append(c(id))
				s.graveyard[side].append(c(id))
	var source := ""
	match origin:
		"场上":
			source = "field"
			var u := UnitInstance.new(card,p,0,ATK)
			if not s.boards[p].place_unit(u,ATK,0) or u not in s.boards[p].face_up_units(): return -1
		"魔法区":
			source = "magic"
			if not s.boards[p].add_magic(card): return -1
		"阵型区":
			source = "formation"
			s.boards[p].deploy_formation(card)
			if s.boards[p].formation_slot != card: return -1
		"法力区":
			source = "mana"
			s.add_stone(p,card)
		"手牌":
			source = "hand"
			s.hand[p].append(card)
		"墓地":
			source = "graveyard"
			s.graveyard[p].append(card)
		"额外卡组":
			source = "extra"
			s.extra_deck[p].append(card)
		"移出游戏区":
			source = "removed"
			s.removed[p].append(card)
	if opponent and not s.begin_priority_window(p): return -1
	var count := 0
	for row: Dictionary in Responses.activated_effect_options(s,p,not opponent):
		if row.card == card and row.source == source:
			count += row.options.size()
	return count
