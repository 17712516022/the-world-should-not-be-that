class_name CollisionList extends VBoxContainer

## 侧边栏的碰撞体列表：运行时扫描 level 组里的碰撞体节点，列出代码里能直接写的名字。
## 场景里那些静态的假文件树只是占位，进游戏后会被这份真实列表替换。

const ROW_HEIGHT := 22
const INDENT := "        "

const COLOR_HEADER := Color(0.78, 0.78, 0.78, 1)
const COLOR_ITEM := Color(0.62, 0.68, 0.74, 1)
const COLOR_EMPTY := Color(0.5, 0.5, 0.5, 1)

## 字体从占位行上取，保证和侧边栏其它文字一致
var _font: Font
var _refresh_queued: bool = false


func _ready() -> void:
	if get_child_count() > 0 and get_child(0) is Label:
		_font = (get_child(0) as Label).get_theme_font("font")
	get_tree().node_added.connect(_on_node_added)
	_refresh_queued = true
	refresh.call_deferred()


## 场景里后来才加进来的碰撞体也要能出现在列表里
func _on_node_added(node: Node) -> void:
	if node is CollisionPolygon2D or node is CollisionShape2D:
		queue_refresh()


func queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	refresh.call_deferred()


func refresh() -> void:
	_refresh_queued = false
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var names := _collision_names()
	_add_row("▾ 碰撞体（%d）" % names.size(), COLOR_HEADER)

	if names.is_empty():
		_add_row(INDENT + "（场景里还没有碰撞体）", COLOR_EMPTY)
		return

	for name in names:
		_add_row(INDENT + name, COLOR_ITEM)


## 和自动补齐、编译器用的是同一套规则：level 组子树里的 CollisionPolygon2D / CollisionShape2D。
func _collision_names() -> PackedStringArray:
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


func _add_row(text: String, color: Color) -> void:
	var label := Label.new()
	label.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	label.text = text
	label.clip_text = true
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 12)
	if _font != null:
		label.add_theme_font_override("font", _font)
	add_child(label)
