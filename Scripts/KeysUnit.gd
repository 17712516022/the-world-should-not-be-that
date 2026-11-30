extends Node

# --- 通用读取（给一次性按键、扩展新动作用）---
func is_pressed(action : String) -> bool:
	return Input.is_action_pressed(action)

func is_just_pressed(action : String) -> bool:
	return Input.is_action_just_pressed(action)

func is_just_released(action : String) -> bool:
	return Input.is_action_just_released(action)

func axis(negative_action : String, positive_action : String) -> float:
	return Input.get_axis(negative_action, positive_action)

# --- 语义化读取（游戏逻辑优先用这些）---
func get_move_axis() -> float:
	return Input.get_axis("WalkLeft","WalkRight")

func is_sprinting() -> bool:
	return Input.is_action_pressed("Sprint")

func wants_jump() -> bool:
	return Input.is_action_just_pressed("Jump")
