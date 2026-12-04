class_name OpenIDEWindowButton extends Button

## 子视口左上角的「打开 IDE」：IDE 收起之后才出现，按一下把它放回来。
##
## 开关 IDE 的是组 ide_window 里的 IDEWindow（Scene/IDE/IDE.tscn 的根节点）；
## 收起 / 放回时它顺手改这里的 visible，按钮自己不用记状态。

func _ready() -> void:
	# 和退出 / 显示碰撞一样不抢焦点：点完还能直接用 A / D 控制角色
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	AudioManager.play(AudioManager.Sound.UiClick, -8.0)
	var ide := get_tree().get_first_node_in_group("ide_window") as IDEWindow
	if ide != null:
		ide.open()
