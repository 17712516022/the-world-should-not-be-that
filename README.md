# 这个世界不应该是这样的

一款以「渲染画面与碰撞逻辑错位」为核心的 2D 平台解谜 / 编程解谜游戏。

玩家扮演一名独立游戏开发者，远程进入一个因引擎更新导致渲染层与碰撞层全面错位的废弃项目。
画面里看到的平台、墙壁、机关是「渲染表现」，真正决定角色能否通过的是隐藏的「碰撞体」，
两者并不一致。玩家要做的不是把错位修回正常，而是利用错位走到出口。

完整设计见 [`Docs/这个世界不应该是这样的_游戏策划案_V0.1.docx`](Docs/这个世界不应该是这样的_游戏策划案_V0.1.docx)。

## 当前进度

概念阶段。已有**角色控制原型**、**关卡物件**、**子视口**、**IDE 界面原型**四块基础；可编辑的碰撞规则已有第一版（见下方「规则语言」），`Scene/Level/level1~5.tscn` 已经按策划案摆出「看得见的墙 / 空气墙 / 墙里的出口 / 碰撞搭桥 / 综合关」五种错位。新增了八个物件（开关 / 钥匙 / 压力板 / 移动平台 / 伤害区 / 提示牌 / 单向平台 / 触发区域）和 `enabled`、`one_way` 两个规则属性，`Scene/Level/demo.tscn` 把八种物件摆在一起，可直接 `F6` 跑。错位目前还是关卡里手工摆的实例覆盖，碰撞层可视化、提示、关卡切换这些外围系统还没做。

IDE 侧边栏已经能用：搜索过滤碰撞体、点一下插入 `物件.collision.`、按住拖进代码区；点中某个碰撞体时，子视口会把它和它的父节点一起框出来。出口、开关支持 `interact`（E）交互；开关 / 压力板 / 钥匙只广播信号，具体联动交给规则或以后的事件系统。

**角色**

| 内容 | 说明 |
| --- | --- |
| `Scripts/Player.gd` | CharacterBody2D，重力 / 左右移动 / 跳跃（土狼时间、跳跃缓冲的计时也在这里） |
| `Scripts/StateMachine/` | 五状态机：Idle / Walk / Run / Jump / Fall |
| `Scripts/PlayerData.gd` | 玩家数值（速度、减速度、跳跃力、土狼时间、跳跃缓冲） |
| `Scripts/AutoLoad/PlayerDataManager.gd` | 数值计算收口，后续加重量、重力修正只改这里 |
| `Scripts/AutoLoad/KeysUnit.gd` | 输入统一收口（A/D 移动、Shift 冲刺、空格跳跃、E 交互），焦点在输入框里时一律当成没按 |

**物件**

| 内容 | 说明 |
| --- | --- |
| `Scene/Props/Ground.tscn` | 地面：`StaticBody2D` + 碰撞体 |
| `Scene/Props/Wall.tscn` | 墙壁：`StaticBody2D` + 碰撞体 |
| `Scene/Props/Exit.tscn` | 出口：`Area2D` + 判定区域，进入时广播事件；判定区里有玩家时按 `interact` 发交互信号 |
| `Scene/Props/Switch.tscn` | 开关：`Area2D`，玩家站在判定区里按 E 切换，发 `switch_toggled`；只广播，不直接操作别的物件 |
| `Scene/Props/PressurePlate.tscn` | 压力板：`Area2D`，玩家 / 移动平台 / 刚体压上去发 `pressure_plate_changed`，静态地形不算 |
| `Scene/Props/Key.tscn` | 钥匙：`Area2D`，碰到即拾取，记到 `PlayerDataManager.has_key` 并消失；一关只放一把 |
| `Scene/Props/MovingPlatform.tscn` | 移动平台：`AnimatableBody2D`，沿 `travel` 往返移动，站上去会被带着走 |
| `Scene/Props/Hazard.tscn` | 伤害区 / 尖刺：`Area2D`，玩家碰到发 `player_hit_hazard`，由玩家自己回到出生点 |
| `Scene/Props/HintSign.tscn` | 提示牌：`Area2D`，玩家靠近自动弹出世界内气泡，离开隐藏；文字在检查器里配 |
| `Scene/Props/OneWayPlatform.tscn` | 单向平台：`StaticBody2D`，默认 `one_way_collision`，规则可写 `one_way = false` 改成双向 |
| `Scene/Props/TriggerZone.tscn` | 触发区域：只有 `Area2D` 判定区，进出广播 `zone_entered` / `zone_exited` |
| `Scripts/Props/*.gd` | 物件脚本，统一以 `collision` 暴露碰撞体 |
| `Scene/CollisionShape.tscn` | 共享的碰撞体场景（`CollisionPolygon2D`），物件里实例化它 |
| `Scene/Level/level0.tscn` | 主场景用的关卡：玩家、地面等物件的摆放，碰撞体形状是这一层的实例覆盖 |
| `Scene/Level/level1~5.tscn` | 按策划案搭的五关：看得见的墙 / 空气墙 / 墙里的出口 / 碰撞搭桥 / 综合关 |
| `Scene/Level/demo.tscn` | 演示关：八种物件各摆一个，玩家、地面、出口齐全，可直接 `F6` 试 |

**其它**

| 内容 | 说明 |
| --- | --- |
| `Scripts/AutoLoad/EventBus.gd` | 全局信号总线：`player_enter_exit`、`player_interact`、`switch_toggled`、`pressure_plate_changed`、`key_picked`、`player_hit_hazard`、`zone_entered` / `zone_exited`、`hint_requested` |
| `Scripts/CollisionShape.gd` | 碰撞多边形的填充 / 描边绘制；`enabled` 属性（底层 `disabled` 取反）供规则语言开关碰撞 |
| `Scene/test.tscn` | 当前主场景 |

**视口**

| 内容 | 说明 |
| --- | --- |
| `Scene/ViewPort/SubViewport.tscn` | 子视口：玩家、地面、`Camera2D` 都跑在 `SubViewport` 里，`SubViewportContainer` 把画面填满右侧面板（随面板尺寸伸缩） |
| `Scene/Player.tscn` 的 `Camera2D` | 挂在玩家下面，`position_smoothing` 跟随 |
| `Scripts/ViewPort/CollisionHighlight.gd` | 高亮覆盖层：侧边栏点中碰撞体时，在子视口里框出它（黄色）和它的父节点（青色） |
| `Scripts/ViewPort/Ruler.gd` | 上沿 / 左沿的世界坐标刻度尺：跟着相机滚，数字就是该刻度对应的世界 x / y，用来量碰撞体大概偏了多少 |
| `Scene/test.tscn` | 主场景：`Control` 根铺满窗口，左侧 IDE、右侧子视口，两块等高对齐 |

**IDE 界面**

| 内容 | 说明 |
| --- | --- |
| `Scene/IDE/IDE.tscn` | IDE 界面：标题栏（含「编译」）/ 代码区 / 底部碰撞体栏 / 状态栏 |
| `Scripts/IDE/CodeEditor.gd` | 代码编辑器：只认 `物件.collision.属性 = 表达式` 这一种语句，负责着色、补齐、输入过滤、自动取焦、行列回写状态栏 |
| `Scripts/IDE/CodeCompiler.gd` | 规则编译器：词法、表达式解析、编译期求值 |
| `Scripts/IDE/CodeRunner.gd` | 在场景里找碰撞体（`<物件名>.collision`），编译后把结果写回节点属性 |
| `Scripts/IDE/CompileButton.gd` | 「编译」按钮：先查错，通过才应用并把按键交给子视口 |
| `Scripts/IDE/CollisionList.gd` | 侧边栏碰撞体列表：搜索过滤、点击插入、拖动到代码区、点中时联动子视口高亮 |
| `Scripts/ViewPort/ExitButton.gd` | 子视口左上角「退出」按钮：把焦点还给代码编辑器 |

## 规则语言

代码区里写的是控制碰撞体的规则，一行一条：

```
Wall_1.collision.position_x += 5
Wall_2.collision.scale_x = Ground_1.collision.scale_x * 2
Wall_1.collision.enabled = false
OneWay_1.collision.one_way = true
```

- 左边固定是 `物件.collision.属性`：`物件` 是关卡里那个实例的节点名（`Ground_1`、`Wall_2`、`Player`……），`collision` 是固定写法，指向该物件自己的碰撞体（侧边栏列出的就是这些路径）；
- 只有碰撞体上勾了 `modiferable` 的物件才会出现在侧边栏、能写进代码：地面 / 墙壁 / 玩家和八个新物件默认勾上，`Exit` 默认不勾（出口是触发区，不让改）；
- 属性有 `scale_x`、`scale_y`、`position_x`、`position_y`、`rotation`（度）、`enabled`、`one_way`；
- `enabled` 控制碰撞体是否生效（写 `true` / `false`，也可以写 1 / 0）：关掉后物件还在画面上，只是不再挡人 / 不再触发；画面不跟着变，这正是有意的错位；
- `one_way` 对应单向平台的原生 `one_way_collision`，改 `false` 就是双向平台；
- 运算符 `=` `+=` `-=` `*=` `/=`，右边是纯算术表达式，可以引用任意碰撞体的当前值；布尔字面量 `true` / `false` 在内部按 1 / 0 参与运算；
- `#` 到行尾是注释；
- 每次编译都从**关卡初始值**算起：同一份代码点多少次结果都一样（`+= 100` 不会越点越大），删掉规则再编译那块碰撞体就回到初始位置；编译失败时不动场景；
- 编辑器只服务这一条语句：着色、补齐都按它的三段来，引号、冒号、大括号这类写不出第二种语句的字符直接打不进去（`#` 之后是注释，可以随便写）；
- 有错不执行：点「编译」时任意一行出错都会留在编辑器、光标跳到第一处错误；全部通过才应用规则并把按键交给子视口。

用 `<物件名>.collision` 而不是碰撞体子节点自己的名字，是因为实例化场景的子节点没法改名：一关里多个 `Ground` 的碰撞体都叫 `GroundCollisionShape`，按节点名写没法区分。物件名是关卡作者自己起的，天然唯一。

## 操作

- 启动后焦点在代码编辑器：此时按键不会传给子视口，角色不动。
- IDE 标题栏的 **编译**：查错 → 应用规则 → 焦点交给子视口，A/D/Shift/空格开始控制角色。
- 子视口左上角的 **退出**：焦点回到代码编辑器，继续写规则。
- 子视口里按 **E**（`interact`）：站在出口判定区域内发 `EventBus.player_interact`；站在开关判定区内切换开关。具体过关反应还没接。
- 钥匙碰到就拾取（不需要按键）；压力板、伤害区、提示牌、触发区域都是自动判定。
- 碰到伤害区会回到关卡出生点，代码和已编译的规则都保留。

## 运行

用 **Godot 4.7（.NET 版）** 打开本目录，按 `F5`。主场景是 `Scene/test.tscn`。

演示关：打开 `Scene/Level/demo.tscn` 按 `F6` 直接跑。八种物件都摆在这一关里，但**直接跑关卡没有 IDE**；想用规则验证 `enabled` 这类属性，把 `Scene/ViewPort/SubViewport.tscn` 里实例化的关卡换成 `demo.tscn`（或把 demo 拖进子视口），再按 `F5`。

单独看 IDE 界面：在编辑器里打开 `Scene/IDE/IDE.tscn` 按 `F6`，代码区可以直接打字。

命令行：

```bash
# 主场景
godot --path .

# 演示关
godot --path . res://Scene/Level/demo.tscn

# 只跑 IDE 界面
godot --path . res://Scene/IDE/IDE.tscn
```

## 目录结构

```
Docs/              设计文档
Scene/             场景
  Props/           地面 / 墙壁 / 出口 + 八个新物件
  Level/           关卡（level0.tscn 主场景用，level1~5.tscn 是策划案的五关，demo.tscn 是物件演示关）
  ViewPort/        子视口场景（SubViewportContainer + SubViewport）
  IDE/             IDE 界面场景
  Player.tscn      玩家
  CollisionShape.tscn  共享碰撞体场景
  test.tscn        当前主场景
Scripts/
  AutoLoad/        自动加载：KeysUnit、PlayerDataManager、EventBus
  Props/           物件脚本（Ground / Wall / Exit / Switch / Key / PressurePlate / MovingPlatform / Hazard / HintSign / OneWayPlatform / TriggerZone）
  StateMachine/    玩家状态机
  IDE/             IDE 脚本（编辑器、编译器、执行器、编译按钮、碰撞体列表）
  ViewPort/        子视口脚本（退出按钮、碰撞体高亮）
  Player.gd        玩家控制
  PlayerData.gd    玩家数值
  CollisionShape.gd 碰撞多边形绘制
icon.svg           项目图标
project.godot      工程配置（输入映射、自动加载、渲染设置）
```

## 约定

**碰撞形状**

- 物件的碰撞体是 `Scene/CollisionShape.tscn` 的实例，类型是 `CollisionPolygon2D`。
- 形状**不由脚本生成**：在关卡场景里实例化物件后，右键实例勾选「可编辑子节点」，选中 `XxxCollisionShape`，用多边形工具手动画点。这套点是关卡场景里的实例覆盖，不会改 `Scene/Props/` 里的原始场景。
- 想让它能被规则语言改，碰撞体上的 `modiferable` 要勾上（`CollisionShape` 脚本里的导出项）；没勾的不会进侧边栏，代码里写了也会报“未知的碰撞体”。
- 关卡里每个物件实例的名字要**在本关内唯一**（`Ground_1`、`Ground_2`、`Wall_1`……）：规则语言用 `<物件名>.collision` 定位碰撞体，重名就分不清了。碰撞体子节点保留 `GroundCollisionShape` 这种原名字，不用管。
- 所有物件脚本统一以 `collision` 暴露碰撞体（`ground.collision` / `wall.collision` / `door.collision`……），脚本不会覆盖你画的多边形。
- 新物件的碰撞体默认都勾了 `modiferable`，全部能进侧边栏、能写规则；不想要就把那个实例的勾去掉。

**物件行为**

- 开关只认玩家、只在 `interact`（E）时切换，发 `switch_toggled(is_on, switch_node)`；它不直接操作别的物件，具体联动交给规则或以后的事件系统。
- 压力板只认玩家 / 移动平台 / 刚体，StaticBody2D 地形不算（否则板子贴着地面会一直处于按下状态）。
- 钥匙一关只放一把，没有 `key_id`；拾取后 `PlayerDataManager.has_key = true`、发 `key_picked`、自己缩小消失。进入新关卡时由 `Player._ready()` 清零。
- 移动平台沿 `travel` 从摆放位置出发往返，`duration` 是单程秒数；规则改的是碰撞体在平台里的偏移，不会和平台自身的位移打架。
- 提示牌靠近自动显示世界内气泡（`PanelContainer` + `Label`），离开隐藏；同时发 `hint_requested(text, sign_node)`，以后接对话框连这个信号。
- 伤害区只广播 `player_hit_hazard`，复活逻辑在 `Player.respawn()`：回出生点、清速度、相机直接跳回、0.5 秒无敌闪烁，代码和已编译规则都不动。
- 单向平台是 `CollisionPolygon2D.one_way_collision = true`，只能从下往上穿过；注意这个属性对 `Area2D` 无效，单向平台必须挂在 `StaticBody2D` 下。
- 触发区域没有任何内置逻辑，进出都发信号，关卡逻辑按 `zone` 节点引用去认它。

**事件**

- 出口进入时发 `EventBus.player_enter_exit(body)`，不要在物件里直接找关卡管理器。
- 站在出口判定区域里按 `interact` 时发 `EventBus.player_interact(body, target)`，`target` 是那个出口节点；只认 `Player`，地面压进判定区不算。
- 开关 / 压力板 / 钥匙 / 伤害区 / 触发区域 / 提示牌都只发各自的事件（见 `EventBus.gd`），不要在物件里互相拿引用。
- 新增事件时统一往 `EventBus.gd` 里加信号，物件只负责 `emit`。

**玩家**

- 状态机：一个状态 = `PlayerStateMachine` 下的一个子节点，在检查器里把 `state` 选成对应枚举值即可，切换只发信号。
- `physics_process` 里先 `move_and_slide()` 再跑状态机，这样状态读到的 `is_on_floor()` 是当帧结果。
- 起跳判定在 `Player._player_jump()`，只看两个窗口：土狼时间（离开地面后还能跳）和跳跃缓冲（落地前提前按），都从 `PlayerData.coyote_time` / `jump_buffer_time` 读，默认 0.2 秒，不要在别处写死。
- 出生点就是 `Player._ready()` 时的 `global_position`，没有单独的出生点物件；想改复活位置就改关卡里玩家实例的坐标。
- `Player.respawn()` 只把角色放回去，不重载场景，所以代码和已编译的规则都保留；再次编译时规则仍然从关卡初始值算起。

**子视口**

- `SubViewport` 是独立的 `World2D`：玩家、地面、相机必须放在同一个 `SubViewport` 里，只把玩家拖进去而地面留在外面会直接掉穿。
- 相机挂在 `Player/Camera2D`，`SubViewport.size` 就是相机的可视范围；想改取景调 `zoom` 或改视口尺寸。
- 容器 `stretch = true` 时子视口尺寸跟容器走，不要手填 `SubViewport.size`。
- 刻度尺 `UI/Ruler` 画在子视口上面的 UI 层，世界坐标从子视口的 `canvas_transform` 反算，不依赖 `Camera2D` 节点：改 `zoom`、加相机限制都不用动它。刻度间隔会按缩放自动在 50/100/200/500…… 之间换，零刻度用黄色标出来。

**IDE 界面**

- 代码区是真正的 `CodeEdit`：视觉（字体、行距、行号、当前行高亮）配在场景里，行为（着色、自动补齐、自动取焦、状态栏行列、输入过滤）在 `Scripts/IDE/CodeEditor.gd`。
- 侧边栏列出 `level` 组里所有带碰撞体的物件，名字是 `<物件名>.collision`（`CodeRunner.find_collisions()` 扫描，和代码里能写的路径、自动补齐的候选是同一份数据）；点中某一行会把碰撞体节点交给 `Scripts/ViewPort/CollisionHighlight.gd` 画高亮。
- 主体 `Layout/Body` 是竖排：上面代码区，下面 180px 高的碰撞体栏（`Sidebar`）；想换回左右排就把它改成 `HBoxContainer` 并调整两侧的 `size_flags`。
- 写代码时按键不进子视口：`KeysUnit.is_typing()` 检测焦点是否在文本输入框里，是就返回空输入。所以切换靠「编译 / 退出」两个按钮，不靠快捷键。

**版本管理**

- `*.gd.uid` 要提交，不要加进 `.gitignore`。
- `.godot/` 是编辑器缓存，不入库。

## 许可

[MIT](LICENSE)
