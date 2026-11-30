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


# 离开地面后还能起跳的宽限时间（秒）
func get_coyote_time(player_data : PlayerData) -> float:
	return player_data.coyote_time


# 落地前提前按跳的缓冲时间（秒）
func get_jump_buffer_time(player_data : PlayerData) -> float:
	return player_data.jump_buffer_time


# 以后要加重量、气球之类的重力修正，只改这里
func get_gravity(player_data : PlayerData, base_gravity : Vector2) -> Vector2:
	return base_gravity


# --- 关卡进度 ---

## 当前关卡有没有拿到钥匙。一关只放一把钥匙，进关卡时由 Player._ready() 清零。
var has_key : bool = false


## 进入新关卡时调用（Player 在 _ready 里统一调，所有关卡都有玩家）
func reset_level_progress() -> void:
	has_key = false


## 拾取钥匙（Key 物件调用）
func pick_key() -> void:
	has_key = true
