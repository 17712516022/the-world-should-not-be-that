# 这个世界不应该是这样的

一款以「渲染画面与碰撞逻辑错位」为核心的 2D 平台解谜 / 编程解谜游戏。

玩家扮演一名独立游戏开发者，远程进入一个因引擎更新导致渲染层与碰撞层全面错位的废弃项目。
画面里看到的平台、墙壁、机关是「渲染表现」，真正决定角色能否通过的是隐藏的「碰撞体」，
两者并不一致。玩家要做的不是把错位修回正常，而是利用错位走到出口。

完整设计见 [`Docs/这个世界不应该是这样的_游戏策划案_V0.2.docx`](Docs/这个世界不应该是这样的_游戏策划案_V0.2.docx)（V0.1 作为初稿存档保留）。

## 当前进度

概念阶段。已有**角色控制原型**、**关卡物件**、**子视口**、**IDE 界面原型**四块基础；可编辑的碰撞规则已有第一版（见下方「规则语言」）。`Scene/Level/level1~4.tscn` 是四关教学：第一关教 `position`，第二关 `rotation`，第三关 `scale`，第四关 `enabled` + `one_way`（原第五关「综合」已停用，第四关之后直接接 `Level6`）。关卡顺序已经接上：站在出口里按 **E** 进下一关，换关时自动清空代码区。新增了十一个物件（开关 / 开关门 / 钥匙 / 压力板 / 压力门 / 移动平台 / 伤害区 / 提示牌 / 单向平台 / 激发区域 / 激发门）和 `enabled`、`one_way` 两个规则属性，`Scene/Level/demo.tscn` 把其中八种摆在一起（两种门都没摆），可直接 `F6` 跑。角色碰到伤害区会先原地播 Die、喷一圈 GPU 粒子并震一下相机，0.5 秒后才回出生点。

IDE 侧边栏已经能用：搜索过滤碰撞体、点一下在子视口里高亮、按住拖进代码区插入 `物件.collision.`；点中某个碰撞体时，子视口会把它和它的父节点一起框出来。出口、开关支持 `interact`（E）交互；开关 / 压力板 / 钥匙只广播信号。**开关 → 开关门**这条联动由 autoload `AutoWiring` 自动接上（关卡里不用写脚本），其余联动交给关卡自己的接线脚本（`Scene/Level/demo.tscn` 的 `Scripts/Levels/DemoWiring.gd` 是范例）。

美术上做了一轮替换：占位精灵已经全部换掉，出口 / 伤害区 / 提示牌 / 激发区域改用 `AnimatedSprite2D` 播素材表里的帧。新增 `Scene/BackGround/background.tscn` 当关卡背景（`TileMapLayer`，TileSet 存在 `Theme/background.tres`），`level1` 里挂在 `Parallax2D` 下做 0.7 倍视差；钥匙改用 `Shader/Key.gdshader` 在顶点上按欧拉角翻转。

IDE 界面刚做过一轮视觉重做：整块换成 1-bit 终端窗口（奶油白发丝框 + 暗红标题栏 / 状态栏 + 近黑代码区），配色取自 `Asserts/UI/` 的界面素材包，和关卡美术同一套调色板。点「编译」现在会先播一段过场（`VFX/`）：扫描线扫过代码区，出错时屏幕震动 + 大红叉 + 状态栏连闪，通过时绿色辉光扩散 + 绿勾。文字统一换成两个像素字体（`Theme/font_ui.tres` / `Theme/font_code.tres`），代码区用英文像素字，其余用中文像素字。

11 个面板的底板收进了 `Theme/ide_panels.tres`，用 10 个类型变体区分窗框 / 标题栏 / 菜单栏 / 标签条 / 代码区 / 侧栏 / 状态栏 / 窗口按钮；代码区和侧栏另叠一层 16px / 8px 的点线格纹。色阶是四层往上抬（底背景 → 标签条 → 窗框 → 菜单栏），当前标签和关闭按钮翻成奶油白底反白字。子视口的底板、HUD 按钮 / 开关和暂停菜单也收进了 `Theme/viewport_panels.tres`，配色同一套，按钮不再是引擎默认的灰底。

现在有了标题场景（`Scene/Title/Title.tscn`），主场景也从 `test.tscn` 换成了它：左边代码区把标题逐字写成几条规则，右边子视口里角色一直往传送门跑，大字标题带着 `+8, -6` 的绿色碰撞框；选「开始游戏」先扫一遍屏 + 绿光，再进第一关。`F5` 从标题开始。

标题菜单现在会读档：有存档时第一项是**继续游戏**，直接回到存档那一关；**开始游戏**从第一关重开并覆盖旧进度。存档只记当前关卡（`Scripts/AutoLoad/SaveManager.gd` → `user://save.cfg`），由 `LevelFlow` 在每次进关时写入。子视口面板右上角新增**设置**：点开暂停整棵树，可以返回游戏、回到标题，或调总 / 音乐 / 音效三条音量滑条。

关卡里按 **F** 能打子弹：子弹没有素材，形状全在 `Shader/Bullet.gdshader` 里按 UV 算（锥形弹身 + 白热芯 + 尾焰），沿当前朝向直线飞；撞到地面 / 墙 / 门这类物理体时在弹头顶端爆开（`Shader/BulletBurst.gdshader`：中心白热 + 冲击环 + 两圈火花）并消失，穿过出口 / 钥匙 / 开关这些判定区域时不生效也不消失。发射和命中各有一声音效（`Sound.Shoot` / `Sound.BulletHit`）。

「显示碰撞」从免费开关改成了带冷却的**探针**：每次亮 4 秒，之后冷却 14 秒（**跨关保留**，开局默认就在冷却里），**不限制次数**，点下去整屏闪一下（`VFX/collision_peek_fx.gdshader` 的加色叠加），碰撞体从过曝的亮绿慢慢消失，首尾各一声音效。想看某个具体物件时不走这条冷却——在 IDE 侧边栏点中它，那一个就一直显示着。理由和细节见下方「碰撞显示」。

地面换了材质：`Shader/Ground.gdshader` 给那条 16px 高的地形条带做出厚度（上沿亮边往下渐隐、下沿压暗 + 1px 暗红描边），碰撞体不动，纯表现。IDE 右沿的分隔条也能左右拖了，拖完的分栏在收起 / 放回后保持（见「IDE 界面」）。

标题菜单加了**关卡选择**：左边一列把 36 关按「编号 + 关卡名」排下来（可上下滚），右边一块显像管实时渲染鼠标停住的那一关，鼠标不在任何一行上就显示一个 340px 的大问号——问号也画在显像管里，和关卡吃同一套 CRT。预览平时不重画，只在换关 / 尺寸变化时画一帧，画完把画面抓成贴图缓存起来，来回悬停同一关就只是换一张图；场景也按关号自己留一份，不然 `ResourceLoader` 会把没人引用的 `PackedScene` 丢掉、每次悬停都重新解析（`Scripts/Title/LevelSelect.gd`）。换关时先撒一层雪花再露出来。菜单和面板的底板 / 按钮不再用代码画的色块，改成从 `Asserts/UI/1Bit_UI_pack_byBatuhan/` 里切出来的贴图（`Theme/onebit_ui_panels.tres`，见下方「素材 UI 主题」）。

子视口那块画面套了一层老旧电视的味：`Shader/CRT.gdshader` 把画面往中间鼓起来（鱼眼）再叠两层栅格算出摩尔纹，扫描线 / 色差 / 光晕 / 暗角都压得很轻，不影响拿肉眼量碰撞体。关卡选择面板的预览也挂了同一个材质，所以选关时看到的就是进关后的样子。

每次进关都会在子视口中央**报一次关卡名**（`VFX/LevelTitleVFX.gd`）：小字「第 N / 36 关」+ 大字关卡名，0.22 秒从下方浮上来、停 1.5 秒、再用 1.15 秒边淡出边往上飘一点。开始游戏 / 继续游戏 / 关卡选择 / 按 E 过关 / 暂停菜单的重启关卡都走 `LevelFlow._announce()` 这一处，所以五条路径报幕的样子完全一样；从标题进关时它压在落地过场下面，等雪花锁相收尾再浮，不会在噪点里闪一下；换关要溶解时先把名字收掉，不让它盖在溶解层上面。

子视口顶部的四个按钮（退出 / 显示碰撞 / 打开 IDE / 设置）收进了一条 HUD 条（`MarginContainer` + `PanelContainer`，中间用素材条隔开），图标换成从 1-bit UI 包里切出来的 `Sliced/icon_hud_*.png`。工程现在用 **Godot 4.8** 打开（`project.godot` 的 `config/features` 已升到 4.8，引擎顺手把输入映射重排成了多行）。

**角色**

| 内容 | 说明 |
| --- | --- |
| `Scripts/Player.gd` | CharacterBody2D，重力 / 左右移动 / 跳跃（土狼时间、跳跃缓冲的计时也在这里），按 F 从 `BulletPosition` 打一发子弹 |
| `Scene/PlayerSpawner.tscn` + `Scripts/Levels/PlayerSpawner.gd` | 玩家生成器：关卡里已经手摆 `Player` 就不再生成，否则在标记位置生成；出生 / 复活点始终是它的坐标 |
| `Scripts/StateMachine/` | 六状态机：Idle / Walk / Run / Jump / Fall / Dead（Dead 负责死亡表现、计时和触发复活） |
| `Scripts/PlayerData.gd` | 玩家数值（速度、减速度、跳跃力、土狼时间、跳跃缓冲） |
| `Scripts/AutoLoad/PlayerDataManager.gd` | 数值计算收口，后续加重量、重力修正只改这里 |
| `Scripts/AutoLoad/KeysUnit.gd` | 输入统一收口（A/D 移动、Shift 冲刺、空格跳跃、E 交互、F 发射），焦点在输入框里时一律当成没按 |

**物件**

| 内容 | 说明 |
| --- | --- |
| `Scene/Props/Ground.tscn` | 地面：`StaticBody2D` + 碰撞体；精灵是 16x32 地形条带平铺 |
| `Scene/Props/Wall.tscn` | 墙壁：`StaticBody2D` + 碰撞体；精灵是素材表里的青灰地形块 |
| `Scene/Props/Exit.tscn` | 出口：`Area2D` + 判定区域，进入时广播事件；判定区里有玩家时按 `interact` 发交互信号；需要钥匙的出口打开 `requires_key`，没拿到钥匙时按 E 只红闪抖动、不广播交互；精灵是 `Fireworks.png` 里的传送门动画（`default` 循环，另有 `Fade` 回放） |
| `Scene/Props/Switch.tscn` | 开关：`Area2D`，玩家站在判定区里按 E 切换，发 `switch_toggled`；只广播，不直接操作别的物件；精灵是齿轮图标 |
| `Scene/Props/SwitchDoor.tscn` | 开关门：`AnimatableBody2D`，默认关着挡路，`set_open()` 后整块沿 `open_offset` 滑动让路；碰撞体跟着门体一起走、全程生效，不靠开关碰撞放行；`duration` / `starts_open` / `switch_name` 在检查器里调；碰撞体 `modiferable = false`，规则语言拿不到它 |
| `Scene/Props/PressurePlate.tscn` | 压力板：`Area2D`，判定区里有物理碰撞就发 `pressure_plate_changed`；玩家 / 移动平台 / 刚体 / `Wall` 这类静态块都算（所以用规则把墙的碰撞体挪进来也能压住），只有 `Ground` 不算；精灵是金属条带，按下时整块下沉 |
| `Scene/Props/PressureDoor.tscn` | 压力门：压力板的配套物件，`AnimatableBody2D`，默认关着挡路，`set_pressed()` 后沿 `open_offset` 滑动让路；`open_when_pressed` 默认压住就开，改成 `false` 就是压住反而关上；碰撞体跟着门体一起走、全程生效；`duration` / `starts_open` / `plate_name` 在检查器里调；碰撞体 `modiferable = false`，规则语言拿不到它 |
| `Scene/Props/Key.tscn` | 钥匙：`Area2D`，碰到即拾取，记到 `PlayerDataManager.has_key` 并消失；一关只放一把；精灵用 `Shader/Key.gdshader` 绕 Y 轴翻面 |
| `Scene/Props/MovingPlatform.tscn` | 移动平台：`AnimatableBody2D`，沿 `travel` 往返移动，站上去会被带着走；`moving` 控制启停，可被开关这类信号通过 `set_moving()` 联动；精灵是 `Environment.png` 里 80x80 的黄铜平台块 |
| `Scene/Props/Hazard.tscn` | 伤害区 / 尖刺：`Area2D`，玩家碰到发 `player_hit_hazard`，由玩家自己播死亡表现后回到出生点；精灵是 `Enemies.png` 里的尖刺动画（16x32） |
| `Scene/Props/HintSign.tscn` | 提示牌：`Area2D`，玩家靠近自动弹出世界内气泡，离开隐藏；文字不写在场景里，填 `hint_id` 从 autoload `Text`（`Data/Text.gd`）取；精灵是 `Enemies.png` 里的告示牌动画 |
| `Scene/Props/OneWayPlatform.tscn` | 单向平台：`StaticBody2D`，默认 `one_way_collision`，规则可写 `one_way = false` 改成双向；精灵是 `Environment.png` 里 80x80 的木质平台块 |
| `Scene/Props/TriggerZone.tscn` | 激发区域：`Area2D` 判定区，玩家或别的 `Area2D` 进来就算一次激发，每次激发固定持续 `active_duration`（默认 5 秒）后自动解除，广播 `zone_activated` / `zone_deactivated`；激发期间播 `active`、解除回到 `default`；地面 / 墙 / 平台这类物理体不算激发；精灵是 `Enemies.png` 里的眼睛 |
| `Scene/Props/TriggerDoor.tscn` | 激发门：激发区的配套物件，`AnimatableBody2D`，默认关着挡路，激发区一激发就沿 `open_offset` 抬起，激发结束（默认 5 秒）再落回来；`duration` / `starts_open` / `zone_name` 在检查器里调；碰撞体跟着门体一起走、全程生效；碰撞体 `modiferable = false`，规则语言拿不到它 |
| `Asserts/Retro-Lines-16x16/Sliced/` | 从素材表裁出的 16x32 可平铺条带（地面 / 单向 / 移动平台 / 压力板），供 `TextureRect` 平铺 |
| `Scripts/Props/*.gd` | 物件脚本，统一以 `collision` 暴露碰撞体 |
| `Scene/CollisionShape.tscn` | 共享的碰撞体场景（`CollisionPolygon2D`），物件里实例化它 |
| `Scene/Level/level0.tscn` | 最早的主场景关卡，现在没有地方实例化它，留着当参考 |
| `Scene/Level/level1~4.tscn` | 四关教学：position / rotation / scale / enabled + one_way（关卡顺序见下方「关卡」；第 4 关之后直接接 `Level6`） |
| `Scene/Level/demo.tscn` | 演示关：八种物件各摆一个，玩家、地面、出口齐全，可直接 `F6` 试 |
| `Scene/BackGround/background.tscn` | 关卡背景：`TileMapLayer`（`scale = 2`），TileSet 存成外部资源，铺的是 `Environment.png` 的地形块和树 |
| `Theme/background.tres` | 背景用的 `TileSet`：一个 atlas 源 + 地形集 + 54 个存好的图案（Patterns），盖同一片草地 / 树时直接刷图案 |
| `Shader/Key.gdshader` | 钥匙用的 `canvas_item` 着色器：顶点阶段按 `rotate_x` / `rotate_y` / `rotate_z` 绕三轴旋转，`pivot` 是局部像素坐标 |

**子弹**

| 内容 | 说明 |
| --- | --- |
| `Scene/bullet.tscn` | 子弹：`Area2D` + `Sprite2D`（`icon.svg` 缩到 32×32，挂 `Bullet.gdshader`）+ `CollisionShape2D`（16×7 的矩形，向右偏 1px 对准弹头）；没有单独画素材，形状全在着色器里 |
| `Scripts/Bullet.gd` | 沿本地 +X 以 `speed` 直线飞，撞到**物理体**（`body_entered`）就炸开并 `queue_free()`；**区域**（`Area2D` 的出口 / 钥匙 / 开关 / 压力板 / 伤害区 / 提示牌）直接穿过去，不触发它们；只有激发区域会把它算成一次激发（`TriggerZone` 认 `Area2D`），同样不拦它；飞满 `lifetime`（默认 1.8 秒）也自己回收；`launch(dir)` 设方向，`_spawn_burst()` 在弹头顶端生成爆开，`Player` 自己跳过（刚出膛时判定框还压在身上） |
| `Shader/Bullet.gdshader` | 子弹本体的着色器：UV 算出来的锥形弹身 + 白热芯 + 尾焰 + 外圈辉光，`pulse_speed` / `flicker` 做脉动，颜色和形状都是 uniform，换任意方形贴图效果一样 |
| `Scene/bullet_burst.tscn` + `Scripts/BulletBurst.gd` | 撞到物理体时的那一记爆开：`Sprite2D` + `BulletBurst.gdshader`，脚本复制一份材质、随机 `seed` / 旋转 / `burst_scale`，把 `progress` 0→1 推 `DURATION`（0.34 秒）后自毁 |
| `Shader/BulletBurst.gdshader` | 爆开着色器：中心白热一闪 + 冲击环外扩 + 两圈火花（外层长而稀、内层短而密，带随机空档），`progress` 0 刚炸开、1 收干净，越到后面火花从奶白退成暖红 |
| `Scene/Player.tscn` 的 `BulletPosition` | 枪口 `Marker2D`（`(0, -6)`），`Player._shoot()` 把子弹放在这里 |

**其它**

| 内容 | 说明 |
| --- | --- |
| `Scripts/AutoLoad/EventBus.gd` | 全局信号总线：`player_enter_exit`、`player_interact`、`switch_toggled`、`pressure_plate_changed`、`key_picked`、`player_hit_hazard`、`zone_activated` / `zone_deactivated`、`hint_requested` |
| `Scripts/AutoLoad/AutoWiring.gd` | 自动接线：`switch_toggled` → 开关门 `set_open()`，`pressure_plate_changed` → 压力门 `set_pressed()`；每扇门填了 `switch_name` / `plate_name` 就只认那个开关 / 压力板，留空则取本关离门最近的那个；关卡不用再写接线脚本，配对是信号发出时现算的，换关、动态加删物件都不用重新注册 |
| `Scripts/AutoLoad/SaveManager.gd` | 关卡存档：只记当前关卡序号 + 场景路径，存 `user://save.cfg`；标题用它决定「继续游戏」出不出现、从哪一关进；`LevelFlow` 每次进关时写档 |
| `Data/Text.gd` | 全局文本表（autoload `Text`）：所有提示牌文字在 `HINTS`，状态栏 / 交互提示在 `MESSAGES`，都用 `Text.hint(&"key")` / `Text.message(&"key")` 取；改文案只动这一个文件 |
| `Scripts/CollisionShape.gd` | 碰撞多边形的填充 / 描边绘制（探针没亮、又不是 IDE 里选中的那个时跳过，判断统一走 `EventBus.is_collision_shown()`）；`enabled` 属性（底层 `disabled` 取反）供规则语言开关碰撞 |
| `Scene/test.tscn` | 游戏本体：左侧 IDE、右侧子视口；标题的「开始游戏」进来后从第一关开始 |

**视口**

| 内容 | 说明 |
| --- | --- |
| `Scene/ViewPort/SubViewport.tscn` | 子视口：玩家、地面、`Camera2D` 都跑在 `SubViewport` 里，`SubViewportContainer` 把画面填满右侧面板（随面板尺寸伸缩） |
| `Scene/BackGround/viewport_background.tscn` | 关卡背景：`BaseColor` 垫底色，`Pattern` 是 `TextureRect` + `VFX/bg_pattern_scroll.gdshader`（采样坐标用 `fract` 折回，纹样铺满面板、无限平铺），`Scripts/ViewPort/ViewportBackground.gd` 每帧推 `scroll`：自己匀速滚 + 跟随本视口相机做视差；换图案改实例里 `Pattern` 的 `texture`，格子大小 / 颜色 / 速度 / 视差都是根节点上的导出属性 |
| `Scene/BackGround/title_background.tscn` | 标题专用背景：和关卡背景分开一份，仍是旧的 `AnimationPlayer` 横移（每 90 秒一格、无缝循环），保证标题画面维持原样 |
| `Scene/BackGround/background.tscn` | 远景装饰层（`TileMapLayer`，图案来自 `Theme/background.tres`）：关卡里作为 `Parallax2D` 的子节点实例化两次——`FarBackground`（`scroll_scale = 0.4`，`modulate` 压到 0.33/0.35/0.35 更暗，子节点 `position` 偏移 `(-77, 43)` 错开图案，排在近景之前所以先画）和 `Background`（`scroll_scale = 0.7`，0.58 灰度） |
| 用到背景的地方 | 每个关卡场景里一个 `ScreenBackground`（`CanvasLayer`，`layer = -10`）+ `viewport_background.tscn` 实例，换关时跟着关卡一起换；其上是两层 `background.tscn` 视差层（远 0.4 / 近 0.7）。标题的预览子视口用的是 `title_background.tscn` |
| `Scene/Player.tscn` 的 `Camera2D` | 挂在玩家下面，`position_smoothing` 跟随 |
| `Scripts/ViewPort/CollisionHighlight.gd` | 高亮覆盖层：侧边栏点中碰撞体时，在子视口里框出它（6px 近黑底衬 + 3px 黄色亮线，关抗锯齿）和它的父节点（青色 2px）；亮线有呼吸、轮廓上有跑动的小方点；父节点的 `Sprite2D` / `Polygon2D` / `TextureRect` 都算可见范围。跟着 `EventBus.inspect_target` 走，不看探针：选中的那个不限次数 |
| `Scripts/ViewPort/CollisionToggle.gd` | 子视口左上角「显示碰撞」按钮，同时是带冷却的**探针**：点一下亮 4 秒，然后冷却 14 秒，不限制次数；冷却中按钮置灰、文字逐秒倒计时（`显示碰撞 7s`）。状态在 `EventBus` 里（`use_peek()` / `reset_peek()` / `peek_cooldown_left`），按钮只负责触发和跟随，探针熄灭时用 `set_pressed_no_signal` 回弹，不放提示音 |
| `Scripts/ViewPort/Ruler.gd` | 上沿 / 左沿的世界坐标刻度尺：跟着相机滚，数字就是该刻度对应的世界 x / y，用来量碰撞体大概偏了多少 |
| `Scripts/LevelFlow.gd` | 关卡顺序：站在出口里按 E 换下一关，换关时先用方块溶解盖住子视口面板，全黑那一帧替换 `level` 节点，再从中间长回来并清空代码区；`restart_level()` 供暂停菜单的「重启关卡」用，同一段过场把当前关换成新实例；进入关卡时把焦点交给子视口（`gui_release_focus`），并把正在亮的探针收掉（**冷却保留，不清零**）、取消 IDE 的选中 |
| `Scene/test.tscn` | 游戏本体：`Control` 根铺满窗口，左侧 IDE、右侧子视口，两块等高对齐（启动场景现在是 `Scene/Title/Title.tscn`） |

**IDE 界面**

| 内容 | 说明 |
| --- | --- |
| `Scene/IDE/IDE.tscn` | IDE 界面：标题栏 / 菜单栏（含「编译」按钮）/ 文件标签条 / 代码区 / 底部碰撞体栏 / 状态栏 |
| `Scripts/IDE/IDEWindow.gd` | IDE 窗口本体：标题栏的 `×` 收起 IDE（CRT 关机：纵向压成一条亮线再熄掉），子视口同时铺满整块画面；放回时反过来从一条线亮起来，并按场景里摆好的分栏还原。右沿的分隔条可以左右拖（最小 IDE 340 / 子视口 320）：IDE 宽度跟着走，子视口左边让开同样的距离，收起再放回也还是拖完的宽度 |
| `Scripts/IDE/CodeEditor.gd` | 代码编辑器：只认 `物件.collision.属性 = 表达式` 这一种语句，负责着色、补齐、输入过滤、自动取焦、行列回写状态栏 |
| `Scripts/IDE/CodeCompiler.gd` | 规则编译器：词法、表达式解析、编译期求值 |
| `Scripts/IDE/CodeRunner.gd` | 在场景里找碰撞体（`<物件名>.collision`），编译后把结果写回节点属性 |
| `Scripts/IDE/CompileButton.gd` | 「编译」按钮：先扫一遍代码区（过场），扫完再查错，通过才应用并把按键交给子视口 |
| `VFX/CompileVFX.gd` | 编译过场：扫描线 → 出错时屏幕震动 + 大红叉 + 状态栏连闪，通过时绿色辉光 + 绿勾 |
| `VFX/scan_fx.gdshader` | 扫描线着色器：一条带余辉的亮带从上往下走，`progress` 由 tween 推 |
| `VFX/flash_fx.gdshader` | 结果辉光着色器：从指定点扩散的圆环 + 中心柔光，成功时扩环、失败时原地一记红光 |
| `VFX/dissolve_fx.gdshader` | 换关溶解着色器：画面按 `cell_size` 切成硬边方格，每格用「径向距离 + 4x4 Bayer 有序抖动」算一个翻黑时刻，`progress` 0→1 从四周往里吃掉、1→0 从中间长回来；翻黑格四邻还有没翻的就染暗红，红边只有一格宽 |
| `VFX/bg_pattern_scroll.gdshader` | 背景纹样着色器：采样坐标用 `fract` 折回，纹样铺满面板且能一直平铺滚动，不会露边；采样的是节点自己的 `TEXTURE`，实例上换贴图照常生效 |
| `VFX/IDEDormantVFX.gd` | 「IDE 未激活」罩子：焦点不在 IDE 里时整块压暗，中间三个大方块像省略号一样做波浪起伏；焦点回到 IDE 时省略号收笔——停波、依次亮、压成横线擦掉，罩子随后淡出；只画不吃鼠标。等编译结果（`compile_vfx` 组）收干净、再空 0.14 秒才起，不会盖住绿勾 |
| `VFX/ViewportDormantVFX.gd` | 「子视口失活」罩子：焦点进 IDE 时连闪四下再压暗（0.5），交回子视口时连闪四下再亮起来；盖在刻度尺和按钮上面，只画不吃鼠标 |
| `VFX/LevelDissolveVFX.gd` | 换关溶解层：`Scene/ViewPort/SubViewport.tscn` 根节点上的 `ColorRect`，盖住整块子视口面板（含刻度尺和按钮），只把 `progress` tween 出去 / 收回来，格子形状和颜色在 `dissolve_fx.gdshader` 里；`LevelFlow` 靠 `level_dissolve` 组找它 |
| `VFX/LevelTitleVFX.gd` | 进关报幕：子视口中央的「第 N / 36 关 + 关卡名」，浮上来 → 停 1.5 秒 → 淡出并上飘；由 `LevelFlow._announce()` 调 `show_title()`，换关前用 `hide_now()` 收掉。从标题进关时等 `VFX/EntryTransition.gd` 的 `finished` 再浮（`level_title` 组） |
| `VFX/EntryTransition.gd` | 从标题进关的落地过场：黑场 →（开始 / 继续另加一条 CRT 开机亮线）→ 雪花 → 噪点淡下去把画面「锁相」；入口类型由 `SaveManager.take_entry_kind()` 带过来，空则整层隐身（`entry_transition` 组） |
| `VFX/DeathBurst.gd` | 死亡碎片：`GPUParticles2D`，贴图 / 数量 / 寿命 / `ParticleProcessMaterial` / 渐变色全部配在 `Scene/Player.tscn` 的 `DeathParticles` 节点上，脚本只有一个 `burst()`（`restart()`） |
| `Scripts/IDE/CollisionList.gd` | 侧边栏碰撞体列表：搜索过滤、点击高亮、拖动到代码区插入 |
| `Scripts/ViewPort/ExitButton.gd` | 子视口左上角「退出」按钮：把焦点还给代码编辑器（IDE 收起时改为把 IDE 放回来） |
| `Scripts/ViewPort/PauseMenu.gd` | 子视口右上角「设置」：`get_tree().paused = true` 暂停整棵树，菜单节点 `PROCESS_MODE_ALWAYS` 保证暂停后按钮 / 滑条照常响应；提供返回游戏、重启关卡（调 `LevelFlow.restart_level()` 换成本关新实例）、回到标题（先解暂停再换场景）和总 / 音乐 / 音效三条音量滑条 |
| `Scripts/ViewPort/OpenIDEWindow.gd` | 子视口左上角「打开 IDE」按钮：只在 IDE 收起后出现，按一下放回来 |

**标题**

| 内容 | 说明 |
| --- | --- |
| `Scene/Title/Title.tscn` | 标题场景：左边 IDE 风格代码区 + 命令栏，右边子视口预览（背景 / 地面 / 传送门 / 奔跑角色 / 标题叠层），顶层扫描线与绿光 VFX |
| `Scripts/Title/TitleScreen.gd` | 标题逻辑：开场逐字打出标题规则、菜单键盘 / 鼠标选择（继续游戏 / 开始游戏 / 关卡选择 / 退出）、开始过场（扫描线 + 绿光 + 黑场）与退出；关卡选择开着时把键盘输入整段转给 `LevelSelect` |
| `Scripts/Title/LevelSelect.gd` | 标题的关卡选择面板：左列按 `LevelFlow.LEVELS` 的顺序一行一关（编号 + 关卡名，`ScrollContainer` 上下滚，键盘走位时自动跟随），右列预览面板把鼠标停住的那一关实例化进 `SubViewport` 真实渲染，鼠标不在列表上时挂一个大问号；换关先撒雪花再散开；行只建节点，样式全走 `Theme/onebit_ui_panels.tres` 的 `LevelRow` 变体 |
| `Scripts/Title/TitleOverlay.gd` | 右侧标题叠层：奶油白标题 + 暗红碰撞残影 + 绿色偏移碰撞框；点开始后把偏移收回 0 |
| `Scripts/Title/TitleRunner.gd` | 预览里的奔跑角色：不做物理，跑到画面右侧外再从左回环 |

## 规则语言

代码区里写的是控制碰撞体的规则，一行一条：

```
Wall_1.collision.position_x += 5
Wall_2.collision.scale_x = Ground_1.collision.scale_x * 2
Wall_1.collision.enabled = false
OneWay_1.collision.one_way = true
```

- 左边固定是 `物件.collision.属性`：`物件` 是关卡里那个实例的节点名（`Ground_1`、`Wall_2`、`Player`……），`collision` 是固定写法，指向该物件自己的碰撞体（侧边栏列出的就是这些路径）；
- 只有碰撞体上勾了 `modiferable` 的物件才会出现在侧边栏、能写进代码：地面 / 墙壁 / 玩家和新物件默认勾上；`Exit`（出口是触发区）、`SwitchDoor` / `PressureDoor`（门只由开关 / 压力板控制）默认不勾；
- 属性有 `scale_x`、`scale_y`、`position_x`、`position_y`、`rotation`（度）、`enabled`、`one_way`；
- `enabled` 控制碰撞体是否生效（写 `true` / `false`，也可以写 1 / 0）：关掉后物件还在画面上，只是不再挡人 / 不再触发；画面不跟着变，这正是有意的错位；
- `one_way` 对应单向平台的原生 `one_way_collision`，改 `false` 就是双向平台；
- 运算符 `=` `+=` `-=` `*=` `/=`，右边是纯算术表达式，可以引用任意碰撞体的当前值；布尔字面量 `true` / `false` 在内部按 1 / 0 参与运算；
- `#` 到行尾是注释；
- 每次编译都从**关卡初始值**算起：同一份代码点多少次结果都一样（`+= 100` 不会越点越大），删掉规则再编译那块碰撞体就回到初始位置；编译失败时不动场景；
- 编辑器只服务这一条语句：着色、补齐都按它的三段来，引号、冒号、大括号这类写不出第二种语句的字符直接打不进去（`#` 之后是注释，可以随便写）；
- 有错不执行：点「编译」时任意一行出错都会留在编辑器、光标跳到第一处错误；全部通过才应用规则并把按键交给子视口。

用 `<物件名>.collision` 而不是碰撞体子节点自己的名字，是因为实例化场景的子节点没法改名：一关里多个 `Ground` 的碰撞体都叫 `GroundCollisionShape`，按节点名写没法区分。物件名是关卡作者自己起的，天然唯一。

## 关卡

`Scene/Level/level1~4.tscn` 是四关教学，`Level6~37.tscn` 是后续关卡（第 4 关之后直接接第 6 关，`level5` 不在顺序里）；实际顺序写在 `Scripts/LevelFlow.gd` 的 `LEVELS` 数组里，按 1 → 4 → 6 … → 37 共 36 关排列，子视口默认实例化第一关。站在出口判定区里按 **E** 进入下一关；换关时整块子视口面板按 8px 方格溶解掉（四周先碎、往中间收，前沿一格暗红），全黑那一帧换关卡节点，再从中间长回来；换关后代码区清空，状态栏显示「第 N / 总关数 关：关卡名」。关卡名在同一个文件的 `TITLES` 里，**顺序必须和 `LEVELS` 一一对应**（第 N 个就是第 N 关），后面的关卡名就是 `LEVELS` 每行末尾那句注释。每次进关除了状态栏，子视口中央还会浮出「第 N / 36 关 + 关卡名」再淡出（`VFX/LevelTitleVFX.gd`）；最后一关的出口只提示「已经是最后一关」，不再报幕。

| 关卡 | 教什么 | 通关写法 |
| --- | --- | --- |
| `level1` | `position`：把挡路的碰撞体挪出画面 | `Wall_1.collision.position_y += 300` |
| `level2` | `rotation`：把被转竖的桥转平 | `Ground_2.collision.rotation = 0` |
| `level3` | `scale`：把只搭到中间一截的桥拉长 | `Ground_2.collision.scale_x = 2.5` |
| `level4` | `enabled` + `one_way`：关掉墙的碰撞，再穿过被两堵墙夹住的单向平台 | `Wall_1.collision.enabled = false`、`OneWay_1.collision.one_way = true` |

- 每关都有提示牌（走近自动弹出），写明要动的物件、属性和参考写法；关卡下方铺了伤害区，掉下去回出生点，不会丢已写的代码。
- `level4` 的单向平台两侧用悬空墙夹住，边缘没有能侧跳上去的缺口：只能把 `one_way` 改成 `true`，从下往上穿过。
- 想单独调某一关：打开对应 `.tscn` 按 `F6`（没有 IDE，只能看摆放）；要看规则效果就把 `SubViewport.tscn` 里实例化的关卡换成它，再按 `F5`。摆的不是 `LevelFlow.gd` 列表里的关卡时 `LevelFlow` 不接管出口，按 E 不会换关。

## 美术素材

`Asserts/Retro-Lines-16x16/` 是 VEXED 的 **Retro Lines 16x16** 素材包（CC0），目前用了 `Environment.png` 的地形块、`Enemies.png` 的机关、`Fireworks.png` 的传送门和 `Player.png` 的角色帧：

- **玩家**：`Player.png` 的 16x16 帧，`AnimatedSprite2D` 播放 Idle / Walk / Fall / Die；素材默认朝右，`flip_h` 按移动方向翻转，停下保持最后朝向。
- **地面 / 压力板**：`TextureRect`（`stretch_mode = TILE`、`texture_filter = 1`）平铺。地面直接用 `Environment.png` 里 72x16 的地形块（`AtlasTexture`）配 `scale = (3, 1)`；压力板仍用 `Sliced/plate_strip.png` 的 16x32 条带。
- **移动平台 / 单向平台**：`Sprite2D` + `AtlasTexture`，从 `Environment.png` 裁 80x80 的整块平台，不再用条带平铺。
- **墙**：`With-Background/Environment.png` 里青灰地形块（`AtlasTexture` 裁 80x80），放大 1.55 倍。
- **出口**：`Fireworks.png` 里的传送门，64x62 一帧，`AnimatedSprite2D`；`default` 是两帧循环的光，`Fade` 是六帧的消散序列（非循环，脚本暂时没用到）。
- **开关**：`Environment.png` 里的齿轮图标（`AtlasTexture` 裁 46x46）。
- **钥匙**：`Environment.png` 里 13x14 的钥匙图，`Sprite2D` 放大 3 倍并叠一个 `ShaderMaterial`（`Shader/Key.gdshader`，`rotate_y = 0.5`）做翻面。
- **伤害区 / 提示牌 / 激发区域**：`Enemies.png` 里分别是 16x32 的尖刺、16x16 的告示牌、16x16 的眼睛；都用 `AnimatedSprite2D`，`_ready()` 里 `play("default")`（激发区域另有一段 `active`）。
- **背景**：`Scene/BackGround/background.tscn` 的 `TileMapLayer` 铺 `Environment.png` 的地形和树，TileSet 是 `Theme/background.tres`，图案（Patterns）也存这个 TileSet 里。
- **死亡粒子**：`Asserts/VFX/death_particle.png`，3x3 的白色十字点阵（透明底），`Player.tscn` 的 `DeathParticles` 节点直接引用；颜色由粒子的 `color_ramp` 乘上去，不另存彩色版本。

`TextureRect` 的矩形也算进侧边栏高亮的父节点外框：`CollisionHighlight._collect_visual_points()` 现在同时处理 `Sprite2D`、`Polygon2D` 和 `TextureRect`。

## 字体

`Asserts/Font/` 里两个像素字体分工明确，包一层 `FontVariation` 放在 `Theme/`，只改字号就能用：

| 资源 | 底字体 | 用在哪 | 字号 |
| --- | --- | --- | --- |
| `Theme/font_ui.tres` | `VonwaonBitmap-12px.ttf`（6763 个汉字 + ASCII） | 除代码区以外的所有文字：菜单、侧边栏、状态栏、按钮、提示牌、刻度尺数字 | 12（24 也行） |
| `Theme/font_code.tres` | `MyDearestBit.ttf`（只有 ASCII，代码就够用） | IDE 代码区 | 16（8 的倍数） |

`Theme/project_theme.tres` 把 `font_ui` 设成默认字体，并在 `project.godot` 里注册为 `gui/theme/custom`，所以新加控件的文字自动就是这个字体，不用每个节点单独指定。`font_code` 里挂了 `VonwaonBitmap` 和系统字体做 fallback，代码注释里写中文也不会变成缺字方块。

两个坑，改字号前先看：

- 像素字体只在设计字号的整数倍下才锐利：`VonwaonBitmap` 是 12，`MyDearestBit` 是 8。用 11、13、14 这类字号会糊边，字体会按半像素采样。两个 `.ttf` 的 `.import` 里已经把 `antialiasing`、`subpixel_positioning`、`hinting` 全关掉；这三个只要开着（尤其是默认的灰度抗锯齿），像素字的边缘就会糊成灰边。
- `MyDearestBit` 的字形比它自己声明的 ascent 高出 4px（16px 字号下），直接排会顶到上一行、首行被裁。`font_code.tres` 里用 `baseline_offset = 0.25`（字高的 1/4 = 4px）把基线压回去，所以代码区行距看上去是 `16px 字 + 4px 行距`。

`VonwaonBitmap` 缺 `▾ ▶ · — −` 这些符号（会被系统字体接管、风格不统一），界面里已经换成它有的字或干脆不用字：侧边栏 `- 碰撞体`、`…`、`・`，关卡提示的「第 N 关 · xxx」统一成了「第 N 关：xxx」。

编译按钮前面那个图标现在也从 1-bit UI 包里切：`Scene/IDE/IDE.tscn` 的 `Compile` 节点上 `icon` 是一张 `AtlasTexture`（不再是代码逐像素拼的 7×7 三角），居中由引擎负责，状态色走 `icon_normal_color` / `icon_hover_color` / `icon_pressed_color`，和文字同步变深变浅。想换图形就换那张 `AtlasTexture` 的 `region`。

## IDE 面板主题

IDE 里 11 个 `PanelContainer` 的底板全部来自 `Theme/ide_panels.tres`，靠 **类型变体（theme_type_variation）** 分工：节点上写 `theme_type_variation = &"IdeTitleBar"`，主题里用 `IdeTitleBar/styles/panel` + `IdeTitleBar/base_type = &"PanelContainer"` 提供样式。`base_type` 必须有，否则变体查不到 `PanelContainer` 的默认项，样式会整个落空。

| 变体 | 用在哪 | 底色 | 描边 / 高光 |
| --- | --- | --- | --- |
| `IdeFrame` | 最外层窗框 | `#171C28` | 四边 1px 奶油白 |
| `IdeTitleBar` | 标题栏 | `#752438` | 底边 **2px** 奶油白 |
| `IdeMenuBar` | 菜单栏 | `#202737` | 底边 1px 灰绿 |
| `IdeTabBar` | 标签条 | `#0A0C12` | 底边 1px 灰绿 |
| `IdeTabActive` | 当前文件标签 | **`#EBEDE9` 奶油白** | 文字反白成暗红 |
| `IdeCodeArea` | 代码区 | `#05060A` | 四边 1px 灰绿 |
| `IdeSidebar` | 碰撞体侧边栏 | `#0F131B` | 四边 1px 灰绿 |
| `IdeStatusBar` | 状态栏 | `#752438` | 顶边 1px 奶油白 |
| `IdeWinButton` | 最小化 / 最大化 | `#10141E` | 四边 1px 奶油白 |
| `IdeWinClose` | 关闭 | **`#EBEDE9` 奶油白** | `×` 反白成暗红 |

设计上是四层灰阶往上抬：底背景 `#05060A`（6）→ 标签条（12）→ 窗框（28）→ 菜单栏（39），越靠外的面板越亮，内容区压到最黑；暗红只给标题栏、状态栏这两条「窗口装饰」，奶油白只用在三处需要一眼看到的地方——当前标签、关闭按钮、两根分隔线。

### 代码区和侧栏的格纹

这两个面板的底色是纯色 + 一层平铺格纹，格纹是 `CodeArea/Grid` 和 `Sidebar/Weave` 两个 `TextureRect`：

| 面板 | 图 | 格距 | 线色 |
| --- | --- | --- | --- |
| 代码区 | `Square lined dark medium B 4` | 16px | `#181E2E`（亮度 30，压得很淡，只作纸面感） |
| 侧栏 | `Square lined dark A 1` | 8px | `#242E42`（亮度 45） |

格纹**没有**做成 `StyleBoxTexture`，而是场景里的子节点，原因是 `StyleBoxTexture` 不能画描边：换掉它之后两个面板才拿到 1px 灰绿边框，边框是面板「读得出边界」的关键。`TextureRect` 的平铺写法（`stretch_mode = tile` + `texture_repeat`）沿用项目里面板底纹已经在用的那套：

- `texture_repeat = 2`（`TEXTURE_REPEAT_ENABLED`）—— 不开只会把边缘像素拉长，看不到重复
- `stretch_mode = 1`（`STRETCH_TILE`）—— 按原图 1:1 铺，不缩放
- `expand_mode = 1`（`EXPAND_IGNORE_SIZE`）—— 最小尺寸归零，否则 160x144 的原图会撑大面板
- `mouse_filter = 2` —— 只画不吃点击
- `modulate` 给线条上色：线色 = 原图 `#606060` × modulate，底色本来就是纯黑，不受影响

`CodeEdit` 自己的 `normal` / `focus` 样式必须是 `StyleBoxEmpty`，否则它不透明底色会盖住格纹。

格纹浓淡只由 `Grid` / `Weave` 的 `modulate` 决定：线色 = `#606060` × modulate，再按 `modulate.a` 与面板底色混合。代码区现在用 `Color(0.28, 0.36, 0.54, 0.85)`（线色 `#181E2E`），嫌淡就等比加大 RGB，嫌重就减小；改 alpha 是整体淡出。

### 上一版为什么看不出来

第一版把这些样式搬进主题时，颜色值基本照搬了改造前的数值，逐层亮度差只有 2–8 级（0–255 标度），面板彼此几乎同色，所以「换了主题但看不出变化」。现在同一批对照点：

| 位置 | 改造前 Δ | 现在 Δ |
| --- | --- | --- |
| 底背景 → 窗框 | 8 | 22 |
| 窗框 → 菜单栏 | 2 | 11 |
| 菜单栏 → 标签条 | 6 | 27 |
| 代码区底色 → 格线 | 27 | 24（比早期压得更淡） |
| 侧栏底色 → 织纹 | 9 | 27 |
| 当前标签（底 → 字） | 182 | 182，但底色从暗红翻成奶油白 |

素材包限制：`Asserts/BackGround/` 里能当暗色底纹的只有 5 张 `Square lined dark *`（黑底 + 1px 灰线）。`Warning stripe` / `Stripes` 那几张是**白底**（87%–94% 纯白），乘 `modulate` 后底色跟着变亮，做不了暗色面板，所以其余面板走纯色 + 描边。

## 子视口面板主题

子视口这边的底板、HUD 按钮和暂停菜单走同一个套路：样式集中在 `Theme/viewport_panels.tres`，节点上只写 `theme_type_variation`（根节点另挂 `theme`，子节点全部继承），配色沿用 IDE 那一套奶油白 `#EBEDE9` / 暗红 `#752438` / 灰绿 `#3E4740` / 近黑 `#0A0C12`。以前这些样式要么是节点上的 `theme_override_*`（暂停菜单），要么干脆没有（按钮、开关、根面板），所以按钮还是引擎默认的灰底。

| 变体 | 用在哪 | 样式 |
| --- | --- | --- |
| `VpFrame` | 子视口根面板（`ViewportBackdrop`） | `#0F131B`，四边 1px 奶油白，内边距 4px 当显像管边框 |
| `VpPausePanel` | 暂停面板 | `#0A0C12`（98%），四边 1px 奶油白 |
| `VpPauseSlider` | 总 / 音乐 / 音效滑条 | 底槽 `#0F131B` + 1px 灰绿；已走过部分绿色，悬停转奶油白 |
| `VpPauseButton` | 返回游戏 / 重启关卡 / 回到标题 | 常态透明，悬停奶油白底反暗红字，按下暗红底奶油白字，24px |
| `VpHudButton` | 退出 / 设置 / 打开 IDE | 半透明近黑底 + 1px 奶油白，悬停 / 按下同上，20px |
| `VpHudToggle` | 显示碰撞 | 勾选框换成 `Theme/Icons/toggle_off.png` / `toggle_on.png` 两张 12×12 自绘图，文字 20px 奶油白，悬停时垫一层 10% 奶油白底 + 淡描边并转绿字，不铺常驻底板 |
| `VpTitle` / `VpTag` / `VpField` / `VpCaption` | 暂停面板的标题 / `PAUSED` 角标 / 行名 / 说明与数值 | 24px 奶油白 / 12px 绿 / 12px 奶油白 / 12px 灰绿 |

`CheckButton` 的勾选框是**图标**不是样式盒：不放 `icons/checked` / `icons/unchecked` 就会退回引擎默认那两只灰色圆角方块，和 1-bit 界面放在一起像是忘了换皮（第一版 `VpHudToggle` 只配了文字色，所以「显示碰撞」看着还是没主题）。两张图标都是 12×12、纯奶油白 + 暗红两色：未勾是 2px 奶油白空心方框，勾上是奶油白实底嵌一圈暗红细边，和标题栏那个 10×10 的 Logo 方块对得上。想换成打勾形状就照原尺寸重画 `toggle_on.png`，`h_separation` 是文字和方框的间距（现在 6px）。

底板的取法是让它「不常驻」：`normal` / `pressed` 都是一张**透明的** `StyleBoxFlat`（不是 `StyleBoxEmpty`），只有 `hover` / `hover_pressed` 给一层很淡的框。两张盒子必须留同一套 `content_margin`（4 / 1），否则悬停时图标和文字会往里跳 4px。勾选状态完全交给图标和文字色判断，不会出现奶油白底配奶油白图标（图标是同一份资源，不跟背景反色）。

`VpFrame` 的 4px 内边距会把子视口从 824×435 缩到 816×427（`SubViewportContainer` 按容器尺寸重设 `SubViewport`），换来一圈和 IDE 窗框同宽的边框；不想要边框就把 `SB_vp_frame` 的 `content_margin` 改成 0，描边会整个被画面盖住。

## 子视口画面：鱼眼 + 摩尔纹

`Shader/CRT.gdshader` 给子视口那张渲染图套一层老旧电视的观感，材质挂在 `Scene/ViewPort/SubViewport.tscn` 的 `ViewportFrame`（`SubViewportContainer`）上。容器本来就是拿子视口的贴图画一块矩形，所以 `TEXTURE` 正好是那张渲染图、`UV` 是这块矩形的 0~1——整套效果只落在游戏画面上。同级的 HUD（刻度尺、退出 / 设置、显示碰撞）、失活压暗、换关溶解、暂停菜单都是主视口里的兄弟节点，在容器外面画，不会被一起掰弯。

两件事为主：

- **鱼眼**：`r' = r · (1 + k·r²) / (1 + k)`，半径用方框度量 `max(|x|, |y|)`。半径 1 处系数正好是 1，所以四边中点和四个角都钉在原位，画面一点都不外溢；半径 0.5 处采样点被拉回中心，那一圈就放大了——鼓包是这么来的。默认 `fisheye = 0.55` 时 48px 等距竖线实测变成「边缘 29px、中间 73px」，中心约 1.5 倍放大、边缘约 0.6 倍挤压。想要真正的圆筒鱼眼就把 `fisheye` 推到 1 以上，代价是四角漏黑（这时把 `corner_px` 一起加大）。
- **摩尔纹**：两层栅格相乘。第一层 3px 竖线，第二层 3.105px、斜 0.14 弧度，两者相乘时各自的高频被抵消，只剩差频的拍频——屏幕上就是一大片慢慢爬的菱形花纹，周期约 69px。三个通道的坐标各错开 0.8px，花纹会泛出彩色，像拍屏拍出来的彩条。

其余显像管痕迹都压得很轻：扫描线 `scanline_strength = 0.10`（行数按半分辨率 427/2）、色差 0.7px、亮部光晕、缓慢下走的滚动亮带、整体闪烁 0.015、磷光底噪 0.025、暗角 0.45、四角圆角玻璃罩 8px。

两个写在注释里也值得记一笔的坑：

- **片元里的 `COLOR` 已经乘过贴图了**。在这个引擎版本上实测，`texture(TEXTURE, UV) * COLOR` 等于把画面平方一遍（0.59 会掉到 0.07，中间调整片压暗）。要拿 `modulate` 就在 `vertex()` 里存进 `varying`，片元里只乘那一个。`Shader/Ground.gdshader` 目前还是 `texture(TEXTURE, UV) * COLOR` 的写法，地面颜色实际上被平方过。
- **圆角矩形 SDF 少了最后那个 `min` 会整屏压暗一半**。`length(max(q, 0.0)) - corner_px` 在盒子内部恒等于 `-corner_px`，`corner_px = 0` 时就恒为 0；完整式子是 `length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner_px`。

`source_size` 必须等于 `SubViewport.size`（游戏画面是 816×427），色差、光晕、摩尔纹的像素尺度都按它算。关卡选择面板的预览也挂了同一个材质（`Scene/Title/level_select.tscn` 的 `Mat_crt`，`source_size` 720×500），由 `LevelSelect._push_crt_source_size()` 按子视口实际尺寸推，窗口缩放不会错位——所以选关时看到的就是进关后的样子。标题页右侧那块预览（`Scene/Title/Title.tscn` 的 `Preview/ViewportFrame`）还没挂，要挂就给它同一个材质、`source_size` 改成 `Vector2(794, 720)`。

调参方向：更旧就推 `fisheye`（0.9~1.2）、`moire_strength`（0.5）、`vignette`（0.55）；嫌晃眼就把 `moire_split` 归零去彩边，或把 `moire_pitch` 提到 4~6 让花纹更粗。

## 素材 UI 主题（标题 / 关卡选择）

标题菜单和关卡选择面板的外观全部来自 **1-bit UI pack**（`Asserts/UI/1Bit_UI_pack_byBatuhan/`）。那张 469×259 的 `1-bit_UI_byBatuhanK.png` 是一整张 mockup，里面没有现成的 9-slice 控件，所以先把要用的部件**按像素切出来**存到 `Sliced/`，再在 `Theme/onebit_ui_panels.tres` 里按 9-slice 拼回去：

| 切出来的图 | 来源区域 | 在主题里干什么 |
| --- | --- | --- |
| `frame_empty.png`（106×8） | (90,171) | 1px 奶油白圆角细框、内部透空 → 面板底板、按钮 / 列表行的**常态** |
| `frame_hatch.png`（106×8） | (90,183) | 同一副框，内部换成斜纹 → **悬停**、禁用 |
| `frame_solid.png`（106×8） | (90,159) | 同一副框，内部填实奶油白 → **按下 / 选中**（字翻成暗红） |
| `checker_bar.png`（52×8） | (21,92) | 白边 + 2px 棋盘格 → `CellButton`（返回按钮）的**按下态**；关卡列表的选中改用 `frame_solid`（棋盘底配暗红字看不清） |
| `divider_dots.png`（80×6） | (90,196) | 斜点带 → `HSeparator` 分隔线 |
| `icon_list.png`（20×20） | (214,83) | 圆形徽标 → 面板标题前那一颗 |

三张 `frame_*` 是同一副 106×8 的框换了三种内部填充，所以按钮的常态 / 悬停 / 选中在形状上完全一致，只有内部纹理在变——这是这套素材自己的语言，不是拼出来的。

按钮变体按用途分开：`MenuButton` 给标题菜单，`CellButton` 给返回按钮这类单个按钮，`LevelRow` 给关卡列表的每一行（常态 `frame_empty`、悬停 `frame_hatch`、选中 `frame_solid`）。列表的选中必须是实心底，`CellButton` 那套用的棋盘格压暗红字会花掉，所以单独给了一档。

滚动条也要单独配：主题里没有 `VScrollBar` 时会退回引擎默认的灰色圆角胶囊，和 1-bit 界面放一起像是忘了换皮。`onebit_ui_panels.tres` 里现在有 `SB_scroll_track`（深藏青底 + 1px 灰绿左描边）、`SB_scroll_grab`（暗红）、`grabber_highlight`（奶油白）、`grabber_pressed`（薄荷绿），滑块靠 3px 的 `content_margin` 撑到 6px 宽。

9-slice 参数：`texture_margin` 左右各 4（圆角在两端）、上下各 1（1px 边），中间区域横向拉伸；`checker_bar` 四边各 1 且 `axis_stretch` 两个方向都是 TILE，让 2px 棋盘格按原尺寸重复。贴图是本来的像素尺寸，项目 `default_texture_filter = 0`（nearest），所以放大后边缘是硬的。

选中态不是另画一层，而是按钮自己的**按下状态**：列表行和菜单项都设 `toggle_mode`，代码只调 `set_pressed_no_signal(i == 当前项)`。所以 `LevelSelect.gd` 和 `TitleScreen.gd` 里没有任何 `StyleBoxFlat` / `add_theme_stylebox_override`，也没有代码画的图标（原来那个 7×7 三角是逐像素 `set_pixel` 生成的，已经删掉）。列表行里还塞了两个 `Label`（编号、关卡名），按钮不是容器，所以那两个标签的 `mouse_filter` 全部设成 `IGNORE`，鼠标事件才落得到按钮上；选中时由代码把两个字一起换成暗红。

想调深浅就改 `Theme/onebit_ui_panels.tres` 里对应 StyleBox 的 `modulate_color`（目前只有禁用态压暗，其余 1:1 用素材原色）。想换部件就重新切一张存进 `Sliced/` 再改 `ext_resource`；素材里没切的还有整张面板外框 `(8,8)`、进度条 `(21,92)`、以及另外 18 个 20×20 圆形徽标，坐标都能用上面那张表推出来。

## 关卡选择面板

`Scene/Title/level_select.tscn` + `Scripts/Title/LevelSelect.gd`。整块 1280×724 的面板分左右两栏（`Body` 是 `HBoxContainer`，间距 24）：左列 `Scroll`（`ScrollContainer`，宽 440）里一关一行，右边是一块显像管。

**左列**每一行是 `Button` + 两个 `Label`（`%02d` 编号靠右对齐成窄列、关卡名 `clip_text`），行高 34；`LevelRow` 变体给底色，选中那行由代码把两个字一起换成暗红。`ScrollContainer` 只开纵向滚动，行数上来之后靠 `ensure_control_visible()` 跟随——键盘走位和带存档打开时都调它，否则选中的行会跑到可视区外面。

**右列是显像管**（`PreviewStack`，子视口 720×500），从上到下三层：

| 节点 | 作用 |
| --- | --- |
| `PreviewFrame`（`SubViewportContainer`） | 真东西：把那一关实例化进 `PreviewViewport` 渲染 |
| `PreviewShot`（`TextureRect`） | 上一次渲染好的画面，命中缓存时直接贴图 |
| `PreviewSnow`（`ColorRect`） | 换台的雪花，压在最上面 |

`PreviewFrame` 和 `PreviewShot` 挂同一个 `Mat_crt` 材质（`Shader/CRT.gdshader`），所以实时渲染和缓存贴图是同一块屏幕、同一套鱼眼和摩尔纹；`source_size` 由 `_push_crt_source_size()` 按子视口实际尺寸推。

**渲染**：把那一关实例化进 `SubViewport`，而且只在需要时画一帧。

- 实例化之后先扫一遍关卡：记下 `PlayerSpawner` 和所有 `Exit` 的坐标，然后**把出生点节点摘掉**——`PlayerSpawner._ready()` 会立刻生成玩家（带相机、输入、状态机），预览里只要一张静态画面。
- 同时把所有 `Parallax2D.scroll_scale` 归零。视差是按镜头偏移摆的，预览镜头站着不动，让它跟着算只会把背景推到和游戏里不一样的位置。
- 整棵子树 `process_mode = PROCESS_MODE_DISABLED`：预览里没有玩家在动，出口精灵、开关门、移动平台、背景滚动纹样这些脚本一帧都不用跑。
- 取景用「出生点 ↔ 出口」的包围盒，两端各留 `PREVIEW_PAD = 140`，`zoom = min(宽比, 高比)`，相机放包围盒中心；`SubViewport.size_changed` 时重新套一次，窗口缩放不会跑偏。
- `PreviewViewport.render_target_update_mode` 平时是 `UPDATE_DISABLED`：镜头是死的、关卡也不动，画面本来就是一张静帧，每帧重画等于每帧把整关（两层约 1.6 万格背景 + 全部图块）再画一遍。换关 / 尺寸变化时由 `_request_preview_frame()` 先落回 `DISABLED` 再拨到 `ONCE`，只画这一帧（实测每帧绘制调用 724 → 90）。
- 换关用 `remove_child` + `free()`，不用 `queue_free`——后者会让上一关在下一帧还画一遍。

**两级缓存**，把「换关」的卡顿削掉大半：

- `_scenes`：`load()` 出来的 `PackedScene` 自己按关号留一份。`ResourceLoader` 的缓存只要没人引用就会把场景丢掉，不自己存的话每次悬停都要重新解析那 255KB（实测 16~38ms）。
- `_shots`：画完一帧后 `await RenderingServer.frame_post_draw` → `preview_viewport.get_texture().get_image()` 抓成 `ImageTexture` 存起来，下次悬停同一关直接换贴图，不实例化也不渲染。最多留 12 张（一张 720×500 约 1.4MB），窗口尺寸变了整批作废。实测：`贴图 → 贴图` 换关约 0.1ms，`实时 → 贴图` 约 12ms，`首次进入某一关` 约 20~40ms（第一次读场景还要多付一次解析）。

**鼠标与问号**：行上 `mouse_entered` 记 `_hover` 并请求预览，`mouse_exited` 只在「它仍然是当前那一行」时才清（移到相邻行时新的 `entered` 可能先到）。`_hover == -1` 时把问号显示出来。请求中间压了 `PREVIEW_DELAY = 0.12` 秒的防抖，配合一个自增 token 丢弃过期请求——鼠标顺着一列扫下来时只有停住的那一行才会真去读场景。

**问号也在这块屏幕里**：`PreviewQuestion` 不是浮在面板上的 Label，而是挂在 `PreviewViewport` 的 `QuestionLayer`（`CanvasLayer`，`layer = -1`，不吃相机缩放）上，底下垫一块深藏青 `Backdrop`。这样问号和关卡走同一张贴图、同一套 CRT（给 Label 直接挂这个着色器是不行的：Label 的 `TEXTURE` 是字体图集，采样出来会是乱字）。字号 340；从关卡切回问号、或从问号切进关卡，都要 `_request_preview_frame()` 重画一帧，否则屏幕里还留着上一关的画面。

**雪花过渡**：`PreviewStack` 最上面压着一层 `PreviewSnow`（`ColorRect` + `VFX/snow_fx.gdshader`，默认隐藏）。换关的顺序是**先把新关卡换好、再撒雪花**：`modulate.a` 拉满 → 停 `SNOW_HOLD = 0.05` 秒 → 在 `SNOW_CLEAR = 0.22` 秒里淡到 0，雪花散开时新画面已经在下面，不需要真的做交叉淡化。第一次从问号进入关卡仍然用淡入（`PREVIEW_FADE`）；面板收起会立刻把雪花收掉，不会残留一层噪点。

雪花着色器是「UV 切格子 + 每格三通道随机 + `static` 混合」：`grid_size = 110` 决定一格多大，`static = 0.5` 决定噪点吃掉多少底色（底色取自 `PreviewSnow.color`，和 `Backdrop` 是同一个深藏青）。帧号 `floor(TIME * 24)` 换成种子加进坐标里，噪点就是一格一格跳的电视雪花；不能像常见写法那样把 `TIME * 0.00001` 直接加进坐标——坐标乘出来已经到 1e10 量级，这么小的偏移在 float 里会被吃掉，噪点会冻成一张图。

## 操作

- 启动先进标题场景：上下键（或 W / S）选择「继续游戏 / 开始游戏 / 关卡选择 / 退出」（没有存档时没有第一项），Enter / 空格确认，鼠标悬停即选中；开场打字时按任意键跳过。
- 选「关卡选择」弹出一列关卡（36 关，一行一个「编号 + 关卡名」，可上下滚），方向键（或 WASD）沿列表走、Enter 进入、Esc / 返回收起；鼠标停在哪一行，右边预览面板就渲染哪一关，鼠标移开列表就挂回一个大问号；进哪一关就从那一关开始，存档会被覆盖成那一关。
- 两种进游戏的推镜，进场之后统一接一段落地过场：**开始游戏 / 继续游戏** = 扫描线扫过代码区 + 绿光闪（"编译"），两者完全一样、只有起点不同；**关卡选择** = 把选关面板里那一关的预览直接放大到全屏。落地由 `VFX/EntryTransition.gd` 接：黑场 →（开始 / 继续另加一条 CRT 开机亮线）→ 雪花 → 噪点淡下去把画面「锁相」成关卡，入口类型由 `SaveManager.begin_*()` 记下、游戏场景读走。
- 落地之后、每次进关时，子视口中央都会浮出关卡名：小字「第 N / 36 关」+ 大字关卡名，停一会儿再淡掉；开始游戏 / 继续游戏 / 关卡选择 / 按 E 过关 / 重启关卡都一样，只画不吃鼠标，不影响操作。
- 选「开始游戏」后进入游戏本体；进入关卡默认激活子视口，A/D/Shift/空格直接控制角色，IDE 压暗并显示「未激活」的三个方块；想写规则点代码区或「退出」把焦点交给编辑器。
- IDE 菜单栏的 **编译**：先扫一遍代码区，再查错 → 应用规则 → 焦点交给子视口，A/D/Shift/空格开始控制角色。出错时弹大红叉并震屏，通过时绿色辉光 + 绿勾。
- 子视口左上角的 **退出**：焦点回到代码编辑器，继续写规则。
- 子视口左上角的 **显示碰撞**（探针）：默认什么都不显示，只看渲染画面。点一下，整块画面先**闪一下**（`VFX/CollisionPeekVFX.gd` 铺一层加色叠加，0.18 秒就淡透，配一声音效），本关所有碰撞体同时亮出来、**从过曝的亮绿在 4 秒里慢慢消失**，末尾再响一声「断电」；之后按钮进入 **14 秒冷却**（置灰 + 逐秒倒计时），冷却走完就能再点，**不限制次数**。冷却**跨关保留**、进关不清零，开局默认就在冷却里。只改绘制，碰撞照常生效（冷却机制是为了不让「看穿碰撞」变成随时的官方外挂——这游戏的核心是画面和碰撞不一致）。
- 在 IDE 左侧点中某个碰撞体：那一个**一直**显示着框和绿色填充，**不走探针冷却**，也不受 4 秒限制、不跟着闪——这是「看清你正在改的东西」。换关会自动取消选中。
- 子视口右上角的 **设置**：暂停整棵场景树（角色、物理、关卡的 Tween 都停），弹出面板：**返回游戏**、**重启关卡**、**回到标题**，以及总音量 / 音乐 / 音效三条滑条。**重启关卡**用同一段溶解过场把关卡换成同一关的新实例（角色回出生点、碰撞体恢复初始值、代码区清空），关卡序号和存档都不变。滑条例外直接改 `AudioManager` 的对应总线，BGM 不归场景树管，拖动就能当场听见；回标题前会先解除暂停。
- 进度只记当前关卡：每次进关（从标题开局、按 E 过关）由 `LevelFlow` 写进存档；标题的 **继续游戏** 直接从那一关开始，**开始游戏** 会把存档覆盖回第一关。
- 子视口里按 **E**（`interact`）：站在出口判定区域内进入下一关；站在开关判定区内切换开关。
- 子视口里按 **F**（`Shoot`）：朝当前朝向打一发子弹，子弹往那个方向直线飞，撞到地面 / 墙 / 门这类物理体时炸开并消失，穿过出口、钥匙、开关这些判定区域；没有伤害，也不影响任何物件状态。
- 钥匙碰到就拾取（不需要按键）；压力板、伤害区、提示牌、激发区域都是自动判定。
- 碰到伤害区先原地播死亡动画（Die 定格 0.5 秒 + 红闪 + 喷一圈像素碎片 + 相机震屏），再回到关卡出生点；代码和已编译的规则都保留。

## 标题场景

`Scene/Title/Title.tscn` 是现在的启动场景，按 `test.tscn` 的左右分栏复刻玩法构图：

- 左边是 IDE 风格的代码区，开局逐字把标题写成规则（`World.collision.enabled = false`、`Title.collision.position_x += 8` ……），底栏命令：**继续游戏**（仅在有存档时出现，默认选中）/ **开始游戏** / **关卡选择** / **退出**。上下键（或 W / S）选择，Enter / 空格确认，鼠标悬停即选中。菜单项的常态 / 悬停 / 选中全是素材主题里的贴图，选中就是把按钮按下去（见上面「素材 UI 主题」）。
- **关卡选择**打开一列关卡（`Scripts/Title/LevelSelect.gd`）：左列一行一关，编号 + 关卡名，可上下滚，默认停在存档那一关；方向键（或 WASD）沿列表走、Enter 进入、Esc / 返回收起；鼠标悬停同样会选中，右边预览面板把那一关真实渲染出来，鼠标不在列表上就挂一个大问号。关卡名和顺序直接读 `Scripts/LevelFlow.gd` 的 `LEVELS` / `TITLES`，不在别处再抄一份；选中的关当成一局新进度，进关时覆盖存档。换预览时先撒一层雪花再露出来。面板与列表行的外观同样来自 `Theme/onebit_ui_panels.tres`（1-bit 素材切片），脚本里不构造任何样式。
- 右边是真正的 `SubViewport`：`title_background` 铺底，地面 + 传送门 + 一直往右跑的角色；标题大字由 `Scripts/Title/TitleOverlay.gd` 自绘，奶油白是渲染，暗红残影 + 绿色框是碰撞，差 `+8, -6`，缓慢呼吸。
- 点开始：绿框先收回 0，扫描线扫过整屏，绿色辉光扩散，黑场后切到游戏本体（`Scene/test.tscn`）。「继续游戏」和「开始游戏」共用这段过场，只是先告诉 `SaveManager` 从存档那关进还是从第一关进。
- 代码区是只读的 `CodeEdit`（自带行号和一个小着色器），光标是单独一块 `ColorRect`，不抢焦点，所以上下键始终归菜单。
- 这屏不碰玩家数值和关卡：右边角色是 `TitleRunner.gd` 按速度平移精灵，不是 `Player.tscn`，进游戏后才开始真正的物理。

## 存档

- `Scripts/AutoLoad/SaveManager.gd` 是 autoload，只存一项进度：玩家当前在第几关（关卡序号 + 关卡场景路径）。
- 文件是 `user://save.cfg`（Windows：`%APPDATA%\Godot\app_userdata\这个世界不应该是这样的\save.cfg`），格式是 `ConfigFile`，只有一个 `[progress]` 段。
- 写入时机：`LevelFlow` 每次进关都写一遍——标题点「开始游戏」进第 1 关、点「继续游戏」进存档关、从「关卡选择」进任意一关、按 E 过关都落档。
- 「开始游戏」把存档覆盖成第 1 关；「关卡选择」覆盖成选中那一关（都算开一局新进度）；「继续游戏」从存档那一关开始。读档时优先按存档里的场景路径找回同一关，路径不在关卡表里才退回序号，所以中途调整 `LevelFlow.LEVELS` 的顺序不会把进度带偏。
- 直接 `F6` 跑 `Scene/test.tscn`（没经过标题）不读档、也不改写存档，方便调试。

## 运行

用 **Godot 4.8（.NET 版）** 打开本目录，按 `F5`。主场景是 `Scene/Title/Title.tscn`，选「开始游戏」走完过场后进 `Scene/test.tscn` 第一关；想跳过标题直接跑游戏本体，用 `godot --path . res://Scene/test.tscn`。出口按 E 一路打到最后一关。

演示关：打开 `Scene/Level/demo.tscn` 按 `F6` 直接跑。八种物件都摆在这一关里，但**直接跑关卡没有 IDE**；想用规则验证 `enabled` 这类属性，把 `Scene/ViewPort/SubViewport.tscn` 里实例化的关卡换成 `demo.tscn`（或把 demo 拖进子视口），再按 `F5`。

单独看某一关的摆放：打开 `Scene/Level/levelN.tscn` 按 `F6`；想带着 IDE 调这一关，就把子视口里实例化的关卡换成它。

单独看 IDE 界面：在编辑器里打开 `Scene/IDE/IDE.tscn` 按 `F6`，代码区可以直接打字。

命令行：

```bash
# 主场景（标题 → 选「开始游戏」进第一关）
godot --path .

# 跳过标题，直接进游戏本体
godot --path . res://Scene/test.tscn

# 只跑标题场景
godot --path . res://Scene/Title/Title.tscn

# 单独跑某一关（没有 IDE）
godot --path . res://Scene/Level/level3.tscn

# 演示关
godot --path . res://Scene/Level/demo.tscn

# 只跑 IDE 界面
godot --path . res://Scene/IDE/IDE.tscn
```

## 导出

`export_presets.cfg` 现在只有一份 `Web` 预设：**单线程**（`variant/thread_support = false`，服务器不用配 COOP / COEP 头）+ `gl_compatibility`，导出到 `build/index.html`。产物整体在 `build/`，已被 `.gitignore` 挡掉（连同根目录的 `build.zip`），不入库。

1. `编辑器 → 管理导出模板` 下载模板（要和打开项目的那个版本对齐）；
2. `项目 → 导出`，选中 `Web`，导出即可。

Web 产物**不能双击打开**，必须经 HTTP 访问：

```bash
cd build
python -m http.server 8000   # 然后访问 http://localhost:8000/index.html
```

发布到 itch.io 时把 `build/` 下的文件打成 zip，**`index.html` 要在压缩包的根目录**（不能多套一层文件夹）。Web 版的存档写在浏览器 IndexedDB 里（`user://save.cfg`），换浏览器或清缓存会丢；音频要等第一次点击 / 按键后才会响。

想做桌面版就在导出窗口里**新增**一个 `Windows Desktop` 预设（别覆盖 Web 那份），勾上 `embed_pck` 打包成单文件，导出到 `build/这个世界不应该是这样的.exe`。桌面版的存档在 `%APPDATA%\Godot\app_userdata\<项目名>\save.cfg`。

## 音频

两条总线：`Master`（总音量）→ `Music` / `SFX`，布局存在 `default_bus_layout.tres`，编辑器里也能直接调。所有声音统一走自动加载的 `AudioManager`（`Scripts/AutoLoad/AudioManager.gd`），不要在场景里另外挂 `AudioStreamPlayer`。

- 音效：`AudioManager.play(AudioManager.Sound.Jump)`，第二个参数是相对音量（dB），第三个是音高；内置 12 路通道池，同一个音效可以叠着响。
- 音量：`master_volume` / `music_volume` / `sfx_volume` 都是 0~1 的线性值，赋值立即作用到对应总线。
- 音乐：两首，标题用 `Audio/BGM/Corrupted Pixel World.mp3`、关卡用 `Audio/BGM/CRT Hiss Loop.mp3`，分别在 `TitleScreen._ready()` 和 `LevelFlow._ready()` 里调 `play_title_bgm()` / `play_level_bgm()`。`AudioManager` 是 autoload，切歌只换流、播放器不重建；同一首正在放时直接跳过，所以换关、重开都不会把曲子从头再来一遍。两首都把导入设置的 `loop=true` 打开（流自己接上），`play_music` 的 `loop` 参数另有一层 `finished` 重播兜底。音量统一 `BGM_VOLUME_DB`（-6 dB）。
- 枚举与路径表都在 `AudioManager.gd` 的 `Sound` / `SOUND_PATHS` 里；加新音效只需在枚举补一个名字、表里补一行 `res://` 路径。
- 现在接入的是：跳跃、走路 / 冲刺脚步、死亡、复活、钥匙、开关、压力板、**三扇门开合**、**激发区激活 / 解除**、出口、提示牌、子弹发射与命中、编译、主要 UI 按钮，以及**换关溶解过场**、**代码区打字**、**IDE 侧栏列表**、**关卡选择换台**、**标题进入游戏的过场**；落地声刻意不放。音量在调用处按场景调（脚步 -12 / -10 dB，死亡 -2 dB，发射 -10 dB，命中 -8 dB，门 -10 / -12 dB，UI 约 -8 dB，打字 -22 dB）。
- 三扇门（开关门 / 压力门 / 激发门）共用 `DoorOpen` / `DoorClose` 两条机械门声，靠各脚本里的 `SOUND_PITCH` 区分轻重：开关门 1.0、压力门 0.82、激发门 1.18。想换成三种不同音色，只改各自的 `SOUND_OPEN` / `SOUND_CLOSE` 常量即可。
- 代码区打字和侧栏 hover 都做了节流（40ms / 45ms），快速连打、鼠标扫过列表时不会糊成一片。

## 目录结构

```
Audio/             音频素材（400 Sounds Pack / 96 Extra SFX 音效 + BGM/Corrupted Pixel World.mp3 背景音乐），约 105 MB，运行必需
Docs/              设计文档；publish/ 是 itch.io 发布页素材（发布说明 + 截图，带 .gdignore 所以 Godot 不导入）
Asserts/           美术素材
  Retro-Lines-16x16/  地形 / 角色 / 机关素材表，Sliced/ 是裁出的条带
  VFX/                死亡粒子贴图（3x3 十字点阵）
  Font/               两个像素字体（中文 12px、英文 8px）
  UI/                 界面素材包（1-bit UI pack、Retro Windows GUI），目前只取配色参考
Shader/            着色器（Key.gdshader：钥匙的三轴顶点旋转；Bullet.gdshader / BulletBurst.gdshader：子弹本体与撞墙爆开；Ground.gdshader：地面材质的厚度表现；CRT.gdshader：子视口画面的鱼眼 + 摩尔纹）
VFX/               表现层（CompileVFX.gd 编译过场 + 扫描线 / 结果辉光两个 canvas_item 着色器；LevelDissolveVFX.gd 换关溶解 + dissolve_fx.gdshader 方块溶解着色器；LevelTitleVFX.gd 进关报幕；EntryTransition.gd 从标题进关的落地过场 + snow_fx.gdshader 雪花；CollisionPeekVFX.gd 探针按下时的闪光 + collision_peek_fx.gdshader；DeathBurst.gd 死亡粒子；IDEDormantVFX.gd IDE 未激活时的方块波浪罩；ViewportDormantVFX.gd 子视口失活闪暗）
Theme/             共用资源（background.tres：背景 TileSet；ide_panels.tres：IDE 全部面板的主题；viewport_panels.tres：子视口底板 / HUD / 暂停菜单的主题；onebit_ui_panels.tres：标题菜单 / 关卡选择面板的主题（MenuButton / CellButton / LevelRow + VScrollBar），贴图切自 Asserts/UI/1Bit_UI_pack_byBatuhan；Icons/：子视口开关的 12×12 勾选框图标；font_ui.tres / font_code.tres：两个字体；project_theme.tres：项目默认主题；default_bus_layout.tres：音频总线布局 Master / Music / SFX）
Scene/             场景
  BackGround/      背景：viewport_background.tscn（各关铺满面板的滚动纹样）、title_background.tscn（标题用的旧版横移纹样）、background.tscn（TileMapLayer 装饰层）、front_ground.tscn（前景）
  Props/           地面 / 墙壁 / 出口 + 十个新物件
  Level/           关卡（level1~4.tscn 四关教学 + Level6~37.tscn 后续关卡，顺序见 Scripts/LevelFlow.gd；level5.tscn 已停用，level0.tscn 旧关，demo.tscn 物件演示关）
  ViewPort/        子视口场景（SubViewportContainer + SubViewport）
  IDE/             IDE 界面场景
  Title/           标题场景（左右分屏 + 预览角色 + 开始过场；level_select.tscn 是关卡选择面板：关卡列表 + 预览 + 雪花换台）
  Player.tscn      玩家
  PlayerSpawner.tscn   玩家生成器（关卡里手摆了 Player 就复用，否则在标记位置生成）
  CollisionShape.tscn  共享碰撞体场景
  bullet.tscn      子弹（icon.svg + Bullet.gdshader）
  bullet_burst.tscn    子弹撞墙的爆开效果（icon.svg + BulletBurst.gdshader）
  test.tscn        游戏本体（IDE + 子视口）
Scripts/
  AutoLoad/        自动加载：KeysUnit、PlayerDataManager、AudioManager、SaveManager、EventBus、AutoWiring
  Props/           物件脚本（Ground / Wall / Exit / Switch / SwitchDoor / Key / PressurePlate / PressureDoor / MovingPlatform / Hazard / HintSign / OneWayPlatform / TriggerZone / TriggerDoor）
  StateMachine/    玩家状态机
  IDE/             IDE 脚本（编辑器、编译器、执行器、编译按钮、碰撞体列表、窗口收起 / 放回 IDEWindow.gd）
  ViewPort/        子视口脚本（退出按钮、设置 / 暂停菜单、显示碰撞探针、碰撞体高亮、打开 IDE 按钮、背景滚动 ViewportBackground.gd）
  Levels/          关卡脚本（DemoWiring.gd 接线范例、PlayerSpawner.gd 玩家生成器）
  LevelFlow.gd     关卡顺序（出口交互换下一关，换关中间播方块溶解，换关后清空代码区）
  Bullet.gd        子弹（直线飞行、撞物理体爆开消失、区域穿过、超时回收）
  BulletBurst.gd   爆开效果（推 BulletBurst.gdshader 的 progress，播完自毁）
  Title/           标题脚本（TitleScreen / TitleOverlay / TitleRunner / LevelSelect）
Data/
  Text.gd          全局文本表（autoload Text）：提示牌文字 + 状态栏提示，改文案只动这里
  Player.gd        玩家控制
  PlayerData.gd    玩家数值
  CollisionShape.gd 碰撞多边形绘制
icon.svg           项目图标（子弹 / 爆开的着色器也拿它当画布）
project.godot      工程配置（输入映射、自动加载、渲染设置）
```

## 仓库

编辑在工作区 `C:\Users\ash72\Documents\这个世界不应该是这样的`，提交在暂存区 `D:\godot\the-world-should-not-be-that`。两边各自有一份 `.git`，但指向同一个远端、同一份提交历史，内容靠下面的命令单向同步（工作区 → 暂存区）：

```bash
# 把工作区同步进暂存区（跳过 Godot 缓存、编辑器临时文件、导出产物）
cd "/c/Users/ash72/Documents/这个世界不应该是这样的"
tar -cf - --exclude=.godot --exclude=.codebuddy --exclude=build --exclude='*.tmp' \
    --exclude='*.zip' --exclude=.git . \
  | (cd "/d/godot/the-world-should-not-be-that" && tar -xf -)

# 看一眼再提交
cd "/d/godot/the-world-should-not-be-that"
git status
git add -A
git commit -m "feat: ..."

# 推到远端
git push origin main
```

`build.zip`（导出的 Windows 包，35 MB）留在工作区就好，`.gitignore` 的 `*.zip` 和同步命令的 `--exclude='*.zip'` 都会跳过它。

同步必须带 `--exclude=.git`，否则会把工作区那份 `.git` 盖到暂存区头上。

同步是「只覆盖、不删除」：工作区里删掉的文件不会跟着从暂存区消失，删了什么记得在暂存区 `git rm` 一下。`git status` 里只该出现源码 / 场景 / 主题 / README 这类改动，冒出来 `.godot/`、`build/` 说明 `.gitignore` 或同步命令漏了一条。

远端是 `https://github.com/17712516022/the-world-should-not-be-that.git`，分支 `main`。

`Audio/` 是运行必需的音频素材，约 105 MB（近 500 个 wav 音效 + 一首 4.5 MB 的 mp3 背景音乐），单个文件最大约 4.5 MB，没有超过 GitHub 的单文件 100 MB 限制，所以直接用普通 Git 提交，暂时不需要 LFS。

`.gitignore` 按用途分段，逐段说明：

| 段 | 忽略什么 | 为什么 |
| --- | --- | --- |
| Godot 生成物 | `.godot/`、`.import/`、`*.translation` | 重开项目会自动重建，体积大且和机器相关 |
| 导出凭证 | `export.cfg`、`export_credentials.cfg` | 签名 / 密钥，只该留在本机（`export_presets.cfg` 是预设配置，**要提交**） |
| 导出产物 | `build/`、`export/`、`*.exe`、`*.pck`、`*.apk`、各种压缩包 | 由源码生成，不入库 |
| 编译中间产物 | `bin/`、`obj/`、`*.dll`、`*.pdb`、`*.so`、`*.dylib` | 本工程是纯 GDScript，留着防止以后接 .NET / GDExtension 时误提交 |
| 临时与日志 | `*.tmp`、`*.temp`、`*.log`、`*~`、`*.bak`、`*.orig`、`*.rej`、`*.swp`、`*.dmp`、`mono_crash.*.json` | 编辑器崩溃会留下 `xxx.tscn<数字>.tmp` 这类文件 |
| 本地覆盖 | `override.cfg` | 放机器相关设置，不该共享 |
| 编辑器与系统 | `.vscode/`、`.vs/`、`.idea/`、`.codebuddy/`、`*.user`、`*.suo`、`.DS_Store`、`Thumbs.db`、`desktop.ini`、`*.lnk` | 个人环境文件 |
| Office / WPS 临时锁文件 | `~$*`、`.fuse_hidden*` | 打开 `Docs/` 里的 `.docx` 时生成的锁文件 |
| 第三方工程与源文件 | `*.unitypackage`、`*.unity`、`*.psd`、`*.blend1` | 素材包自带的引擎工程文件和分层源文件，Godot 用不上 |
| 临时调试场景 / 脚本 | `Scene/_*_test.tscn`、`Scripts/_*_test.gd`、`Scene/_tmp_*`、`Scripts/_tmp_*`、根目录 `/_*.gd` `/_*.tscn` `/_*.gdshader` `/_*.png`（连 `.uid` / `.import`） | 手工验证功能时随手建、验完就删的（`Scene/_tmp_entry_check.tscn` 这种无头跑一遍的也算）；`/` 开头只匹配根目录，不会误伤正式目录里以 `_` 开头的文件 |

**必须提交、不要加进忽略列表**：`*.gd.uid` / `*.gdshader.uid`（Godot 4.4+ 靠它保持资源引用稳定，删了引用会断）、`*.import`（记录每张图的导入参数）、`*.tscn` / `*.tres`、`Shader/` `Theme/` `VFX/`（是源码和资源，不是导出产物）、`Audio/`（音频素材：音效 wav 和 `BGM/` 下的 mp3，运行必需）、`Docs/`、`.editorconfig` / `.gitattributes`（跨机器的编码与换行约定；文本统一 LF，png / 字体 / docx / wav 标成 `binary`）。

## 约定

**碰撞形状**

- 物件的碰撞体是 `Scene/CollisionShape.tscn` 的实例，类型是 `CollisionPolygon2D`。
- 形状**不由脚本生成**：在关卡场景里实例化物件后，右键实例勾选「可编辑子节点」，选中 `XxxCollisionShape`，用多边形工具手动画点。这套点是关卡场景里的实例覆盖，不会改 `Scene/Props/` 里的原始场景。
- 想让它能被规则语言改，碰撞体上的 `modiferable` 要勾上（`CollisionShape` 脚本里的导出项）；没勾的不会进侧边栏，代码里写了也会报“未知的碰撞体”。
- 关卡里每个物件实例的名字要**在本关内唯一**（`Ground_1`、`Ground_2`、`Wall_1`……）：规则语言用 `<物件名>.collision` 定位碰撞体，重名就分不清了。碰撞体子节点保留 `GroundCollisionShape` 这种原名字，不用管。
- 所有物件脚本统一以 `collision` 暴露碰撞体（`ground.collision` / `wall.collision` / `door.collision`……），脚本不会覆盖你画的多边形。
- 新物件的碰撞体默认都勾了 `modiferable`，全部能进侧边栏、能写规则；`SwitchDoor` / `PressureDoor` 例外（只由开关 / 压力板控制，默认不勾）；不想要就把那个实例的勾去掉。

**精灵**

- 地面 / 压力板用 `TextureRect` 平铺：`stretch_mode = TILE`、`texture_filter = Nearest`、`expand_mode = IGNORE_SIZE`。调宽度改 `offset_right - offset_left`，不要改用 `scale` 拉长（地面自身的 `scale = (3, 1)` 是为了让 16px 地形块对上 48px 的格子，改之前先确认碰撞体尺寸）。
- 墙 / 开关 / 开关门 / 压力门 / 激发门 / 钥匙 / 移动平台 / 单向平台用 `Sprite2D` + `AtlasTexture` 直接裁 `Asserts/Retro-Lines-16x16/Environment.png`（墙和门用 `With-Background` 版，内部是实心深色；压力门 / 激发门复用开关门的图，靠暖色 / 粉色 `modulate` 区分）；`texture_filter` 保持 Nearest。
- 出口 / 伤害区 / 提示牌 / 激发区域用 `AnimatedSprite2D`，帧也是 `AtlasTexture` 直接从素材表裁，不单独存 png；`_ready()` 里统一 `play("default")`，要加动画就在 `SpriteFrames` 里新建一段。脚本里的精灵引用用 `%唯一名`（如 `%KeySprite2D`），改名时只改场景里的唯一名。
- 背景是独立场景 `Scene/BackGround/background.tscn`，TileSet 存外部资源 `Theme/background.tres`；关卡里要视差就在 `Parallax2D` 下实例化它，`scroll_scale` 越小离得越远。图案（Patterns）存在 TileSet 里，不随关卡走。
- 着色器 `Shader/Key.gdshader` 的 `rotate_x` / `rotate_y` / `rotate_z` 是 **0~1 的比例**（内部乘 `TAU`），不是角度；`pivot` 是**局部像素坐标**，默认 `(0, 0)` 就是节点原点，要绕贴图中心转得自己填。
- 写 `canvas_item` 着色器时别写 `texture(TEXTURE, UV) * COLOR`：片元阶段的 `COLOR` 进来时已经乘过贴图，再乘一次等于把画面平方一遍（中间调会被压得很暗）。要拿 `modulate` 就在 `vertex()` 里存进 `varying`，片元里只乘那一个。`Shader/CRT.gdshader` / `VFX/snow_fx.gdshader` 都是这个写法；`Shader/Ground.gdshader` 还是旧写法，地面颜色实际上被平方过。
- 子弹 / 爆开这两处**没有美术素材**：`Scene/bullet.tscn` 和 `Scene/bullet_burst.tscn` 都挂 `icon.svg` 当画布（32×32 / 128×128），形状、颜色、发光全部在 `Shader/Bullet.gdshader` / `Shader/BulletBurst.gdshader` 里按 UV 算。想换外观调材质上的 uniform，不要另找图贴上去；要换尺寸改根节点 `Sprite2D` 的 `scale`（判定框在 `bullet.tscn` 里是固定的 16×7 矩形）。

**物件行为**

- 开关只认玩家、只在 `interact`（E）时切换，发 `switch_toggled(is_on, switch_node)`；它不直接操作别的物件，开关门这一环由 `AutoWiring` 接（门填了 `switch_name` 就只认这个名字，留空则归本关离它最近的开关）。
- 开关门全程保留碰撞：`set_open()` 只改门体位置（`_physics_process` 里沿 `open_offset` 滑过去），靠位移让出通道，不再靠关 `enabled` 放行。
- 压力门是压力板的配套物件，由 `AutoWiring` 在板子状态变化时调 `set_pressed(pressed)`（`plate_name` 填了就只认那块板，留空则归本关离门最近的压力板）。默认压住就开、松开就关，`open_when_pressed = false` 反过来；和开关门一样全程保留碰撞，只靠位移让出通道。
- 压力板的判定只看判定区里有没有物理碰撞：玩家 / 移动平台 / 刚体算，`Wall` 这类静态块也算（规则把墙的碰撞体挪进判定区，板子就被压住），只有 `Ground` 不算 —— 板子是嵌在地面上摆的，地面本来就在判定区里，算进去板子永远是按下状态。反过来说，**别用 `Wall` 当地板铺在板子下面**，地板用 `Ground`；联动压力门同样由 `AutoWiring` 自动接。
- 钥匙一关只放一把，没有 `key_id`；拾取后 `PlayerDataManager.has_key = true`、发 `key_picked`、自己缩小消失。进入新关卡时由 `Player._ready()` 清零；出口的 `requires_key` 打开时，没钥匙按 E 只红闪抖动、不切关。
- 移动平台沿 `travel` 从摆放位置出发往返，`duration` 是单程秒数；`moving` 控制启停（`set_moving()` 供信号联动），暂停时停在当前位置；规则改的是碰撞体在平台里的偏移，不会和平台自身的位移打架。
- 提示牌靠近自动显示世界内气泡（`PanelContainer` + `Label`），离开隐藏；同时发 `hint_requested(text, sign_node)`，以后接对话框连这个信号。
- 伤害区只广播 `player_hit_hazard`，死亡表现和复活都由玩家自己处理：`Player` 收到信号切到 DEAD，`PlayerDeadState` 播 Die、喷粒子、震相机并计时，到点调 `Player.respawn()` 回出生点、清速度、相机直接跳回、0.5 秒无敌闪烁。代码和已编译规则都不动。
- 子弹只做表现：`body_entered` 撞到物理体就生成 `bullet_burst.tscn` 再自毁，**不广播任何事件、不改任何状态**，也**不接** `area_entered`（区域一律穿过）。所以以后要让它打掉东西，应该在 `Bullet.gd` 里加一段明确的判断，别指望物件那边收到通知。子弹由玩家生成在关卡根节点下，换关时跟着关卡一起清掉，不需要另外清理。
- 单向平台是 `CollisionPolygon2D.one_way_collision = true`，只能从下往上穿过；注意这个属性对 `Area2D` 无效，单向平台必须挂在 `StaticBody2D` 下。
- 激发区域只认玩家和 `Area2D`：进判定区就算一次激发，每次固定持续 `active_duration`（默认 5 秒），时间到自动解除，不跟着物体离开走；激发期间再被碰到会重新计时。地面 / 墙 / 平台这类物理体不算（判定区常和地面压在一起，算进来就永远是激发状态）。它只发 `zone_activated` / `zone_deactivated`，不内置游戏逻辑；动画只是表现（`default` 待机、激发期间播 `active`），关卡逻辑按 `zone` 节点引用去认它。
- 激发门是激发区的配套物件，由 `AutoWiring` 在激发 / 解除时调 `set_open(true / false)`（`zone_name` 填了就只认那个激发区，留空则归本关离门最近的激发区）；开多久由激发区的 `active_duration` 决定，门不另算时间。和另两种门一样全程保留碰撞，只靠位移让出通道。

**事件**

- 出口进入时发 `EventBus.player_enter_exit(body)`，不要在物件里直接找关卡管理器。
- 站在出口判定区域里按 `interact` 时发 `EventBus.player_interact(body, target)`，`target` 是那个出口节点；只认 `Player`，地面压进判定区不算；`requires_key` 的出口在没钥匙时不会发这条。
- 开关 / 压力板 / 钥匙 / 伤害区 / 激发区域 / 提示牌都只发各自的事件（见 `EventBus.gd`），不要在物件里互相拿引用。
- 信号由 autoload 或关卡脚本接线：开关 → 开关门、压力板 → 压力门、激发区 → 激发门 由 `Scripts/AutoLoad/AutoWiring.gd` 全局自动接（按 `switch_name` / `plate_name` / `zone_name` 或就近配对，关卡里不用写脚本）；其余关系照 `Scene/Level/demo.tscn` 根节点挂的 `Scripts/Levels/DemoWiring.gd` 各写一份，它示范了开关 → 移动平台、压力板 → 单向平台碰撞、激发区 → 尖刺碰撞。`LevelFlow` 消费 `player_interact` 和 `key_picked`。不要往物件里加联动。
- 新增事件时统一往 `EventBus.gd` 里加信号，物件只负责 `emit`。

**玩家**

- 状态机：一个状态 = `PlayerStateMachine` 下的一个子节点，在检查器里把 `state` 选成对应枚举值即可，切换只发信号。
- `physics_process` 里先 `move_and_slide()` 再跑状态机，这样状态读到的 `is_on_floor()` 是当帧结果。
- 起跳判定在 `Player._player_jump()`，只看两个窗口：土狼时间（离开地面后还能跳）和跳跃缓冲（落地前提前按），都从 `PlayerData.coyote_time` / `jump_buffer_time` 读，默认 0.2 秒，不要在别处写死。
- 出生点由关卡里的 `PlayerSpawner`（`Scene/PlayerSpawner.tscn`）决定：关卡里手摆了 `Player` 时它不再生成第二个，否则在标记位置生成；`Player.respawn()` 始终读生成器的坐标，玩家自己不存出生点。想改出生 / 复活位置，挪生成器；想换角色，改 `PlayerSpawner.gd` 里的 `PLAYER_SCENE`。
- `Player.respawn()` 只把角色放回去，不重载场景，所以代码和已编译的规则都保留；再次编译时规则仍然从关卡初始值算起。
- 死亡：`Player._on_player_hit_hazard()` 在没无敌时切到 `DEAD`；表现、计时、震屏都在 `PlayerDeadState.gd`——`enter()` 播 Die、红闪、喷死亡粒子、记下相机 offset，`_process` 抖 offset（只晃子视口，不晃 IDE；平方衰减）并走计时，到点调 `Player.respawn()`，`exit()` 时还原相机 offset。`Player._physics_process` 在 `is_dead()` 时整帧跳过（不读输入、不加重力、不移动），`is_invulnerable()` 也认这段冻结时间，伤害区不会重复触发。死亡时长 / 震屏幅度 / 时长是 `PlayerDeadState` 上的 `@export`，在 `Player.tscn` 的节点检查器里改；Die 动画在 `Player.tscn` 的 `SpriteFrames` 里是 `loop = 0`，停在最后一帧。

**子视口**

- `SubViewport` 是独立的 `World2D`：玩家、地面、相机必须放在同一个 `SubViewport` 里，只把玩家拖进去而地面留在外面会直接掉穿。
- 相机挂在 `Player/Camera2D`，`SubViewport.size` 就是相机的可视范围；想改取景调 `zoom` 或改视口尺寸。
- 容器 `stretch = true` 时子视口尺寸跟容器走，不要手填 `SubViewport.size`。
- 刻度尺 `UI/Ruler` 画在子视口上面的 UI 层，世界坐标从子视口的 `canvas_transform` 反算，不依赖 `Camera2D` 节点：改 `zoom`、加相机限制都不用动它。刻度间隔会按缩放自动在 50/100/200/500…… 之间换，间隔够宽时在大刻度之间再插二分 / 五分小刻度；零刻度用暗红色条标出来，交角小方章写单位 `px`。配色和 IDE 同一套 1-bit 调色板（暗底 + 奶油白发丝线），所有线都按屏幕像素取整对齐，不会发灰。

**碰撞显示**

「显示碰撞」是带冷却的探针，不是免费开关：核心玩法是「看到的和真正能站的不是一回事」，一个随时能开、一直开着的全图透视等于把答案贴在题目上；用冷却而不是次数，是因为次数会被玩家「省着用」，冷却只是让玩家等一会儿，想看清的时候总能看清。想看清某个具体物件时不走冷却——在 IDE 侧边栏点中它就行。

- 碰撞体画不画由 `EventBus.is_collision_shown(collider)` 一处判断，两条来源：探针亮着（`collision_display_visible`，本关全画）或这个碰撞体是 IDE 里选中的那个（`inspect_target`，只画一个）。`CollisionShape` 和高亮层连 `collision_display_changed` / `inspect_target_changed` 重画，只跳过绘制，物理照旧；换关后新实例化的碰撞体也走同一个判断，不要各自缓存一份。
- 探针的冷却与计时都在 `EventBus` 里：`use_peek()` 亮 `PEEK_DURATION`（4 秒）并把 `peek_cooldown_left` 设成 `PEEK_COOLDOWN`（14 秒，从按下那一刻开始算，和亮着的时间重叠），`_process` 到点自动收、冷却走完发 `peek_cooldown_changed(0)`。`peek_cooldown_left` 初值就是满的（开局默认不可用），而且**冷却跨关保留**：`reset_peek()` 只收掉正在亮的探针、把当前冷却值同步给按钮，不再清零；它由 `LevelFlow._reset_collision_display()` 在每次进关 / 重启关卡时调用（位置在全黑那一帧，旧关卡的碰撞体是在遮罩底下消失的）。
- `inspect_target` 由 `CollisionList.highlight()` 设置；列表 `refresh()` 时如果选中的对象已经不在了（换关、删了物件）会清空，还在就把高亮重新挂回新关卡的 `CollisionHighlight` 上。
- 探针的「亮一下再消失」是两条线一起做的：`EventBus.peek_strength` 是亮度包络（`PEEK_FLASH_TIME` 0.12 秒内从 `PEEK_FLASH_PEAK` 1.8 掉回 1，再按 `PEEK_FADE_POWER` 在剩下的时间里收到 0），`CollisionShape` 每帧读它调填充 / 描边的透明度和过曝程度，变了才重画；屏幕那一层只是按下的一记闪光，`VFX/collision_peek_fx.gdshader` 里 `pow(1-t, 10)` 让它在 `VFX/CollisionPeekVFX.gd` 的 0.18 秒里淡透（`blend_add`，黑的地方什么都不加）。IDE 选中的那个不走包络，恒亮。
- 两声音效：点亮是 `Sound.CollisionPeek`（`sci_fi_select_big.wav`，在 `CollisionToggle` 里和按钮一起响），熄灭是 `Sound.CollisionPeekEnd`（`power_down.wav`）。熄灭那声挂在 `EventBus.peek_expired` 上——只有探针自己跑满 4 秒才发；换关 / 重启关卡中途收掉走的是 `collision_display_changed(false)`，不会响。

**IDE 界面**

- 代码区是真正的 `CodeEdit`：视觉（字体、行距、行号、当前行高亮）配在场景里，行为（着色、自动补齐、自动取焦、状态栏行列、输入过滤）在 `Scripts/IDE/CodeEditor.gd`。代码区用 `Theme/font_code.tres`（16px 像素英文字体），IDE 其它文字和状态栏用 `Theme/font_ui.tres`（12px 中文像素字体），两者分工见上面「字体」一节。
- 面板底板统一由 `Theme/ide_panels.tres` 提供，节点上只写 `theme` + `theme_type_variation`；代码区和侧边栏另外各叠了一层 `TextureRect` 格纹（16px / 8px）。逐项说明见上面「IDE 面板主题」一节。
- 侧边栏列出 `level` 组里所有带碰撞体的物件，名字是 `<物件名>.collision`（`CodeRunner.find_collisions()` 扫描，和代码里能写的路径、自动补齐的候选是同一份数据）；点中某一行只在子视口里画高亮，不动代码区，要把路径写进代码就按住该行拖进代码区松手。
- 主体 `Layout/Body` 是竖排：上面代码区，下面 180px 高的碰撞体栏（`Sidebar`）；想换回左右排就把它改成 `HBoxContainer` 并调整两侧的 `size_flags`。
- 状态栏文本由 `CodeEditor._refresh_status()` 写进 `StatusBar/Margin/Row/Cursor` 这一个 `Label`：开了自动换行并横向填满，行列 / 操作提示 / 编译消息太长时会折行，状态栏随内容增高、`Body` 相应变矮，不用手动截断。
- 写代码时按键不进子视口：`KeysUnit.is_typing()` 检测焦点是否在文本输入框里，是就返回空输入。所以切换靠「编译 / 退出」两个按钮，不靠快捷键；进关卡和换关时 `LevelFlow` 会把焦点收回子视口，默认是能直接操作角色的状态。

**版本管理**

- `*.gd.uid` / `*.gdshader.uid` 要提交，不要加进 `.gitignore`；`.godot/` 是编辑器缓存，不入库。
- 提交前先关掉 Godot：编辑中的场景会在旁边留 `xxx.tscn<数字>.tmp` 这类中间文件，已按 `*.tmp` 忽略。
- 有外部暂存仓库时，改完工作区只同步代码与资源（`Scene/`、`Scripts/`、`Shader/`、`Theme/`、`Asserts/`、`Docs/`、`project.godot`、`README.md`），不要整目录复制，免得把 `.godot/` 一起带过去。

## 许可

[MIT](LICENSE)
