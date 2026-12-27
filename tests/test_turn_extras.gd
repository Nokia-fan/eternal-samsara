extends "res://tools/audit_priority_rules.gd"

## 除正反回合入口外，实际声明、让过两次、结算并核对区域变化。
const TimedMagic := preload("res://core/PrintTimedMagic.gd")
const Runtime := preload("res://core/CardEffectRuntime.gd")

func run() -> void:
	CardDatabase.initialize()
	seed(8629)
	for p in 2:
		magic_actions(p)
	print("补充回合结算通过")
	quit()

func fire(s: GameState,p: int,card: CardData,zone: String,opts: Dictionary,u: UnitInstance = null,select: String = "") -> Dictionary:
	assert(not opts.is_empty(),card.id)
	var label: String = opts.keys()[0]
	if select:
		for text: String in opts:
			if select in text: label = text
		assert(select in label,select)
	assert(s.queue_chain_effect(p,card,zone,label,opts[label],s.response_player >= 0,u),card.id)
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var link := s.pop_chain_effect()
	return PrintDuel.resolve(link.effect)

func finish(s: GameState) -> void:
	s.complete_chain_card()
	assert(s.effect_chain.items.is_empty())
	s.finish_chain_resolution()

func magic_actions(p: int) -> void:
	for id: String in TimedMagic.ORBS + ["KS-99"]:
		var s := state(p)
		s.hand[p] = [c(id)]
		assert(queue(s,p,id,play(s,p,id)),id)
		settle(s)
		assert(s.boards[p].magic_slots[0] == c(id),id)
		s.deck[p] = [c("M1-04"),c("M1-08")]
		var opts := Runtime.magic_activation_options(s,p,0,c(id))
		var follow := fire(s,p,c(id),"magic",opts)
		if id == "KS-99":
			assert(s.used.has("silence%d" % (1-p)) and not s.used.has("silence%d" % p))
		else:
			assert(follow.size() == 2 and s.deck[p].front() == c("M1-04"))
			assert("炎马斥候" not in EffectChain.public_label(follow.keys()[0]))
			PrintDuel.resolve(follow.values()[p])
			assert(s.deck[p][p] == c("M1-04"))
		finish(s)
		assert(Runtime.magic_activation_options(s,p,0,c(id)).is_empty())
