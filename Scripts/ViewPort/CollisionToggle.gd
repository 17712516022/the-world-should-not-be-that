class_name CollisionToggle extends CheckButton

## 子视口左上角的“显示碰撞”开关。
##
## 勾上：碰撞体按 CollisionShape.gd 的绿色填充 / 描边画出来；
## 取消：只留下渲染画面，碰撞本身照常生效——画面和碰撞的错位要玩家自己判断。
##
## 模式存在 EventBus 里：换关后重新实例化的碰撞体、侧边栏高亮层都读同一个值。

func _ready() -> void:
	# 和退出按钮一样不抢焦点：切换完还能直接用 A / D 控制角色
	focus_mode = Control.FOCUS_NONE
	button_pressed = EventBus.collision_display_visible
	toggled.connect(_on_toggled)


func _on_toggled(pressed: bool) -> void:
	AudioManager.play(AudioManager.Sound.UiClick, -8.0)
	EventBus.collision_display_visible = pressed
	EventBus.collision_display_changed.emit(pressed)
