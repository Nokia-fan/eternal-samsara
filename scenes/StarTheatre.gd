extends VBoxContainer
## 只读的戏剧分场。可在同一页切换原声转述和卡面旁证，无需读写通关记录。
signal close_requested

const UI := preload("res://scenes/StarUI.gd")
const Book := preload("res://core/StarBook.gd")
const STORY: Book = preload("res://data/cards/stararms/theatre.tres")

var button_height := 78.0
var _starts := STORY.section_starts()
var _parts: Array[Button] = []
var _picture := TextureRect.new()
var _page_num: Label
var _source: Label
var _title: Label
var _text: Label
var _caption: Label
var _back: Button
var _more: Button
var _forward: Button
var _scroll := ScrollContainer.new()
var _page := 0
var _reading_note := false

func _ready() -> void:
	name = "TheatreReader"
	add_theme_constant_override("separation",18)
	size_flags_vertical = SIZE_EXPAND_FILL
	var tabs := UI.row(self,16)
	_page_num = UI.label(tabs,"",25,UI.ICE)
	_page_num.custom_minimum_size.x = 270
	for i in _starts.size():
		var first := STORY.entries[_starts[i]]
		var tab := UI.button(tabs,"Thread%d" % i,first.thread_name,_turn.bind(_starts[i]),button_height)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		_parts.append(tab)
	var close := UI.button(tabs,"CloseTheatre","返回选关",close_requested.emit,button_height)
	close.custom_minimum_size.x = 203
	var content := UI.row(self,44)
	content.size_flags_vertical = SIZE_EXPAND_FILL
	var left := UI.column(content,10)
	left.custom_minimum_size.x = 352
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.size_flags_vertical = SIZE_EXPAND_FILL
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	left.add_child(_picture)
	_caption = UI.label(left,"",23,UI.SOFT,true)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right := UI.column(content,12)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	_source = UI.label(right,"",26,UI.GOLD,true)
	_title = UI.label(right,"",46,UI.WHITE,true)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_scroll)
	_text = UI.label(_scroll,"",33,UI.SOFT,true)
	_text.size_flags_horizontal = SIZE_EXPAND_FILL
	_text.add_theme_constant_override("line_spacing",9)
	var actions := UI.row(self)
	_back = UI.button(actions,"PrevEntry","‹   上一页",_step.bind(-1),button_height)
	_more = UI.button(actions,"ReadNote","",_toggle_note,button_height)
	_forward = UI.button(actions,"NextEntry","",_step.bind(1),button_height,true)
	for b: Button in [_back,_more,_forward]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	_more.size_flags_stretch_ratio = 1.45
	_turn(0)
	_forward.grab_focus()

func _step(delta: int) -> void:
	_turn(wrapi(_page+delta,0,STORY.entries.size()))

func _turn(index: int) -> void:
	_page = index
	_reading_note = false
	var part := STORY.entries[index]
	for i in _parts.size():
		var chosen := part.thread_name == STORY.entries[_starts[i]].thread_name
		UI.decorate(_parts[i],chosen)
		_parts[i].accessibility_description = "当前分线" if chosen else "跳到分线开头"
	_page_num.text = "剧场手记    %02d / %02d" % [index+1,STORY.entries.size()]
	_title.text = part.title
	_caption.text = "对读   /   %s   %s" % [part.print_id,UI.Prints.printed_title(part.print_id)]
	UI.Prints.render_card(_picture,part.print_id)
	_back.disabled = index == 0
	if _back.disabled and _back.has_focus(): _forward.grab_focus()
	if index == STORY.entries.size()-1:
		_forward.text = "回到开头"
	elif _starts.has(index+1):
		_forward.text = "转到" + STORY.entries[index+1].thread_name + "   ›"
	else:
		_forward.text = "下一页   ›"
	_show_text()
	UI.reveal(_picture)

func _toggle_note() -> void:
	_reading_note = not _reading_note
	_show_text()

func _show_text() -> void:
	var part := STORY.entries[_page]
	_more.text = "返回本页" if _reading_note else part.question
	_source.text = ("对读   /   " if _reading_note else "") + part.source
	_text.text = part.note if _reading_note else part.scene
	_scroll.scroll_vertical = 0
	UI.reveal(_text)
