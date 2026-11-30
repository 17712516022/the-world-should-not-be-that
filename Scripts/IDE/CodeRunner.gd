class_name CodeRunner extends Node

## 代码执行器：在场景里找碰撞体，编译代码，再把结果写回去。
##
## 用法：
##   var runner := CodeRunner.new()
##   var result := runner.run(editor.text, level_root)
##   if not result.ok: 把 result.errors 里的 line / column / message 显示出来
##
## 可编程的碰撞体统一叫 <物件名>.collision：
##   物件 = 关卡里碰撞体勾了 modiferable 的节点（Ground / Wall / Player 默认勾，Exit 不勾），
##   名字就是关卡场景里那个实例的节点名，比如 Wall_1、Ground_2。
## 这样不依赖碰撞体子节点的名字 —— 实例化场景的子节点没法改名，
## 多个同型物件只能共用 GroundCollisionShape 这种名字。

## 物件下暴露给规则语言的成员名
const MEMBER := "collision"

## 编译器。留空时 run() 会自动建一个，建好后复用。
var compiler: CodeCompiler

## 关卡基线：{碰撞体 instance_id: {属性: 数值}}。
## 第一次见到某个碰撞体时记下它刚进关卡的值，之后每次编译都从这份值算起，
## 这样同一份代码反复编译结果一致（+= 不会越点越大），删掉规则再编译也能回到原样。
var _baseline: Dictionary = {}


## 编译 + 执行。返回 { "ok", "assignments", "errors" }，
## 编译错误和写属性时的错误格式一致，都带 line / column / message。
func run(source: String, root: Node) -> Dictionary:
	if compiler == null:
		compiler = CodeCompiler.new()
		add_child(compiler)

	var collisions := find_collisions(root)
	var values := read_baseline_values(collisions)
	var result := compiler.compile(source, values)
	if not result["ok"]:
		return result

	# 先把所有碰撞体恢复成关卡初始值，再套用这一轮规则。
	# 不然 position_y += 100 每点一次编译都会在上一次的结果上再加 100。
	restore_baseline(collisions, values)

	for assignment in result["assignments"]:
		var node: Node = collisions.get(assignment["target"])
		if node == null:
			_add_error(result, assignment["line"], "场景里找不到碰撞体 “%s”" % assignment["target"])
			continue

		var property_path: String = compiler.map.get(assignment["property"], "")
		if not _has_property(node, property_path.split(":")[0]):
			_add_error(result, assignment["line"], "%s 上没有属性 “%s”" % [node.name, assignment["property"]])
			continue

		# 规则里的值都是数字，属性本身是 bool（enabled / one_way）时先转成 bool
		_write_value(node, property_path, assignment["value"])
	return result


## 把规则算出来的数字写到节点属性上；bool 属性按“非 0 即真”转换。
func _write_value(node: Node, property_path: String, value: float) -> void:
	if typeof(node.get_indexed(property_path)) == TYPE_BOOL:
		node.set_indexed(property_path, value != 0.0)
	else:
		node.set_indexed(property_path, value)


## 收集 root 子树里的可编程碰撞体，返回 {"<物件名>.collision": 碰撞体节点}。
## 物件 = 有直接子碰撞体节点的节点；重名的只保留第一个，并打一条 warning。
static func find_collisions(root: Node) -> Dictionary:
	var found := {}
	if root == null:
		return found
	_collect(root, found)
	return found


## 物件自己的碰撞体：第一个直接子碰撞体节点；不是物件就返回 null。
## 认子节点而不是脚本里的 collision 变量，编辑器里没跑 _ready 时也能用。
static func collision_of(node: Node) -> Node:
	for child in node.get_children():
		if child is CollisionPolygon2D or child is CollisionShape2D:
			return child
	return null


## 规则语言只认勾了 modiferable 的碰撞体（出口默认没勾，所以改不了）
static func is_modifiable(collision: Node) -> bool:
	return collision is CollisionShape and (collision as CollisionShape).modiferable


## 物件身上第一个“可编程”的碰撞体；没有就返回 null
static func modifiable_collision_of(node: Node) -> Node:
	for child in node.get_children():
		if is_modifiable(child):
			return child
	return null


static func _collect(node: Node, found: Dictionary) -> void:
	for child in node.get_children():
		var collision := modifiable_collision_of(child)
		if collision != null:
			var key := "%s.%s" % [child.name, MEMBER]
			if found.has(key):
				push_warning("碰撞体路径重名，只使用第一个: %s" % key)
			else:
				found[key] = collision
		_collect(child, found)


## 读回每个碰撞体的关卡初始值：{碰撞体路径: {属性: 数值}}。
## 既当“哪些属性可写”的白名单，也当表达式里的当前值。
## 第一次见到某个碰撞体时就把它当时的值记成基线，之后一直用这份基线 ——
## 编译永远从关卡初始状态算起，点多少次结果都一样。
func read_baseline_values(collisions: Dictionary) -> Dictionary:
	var values := {}
	if compiler == null:
		return values

	_prune_baseline()
	for name in collisions:
		var node: Node = collisions[name]
		var id := node.get_instance_id()
		if not _baseline.has(id):
			_baseline[id] = _read_properties(node)
		values[name] = (_baseline[id] as Dictionary).duplicate()
	return values


## 把碰撞体恢复成基线值（只恢复规则语言能改的那几个属性）
func restore_baseline(collisions: Dictionary, values: Dictionary) -> void:
	for name in collisions:
		var node: Node = collisions[name]
		var entry: Dictionary = values.get(name, {})
		for property in entry:
			var property_path: String = compiler.map.get(property, "")
			if not property_path.is_empty() and _has_property(node, property_path.split(":")[0]):
				_write_value(node, property_path, entry[property])


func _read_properties(node: Node) -> Dictionary:
	var entry := {}
	for property in compiler.map:
		var property_path: String = compiler.map[property]
		if not _has_property(node, property_path.split(":")[0]):
			continue

		# enabled / one_way 这类 bool 属性在规则语言里也是数字，基线统一存 1.0 / 0.0
		var value: Variant = node.get_indexed(property_path)
		if typeof(value) == TYPE_BOOL:
			entry[property] = 1.0 if value else 0.0
		else:
			entry[property] = float(value)
	return entry


## 关卡换掉后旧节点的基线就没用了，顺手清掉（instance id 不会复用）
func _prune_baseline() -> void:
	for id in _baseline.keys():
		if instance_from_id(id) == null:
			_baseline.erase(id)


func _has_property(object: Object, property: String) -> bool:
	for info in object.get_property_list():
		if info["name"] == property:
			return true
	return false


func _add_error(result: Dictionary, line: int, message: String) -> void:
	result["ok"] = false
	(result["errors"] as Array).append({"line": line, "column": 1, "message": message})
