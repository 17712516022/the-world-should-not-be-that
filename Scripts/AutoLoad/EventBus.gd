extends Node

## 全局事件总线（autoload）。
## 物件之间不互相拿引用，事件都从这里转一手：谁发生、谁需要就自己连信号。

## 视口当前的显示模式：true = 画出碰撞体，false = 只看渲染画面。
## 默认 false（只看画面）：进入关卡时 LevelFlow 会把它按回这个默认值，
## 玩家要对着碰撞体量位置时再自己勾「显示碰撞」。
## 由子视口左上角的“显示碰撞”开关切换；碰撞体和高亮层自己读这个值决定画不画。
## 只影响绘制，不影响物理：关掉后碰撞照常生效。
var collision_display_visible: bool = false

## 碰撞体显示模式变化，参数是切换后的状态。
signal collision_display_changed(visible: bool)

## 有物体进入某个出口/交互区域（Exit 的判定区域）
signal player_enter_exit(body: Node2D)

## 玩家站在交互区域里按下了 interact（默认 E）。
## target 是被交互的物件（比如 Exit 自己的节点），具体做什么由接信号的地方决定。
signal player_interact(body: Node2D, target: Node2D)

## 开关被玩家按 E 切换。is_on 是切换后的状态，switch_node 是开关自己。
signal switch_toggled(is_on: bool, switch_node: Node2D)

## 压力板状态变化：pressed 为真表示有物理物体压上去，body 是触发变化的那一个。
signal pressure_plate_changed(pressed: bool, plate: Node2D, body: Node2D)

## 玩家拾取了钥匙（一关只放一把，不区分编号）。
signal key_picked(key_node: Node2D)

## 玩家碰到伤害区。复活由 Player 自己处理，伤害区不直接改玩家状态。
signal player_hit_hazard(body: Node2D, hazard: Node2D)

## 激发区域开始 / 结束一次激发。zone 是 TriggerZone 自己。
## 只有玩家和 Area2D 能激发，每次激发固定持续 TriggerZone.active_duration（默认 5 秒）。
signal zone_activated(zone: Node2D)
signal zone_deactivated(zone: Node2D)

## 提示牌被靠近，要求显示一段文字。提示牌自己也会画世界内气泡，这个信号留给以后的对话框。
signal hint_requested(text: String, sign_node: Node2D)
