extends Node

## 玩家数值的一切计算都在这里（autoload：PlayerDataManager）。
## 数值本身放在 PlayerData 节点里，这里只负责读它、算完返回。

# --- 读数值 ---
func get_walk_speed(player_data : PlayerData) -> float:
	return player_data.walk_speed


func get_move_speed(player_data : PlayerData, sprinting : bool) -> float:
	return player_data.run_speed if sprinting else player_data.walk_speed


# 松手后的减速度（每秒）。调用方要乘 delta，别写成每帧定值
func get_deceleration(player_data : PlayerData) -> float:
	return player_data.deceleration


func get_jump_velocity(player_data : PlayerData) -> float:
	return player_data.jump_force


# 以后要加重量、气球之类的重力修正，只改这里
func get_gravity(player_data : PlayerData, base_gravity : Vector2) -> Vector2:
	return base_gravity
