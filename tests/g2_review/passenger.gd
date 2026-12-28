extends "res://tests/g2_review/basis.gd"
## 白皮书 802、803、842。乘员单独起动，宣言公开的来源是该战魂本身。

func _init() -> void:
	CardDatabase.initialize()
	_simple()
	_multistep()
	print("G2_PASSENGER_OK")
	quit()

func _simple() -> void:
	var s := state()
	var carrier := unit(s,0,"G2-50")
	var t := unit(s,1,"G2-60")
	s.mana_zone[0] = [EARTH,EARTH]
	assert(Groups.attach(s,carrier,card("G2-95")))
	var rider := Groups.passenger(carrier,0)
	activate(s,carrier,"乘员1 · 斯罗·十字骷髅")
	assert(s.effect_chain.has_pending(rider.card_data,"",0,"field",rider))
	assert(not s.effect_chain.has_pending(carrier.card_data,"",0,"field",carrier))
	resolve_top(s)
	assert(rider.current_ap == 14 and rider.current_dp == 14 and t.current_dp == 7)
	activate(s,carrier,"无限冒险号 · 移出")
	assert(s.effect_chain.items[0].source_unit == carrier and s.effect_chain.items[0].card == carrier.card_data)
	resolve_top(s)
	assert(s.removed[0].size() == 2 and rider.card_data in s.removed[0])
	assert(s.removed[0].any(func(c: CardData) -> bool: return c.id == carrier.card_data.id))
	print("G2-95、50 PASS 乘员与载具来源分别入链，起动与各自次数独立")

func _multistep() -> void:
	var s := state()
	var carrier := unit(s,0,"G2-50")
	assert(Groups.attach(s,carrier,card("G2-81")))
	var rider := Groups.passenger(carrier,0)
	s.graveyard[0] = [card("G2-82"),card("G2-84"),card("G2-86"),card("G2-84")]
	var choices := PrintDuel.activation_options(s,carrier)
	for i in 3:
		var title := labels(choices,"甲系回底")[0]
		var action: Callable = choices[title]
		assert(EffectChain.awaiting_targets(action))
		assert(not s.queue_chain_effect(0,carrier.card_data,"field",title,action,false,carrier))
		choices = EffectChain.additional_choices(action)
	assert(choices.size() == 1 and s.effect_chain.items.is_empty())
	var last: String = choices.keys()[0]
	assert(s.queue_chain_effect(0,carrier.card_data,"field",last,choices[last],false,carrier))
	assert(s.effect_chain.items[0].source_unit == rider and s.effect_chain.items[0].card == rider.card_data)
	resolve_top(s)
	assert(rider.current_ap == 8 and rider.current_dp == 8 and s.graveyard[0].is_empty())
	print("G2-81 PASS 四步指定不会提前入链，最末步仍用乘员作来源")
