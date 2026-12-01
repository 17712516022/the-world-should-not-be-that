class_name CollisionHighlight extends Node2D

## 侧边栏点中某个碰撞体时，在子视口里把它和它所属的父节点框出来。
##
## 画在 level 子视口的画布坐标上（本节点直接挂在子视口下面）：
##   - 碰撞体：按 CollisionPolygon2D / CollisionShape2D 的形状画半透明填充 + 亮色描边
##   - 父节点：按它自己的可见部分（Sprite2D / TextureRect 的矩形、Polygon2D 的多边形）画外框；
##     没有可见部分（只有碰撞体的 Wall / Exit 这类）就退化成碰撞体范围再放大一圈
##
## 每帧重画：编译改 position / scale、播放中角色移动，框都要跟着走。

const COLOR_SHAPE := Color(1.0, 0.85, 0.3, 1.0)
const COLOR_SHAPE_GLOW := Color(1.0, 0.85, 0.3, 0.25)
const COLOR_SHAPE_FILL := Color(1.0, 0.85, 0.3, 0.16)
const COLOR_PARENT := Color(0.45, 0.9, 1.0, 0.95)

## 父节点没有可见内容时，用碰撞体范围向外扩这么多像素当父节点的框
const PARENT_MARGIN := 10.0

var _target: Node = null


func _ready() -> void:
	set_process(false)
	# 盖在关卡内容上面；子视口里除了关卡没有别的东西，100 足够
	z_index = 100
	EventBus.collision_display_changed.connect(_on_collision_display_changed)


## 视口切到“不显示碰撞”时高亮也跟着收起来，切回来再画
func _on_collision_display_changed(_visible: bool) -> void:
	queue_redraw()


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
	if not EventBus.collision_display_visible:
		return
	if not is_instance_valid(_target) or not (_target is Node2D):
		_target = null
		set_process(false)
		return

	var collider := _target as Node2D
	var outline := _collider_outline(_target)
	var points := PackedVector2Array()
	for point in outline:
		points.append(_to_local(collider, point))

	if points.size() >= 3:
		draw_colored_polygon(points, COLOR_SHAPE_FILL)
	if points.size() >= 2:
		var loop := points.duplicate()
		loop.append(points[0])
		# 关卡里碰撞体本来就被 CollisionShape.gd 画成绿色，光一条细线不够显眼，先垫一层发光
		draw_polyline(loop, COLOR_SHAPE_GLOW, 6.0, true)
		draw_polyline(loop, COLOR_SHAPE, 2.0, true)

	var parent := _target.get_parent()
	if parent is Node2D and not points.is_empty():
		var box := _parent_box(parent as Node2D, _target)
		if box.size == Vector2.ZERO:
			box = _bounds(points).grow(PARENT_MARGIN)
		draw_rect(box, COLOR_PARENT, false, 2.0)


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
