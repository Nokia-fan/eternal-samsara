extends RefCounted

## 209.3、303.5、304、405.2、821。物念皆拒指定连锁中尚未结算的对方起动式效果。
## 魔法区、结界与法力区分别记录具体来源，避免把同名的其他牌移回卡组顶。
const A := preload("res://core/M23Actions.gd")
const Field := preload("res://core/M23Field.gd")
const Marks := preload("res://core/FieldCounters.gd")
const Activation := preload("res://core/ActivatedEffect.gd")
const Stone := preload("res://core/StoneAction.gd")
const Runes := preload("res://core/PrintRunes.gd")

## 旧式直接结算的魔法命令没有自己的起动对象，只包裹它的执行。原本的起动命令保持不变。
class SlotCommand extends RefCounted:
	var item: Dictionary
	var command: Callable

	func execute(_keep: RefCounted) -> Variant:
		return command.call()

static func record_slot(s: GameState,p: int,slot: int,c: CardData,out: Dictionary) -> Dictionary:
	if out.is_empty() or not A.spell(c) or slot < 0 or slot >= s.boards[p].magic_slots.size(): return out
	var item := {"zone":"magic","card":c,"index":slot,"generation":s.boards[p].magic_generation[slot],
		"label":"魔法区%d · %s"%[slot+1,c.card_name]}
	for key: String in out:
		var action: Callable = out[key]
		var obj := action.get_object()
		if obj is Activation:
			obj.magic_entry = item
		elif obj is Runes.Activation:
			obj.set_meta("magic_entry",item)
		elif not EffectChain.is_immediate_rule(action) and not EffectChain.awaiting_targets(action):
			var wrapped := SlotCommand.new()
			wrapped.item = item
			wrapped.command = action
			out[key] = wrapped.execute.bind(wrapped)
	return out

static func _origin(s: GameState,q: int,link: Dictionary) -> Dictionary:
	if link.controller != q or not A.spell(link.card): return {}
	var action: Callable = link.effect
	var obj := action.get_object()
	if link.source_zone == "mana":
		if not obj is Stone: return {}
		var i := s.stone_index(q,obj.serial)
		if i < 0: return {}
		return {"kind":"stone","side":q,"serial":obj.serial,"card":link.card,
			"label":"法力石%d · %s"%[i+1,link.card.card_name]}
	if link.source_zone != "magic": return {}
	var item := {}
	if obj is Activation: item = obj.magic_entry
	elif obj is Runes.Activation: item = obj.get_meta("magic_entry",{})
	elif obj is SlotCommand: item = obj.item
	if item.is_empty(): return {}
	return {"kind":"magic","side":q,"item":item,"card":item.card,"label":item.label}

static func _target(s: GameState,p: int,c: CardData,e: Dictionary) -> bool:
	var q := 1-p
	if e.kind == "stone":
		var i := s.stone_index(q,e.serial)
		return i >= 0 and A.spell(s.stones[q][i]) and s.can_target_stone(q,e.serial,p)
	return A.magic_valid(s,p,c,q,e.item)

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if s.effect_chain.is_resolving: return {}
	var out := {}
	for link: Dictionary in s.effect_chain.items:
		var entry := _origin(s,1-p,link)
		if entry.is_empty() or not _target(s,p,c,entry): continue
		# 结界来源记录从起动方描述宿主。反制菜单要按响应方视角重新标明位置。
		var source := A.Magic.target_label(p,entry.side,entry.item) if entry.kind == "magic" else "对方"+str(entry.label)
		var title := "无效起动 · 连锁%d · %s"%[link.chain_index,source]
		out[title] = _counter.bind(s,p,c,link,entry)
	return preload("res://core/M23Spells.gd").cast_options(s,p,c,out)

static func _counter(s: GameState,p: int,c: CardData,link: Dictionary,entry: Dictionary) -> void:
	for i in s.effect_chain.items.size():
		if not is_same(link,s.effect_chain.items[i]): continue
		var present := Marks.present(s,entry)
		if present and not _target(s,p,c,entry): return
		# 起动次数仍视为用过。来源离场不会让已有连锁项消失，也不能移动该格新进场的牌。
		s.effect_chain.items.remove_at(i)
		if present: _top(s,p,entry)
		if not s.player_immune_to(1-p,p): s.used["no_hand:%d"%(1-p)] = true
		return

static func _top(s: GameState,p: int,entry: Dictionary) -> void:
	var q := 1-p
	if entry.kind == "stone":
		if not Field.stone_can_move(s,p,q,entry.serial): return
		var i := s.stone_index(q,entry.serial)
		var output := s.deck[s.stone_owner(q,i)]
		var n := output.size()
		if s.move_stone_out(q,i,"deck") and output.size() > n: output.push_front(output.pop_back())
		return
	var item: Dictionary = entry.item
	if not A.Magic.can_move(s,q,item,p): return
	if item.card.is_extra_deck: A.Magic.banish(s,q,item)
	elif A.Magic._detach(s,q,item): s.deck[q].push_front(item.card)
