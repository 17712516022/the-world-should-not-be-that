class_name PlayerData
extends Node

@export_group("移动")
## 普通移动速度。
@export var walk_speed : float = 300.0
## 冲刺速度（按住 Sprint）。
@export var run_speed : float = 520.0
## 松手后的减速度（像素/秒²）。越大停得越快，越小越滑。
@export var deceleration : float = 3000.0
@export var jump_force : float = -600.0

@export_group("手感窗口")
@export var coyote_time : float = 0.2
@export var jump_buffer_time : float = 0.2
