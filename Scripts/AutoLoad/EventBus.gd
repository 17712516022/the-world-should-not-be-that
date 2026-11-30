extends Node

## 全局事件总线（autoload）。
## 物件之间不互相拿引用，事件都从这里转一手：谁发生、谁需要就自己连信号。

## 有物体进入某个出口/交互区域（Exit 的判定区域）
signal player_enter_exit(body: Node2D)

## 玩家站在交互区域里按下了 interact（默认 E）。
## target 是被交互的物件（比如 Exit 自己的节点），具体做什么由接信号的地方决定。
signal player_interact(body: Node2D, target: Node2D)
