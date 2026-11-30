class_name CodeEditor
extends CodeEdit

## 运行时可真正输入的代码编辑器。
## 负责三件事：GDScript 着色、光标行列同步到状态栏、进场景后自动拿到焦点直接可打字。

const KEYWORDS: Array[String] = [
	"class_name", "extends", "class", "func", "var", "const", "static", "signal",
	"if", "elif", "else", "for", "while", "match", "return", "break", "continue",
	"and", "or", "not", "in", "is", "as", "self", "true", "false", "null",
]

const COLOR_KEYWORD := Color(0.337, 0.612, 0.839)
const COLOR_FUNCTION := Color(0.863, 0.863, 0.667)
const COLOR_MEMBER := Color(0.612, 0.863, 0.996)
const COLOR_STRING := Color(0.808, 0.569, 0.471)
const COLOR_COMMENT := Color(0.416, 0.6, 0.333)
const COLOR_NUMBER := Color(0.71, 0.808, 0.659)
const COLOR_SYMBOL := Color(0.831, 0.831, 0.831)

## 状态栏里显示行列的标签；留空时自动按下面的相对路径查找
## （手写 .tscn 里给节点引用塞 NodePath 是解析不出来的，所以这里做兜底）
@export var status_label: Label

const DEFAULT_STATUS_PATH := ^"../../../../../StatusBar/Margin/Row/Cursor"

## 状态栏右侧的提示文本，由 show_message() 写入
var _message: String = ""

## 只用来读 map 的键（属性白名单），保证补齐和编译器不会各写一份
var _compiler: CodeCompiler

## 补齐列表里各类候选的颜色，和着色器一致
const COLOR_CANDIDATE_OBJECT := Color(0.612, 0.863, 0.996)
const COLOR_CANDIDATE_PROPERTY := Color(0.863, 0.863, 0.667)
const COLOR_CANDIDATE_OPERATOR := Color(0.831, 0.831, 0.831)

const ASSIGN_OPERATORS: Array[String] = ["=", "+=", "-=", "*=", "/="]

## 场景加载后直接把焦点给编辑器，不用先点一下才能输入
@export var focus_on_ready: bool = true


func _ready() -> void:
	add_to_group("code_editor")
	if status_label == null:
		status_label = get_node_or_null(DEFAULT_STATUS_PATH) as Label
	_compiler = CodeCompiler.new()
	add_child(_compiler)
	_setup_highlighter()
	_style_scrollbars()
	_setup_code_completion()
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


#region 自动补齐

## 打开 CodeEdit 自带的补齐弹窗，候选由 _on_code_completion_requested 按上下文填。
## 候选只在请求时提交一次：update 会把队列吃掉，所以每次请求都要重新 add。
func _setup_code_completion() -> void:
	code_completion_enabled = true
	# 不设这个的话，光标紧跟在 "." 后面时引擎会认为没有前缀、什么都不显示
	code_completion_prefixes = ["."]
	code_completion_requested.connect(_on_code_completion_requested)


## 打完一个字再请求，而不是监听 text_changed：
## 监听 text_changed 会在接受候选、载入文本时也弹窗，很吵。
func _input(event: InputEvent) -> void:
	if not has_focus():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.unicode != 0:
		var typed := String.chr(event.unicode)
		if typed == "." or typed == "_" or typed.is_valid_int() or typed.is_valid_identifier():
			request_code_completion.call_deferred(true)


## 语法只有 “碰撞体.属性 运算符 表达式”，所以补齐分三种位置：
## 点后面补属性，完整路径后面补运算符，其它位置补碰撞体名。
func _on_code_completion_requested() -> void:
	var before := get_line(get_caret_line()).substr(0, get_caret_column())

	if before.contains("#"):
		update_code_completion_options(true)
		return

	var word := _trailing_word(before)
	var head := before.substr(0, before.length() - word.length())

	if head.ends_with("."):
		_add_candidates(CodeEdit.KIND_MEMBER, _property_names(), word, COLOR_CANDIDATE_PROPERTY)
	elif word.is_empty() and _is_complete_path(before.strip_edges()):
		_add_candidates(CodeEdit.KIND_PLAIN_TEXT, ASSIGN_OPERATORS, "", COLOR_CANDIDATE_OPERATOR)
	else:
		_add_candidates(CodeEdit.KIND_CLASS, _collision_names(), word, COLOR_CANDIDATE_OBJECT)

	update_code_completion_options(true)


func _add_candidates(kind: int, texts, filter: String, color: Color) -> void:
	var needle := filter.to_lower()
	for text in texts:
		var candidate := String(text)
		if needle.is_empty() or candidate.to_lower().begins_with(needle):
			add_code_completion_option(kind, candidate, candidate, color)


func _property_names() -> Array:
	return _compiler.map.keys()


## 场景里所有碰撞体的节点名（level 组子树里的 CollisionPolygon2D / CollisionShape2D）。
func _collision_names() -> Array:
	var names := PackedStringArray()
	var level := get_tree().get_first_node_in_group("level")
	if level == null:
		return names

	var pending: Array[Node] = [level]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is CollisionPolygon2D or node is CollisionShape2D:
			names.append(String(node.name))
		for child in node.get_children():
			pending.append(child)

	names.sort()
	return names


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


## 判断整行是不是已经写完了 “碰撞体.属性”，是的话下一步该补运算符
func _is_complete_path(text: String) -> bool:
	var dot := text.find(".")
	if dot <= 0 or dot == text.length() - 1:
		return false
	if text.find(".", dot + 1) != -1:
		return false
	var target := text.substr(0, dot).strip_edges()
	var property := text.substr(dot + 1).strip_edges()
	return target.is_valid_identifier() and property.is_valid_identifier()

#endregion


## 输入行数变多后会出现滚动条，默认主题是浅色的，这里换成和编辑器一致的深色
func _style_scrollbars() -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.118, 0.118, 0.118, 1)

	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.28, 0.28, 0.3, 1)
	grabber.set_corner_radius_all(3)

	var grabber_hover := grabber.duplicate() as StyleBoxFlat
	grabber_hover.bg_color = Color(0.36, 0.36, 0.38, 1)

	var vbar := get_v_scroll_bar()
	var hbar := get_h_scroll_bar()
	vbar.custom_minimum_size = Vector2(10, 0)
	hbar.custom_minimum_size = Vector2(0, 10)

	for bar in [vbar, hbar]:
		bar.add_theme_stylebox_override("scroll", track)
		bar.add_theme_stylebox_override("grabber", grabber)
		bar.add_theme_stylebox_override("grabber_highlight", grabber_hover)
		bar.add_theme_stylebox_override("grabber_pressed", grabber_hover)


func _setup_highlighter() -> void:
	var highlighter := CodeHighlighter.new()
	highlighter.number_color = COLOR_NUMBER
	highlighter.symbol_color = COLOR_SYMBOL
	highlighter.function_color = COLOR_FUNCTION
	highlighter.member_variable_color = COLOR_MEMBER

	for keyword in KEYWORDS:
		highlighter.add_keyword_color(keyword, COLOR_KEYWORD)

	# 行注释：# 到行尾（line_only = true）
	highlighter.add_color_region("#", "", COLOR_COMMENT, true)
	# 字符串
	highlighter.add_color_region("\"", "\"", COLOR_STRING)
	highlighter.add_color_region("'", "'", COLOR_STRING)

	syntax_highlighter = highlighter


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
