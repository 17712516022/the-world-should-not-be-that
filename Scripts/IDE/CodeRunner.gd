class_name CodeRunner extends Node

## 代码执行器：在场景里找碰撞体，编译代码，再把结果写回去。
##
## 用法：
##   var runner := CodeRunner.new()
##   var result := runner.run(editor.text, level_root)
##   if not result.ok: 把 result.errors 里的 line / column / message 显示出来
##
## “碰撞体”指 root 子树里的 CollisionPolygon2D / CollisionShape2D，
## 代码里的名字就是节点的 name（GroundCollision_1 这种）。

## 编译器。留空时 run() 会自动建一个，建好后复用。
var compiler: CodeCompiler


## 编译 + 执行。返回 { "ok", "assignments", "errors" }，
## 编译错误和写属性时的错误格式一致，都带 line / column / message。
func run(source: String, root: Node) -> Dictionary:
	if compiler == null:
		compiler = CodeCompiler.new()
		add_child(compiler)

	var collisions := find_collisions(root)
	var result := compiler.compile(source, read_values(collisions))
	if not result["ok"]:
		return result

	for assignment in result["assignments"]:
		var node: Node = collisions.get(assignment["target"])
		if node == null:
			_add_error(result, assignment["line"], "场景里找不到碰撞体 “%s”" % assignment["target"])
			continue

		var property_path: String = compiler.map.get(assignment["property"], "")
		if not _has_property(node, property_path.split(":")[0]):
			_add_error(result, assignment["line"], "%s 上没有属性 “%s”" % [node.name, assignment["property"]])
			continue

		node.set_indexed(property_path, assignment["value"])
	return result


## 收集 root 子树里的碰撞体，返回 {节点名: 节点}。
## 重名的只保留第一个，并打一条 warning。
func find_collisions(root: Node) -> Dictionary:
	var found := {}
	if root == null:
		return found
	_collect(root, found)
	return found


func _collect(node: Node, found: Dictionary) -> void:
	if node is CollisionPolygon2D or node is CollisionShape2D:
		if found.has(node.name):
			push_warning("碰撞体重名，只使用第一个: %s" % node.name)
		else:
			found[node.name] = node

	for child in node.get_children():
		_collect(child, found)


## 读回每个碰撞体的当前值：{节点名: {属性: 数值}}，既当白名单也当表达式里的当前值。
func read_values(collisions: Dictionary) -> Dictionary:
	var values := {}
	if compiler == null:
		return values

	for name in collisions:
		var node: Node = collisions[name]
		var entry := {}
		for property in compiler.map:
			var property_path: String = compiler.map[property]
			if _has_property(node, property_path.split(":")[0]):
				entry[property] = float(node.get_indexed(property_path))
		values[name] = entry
	return values


func _has_property(object: Object, property: String) -> bool:
	for info in object.get_property_list():
		if info["name"] == property:
			return true
	return false


func _add_error(result: Dictionary, line: int, message: String) -> void:
	result["ok"] = false
	(result["errors"] as Array).append({"line": line, "column": 1, "message": message})
