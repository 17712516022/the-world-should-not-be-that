class_name CodeCompiler extends Node

## 代码编译器：把文本编译成一组“物件.collision.属性 = 数值”的赋值。
##
## 语法（V1）：一行一条语句，形如
##   Wall_1.collision.position_x += 5
##   Wall_2.collision.scale_x = Ground_1.collision.scale_x * 2
##
##   - 左边固定是 <物件名>.collision.<属性>，物件名就是关卡里那个实例的节点名
##     （Ground_1 / Wall_2 / Exit_1 / Player），collision 固定是这一个字面量
##   - 属性只能是 map 的键：scale_x / scale_y / position_x / position_y / rotation /
##     enabled / one_way
##   - 布尔属性写 true / false，内部按 1 / 0 参与运算（写数字也认）
##   - 运算符 = += -= *= /=，右边是纯算术表达式
##   - 右边的任意 <物件>.collision.<属性> 都当值引用，取的是“当前值”
##   - # 到行尾是注释，空行跳过；一行报错只跳过这一行，其余行继续
##
## 编译期就把 += 之类算成最终值，产物是 <碰撞体路径, 属性, 数值, 行号>，
## 运行时只剩“把值写到节点上”，由 CodeRunner 完成。

## 属性 -> 碰撞体节点上的属性路径（: 表示子属性，比如 scale:x）。
## rotation 绑的是 rotation_degrees，写 90 就是 90 度。
var map: Dictionary = {
	"scale_x" : "scale:x",
	"scale_y" : "scale:y",
	"position_x" : "position:x",
	"position_y" : "position:y",
	"rotation" : "rotation_degrees",
	"enabled" : "enabled",
	"one_way" : "one_way_collision",
}

## 当前行的词法结果和解析位置
var _tokens: Array = []
var _pos: int = 0

## 解析失败的现场，交给调用方拼错误信息
var _failed: bool = false
var _error_column: int = 1
var _error_message: String = ""

## 当前行能用到的值：{碰撞体名: {属性: 数值}}（world 的副本 + 本行之前的赋值）
var _values: Dictionary = {}


## 编译整段代码。
## world 是场景里所有碰撞体的当前值：{碰撞体名: {属性: 数值}}，
## 既当“哪些碰撞体能写”的白名单，也当表达式里引用的当前值。
## 返回 { "ok": bool, "assignments": [{target, property, value, line}], "errors": [{line, column, message}] }
func compile(source: String, world: Dictionary = {}) -> Dictionary:
	var result := {
		"ok": true,
		"assignments": [],
		"errors": [],
	}
	var values: Dictionary = world.duplicate(true)

	var lines := source.split("\n")
	for i in lines.size():
		_compile_line(lines[i], i + 1, values, result)

	result["ok"] = (result["errors"] as Array).is_empty()
	return result


func _compile_line(raw_line: String, line_no: int, values: Dictionary, result: Dictionary) -> void:
	var line := _strip_comment(raw_line)
	if line.strip_edges().is_empty():
		return

	var eq := line.find("=")
	if eq == -1:
		_error(result, line_no, _first_column(line), "缺少赋值运算符，每行要写成 物件.collision.属性 = 表达式")
		return

	# = += -= *= /=, 复合运算符的 = 号前一位是 + - * /
	var op := "="
	var left_text := line.substr(0, eq)
	if eq > 0:
		var previous := line[eq - 1]
		if previous == "+" or previous == "-" or previous == "*" or previous == "/":
			op = previous + "="
			left_text = line.substr(0, eq - 1)
	var op_column := eq + 1 if op == "=" else eq

	# 左边最后一段是属性，前面的整条点链是碰撞体路径（Wall_1.collision）
	var dot := left_text.rfind(".")
	if dot == -1:
		_error(result, line_no, _first_column(left_text), "左边要写成 物件.collision.属性，比如 Wall_1.collision.position_x")
		return

	var target := left_text.substr(0, dot).strip_edges()
	var property := left_text.substr(dot + 1).strip_edges()
	if target.is_empty():
		_error(result, line_no, _first_column(left_text), "“.” 左边缺少物件名")
		return
	if property.is_empty():
		_error(result, line_no, dot + 2, "“.” 右边缺少属性名")
		return

	var column := _first_column(left_text)
	if not values.has(target):
		_error(result, line_no, column, "未知的碰撞体 “%s”，场景里有 %s" % [target, _names(values)])
		return

	var property_column := dot + 1 + _first_column(left_text.substr(dot + 1))
	if not map.has(property):
		_error(result, line_no, property_column, "没有属性 “%s”，只能写 %s" % [property, ", ".join(PackedStringArray(map.keys()))])
		return

	var expression := line.substr(eq + 1)
	_tokens = _lex(expression, eq + 2)
	_pos = 0
	_failed = false
	_values = values

	if _tokens.size() == 1:
		_error(result, line_no, eq + 1, "赋值运算符右边缺少表达式")
		return

	var value: Variant = _parse_sum()
	if _failed:
		_error(result, line_no, _error_column, _error_message)
		return

	var rest: Dictionary = _peek()
	if rest["t"] != "eof":
		_error(result, line_no, rest["col"], "多余的 “%s”" % rest["text"])
		return

	var number := float(value)
	if not is_finite(number):
		_error(result, line_no, eq + 2, "结果超出范围")
		return

	var current: float = float((values[target] as Dictionary).get(property, 0.0))
	var final := number
	match op:
		"+=":
			final = current + number
		"-=":
			final = current - number
		"*=":
			final = current * number
		"/=":
			if number == 0.0:
				_error(result, line_no, op_column, "不能除以 0")
				return
			final = current / number

	if not is_finite(final):
		_error(result, line_no, op_column, "结果超出范围")
		return

	(values[target] as Dictionary)[property] = final
	(result["assignments"] as Array).append({
		"target": target,
		"property": property,
		"value": final,
		"line": line_no,
	})


#region 词法

## 一行切成 token。不认识的东西留成 bad，由解析器在那一位报错。
func _lex(text: String, base_column: int) -> Array:
	var tokens: Array = []
	var i := 0

	while i < text.length():
		var c := text[i]
		if c == " " or c == "\t" or c == "\r":
			i += 1
			continue

		var column := base_column + i

		# 数字：1 / 1.5 / .5 / 1.
		if c.is_valid_int() or (c == "." and i + 1 < text.length() and text[i + 1].is_valid_int()):
			var start := i
			while i < text.length() and (text[i].is_valid_int() or text[i] == "."):
				i += 1
			var literal := text.substr(start, i - start)
			if literal.is_valid_float():
				tokens.append({"t": "num", "v": literal.to_float(), "col": column, "text": literal})
			else:
				tokens.append({"t": "bad", "v": 0.0, "col": column, "text": literal})
			continue

		# 名字，或 物件.collision.属性 这样的点链
		if _is_name_start(c):
			var segments := PackedStringArray()
			while true:
				var segment_start := i
				while i < text.length() and _is_name_char(text[i]):
					i += 1
				segments.append(text.substr(segment_start, i - segment_start))
				if i + 1 < text.length() and text[i] == "." and _is_name_start(text[i + 1]):
					i += 1
					continue
				break
			if segments.size() >= 2:
				var property := segments[segments.size() - 1]
				var target := ".".join(segments.slice(0, segments.size() - 1))
				tokens.append({
					"t": "member",
					"v": {"target": target, "property": property},
					"col": column,
					"text": target + "." + property,
				})
			else:
				tokens.append({"t": "name", "v": segments[0], "col": column, "text": segments[0]})
			continue

		if c == "+" or c == "-" or c == "*" or c == "/" or c == "%":
			tokens.append({"t": "op", "v": c, "col": column, "text": c})
			i += 1
			continue

		if c == "(" or c == ")":
			tokens.append({"t": c, "v": c, "col": column, "text": c})
			i += 1
			continue

		tokens.append({"t": "bad", "v": 0.0, "col": column, "text": c})
		i += 1

	tokens.append({"t": "eof", "v": null, "col": base_column + text.length(), "text": ""})
	return tokens


func _is_name_start(c: String) -> bool:
	return c == "_" or (c.is_valid_identifier() and not c.is_valid_int())


func _is_name_char(c: String) -> bool:
	# 名字内部允许数字，但开头不允许，所以这里是 c.is_valid_int() 而不是 _is_name_start
	return c == "_" or c.is_valid_int() or c.is_valid_identifier()

#endregion

#region 语法（递归下降，按优先级：加减 < 乘除模 < 一元 < 基本项）

func _peek() -> Dictionary:
	return _tokens[_pos]


func _next() -> Dictionary:
	var token: Dictionary = _tokens[_pos]
	if token["t"] != "eof":
		_pos += 1
	return token


func _parse_sum() -> Variant:
	var value: Variant = _parse_product()
	while not _failed and _peek()["t"] == "op":
		var op: String = _peek()["v"]
		if op != "+" and op != "-":
			break
		_next()
		var right: Variant = _parse_product()
		if _failed:
			return null
		if op == "+":
			value = value + right
		else:
			value = value - right
	return value


func _parse_product() -> Variant:
	var value: Variant = _parse_unary()
	while not _failed and _peek()["t"] == "op":
		var op: String = _peek()["v"]
		if op != "*" and op != "/" and op != "%":
			break
		var token: Dictionary = _next()
		var right: Variant = _parse_unary()
		if _failed:
			return null
		if (op == "/" or op == "%") and float(right) == 0.0:
			_fail(token["col"], "不能除以 0")
			return null
		if op == "*":
			value = value * right
		elif op == "/":
			value = value / right
		else:
			value = fmod(value, right)
	return value


func _parse_unary() -> Variant:
	var token: Dictionary = _peek()
	if token["t"] == "op" and (token["v"] == "-" or token["v"] == "+"):
		_next()
		var value: Variant = _parse_unary()
		if _failed:
			return null
		if token["v"] == "-":
			return -value
		return value
	return _parse_primary()


func _parse_primary() -> Variant:
	var token: Dictionary = _peek()
	match token["t"]:
		"num":
			_next()
			return token["v"]
		"member":
			_next()
			var reference: Dictionary = token["v"]
			var target: String = reference["target"]
			var property: String = reference["property"]
			if not _values.has(target):
				_fail(token["col"], "未知的碰撞体 “%s”，场景里有 %s" % [target, _names(_values)])
				return null
			if not map.has(property):
				_fail(token["col"] + target.length() + 1, "没有属性 “%s”，只能写 %s" % [property, ", ".join(PackedStringArray(map.keys()))])
				return null
			return float((_values[target] as Dictionary).get(property, 0.0))
		"name":
			# true / false 是给 enabled、one_way 这类开关属性用的布尔字面量，
			# 编译期就折成 1 / 0，后面和普通数字一样参与运算。
			if token["v"] == "true" or token["v"] == "false":
				_next()
				return 1.0 if token["v"] == "true" else 0.0
			_fail(token["col"], "引用属性要写成 物件.collision.属性，“%s” 后面缺少 “.属性”" % token["text"])
			return null
		"(":
			_next()
			var value: Variant = _parse_sum()
			if _failed:
				return null
			if _peek()["t"] != ")":
				_fail(_peek()["col"], "括号没有闭合")
				return null
			_next()
			return value
		"bad":
			_fail(token["col"], "无法识别的字符 “%s”" % token["text"])
			return null
		"eof":
			_fail(token["col"], "表达式不完整")
			return null
	_fail(token["col"], "这里不该出现 “%s”" % token["text"])
	return null

#endregion

#region 工具

func _fail(column: int, message: String) -> void:
	if _failed:
		return
	_failed = true
	_error_column = column
	_error_message = message


func _names(world: Dictionary) -> String:
	if world.is_empty():
		return "（一个都没有）"
	return ", ".join(PackedStringArray(world.keys()))


func _strip_comment(line: String) -> String:
	var at := line.find("#")
	if at == -1:
		return line
	return line.substr(0, at)


func _first_column(text: String) -> int:
	for i in text.length():
		if text[i] != " " and text[i] != "\t":
			return i + 1
	return 1


func _error(result: Dictionary, line: int, column: int, message: String) -> void:
	(result["errors"] as Array).append({"line": line, "column": column, "message": message})

#endregion
