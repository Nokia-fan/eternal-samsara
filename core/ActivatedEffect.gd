extends RefCounted

## 209.3、305.8。每次宣言只占用对应来源及效果的一次额度。
## 入链前验证，入链成功后才付起动费用。响应时来源离场不会撤销已经起动的效果。
var state: GameState
var owner: int
var magic_source: CardData
var arm_source: CardData
## 普通魔法区是槽位和代次，附着的结界保存该张实际附着记录。
var magic_entry: Dictionary = {}
## 起动乘员的效果时通过载具菜单选择，入链的是该乘员本身。
var unit_source: UnitInstance
var pile_context: RefCounted
var turn: int
var key: String
var limit: int
var effect: Callable
var validate: Callable
var pay: Callable
var paid := false
var done := false

## 公开对象的身份只在最终命令成功宣言后登记。前面的选择菜单不改变任何区域。
class Declaration extends RefCounted:
	var validate: Callable
	var prepare: Callable
	var action: Callable

	func perform(_keep: RefCounted) -> Dictionary:
		return PrintDuel.resolve(action)

func legal() -> bool:
	if not state or done or paid or state.is_game_over or turn != state.current_turn: return false
	if not state.has_priority(owner) or int(state.used.get(key,0)) >= limit: return false
	if validate.is_valid() and validate.call() != true: return false
	var declaration := effect.get_object() as Declaration
	return not declaration or not declaration.validate.is_valid() or declaration.validate.call() == true

func declare() -> void:
	if paid: return
	state.used[key] = int(state.used.get(key,0))+1
	paid = true
	if pay.is_valid(): pay.call()
	var declaration := effect.get_object() as Declaration
	if declaration and declaration.prepare.is_valid(): declaration.prepare.call()

func execute(_keep: RefCounted) -> Dictionary:
	if done or state.is_game_over: return {}
	if EffectChain.awaiting_targets(effect): return next_targets()
	if not paid:
		if not legal(): return {}
		declare()
	done = true
	return PrintDuel.resolve(effect)

func next_targets() -> Dictionary:
	if not legal(): return {}
	var out := EffectChain.ActivatedModel.wrap(state,owner,key,EffectChain.additional_choices(effect),limit,validate,pay,unit_source)
	if magic_source or arm_source or not magic_entry.is_empty() or pile_context:
		for action: Callable in out.values():
			var child := action.get_object() as EffectChain.ActivatedModel
			child.magic_source = magic_source
			child.arm_source = arm_source
			child.magic_entry = magic_entry
			child.pile_context = pile_context
	return out

static func wrap(s: GameState,p: int,usage_key: String,choices: Dictionary,max_uses: int = 1,
		test: Callable = Callable(),cost: Callable = Callable(),unit_source: UnitInstance = null) -> Dictionary:
	if choices.is_empty() or int(s.used.get(usage_key,0)) >= max_uses or not s.has_priority(p): return {}
	if test.is_valid() and test.call() != true: return {}
	var out := {}
	for title: String in choices:
		var act := new()
		act.state = s
		act.owner = p
		act.unit_source = unit_source
		act.turn = s.current_turn
		act.key = usage_key
		act.limit = max_uses
		act.effect = choices[title]
		act.validate = test
		act.pay = cost
		out[title] = act.execute.bind(act)
	return out
