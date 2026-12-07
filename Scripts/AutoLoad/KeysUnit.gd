extends Node

## 焦点在文本输入框（代码编辑器的 CodeEdit / TextEdit、LineEdit）里时，
## 游戏输入一律当成没按：写代码按 A / D / 空格 不会把子视口里的角色带跑。
## 看不见的输入框不算（比如 IDE 被收起）：那时没有人在打字，按键还是给角色。
func is_typing() -> bool:
	if not is_inside_tree():
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if focused == null or not focused.is_visible_in_tree():
		return false
	return focused is LineEdit or focused is TextEdit

# --- 通用读取（给一次性按键、扩展新动作用）---
func is_pressed(action : String) -> bool:
	if is_typing():
		return false
	return Input.is_action_pressed(action)

func is_just_pressed(action : String) -> bool:
	if is_typing():
		return false
	return Input.is_action_just_pressed(action)

func is_just_released(action : String) -> bool:
	if is_typing():
		return false
	return Input.is_action_just_released(action)

func axis(negative_action : String, positive_action : String) -> float:
	if is_typing():
		return 0.0
	return Input.get_axis(negative_action, positive_action)

# --- 语义化读取（游戏逻辑优先用这些）---
func get_move_axis() -> float:
	if is_typing():
		return 0.0
	return Input.get_axis("WalkLeft","WalkRight")

func is_sprinting() -> bool:
	if is_typing():
		return false
	return Input.is_action_pressed("Sprint")

func wants_jump() -> bool:
	if is_typing():
		return false
	return Input.is_action_just_pressed("Jump")

func wants_shoot() -> bool:
	if is_typing():
		return false
	return Input.is_action_just_pressed("Shoot")
