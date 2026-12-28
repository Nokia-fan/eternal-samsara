extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const LIGHT := Enums.Element.LIGHT

func _initialize() -> void:
	CardDatabase.initialize()
	for p in 2: _check(p)
	print("PASS 邪道骑士 · 双席、魔法进场、门槛、己方和敌方魔法、魔法抗性")
	quit()

func _pick(options: Dictionary,label: String) -> Dictionary:
	for key: String in options:
		if label in key: return PrintDuel.resolve(options[key])
	assert(false,str(options.keys()))
	return {}

func _check(p: int) -> void:
	var q := 1-p
	var s := GameState.new()
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = q
	s.print_mode = true
	var knight := CardDatabase.get_card("M11-44")
	var magic := CardDatabase.get_card("M5-89")
	var resistant := magic.duplicate() as CardData
	resistant.magic_resist = 2
	s.hand[p] = [knight]
	s.mana_zone[p] = [LIGHT,LIGHT,LIGHT]
	assert(s.boards[q].add_magic(resistant))
	assert(s.pending_leave_triggers.is_empty())
	s.mana_zone[p].append(LIGHT)
	assert(s.boards[p].add_magic(magic))
	assert(s.pending_leave_triggers.is_empty())
	assert(s.boards[q].add_magic(magic))
	_pick(PrintDuel.leave_trigger_options(s),"攻击区1")
	assert(s.boards[p].attack_slots[0].card_data == knight and not s.spirit_used(p))
	var destroy := PrintDuel.leave_trigger_options(s)
	assert(destroy.size() == 3,str(destroy.keys()))
	destroy = _pick(destroy,"对方魔法区2")
	assert(s.boards[q].magic_count() == 2 and destroy.size() == 2)
	_pick(destroy,"我方魔法区1")
	assert(s.graveyard[p] == [magic] and s.graveyard[q] == [magic])
	assert(s.boards[q].magic_slots[0] == resistant)
