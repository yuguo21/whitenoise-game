# Symbio

> **Know you. Grow with you.**
>
> **Symbio** 是一个有 AI 陪伴的成长工具：四种常驻宠物、本地 Qwen3-0.6B 对话、玩家自定义人设，还有 125 个可以走进去的声音场景。陪你走一段路，也陪你慢慢生长。

**平台**：Android / Windows · 开源免费 · 无广告、无会员、无需注册 · Godot 4 制作

**安卓下载**：到 [Releases](../../releases) 下载轻量版 APK（内置前 10 个场景，其余场景首次进入时按需下载，下载后离线可用）。

**关键词**：Symbio / AI 陪伴 / 陪伴成长 / 本地大模型 / Qwen3 / 宠物 / 声音场景 / 离线 / 开源 / Godot / Android / Windows

---

## 场景总览：11 个手工世界 + 114 个通用世界（共 125 个场景）

前 11 个是逐个手工做的：雨天漫步 / Black Hole 夜路 / Isochronic Tones 星空 / Buddhist Ceremony / Fireworks 烟花 / Dark Dungeon 蓝鲸 / Berber Tent 月下帐篷 / Autumn Walk 秋日漫步 / Flying Fortress 飞行堡垒 / Dark Seas 暗夜之海 / Cinematic East 东方电影；其余 114 个 myNoise 生成器用同一套通用引擎按「方案 B」批量生成，全部在同一个开始菜单里。

Godot 4.7 工程。双击 `运行游戏.bat`（或 `打开编辑器.bat`）即可，先进入**开始菜单**。

> bat 里都用 `set "PROJ=%~dp0"` 再 `%PROJ:~0,-1%` 去掉结尾反斜杠，**不能**直接写 `--path "%~dp0"`：那样拼出来是 `"D:\...\game2d\"`，结尾的反斜杠会把后面的引号吃掉，Godot 收到一条非法路径，直接退出（双击时窗口一闪都没有）。

## 开始菜单（menu.tscn，工程主场景）

- 列表共 **125 项**：1~11 是上面 11 个手工世界（写在 `scripts/menu.gd` 的 `ITEMS` 里），12~125 启动时从 `res://data/nw_index.json` 动态追加（114 个通用世界，见下文「通用世界」一节）。`Distant Thunder · 雨天漫步`（`res://main.tscn`）、`Black Hole · 夜路`（`res://blackhole.tscn`）、`Isochronic Tones · 星空`（`res://isochronic.tscn`）、`Buddhist Ceremony · 天上那张嘴`（`res://ceremony.tscn`）、`Fireworks · 夜晚的烟花`（`res://fireworks.tscn`）、`Dark Dungeon · 蓝鲸`（`res://dungeon.tscn`）、`Berber Tent · 月下帐篷`（`res://berber.tscn`）、`Autumn Walk · 秋日漫步`（`res://autumn.tscn`）、`Flying Fortress · 飞行堡垒`（`res://flying.tscn`）、`Dark Seas · 暗夜之海`（`res://darkseas.tscn`）、`Cinematic East · 东方电影`（`res://cinematic.tscn`）。
- **双击进入**：鼠标双击（或触屏连续轻点两下同一项，0.5 秒内）进入该世界；键盘 `↑ ↓` / `W S` 选择，`Enter` / `空格` 进入，`Esc` 退出。
- **单击拖动滑动列表**：按住（鼠标左键或单指）上下拖动即可滚动列表，松手有惯性；滚轮也行。125 项超出可视区（列表区 y 228~628），右侧有滚动条和 ▲▼ 提示。轻点一下只选中不进入。列表绘制在带 `clip_contents` 的子 Control（`scripts/menu_list.gd`）里，只画可视部分。
- 触摸屏坑：华为手机上系统模拟的鼠标事件（`device=-1`）**比触摸事件先到**，所以菜单在触摸屏设备上（`DisplayServer.is_touchscreen_available()`）整体忽略鼠标事件、只处理 `ScreenTouch / ScreenDrag`，桌面才走鼠标分支；否则一次轻点会被先处理成鼠标按下、触摸抬起又对不上号，导致拖动失效。
- 游戏里按 `Esc` 都回到菜单。

## Black Hole · 夜路（blackhole.tscn）

- 画面：一个人走在夜晚的公路上（星空、远山、路边树剪影、电线杆和下垂的电线、草丛、公路虚线），**天上有一只巨大的眼睛一直盯着他**——眼睛固定在画面的天上、跟着相机走，眼珠始终偏向人物的头，每隔几秒眨一下；越往深处走，眼睛越大、天空和眼白越红、眨得越勤。
- 手电筒和 `user_text.json` 的照字规则**与雨天漫步完全相同**（同一套 `flashlight.gd` / `texts.gd` / `text_store.gd`）。
- 声音：`data/blackhole.json` + `audio/INTERGALACTIC/` 的 20 个 ogg（Black Hole 原站的 10 图层 × A/B），播放逻辑仍是 `audio_engine.gd`。
- **越走越深**：深度 = `smoothstep(260, 3300, 人物 x)`，走的路越多声音越沉。按深度在 4 个档位之间插值：

| 深度 | 档位 |
|---|---|
| 0.00 | 原站预设 Serenity（公路入口 · 安静） |
| 0.32 | 原站预设 Inner Voices（夜路 · 被注视） |
| 0.62 | 原站预设 Cosmic Work In Progress（声音开始下沉） |
| 1.00 | 自定义深处 `[0.62,0.58,0.46,0.44,0.36,0.42,0.50,0.40,0.48,0.34]`（夜路尽头 · 深处） |

- 可走范围 x = 60 ~ 3540，世界宽 3600。

## 底部功能按钮（两个游戏都有，control_bar.gd）

底部原来的提示文字已删掉，换成左下角一排按钮：

- **返回开始**：回到开始菜单（`menu.tscn`），和按 Esc 一样。
- **手电：开/关**：等同于按 F。
- **定时退出**：点一次换一档，循环 关 → 5 → 15 → 30 → 60 分钟 → 关；开了以后按钮显示剩余时间（如「定时退出 04:57」），倒计时到 0 自动退出。
- **自动走路**：走到路的尽头掉头走回另一头，来回循环；再点一下停止；中途按方向键也会自动停止自动走路。
- **调音：开/关**：收起/展开右上角的公共调音面板（见下文「公共调音面板」一节），默认展开。

按钮只响应鼠标点击，不抢键盘焦点（空格暂停、方向键走路照旧）。

## 公共调音面板（audio_panel.gd，全部 125 个场景共用）

- **外观**：右上角（右边距 20、上边距 20）的半透明圆角深色面板（不透明度约 58%，不挡主角和手电），标题「调音面板」，10 行滑块从上到下固定叫 **音频一 ~ 音频十**（对应 myNoise 的 10 个图层），每行右边显示 0–100 的数值。
- **开关**：默认展开；底部按钮条末尾的「调音：开/关」按钮可收起/再展开（收起时按钮变灰「调音：关」）。触摸摇杆会让出面板区域，拖滑块不会带着人物走。
- **拖动滑块**：调用 `noise.set_user_level(i, v/100)` 手动覆盖该层音量（`levels[i]` 立即生效，引擎 `set_levels()` 每帧/切段写入时会跳过被覆盖的层，所以不会被下一帧冲掉）。
- **切段/换状态以新预设为准**：面板监听场景根节点的 `seg`（各叙事场景）或 `state_name`（Distant Thunder 天气状态、Black Hole 深度档位），一旦变化就调用 `noise.clear_overrides()` 清空手动覆盖，滑块自动回到新预设的值；平时每帧从 `noise.levels` 回读，所以天气/深度插值和预设切换都会实时反映到滑块上。
- **接入方式**：不用改任何场景脚本——`control_bar.gd` 的 `_ready()` 自动挂载 `scripts/audio_panel.gd`，通过 `get_tree().current_scene.get("noise")` 拿到当前场景的音频引擎（12 个主脚本都有 `var noise: Node`）。
- **调试**：`--tune:0` 隐藏面板（截图用）；`--tune:set:<层号0~9>:<0~100>` 模拟拖动某条滑块，可配 `--tune:at:<秒>` 延迟（例如 `--shot:400 --tune:set:3:60 --tune:at:1.4` 验证手动覆盖不被预设冲掉；`--shot:2200 --tune:set:3:60` 验证走段后被新预设清掉）。

## Isochronic Tones · 星空（isochronic.tscn）

- 画面：深蓝夜空 + 远山 + 地面；天上有 **10 颗不同颜色的星星**（红、橙、黄、绿、青、蓝、紫、粉、白、金），彼此用很淡的线连成星座；路边每隔 560 px 一根路灯柱（柱旁不写字）：**玩家走进哪一段，那一段的路灯就点亮**（灯头亮起并在地面打出一片光池），其它路灯是暗的，路的尽头那根永远不亮。
- **13 段路 = 13 个 myNoise 预设**（顺序同 myNoise 页面）：冥想室 Meditation Room / 白色 White / 粉色 Pink / 棕色 Brown / 专注状态 Zeroed / 深度睡眠 Deep Sleep / 深度冥想 Deep Meditation / 放松 Relaxed / 充满灵感的 Inspired / 专注 Concentrated / 学习 Learning / 清醒 Alert / 脑力 Mind Power。
- 世界 x：段 1 从 120 开始，每段 560 宽，共 13 段到 7400；可走范围 80 ~ 7340。**走到哪一段，声音就切到那一段的预设**（10 个波段 Low Delta → High Beta 的整组取值，`audio_engine.gd` 自带约 0.5 秒的音量平滑）。注：冥想室（第 1 段）和 Zeroed（第 5 段）在原站的预设值就是全 0，所以这两段是静音，照原样保留。
- **星星重新排列**：每进一个新段落，10 颗星就飘到该段专属的一组新位置（按段落号做固定种子生成，每次进去图案一样；按顺序依次出发，约 1 秒飘到位）。
- 手电筒 + `user_text.json` 照字与另外两个游戏完全相同（同一套 `flashlight.gd` / `texts.gd` / `text_store.gd`）；底部按钮条也一样。
- 声音：`data/isochronic.json` + `audio/ISOCHRONIC/` 的 20 个 ogg（10 图层 × A/B）。
## Buddhist Ceremony · 天上那张嘴（ceremony.tscn）

- 画面：暮色天空（顶深紫蓝、地平线暖橙）+ 远山 + 石板路；天空正中央有一张**巨大的嘴一直在说话**（固定在画面天上、跟着相机走）：几组音节节奏叠在一起开合，偶尔有一小段换气把嘴合上；张大了能看见舌头和上下两排牙，两侧有声波弧线。
- **12 段路 = 12 个 myNoise 预设**（顺序同页面）：冥想室 Meditation Room / 白色 White / 粉色 Pink / 棕色 Brown / 专注状态 Zeroed / 清晨火祭 Morning Fire Ceremony / 恍惚 Trancer / 仪式鼓 Ritual Drumming / 大师 Grand Master / 二重诵唱 Singing Duet / 朝圣者 Pilgrims / 祈祷与呼喊 Pray and Shout。
- 世界 x：段 1 从 120 开始，每段 560 宽，共 12 段到 6840；可走范围 80 ~ 6780。**走进哪一段，声音就切到那一段的预设**，同时那一段段头的路灯点亮（其它路灯是暗的，柱旁不写字）。注：冥想室（第 1 段）和 Zeroed（第 5 段）原站预设值就是全 0，是静音。
- 手电筒 + `user_text.json` 照字、底部按钮条（返回开始/手电/定时退出/自动走路）与其他游戏完全相同。
- 声音：`data/ceremony.json` + `audio/BUDDHIST/` 的 20 个 ogg（10 图层 × A/B）。
## Fireworks · 夜晚的烟花（fireworks.tscn）

- 画面：深夜星空 + 远山 + 地面；天上不断有烟花升空炸开——火箭拖着尾焰从地面升起，到高处炸成 64 颗火花（三种花型：环 + 内芯 / 柳枝 / 双色），带爆闪光环、火花尾焰和重力下坠。烟花在相机附近按世界坐标生成，走一路放一路。
- **10 段路 = 10 个 myNoise 预设**（顺序同页面）：冥想室 Meditation Room / 白色 White / 粉色 Pink / 棕色 Brown / 专注状态 Zeroed / 远方的新年 New Year on the Horizon / 街坊庆典 Neighbourhood Celebration / 婚礼喜宴 Wedding Party / 爆竹 Firecrackers / 远处喧闹 Distant Riot。
- 世界 x：段 1 从 120 开始，每段 560 宽，共 10 段到 5720；可走范围 80 ~ 5660。**走进哪一段，声音就切到那一段的预设**；烟花颜色换成该段色系（色相 = 段号/10，如第 6 段是青色），段头路灯点亮（柱旁不写字）。
- 手电筒 + `user_text.json` 照字、底部按钮条（返回开始/手电/定时退出/自动走路）与其他游戏完全相同。
- 声音：`data/fireworks.json` + `audio/FIREWORKS/` 的 20 个 ogg（10 个 Stem 图层 × A/B）。注：冥想室（第 1 段）和 Zeroed（第 5 段）原站预设值全为 0，是静音。
## Berber Tent · 月下帐篷（berber.tscn）

- 画面：撒哈拉沙漠的夜晚。**上空的夜空挂着大月亮、星星和天上慢慢走过的骆驼商队剪影**（五匹骆驼、第一匹带骑手，缰绳相连，跟着相机循环走过），帐内时从顶棚和布幔之间也能看到这片夜空。
- **12 段路按「帐外 → 帐内 → 睡 → 茶 → 厨房」排列**（不再按页面顺序），顺序与预设：
  1 冥想室 Meditation Room（帐外静夜沙丘，静音）/ 2 沙漠的风 Desert Wind（沙尘风线）/ 3 风吹帐篷 Wind on a Tent（条纹外帐被风鼓动、门口帘子拍打）/ 4 白色 White（掀帘入帐，吊灯、叠好的毯子）/ 5 粉色 Pink（靠垫堆、铜托盘矮桌、粉灯罩）/ 6 棕色 Brown（木箱、挂毯、棕靠垫）/ 7 专注状态 Zeroed（熄了的炉子、冷锅、空毯子，整段加一层冷色，静音）/ 8 午睡时间 Nap Time（垫上裹毯睡觉的人，飘 z 字）/ 9 深度睡眠 Deep Sleep（两个人睡）/ 10 下午茶时间 Tea Time（炉火、水壶沸腾、壶盖跳动、蒸汽）/ 11 柏柏尔厨房 Berber Kitchen（炉上大锅、墙边木架罐子、挂着的辣椒和蒜串）/ 12 慢食时光 Slow Food（炭火上的塔吉锅慢冒热气，配茶盘）。
- 世界 x：`START_X=120`、每段 560，`TENT_X=1800` 是帐篷门口：往左是外面沙丘和外帐（1230~1800），往右是帐内（1800~6840）。**走进哪一段，声音就切到那一段的预设**（10 层：Wind Gusts / Flapping / Sleepy Wind / Howling Wind / Snoring / Sleeping / Gas Stove / Boiling / Berber Kitchen / Cooking），并点亮那一段的灯（帐外是立灯，帐内是吊灯）。注：冥想室（第 1 段）和 Zeroed（第 7 段）原站预设值全为 0，是静音。
- 手电筒 + `user_text.json` 照字、底部按钮条（返回开始/手电/定时退出/自动走路）与其他游戏完全相同。
- 声音：`data/berber.json` + `audio/BERBER/` 的 20 个 ogg（10 图层 × A/B）。
## Autumn Walk · 秋日漫步（autumn.tscn）

- 画面：深秋霜后的山毛榉枯林小径（全部代码绘制）——冷灰蓝雾气、深色斑驳树干、挂霜的裸枝、枝头锈橙残叶、地面厚落叶与水洼、顶部垂下的黑色前景枯枝剪影（呼应原站封面）；飘叶、枯草、雾带随风摆动。
- **12 段路按叙事重排**（方案 B，不是页面顺序），段落名 / 预设名 / 场景联动：
  1 林缘·入林 Meditation Room（全零静音：浓雾、叶子悬停空中，画面几乎定格）
  2 霜白小径 White（白霜泛光最亮、冷色光柱、斜照光带）
  3 薄雾林道 Pink（薄雾 + 暖粉光柱）
  4 深棕叶道 Brown（琥珀暖光、落叶厚、地面偏棕）
  5 蘑菇坡 Mushroom Picker（小雨 + 水洼涟漪、树根成片发光蘑菇）
  6 鸦鸣岔口 Autumn Birds（天空 V 字鸟群、枯枝上停着 4 只乌鸦，玩家走近 150 px 内就扑翅飞走）
  7 歌树 Singing Trees（两棵大树干发暖光、向上扩散的声波弧线、金色光点上升）
  8 风起林涛 Windy Forest（风力最大：树干摇晃、枝条摆动、落叶横扫）
  9 无风空地 Zeroed（全零静音：林子中间让出一片空地，浓雾，一切静止）
  10 细雨疏林 Quiet Winds（细雨落进落叶层 + 水洼涟漪）
  11 雷雨林 Thunder & Rain（天最暗、雨最大、每 6.5 秒双闪远雷闪电、低垂雨云）
  12 尽头·孤独 Solitude（雷/雨/风/鸟/鸦/歌树全都回来；右侧林子渐稀、远山与云开天光）
- 世界 x：`START_X=120`、每段 560，共 12 段到 6840；**走进哪一段，声音就切到那一段的预设**（10 层：Distant Thunder / Wind / Wind+Birds / Footsteps / Forest Tone / Tree / Tree / Crows / Rain / Rustling Leaves）。注：冥想室（第 1 段）和 Zeroed（第 9 段）原站预设值全为 0，是静音；静音段 `calm=1`，风、落叶、涟漪全部停住。
- 手电筒 + `user_text.json` 照字、底部按钮条（返回开始/手电/定时退出/自动走路）、手机端虚拟摇杆与其他游戏完全相同；空格暂停。
- 声音：`data/autumn.json`（从 `cfg/autumnWalkSoundscapeGenerator.js` 转出，12 预设）+ `audio/AUTUMN/` 的 20 个 ogg（约 16.7 MB）。
## Flying Fortress · 飞行堡垒（flying.tscn）

- 画面：玩家提着手电，在 B-17 的铝制机身通道里从机头一路走到机尾（全部代码绘制）——灰绿铝蒙皮、横竖接缝与成排铆钉、弧形隔框、方形舷窗切出外面的天空、顶部管线和暖黄吊灯、地板格栅；舷窗外能看到流动的云层、机翼、旋转的螺旋桨模糊盘、四发重型轰炸机编队剪影。
- **14 段路按叙事重排**（方案 B），段落名 / 预设名 / 场景联动：
  1 机库·熄灯 Meditation Room（全零静音：机舱全暗、外面几乎全黑，云/桨叶/碎片全部定格）
  2 引擎暖机 Hoverfly（拂晓灰蓝天，四台发动机怠速慢转，机身轻微抖动，电台小灯闪烁）
  3 起飞 White（白昼强光、云面发白，机身抖动加快）
  4 云海巡航 Pink（粉霞云海、云层密集）
  5 沙暴航线 Brown（黄褐沙暴、能见度差，整机颠簸最明显）
  6 驾驶舱 Cockpit View（墙面上出现整块驾驶舱仪表盘：六块发光指针仪表、拨动开关、驾驶盘、顶部状态灯）
  7 飞行堡垒 B-17 Flying Fortress（晴空、大队编队从各个舷窗外掠过）
  8 开放的弹舱 Open Bay（地板中间敞开 380px，下方露出云海、下坠的炸弹与上升气流，炸弹架挂在缺口边缘）
  9 超级堡垒 B-29 Superfortress（更高更冷的天、另一支编队）
  10 塔台频道 ATC Comms（引擎全停、机身不抖：滑翔感；墙上出现整台无线电——频率窗、旋钮、喇叭格栅、挂着的耳机，绿色声波弧线从台面向上扩散）
  11 夜间轰炸 Night Bombing（黑夜星空、探照灯光柱对齐舷窗扫过、高炮火明灭、红色应急灯闪动）
  12 战争档案 WW2 Archives（旧胶片效果：棕褐罩色、颗粒、竖向划痕、四角暗角、轻微闪烁）
  13 停车·寂静 Zeroed（全零静音：全暗、引擎全停、一切定格）
  14 真实原声 The Real Thing !!! very LOUD（全开：红色火天、探照灯+密集高炮、编队、最剧烈的机身震动和红色应急灯）
- 世界 x：`START_X=120`、每段 560，共 14 段到 7960；**走进哪一段，声音就切到那一段的预设**（10 层：Rumble / Props×7 / Radio×2）。注：冥想室（第 1 段）和 Zeroed（第 13 段）原站预设值全为 0，是静音；静音段 `calm=1`，云、螺旋桨、高炮、沙暴、弹舱气流全部停住。
- 手电筒 + `user_text.json` 照字、底部按钮条（返回开始/手电/定时退出/自动走路）、手机端虚拟摇杆与其他游戏完全相同；空格暂停。
- 声音：`data/flying.json`（从 `cfg/propellerNoiseGenerator.js` 转出，14 预设）+ `audio/FORTRESS/` 的 20 个 ogg（约 4.8 MB）。
## Dark Seas · 暗夜之海（darkseas.tscn）

- 画面：深夜的海边，玩家提着手电在岸滩上走（全部代码绘制）——星空与月亮（带光晕和海面上的碎银倒影）、四层起伏的浪（远到近，带浪尖白沫和拍岸泡沫线）、礁石与碎石沙滩、海上的船。
- **9 段路按叙事重排**（方案 B），myNoise 这个生成器只有 9 个预设，正好一段一个：
  1 无风夜海 Meditation Room（全零静音：黑海、满月、海面定格、淡雾）
  2 月光如昼 White（白月光铺满海面、细碎银浪、天空最亮）
  3 薄暮粉霞 Pink（粉紫晚霞、海面泛粉）
  4 暗褐涌流 Brown（褐暗浑浊的深海、层层涌浪、低频厚重）
  5 平静海浪 Calm Ocean Waves（平缓涌浪、银亮海面、白沫多）
  6 停泊 Holds（近岸三艘抛锚的帆船：桅杆、卷帆、缆绳、锚链、暖黄船灯和倒影）
  7 水手哀歌 Sailors Lament（幽灵大帆船 The Pilgrim 慢慢漂在海上：淡青破帆、艉楼幽灵窗、桅顶幽灯、船首灯、鬼火、向外扩散的声波弧线和浓雾）
  8 海上风暴 Storm At Sea（乌云压顶、狂风巨浪、斜雨、闪电劈到海平线、倾斜颠簸的破帆船、画面晃动）
  9 死寂 Zeroed（全零静音：风浪雨骤停、海面定格、浓雾、最暗）
- 世界 x：`START_X=120`、每段 560，共 9 段到 5160；**走进哪一段，声音就切到那一段的预设**（10 层：The Pilgrim 0 / Poltergeist 2 / Anchored 0 / Underwater 3 / Open Sea 0 / Irish Coast 1 / Anchored 2 / Anchored 5 / Open Sea 5 / The Pilgrim 9，多层复用同一批 ogg）。注：Meditation Room（第 1 段）和 Zeroed（第 9 段）原站预设值全为 0，是静音；静音段 `calm=1`，浪、云、雨全部停住。
- 手电筒 + `user_text.json` 照字、底部按钮条（返回开始/手电/定时退出/自动走路）、手机端虚拟摇杆与其他游戏完全相同；空格暂停。
- 声音：`data/darkseas.json`（从 `cfg/customDarkWaters.js` 转出，9 预设）+ `audio/DARKSEAS/` 的 12 个 ogg（约 5.1 MB，CUSTOM_DARKWATERS 原样拷入）。

## Cinematic East · 东方电影（cinematic.tscn）

- 画面：一条贯穿东方的长路（全部代码绘制）——人物提着的手电照出别人的留言；共有 14 段，一段一景一声音（方案 B：按叙事重排 preset）。
- **14 段路 = 14 个 myNoise 预设**（`cfg/cinematicEasternSoundscapeGenerator.js`，10 层：Low Drums / Taiko Drums / Claps / Bass Tube / Shaku Drone / Shaku Drone / Shakuhachi / Shakuhachi / Shakuhachi / Guqin）：
  1 寂夜山门 Meditation Room（全零静音，`calm=1` 定格：暗夜牌坊、石阶、两盏暗红灯笼、淡月）
  2 雪原破晓 White（冷蓝天、雪地、雪亭与雪松、雪花）
  3 桃霞春晓 Pink（粉紫晚霞、四株桃树、飘落花瓣）
  4 黄土古道 Brown（黄褐天、土坡窑洞、土坯房、驿站旗、枯树、浮尘）
  5 雾锁长亭 Zeroed（全零静音，`calm=1`：浓雾长亭、石碑）
  6 战鼓城关 War Drums（暗红天、城墙垛口城门、两层城楼、两面战旗、大鼓震动光环、火盆余烬、画面震动）
  7 东瀛回响 Echoes of Japan（夜蓝、明月、富士山雪顶、三座鸟居与注连绳、石灯笼、樱树）
  8 神州灯火 Made in China（夜宫墙、红墙重檐大殿、成串红灯笼、高杆灯笼、暖色萤火）
  9 幻舞 Trancer（紫蓝夜、湖面、旋转法阵双环与环绕光球、光柱、浮空灯球、上升火花）
  10 余烬消逝 Evanescence（冷灰蓝、倾斜残塔、断柱碎石、残灯、淡蓝余烬）
  11 呼吸之灵 Breathing Spirit（青绿雾山、巨大坐佛剪影随呼吸起伏、背光脉动、供案香烟、萤火）
  12 双生文化 Dual Culture（中线光带；左富士、鸟居、石灯与樱，右红墙、宝塔与灯笼）
  13 东方帝国 Eastern Empire（巨型金日、四层主殿与两座侧阙楼、红墙、华表、六面龙旗、四座火盆、画面微震）
  14 灯火归夜 Lāfěiěr（星夜、远岸剪影与远塔、岸灯倒影、天灯缓缓升起）
- 世界 x：`START_X=120`、每段 560，共 14 段到 7960；**走进哪一段，声音就切到那一段的预设**（`audio_engine.gd` 按叙事顺序 `ORDER_EN` 取预设）。注：Meditation Room（第 1 段）和 Zeroed（第 5 段）原站预设值全为 0，是静音；静音段 `calm=1`，粒子、波纹全部停住。
- 手电筒 + `user_text.json` 照字、底部按钮条（返回开始/手电/定时退出/自动走路）、手机端虚拟摇杆与其他游戏完全相同；空格暂停。
- 声音：`data/cinematic.json`（从 `cfg/cinematicEasternSoundscapeGenerator.js` 转出，14 预设）+ `audio/CINEMATIC/` 的 20 个 ogg（约 14.1 MB）。

## Dark Dungeon · 蓝鲸（dungeon.tscn）

- 画面：幽暗的地牢——洞顶石钟乳剪影、远壁、石板地面、飘着的尘埃微光；**上空有一只半透明的蓝色鲸鱼在游荡**：跟着相机左右缓慢巡游（约 40 秒一个来回）、上下轻微起伏、随游动方向轻微倾斜并翻转朝向、胸鳍缓慢扇动；**每隔 5~10 秒张开一次嘴**（下颚绕铰点转开约 26°，露出暗色口腔和舌头），张嘴时嘴边冒泡泡、头顶喷水孔喷一小股水汽，合上后过一会儿再张。
- **12 段路 = 12 个 myNoise 预设**（顺序同页面）：冥想室 Meditation Room / 白色 White / 粉色 Pink / 棕色 Brown / 专注状态 Zeroed / 逃脱 The Escape / 火把行进 Torch Walk / 死路 Dead End / 黑暗回声 Dark Echoes / 地窖 The Cellar / 锁链 Chains and Locks / 深渊 Abyss。
- 世界 x：段 1 从 120 开始，每段 560 宽，共 12 段到 6840；可走范围 80 ~ 6780。**走进哪一段，声音就切到那一段的预设**，同时那一段段头的火把柱点亮（柱旁不写字）。注：冥想室（第 1 段）和 Zeroed（第 5 段）原站预设值全为 0，是静音。
- 手电筒 + `user_text.json` 照字、底部按钮条（返回开始/手电/定时退出/自动走路）与其他游戏完全相同。
- 声音：`data/dungeon.json` + `audio/DUNGEON/` 的 20 个 ogg（10 图层 × A/B）。
## Distant Thunder 玩法

- `← →` 或 `A / D` 左右走动，`空格` 暂停/继续声音，`F` 开/关手电筒（默认开着）。
- 左边是岩檐下的干燥处，往右走雨一点点变大，到最右边是瓢泼大雨。
- 人物手里拿着一支手电筒，固定朝人物面向的方向、略偏下打出一束光；走进暴雨里能看见雨丝被照亮。
- 世界里散着别人留下的字（来自 `user_text.json`），**只有被手电筒的光锥照到才显形**，光移开就暗回去。

## 手电筒

- 位置：握在手里（人物坐标的 `facing*22, -33` 处），跟着人物走、跟着朝向左右翻面。
- 方向：**固定朝前、略偏下 0.04 rad（约 2.3°）**，不能用上下键调；想转头就转身走。
- 光锥：半角 22°、射程 500 px，加色混合（`CanvasItemMaterial.BLEND_MODE_ADD`）画成两层锥形 + 灯头光晕，叠在场景和人物之上、留言与雨水之下。
- 雨水被照亮：`rain_field.gd` 每帧拿到换算到屏幕坐标的光锥，落在锥里的雨丝变亮变粗、溅射弧线也变亮。
- `F` 开关，默认开；关灯后光柱、雨丝高亮、留言全部消失，HUD 显示「手电筒 关」。

## 留言数据：user_content.json

所有字都来自 `user_content.json`：**玩家每次进入任意场景，`ContentService` 都会异步获取一次最新内容**（线路取自 `data/audio_packs.json` 的 `bases`：GitHub 直连 → 代理 → jsDelivr 逐个回退，`--dlbase:` 可覆盖；请求带时间戳绕开 CDN 缓存）。
成功后写入本地缓存 `user://user_content.json`，内容有变化时场景在 0.5 秒内**自动重新读取并重排**，不用重启；拉取失败（断网等）就继续用上一次的缓存，首次安装还没缓存时用 APK 内置的 `res://user_content.json`，单机离线不影响。
本地直接改 `user_content.json` 存盘也会在 0.5 秒内自动重新读取并重排。

当前格式（扁平数组，每条一个对象，`scene` 可选）：

```json
[
	{
		"name": "徐平平",
		"position": "30,0",
		"content": "大家都睡了吗？",
		"date": "2026-12-17 12:18"
	},
	{
		"name": "赞助者",
		"position": "420,40",
		"content": "赞助留言示例",
		"date": "2026-12-22",
		"scene": "autumn"
	}
]
```

- `name` 写这句话的人，`position` 是 `"x,y"`：`x` 是世界里的横坐标，`y` 是往上抬多少（0 = 地面），`content` 正文，`date` 时间。
- `scene` 可选：不写或 `"*"` = 所有场景都显示；写场景名（如 `"autumn"`、`"nw_rain"`，即 `.tscn` 文件名）或数组 = 只在对应场景显示。
- 远程内容会做校验：最多 400 条、单条最多 200 字、坐标做范围收敛，解析失败/格式异常不会覆盖旧缓存。
- 旧格式（`[{"李大力":{"position":…,"content":…}}]`）也还能读，两种混着写都行。
- 文字**左边缘就落在坐标 x 上**（position 的 x 就是这条文字的 x 坐标），往上排在那条坐标的竖线上方，只有被光锥扫到才显形；光移开就暗回去。
- 全角逗号 `，`、全角引号这些手写标点只在**字符串外面**自动纠正成半角，正文里的中文标点（比如「大家好，我是…」里的「，」）原样保留。
- 世界左边多留了 320 px（`scenery.gd` 的 `LEFT = -320`，相机 `limit_left` 同步），`x=30` 这种很小的坐标也能整个露在画面里。

## 路尽头赞助立牌（盈利功能）

全部 125 个场景由 `control_bar.gd` 自动挂载 `SponsorStand`（`scripts/sponsor_stand.gd`）到场景根节点：

- 路的尽头（`player.max_x` 内侧 150 px / 350 px，间距 200 px）并排两块立牌，平时只是暗色立牌轮廓；**只有手电光柱照到才显形**，显形后牌面显示收款码，牌子上方显示 `thanks` 感谢语和 `perk` 权益说明（如「赞助满 299 元，可在场景任意位置留下一句话」）。
- 文案、牌子名称、收款码图片都在 `data/sponsor.json` 里配：`boards[0].qr` / `boards[1].qr` 默认指向 `res://assets/sponsor/wechat.webp`、`res://assets/sponsor/alipay.webp`。图片不存在时牌面显示「收款码待放置」占位文字，不会伪造二维码。
- 当前 `assets/sponsor/wechat.webp` / `alipay.webp` 已放入真实收款码（136×136 黑白重绘，牌面白底留 12 px 静区、最近邻采样，手电照到后二维码快速转为全不透明，保证截图可直接解码）；`thanks` 为「感谢赞助，愿每一段夜路都有光。」，`perk` 暂留空。
- 收款码图片请用 `webp`（或替换 `qr` 路径为其它已导入图片格式）；导出预设的排除过滤里有 `*.png`，放在 `assets/sponsor/` 下的 `webp` 图片会被打进 APK。
- 调试：`-- --sponsor-cfg:/绝对路径/sponsor.json` 可临时换一份立牌配置预览；`--sponsor-cfg` 仅桌面调试用。
- 299 元赞助者的话由作者手动加进仓库根目录的 `user_content.json`（`name` 写赞助者署名、`position` 选坐标、可选 `scene` 指定场景），玩家进场景时自动拉取显示。

## 排版：同坐标 / 靠近的坐标不叠字

`texts.gd` 的 `compute_layout()` 负责排版，完全按实际文字宽度算，不是固定行高硬叠：

1. 每条正文超过 320 px 就按字折行（中文没有空格，逐字折最稳），名字·时间小字也算进方框宽度。
2. 每条留言得到一个包围框：宽度取最长一行的实际像素宽，高度 = 行数 × 22 + 16（有名字·时间时）。
3. 按 x 从左到右依次落位，框的左边就是坐标 x（文字左对齐），底边在坐标锚点高度上；**新框只要和已放好的任何一个框相交（横向、纵向各留 12 / 8 px 空隙），就把整条抬到那个框的上边**，再重新检查，直到不碰任何框。
4. 所以同坐标的多条会往上摞，x 相近、字又宽的两条也会错开，不会糊在一起。

改一下 `texts.gd` 顶部的常量就能调：`MAX_TEXT_W`（单行最宽）、`LINE_H`（行高）、`PAD_X / PAD_Y`（框间最小空隙）。

## 光照判定

留言的显形亮度由它在光锥里的位置决定，不是简单的开关：

```
角度差 fa = 1 - |夹角| / 光锥半角      （在半角之外直接为 0，看不见）
距离   fd = 1 - 距离 / 照射距离
亮度   = clamp(pow(fa, 0.72) * (0.45 + 0.55 * fd) * 1.9, 0, 1)
```

- 每条留言还有 7/s 的指数平滑，所以是淡入淡出，不会硬闪。
- 判定用的是那个坐标点（`GROUND_Y - 64 - y`），同一坐标叠起来的多条字共享这一个点。

## 音频逻辑（完全照 myNoise）

声音只用一份素材：`audio/THUNDER/` 里 Distant Thunder 的 20 个 ogg（10 图层 × A/B 两条互不相同的录音）。

1. **A/B 双流交替**：每层同时只播一条，当当前段**剩余不到 1 秒**时，另一条从 0 开始播、两条同时跑 1 秒交叉淡化，旧的再跑 0.2 秒后停掉。这样长听不出循环接缝。
2. **音量换算**：`音量 = 滑块值³ × 主音量`，和原站 `volume^3` 一致，所以 0.4 的滑块只有约 6% 能量，手感才对。
3. **预设即状态**：直接使用原站那 12 套预设（Still Dry / First Drops / Getting Wet / Calm Storm …）的 10 个数值，天气变化时在这些档位之间插值，不做硬切。
4. 启动时 1 秒淡入，避免突然出声。

对应关系（雨强 0→1）：

| 雨强 | 用到的预设 | 场景里的状态 |
|---|---|---|
| 0.00 | Still Dry | 岩檐下 · 干燥 |
| 0.22 | First Drops | 零星落雨 |
| 0.50 | Getting Wet | 雨势渐起 |
| 0.78 | Calm Storm | 风雨交加 |
| 1.00 | Calm Storm ×1.35（自定义） | 暴雨如注 |

## 天气 → 画面

- 雨丝是屏幕空间的线段，方向和"风速/落速"一致，跟着风斜着下；落地生成溅射弧线。
- 植物全部代码绘制：草叶和树冠用 `sin(t + seed) × 风力` 摆动，和雨强同源。
- 天空、云层、远山、水洼随雨强变暗变湿；雷雨时随机闪白一下。
- 相机水平跟随，世界 x 从 -320 到 3000，可走范围 60~2940。

## 文件

```
game2d/
├─ 运行游戏.bat        直接开跑（进开始菜单）
├─ 打开编辑器.bat      用 Godot 编辑器打开
├─ project.godot       主场景 = menu.tscn
├─ menu.tscn           开始菜单（纯文字列表）
├─ main.tscn           Distant Thunder 雨天漫步（只有一个根节点，子节点全部代码创建）
├─ blackhole.tscn      Black Hole 夜路
├─ isochronic.tscn     Isochronic Tones 星空
├─ ceremony.tscn       Buddhist Ceremony 天上那张嘴
├─ fireworks.tscn      Fireworks 夜晚的烟花
├─ dungeon.tscn        Dark Dungeon 蓝鲸
├─ berber.tscn         Berber Tent 月下帐篷
├─ autumn.tscn         Autumn Walk 秋日漫步
├─ flying.tscn         Flying Fortress 飞行堡垒
├─ darkseas.tscn       Dark Seas 暗夜之海
├─ cinematic.tscn      Cinematic East 东方电影
├─ user_text.json      留言数据（只读）
├─ data/thunder.json   从 cfg/thunderNoiseGenerator.js 转出来的配置（图层标签、预设、20 条音频路径）
├─ data/blackhole.json 从 cfg/intergalacticSoundscapeGenerator.js 转出来的配置
├─ data/isochronic.json 从 cfg/isochronicBrainwaveGenerator.js 转出来的配置
├─ data/ceremony.json  从 cfg/buddhistTempleCeremonySoundscapeGenerator.js 转出来的配置
├─ data/fireworks.json 从 cfg/fireworksNoiseGenerator.js 转出来的配置
├─ data/dungeon.json   从 cfg/dungeonRPGSoundscapeGenerator.js 转出来的配置
├─ audio/DUNGEON/      20 个 ogg
├─ data/berber.json    从 cfg/berberTentSoundscapeGenerator.js 转出来的配置（12 预设）
├─ data/autumn.json    从 cfg/autumnWalkSoundscapeGenerator.js 转出来的配置（12 预设）
├─ data/flying.json    从 cfg/propellerNoiseGenerator.js 转出来的配置（14 预设）
├─ data/darkseas.json  从 cfg/customDarkWaters.js 转出来的配置（9 预设）
├─ audio/DARKSEAS/     12 个 ogg，约 5.1 MB（CUSTOM_DARKWATERS 原样拷入）
├─ data/cinematic.json 从 cfg/cinematicEasternSoundscapeGenerator.js 转出来的配置（14 预设）
├─ audio/CINEMATIC/    20 个 ogg，约 14.1 MB（CINEMATIC 原样拷入）
├─ audio/FORTRESS/     20 个 ogg，约 4.8 MB（PROPELLER 原样拷入）
├─ audio/AUTUMN/       20 个 ogg，约 16.7 MB（AUTUMNWALK 原样拷入）
├─ audio/BERBER/       20 个 ogg
├─ audio/FIREWORKS/    20 个 ogg
├─ audio/BUDDHIST/     20 个 ogg
├─ audio/ISOCHRONIC/   20 个 ogg
├─ audio/THUNDER/      20 个 ogg，17.4 MB（从库里复制的同一份素材）
├─ audio/INTERGALACTIC/ 20 个 ogg，11.3 MB
└─ scripts/
   ├─ menu.gd          开始菜单（双击进入、单击拖动滑动、滚轮、键盘；调试 --sel / --scroll）
   ├─ menu_list.gd     菜单列表区（clip_contents 裁剪绘制，只画可视项）
   ├─ touch_pad.gd     手机端虚拟摇杆（屏幕任意位置按下即出摇杆、左右拖动控制走路，底部按钮条区域除外；支持多指，PC 鼠标拖动也行），由 control_bar 自动挂载
   ├─ control_bar.gd   底部功能按钮条（返回开始/手电/定时退出/自动走路/调音）+ 自动挂载调音面板
   ├─ audio_panel.gd   公共半透明调音面板（音频一 ~ 音频十 10 条滑块，默认展开可收起，走段/换状态清空手动覆盖）
   ├─ main.gd          天气状态、预设插值、闪电、相机、手电筒开关、读 user_text.json、光照判定
   ├─ bh_main.gd       Black Hole：深度、相机、手电筒、留言照明、深度→档位插值
   ├─ bh_world.gd      Black Hole 画面：夜空/星星/远山/公路/树/电线杆/巨眼
   ├─ bh_hud.gd        Black Hole 的 HUD
   ├─ iso_main.gd      Isochronic：段落判定、预设切换、相机/手电/留言
   ├─ iso_world.gd     星空：夜空、10 颗彩星（每段重新排列）、立柱与段落名
   ├─ iso_hud.gd       星空的 HUD（段落 N/13、预设名、手电状态）
   ├─ cer_main.gd      Buddhist Ceremony：段落判定、预设切换、相机/手电/留言
   ├─ cer_world.gd     暮色天空、石路、12 段路灯、会说话的巨嘴
   ├─ cer_hud.gd       祭典版 HUD（段落 N/12、预设名、手电状态）
   ├─ fw_main.gd       Fireworks：段落判定、预设切换、相机/手电/留言
   ├─ fw_world.gd      夜空、石路、10 段路灯、烟花粒子（火箭/爆闪/火花）
   ├─ fw_hud.gd        烟花版 HUD（段落 N/10、预设名、手电状态）
   ├─ dg_main.gd       Dark Dungeon：段落判定、预设切换、相机/手电/留言
   ├─ dg_world.gd      地牢（石钟乳/地面/火把柱）+ 半透明蓝鲸（巡游、张嘴、泡泡）
   ├─ dg_hud.gd        地牢版 HUD（段落 N/12、预设名、手电状态）
   ├─ br_main.gd       Berber Tent：段落判定、按叙事顺序取预设、相机/手电/留言
   ├─ br_world.gd      沙漠夜空（大月亮/星空/骆驼商队剪影）+ 外帐/帐内 + 12 段炉火睡铺茶厨
   ├─ br_hud.gd        帐篷版 HUD（段落 N/12、预设名、手电状态）
   ├─ aw_main.gd       Autumn Walk：段落判定、按叙事顺序取 12 个预设、相机/手电/留言
   ├─ aw_world.gd      秋林：12 段环境参数（风/雨/鸟/鸦/歌树/蘑菇/霜/远雷/雾/静止）+ 全代码绘制
   ├─ aw_hud.gd        秋日版 HUD（段落 N/12、段落名、预设名、手电状态）
   ├─ ff_main.gd       Flying Fortress：段落判定、按叙事顺序取 14 个预设、相机/震动/手电/留言
   ├─ ff_world.gd      机舱世界：14 段环境参数（天色/舱内亮度/震动/桨速/编队/探照灯/高炮/沙暴/电流/胶片/弹舱/驾驶舱）+ 全代码绘制
   ├─ ff_hud.gd        机舱版 HUD（段落 N/14、段落名、预设名、手电状态）
   ├─ ds_main.gd       Dark Seas：段落判定、按叙事顺序取 9 个预设、相机/晃动/手电/留言
   ├─ ds_world.gd      夜海世界：9 段环境参数（月/星/云/四层浪/月光倒影/雨/雾/闪电/静止）+ 帆船/幽灵船/风暴船 + 岸滩礁石，全代码绘制
   ├─ ds_hud.gd        夜海版 HUD（段落 N/9、段落名、预设名、手电状态）
   ├─ ce_main.gd       Cinematic East：段落判定、按叙事顺序取 14 个预设、相机/震动/手电/留言
   ├─ ce_world.gd      东方电影世界：14 段环境参数 + 场景（牌坊/雪亭/桃林/窑洞/长亭/城关/富士鸟居/宫殿/法阵/残塔/巨佛/双生/帝国/天灯），全代码绘制
   ├─ ce_hud.gd        东方电影版 HUD（段落 N/14、段落名、预设名、手电状态）
   ├─ nw_main.gd       通用世界主控（114 个 nw_* 共用）：读 metadata/cfg → 按段取预设、相机、手电、留言、HUD、按钮条、摇杆
   ├─ nw_world.gd      通用世界画面：约 26 种天色/室内底表 + 按预设修饰 + 约 75 种代码绘制道具 + 天气粒子/雾/极光/水面，约半脚本全在 _draw() 里
   ├─ nw_hud.gd        通用世界 HUD（标题、段落 N/M、段落中文名、预设名、手电状态；主题色取 world.accent）
   ├─ nw_*.tscn（114 个）通用世界场景，根节点只有 meta 里的 cfg 指向 data/nw_*.json
   ├─ data/nw_index.json 114 个通用世界的菜单索引（title/desc/scene）
   ├─ data/nw_*.json（114 个）每个通用世界的段落、中文名、主题参数（sky/ground/props/ambient/water/accent/…）、音频映射
   ├─ tools/build_nw_scenes.py 一次性生成器：解析 cfg/*.js → 写 data/nw_*.json、nw_*.tscn、nw_index.json，拷贝 audio/<DIR>/（已存在则跳过）
   ├─ audio/<114 个新目录>/ myNoise 音频原样拷入（每个 20 个左右 ogg，已 .import 齐全）
   ├─ text_store.gd    读 user_text.json（两个游戏共用）
   ├─ audio_engine.gd  myNoise 播放逻辑（A/B 交叉、v³ 音量、预设）
   ├─ scenery.gd       天空/云/远山/地面/水洼/树/草/岩檐
   ├─ rain_field.gd    雨丝与溅射（光锥里的雨丝会被照亮）
   ├─ player.gd        玩家 + 手里的手电筒外壳
   ├─ flashlight.gd    手电筒光锥（固定朝前略偏下，加色混合）
   ├─ texts.gd         只画被照亮的留言
   └─ hud.gd           左上天气状态/手电筒状态 + 底部操作提示（右上音量面板已删）
```

## 通用世界（114 个，nw_*.tscn，方案 B）

除上面 11 个手工世界外，myNoise 剩下的 114 个生成器全部用同一套通用引擎做成场景，规则统一：

- **方案 B**：预设顺序就是路段顺序。第 N 段（每段 560 px，起点 x = 120 + 560·(N−1)，段中心 = 400 + 560·(N−1)）播放 `data/nw_<id>.json` 里第 N 个预设（从 cfg 的 `presets` 原样取），走到下一段就切过去；段数等于该生成器原站预设数（最少 5 段，最多 22 段，如 `NEWBORN` 22 段、`NOTWHITE` 19 段、`POLYRHYTHM` 19 段）。
- **画面**：每段一套环境（`sky` 天色或室内配色、`ground` 地面/地板材质、`props` 每段轮换的主景和次级小景约 75 种、`ambient` 雨/雪/花瓣/落叶/尘/火星/萤火/气泡/雾/沙/星空流线/蝙蝠等、可选 `water` 水面、`aurora` 极光、`lightning` 闪电、`win_rain` 窗上雨痕、`shake` 抖动）。`Meditation Room / Zeroed / White / Pink / Brown` 这类“校准”预设会自动套修饰（去饱和压暗起雾 / 提亮 / 粉调 / 棕褐调），具名预设按段号做明度微调。
- **交互与 11 个手工世界完全一致**：手电筒（F / 按钮）、`user_text.json` 留言照字、底部按钮条（返回开始 / 手电 / 定时退出 / 自动走路）、虚拟摇杆、空格暂停、Esc 返回开始菜单。
- **音频**：`audio_engine.gd` 新增 `load_cfg(parsed)`，直接吃 `nw_main.gd` 从 JSON 读出的配置；音频来自 `audio/<原目录>/`，全部是已下载的 myNoise 原文件。
- **重新生成**：`python tools/build_nw_scenes.py`（改 `tools/build_nw_scenes.py` 里的 `T` 主题表后重跑即可；会重写 `data/nw_*.json`、`nw_*.tscn`、`data/nw_index.json`，已存在的音频目录不会重拷）。新场景记得 `--headless --import` 一次，否则资源没导入。
- **调试**：`nw_*.tscn` 支持 `--shot:<px>`（默认 400 + 560·段号）、`--wait:X`、`--save:名字.png`，和 Cinematic East 一样。
- 全量验证：114 个场景 headless 与窗口模式各扫一遍 0 报错；检查过钢琴房（暖灯室内）、咖啡馆、帐上雨声、港口、杜杜克、新西兰、铁路、鹦鹉螺、吵闹鬼、曲速航行、藏地、草原、复节奏、北极光、日本庭园、丝绸之路、数据中心、瀑布等 18 个场景的截图。

## 调试参数

- `--shot` / `--shot:1800`：把玩家瞬移到指定 x，3.5 秒后截图到项目根目录再退出。
- `--face:-1`：截图时让人物朝左（用于照左侧的文字）。
- `--lamp:0`：截图时关掉手电筒。
- `--save:名字.png`：指定截图文件名。
- `--debug-audio`：跑 30 秒，打印 A/B 换流情况与各层电平。
- `--press:auto` / `--press:timer` / `--press:lamp`：截图前点一下对应的功能按钮。
- `--wait:X`（Buddhist Ceremony / Fireworks / Dark Dungeon / Berber Tent）：覆盖截图前 3.5 秒的等待，用来看嘴的不同相位、烟花炸开瞬间、鲸鱼张嘴或骆驼走过月亮的时刻。

例：

```
Godot_v4.7.2-stable_mono_win64_console.exe --path D:\WorkSpace\myNoise\game2d -- --shot:2400
Godot_v4.7.2-stable_mono_win64_console.exe --path D:\WorkSpace\myNoise\game2d -- --shot:480 --face:-1 --save:fl_texts.png
# Black Hole（同样支持 --shot / --face / --lamp / --save / --debug-audio）
Godot_v4.7.2-stable_mono_win64_console.exe --path D:\WorkSpace\myNoise\game2d res://blackhole.tscn -- --shot:2600 --face:1 --save:bh.png
# 菜单截图：-- --save:menu.png（--sel:1 选中第二项并自动滚到可见；--scroll:40 直接定滚动位置）
# Dark Seas 截图：res://darkseas.tscn -- --shot:4320 --wait:3.2 --save:ds.png（--wait 可等闪电）
# 通用世界截图：res://nw_northern.tscn -- --shot:1800 --wait:1.4 --save:nw.png（段中心 = 400 + 560·(N-1)）
```

## 注意

- 素材版权属 myNoise.net（Stéphane Pigeon），仅供本人离线自用，**不要分发这个工程或导出的包**。
- **手机端操作**：虚拟摇杆（`scripts/touch_pad.gd`，挂在底部按钮条里，7 个游戏自动生效）——屏幕任意位置（底部按钮条以上）按下就出现摇杆，左右拖动控制角色行走、松手即停；**摇杆指向下并保持 1.5 秒**按开始菜单顺序切换到下一个场景，**摇杆指向上并保持 1.5 秒**切换到上一个场景（首个的上一个回到最后一个；轻量版遇到未下载音频会先弹下载进度框下完再切，实现在 `scripts/scene_order.gd` 和 `scripts/control_bar.gd` 的 `go_scene()`）；没按时摇杆停在左下角做提示；底部四个功能按钮和开始菜单都能直接用手指点；`project.godot` 已设横屏 `window/handheld/orientation=0`。调试：`-- --touch:L` / `-- --touch:R` 自动按住 1.2 秒并打印角色位移，`-- --touch:D --debug-nav` 自动下指 1.5 秒切下一个场景，`-- --touch:U --debug-nav` 自动上指 1.5 秒切上一个场景。
- 已接入 Distant Thunder、Black Hole、Isochronic Tones、Buddhist Ceremony、Fireworks、Dark Dungeon、Berber Tent、Autumn Walk、Flying Fortress、Dark Seas、Cinematic East 十一款；想加别的生成器，把对应 `audio/<目录>/` 复制进来，再照 `data/thunder.json` 生成一份配置即可，`audio_engine.gd` 不用改。
- 新拷进来的 ogg 需要先让 Godot 导入一次（命令行：`Godot_..._console.exe --headless --path <工程> --import`），否则会报 `No loader found for resource`。
## 轻量版 APK 与按需下载音频

- 轻量版只把**前 10 个手工场景**的音频打进 APK（约 93MB）；第 11 个 Cinematic East 和 114 个通用世界的音频（共 115 个目录、约 1551MB）不打进包，**首次进入对应场景时自动从 GitHub 逐文件 HTTPS 下载**到应用私有目录 `user://audio_ext/<DIR>/`，下载完自动进入场景，之后离线可用。
- 清单：`data/audio_packs.json`（由 `tools/build_audio_packs.py` 生成）——`bases` 下载线路（gh-proxy.org → gh-proxy.com → raw.githubusercontent.com → jsdelivr）、`bundled` 内置目录、`packs` 每个目录的文件名与字节数、`scenes` 场景到音频目录的映射。
- 代码：`scripts/audio_store.gd`（判断内置/已下载、从 `res://` 或 `user://audio_ext/` 加载 ogg）、`scripts/audio_downloader.gd`（4 路并发、多线路回退、断点续传、按清单字节数校验）、`scripts/download_overlay.gd`（进度遮罩，取消/重试）、`scripts/menu.gd`（双击未下载场景先弹进度再自动进入；列表右侧显示「需下载 / 已下载」）；`scripts/audio_engine.gd` 改为通过 `AudioStore.load_stream()` 加载，内置/外部自动切换。
- 前提：GitHub 仓库必须是**公开**的（私有仓库匿名下载会 404）；仓库里的音频已经在 main 分支，不需要另外上传音频包。
- 导出：`pwsh -File D:\WorkSpace\myNoise\game2d\tools\export_lite.ps1`（临时把 115 个外部音频目录移到工程外再 `--export-debug Android build/Symbio_lite.apk`，结束后自动移回；产物 `build/Symbio_lite.apk`，约 132MB）。完整版导出方式不变。
- 调试：`-- --go:<序号> --debug-dl` 自动打开第 N 项并打印下载日志；`--dlbase:http://127.0.0.1:8765` 可把下载源临时指向本地/其它镜像。

## 导出 Android APK

- 已配好 `export_presets.cfg`（预设名 `Android`，包名 `com.whitenoise.weatherwalk`，应用名「Symbio」，架构 arm64-v8a，竖屏，签名用 Godot 自带 debug keystore）。
- 导出（调试签名版）：`Godot_v4.7.2-stable_mono_win64_console.exe --headless --path D:\WorkSpace\myNoise\game2d --export-debug "Android" D:\WorkSpace\myNoise\game2d\build\Symbio.apk`
- 产物：`build/Symbio.apk`。SDK 在 `%LOCALAPPDATA%\Android\Sdk`，导出模板在 `%APPDATA%\Godot\export_templates\4.7.2.stable.mono\`。
- 上架应用商店要换成正式 release keystore 并导出 release 版（`--export-release`）。

## 图标（icon/）

- `icon_square.svg` / `icon_round.svg`：方形版、圆角版 SVG 源图；`icon_square.png` 为方形版 1024×1024 导出。
- `adaptive_bg.svg` → `adaptive_bg_432.png`：Android 自适应图标**背景层**（432×432 满幅夜空渐变，不做圆角）。
- `adaptive_fg.svg` → `adaptive_fg_432.png`：自适应图标**前景层**（432×432 透明底，小狗、坐垫、月亮、Zzz 都缩放居中在 66dp 安全圆内）。
- `icon_192.png`：旧版桌面兜底图标（192×192）。
- 导出预设 `export_presets.cfg` 已填好三项 `launcher_icons/*`，安装后由华为/安卓桌面自动套蒙版（圆角方形、圆形等）裁形状，不再出现白边或圆角套圆角。
- 图案：夜空、月亮与星星下，一只垂耳小狗蜷在紫色坐垫上睡觉，头顶飘着三枚 Zzz。
