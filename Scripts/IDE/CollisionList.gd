class_name CollisionList extends VBoxContainer

## 侧边栏的碰撞体列表：运行时扫描 level 组里的物件，列出代码里能直接写的路径 <物件名>.collision。
## 场景里那些静态的假文件树只是占位，进游戏后会被这份真实列表替换。
##
## 三种用法：
##   - 点一下某一行：只在子视口里把它和父节点框出来，不动代码区
##   - 按住拖到代码区：在松手的位置插入 “物件.collision.”
##   - 上面的搜索框：按名字过滤这个列表

const ROW_HEIGHT := 22
const INDENT := "        "

## 拖拽数据的标记，CodeEditor._dropped_text() 认的就是这个字符串
const DRAG_TYPE := "collision_name"

const COLOR_HEADER := Color(0.922, 0.929, 0.914, 1)
const COLOR_ITEM := Color(0.62, 0.65, 0.61, 1)
const COLOR_EMPTY := Color(0.42, 0.44, 0.42, 1)

## 搜索框；留空时按下面的相对路径找（手写 .tscn 里塞 NodePath 是解析不出来的）
@export var search_edit: LineEdit

const DEFAULT_SEARCH_PATH := ^"../../SearchMargin/Search"

## 字体从占位行上取，保证和侧边栏其它文字一致
var _font: Font
var _refresh_queued: bool = false
var _filter: String = ""

## 鼠标划过列表时的音效节流（毫秒）：快速扫过十几行时不要连响成一串
const HOVER_SOUND_INTERVAL_MS := 45
var _last_hover_ms: int = 0

## 名字 → 碰撞体节点；点中时用它到子视口里高亮
var _colliders: Dictionary = {}
## 当前高亮的碰撞体名字，列表重建后保持选中状态
var _selected_name: String = ""

## 子视口里的高亮覆盖节点，第一次点的时候才创建
var _highlight: CollisionHighlight


## 一行碰撞体：点一下在子视口里高亮，按住拖到代码区才插入
class CollisionRow extends PanelContainer:
	var collision_name: String
	var list: CollisionList
	var label: Label
	var item_color: Color = Color(0.62, 0.65, 0.61, 1)

	var _pressed: bool = false
	var _selected: bool = false
	var _normal: StyleBoxFlat
	var _hover: StyleBoxFlat
	var _selected_box: StyleBoxFlat

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		_normal = StyleBoxFlat.new()
		_normal.bg_color = Color(0, 0, 0, 0)
		_hover = StyleBoxFlat.new()
		_hover.bg_color = Color(0.922, 0.929, 0.914, 0.06)
		_selected_box = StyleBoxFlat.new()
		# 和标题栏 / 状态栏同一块暗红
		_selected_box.bg_color = Color(0.459, 0.141, 0.22, 1)
		add_theme_stylebox_override("panel", _normal)

		mouse_entered.connect(_set_hover.bind(true))
		mouse_exited.connect(_set_hover.bind(false))

	func set_selected(on: bool) -> void:
		_selected = on
		add_theme_stylebox_override("panel", _selected_box if on else _normal)
		if label != null:
			label.add_theme_color_override("font_color", Color(0.922, 0.929, 0.914, 1) if on else item_color)

	## 点一下（按下再在行内松开）才高亮，拖走的松开不算
	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_pressed = true
		elif _pressed:
			_pressed = false
			list.select_name(collision_name)
			AudioManager.play(AudioManager.Sound.ListSelect, -14.0, randf_range(0.97, 1.03))
			accept_event()

	func _get_drag_data(_at_position: Vector2) -> Variant:
		_pressed = false
		set_drag_preview(_make_preview())
		return list.make_drag_data(collision_name)

	func _set_hover(hovering: bool) -> void:
		if _selected:
			return
		add_theme_stylebox_override("panel", _hover if hovering else _normal)
		if hovering:
			list.play_hover_sound()

	## 跟着鼠标走的那个小标签，和拖进代码区之后插入的文字一致
	func _make_preview() -> Control:
		var panel := PanelContainer.new()
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.459, 0.141, 0.22, 0.96)
		box.set_border_width_all(1)
		box.border_color = Color(0.922, 0.929, 0.914, 1)
		panel.add_theme_stylebox_override("panel", box)

		var label := Label.new()
		label.text = "  %s.  " % collision_name
		label.add_theme_color_override("font_color", Color(0.922, 0.929, 0.914, 1))
		label.add_theme_font_size_override("font_size", 12)
		if list._font != null:
			label.add_theme_font_override("font", list._font)
		panel.add_child(label)
		return panel


func _ready() -> void:
	if get_child_count() > 0 and get_child(0) is Label:
		_font = (get_child(0) as Label).get_theme_font("font")

	if search_edit == null:
		search_edit = get_node_or_null(DEFAULT_SEARCH_PATH) as LineEdit
	if search_edit != null:
		search_edit.text_changed.connect(_on_search_changed)
		_filter = search_edit.text

	get_tree().node_added.connect(_on_node_added)
	_refresh_queued = true
	refresh.call_deferred()


## 场景里后来才加进来的物件 / 碰撞体也要能出现在列表里
func _on_node_added(node: Node) -> void:
	if node is CollisionPolygon2D or node is CollisionShape2D or CodeRunner.collision_of(node) != null:
		queue_refresh()


func _on_search_changed(text: String) -> void:
	_filter = text
	refresh()


func queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	refresh.call_deferred()


## 鼠标划过一行时的一声轻响（节流到 45ms，快速扫过不会连成一串）
func play_hover_sound() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hover_ms < HOVER_SOUND_INTERVAL_MS:
		return
	_last_hover_ms = now
	AudioManager.play(AudioManager.Sound.UiHover, -20.0)


## 点一下某一行的碰撞体：只在子视口里框出它和它的父节点，不碰代码区
func select_name(name: String) -> void:
	_selected_name = name
	for child in get_children():
		if child is CollisionRow:
			(child as CollisionRow).set_selected((child as CollisionRow).collision_name == name)
	highlight(name)


## 在子视口里框出这个碰撞体和它所属的父节点；节点已经不在了就什么也不做。
## 同时把它登记成 EventBus 的「IDE 选中」，那个碰撞体因此一直显示，不消耗探针次数。
func highlight(name: String) -> void:
	var collider: Node = _colliders.get(name)
	if collider == null or not is_instance_valid(collider):
		return
	var overlay := _ensure_highlight()
	if overlay != null:
		overlay.show_collider(collider)
	EventBus.set_inspect_target(collider)


## 高亮节点挂在 level 组（子视口）下面，第一次点的时候建，关卡换了会自动重建
func _ensure_highlight() -> CollisionHighlight:
	if is_instance_valid(_highlight) and _highlight.is_inside_tree():
		return _highlight
	var level := get_tree().get_first_node_in_group("level")
	if level == null:
		return null
	_highlight = CollisionHighlight.new()
	_highlight.name = "CollisionHighlight"
	level.add_child(_highlight)
	return _highlight


## 拖拽数据：CodeEditor 认 DRAG_TYPE 这个键，插入时用 name
func make_drag_data(name: String) -> Dictionary:
	return {"type": DRAG_TYPE, "name": name}


func refresh() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return

	for child in get_children():
		remove_child(child)
		child.queue_free()

	_colliders = _scan_colliders()

	var needle := _filter.strip_edges().to_lower()
	var names := PackedStringArray()
	for key in _colliders.keys():
		if needle.is_empty() or String(key).to_lower().contains(needle):
			names.append(String(key))
	names.sort()

	_add_label("- 碰撞体（%d）" % names.size(), COLOR_HEADER)

	# 选中过的对象已经不在这一关里了（换关 / 删了物件）：把选中一起清掉
	if _selected_name != "" and not _colliders.has(_selected_name):
		_selected_name = ""
		EventBus.set_inspect_target(null)

	if names.is_empty():
		var hint := "（没有匹配的碰撞体）" if not needle.is_empty() else "（场景里还没有碰撞体）"
		_add_label(INDENT + hint, COLOR_EMPTY)
		return

	for name in names:
		_add_collision_row(name)

	# 列表重建后把选中接回去：高亮层挂在关卡下面，换关时会跟着旧关卡一起没掉
	if _selected_name != "":
		highlight(_selected_name)


## 和自动补齐、编译器用的是同一套规则：level 组子树里“带碰撞体子节点的物件”，
## 名字取成 <物件名>.collision。重名（两个物件同名）只取第一个：语句是按路径写的，重名本来就有歧义。
func _scan_colliders() -> Dictionary:
	var level := get_tree().get_first_node_in_group("level")
	if level == null:
		return {}
	return CodeRunner.find_collisions(level)


func _add_collision_row(name: String) -> void:
	var row := CollisionRow.new()
	row.collision_name = name
	row.list = self
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.tooltip_text = "点一下在子视口里高亮 %s，按住拖到代码区才插入" % name

	var label := _make_label(INDENT + name, COLOR_ITEM)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	row.label = label
	row.item_color = COLOR_ITEM
	row.add_child(label)
	add_child(row)
	row.set_selected(name == _selected_name)


func _add_label(text: String, color: Color) -> void:
	var label := _make_label(text, color)
	label.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	label.clip_text = true
	add_child(label)


func _make_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 12)
	if _font != null:
		label.add_theme_font_override("font", _font)
	return label
