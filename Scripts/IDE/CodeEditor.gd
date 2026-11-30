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

## 场景加载后直接把焦点给编辑器，不用先点一下才能输入
@export var focus_on_ready: bool = true


func _ready() -> void:
	if status_label == null:
		status_label = get_node_or_null(DEFAULT_STATUS_PATH) as Label
	_setup_highlighter()
	_style_scrollbars()
	caret_changed.connect(_refresh_status)
	if focus_on_ready:
		grab_focus.call_deferred()
	_refresh_status()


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
	if has_selection():
		var selected_lines := get_selection_to_line() - get_selection_from_line() + 1
		status_label.text = "Ln %d, Col %d  已选 %d 行" % [line, column, selected_lines]
	else:
		status_label.text = "Ln %d, Col %d" % [line, column]
