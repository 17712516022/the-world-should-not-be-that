class_name CollisionHighlight extends Node2D

## 侧边栏点中某个碰撞体时，在子视口里把它和它所属的父节点框出来。
##
## 画在 level 子视口的画布坐标上（本节点直接挂在子视口下面）：
##   - 碰撞体：按 CollisionPolygon2D / CollisionShape2D 的形状画半透明填充 + 双色描边，
##     再沿轮廓跑几个小方点，画面不动的时候也能一眼看到
##   - 父节点：按它自己的可见部分（Sprite2D / TextureRect 的矩形、Polygon2D 的多边形）画外框；
##     没有可见部分（只有碰撞体的 Wall / Exit 这类）就退化成碰撞体范围再放大一圈
##
## 每帧重画：编译改 position / scale、播放中角色移动，框都要跟着走；呼吸和跑点也靠这个刷新。

const COLOR_SHAPE := Color(1.0, 0.85, 0.3, 1.0)
const COLOR_SHAPE_FILL := Color(1.0, 0.85, 0.3, 0.16)
## 亮线底下垫一层近黑，浅色地面和深色墙上都能看清
const COLOR_OUTLINE_DARK := Color(0.04, 0.05, 0.07, 0.9)
const COLOR_PARENT := Color(1, 0.2, 0.2, 0.95)
## 跑动的小方点用近白，和金色轮廓区分开
const COLOR_DOT := Color(1.0, 0.98, 0.85, 1.0)

## 父节点没有可见内容时，用碰撞体范围向外扩这么多像素当父节点的框
const PARENT_MARGIN := 10.0

## 双色描边：外深内亮。抗锯齿一律关掉，边缘保持硬边，和像素风一致
const WIDTH_OUTLINE_DARK := 6.0
const WIDTH_OUTLINE := 3.0
## 呼吸：亮线与填充的不透明度在 PULSE_MIN~1 之间来回，周期 PULSE_PERIOD 秒
const PULSE_PERIOD := 1.6
const PULSE_MIN := 0.65
## 沿轮廓跑动的小方点：边长、每秒移动像素、同时出现几个
const DOT_SIZE := 4.0
const DOT_SPEED := 160.0
const DOT_COUNT := 3

var _target: Node = null


func _ready() -> void:
	set_process(false)
	# 盖在关卡内容上面；子视口里除了关卡没有别的东西，100 足够
	z_index = 100
	EventBus.inspect_target_changed.connect(_on_inspect_target_changed)


## IDE 里的选中换了：自己跟的那个不再是选中的就收起框
func _on_inspect_target_changed(target: Node) -> void:
	if not is_instance_valid(_target) or _target != target:
		clear()


## 框住这个碰撞体；传 null 等同于 clear()
func show_collider(node: Node) -> void:
	_target = node
	set_process(node != null)
	queue_redraw()


func clear() -> void:
	_target = null
	set_process(false)
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	# 框跟着 IDE 里的选中走，不看探针：探针是限次的全图透视，选中的这一个不限次数
	if not is_instance_valid(_target) or not (_target is Node2D):
		_target = null
		set_process(false)
		return
	if EventBus.inspect_target != _target:
		return

	var collider := _target as Node2D
	var outline := _collider_outline(_target)
	var points := PackedVector2Array()
	for point in outline:
		points.append(_to_local(collider, point))

	# 呼吸相位直接读时间，不额外存状态
	var now := Time.get_ticks_msec() / 1000.0
	var pulse := lerpf(PULSE_MIN, 1.0, 0.5 + 0.5 * sin(now * TAU / PULSE_PERIOD))

	if points.size() >= 3:
		draw_colored_polygon(points, Color(COLOR_SHAPE_FILL, COLOR_SHAPE_FILL.a * pulse))
	if points.size() >= 2:
		var loop := points.duplicate()
		loop.append(points[0])
		# 关卡里碰撞体本来就被 CollisionShape.gd 画成绿色，单一条亮线压不住：
		# 先用近黑粗线垫底，再叠亮线，两层都关抗锯齿，边缘才是硬的
		draw_polyline(loop, COLOR_OUTLINE_DARK, WIDTH_OUTLINE_DARK, false)
		draw_polyline(loop, Color(COLOR_SHAPE, pulse), WIDTH_OUTLINE, false)
		_draw_marching_dots(points, now)

	var parent := _target.get_parent()
	if parent is Node2D and not points.is_empty():
		var box := _parent_box(parent as Node2D, _target)
		if box.size == Vector2.ZERO:
			box = _bounds(points).grow(PARENT_MARGIN)
		draw_rect(box, COLOR_PARENT, false, 2.0)


## 沿轮廓均分几个亮色小方点，按时间往前跑，提示“这块正被选中”
func _draw_marching_dots(points: PackedVector2Array, time: float) -> void:
	var total := _loop_length(points)
	if total <= 0.0:
		return

	var phase := fmod(time * DOT_SPEED, total)
	for i in DOT_COUNT:
		var at := fmod(phase + total * float(i) / float(DOT_COUNT), total)
		# 取整让方点落在整像素上，不出现半像素的灰边
		var pos := _point_on_loop(points, at).round()
		draw_rect(Rect2(pos - Vector2.ONE * (DOT_SIZE * 0.5), Vector2.ONE * DOT_SIZE), COLOR_DOT)


## 轮廓一圈的总长度（含闭合那一段）
func _loop_length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in points.size():
		total += points[i].distance_to(points[(i + 1) % points.size()])
	return total


## 从首点沿轮廓走 distance 像素后的位置
func _point_on_loop(points: PackedVector2Array, distance: float) -> Vector2:
	var left := distance
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var seg := a.distance_to(b)
		if seg <= 0.0:
			continue
		if left <= seg:
			return a.lerp(b, left / seg)
		left -= seg
	return points[0]


#region 形状

## 碰撞体在自身局部坐标里的轮廓点
func _collider_outline(collider: Node) -> PackedVector2Array:
	if collider is CollisionPolygon2D:
		return (collider as CollisionPolygon2D).polygon
	if collider is CollisionShape2D:
		return _shape_outline((collider as CollisionShape2D).shape)
	return PackedVector2Array()


func _shape_outline(shape: Shape2D) -> PackedVector2Array:
	if shape == null:
		return PackedVector2Array()
	if shape is ConvexPolygonShape2D:
		return (shape as ConvexPolygonShape2D).points
	if shape is RectangleShape2D:
		var half := (shape as RectangleShape2D).size * 0.5
		return PackedVector2Array([
			Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
			Vector2(half.x, half.y), Vector2(-half.x, half.y),
		])
	if shape is CircleShape2D:
		var radius := (shape as CircleShape2D).radius
		var points := PackedVector2Array()
		for i in 32:
			points.append(Vector2.RIGHT.rotated(TAU * i / 32.0) * radius)
		return points
	if shape is SegmentShape2D:
		return PackedVector2Array([(shape as SegmentShape2D).a, (shape as SegmentShape2D).b])
	# 其余形状（胶囊、世界边界……）先用外接矩形顶上
	return _rect_corners(shape.get_rect())

#endregion


#region 父节点

## 父节点自己的可见部分的外接矩形（画布坐标）；没有可见内容时返回零尺寸矩形
func _parent_box(parent: Node2D, exclude: Node) -> Rect2:
	var points: Array[Vector2] = []
	_collect_visual_points(parent, exclude, points)
	if points.is_empty():
		return Rect2()
	return _bounds(points)


func _collect_visual_points(node: Node, exclude: Node, points: Array[Vector2]) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return

	if node != exclude:
		if node is Sprite2D:
			for corner in _rect_corners((node as Sprite2D).get_rect()):
				points.append(_to_local(node as Sprite2D, corner))
		elif node is Polygon2D:
			for point in (node as Polygon2D).polygon:
				points.append(_to_local(node as Polygon2D, point))
		elif node is TextureRect:
			# 地面 / 平台现在是平铺的 TextureRect，按它自己的矩形算
			var visual := node as TextureRect
			for corner in _rect_corners(Rect2(Vector2.ZERO, visual.size)):
				points.append(_to_local(visual, corner))

	for child in node.get_children():
		if child is CanvasItem:
			_collect_visual_points(child, exclude, points)

#endregion


#region 工具

## node 局部坐标里的点 → 本覆盖节点的坐标系（子视口的画布坐标）
func _to_local(node: CanvasItem, point: Vector2) -> Vector2:
	return get_global_transform().affine_inverse() * node.get_global_transform() * point


func _rect_corners(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])


func _bounds(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	return rect

#endregion
