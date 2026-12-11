class_name CodeEditor
extends CodeEdit

## IDE 里唯一的语句就是赋值（一行一条）：
##     物件.collision.属性 = 表达式   （= += -= *= /=，右边是纯算术）
## 编辑器只服务这一种语法：着色按 物件 / collision / 属性 / 运算符 / 数字 分色，
## 补齐只补这条语句的下一段，语句里不可能出现的字符（引号、冒号、大括号、@、; ……）在输入层就被吃掉。

## 语句里可能出现的字符；不在这里的按键直接吞掉，写不出第二种语句
const ALLOWED_CHARS := " \t\r\nABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.+-*/%()=#"

## 左边的 物件.collision.属性 写完之后补赋值运算符
const ASSIGN_OPERATORS: Array[String] = ["=", "+=", "-=", "*=", "/="]

## 表达式里写完一个值之后补算术运算符
const VALUE_OPERATORS: Array[String] = ["+", "-", "*", "/", "%", ")"]

## 1-bit 调色板：奶油白 / 暗红 / 灰绿，和 Asserts/UI 里的界面素材一致
const COLOR_OBJECT := Color(0.922, 0.929, 0.914)
const COLOR_PROPERTY := Color(0.851, 0.522, 0.549)
const COLOR_OPERATOR := Color(0.62, 0.65, 0.61)
const COLOR_COMMENT := Color(0.38, 0.48, 0.38)
const COLOR_NUMBER := Color(0.72, 0.82, 0.66)
const COLOR_ERROR := Color(0.9, 0.35, 0.38)

## 状态栏里显示行列的标签；留空时自动按下面的相对路径查找
## （手写 .tscn 里给节点引用塞 NodePath 是解析不出来的，所以这里做兜底）
@export var status_label: Label

const DEFAULT_STATUS_PATH := ^"../../../../../StatusBar/Margin/Row/Cursor"

## 状态栏右侧的提示文本，由 show_message() 写入
var _message: String = ""

## 打字音：每敲一下响一声，两次之间至少隔这么久（毫秒）。
## 补全接受、连打、按住不放时都不至于糊成一片
const TYPE_SOUND_DB := -22.0
const TYPE_SOUND_INTERVAL_MS := 40
var _last_type_sound_ms: int = 0

## 只用来读 map 的键（属性白名单），保证补齐和着色不会各写一份
var _compiler: CodeCompiler

## 场景里的碰撞体名缓存：着色和补齐共用一份，节点增删时重新扫
var _collision_cache: PackedStringArray = []
var _collision_cache_dirty: bool = true

## 场景加载后直接把焦点给编辑器，不用先点一下才能输入
@export var focus_on_ready: bool = true


## 只认这一种语句的着色器：按行算出 {列: {"color": 颜色}}，由 TextEdit 自己缓存
class DslHighlighter extends SyntaxHighlighter:
	var editor

	func _get_line_syntax_highlighting(line: int) -> Dictionary:
		if not is_instance_valid(editor):
			return {}
		return editor.colorize_line(editor.get_line(line))


func _ready() -> void:
	add_to_group("code_editor")
	if status_label == null:
		status_label = get_node_or_null(DEFAULT_STATUS_PATH) as Label
	_compiler = CodeCompiler.new()
	add_child(_compiler)
	_setup_highlighter()
	_style_scrollbars()
	_setup_code_completion()
	# 场景里后来才加进来 / 掉出去的碰撞体，名字表要重新扫，着色也要重算
	get_tree().node_added.connect(_on_tree_node_changed)
	get_tree().node_removed.connect(_on_tree_node_changed)
	caret_changed.connect(_refresh_status)
	focus_entered.connect(_refresh_status)
	focus_exited.connect(_refresh_status)
	if focus_on_ready:
		grab_focus.call_deferred()
	_refresh_status()


## 状态栏右侧的提示（编译结果之类），下次光标移动也不会自己消失
func show_message(text: String) -> void:
	_message = text
	_refresh_status()


## 把光标移到出错的位置（行列都是 1 基），滚动到能看见，并拿到焦点
func goto_line(line: int, column: int) -> void:
	var target_line := clampi(line - 1, 0, get_line_count() - 1)
	set_caret_line(target_line)
	set_caret_column(clampi(column - 1, 0, get_line(target_line).length()))
	center_viewport_to_caret()
	grab_focus()


#region 输入：只放行这条语句用得到的字符

## 语句里不会出现的字符不进缓冲区。否则“只有一种语句”只是编译期的事，
## 而编辑器里还能写出一堆看起来像 GDScript 的东西。
## _input 早于控件的 _gui_input 执行，标记成已处理后这条按键就不会落到编辑器里。
func _input(event: InputEvent) -> void:
	if not has_focus():
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return

	if _blocks_character(event):
		get_viewport().set_input_as_handled()
		return

	# 真正会改到文本的按键才响（方向键、Ctrl 组合的 unicode 是 0）
	if event.unicode != 0:
		_play_type_sound()

	# 打完一个字再请求补齐，而不是监听 text_changed：
	# 监听 text_changed 会在接受候选、载入文本时也弹窗，很吵。
	# 等号后面就该写表达式，所以也顺手弹一次（补碰撞体引用）。
	if event.unicode != 0:
		var typed := String.chr(event.unicode)
		if typed == "." or typed == "=" or _is_name_char(typed):
			request_code_completion.call_deferred(true)


## 键盘打字音：音高略随机，连打时不会像复读机
func _play_type_sound() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_type_sound_ms < TYPE_SOUND_INTERVAL_MS:
		return
	_last_type_sound_ms = now
	AudioManager.play(AudioManager.Sound.TypeKey, TYPE_SOUND_DB, randf_range(0.92, 1.08))


func _blocks_character(event: InputEventKey) -> bool:
	var code: int = event.unicode
	if code < 32:
		# 回车、Tab、退格、方向键，以及 Ctrl 组合键（撤销 / 复制 / 粘贴）
		return false
	if ALLOWED_CHARS.contains(String.chr(code)):
		return false
	# 注释整行都会被编译器跳过，里面写中文标点不影响语句
	return not _in_comment()


func _in_comment() -> bool:
	return get_line(get_caret_line()).substr(0, get_caret_column()).contains("#")

#endregion


#region 着色：碰撞体 / 属性 / 运算符 / 数字 / 注释，写错的地方标红

func _setup_highlighter() -> void:
	var highlighter := DslHighlighter.new()
	highlighter.editor = self
	syntax_highlighter = highlighter


## 一行的颜色表：{起始列: {"color": 颜色}}，一种颜色管到下一个起始列。
## 先认 名字.属性，再认数字和运算符，剩下的都算不该出现的字符。
func colorize_line(line: String) -> Dictionary:
	var colors := {}
	if _compiler == null:
		return colors

	var names := _collision_names()
	var properties := _compiler.map
	var i := 0

	while i < line.length():
		var c := line[i]
		if c == " " or c == "\t" or c == "\r":
			i += 1
		elif c == "#":
			# 注释到行尾
			colors[i] = {"color": COLOR_COMMENT}
			break
		elif c.is_valid_int() or (c == "." and i + 1 < line.length() and line[i + 1].is_valid_int()):
			i = _colorize_number(line, i, colors)
		elif _is_name_start(c):
			i = _colorize_name(line, i, names, properties, colors)
		elif _is_operator(c):
			colors[i] = {"color": COLOR_OPERATOR}
			i += 1
		else:
			colors[i] = {"color": COLOR_ERROR}
			i += 1

	return colors


## 数字：1 / 1.5 / .5 / 1.；不是合法浮点数（比如 1.2.3）就标红
func _colorize_number(line: String, start: int, colors: Dictionary) -> int:
	var i := start
	while i < line.length() and (line[i].is_valid_int() or line[i] == "."):
		i += 1
	var literal := line.substr(start, i - start)
	colors[start] = {"color": COLOR_NUMBER if literal.is_valid_float() else COLOR_ERROR}
	return i


## 名字：写成 物件.collision.属性 才上色（物件、collision、属性任一不认识就标红）。
## 单独一个词在语法里没有位置，正在输入时先不标红，避免每敲一个字就闪。
func _colorize_name(line: String, start: int, names: PackedStringArray, properties: Dictionary, colors: Dictionary) -> int:
	var i := start
	var segments := PackedStringArray()
	var starts: Array[int] = []

	while i < line.length() and _is_name_char(line[i]):
		var segment_start := i
		while i < line.length() and _is_name_char(line[i]):
			i += 1
		segments.append(line.substr(segment_start, i - segment_start))
		starts.append(segment_start)
		if i < line.length() and line[i] == "." and i + 1 < line.length() and _is_name_start(line[i + 1]):
			colors[i] = {"color": COLOR_OPERATOR}
			i += 1
			continue
		break

	# 只有一个词（还没打点）时不判断对错，等打完整个路径再说
	if segments.size() < 2:
		# true / false 是表达式里的布尔字面量，和数字同色
		if segments.size() == 1 and (segments[0] == "true" or segments[0] == "false"):
			colors[starts[0]] = {"color": COLOR_NUMBER}
		return i

	var object_exists := names.has(segments[0] + "." + CodeRunner.MEMBER)
	var member_ok := object_exists and segments.size() >= 2 and segments[1] == CodeRunner.MEMBER
	for k in segments.size():
		var color := COLOR_ERROR
		if k == 0 and object_exists:
			color = COLOR_OBJECT
		elif k == 1 and member_ok:
			color = COLOR_OBJECT
		elif k == 2 and member_ok and properties.has(segments[2]):
			color = COLOR_PROPERTY
		colors[starts[k]] = {"color": color}
	return i


func _is_operator(c: String) -> bool:
	return c == "=" or c == "+" or c == "-" or c == "*" or c == "/" or c == "%" or c == "(" or c == ")"

#endregion


#region 自动补齐

## 打开 CodeEdit 自带的补齐弹窗，候选由 _on_code_completion_requested 按上下文填。
## 候选只在请求时提交一次：update 会把队列吃掉，所以每次请求都要重新 add。
func _setup_code_completion() -> void:
	code_completion_enabled = true
	# 引擎只在“光标前不是符号”或“是这里列出的符号”时才弹窗并保留候选。
	# 语句里 点 / 等号 / 运算符 / 左括号 后面都正好该补下一段，所以全都列进来。
	code_completion_prefixes = [".", "=", "+", "-", "*", "/", "%", "("]
	code_completion_requested.connect(_on_code_completion_requested)


## 补齐只跟着这一条语句走：
##   左边   物件 → 点后面补 collision → 点后面补属性 → 整条路径写完补赋值运算符
##   右边   该写值时补碰撞体路径（引用别的值）→ 写完一个值补算术运算符 → 点后面补属性
func _on_code_completion_requested() -> void:
	var before := get_line(get_caret_line()).substr(0, get_caret_column())

	# 注释里没有语法
	if before.contains("#"):
		update_code_completion_options(true)
		return

	var eq := before.find("=")
	var left := before if eq == -1 else before.substr(0, eq)
	var part := left if eq == -1 else before.substr(eq + 1)
	var word := _trailing_word(part)
	var head := part.substr(0, part.length() - word.length())
	var prefer_assign := false

	if _ends_with_member_access(head):
		var chain := _chain_before_dot(head)
		if chain.size() == 1 and _is_object(chain[0]):
			# Wall_1.| → collision
			_add_candidates(CodeEdit.KIND_MEMBER, [CodeRunner.MEMBER], word, COLOR_OBJECT, ".")
		elif chain.size() == 2 and chain[1] == CodeRunner.MEMBER and _is_object(chain[0]):
			# Wall_1.collision.| → 属性
			_add_candidates(CodeEdit.KIND_MEMBER, _property_names(), word, COLOR_PROPERTY)
	elif eq == -1:
		if word.is_empty() and _is_complete_path(left.strip_edges()):
			_add_candidates(CodeEdit.KIND_PLAIN_TEXT, ASSIGN_OPERATORS, "", COLOR_OPERATOR)
			prefer_assign = true
		else:
			_add_candidates(CodeEdit.KIND_CLASS, _collision_names(), word, COLOR_OBJECT, ".")
	else:
		if word.is_empty() and not _expects_value(part):
			_add_candidates(CodeEdit.KIND_PLAIN_TEXT, VALUE_OPERATORS, "", COLOR_OPERATOR)
		else:
			_add_candidates(CodeEdit.KIND_CLASS, _collision_names(), word, COLOR_OBJECT, ".")
			# 右边也允许布尔字面量，enabled / one_way 直接写 true / false
			_add_candidates(CodeEdit.KIND_PLAIN_TEXT, ["true", "false"], word, COLOR_NUMBER)

	update_code_completion_options(true)

	# 引擎按文字排序，"=" 会排到复合运算符后面；回车默认接受的是列表第一项，
	# 所以这里把选中项挪回 "="，避免回车就写成 "*="
	if prefer_assign:
		_select_option("=")


func _select_option(insert_text: String) -> void:
	var options := get_code_completion_options()
	for i in options.size():
		if String(options[i]["insert_text"]) == insert_text:
			set_code_completion_selected_index(i)
			return


## suffix 是接受候选后顺带补上的字符：碰撞体路径后面一定是 “.”，所以直接带上
func _add_candidates(kind: int, texts, filter: String, color: Color, suffix: String = "") -> void:
	var needle := filter.to_lower()
	for text in texts:
		var candidate := String(text)
		if needle.is_empty() or candidate.to_lower().begins_with(needle):
			add_code_completion_option(kind, candidate, candidate + suffix, color)


func _property_names() -> Array:
	return _compiler.map.keys()


## 场景里所有可编程碰撞体的路径（<物件名>.collision），和侧边栏、执行器共用一份扫描。
func _collision_names() -> PackedStringArray:
	if _collision_cache_dirty:
		_collision_cache = _scan_collision_names()
		_collision_cache_dirty = false
	return _collision_cache


func _scan_collision_names() -> PackedStringArray:
	var names := PackedStringArray()
	if not is_inside_tree():
		return names

	var level := get_tree().get_first_node_in_group("level")
	if level == null:
		return names

	for key in CodeRunner.find_collisions(level).keys():
		names.append(String(key))
	names.sort()
	return names


## 这个名字是不是场景里的物件（<名字>.collision 在列表里）
func _is_object(name: String) -> bool:
	return _collision_names().has(name + "." + CodeRunner.MEMBER)


func _on_tree_node_changed(node: Node) -> void:
	if node is CollisionPolygon2D or node is CollisionShape2D or CodeRunner.collision_of(node) != null:
		_collision_cache_dirty = true
		if syntax_highlighter != null:
			syntax_highlighter.clear_highlighting_cache()


## 光标前正在输入的那个词（字母、数字、下划线）
func _trailing_word(text: String) -> String:
	var start := text.length()
	while start > 0:
		var c := text[start - 1]
		if c == "_" or c.is_valid_int() or c.is_valid_identifier():
			start -= 1
		else:
			break
	return text.substr(start)


## 光标前是不是刚点完一个 “物件.collision.”（数字后面的点是小数点，不是成员访问）
func _ends_with_member_access(text: String) -> bool:
	var trimmed := text.rstrip(" \t")
	if not trimmed.ends_with("."):
		return false
	var owner := _trailing_word(trimmed.substr(0, trimmed.length() - 1))
	if owner.is_empty():
		return false
	return not owner[0].is_valid_int()


## head 末尾那串 物件.collision 的每一段（head 以 “.” 结尾）
func _chain_before_dot(head: String) -> PackedStringArray:
	var trimmed := head.rstrip(" \t")
	if trimmed.ends_with("."):
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	var segments := PackedStringArray()
	var i := trimmed.length()
	while i > 0:
		var segment_end := i
		while i > 0 and _is_name_char(trimmed[i - 1]):
			i -= 1
		if i == segment_end:
			break
		segments.insert(0, trimmed.substr(i, segment_end - i))
		if i > 0 and trimmed[i - 1] == ".":
			i -= 1
			continue
		break
	return segments


## 判断整行是不是已经写完了 物件.collision.属性，是的话下一步该补运算符
func _is_complete_path(text: String) -> bool:
	var parts := text.split(".", false)
	if parts.size() != 3:
		return false
	for part in parts:
		if not part.strip_edges().is_valid_identifier():
			return false
	return parts[1] == CodeRunner.MEMBER and _is_object(parts[0]) and _compiler.map.has(parts[2])


## 表达式这一段的末尾是不是等着写一个值（刚写完运算符 / 左括号 / 刚写完等号）
func _expects_value(text: String) -> bool:
	var trimmed := text.strip_edges()
	if trimmed.is_empty():
		return true
	var last := trimmed[trimmed.length() - 1]
	return last == "+" or last == "-" or last == "*" or last == "/" or last == "%" or last == "("


func _is_name_start(c: String) -> bool:
	return c == "_" or (c.is_valid_identifier() and not c.is_valid_int())


func _is_name_char(c: String) -> bool:
	# 名字内部允许数字，但开头不允许，所以这里是 c.is_valid_int() 而不是 _is_name_start
	return c == "_" or c.is_valid_int() or c.is_valid_identifier()

#endregion


#region 侧边栏：拖拽插入碰撞体

## 和 CollisionList.DRAG_TYPE 是同一个字符串，拖拽数据靠它认领
const DRAG_TYPE := "collision_name"


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return not _dropped_text(data).is_empty()


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var text := _dropped_text(data)
	if text.is_empty():
		return
	# 先收掉多余的光标：编辑器支持多光标，insert_text_at_caret 会在每条光标上各插一份，
	# 多出来的那条既会让文字写重，又在画面上多闪一条光标
	_collapse_carets()
	# 插在松手的位置，而不是原来光标的位置。
	# get_line_column_at_pos 返回的是 (列, 行)：x 是列、y 是行。
	# 拿反了就会把列号当行号用 —— 已经写了几行时代码往下跳，空文档时才碰巧落在开头。
	var at := get_line_column_at_pos(Vector2i(at_position))
	set_caret_line(at.y)
	set_caret_column(at.x)
	insert_text_at_caret(text)
	_collapse_carets()
	grab_focus()
	request_code_completion.call_deferred(true)


## 拖拽落点偶尔会多出一条光标（多光标时一次插入会写两份），收成一条。
## 主光标（0 号）留在插入的位置，多出来的从后往前删掉。
func _collapse_carets() -> void:
	for i in range(get_caret_count() - 1, 0, -1):
		remove_caret(i)
	deselect()


## 侧边栏拖过来的是 {type: DRAG_TYPE, name: ...}，补成 “碰撞体.”；
## 别处拖来的纯文本原样插入，不去动编辑器原本就能接收的文本拖动。
func _dropped_text(data: Variant) -> String:
	if data is Dictionary:
		var payload := data as Dictionary
		if String(payload.get("type", "")) == DRAG_TYPE:
			return String(payload.get("name", "")) + "."
		return ""
	if typeof(data) == TYPE_STRING:
		return String(data)
	return ""

#endregion


## 输入行数变多后会出现滚动条，默认主题是浅色的，这里换成和编辑器一致的深色
func _style_scrollbars() -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.031, 0.035, 0.059, 1)

	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.318, 0.345, 0.318, 1)

	var grabber_hover := grabber.duplicate() as StyleBoxFlat
	grabber_hover.bg_color = Color(0.549, 0.576, 0.541, 1)

	var vbar := get_v_scroll_bar()
	var hbar := get_h_scroll_bar()
	vbar.custom_minimum_size = Vector2(10, 0)
	hbar.custom_minimum_size = Vector2(0, 10)

	for bar in [vbar, hbar]:
		bar.add_theme_stylebox_override("scroll", track)
		bar.add_theme_stylebox_override("grabber", grabber)
		bar.add_theme_stylebox_override("grabber_highlight", grabber_hover)
		bar.add_theme_stylebox_override("grabber_pressed", grabber_hover)


func _refresh_status() -> void:
	if status_label == null:
		return

	var line := get_caret_line() + 1
	var column := get_caret_column() + 1
	var status := ""
	if has_selection():
		var selected_lines := get_selection_to_line() - get_selection_from_line() + 1
		status = "Ln %d, Col %d  已选 %d 行" % [line, column, selected_lines]
	else:
		status = "Ln %d, Col %d" % [line, column]

	# 焦点在编辑器里时按键不进游戏，所以把切换方式写在状态栏
	status += "   点“编译”把按键交给视口" if has_focus() else "   点代码区继续编辑"
	if not _message.is_empty():
		status += "   " + _message
	status_label.text = status
