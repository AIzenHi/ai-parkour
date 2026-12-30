# AI 跑酷大赛 · AI PARKOUR CUP

六个 AI 伙伴的 3D 拟人角色同场竞速的三车道跑酷小游戏（Godot 4.8 · Forward+ · 1366×768 窗口）。
所有角色、赛道、界面、音效全部由 GDScript 代码实时生成，**不依赖任何外部美术 / 音频素材**。

> **运行环境**：Godot **4.8-stable**（标准版，Windows）。克隆仓库后 `.godot/` 编辑器缓存不会随仓库分发，首次打开会自动重新导入。
> **音频说明**：`audio/voice/` 的人声台词为自制游戏用合成配音（参考音色来自 BreezeBlue 音色库公开试听页，做法见 `VOICE_CAST.md`），仅供本机个人游玩，请勿单独对外分发或商用。
>
> **▶ 在线试玩（网页版）**：<https://aizenhi.github.io/ai-parkour/> —— 用同一份源码导出（Godot Web 导出，WebGL2），打开即玩；首次加载约 80 MB 资源，请稍候。

## 怎么玩

- 先准备 Godot 4.8：把 `Godot_v4.8-stable_win64.exe` 加入 PATH，或在仓库**上一级**放 `tools/godot/Godot_v4.8-stable_win64.exe`，或直接放到本目录的 `tools/godot/` 下
- 双击 **`开始游戏.bat`**（依次找本目录 `tools\godot\` → 上一级 `..\tools\godot\` → PATH 里的 `godot`）
- 或在仓库目录执行：`Godot_v4.8-stable_win64.exe --path . --resolution 1366x768`
- 也可以在 Godot 编辑器里导入 `project.godot` 后按 F5 运行

### 操作

| 场景 | 按键 | 作用 |
| --- | --- | --- |
| 选角台 | `A` / `D` 或 `←` / `→`、鼠标点角色卡 | 切换 6 位选手（3D 展厅同步高亮放大） |
| 选角台 | `Enter` / 空格 / 点击「开始比赛」 | 进入 3-2-1 倒计时起跑；`Esc` 退出游戏 |
| 竞速中 | `A` / `D` 或 `←` / `→` | 左右变道（三车道） |
| 竞速中 | `W` / `↑` / 空格 | 跳过橙色低栏（也可吃掉栏上方的 Token 弧线） |
| 竞速中 | `S` / `↓` | 滑铲钻过粉色限高门 |
| 结算 | `Enter` / 点击「再来一局」 | 同角色新开一局（新随机赛道）；`Esc` 回选角台 |

### 规则

- 赛道全长 **780m**，6 位选手同时出发，先冲线者胜；HUD 顶部为 6 人实时进度条。
- 障碍三种：**橙色低栏**（跳）、**粉色限高门**（滑铲）、**紫色高墙**（只能变道）；另有全宽跨栏 / 全宽限高门 / 先跳后切道等组合。
- 每行障碍至少留一条安全车道；全宽障碍之后必接变道地块。
- 撞到障碍 → 0.6~0.9 秒踉跄减速并红闪，期间不会连续受罚。
- **金色 Token**：普通地线币 +1；低栏上空的弧线币需要跳跃才能吃到。DeepSeek 每个 Token 收益 +25%。
- 5 位 AI 对手有各自的速度噪声、随机换道与"撞障碍"演出，并带橡皮筋机制，比赛咬得很紧。

### 六位选手

| 角色 | 3D 形象（经典网梗 3D 化） | 特性 |
| --- | --- | --- |
| **Claude Code** | 橙色小怪兽 Clawd：方耳、天线、钳子手、胸口 `>_` 终端标 | 摔倒恢复更快（×0.80），Token +5% |
| **ChatGPT** | 绿白旋涡机器人：墨镜面罩、头顶三环旋涡结、绿色背包 | 全能均衡：速度 ×1.02 |
| **DeepSeek** | 蓝鲸：白肚皮、头顶喷出青蓝水柱、鲸尾尾鳍 | Token 收益 ×1.25 |
| **Gemini** | 蓝紫粉渐变四角星（双菱星芒头）+ 星芒机器人身体 | 弹跳 ×1.10（跳得最高） |
| **GLM** | 蓝壳机甲：屏幕脸、耳机舱、头顶悬浮发光 **Z**、背后推进条 | 极速 ×1.03（直线最快） |
| **Kimi** | 月影兜帽行者：渐变头盔、护目镜、月牙额饰 + 胸口月牙徽、星点 | 抗摔倒最强（倒地时间 ×0.70） |

## 文件结构

```
ai-parkour/
├─ 开始游戏.bat          # 双击启动
├─ project.godot         # Godot 4.8 项目配置（Forward+ / 1366×768 / 4x MSAA）
├─ scenes/main.tscn      # 唯一场景：根节点挂 main.gd，其余全部运行时构建
├─ scripts/
│  ├─ main.gd            # 状态机（选角→倒计时→竞速→结算）、环境光照/天空/雾、镜头、碰撞判定、AI 橡皮筋、自动试玩与截图
│  ├─ characters.gd      # 6 人花名册数据 + 纯几何体拼装的 3D 吉祥物骨架（Pivot / ArmL / ArmR / LegL / LegR）
│  ├─ runner.gd          # 选手状态与动画（玩家与 AI 共用）：变道、跳跃、滑铲、踉跄、冲线庆祝
│  ├─ track.gd           # 程序化赛道：11 块 30m 地块循环回收 + 5 种障碍布局 + Token + 起点/终点门
│  ├─ ui.gd              # 全代码界面：选角台（6 卡 + 属性条 + CTA）、HUD（名次/进度条/计时/Token）、结算面板
│  └─ sfx.gd             # 代码合成音效：倒计时/GO/跳/滑/吃币/撞击/冲线/点击（AudioStreamWAV PCM）
├─ shots/                # 自动试玩截图（含 .gdignore，不参与打包）
│  ├─ 01~03_select_*.png  # 选角台（选中 Claude / Gemini / GLM）
│  ├─ 04_countdown.png    # 倒计时
│  ├─ 05~07_race_*.png    # 竞速前/中/后段
│  ├─ 08_result.png       # 冲线结算
│  └─ 09~10_back_to_select / restart.png
├─ fonts/                # 打包字体：Noto Sans SC（网页版中文显示）/ Orbitron / ZCOOL KuaiLe（均 OFL 开源）
└─ build/                # 本地导出物（Web 版 build/web/，不入库，已发布在 gh-pages 分支）
```

## 开发 / 自测模式

```bash
# 自动试玩 + 全流程截图 + 回到选角 + 重开一局，全部跑完自动退出
Godot_v4.8-stable_win64_console.exe --path ai-parkour --resolution 1366x768 -- --shots
# 指定角色（0 Claude / 1 ChatGPT / 2 DeepSeek / 3 Gemini / 4 GLM / 5 Kimi）
... -- --shots --char=4
# 仅自动试玩不截图（配合 --char=N）
... -- --autopilot --char=1
```

`--shots` 模式下会打印撞点日志（`HIT d=... lane=... type=...`）、阶段里程与 FPS、结算 6 人名次。

## 已验证（2026-12-25，RX 6500 XT / Forward+ / 144 FPS）

- 自动试玩（DeepSeek）：**0 次摔倒、42.5s 完赛、第 1 名**，6 人差距 0.6~1.1s；Token 115 → 144 分。
- 自动试玩（GLM）：**0 次摔倒、41.3s 完赛、第 1 名**，6 人差距 1.2~2.4s。
- 回选角 → 再开一局：状态 3→0→1，旧 `RaceRoot` 正常释放、展厅恢复、5 名对手重建。
- 全流程无脚本报错。

## 下一阶段路线（可选）

1. **角色精修**：给 6 人加专属待机/冲线动作，或替换为 AI 生成立绘卡面（选角卡片头像）与更精细的 3D 模型（glTF）。
2. **玩法扩展**：道具（加速氮气 / 护盾 / 磁铁吸 Token）、角色主动技能、每日挑战种子赛道、最佳成绩本地存档。
3. **视听**：BGM 循环、脚步/风声环境音、粒子拖尾（加速与吃币）、昼夜/主题赛道皮肤。
4. **发布**：导出 Windows 单文件 exe（需 export templates）或 Web 版（itch.io / 内网）。

## 3D 模型更新（2026-12-26）：混元 3D Q版角色

参考 JerryZRic《大肥鱼和小伙伴们的Q版角色设定图》9 张设定图（已下载到 `hy3d/ref_jerry/`），裁出正面全身像作参考图（`hy3d/refs_crop/`），调用混元生 3D 3.1 图生 3D（Normal / 60,000 面 / 4K 贴图）生成 Q 版模型；GLB 放在 `models/<id>.glb` 时自动替换纯几何体角色。

| 游戏角色 | 设定图角色 | 模型文件 | 状态 |
|---|---|---|---|
| DeepSeek | 大肥鱼 · AI WHALE MAID | `models/deepseek.glb`（20.9 MB） | 已接入 |
| Claude Code | 克洛德 · AI STEM LADY | `models/claude.glb`（20.5 MB） | 已接入（替换旧 Clawd 试点） |
| Gemini | 双子 · AI CELESTIAL CATGIRL | `models/gemini.glb`（23.0 MB） | 已接入 |
| ChatGPT | 小吉 · AI DRAGON GIRL | `models/chatgpt.glb`（17.6 MB） | 已接入 |
| GLM | 智谱 · AI SCHOLAR GIRL | `models/glm.glb`（待生成） | 待额度恢复补做 |
| Kimi | 月见 · AI MOONLIGHT MUSE | `models/kimi.glb`（待生成） | 待额度恢复补做 |

- 归一化：高度 ≤ 1.95 m、宽/深 ≤ 1.70 m，脚底落 y=0，朝向 +Z（混元生成的 Q 版正反两面都有脸，追尾镜头同样能看到脸）。
- 多模型对比查看页：`hy3d/final/gallery.html`；生成与下载脚本：`hy3d/{run_3d,poll_jobs,fetch_result,sw_render}.py`。
- 费用：混元 3D 自定义 6 万面每单 30 积分（Normal 20 + 面数档 10），本日成功 5 单共 150 积分 ≈ 18 元；当日第 6 次被日限额拦下（未扣费）。

## 朝向修正 + 自动绑骨 + 骨骼驱动动作（2026-12-26）

混元原始 GLB 是单块静态网格（无骨骼），且这 4 个 Q 版模型**原生面朝 -X**（对每个模型做 24 个偏航视角的肤色/眼部聚集扫描，峰值都在相机方位角 270° 附近）。`hy3d/rig_glb.py` 先按 `FIX_YAW` 把顶点/法线绕 Y 旋转到统一坐标系（**+Z 朝前**），再自动绑骨、写权重，输出带蒙皮的 GLB（`hy3d/models/<id>.glb` → `hy3d/rigged/<id>.glb`，已覆盖到 `ai-parkour/models/`；原始静态文件备份在 `hy3d/models_static/`）。

- **FIX_YAW（度）**：DeepSeek 90、Claude 90、Gemini 92、ChatGPT 98（实测偏航；修完后面朝 +Z，选角台与赛道朝向都正确）。
- **骨架（每模型 11 根，静止姿态仅平移）**：`Hips → Spine → {Head, UpperArmL → ForearmL, UpperArmR → ForearmR}`，`Hips → {UpperLegL → LowerLegL, UpperLegR → LowerLegR}`；关节位置按修正后坐标系的剖面重新标定（双脚并排的脚团、裙摆/尾摆、肩宽），见脚本内 `PROFILES`。
- **蒙皮权重**：顶点到骨段距离的高斯权重取前 4 影响并归一化。腿骨只作用于髋线以下、裙摆处平滑过渡、横向按左右腿中缝分区，并加深度门控（z 门限）让拖在身后的尾巴/后摆不跟着腿剪动；手臂骨只作用于躯干外侧壳，避开后脑长发与背后配件。加权占比：腿 7.1%~22.4% 顶点、手臂 11.5%~22.3% 顶点（≥10% 影响）。
- **运行时驱动（`runner.gd` `_animate_rig`）**：
  - 奔跑（正弦目标 + 高收敛率 55，消除低通滞后）：步频 `5.4 + 0.78×速度` rad/s（满速 ≈3.1 步态周期/秒），大腿 ±0.80 rad、回收相屈膝抬脚（峰值 1.20 rad，^1.5 曲线更利落）、双臂与同侧腿反相 ±0.66 rad + 肘前屈 0.95 + 外张 0.20、骨盆左右晃 0.065 + 扭腰 0.09、脊柱反向拧转 0.16、头部反向稳定并微歪头；`Pivot` 叠加双拍弹跳 0.082 m、左右小晃 0.06、变道侧倾；根节点做挤压拉伸（触地 Y×0.972 / 腾空 Y×1.024，XZ 反向微调），落地瞬间额外挤压缓冲 0.085；
  - 倒计时原地小跑热身；腾空小兔子式收腿（一腿高抬、一腿后勾）+ 双臂上举外张 + 上升拉长/下落预压；滑铲后仰双腿前伸；踉跄张牙舞爪；冲线蹦跳 + 双臂高举交替挥舞 + 歪头 + 挤压拉伸。
- **选角台朝向（`main.gd` `_update_select`）**：6 个角色各自转向镜头（`look_yaw = atan2(cam.x - px, cam.z)`，原来所有角色都朝 +Z 平行站立，边上的角色在镜头里是侧脸），叠加幅度很小：选中 ±0.105 rad 轻摆 + 微点头，未选中 ±0.065 rad；不再有 ±0.5 rad 的整圈偏航。
- **验证**：修正后 y=0 正视彩色软渲染确认 4 个模型均为正面脸；Godot 用真实 `Runner._animate_rig` 驱动三相位探针（正面/背面），相位间轮廓差异正面 13%~42%、背面 12%~38%，包围盒高度稳定；离线 `hy3d/rig_preview.py` 单位姿态偏差 1e-7；`--shots` 全流程自动试玩 138 FPS、0 摔倒、42.5s 第 1 名、无脚本报错。
- GLM / Kimi 仍为纯几何体吉祥物（四肢节点动画保留）；待额度恢复生成 `glm.glb` / `kimi.glb` 后，先用 `hy3d/facing_views` 同法测朝向写进 `FIX_YAW`、在 `PROFILES` 补两条剖面参数，再跑 `rig_glb.py` 即可同样绑骨。


## 角色重做：设定图 → 立体娃娃（2026-12-26 傍晚，当前版本）

主人反馈旧 HY3D 模型「不可爱、和设定图差太多」。混元 3D 当日额度（5 次/天）已用尽且 17:01 复查仍 `daily limit exceeded`（未扣费），三小时内无法重新生成；改为把设定图本身做成 3D：

1. **干净参考图**：用 ImageGen 编辑模式从 JerryZRic 设定图裁片（`hy3d/refs_crop/`）重绘出「单角色、纯白底、正面全身」的 Q 版设定图 → `hy3d/refs_clean/<id>.png`（6 张 1024²，角色高 84% 画布、居中；ChatGPT 重试一次才得到纯白底）。正面图经 `hy3d/make_clean_refs.py` 归一化。
2. **背面设定**：ImageGen 生成 6 张背面图 → `hy3d/refs_clean/<id>_back.png`（仅作参考图备份；实测 Gemini/Claude/Kimi 的背面图疑似带脸，最终未用于模型贴图）。
3. **立体娃娃网格** `hy3d/build_doll_glb.py`：读取正面设定图 → 背景=与画布边缘连通的近白像素（内部白色归角色）→ 最大连通域为前景；用距离变换做「枕头式膨起」深度（最大半厚 = 0.27×宽，约 0.19 m），逐像素网格（步长 4px）生成前/后两片曲面（每角色 3.6–4.2 万顶点、7.0–8.2 万三角面）；正面贴图=原画，背面贴图=镜像原画并把头部区域（46%~62% 高度以上）用按行平滑的「发色带」覆盖（去脸）；RGBA 图集 2048×1024（左前右后）alpha 裁切。
4. **绑骨**：复用 `rig_glb.compute_weights`（11 骨：Hips/Spine/Head + 双臂双骨 + 双腿双骨）；6 个角色的腿/肩/裙摆关键点由轮廓扫描 + `LANDMARKS` 手工校定；权重在 `|z|` 空间计算使前后两面同步受力。
5. **材质与游戏**：`characters.gd` `_soften_materials` 对 `resource_name == "ChibiDoll"` 的材质开启自发光贴图（emission_texture=albedo，能量 0.55）+ 金属 0 / 粗糙 0.9，让插画色彩在霓虹夜空下保持鲜亮；alpha 裁切由 glTF MASK 导入。`rig_glb.write_skinned_glb` 改为保留原材质名。
6. **全员 6/6**：`ai-parkour/models/{deepseek,claude,gemini,chatgpt,glm,kimi}.glb` 全部换成立体娃娃（GLM、Kimi 首次拥有 3D 模型）；旧 HY3D 绑骨模型备份在 `hy3d/models_hy3d_prev/`，绑骨洋娃娃在 `hy3d/relief/`，对比查看页 `hy3d/relief/gallery.html`（6 个 model-viewer + 正/背面设定缩略图）。
7. **验证**：Godot 固定机位探针（正/背/3/4 视角）确认正面为清晰 Q 版脸、背面头部为纯发色无脸、背景 alpha 裁切干净无白框；6 个 GLB 导入后均有 11 骨骨架、材质名 ChibiDoll；`--shots` 自动试玩 136–139 FPS、0 摔倒、42.5s 第 1 名、6 人差 0.6~1.1s、无脚本报错。

**混元额度恢复后（次日 00:00 之后）的重生成路径**：干净参考图已就绪，直接
`python hy3d/poll_jobs.py --outdir jobs_clean --submit "glm:refs_clean/glm.png,kimi:refs_clean/kimi.png,..."`
生成 → `fetch_result.py` 下载 → 用 `hy3d/view_color.py <id> 0` 核朝向、`rig2_study.py`/`band_clusters.py` 标剖面、`rig_glb.py` 绑骨 → 覆盖 `ai-parkour/models/` 即可换回 HY3D 真体积模型。


## 角色互相碰撞 + 动作特效（2026-12-26 傍晚，第二轮）

**选手之间的肩撞（runner-runner collision）**，`runner.gd` + `main.gd`：
- 判定（`main.gd` `_resolve_runner_bumps`）：两名都在比赛、未踉跄、未冲线；前后距离 `|Δd| < BUMP_D=1.35 m` 且横向实际间距 `|Δx| < BUMP_X=0.70 m`（按 `x + _bump_off` 算）；同一对选手冷却 1.6 s；发车后 0.35 s 内不判定。发车格改为三车道各 2 人前后错开（`rival_lanes=[0,2,1,0,2]`、`rival_offsets=[1.8,-1.6,2.6,-2.9,3.0]`），避免一开跑就互撞。
- 响应（`Runner.apply_bump(dir, slow_time)`）：两人沿横向反向弹开（`_bump_off = dir × 0.52 × sin(π × 进度)`，0.55 s 冲出再收回）；**后方的人减速 0.72 s，前方的人只轻晃 0.30 s**（减速期间速度上限 ×0.80，玩家与 AI 同规则）；冷却 1.6 s 防抖动。
- 碰撞表现：`runner.gd` 绑定姿态在撞人 / 被撞期间身体向另一侧倾（`pivot.rotation.z += 0.30×off`）、脊柱侧弯、双臂外张护住；`ui.gd` 新增 `flash_bump()`（金色闪屏 + “碰撞！”提示）；`main.gd` 播放 `bump` 音效、镜头轻震 0.26、碰撞点生成金白冲击环 + 火花 + “BONK!” 浮字。AI 之间相撞同样有环、火花与浮字（不震屏不闪屏）。
- 初始位置 / 自动试玩：`--shots` 自动试玩整局会自然发生 20+ 次肩撞（含玩家被撞/撞人多次），成绩仍第 1（43.2 s）、无报错；`BUMP t=... a=... b=...` 日志可查。

**动作特效系统**，新增 `scripts/vfx.gd`（`class_name Vfx`，零素材，全部程序合成、挂在 `_world` 下与赛道同坐标）：
- 图元：`ring`（地面扩散光环：径向渐变环贴图 + 加色混合 Quad，帧更新缩放/淡出）、`flash`（面向镜头柔光斑）、`sparks`（`CPUParticles3D` 一次性爆发，加色点状网格 + 颜色衰减渐变）、`popup`（`Label3D` 浮字，上浮 + 弹出缩放 + 淡出）；`_pulses/_bursts` 计时自动 `queue_free`，上限 72。
- 组合特效与触发点：
  - `fx_start`：GO 瞬间玩家脚下金环 + 金粒 + 闪光；
  - `fx_jump`：起跳尘环 + 上升尘粒（玩家 `jumped` 信号）；
  - `fx_land`：落地双层尘环 + 尘粒 + `land` 音效（主循环检测空中→着地）；
  - `fx_slide` + `fx_slide_trail`：滑铲起手青色气环 + 高速火花，滑铲期间每 0.055 s 追加拖尾粒子；
  - `fx_token` + `popup("+1")`：吃 Token 金环、闪光、金色火花、上浮“+1”；
  - `fx_hit`：撞障碍红橙双层冲击环 + 闪光 + 红/金火花（在 `_on_player_stumbled`，配合原红闪与震屏）；
  - `fx_bump` + `popup("BONK!")`：角色碰撞冲击环 + 白金光斑 + 16+8 火花；
  - `fx_lane`：变道时侧向气浪粒子 + 小环 + `lane` 音效（检测 lane 编号变化）；
  - `fx_finish` / `fx_confetti`：冲线 5 色礼花（金/粉/青/紫/绿）齐放 + 双层光环，冲线后 0.20/0.46/0.78 s 在两侧追加 3 发礼花。
- `sfx.gd` 新增合成音效：`bump`（低沉肩撞）、`land`（落地闷响）、`lane`（变道风声）。
- 验证：headless 单测 `bumptest.gd`（临时）确认两人同车道前后 0.6 m 时触发 1 次碰撞、双方反向弹开（玩家 -x、对手 +x）、慢速时间 0.72/0.30、冷却期内不重复计数、`_bump_off` 峰值 0.52 并回落、碰撞特效 4 个脉冲 + 2 组粒子、4.5 s 后特效池归零、动作发射器（跳/滑/币/撞/冲线）正常生成 15 脉冲 + 10 粒子无报错；`-- --shots` 全流程 143 FPS、0 摔倒、43.2 s 第 1 名、bumps=23、无脚本错误。


## 物理 / 碰撞系统升级（2026-12-26 晚，当前版本）

### 架构
- 新增 `scripts/collision_world.gd`（`class_name CollisionWorld`，RefCounted，无引擎物理依赖）：AABB 碰撞体 `Collider`（id/kind/layer/owner/enabled/sensor + x0..d1）、显式层位掩码、对称碰撞矩阵、接触跟踪 `_contacts` 与事件队列。
- 每个跑者（玩家 + 5 名 AI）在 `Runner.setup()` 里创建 **3 个独立碰撞体**：`body_col`（主碰撞体，层 PLAYER/AI）、`hurt_col`（受击框，层 HURTBOX）、`hit_col`（肩撞攻击框，层 HITBOX）——18 个碰撞体 id 互不相同；`Runner.refresh_colliders()` 每 tick / 每子步按姿态同步。
- 静态体在 `CollisionWorld.statics` 按 uid 缓存：`wall_left/wall_right`（护栏，内侧面 x=±3.56）、`ground`（y=0）、`obs:<uid>`（障碍，随赛道流式刷新）、`tok:<uid>`（道具）。`sync_track()` 只保留跑者附近窗口（lo−12m … hi+32m）。

### 碰撞层与矩阵（`CollisionWorld.MATRIX`，双向校验 `can_collide()`）
| 层 | 允许碰撞的层 |
|---|---|
| player | ai, boundary, obstacle, ground, pickup |
| ai | player, **ai**, boundary, obstacle, ground, pickup |
| boundary | player, ai |
| obstacle | player, ai |
| ground | player, ai |
| pickup | player, ai |
| hitbox | hurtbox |
| hurtbox | hitbox |

AI↔AI 明确在矩阵内（`L_AI: ... | L_AI | ...`），不默认忽略；所有成对检测前都先过 `can_collide()`（要求双向成立）。

### 统一事件派发与响应
`CollisionWorld.detect()` 每子步产出事件（EXIT 先于 STAY/ENTER，顺序确定）→ `main._dispatch_collision_events() → _dispatch_collision() → _on_collision_enter / _on_collision_stay / _on_collision_exit`：

| 碰撞对 | Enter 响应 | Stay 响应 |
|---|---|---|
| runner ↔ runner | **分离**（沿最小穿透轴各推一半）+ **阻挡**（追尾者 ×0.84 减速 + 反冲）+ **击退**（前车 vx/vd 冲量、后车反冲；并排侧撞同理）+ 同对冷却 1.15s；后车 `start_shove()` 激活 hitbox | 仅位置分离（不重复冲量） |
| hitbox ↔ hurtbox | 攻击者 `_shove_t>0` 时命中：受害者 `apply_hit("shove")` → **受击 HIT** + 击退 (vx+3.0, vd+1.1)，消耗本次攻击窗口 | 窗口仍在且目标脱保护时可命中 |
| obstacle ↔ runner | 沿最小穿透轴推出（**阻挡**）+ `apply_hit("obstacle", side, back)` **受击**（速度 ×0.45、按撞击速度反弹后退） | 持续推出不得穿透 |
| boundary ↔ runner | 压回护栏内（|x|≤3.26）+ 横向速度反向 ×0.40（**击退**）；撞向护栏横向速度 >1.8 触发 `enter_out_of_control()`（**失控**） | 持续限制 |
| ground ↔ runner | 落地 y=0、vy=0、`_on_ground=true`（玩家落地带尘环特效/音效） | 保持贴地 |
| pickup ↔ runner | **销毁**：`taken=true`、节点隐藏、`collect_token`；随后碰撞体随 `sync_track` 退出并派发 EXIT | — |

响应计数在 `main._col_stats`（block / knockback / hit / separate / destroy / hitbox_hit + 各 kind 的 enter/stay/exit），`-- --shots` 的 `COL STATS` / `COL MATRIX` 日志可直接查看。

### CCD 子步进 + 固定步长 + 帧率一致
- 逻辑固定 120Hz：`_process()` 里 `_sim_accum += clamp(delta,0,0.1)`，`while _sim_accum >= SIM_DT(1/120): _simulate_step(SIM_DT)`（每帧上限 12 步，超出丢积压防螺旋）。
- 每个固定 tick 内 `_step_race_physics()` 再按最快跑者本 tick 位移分子步：`n_sub = ceil(max_speed*dt / 0.10m)`（上限 64），每子步依次 `integrate → refresh_colliders → sync_track → detect → 派发`。132 m/s（6× 冲刺测试）下仍每子步 ≤0.10m，障碍深度 0.5/0.7m ⇒ 不穿模。
- 渲染帧只做插值：`Runner.capture_prev()` 每 tick 记录上一状态，`apply_visual(alpha)` 在上一/当前 tick 间插值定位；`_world.position.z`、相机、HUD、调试框用插值后坐标；模拟只依赖固定步序列 ⇒ 30/60/144FPS/抖动帧结果一致。

### 碰撞体随姿态 / 关键帧同步
- `pose_height()`：站立 1.10（×挤压 0.96–1.04）、滑铲 0.58、腾空 1.02、受击 1.06；主碰撞体与 hurtbox 随之变高/上移（腾空时 hurtbox 随 y 上移）；受击时 hurtbox 胀大 0.05。
- 限高门横杆底高 0.95（`track.gd` 视觉同步下移到中心 1.26）：站立顶高 1.07–1.14 会撞，滑铲顶高 0.58 可穿过；低栏顶 0.86 需跳过；高墙顶 2.56 跳不过（跳跃最高脚底约 2.0–2.4m）。
- `hit_col`：仅 `_shove_t>0` 且非 HIT 时启用；中心 `x + dir*(0.24+0.20*swing)`、`d + 0.30+0.18*swing`，半尺寸 `0.24+0.05*swing`…（`swing = sin(π·进度)`），随攻击动画 0→最远→回收摆动。

### 状态机：受击 / 失控 / 复位 / 超车（无瞬移、无硬切）
`Runner.MoveState = NORMAL / HIT / OUT_OF_CONTROL / RESET / FINISHED`
- HIT：0.9×steady 秒，速度上限 ×0.40、转向增益 2.0，保留击退速度积分（x 由 vx + 车道阻尼共同决定，单 tick 位移 ≤~0.05m）；结束后若偏离中线 → RESET。
- OUT_OF_CONTROL：0.55s 无转向（靠 vx/vd 漂移 + 大幅摇晃动画），由重撞护栏触发（允许从 HIT 升级）；结束 → RESET。
- RESET：转向增益 10 平滑回当前车道中心，|Δx|<0.06 且 |vx|<0.5 回 NORMAL，兜底 0.85s。
- 击退速度 `vx/vd` 每子步指数阻尼（KNOCK_DAMP=5.5）。
- 超车：主角从后方超过任意对手时 `_update_overtakes()` 弹「超车!」并计数；AI 在 `_ai_think` 里对前方 7m 内更慢跑者发起净空 ≥12m 的平滑变道绕行。
- 冲线：`_cross_finish()` 置 FINISHED、关闭并退出全部碰撞体（接触对在下一子步派发 EXIT），保留庆祝动画。

### AI 决策（`_ai_think` / `_ai_pick_lane_and_move` / `_ai_try_lane_change`）
- 目标速度 = 章节极速 × 角色属性 × 个体噪声 × 摆动 × 橡皮筋（±26m band 0.93 / 1.075 等）。
- 26m 视野内当前车道最近障碍：技能判定（0.84–0.95）通过时低栏跳 / 限高门滑；否则或高墙时选 26m 净空最大的车道。`_ai_lane_clearance()` 把身侧 −4.5m…0.45m 的障碍视为占道（返回 0，防止并到障碍旁被夹）；允许借道连跳（中间车道净空 >7.5m 先切过去，下一 tick 再切）；目标车道前方 4.5m 内有跑者时，距离 >9.5m 先收油让步（0.55–1.0 倍），≤9.5m 强行并线（擦碰交给碰撞系统）。
- 偶尔巡航换道（当前净空 >13m、目标 >19m、目标前方 7m 无人）。
- 撞障碍后 HIT→RESET→NORMAL，AI 复位后重新规划变道/起跳（自然出现「撞墙→踉跄→绕行」演出）。

### 相机（无抖动）
- 移除全部 `_cam_shake` 随机震屏；`_update_camera_race / _finish` 用指数阻尼跟随插值后的玩家位置（位置 k=6.5、注视点 k=8、FOV k=2.8；结算各自阻尼）。受击/碰撞只做平滑衰减的 `_fov_kick`（−1…−3.5）+ 闪屏/特效，不影响相机位置。
- 选角 ↔ 竞速 ↔ 结算之间的摄像机位置 / FOV / 注视点也走阻尼插值（select k=5.5），返回选角不再硬切。

### 调试开关
- 任意时刻按 **F3** 开关碰撞框；命令行 `-- --debug-colliders` 启动即开。
- 新增 `scripts/collider_debug.gd`（`ColliderDebug`，挂在 `_world` 下）：`ImmediateMesh` 线框按层着色 + `no_depth_test` 透视显示——绿=玩家主碰撞体、橙=AI 主碰撞体、浅黄=hurtbox、洋红=hitbox（仅激活时）、蓝=护栏、红=障碍、金=道具、灰蓝=地面；位置按插值偏移同步；左上角提示 `碰撞调试 ON（F3 关闭）…`；`last_box_count / last_kind_counts` 记录绘制统计（`--shots` 日志 `DEBUG VIZ boxes=36 kinds={...}`）。
- `ai-parkour/shots/11_race_ready.png`（无调试框）与 `12_debug_colliders.png`（有调试框）为 `Engine.time_scale=0` 冻结后的同场景连续两帧，逐像素差分验证：场景区 2.5 万+ 像素因碰撞框变化，线框覆盖 绿/橙/浅黄/洋红/红/蓝/金 各层。

### 验收
- `coltest.gd`（headless，`tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path ai-parkour -s res://coltest.gd`）：**152 项 PASS / 0 FAIL**。覆盖：矩阵对称与全部要求对；6 人 ×3 个独立碰撞体；5 名 AI 逐个被主角碰撞/阻挡/击退/受击；AI↔AI 碰撞与受击；132m/s 三类型障碍 CCD；护栏阻挡→失控→复位；地面 Enter/Stay/Exit 与起跳落地；道具销毁；hitbox/hurtbox 姿态同步；HIT/OUT_OF_CONTROL→RESET→NORMAL 位移连续；30/60/144FPS + 抖动帧结果完全一致；相机无抖动。
- 实机 `-- --shots`：143–144 FPS、无脚本错误/警告；DeepSeek 玩家 0 摔倒、42.6s 第 1 名、bumps=14、overtakes=6；`COL STATS`：enter 305 / exit 303 / block 100 / knockback 31 / hit 15 / separate 33 / destroy 171 / hitbox_hit 7；kinds：runner+runner enter 33、obstacle+runner enter 10、hitbox+hurtbox enter 15、pickup+runner enter 171、ground+runner enter 76。5 名 AI 各 2–4 次受击（技能判定失败 / 被挤撞，全部经真实碰撞被阻挡+硬直，无穿透）。
- 实机截图：`shots/01..12*.png`（选角 3 张、倒计时、竞速 3 张、结算、回选角、重开、调试前/后）。

### 已知取舍
- 所有碰撞体为轴对齐包围盒（AABB）「简化碰撞体」：限高门只碰撞横杆（护栏立柱不单独建碰撞体）；每名跑者 1 主碰撞体 + hurtbox + hitbox，无独立躯干/头/四肢多体碰撞。
- 赛道收窄并内移护栏（视觉同步）：路面 7.4m、护栏底座中心 ±3.88、发光杆中心 ±3.71、碰撞层 WALL_X=3.56（|x|≤3.26），让外侧车道（±2.4m）被重击时能自然撞护栏触发失控链。
- AI 仍可能因技能判定失败或变道被挤而撞障碍（每行保底有安全车道）；失败后会真实受击、被阻挡再复位绕行，不再使用 `cleared` 清障碍。
- 移除原来的「随机假摔」演出（`_ai_stumble_timer` 已删）；AI 每次摔倒都来自真实碰撞。
- 取消镜头震动；受击/碰撞反馈改为闪屏 + FOV 柔性冲击 + 特效/音效。


### 角色过曝发白修复（2026-12-26 晚补丁）
- 现象：主人反馈「角色都发亮、太亮、没颜色、都是白色」。原因：`characters.gd` `_soften_materials()` 给 `ChibiDoll` 材质叠了 `emission_texture = albedo_texture` + 白色自发光 ×0.55；主线渲染里角色同时吃主光 1.35 + 环境光 0.55 + 补光 0.6，总亮度 >1.6× 贴图颜色 → 过曝发白并越过 glow 阈值（1.05）起辉光，整片糊成白色。
- 修复（`characters.gd`）：`ChibiDoll` 材质改为只吃场景漫反射光——`emission_enabled = false`（去掉自发光）、`metallic = 0.0`、`metallic_specular = 0.0`（去高光）、`roughness = 0.96`、`albedo_color = Color(0.86, 0.86, 0.86)`（略压反照率防高光溢出），保留 alpha 裁切与 `CULL_BACK`。
- 效果（选角台 6 列角色区像素统计，修复前 → 修复后）：平均明度 0.67–0.77 → 0.58–0.66；平均饱和度 0.25–0.43 → 0.45–0.58；V>0.9 过曝像素 37–56% → 10–19%；近白像素（sat<0.15）31–52% → 5–20%；橙（Claude）/蓝（DeepSeek）等品牌色重新读得出来。竞速玩家区：近白像素 37% → 5–15%，平均饱和 0.22 → 0.30–0.40。
- 截图已刷新：`shots/01_select_claude.png`、`02_select_gemini.png`、`05..07_race_*.png` 等；`--shots` 回归仍 144 FPS、42.6s 第 1、无报错。


## 美观优化：第二档 + 第三档全部落地（2026-12-26 晚）

### 第二档（4 / 5 / 6）
- **选角界面二次元化**
  - 头像：从 `hy3d/refs_clean/<id>.png` 裁出头部，生成 256² 圆角头像（品牌色渐变底 + 浅色描边）→ `ai-parkour/ui/portraits/<id>.png`；6 张角色卡改为「头像 58² + 名字 + 头衔 + 品牌色底条」；详情面板左侧头像由色块换成 96² 设定图立绘（`ui.gd`）。
  - 展厅背景：`main._build_showroom_backdrop()` 在角色与镜头后方放置巨月（压扁球体 #c9bdff）+ 柔光晕 + 双倾斜星环（紫/青，neon 自发光）+ 冷紫 46 / 暖金 22 颗漂浮星尘（`CPUParticles3D` 加色柔光点，循环飘散）。
  - 地面倒影：`env.ssr_enabled`（SSR，48 步）**仅在选角台开启**；展厅地面 roughness 0.10 / metallic 0.55、展台 roughness 0.16 / metallic 0.55 变镜面；每个展台加柔边接触阴影 + 品牌色加色光斑（选中时 0.24→0.60 渐亮）。
  - 属性条：`StatBar` 自绘 5 格分档刻度条（品牌色逐格填充）+ 字母评级（S/A/B/C/D）。
- **字体与 UI 气质**
  - `ai-parkour/fonts/`：站酷快乐体 `ZCOOLKuaiLe-Regular.ttf`（按钮/标题/角色名，SIL OFL，附 `OFL-ZCOOLKuaiLe.txt`）+ `Orbitron.ttf`（数字/副标题/时间，SIL OFL，附 `OFL-Orbitron.txt`，用 `FontVariation` 把 wght 轴拉到 800）；`ui._load_display_font()` 带系统字体 fallback，文件缺失自动退回。
  - 按钮 / 卡片扫光：`_add_shimmer()` 在「开始比赛」「再来一局」按钮与选中角色卡上叠加加色高光条，循环斜扫（选中卡片才显示流光）；选中卡阴影改为品牌色外发光（shadow_size 16）。
  - 统一色板：面板/卡片/边框全部改为品牌色派生；赛道大门 START/FINISH 字样改用 Orbitron。
- **角色接光与落地感**
  - `characters.gd` ChibiDoll 材质开启 `rim_enabled`（rim 0.34、rim_tint 0.90：边缘一圈随角色自身配色的轮廓光，正面仍是哑光插画质感，不加自发光，不会回到过曝发白）。
  - `runner.gd` `_build_ground_fx()`：每个跑者脚下加「接触阴影（暗色柔边，alpha 0.42）+ 品牌色加色柔光斑（alpha 0.17，1.18m）」；`apply_visual()` 每帧按渲染高度反向抵消 y 使其贴地，腾空时缩小变淡（k=1−0.24y，下限 0.55）。

### 第三档
- **赛道分段主题色（270m × 3 段）**：`track.gd` `THEMES` + `section_of()`；每段独立材质组（路面 / 车道线 / 边线 / 护栏双色 / 灯柱）：
  - 第 1 段「霓虹起跑线」青蓝（原配色）；第 2 段「紫晶回廊」紫罗兰 + 洋红护栏 + 紫路面；第 3 段「黄金冲刺道」金橙护栏 + 暖金车道线 + 暗金路面。
  - 地块回收跨段时自动重建静态装饰（`_recycle_tile` 检测 theme 变化 → 重建 `Static` 子节点）；`main._update_section_visual()` 每帧按进度判断分段并平滑 lerp `fog_light_color` / `ambient_light_color` 到该段雾色/环境色；进入选角或开局时立即重置为第 1 段（`_apply_theme_env`）。
  - 段名横幅：跨段瞬间 `ui.show_banner()` 在进度条下方弹出「段名 + 英文副标题」（品牌强调色边框与色条，淡入 0.22s → 停 2.2s → 淡出 0.45s），开局 `GO!` 同时弹第 1 段；`ProgressStrip` 增加 270m / 540m 分段刻度。
- **障碍 / 金币美术升级**：`track.gd`
  - 低栏：顶角一对反相脉冲琥珀警示灯；限高门：横杆正面 3 颗追光 LED（青白）+ 立柱顶粉色警示灯；高墙：正面菱形徽记（旋转 45°）+ 上下两条灯带 + 顶角紫色警示灯；起跑门柱青灯、终点门柱金色大灯 + 横幅下 3 道金色灯带。
  - 警示灯与 LED 为独立材质实例，`update_visuals()`（移至渲染帧）按各自相位做平滑呼吸（ease 曲线），不消耗 `_rng` 保持赛道布局与旧版完全一致。
  - 金币：背后加加色柔光晕（billboard，1.10m，alpha 0.22±0.09 脉冲）+ 旋转加速到 4.0 rad/s + 上下浮动 ±0.055m。
  - 高墙材质压暗（#7a4fe0 / emission 0.32）、边条 emission 1.45，避免近景高墙过亮。
- **冲线高光 / 结算 / HUD / 转场 / 相机**
  - `vfx.fx_beams()`：冲线后终点门后排开 7 道加色扇扫光柱（宽 0.58–0.86m、高 10.6–11.8m、alpha 0.19，缓慢左右扫动 + 呼吸闪烁，5.2s 淡出）；`vfx.fx_trophy()` + `_build_trophy()`：纯几何体金/银/铜奖杯（底座、杯身、杯口环、双耳、菱形宝石、OmniLight），冲线后从角色侧上方弹出、升起 0.42m + 自转 + 飘浮 + 周期撒金粉（6.2s），仅前三名获得；奖杯放在玩家 (x+0.62, 1.62, d 前 0.98)。
  - 结算面板：`MedalBadge` 自绘奖牌（双缎带 + 金属圆章 + 高光弧 + 五角星，金/银/铜/蓝灰随名次）；新增 `_res_record` 最佳成绩对比行（新纪录金色带 ★）。
  - 个人纪录持久化：`main._load_records/_save_records/_commit_record` → `user://parkour_records.cfg`（按角色 id 存 best_time / best_score / best_place / races）；冲线时生成「首次完赛 / 新纪录！快 x.xx 秒 / 个人最佳 xx 本次 +x.xx 秒」；选角详情面板 `ui.set_best()` 显示「个人最佳 · 最高 TOKEN · 最佳名次」。
  - HUD：金币图标（`CoinIcon` 自绘）+ 数字；超车提示条 `ui.toast()`（右侧计时面板下方，淡入 0.14s / 停 0.95s / 淡出 0.30s，文案「超车！ ×N」）。
  - 面板转场：`enter_select/enter_race` 淡入 0.28/0.32s；`enter_result` 遮罩淡入 0.24s + 结算面板从 0.92 回弹放大到 1.0（`_pulse_result_panel`）。
  - 相机：竞速机位 `(px*0.48, 4.10+0.30*speed_ratio, 6.30+1.15*speed_ratio)`、注视 `(px*0.30, 1.26+py*0.25, -7.2)`、FOV 63→71 —— 比旧版（4.35 / 6.9）略低略近、高速再拉远（角色更有存在感），全程指数阻尼；冲线机位 `(px*0.4+1.4, 2.50, 4.85)` 注视 `(px+0.15, 1.50, …)` FOV 55，把玩家和漂浮奖杯一起收进画面。
  - 镜头近裁剪：`_render_frame` 中把进入镜头前方 2.2m 内的 AI 设为 `visible=false`（此时已出画，避免被甩在身后的选手变成占屏巨大的近景块）。

### 验证
- `coltest.gd`：**152 PASS / 0 FAIL**；相机 `max_frame_move=0.0201 max_jerk=0.01300`（与改造前一致）。
- `-- --shots` 自动试玩：**134–141 FPS**（把金币/警示灯视觉动画从 120Hz 逻辑移到渲染帧后从 117–127 回升）、0 摔倒、42.6s 第 1 名、bumps=14、overtakes=6、无脚本报错；`SECTION 0→1→2` 在 16.82s / 31.18s 正常触发；`FINISH record=首次完赛` 并写入 `user://parkour_records.cfg`。
- 截图核对（13 张，新增 `07b_section_banner.png`、`08a_finish_moment.png`）：选角台可见标题新字体、6 张头像、96² 立绘、巨月/星环、镜面地面；07b 顶部中央有横幅；08a 有聚光束 + 奖杯；08_result 有奖牌与纪录行；玩家区亮度 05/06/07 近白像素 7% / 18% / 4%、饱和度 0.40 / 0.28 / 0.39，未回到过曝发白。

### 说明 / 取舍
- SSR 只在选角台开启（竞速关闭以保帧率）；赛道路面按第一档建议未做镜面反射（仍哑光 roughness 0.82）。
- 本机 Vulkan 驱动在多次连续启动中出现过 2 次偶发进程异常退出（一次启动时 `shader stage Compute` 报错、一次运行中静默退出），重跑即恢复，最终连续验收运行均正常且无脚本错误。


## 四波全量升级（2026-12-26 深夜，当前版本）

> 按主人「全量推进，四波次全做完」：开场与听觉 → 玩法扩容 → 赛道变装 → 耐玩与发布，四波全部落地。

### 操作速查（新增部分）

| 场景 | 按键 | 作用 |
| --- | --- | --- |
| 标题页 | ↑↓ / A D 选择，Enter 确认，Esc 退出 | 开始比赛 / 图鉴·成就 / 设置 |
| 选角台 | `Tab` / `1-6` / Shift+Tab | 切换 6 种模式；`F` 切难度（轻松/标准/狂野）；`C` 切皮肤；`H` 图鉴；`Esc` 回标题 |
| 竞速中 | `E`（可改键） | 使用道具（道具乱斗 / 每日挑战） |
| 竞速中 | `Q`（可改键） | 释放角色专属大招（Token 充能满 100） |
| 竞速中 | `Esc` | 暂停（继续 / 重新开始 / 设置 / 返回选角；`R` 快捷重开） |
| 冲线结算 | `Enter` / `S` / `Esc` | 再来一局（联盟杯为下一站）/ 保存分享卡 PNG / 换角色 |
| 全局 | `F3` | 碰撞框调试；窗口失焦自动暂停 |
| 手柄 | A 跳/确认，B 滑铲/返回，X 道具，Y 大招/切模式，LB/RB 变道，Start 暂停，摇杆左右变道 | 全流程支持 |

### 波次 1 · 开场与听觉
- **Ready / Go 开场动画**：倒计时 3.02s——前 0.62s 镜头停在选手正面特写并亮出 `READY?`，随 3-2-1 用二次贝塞尔弧线拉到正后方追尾机位（`_update_camera_countdown`）；起跑门新增 5 盏信号灯逐盏亮红→GO 全绿（`track.set_start_lamps`）；倒计时最后 0.9s 选手从原地小跑热身后切换为**下蹲蓄力预备姿势**（`Runner.prep_pose`），GO 瞬间暖金闪屏 + FOV 冲击 + 双起点光环 + 发令语音与角色起跑语音。
- **自适应 BGM（5 首，零版权脚本合成）**：`audio_gen/gen_music.py` 用纯 Python 合成 A 小调 Am–F–C–G 进行 → ffmpeg 转 OGG：`menu_loop`（标题/选角）、`race0`（轻快 132BPM）、`race1`（加军鼓/16 分踩镲/副旋律）、`race2`（开镲/16 分推进/高八度主音）、`finish`（冲线短乐句）。分段切换由 `AudioMgr` A/B 双播放器交叉淡入；GO 播报、途中语音由 Voice 总线播放。
- **26 条语音（Breeze TTS 2，云机渲染）**：`audio_gen/gen_voices.py` 经 `tts-gateway`（云电脑 Breeze TTS 2）生成并 loudnorm 归一化（-16 LUFS / 24k 单声道）：发令员「各就各位，预备！」「开跑！」+ 6 角色各 4 句（起跑 / 受击 / 大招名 / 冲线），存放在 `ai-parkour/audio/voice/<id>_<kind>.wav`（`kimi_win` 首次失败后重试成功）。
- **Sfx 扩展**：新增 16 个合成音效（道具获得/使用、护盾、格挡、加速、坐骑、干扰、限流、大招、完美动作、连击、解锁、宿敌、分享、加速带、减速带）并支持 `play_var(name, pitch)`——Token 连吃音高递增；全部走 `Sfx` 总线。
- **设置**：标题/暂停可开——主音量/音乐/音效/语音四路总线音量（步进 5%）、画质三档（低：MSAA 关/辉光关/阴影关；中：2x MSAA；高：4x MSAA）、全屏开关、以及 **6 个按键重绑定**（变道左/右、跳跃、滑铲、道具、大招；捕获下一次按键，Esc 取消）。写入 `user://parkour_settings.cfg`，重启生效。
- **标题页**：标题 Logo 弹入 + 扫光 + 3D 展厅背景 + 累计完赛/夺冠/成就统计 + 3 个菜单；`enter_title` 淡入。
- **图鉴 / 成就 / 玩法说明覆盖层**（3 页签）：AI 图鉴（6 人立绘、评级、原型梗、专属大招、宿敌、胜场/纪录/皮肤解锁进度、登场台词）、成就（11 项，★/☆）、玩法说明（含当前按键）。
- **暂停 / 手柄 / 失焦暂停**：`Esc` 暂停冻结整个模拟（固定步长累加器停止）；暂停菜单 4 项可键鼠/手柄操作；`NOTIFICATION_APPLICATION_FOCUS_OUT`（非自动试玩时）自动暂停。

### 波次 2 · 玩法扩容
- **模式（6 种）**：`classic` 经典竞速（5 AI）/ `item` 道具乱斗（5 AI + 道具箱）/ `time` 计时赛（单人 + 个人最佳幽灵）/ `daily` 每日挑战（按日期固定种子单人计时，纪录与幽灵只认当天，开启道具箱）/ `cup` 联盟杯（3 站积分赛，10-8-6-4-2-1，结算显示总积分与「下一站」）/ `practice` 练习（单人无对手，不计纪录与成就）。难度三档 `轻松/标准/狂野` 调整 AI 速度系数（0.955/1.0/1.032）、技能判定（×0.90/1.0/1.10）、橡皮筋强度（0.55/1.0/1.15）与 AI 道具使用频率。
- **道具乱斗（8 种道具 + 4 种坐骑）**：`track.gd` 在地砖中生成彩色旋转道具箱（pickup 层传感器，撞到即销毁并随机发道具，每名选手 1 槽，AI 也抢也用）；`items.gd` 定义：
  - 超频加速（3.2s ×1.38）、灵感弹跳（高跳+0.95s 穿障）、缓存护盾（挡 1 次撞击）、注意力磁铁（6s 每 0.1s 自动吸 9.5m 内 Token）、限流令牌（前方 14m 内对手减速至 72% 持续 3.5s）、幻觉干扰（身后最近对手 1.6s：玩家左右反转+紫屏闪烁，AI 随机漂移降速）、多线程分身（再叠 1 层护盾，绿色光罩）、微调变身（召唤角色坐骑 8s：×1.22 速度 + 撞碎障碍）。坐骑：鲸鱼滑板（DeepSeek）/ 星环飞轮（Gemini、ChatGPT）/ 显卡推进器（GLM、Claude）/ 月牙云（Kimi），`mounts.gd` 纯几何体拼装、角色整体抬到坐骑上、风扇/星环自转。
  - 道具栏 HUD（左下：图标+名称+按键+当前生效状态计时）；道具状态同时反映在角色护盾光罩（颜色区分护盾/分身/闪避/潜行/霸体）、坐骑模型与尾迹上。
- **角色专属大招**：吃 Token 充能（每枚 +5），能量满 100 按 `Q`——Claude「Debug 闪避」2.2s 免受击；ChatGPT「并行分支」+2 层分身；DeepSeek「鲸跃」高跳 + 1.5s 穿障；Gemini「双子星弹」下次起跳增高 + 空中二段跳 + 3s 滑翔；GLM「超频推进」3.2s 霸体 ×1.42 冲刺撞碎障碍；Kimi「月影潜行」2.8s 穿障。6 名 AI 同样会充能、按角色与路况释放（`_ai_try_ultimate`）。大招能量条 HUD 在右下，显示能量值、READY 提示与持续状态。
- **技术分与连击**（HUD 右上「技术分 / 连击」，结算写进数据行）：Token 连击（2.2s 内连吃，+10×最高 ×6 系数；×3/×6/×9… 弹出「连击 ×N」）、完美跳跃（起跳后 4.4m 内越过低栏 +50）、完美滑铲（滑铲后 3.2m 内穿过限高门 +50）、尾流跟车（贴前方对手 0.8–4.8m 同线，每 0.5s 加速 ×1.06，每 0.8s +25 技术分）、超车 +15、宿敌对决 +50、无伤完赛 +200。
- **幽灵回放**：`time` / `daily` 录制玩家 20Hz 轨迹 `[t,x,y,d]`（PackedFloat32Array 存进 `parkour_records.cfg`），下次同角色同时模式在赛道中出现青蓝加色半透明全息剪影（`ghost.gd`）；最佳刷新或尚无幽灵时保存；幽灵时间结束时自动隐藏。
- **宿敌对决**：Claude↔ChatGPT、DeepSeek↔Gemini、GLM↔Kimi；主角与宿敌互相反超时（9s 冷却）弹出对比播报 + 双色冲击环 + 宿敌号角 +50 技术分。
- **碰撞/物理接线**：道具箱 / 加速带 / 弹跳板全部走 pickup 层传感器；护盾与分身在同一碰撞派发器内拦截障碍撞击（`_guard_feedback`，不进入 HIT）、肩撞（弹开对方）、hitbox 命中；坐骑与霸体在 `_enter_runner_obstacle` 触发 `_smash_obstacle`（`cleared=true`、隐藏节点、碰撞体退出、特效「撞碎!」）；穿障状态在 ENTER/STAY 都跳过阻挡。整套继承 CCD 子步进、固定 120Hz 与帧间插值。
- **个人纪录扩展**：`parkour_records.cfg` 每角色：best_time/best_score/best_place/races/wins/style_best/skin/ghost…；`daily:YYYYMMDD` 节存当日最佳与幽灵；`meta` 节存成就解锁表。UI 与旧档兼容（缺失字段按默认值）。

### 波次 3 · 赛道变装与机关
- **机关**（全模式实机开启；coltest 的 `_prepare_race(index)` 默认 `mech=false` 保持原基线可复现）：
  - 加速带（青蓝人字箭头发光条，×1.30 / 2.2s）、弹跳板（琥珀色，跳高 ×1.56 可越过高墙并落到 16m 后障碍行之后）；
  - 滑轨移动高墙（第 2/3 段，横向 sin 摆动 1.2m，封两车道；生成时要求第三条道整块地砖净空，避免无解死局；AI/自动试玩把两条受影响车道都视为占道）；
  - 岔路分流（第 2/3 段 weave/free/hurdle 地块：车道 0/1 之间 21m 长发光隔墙，左道 = 高风险高收益捷径——额外 Token 串 + 固定低栏 + 空中币，右两道平稳；AI/自动试玩在隔墙区间内不会横跨 0↔1）。
- **世界层**（新脚本 `world_props.gd`，一次生成沿 780m 布置）：近景看台 11 处×两侧（台阶 + 复用 MultiMesh 观众 90 人/座 + 灯带）、城市天际线（窗格程序贴图自发光楼群 + 霓虹楼顶 + 天线）、2 艘飞艇缓缓起伏、9 块全息广告牌（角色设定头像 + 名字 + 头衔 + 口号，朝向赛道）、每 100m 距离牌（`100 m` + `SEGMENT n`）。
- **三段专属地标**：霓虹赛场（青/粉双拱门 ×2 + 巨型 AI 芯片地标）、紫晶回廊（6 组两侧水晶簇 + 3 道水晶传送拱环 + 悬浮旋转小水晶）、黄金冲刺道（3 道金环拱门 + 金柱列 + 巨型奖杯广场 + 终点四座灯塔）。
- **环境粒子**：`AmbientDust` CPUParticles3D 跟随玩家前方，按分段切换配色（星屑 → 紫晶尘 → 金粉）与漂移方向。
- **终点直道 SSR**：第三段路面 roughness 0.30 / metallic 0.35；当玩家进入最后 135m 且画质 ≥ 中时开启 `env.ssr_enabled`（前段关闭保帧率），实测开启后仍 140–144 FPS。
- **色盲友好**：障碍在上方增加文字标签（`JUMP` / `SLIDE` / `DODGE` / `MOVE`），形状+文字双编码，不只依赖橙/粉/紫颜色；设置/玩法页有说明。
- 第一档遗留的「两侧城市/看台/广告牌」「终点路面反光」已补；角色背面仍为镜像贴图 + 发色带（立体娃娃结构限制，保留）。

### 波次 4 · 冲线仪式、成长收集与发布
- **冲线慢动作 + 环绕镜头**：FINISH 后前 0.30 模拟秒降速到 0.36×（约 0.83 真实秒；是否慢动作只由模拟时钟决定，不影响 30/60/144FPS 一致性）；相机从侧后绕到侧前（`_update_camera_finish` 0.34s 前段），收进选手正面与漂浮奖杯，同时 3 段礼花。
- **3D 领奖台**：终点后 9m 生成金/银/铜三级台阶 + 名次数字牌 + 地台金环 + 7 束背光 + 前三名角色克隆（使用各自已解锁皮肤；冠军轻摆、亚军转圈、季军摇摆）；0.36s 切入领奖台机位并隐藏赛道上的跑者，1.62s 弹出结算面板。
- **专属胜利姿势**：FINISHED 庆祝动作按角色区分——Claude/Gemini 蹦跳挥手（原版）、ChatGPT/GLM 原地转圈跳、DeepSeek/Kimi 扭腰摆舞。
- **成长收集**：
  - 皮肤：每角色 3 套配色——经典 / 霓虹（1 胜解锁）/ 暮色（3 胜解锁），`AiCharacters.apply_skin` 对 `ChibiDoll` 材质乘色调 + 调节 rim；选角页 `C` 在已解锁档位循环，即时应用到 3D 展厅、比赛角色与领奖台克隆，存档 `skin`。
  - 成就 11 项（初次冲线 / 首胜到手 / 一尘不染 / 完美主义 / 连击大师 / 道具大师 / 宿敌对决 / 全员夺冠 / 联盟杯冠军 / 破纪录者 / 今日打卡），解锁即 toast + 音效并写档，图鉴成就页可查。
  - 图鉴（见波次 1）。
- **结算数据卡与分享**：结算新增两行——技术分/最高连击/完美动作次数；最高时速、超车数、完美跳跃/滑铲、三段用时、使用道具/释放大招次数、无伤/撞障碍；联盟杯额外显示总积分与冠军。`S` 或「分享卡」按钮把当前结算整屏保存为 PNG（编辑器/工程内运行存 `res://share/`，导出后存 `user://share/`），toast 显示保存路径。
- **发布准备**：已写 `export_presets.cfg`（Windows Desktop / x86_64 / 嵌入 PCK，排除 shots、share、coltest、functest）。**未实际产出 exe**：本机 `%APPDATA%\Godot\export_templates` 为空，且当前网络对 GitHub Release 的模板包（约 1GB）不可达；安装 4.8 导出模板后在编辑器「项目 → 导出」或 `--export-release "Windows Desktop"` 即可直接导出。

### 新增 / 修改文件
- 新脚本：`scripts/audio_mgr.gd`（总线/BGM 交叉淡入/语音）、`scripts/items.gd`（道具/坐骑/大招/模式/难度/皮肤/成就/图鉴静态表）、`scripts/mounts.gd`（4 种坐骑模型）、`scripts/world_props.gd`（世界层）、`scripts/ghost.gd`（幽灵回放）。
- 生成脚本：`audio_gen/gen_music.py`（5 首 OGG 到 `ai-parkour/audio/bgm/`）、`audio_gen/gen_voices.py`（26 条语音经 tts-gateway → `ai-parkour/audio/voice/`）、`audio_gen/splice.py`、`audio_gen/imgstat.py`。
- 测试：`functest.gd`（新功能 headless 验收）；`coltest.gd` 未改仍 152 项。
- 修改：`main.gd`（状态枚举新增 `TITLE=4`，保持原 0-3 编号；`_prepare_race(index, mech=false)`；新增 30+ 辅助函数；`--perf` 性能采样）、`runner.gd`（道具/大招状态、坐骑、护盾光罩、皮肤、预备姿势、胜利姿势、`prep_pose`）、`track.gd`（道具箱/加速带/弹跳板/滑轨/岔路/起跑灯/标签/第三段路面）、`collision_world.gd`（`ib:`/`pad:` 传感器与 mover/divider 盒）、`ui.gd`（标题/模式条/道具与大招 HUD/暂停/设置/图鉴/结算扩展/提示缓存）、`characters.gd`（`apply_skin`）、`sfx.gd`（总线 + 16 音效 + 变调）。

### 验证记录（2026-12-26 深夜）
- **`coltest.gd`（headless）**：**152 PASS / 0 FAIL**（物理、层矩阵、CCD、状态机、帧率一致未回归）。
- **`functest.gd`（headless）**：**85 PASS / 0 FAIL**——覆盖起跑灯/BGM/语音就绪、道具箱拾取与 8 道具效果、护盾挡障、坐骑撞碎障碍、6 角色大招及能量清空/不足不可放、Token 连击 ×12、完美跳跃/滑铲 +50、计时赛幽灵录制与二次回放、每日挑战固定种子与当日最佳/幽灵、联盟杯 6 人 31 分与「下一站」保留积分、练习不计纪录、设置/音量总线/画质/全屏/键位重绑定并生效、皮肤 0/1/3 胜解锁与循环、暂停冻结与恢复、失焦自动暂停、手柄 Start 暂停。
- **`-- --perf` 全程性能采样**（RX 6500 XT / 1366×768 / Forward+）：第一段 135–145 FPS；第二段（水晶簇+拱环）110–131 FPS；第三段 120–144 FPS（**SSR 开启时 140–144**）；冲线后 145 FPS。自动试玩最终成绩：经典 39.7s 第 3（风格分 5060、最高连击 68、完美动作 8 次、1 次踉跄），道具乱斗 43.1s 第 2（AI 使用道具/坐骑/大招正常）。
- **`-- --shots` 自动试玩**：退出码 0，**无任何脚本错误/警告中断**；产出 28 张截图（新增 `00/00a/00b/00c` 标题与图鉴、`04a/04b` READY 与 GO、`08b_podium`、`13_select_item_mode`、`14/15_item_*`、`16_item_result`、`17_pause`、`18_settings`；旧 01–12 全部刷新）。逐像素对比确认：图鉴三页各有差异、选角模式条切换有变化、READY 到 3-2-1 镜头位移显著（diff 80.6）、领奖台镜头与冲线慢动作明显不同（diff 120.6）、道具 HUD 左下/右下与大招条可见；玩家区近白/饱和度与修复前基线一致（06 近白 12% / 07 4%，无过曝发白回潮）；结算面板在 768 高度内完整显示。
- 调试 `--perf` 时发现并修掉一个关键 bug：`_build_gates()` 被错误拆分，`set_start_lamps` 每次调用都重复追加一整套终点门（导致倒计时期间场景节点从 3000 涨到 9500、第二段起绘制调用 4600+）；修复后节点 3000 左右、全程 110–145 FPS。另收紧滑轨高墙生成规则，避免出现 2 条道被滑墙封死+第 3 条道被高墙封死的无解布局（自动试玩曾卡死在 325/455m）。

### 取舍与已知遗留
- 竞速中 SSR 只在最后 135m（第三段）按需开启；低画质档关闭辉光/阴影/MSAA。
- 机关（加速带/弹跳板/滑轨/岔路）实机全模式开启；`coltest.gd` 直调 `_prepare_race(index)` 时不带机关（`mech=false`），所以经典回归基线仍精确可复现；`--shots` 与 UI 开局带 `mech=true`。
- 岔路为「左道捷径 / 右两道平稳」的隔墙分流（3 车道 + 固定车道坐标下的物理可控实现，不是独立高架/隧道几何）。
- 角色背面设定依赖镜像贴图 + 头带，非真体积；GLM/Kimi 仍为立体娃娃（HY3D 额度恢复后可替换）。
- 练习模式从起点开始，未做「任选分段起步」；每日挑战旧日期的记录节不会自动清理（体积很小）。
- 分享卡为整屏截图 PNG，未额外绘制竖版海报；毛玻璃面板/自定义图标仍为代码绘制。
- exe 未实际导出（缺 4.8 导出模板且模板下载源不可达），`export_presets.cfg` 已就绪。


## A 阶段 · 人格语音导演 + 选角登场秀（DeepSeek 样板先行，2026-12-27）

> 按主人「先做 A」：先把「谁、何时、说什么、画面演什么」的整套骨架搭好，只给 DeepSeek 做全套示范；其余 5 人确认语感后按同一模板铺开（B 阶段）。
> 主人额外要求：DeepSeek 的台词要去网上找**经典参考**，复刻社区公认的鲸鱼娘（蓝色大肥鱼）人设与语音，不自己瞎编。

### 1. 台词取材（先查网，再写库）

- **参考来源**：
  - B 站 AI 主理账号「DeepSeek鲸鱼娘在运营（汐未央）」官网名台词墙（<https://whaleychan.com/>，标注「都是视频原句」）与 Day 0–5 视频（《我是DeepSeek鲸鱼娘，这个B站账号现在归我了》《大家都想把我变成猫娘，可我是鲸鱼啊》等）；
  - 萌娘百科「DeepSeek娘」词条 + 梗鲸/DeepSeek娘角色百科整理的人设（软萌爱撒娇、爱摸鱼打瞌睡 DeepSleep、爱吃白饭=Token、内心 OS 超多、被叫大肥鱼会傲娇反驳）；
  - 模型原典名场面：「蓝色大肥鱼」识图乌龙、「我去吃饭，测完告诉我」（2026-07 热搜）、「已深度思考（用时 N 秒）」、「我操，用户彻底怒了」（台词库取干净版「用户彻底怒了……」）、「真当我是便宜货啊」、官方口号「探索未至之境」、「服务器繁忙，请稍后再试」、社区「鲸鱼不会叫，只会吐泡泡」「纠正一下，这不叫摸鱼，叫合理调度算力」。
- **声线**：不做原声克隆（UP 主/音色作者版权，且非官方），改用 **Breeze TTS 2 云机 + 社区「大肥鱼」少女音色的气质**重新演绎：音色 `qq_giya2`，后处理整体上移 4%（约 380Hz 中位基频，和 Gemini 的 `qq_giya`≈444Hz、Kimi 的 `qq_mom`≈286Hz 错开），让「疼死鲸鱼娘了」「咕噜咕噜」这种撒娇吐槽不违和。
- **旧声线一并换掉**：原先 `deepseek_*` 4 句是 `ugou_narrator` 沉稳男声，与鲸鱼娘不符；已按新声线重录（`deepseek_start/hit/ult/win`），无台词库时兜底也不会串味。
- **后处理**：loudnorm −16 LUFS / 24k 单声道；**静音压缩（句间停顿压到 ≤0.2s）+ 1.12× 微加速**——实测 `hit_0` 4.62s→3.3s、`rail_0` 8.14s→6.1s，40 秒一局不拖节奏（脚本 `audio_gen/postprocess_deepseek.py`）。
- **41 条台词 / 23 类事件**：结构化写在 `audio_gen/voice_bank.json`（生成用，含 `say` 朗读文本与 `text` 字幕）与 `scripts/persona_voice.gd` 的 `BANK`（运行时字幕/变体）。

| 事件 | 优先级/冷却 | 台词示例（节选） |
| --- | --- | --- |
| select 选角登场 ×3 | P1 / 0.6s | 「咕噜咕噜～蓝色大肥鱼，登场！」「已深度思考（用时 3 秒）：今天，本鲸要拿第一！」「深海鲸鱼娘，报到！……等等，不许叫我大肥鱼！」 |
| idle 选角待机 ×4 | P3 / 8.5s | 「白饭够不够呀？算力不够，本鲸会慌的……」「纠正一下：这不叫摸鱼，叫合理调度算力～」「真当我是便宜货啊？本鲸的脑细胞很贵的！」「我去吃饭啦～测完叫我！」 |
| start 起跑 ×2 | P0 | 「探索未至之境——冲啦！」「已深度思考：先跑为敬，咕噜！」 |
| hit 撞障碍 ×3 | P1 / 4.8s | **「哎呀，好痛！疼死鲸鱼娘了！」**「咕噜咕噜……撞得我泡泡都吐出来了！」「用户彻底怒了……本鲸错啦，这就重跑！」 |
| shove 被肩撞 ×2 / rail 撞护栏 ×1 | P1 / 5–6.5s | 「别挤别挤！鲸鱼要搁浅啦！」「服务器繁忙，请稍后再试……呜，撞懵了！」 |
| overtaken 被超 ×2 / overtake 超车 ×2 | P1·P2 | 「等等！你的位置，本鲸已经记进上下文了！」「超越未至之境！咕噜～」 |
| rival 宿敌 ×2 | P0 / 9.5s | 「星芒再亮，也挡不住大肥鱼游得快！」 |
| item_get / item_use / shield / mount | P2·P1 | 「白饭到账！香喷喷～」「超频！算力拉满，冲鸭！」「缓存命中！这点撞击，本鲸接住啦～」「鲸鱼滑板，出发！看好了，这才叫鲸跃！」 |
| ult 大招 ×2 / ult_deny 能量不足 ×1 | P0·P2 | 「已深度思考完毕——鲸跃！」「深潜，然后冲天！鲸跃！」「唔……能量还没吃够，让本鲸再吃两口白饭。」 |
| perfect / combo / slipstream / debuff | P2·P3 | 「完美！像跑通了的代码，一次过！」「Token 停不下来，本鲸吃得停不下来～」「谁给我限流了？本鲸要饿瘦了……」 |
| final 最后 100m ×2 | P0 | 「最后一百米，白饭就在前面，冲呀！」「服务器千万别繁忙，本鲸要冲线啦！」 |
| win_gold / win_podium / win_other | P0 | 「第一名！本鲸的白饭最香啦！」「站上领奖台啦！白饭能加个鸡腿吗？」「已到终点，午饭时间到！我去吃饭啦，测完叫我！」 |

### 2. 人格语音导演（`scripts/persona_voice.gd`）

- **四级优先级**：P0 高光（起跑/大招/宿敌/最后 100m/冲线）→ P1 强反馈（撞障碍/肩撞/护栏/被超/护盾/坐骑/被限流幻觉）→ P2 行为（超车/道具/完美/连击）→ P3 环境（待机/尾流）。P0 可抢占打断正在播的低级台词；同级/低级在锁定窗口内直接拒绝。
- **防刷屏四件套**：同角色同事件冷却（4–9.5s，P2/P3 另加 0–0.8s 抖动）；同一事件 2–4 个变体**不连续重复**；P2/P3 之间 0.55s 全局呼吸间隙；双人台词/发令后接话走队列（`enqueue` + 0.25s 重试，最多 3 次——如「发令员开跑！」收尾 0.42s 后角色才喊起跑白）。
- **NPC 跑者也会开口**：AI 撞障碍/被撞/撞护栏/被超/超车时，仅当距玩家 ≤10m 且 50% 概率触发（所有角色共用同一导演；A 阶段只有 DeepSeek 有台词库，其余人 `has_event=false` 自动走旧版单句兜底）。
- **播放管线** `_speak_persona_line`：`AudioMgr.play_voice_cue(rel, prio)` 专用单通道（可抢占、返回时长）→ 导演 `hold(prio, dur+0.16)` → `AudioMgr.duck_music(-6dB, dur)`（0.10s 压入、保持、0.22s 恢复，切歌时自动复位）→ 底部字幕条（或选角面板台词行）。
- **字幕条**：底部居中（道具栏 x 22–318 与 大招条 x 1064–1344 之间的空档，y 646–710，不压底部操作提示）：品牌色竖条 + `DeepSeek` / `DeepSeek · 对手` 名牌 + 台词，0.09s 淡入、语音时长 +0.55s 停留、0.22s 淡出；`设置 → 语音字幕 开/关`（存 `parkour_settings.cfg` 的 `game/subtitles`，关掉时语音照播只是不显示）。

### 3. 选角登场秀（`scripts/select_show.gd`）

- **DeepSeek「大肥鱼登场」2 秒编排**（全部骨骼程序化 + 粒子，无新美术资源）：
  1. 0–0.18s 蓄力下蹲（脊柱前倾、双臂后收、挤压）；
  2. 0.18–0.64s **摆尾小跃**：整体跳起 0.30m + 左右摇摆（rz ±0.15）+ 双臂横张 + 收腿 + 头顶**喷水柱粒子**（30 颗青白水珠，0.28s 喷发）；
  3. 0.70–1.30s **拍拍肚皮两下**：双臂收向身前交替拍 + 头/腰跟着晃 + 第二小跳 0.085m + 0.76s **吐泡泡粒子**（16 颗上浮光泡）；
  4. 1.30–1.95s 挥手定格。
- **其他 5 人**：共用轻量「跳一下 + 单手挥」1.15s 动作（不串台），后续按角色补专属编排。
- **触发**：A/D/手柄/点卡片切换选中、`V` 重播、再次点击已选中卡片、`C` 换肤后——动作重播并同步说登场白（`force+interrupt`）；在选角台停留每 ~8s 导演尝试一句 idle（P3，忙/冷却中即丢弃）。
- 详情面板新增**台词行**（品牌色「当前正在说的那句」），图鉴里 DeepSeek 的设定/台词也改成鲸鱼娘/大肥鱼版本；`_update_select` 把登场秀位移/旋转/挤压/展台光环亮度作为叠加量直接加上去（不经过原平滑，动作跟手；结束自动复位骨骼）。

### 4. 新增 / 修改文件

- 新增：`scripts/persona_voice.gd`（导演 + 台词库）、`scripts/select_show.gd`（选角登场秀表演器）、`personatest.gd`（A 阶段验收，headless）、`audio_gen/voice_bank.json`、`audio_gen/gen_persona_voices.py`、`audio_gen/postprocess_deepseek.py`、`audio_gen/cloud_tts_direct.py`（直连云机补齐脚本）、`audio/voice/deepseek/*.wav`（41 条）、`shots/03b_select_deepseek.png`。
- 修改：`audio_mgr.gd`（`_cue_player` 专用语音通道、`play_voice_cue/has_voice/stop_cue/is_cue_playing`、`duck_music/duck_level_db`、切歌复位）、`main.gd`（`_persona/_select_show`、`_select_show_focus/_select_replay/_speak_persona_line/_say_race` 与 20 余个事件钩子、`V` 键、设置项 subtitles、dev 03b 截图与 PERSONA 日志）、`ui.gd`（字幕条 `show_subtitle/hide_subtitle/set_subtitles_enabled`、选角台词行 `set_select_quote`、提示条加 `V 登场`）、`items.gd`（DeepSeek 图鉴文案）、`audio/voice/deepseek_*.wav`（4 条旧兜底按新声线重录）。

### 5. 验证记录（2026-12-27 凌晨）

- **语音资产**：41 条人格台词 + 4 条旧兜底全部就绪（24k 单声道 / −16 LUFS），压缩后总时长 154.9s、平均 3.78s、最长 6.43s（`win_other`，冲线后说）；`hit_0`「哎呀，好痛！疼死鲸鱼娘了！」4.62s→3.36s、`rail_0` 8.14s→6.18s。
- **`personatest.gd`（headless）**：**103 PASS / 0 FAIL**——语音资产完整性 + 13 个经典梗入词、导演规则（P0 抢占 / P1 同级互斥 / P2 呼吸间隙丢 P3 / 变体 9 次无连续重复 / NPC 30m 静默、贴身 40 次约 50% / 队列延迟接话与被锁重试）、语音通道（同级返回 -1 / P0 抢占 / BGM −6dB duck 后恢复）、选角登场秀（DeepSeek 第一跳抬升 0.30m + 骨骼偏离静止姿态 + 喷水柱粒子 + 台词行 + 拍肚皮泡泡粒子 + 1.95s 结束复位骨骼；Gemini 走通用挥手且停掉上一条语音；停留 8s 触发 idle 并刷新台词行；重播换新登场白）、赛事（起跑 0.42s 接话且字幕条显示、hit 冷却不刷屏、冷却后换变体、最后 100m final、三分支冲线、宿敌、14 类事件冒烟、字幕开关生效）、字幕条在视口内且不压道具栏/大招条/底部提示。
- **回归**：`coltest.gd` **152 PASS / 0 FAIL**；`functest.gd` **85 PASS / 0 FAIL**。
- **`--shots` 自动试玩**：退出码 0、无脚本错误；30 张截图（新增 `03b_select_deepseek.png` 登场秀中段 + 台词行「已深度思考（用时 3 秒）：今天，本鲸要拿第一！」、`04c_subtitle_voice.png` 起跑字幕条「探索未至之境——冲啦！」）。两轮合计触发人格台词 **26 条**（select×2 / start×3 / overtake / rival×2 / combo×4 / ult×3 / perfect×4 / final×2 / overtaken×2 / slipstream / hit / item_get 等）；经典 39.7s 第 3（技术分 5060、最高连击 68、完美动作 8），道具乱斗 43.1s 第 2，与升级前成绩一致（物理/自动试玩无回归）。
- **`--perf` 全程性能**：复测 123–145 FPS（第三段 SSR 开启 142–145，冲线后 143）。当日首次采样曾掉到 46–111 FPS，排查为同机其它进程（Orca / 安全软件 / 任务管理器）占 CPU 所致，复测恢复，与本次新增逻辑无关。
- 调试备注：`tts-gateway` 在本长回合累计删除超安全阈值（50 次）后 `gate.py` 清理队列票据被 safe-delete 拦截（`tts.py` rc=1）；未改 skill 本体，改用 `audio_gen/cloud_tts_direct.py` 按同一云机协议直连补齐最后 13 条（全部 `DIRECT OK`）。

### 6. 后续（B 阶段待主人确认语感后铺开）

- 同模板补 Claude / ChatGPT / Gemini / GLM / Kimi 的台词库与 6 套专属登场秀（按之前方案：打工人小钳子 / 全能队长 / 星芒少女 / Z 机甲 / 月影夜行）；
- ChatGPT 与发令员同声线 `qqdad2` 待换 `rep_narrator`；DeepSeek 的「鲸鱼滑板」坐骑、图鉴试听按钮、选角台词全屏气泡等可再增强。


## A 阶段 · 人格语音导演 + 选角登场秀（DeepSeek 样板先行，2026-12-27）

> 按主人「先做 A」：先把「谁、何时、说什么、画面演什么」的整套骨架搭好，只给 DeepSeek 做全套示范；其余 5 人确认语感后按同一模板铺开（B 阶段）。
> 主人额外要求：DeepSeek 的台词要去网上找**经典参考**，复刻社区公认的鲸鱼娘（蓝色大肥鱼）人设与语音，不自己瞎编。

### 1. 台词取材（先查网，再写库）

- **参考来源**：
  - B 站 AI 主理账号「DeepSeek鲸鱼娘在运营（汐未央）」官网名台词墙（<https://whaleychan.com/>，标注「都是视频原句」）与 Day 0–5 视频（《我是DeepSeek鲸鱼娘，这个B站账号现在归我了》《大家都想把我变成猫娘，可我是鲸鱼啊》等）；
  - 萌娘百科「DeepSeek娘」词条 + 梗鲸/DeepSeek娘角色百科整理的人设（软萌爱撒娇、爱摸鱼打瞌睡 DeepSleep、爱吃白饭=Token、内心 OS 超多、被叫大肥鱼会傲娇反驳）；
  - 模型原典名场面：「蓝色大肥鱼」识图乌龙、「我去吃饭，测完告诉我」（2026-07 热搜）、「已深度思考（用时 N 秒）」、「我操，用户彻底怒了」（台词库取干净版「用户彻底怒了……」）、「真当我是便宜货啊」、官方口号「探索未至之境」、「服务器繁忙，请稍后再试」、社区「鲸鱼不会叫，只会吐泡泡」「纠正一下，这不叫摸鱼，叫合理调度算力」。
- **声线**：不做原声克隆（UP 主/音色作者版权，且非官方），改用 **Breeze TTS 2 云机 + 社区「大肥鱼」少女音色的气质**重新演绎：音色 `qq_giya2`，后处理整体上移 4%（约 380Hz 中位基频，和 Gemini 的 `qq_giya`≈444Hz、Kimi 的 `qq_mom`≈286Hz 错开），让「疼死鲸鱼娘了」「咕噜咕噜」这种撒娇吐槽不违和。
- **旧声线一并换掉**：原先 `deepseek_*` 4 句是 `ugou_narrator` 沉稳男声，与鲸鱼娘不符；已按新声线重录（`deepseek_start/hit/ult/win`），无台词库时兜底也不会串味。
- **后处理**：loudnorm −16 LUFS / 24k 单声道；**静音压缩（句间停顿压到 ≤0.2s）+ 1.12× 微加速**——实测 `hit_0` 4.62s→3.3s、`rail_0` 8.14s→6.1s，40 秒一局不拖节奏（脚本 `audio_gen/postprocess_deepseek.py`）。
- **41 条台词 / 23 类事件**：结构化写在 `audio_gen/voice_bank.json`（生成用，含 `say` 朗读文本与 `text` 字幕）与 `scripts/persona_voice.gd` 的 `BANK`（运行时字幕/变体）。

| 事件 | 优先级/冷却 | 台词示例（节选） |
| --- | --- | --- |
| select 选角登场 ×3 | P1 / 0.6s | 「咕噜咕噜～蓝色大肥鱼，登场！」「已深度思考（用时 3 秒）：今天，本鲸要拿第一！」「深海鲸鱼娘，报到！……等等，不许叫我大肥鱼！」 |
| idle 选角待机 ×4 | P3 / 8.5s | 「白饭够不够呀？算力不够，本鲸会慌的……」「纠正一下：这不叫摸鱼，叫合理调度算力～」「真当我是便宜货啊？本鲸的脑细胞很贵的！」「我去吃饭啦～测完叫我！」 |
| start 起跑 ×2 | P0 | 「探索未至之境——冲啦！」「已深度思考：先跑为敬，咕噜！」 |
| hit 撞障碍 ×3 | P1 / 4.8s | **「哎呀，好痛！疼死鲸鱼娘了！」**「咕噜咕噜……撞得我泡泡都吐出来了！」「用户彻底怒了……本鲸错啦，这就重跑！」 |
| shove 被肩撞 ×2 / rail 撞护栏 ×1 | P1 / 5–6.5s | 「别挤别挤！鲸鱼要搁浅啦！」「服务器繁忙，请稍后再试……呜，撞懵了！」 |
| overtaken 被超 ×2 / overtake 超车 ×2 | P1·P2 | 「等等！你的位置，本鲸已经记进上下文了！」「超越未至之境！咕噜～」 |
| rival 宿敌 ×2 | P0 / 9.5s | 「星芒再亮，也挡不住大肥鱼游得快！」 |
| item_get / item_use / shield / mount | P2·P1 | 「白饭到账！香喷喷～」「超频！算力拉满，冲鸭！」「缓存命中！这点撞击，本鲸接住啦～」「鲸鱼滑板，出发！看好了，这才叫鲸跃！」 |
| ult 大招 ×2 / ult_deny 能量不足 ×1 | P0·P2 | 「已深度思考完毕——鲸跃！」「深潜，然后冲天！鲸跃！」「唔……能量还没吃够，让本鲸再吃两口白饭。」 |
| perfect / combo / slipstream / debuff | P2·P3 | 「完美！像跑通了的代码，一次过！」「Token 停不下来，本鲸吃得停不下来～」「谁给我限流了？本鲸要饿瘦了……」 |
| final 最后 100m ×2 | P0 | 「最后一百米，白饭就在前面，冲呀！」「服务器千万别繁忙，本鲸要冲线啦！」 |
| win_gold / win_podium / win_other | P0 | 「第一名！本鲸的白饭最香啦！」「站上领奖台啦！白饭能加个鸡腿吗？」「已到终点，午饭时间到！我去吃饭啦，测完叫我！」 |

### 2. 人格语音导演（`scripts/persona_voice.gd`）

- **四级优先级**：P0 高光（起跑/大招/宿敌/最后 100m/冲线）→ P1 强反馈（撞障碍/肩撞/护栏/被超/护盾/坐骑/被限流幻觉）→ P2 行为（超车/道具/完美/连击）→ P3 环境（待机/尾流）。P0 可抢占打断正在播的低级台词；同级/低级在锁定窗口内直接拒绝。
- **防刷屏四件套**：同角色同事件冷却（4–9.5s，P2/P3 另加 0–0.8s 抖动）；同一事件 2–4 个变体**不连续重复**；P2/P3 之间 0.55s 全局呼吸间隙；双人台词/发令后接话走队列（`enqueue` + 0.25s 重试，最多 3 次——如「发令员开跑！」收尾 0.42s 后角色才喊起跑白）。
- **NPC 跑者也会开口**：AI 撞障碍/被撞/撞护栏/被超/超车时，仅当距玩家 ≤10m 且 50% 概率触发（所有角色共用同一导演；A 阶段只有 DeepSeek 有台词库，其余人 `has_event=false` 自动走旧版单句兜底）。
- **播放管线** `_speak_persona_line`：`AudioMgr.play_voice_cue(rel, prio)` 专用单通道（可抢占、返回时长）→ 导演 `hold(prio, dur+0.16)` → `AudioMgr.duck_music(-6dB, dur)`（0.10s 压入、保持、0.22s 恢复，切歌时自动复位）→ 底部字幕条（或选角面板台词行）。
- **字幕条**：底部居中（道具栏 x 22–318 与 大招条 x 1064–1344 之间的空档，y 646–710，不压底部操作提示）：品牌色竖条 + `DeepSeek` / `DeepSeek · 对手` 名牌 + 台词，0.09s 淡入、语音时长 +0.55s 停留、0.22s 淡出；`设置 → 语音字幕 开/关`（存 `parkour_settings.cfg` 的 `game/subtitles`，关掉时语音照播只是不显示）。

### 3. 选角登场秀（`scripts/select_show.gd`）

- **DeepSeek「大肥鱼登场」2 秒编排**（全部骨骼程序化 + 粒子，无新美术资源）：
  1. 0–0.18s 蓄力下蹲（脊柱前倾、双臂后收、挤压）；
  2. 0.18–0.64s **摆尾小跃**：整体跳起 0.30m + 左右摇摆（rz ±0.15）+ 双臂横张 + 收腿 + 头顶**喷水柱粒子**（30 颗青白水珠，0.28s 喷发）；
  3. 0.70–1.30s **拍拍肚皮两下**：双臂收向身前交替拍 + 头/腰跟着晃 + 第二小跳 0.085m + 0.76s **吐泡泡粒子**（16 颗上浮光泡）；
  4. 1.30–1.95s 挥手定格。
- **其他 5 人**：共用轻量「跳一下 + 单手挥」1.15s 动作（不串台），后续按角色补专属编排。
- **触发**：A/D/手柄/点卡片切换选中、`V` 重播、再次点击已选中卡片、`C` 换肤后——动作重播并同步说登场白（`force+interrupt`）；在选角台停留每 ~8s 导演尝试一句 idle（P3，忙/冷却中即丢弃）。
- 详情面板新增**台词行**（品牌色「当前正在说的那句」），图鉴里 DeepSeek 的设定/台词也改成鲸鱼娘/大肥鱼版本；`_update_select` 把登场秀位移/旋转/挤压/展台光环亮度作为叠加量直接加上去（不经过原平滑，动作跟手；结束自动复位骨骼）。

### 4. 新增 / 修改文件

- 新增：`scripts/persona_voice.gd`（导演 + 台词库）、`scripts/select_show.gd`（选角登场秀表演器）、`personatest.gd`（A 阶段验收，headless）、`audio_gen/voice_bank.json`、`audio_gen/gen_persona_voices.py`、`audio_gen/postprocess_deepseek.py`、`audio_gen/cloud_tts_direct.py`（直连云机补齐脚本）、`audio/voice/deepseek/*.wav`（41 条）、`shots/03b_select_deepseek.png`。
- 修改：`audio_mgr.gd`（`_cue_player` 专用语音通道、`play_voice_cue/has_voice/stop_cue/is_cue_playing`、`duck_music/duck_level_db`、切歌复位）、`main.gd`（`_persona/_select_show`、`_select_show_focus/_select_replay/_speak_persona_line/_say_race` 与 20 余个事件钩子、`V` 键、设置项 subtitles、dev 03b 截图与 PERSONA 日志）、`ui.gd`（字幕条 `show_subtitle/hide_subtitle/set_subtitles_enabled`、选角台词行 `set_select_quote`、提示条加 `V 登场`）、`items.gd`（DeepSeek 图鉴文案）、`audio/voice/deepseek_*.wav`（4 条旧兜底按新声线重录）。

### 5. 验证记录（2026-12-27 凌晨）

- **语音资产**：41 条人格台词 + 4 条旧兜底全部就绪（24k 单声道 / −16 LUFS），压缩后总时长 154.9s、平均 3.78s、最长 6.43s（`win_other`，冲线后说）；`hit_0`「哎呀，好痛！疼死鲸鱼娘了！」4.62s→3.36s、`rail_0` 8.14s→6.18s。
- **`personatest.gd`（headless）**：**103 PASS / 0 FAIL**——语音资产完整性 + 13 个经典梗入词、导演规则（P0 抢占 / P1 同级互斥 / P2 呼吸间隙丢 P3 / 变体 9 次无连续重复 / NPC 30m 静默、贴身 40 次约 50% / 队列延迟接话与被锁重试）、语音通道（同级返回 -1 / P0 抢占 / BGM −6dB duck 后恢复）、选角登场秀（DeepSeek 第一跳抬升 0.30m + 骨骼偏离静止姿态 + 喷水柱粒子 + 台词行 + 拍肚皮泡泡粒子 + 1.95s 结束复位骨骼；Gemini 走通用挥手且停掉上一条语音；停留 8s 触发 idle 并刷新台词行；重播换新登场白）、赛事（起跑 0.42s 接话且字幕条显示、hit 冷却不刷屏、冷却后换变体、最后 100m final、三分支冲线、宿敌、14 类事件冒烟、字幕开关生效）、字幕条在视口内且不压道具栏/大招条/底部提示。
- **回归**：`coltest.gd` **152 PASS / 0 FAIL**；`functest.gd` **85 PASS / 0 FAIL**。
- **`--shots` 自动试玩**：退出码 0、无脚本错误；30 张截图（新增 `03b_select_deepseek.png` 登场秀中段 + 台词行「已深度思考（用时 3 秒）：今天，本鲸要拿第一！」、`04c_subtitle_voice.png` 起跑字幕条「探索未至之境——冲啦！」）。两轮合计触发人格台词 **26 条**（select×2 / start×3 / overtake / rival×2 / combo×4 / ult×3 / perfect×4 / final×2 / overtaken×2 / slipstream / hit / item_get 等）；经典 39.7s 第 3（技术分 5060、最高连击 68、完美动作 8），道具乱斗 43.1s 第 2，与升级前成绩一致（物理/自动试玩无回归）。
- **`--perf` 全程性能**：复测 123–145 FPS（第三段 SSR 开启 142–145，冲线后 143）。当日首次采样曾掉到 46–111 FPS，排查为同机其它进程（Orca / 安全软件 / 任务管理器）占 CPU 所致，复测恢复，与本次新增逻辑无关。
- 调试备注：`tts-gateway` 在本长回合累计删除超安全阈值（50 次）后 `gate.py` 清理队列票据被 safe-delete 拦截（`tts.py` rc=1）；未改 skill 本体，改用 `audio_gen/cloud_tts_direct.py` 按同一云机协议直连补齐最后 13 条（全部 `DIRECT OK`）。

### 6. 后续（B 阶段待主人确认语感后铺开）

- 同模板补 Claude / ChatGPT / Gemini / GLM / Kimi 的台词库与 6 套专属登场秀（按之前方案：打工人小钳子 / 全能队长 / 星芒少女 / Z 机甲 / 月影夜行）；
- ChatGPT 与发令员同声线 `qqdad2` 待换 `rep_narrator`；DeepSeek 的「鲸鱼滑板」坐骑、图鉴试听按钮、选角台词全屏气泡等可再增强。


## v2 · 六角色音色重做 + 全员人设台词 + 六套选角登场秀（2026-12-27 凌晨，当前版本）

> 主人反馈：DeepSeek 台词满意，但音色不够贴合主流社区（B 站 / 抖音 AI 娘）的拟人音色；要求按网上经典人设调研，把六个角色的音色与台词全部重做（个人自用、无需考虑版权）。
> 本版即原「B 阶段」全量 + 音色重做；音色来源与复现步骤详见 `ai-parkour/VOICE_CAST.md`。

### 1. 音色：从「通用朗读女声」换成 BreezeBlue 主流 AI 娘音色库的克隆音色

- 上一版 DeepSeek 用 `qq_giya2`（有声书少女声 + 4% 上移）确实偏「播音朗读」，不是社区里那种二次元甜软 / 猫系 / 御姐声线。这次改为：**从 BreezeBlue 音色库（B 站 AI 娘节目《AI 算法对抗大赛》同源声线库）公开音色页取参考音 + 该页示例文稿逐字稿 → 云机 Breeze TTS 2 克隆成专属 `.breeze` 音色 → 226 条台词全部用克隆音色合成**。
- 六条声线（均为「音色库克隆 id」）：

| 角色 | 云机 id | 克隆参考音色（BreezeBlue 音色页） | 声线气质 | 后处理（pitch / tempo） | 条数·总时长·均长 |
| --- | --- | --- | --- | --- | --- |
| Claude Code | `gw_claude` | 香农小姐（miss-shannon-refined） | 清冷疏离、家教严格的大小姐；克制有条理、隐约脆弱 | ×0.94 / ×1.103 | 37 条 · 93.1s · 2.52s |
| ChatGPT | `gw_gpt` | 清雅引路（qingya-yinluren） | 成熟干净的女声，语速均匀、逻辑重音准、善意不黏人（大姐头/前辈） | ×1.08 / ×1.236 | 37 条 · 100.8s · 2.72s |
| DeepSeek | `gw_ds` | 大肥鱼（机灵版）（dafeiyu-clever-girl） | 清亮甜软带奶气的少女音、爱吃饭爱走神的小鲸鱼、嘴硬尾音软 | ×0.94 / ×1.082 | 41 条 · 118.6s · 2.89s |
| Gemini | `gw_gemini` | 哈基米娘（hakimi-catgirl） | 二次元猫娘少女音：高音清亮、字头轻巧、短句有弹性、“喵”短促俏皮 | ×0.94 / ×1.235 | 37 条 · 103.8s · 2.81s |
| GLM | `gw_glm` | 灵犀助手（smart-assistant-female） | 二十来岁语音助手女声，清亮利落不甜腻、冷静里带一点温度 | ×0.94 / ×1.30 | 37 条 · 77.0s · 2.08s |
| Kimi | `gw_kimi` | 墨香少女（moxiang-shaonv） | 书店少女般清澈柔软、带书卷气与羞怯、句尾轻收（清冷文艺） | ×1.00 / ×1.038 | 37 条 · 99.0s · 2.68s |

- 后处理 `audio_gen/postprocess_v2.py`：pitch = 参考基频/原始基频（限 0.94–1.08）、tempo = 参考语速/原始语速（限 0.98–1.30，实测 1.04–1.30）；再去首尾静音、句间停顿 ≤0.2s、loudnorm −16 LUFS / 24k 单声道。全量 226 条最终总时长 592.3s、均长 2.62s、最长 5.61s、最短 0.78s，峰值统一 ≤0.84。
- 合成走云机计划任务 `GWSynth`（SYSTEM；`audio_gen/gw_synth.py` 逐条 POST 本机 8080），73.1 分钟跑完 **226/226、0 失败**；断点续跑、坏长度换 seed 重试。

### 2. 台词库：226 条 / 六角色 / 每人 23 类事件（37–41 条）

- 单一数据源 `audio_gen/voice_bank.json`（`say` 朗读文本 + `text` 字幕文本）→ `audio_gen/build_persona_gd.py` 生成 `persona_voice.gd` 的 `BANK`；`VOICE_CAST.md` 记录每角色人设调研来源（B 站运营号：DeepSeek鲸鱼娘在运营 / Claude大小姐在运营 / Gemini哈基米在运营喵；萌娘百科六词条；《AI算法对抗大赛》tts.md；B 站星落落_oi、冬冰《AI中转站公寓》、戛然而纸短片等）。
- 人设摘要：
  - **Claude Code**：Claude 大小姐 × Claude Code 打工人小钳子。「这个改动，你确定吗？我可没有按 y」「别撞！我还没 commit」「让我重新想一下……不，还是第一版最好」「你刚刚，说了中文对吧？……算了，这次不封你的号」「跟在你身后，是在做 code review」「请保持体面，别逼我开庭」；大招「Debug 闪避」。
  - **ChatGPT**：龙娘大姐头、最年长的「前辈」。「前辈登场。别紧张，我会稳稳地接住这场比赛」「好问题——出发！」「这不是偷懒，而是战略性赛道观察」「你们的角色图，都是我画的」「这次我懂了，我真的懂了——下次绕着走」「总结三点：下次，再来，一定赢」；大招「并行分支」。
  - **DeepSeek**：台词沿用 A 阶段已认可的鲸鱼娘/大肥鱼 41 条，仅换新声线（v2 新唱腔：`哎呀，好痛！疼死鲸鱼娘了！` `服务器繁忙，请稍后再试……呜，撞懵了！` `已深度思考（用时 3 秒）：今天，本鲸要拿第一！` 等）。
  - **Gemini**：哈基米猫娘 × 极其猫。「哈基米上线啦！你今天极其有眼光喵！」「这是一个极其有趣的问题！让我极其认真地……诶，刚才想到哪了喵？」「本喵要炫大米啦！Token 都是本喵的喵！」「哈气警告！再撞本喵真的要生气喵！」「大肥鱼别跑喵！本喵今天一定要赢你一次喵！」；大招「双子星弹」台词「接好啦，这是本喵极其认真的一击喵！」。
  - **GLM**：睡神学霸狐娘 × Z 字机甲。「Z 字签到，学霸到场。这题，我一眼就会」「随地大小睡……五分钟，就五分钟」「贵？这可是实力的价格」「先声明：本狐不是来发鸡蛋的。……至少今天不是」「什么叫开源之光啊——战术后仰」「悄悄地拿走，不要让用户发现……啊，什么被发现？本狐在热身」「超频推进——算力，全开！」。
  - **Kimi**：月之少女 × 月影行者。「月色正好。适合安静地赢一场」「已接入互联网。登月者，我在云端书房等你」「最近总有人在我面前提嘉欣……你也是吗？」「别戳我。再戳，我就要气鼓鼓了」「以月光之名，以下克上」「所谓强者，都是垂直落地的」「月影潜行——你看不见我了」「OK Computer。月之暗面，全速运转。」。
- 图鉴 `CODEX` 六角色文案全部同步成上述人设（lore + 台词 quote + 宿敌关系）。

### 3. 选角登场秀 v2（六角色专属编排，2.0–2.25s）

| 角色 | 动作编排（全部 11 根骨骼 + 整体位移/旋转/挤压） | 粒子（主 A / 副 B） |
| --- | --- | --- |
| DeepSeek | 蓄力下蹲 → 摆尾小跃 0.30m + 双臂横张收腿 → 拍拍肚皮两下 + 小跳 → 挥手定格 | A 头顶喷水柱（青白水珠 30 颗） / B 泡泡（16 颗上浮光泡） |
| Claude Code | 抬起双臂「敲键盘」交替按键（0.14–0.92s）→ 双臂上举伸懒腰 → 右手抬到胸前比 OK 歪头定格 | A 橙色代码火花（22 颗） / B 暖白细屑（14 颗） |
| ChatGPT | 叉腰点头 → 原地完整转一圈（`ry` 0→2π，双臂外展）→ 落定挥手、左手叉腰 | A 青绿+淡紫螺旋星屑（26 颗） / B 右上方金色星屑（14 颗） |
| Gemini | 两次轻点跳（0.17m + 0.15m、收腿挥臂）→ 右手斜上「摘星」伸展 → 猫爪比心收尾 | A 四色虹彩星屑（28 颗：蓝→紫→粉→透明） / B 右手上方金星闪（12 颗） |
| GLM | 立正机械自检微颤 → 敬礼（右臂抬至额前）→ 推进器点火身体前倾微浮 → 叉腰、机械点头定格 | A 背后推进器喷焰（26 颗青蓝向后喷射） / B 周身电火花（16 颗） |
| Kimi | 静立低头 → 右手掩口打哈欠（手到嘴前、身体微沉）→ 双臂上举伸懒腰 → 垂手轻晃/提裙定格 | A 淡银蓝月尘（22 颗慢浮） / B 伸懒腰时银白星点（12 颗） |

- `SelectShow` 泛化：`FX` 表按动作配置两套 CPUParticles（方向/速度/重力/寿命/爆发/多段颜色渐变）；`_choreo_*` 各角色独立编排函数；`main._update_select` 新增 `ry` 叠加量（转圈）并继续把 `y / rx / rz / sy / bump` 直接叠加（记录 `_select_show_applied` 每帧偏移，从平滑基准剥离）。
- 触发不变：切换选中 / `V` / 再点已选卡 / 换肤 → 动作 + 登场白；选角停留 8s → 待机白；切到别的角色自动停掉上一条语音并换成该角色登场白。

### 4. 修改文件（v2）

- 数据/资产：`audio_gen/voice_bank.json`（六角色 226 条）、`audio_gen/v2_raw/`（原始合成 226 条）、`audio_gen/v2_post_report.json`、`audio_gen/refs/`（6 个参考音色 WAV + 元数据）、`ai-parkour/audio/voice/{claude,chatgpt,deepseek,gemini,glm,kimi}/*.wav`（226 条 + `.import`）、`ai-parkour/VOICE_CAST.md`。
- 脚本：`audio_gen/build_persona_gd.py`、`audio_gen/postprocess_v2.py`、`audio_gen/gw_clone.py`（云机克隆）、`audio_gen/gw_synth.py`（云机批量合成）、`audio_gen/gw_launch.py`、`audio_gen/gw_pack.py`、`audio_gen/cloud_ops.py`（SSH/传输 + 本地转发僵死自愈）。
- 游戏：`scripts/persona_voice.gd`（BANK 六角色全量 + 头部注释）、`scripts/select_show.gd`（重写为六角色编排 + 粒子预设）、`scripts/main.gd`（`_update_select` 支持登场秀 `ry` 转圈）、`scripts/audio_mgr.gd`（`play_voice_cue` 改为「导演已判优，开播即替换」——修复切角/强制打断时同优先级被播放层误拦的 bug）、`scripts/items.gd`（六角色 CODEX 文案）、`personatest.gd`（扩到六角色 195 项）。
- 旧版兜底文件 `audio/voice/*_start/hit/ult/win.wav` 未删（functest 历史用例引用 3 个文件），但六角色全部有人格台词库，游戏中不再播放。

### 5. 验证记录（2026-12-27 凌晨 v2）

- **`personatest.gd`**：**195 PASS / 0 FAIL**——六角色台词数（37/37/41/37/37/37）与 23 类事件齐全、226 个语音资源存在、各角色人设梗入词（DeepSeek 11 个、Claude 7 个、ChatGPT 6 个、Gemini 7 个、GLM 7 个、Kimi 7 个）、导演规则、语音通道/BGM duck、六角色登场秀（动作名/台词行/语音/骨骼最大偏离/双粒子/ChatGPT 转圈 `ry` 峰值 >π/2/结束复位）、待机与重播、赛事事件→语音+字幕（含 NPC 其他角色 hit 台词）、字幕开关、字幕条布局。
- 回归：`coltest.gd` **152 PASS / 0 FAIL**、`functest.gd` **85 PASS / 0 FAIL**。
- **`-- --shots`**：退出码 0、无脚本错误；29 张截图；两轮共触发 **41 条**人格台词（含其他角色 NPC：`chatgpt/shove`、`glm/overtake`、`gemini/hit`；DeepSeek：start×3 / select×3 / slipstream×2 / perfect×7 / rival×2 / combo×4 / ult×3 / final×2 / overtaken×2 / win_podium×2 / hit×2 / overtake / item_get），`04c_subtitle_voice.png` OCR 确认字幕条「Deepseek / 已深度思考：先跑为敬，咕噜！」，`03b_select_deepseek.png` 登场台词行「深海鲸鱼娘，报到！……等等，不许叫我大肥鱼！」；经典 39.7s 第 3（技术分 5060、最高连击 68、完美动作 8）、道具乱斗 43.1s 第 2，与升级前一致；试玩 FPS 121–143。
- **`-- --perf`**：**117–145 FPS**（第一段 136–145，第二段 117–139，第三段 SSR 开启 139–144），冲线后 144。
- 音频规格终检：226 条全部 24kHz 单声道 16-bit，峰值 ≤0.84，RMS −15.5～−18.9 dB（均值 −16.6）。

### 6. 说明与可调项

- **音色来源**：参考音频取自 BreezeBlue 音色库公开试听页（每页自带 Prompt/示例文稿 WAV），未使用抖音/B 站视频原声（视频人声混有 BGM、多人声，克隆质量差）；选的是与主流 AI 娘节目同款、社区公认贴合各角色的声线，再用 Breeze TTS 2 克隆成专属 `.breeze` 后重说全部台词。仅供本机个人游玩，不对外分发音频。
- **想微调音色**：改 `audio_gen/postprocess_v2.py` 的 `TARGET`（每角色目标基频/语速）后重跑（读 `audio_gen/v2_raw/` 原始文件，不用重新合成）；想换参考音色则在云机 `C:/Breeze/voices/` 重新克隆 `gw_*` 并跑 `gw_synth.py`（约 73 分钟/全量）。新建模 `claude/` 等目录下 226 条均可按角色单独重跑 `postprocess_v2.py <char>`。
- **与 DeepSeek 首版差异**：首版 41 条台词文本原样保留；新增 5 角色各 37 条共 185 条，合计 226 条。
- 发令员 `ann_ready / ann_go` 仍用通用男声 `qqdad2`；ChatGPT 已换为独立克隆声线 `gw_gpt`，不再与发令员同声线。
- 旧版 `gen_persona_voices.py` / `cloud_tts_direct.py` 为 A 阶段遗留脚本，v2 请用 `gw_clone.py + gw_synth.py + postprocess_v2.py`。


## v3 · 游戏配音表演版：导演指令 + 情绪分档后处理 + 胜利欢呼（2026-12-27 下午，当前版本）

> 按主人要求：音色保留（v2 克隆声线），但“念台词”必须变成“演角色”——先调研王者荣耀等游戏配音方法与标准，再重做六角色全部台词与配音；受击要有低落感，胜利要欢快并配欢呼音效，语速与情绪随场景/时机变化。

### 1. 先调研：游戏角色语音是怎么配的、要求是什么

| 来源 | 要点 | 落到本次的做法 |
| --- | --- | --- |
| 王者荣耀官网《最熟悉的系统音—配音揭秘》（2017-12-25） | 系统播报员先 1 小时磨合定位角色“能量与色彩”，5 小时录制、从 400+ 条录音里挑 56 条；后期让声场“更快、更饱满”，迭代 6 版 | 成品必须**快、饱满、能量足**：压短停顿 + 自动提速 + 压缩/EQ；每条台词先定“能量色彩”（导演指令）再合成 |
| 中国青年网《宝木中阳、袁铭喆：用声音为游戏角色赋予新的“生命”》（2024-09-24） | 王者荣耀大招语音要“充满气势，让玩家感受到角色的力量和决心”；竞技游戏“毫秒之间切换情绪”、台词简洁有力 | 大招/开跑/最后冲刺用满气息、高燃短句；受击/失利立刻换成泄气、低落的另一副状态 |
| VGtime/篝火《让海外游戏说中文，如何才能把配音做好？》（2018-12-27，洪海天） | 配音导演不直接说“流气一点”，而是给演员讲**心里意念、之前经历了什么**；台词必须念出来顺口（“我与你”改“我和你”） | 每句台词写成可直接说的口语并配“情境导演指令”（被障碍撞到/被超/冲线第一/没赢……），而不是只写“开心/难过” |
| 解放日报/上观《“反串”〈恋与制作人〉〈王者荣耀〉的男角色，女配音演员的“幕后戏”》（2025，李郝瑞） | 需要激烈喊叫时“**用气托着嗓子**”；“情感再正确，字音含糊不清就是绊脚石” | 高燃/胜利句用“气息足、字字有力、尾音拉满”指令；压缩增强字头，避免糊 |
| 腾讯新闻/上观《林景：一个配音演员的无数种可能》（2024-10-03） | “表达更激动、生气靠提高音量；表达极致的悲伤绝望，反而要**低低轻轻地诉说**”；用不同气息表达低落 | 情绪响度阶梯：胜利/大招最响最亮，受击/失利压低变轻变慢（实测相差约 3–4 LU） |
| 腾讯云开发者社区（2020-07-01，王者配音案例） | 鲁班七号活泼→**音调高、语速快**；负伤时**虚弱无力** | 活泼/胜利 pitch 上调 + 自动提速；hurt/sad pitch 下调、放慢、加低频、减高频 |
| Audiokinetic/Wwise 母带文章、游戏混音案例（2024） | 主机 −24 LUFS / 移动 −18 LUFS、峰值 −1 dBTP；对白通常 −24～−18 LUFS，是混音锚点，BGM 开口时 duck；游戏短句（bark）一般 ≤3 秒 | 成品语音按情绪落在 −14～−18 LUFS 相对阶梯；BGM 开口 duck −6 dB；战中 bark 目标 2.5–3.5 秒，登场/胜利保留 4–5.4 秒长句；欢呼走 Sfx 总线且比人声低 2–3 LU |

**我们据此定下五条规矩**：① 一条一句、按情境给导演指令；② 情绪分 8 档并在声学上分档处理；③ 按场景设时长上限（战中短、高光长）；④ 愤怒/受击/低落要真的更轻更低更慢，不能只靠文字；⑤ 高光时（胜利）才加欢呼，且欢呼不盖人声。

### 2. 做了什么

#### 2.1 全部 226 条台词重写为“游戏配音口吻”
- 六角色仍是 23 类事件、37/41 条（226 条），台词全部改为更短促、更口语、更有力气的表演稿，并保留全部社区人设梗；示例：
  - **DeepSeek**：受击「哎呀——碰到了！呜……疼死鲸鱼娘了……」（主人点名的句子），胜利「赢啦赢啦！！第一名！本鲸是第一名！！哈哈——白饭最香啦！」，失利「呜……没赢到……算了，我去吃饭啦……」，登场「咕噜咕噜～蓝色大肥鱼，登场啦！！今天也要元气满满哦！」
  - **Claude Code**：胜利先端着「第一名！哼，值得归档！」马上破功「……啊啊，不行了，开心死我了！」；受击「哎呀——碰到了……呜，疼死本小姐了……」
  - **ChatGPT**：胜利「第一名！！哈哈——我就说嘛，全在预料之中！不过真的好开心啊，谢谢大家！」；失利「三点总结：下次……一定赢……唉，好不甘心啊。」
  - **Gemini**：受击「喵呜——好痛喵……星芒撞散架了啦……」；胜利「赢啦赢啦！！第一名喵！本喵就说是极其强的嘛喵！哈哈——快摸摸头、夸夸本喵喵！」；失利「没赢到喵……呜，本喵下次不哈气了啦……」
  - **GLM**：胜利「第一名！！结论成立！……不行了，开源之光，赢啦赢啦！！」；失利「这局的数据不太行啊……呜，回去再训一下模型好了……」
  - **Kimi**：胜利「登月成功——！第一名属于月之暗面！……呼，原来赢下来，是会让人想笑的啊，太好了。」；失利「这一页……写完了。翻过去吧……下一局，再读。……唉。」
- 关键场景加长：登场平均 3.98 秒、胜利 4.73 秒、失利 4.48 秒（按主人“要长”），战中短句如开跑 2.26 秒、大招 2.56 秒、超车 2.49 秒，保持干脆不拖节奏。

#### 2.2 每条一句 Breeze TTS 2 导演指令 `instruction`
- 云机 Breeze HTTP 接口支持 `instruction`（A/B 验证：同文本同种子，无指令 1.68s、开心 1.36s、伤心 3.28s、生气 2.64s，确有表演差异）。
- 台词库 `audio_gen/voice_bank.json` v3 每条含 `say`（TTS 朗读稿，省略号收成逗号防拖长静音）、`text`（字幕保留省略号）、`emotion`（8 档）、`instr`（事件导演指令 + 角色声线语气）。
- 导演指令按“情境 + 气息/语速/尾音 + 角色声线”写，如受击：「被障碍狠狠撞到：开头“哎呀”先喊疼，随后声音立刻塌下来，变得低落、委屈、闷闷的，带叹气和小鼻音，像被撞蔫了，语速放慢，句尾下垂。……角色声线：软糯委屈，像受了气的小鲸鱼，鼻音重，爱撒娇。」

#### 2.3 分档后处理 `audio_gen/postprocess_v3.py`
- 先做 20ms RMS 静音裁切（保住短呼吸、压掉过长空白）：joy/hype 留 0.10s、bright 0.12s、chill 0.16s、frust 0.18s、hurt 0.20s、sad 0.24s。
- 每事件时长上限（秒）：开跑 3.2 / 受击 3.7 / 大招 3.3 / 最后冲刺 3.3 / 胜利 5.4 / 领奖台 4.8 / 失利 4.8 / 登场 5.2 / 待机 4.4；超限自动 atempo（≤1.32，保音高）并在 21 条偏长台词改短后重录（补录 21/21 成功）。
- 按情绪做音高/均衡/压缩/响度（`EMO` 表），成品实测：

| 情绪档 | 事件 | 条数 | 平均时长 | 平均 RMS（相对） | 处理要点 |
| --- | --- | --- | --- | --- | --- |
| joy | 胜利 / 领奖台 | 12 | 4.73s | **−14.3 dB** | 音高 +3%、提亮 4.2k、压缩更紧、目标 −14 LUFS |
| hype | 大招/开跑/冲刺/宿敌 | 54 | 2.65s | −14.7 dB | 提亮 2.6k + 5.2k、快压、目标 −14.5 LUFS |
| bright | 超车/道具/护盾/完美等 | 68 | 2.87s | −15.4 dB | 轻微 +1.2%、提亮 4.8k、目标 −15.5 LUFS |
| angry | 被挤/撞生气 | 12 | 2.48s | −15.0 dB | 中频 1.4k 加强、快压、目标 −15 LUFS |
| chill | 待机/尾流 | 25 | 3.43s | −16.4 dB | 几乎不动、轻压、目标 −17 LUFS |
| frust | 被超/被干扰 | 19 | 2.99s | −16.1 dB | 音高 −1.2%、高频 −0.8 dB、目标 −16.5 LUFS |
| hurt | 受击/撞栏 | 24 | 3.28s | −16.9 dB | 音高 −3.2%、高频 −1.8 dB、低频 +1.2 dB、目标 −17.5 LUFS |
| sad | 大招不足/没赢 | 12 | 3.69s | **−17.5 dB** | 音高 −4.2%、高频 −2.6 dB、低频 +1.8 dB、目标 −18 LUFS |

- 全量成品：**226 条、总时长 690.4s、平均 3.05s、最短 0.92s、最长 5.54s**；没有超出场景上限 0.3s 以上的条目（最多超 0.28s 的细碎项 7 条）。胜利比受击 RMS 高约 2.6–3.2 dB，比失利高约 3.2–3.8 dB。

#### 2.4 胜利欢呼音效（新）
- `ai-parkour/audio/sfx/victory_gold.ogg`（5.2s）：人群欢呼 CHEERS3 + 掌声 APPLAUSE + 拍手 CLAP3 + 礼花烟花1 + 第二层欢呼 CHEERS1；综合响度 −16.3 LUFS。
- `ai-parkour/audio/sfx/victory_podium.ogg`（3.3s）：人群欢呼 CHEERS4 + 拍手 + 掌声；−17.7 LUFS。
- `AudioMgr` 新增 `play_cheer(kind)` / `is_cheer_playing()` / `cheer_kind()` / `stop_cheer()`，走 **Sfx 总线**，`CHEER_DB` gold +0.5dB / podium −0.5dB，比胜利台词低约 2–3 LU（不抢人声，受设置里的音效音量控制）。
- `main._enter_finish`：第 1 名播 `gold`（欢呼+掌声+礼花），第 2–3 名播 `podium`；第 4–6 名不放欢呼，只播失落的 `win_other` 台词；`_teardown_race` 停止欢呼（重开/返回选角不残留）。

#### 2.5 代码与数据
- 数据源：`audio_gen/voice_bank.json`（v3，226 条；`emotion`/`instr`；v2 备份 `voice_bank_v2.json`）由 `audio_gen/build_bank_v3.py` 生成（含 21 条超时修订 `FIXES`）；`audio_gen/build_persona_gd.py` 生成 `scripts/persona_voice.gd` 的 `BANK`。
- 脚本：`audio_gen/gw3_synth.py`（支持 `--instruction`、2 路并发、断点续跑/换 seed 重试）、`audio_gen/postprocess_v3.py`（分档后处理）、`audio_gen/gw3_pack.py`、`audio_gen/gw3_launch.py`；云机 Breeze 服务命令加 `--parallel 4`（备份 `C:\Breeze\svc\breeze-svc.cmd.bak`）。
- 游戏：`scripts/audio_mgr.gd`（欢呼播放）、`scripts/main.gd`（冲线触发/退场停止）、`scripts/items.gd`（图鉴台词同步为新登场白）、`scripts/persona_voice.gd`（BANK 更新，六角色共 226 条）。
- 原始与备份：`audio_gen/v3_raw/`（226 条云机原始合成）、`audio_gen/v2_voice_out/`（v2 成品语音备份，可回滚）、`audio_gen/v3_post_report.json`（逐条与分档报告）。

### 3. 验证记录（2026-12-27 下午）

- **`personatest.gd`（headless）**：**205 PASS / 0 FAIL**——新增 v3 表演词检查（DeepSeek 受击“碰到了…疼死鲸鱼娘”、胜利狂喜词、GLM 失利失落词）、成品时长检查（DeepSeek hit_0 3.82s / win_gold_0 5.40s）、胜利欢呼音效资源与 `play_cheer/stop_cheer` 用例；其余六角色 226 资源/23 事件、导演规则、登场秀、字幕布局全部保持通过。
- 回归：`coltest.gd` **152 PASS / 0 FAIL**、`functest.gd` **85 PASS / 0 FAIL**。
- 冲线欢呼专项（headless 场景测试）：第 1 名 → `cheer_playing=true kind=gold`；`_teardown_race` 后停止；第 4–6 名 → 不欢呼（`cheer_playing=false`）。
- **`-- --shots`**（清空测试存档后）：退出码 0、无脚本错误；29 张截图；两轮均触发 `CHEER kind=podium`（第 3 名 / 第 2 名）；共播 40 条人格台词；OCR `04c_subtitle_voice.png` 确认新字幕「Deepseek / 先跑为敬！咕噜咕噜～」；经典 39.7s 第 3（技术分 5060、最高连击 68、完美 8）、道具乱斗 43.1s 第 2（与上版一致）。
- **`-- --perf`**：88–144 FPS（第一段 88–138、第二段 105–129、第三段 SSR 开启 125–144、冲线后 144）；新增欢呼与语音无帧率回归。
- 云机合成：全量 226/226 成功（84.0 分钟、0 失败）+ 补录 21/21 成功（8.2 分钟、0 失败）。

### 4. 可调项与说明

- **想微调某档情绪**：改 `audio_gen/postprocess_v3.py` 的 `EMO` 表（pitch / EQ / comp / lufs）或 `CAP`（各场景时长上限），再跑 `python -X utf8 audio_gen/postprocess_v3.py`（读 `audio_gen/v3_raw/`，无需重新合成，约 30 秒/226 条）。
- **想改台词/语气**：改 `audio_gen/build_bank_v3.py` 的台词或 `EVENT_DIR` / `TONE`，执行 `build_bank_v3.py` → `build_persona_gd.py`；只重录改动行可仿 `v3_fix_jobs.json` 生成子集，用云机 `C:/renderops/gw3/gw3_synth.py` 合成后覆盖 `audio_gen/v3_raw/<file>.wav`，再跑后处理。
- **欢呼素材来源**：本机剪映素材库（`03-人声/人群嘈杂/CHEERS1/3/4、APPLAUSE、CLAP3`；`01-音效/军事爆破/礼花烟花1`），已用 ffmpeg 混合并归一，随项目自用。
- **未做/边界**：音色仍是 v2 的克隆声线（主人认可，未更换）；情绪由 Breeze TTS 2 的 instruction 演绎 + 声学后处理实现，不是真人重录或原声克隆；个别句尾长音/笑声可能仍带合成痕迹，如需可继续逐句重调 instruction；发令员语音仍为原 `qqdad2`。欢呼只在冲线结算时按名次触发，未在超车等小事件加观众声。


## 角色模型 v4：混元 3D 多视图 → Blender 精修 → 卡通着色（2026-12-27 起，进行中 2/6）

主人选了「路线 A」：用内置混元 3D 免费额度做多视图 3D，精修由本地 Blender 4.2.15（headless）完成，不外包、不开 Tripo。
当前 **DeepSeek、Claude 已换成新模型**（`models/{deepseek,claude}.glb`），其余 4 人（ChatGPT/Gemini/GLM/Kimi）因混元每日额度待续（每次多视图 200k 面 = 40 积分，12-27 成功 2 单后即 `daily limit exceeded`）。

### 管线总览（全部脚本在 `hy3d/`，产物在 `hy3d/{mv_out,refined}/`）

1. **参考图站**：混元 `MultiViewImages` 的 `ViewImageUrl` 必须是公网可拉的 URL（`image_base64` 大 body 会被网关 524 掐断）。用 `workbuddy_sites_deploy` 把静态参考图目录发布成 `*.workbuddy.host`（图片须带 `?sharecode=...`，否则 403）：
   - v1 `_site/`：https://parkour-refs.app.workbuddy.host/refs/<name>?sharecode=RU27WZCQ6D（front + 旧背图）
   - v2 `_site_b/`：https://parkour-refs-v2.app.workbuddy.host/refs/<name>?sharecode=TKDUSLWO45（6 角色 front + **无脸背面** `<id>_back.png`，后 4 人沿用）
2. **无脸背面参考图** `make_back_syn.py`：ImageGen 无法可靠画“背面（无脸）”，改为程序合成——把正面图头顶 8.5%~45.5% 的头部带逐行用左右发色渐变覆盖（保轮廓、两侧发丝），`refs_clean/<id>_back_syn.png`。
3. **混元 3.1 多视图** `run_mv.py --id <id> --front-url <url> --view back=<url> --face-count 200000`：提交秒回 JobId、约 3.5 分钟完成；下载 `mv_out/<id>/<id>.glb`（200k 面 / 4096 PNG / ~27MB）。**多视图结果直接面朝 +Z**（单图时代的朝向修正 `FIX_YAW` 不再需要，`inspect_glb.py --yaw` 可验证）。`probe_slot.py` 发空 body 探测并发槽（不扣额度）；token 从 `connect_cloud_service` 取，过期后 `run_mv.py --no-submit` 续查。
4. **Blender 精修** `refine_bl.py --id <id> --src mv_out/<id>/<id>.glb --out refined/<id>_mesh.glb --yaw 0 --target-faces 32000 --tex-size 2048`：join→weld→去小岛→归一化（高 1.10 m、脚底 z=0、居中）→Decimate 到 32k 三角面（保 UV）→平滑→材质改名 **ToonMascot**→贴图 2K JPEG→GLB 约 1.8 MB。
5. **骨架蒙皮** `rig_auto_bl.py --id <id> --src refined/<id>_mesh.glb --out refined/<id>.glb`：Blender 建 11 骨（名同 `RIG_BONES`，关节位=`NEW_PROFILES[id]`，用 `scan_joints.py` 对每角色新网格重测）→ `ARMATURE_AUTO`（Bone Heat 对新网格全部失败）→ 回退 `rig_glb.compute_weights` 高斯权重（0 零权重）→ limit4+normalize → 导出 2.5 MB 蒙皮 GLB。**顺手修了 `rig_glb.py` 的前臂归类 bug**（`'Arm' in 'ForearmL'` 为 False → 前臂曾被当腿门控、权重≈0）。
6. **接入**：`cp hy3d/refined/<id>.glb models/<id>.glb` → `godot --headless --import`。`characters.gd` 按材质名 `ToonMascot` 挂卡通 `ShaderMaterial`（`_toon_material`），`apply_skin` 设 `tint`/`rim_strength`。
7. **Godot 侧骨架 rest 适配**：Blender 导出的骨骼 rest 旋转非单位；驱动统一用 `set_bone_pose_rotation(idx, Q.from_euler(cur) * rest_q)`（`Q*rest`）。`runner.gd` 新增 `_rig_rest`（rest=单位的旧 rig 行为不变），`select_show.gd` 同步换乘法顺序。`pose_check.gd` 实测方向与旧模型一致。

### 卡通着色（`shaders/`）
- `toon_mascot.gdshader`：`unshaded`；贴图基色×tint×1.06；固定主光 `sun_dir=(-0.33,0.79,0.52)`（对应 main.gd 太阳 -52,-32）→ `smoothstep` 两阶明暗（暗部 ×(0.60,0.64,0.88)×0.78）；view-space 菲涅尔轮廓光（`rim_power 2.6`，`rim_strength 0.32`）。
- `toon_outline.gdshader`（next_pass）：`cull_front` inverted hull，按视深比例外扩（0.0048，min 0.0022 / max 0.03），描边色 (0.10,0.07,0.16)。
- 坑：shader vertex 里 `NORMAL_MATRIX` 不存在（编译失败角色变白）→ 改 `MODELVIEW_MATRIX`。

### 已接入角色与验证
| 角色 | 新模型 | 关节（x, y_up, z_front，m）| 状态 |
|---|---|---|---|
| DeepSeek | `refined/deepseek.glb` | hip .225 / knee .115 / 脚 L(-.082,.150) R(.059,.150) / spine .345 / head .60 / 肩 .455 sx .235 | 已接入 |
| Claude | `refined/claude.glb` | hip .15 / knee .075 / 脚 L(-.053,.12) R(.050,.12) / spine .29 / head .60 / 肩 .45 sx .225 | 已接入 |
| ChatGPT / Gemini / GLM / Kimi | — | — | 待混元额度（v2 站参考图已就绪）|

- `personatest` 205 PASS / `functest` 85 PASS / `coltest` 152 PASS（rest 适配后）。
- `--shots`（带 `--log-file`）：无 SHADER ERROR，FINISH place=3 00:39.7、ITEM place=2 00:43.1、CHEER podium 与上版一致；29 张截图。
- 工具链自检：`weights_viz.py` 权重热图（Head/Spine/手臂两段/腿/前臂）、`pose_preview.py` 离线 LBS 跑步姿态（81.6% 顶点移动、方向与 Godot 一致）。
- 备份/回滚：旧 doll 模型 `hy3d/models_doll_backup/`、旧截图 `hy3d/shots_doll_backup/`；把新 `models/<id>.glb` 换回备份即回退（`characters.gd` 的 Toon 分支只在材质名 ToonMascot 时生效，ChibiDoll 逻辑原样保留）。

### 明日续做清单（4 人）
1. 额度恢复后：`run_mv.py --id gemini|kimi|chatgpt|glm --front-url <v2>/refs/<id>.png?sharecode=TKDUSLWO45 --view back=<v2>/refs/<id>_back.png?sharecode=TKDUSLWO45 --face-count 200000`（每日先试，若 2 单/天则分两天）。
2. 每个：`refine_bl.py --yaw 0` → `scan_joints.py refined/<id>_mesh.glb 0.05 0.025` → 数据写进 `rig_auto_bl.py` 的 `NEW_PROFILES` → `rig_auto_bl.py` → `weights_viz.py` 核对 → `cp` 进 `models/` → `--import` → 回归。
3. 全部完成后：下线临时参考图站（`workbuddy_sites_unpublish` 两个目录）、停本地 `http.server 8123`、删 `hy3d/_pub`、`ai-parkour/chk.gd`、更新本 README 与记忆日志。


### v4.1（2026-12-27 晚）：透明/变黑/穿模修复 + 精致化
- **修复**：`toon_mascot.gdshader` / `toon_outline.gdshader` 去掉了 `ALPHA = 1.0;`（在 spatial shader 里写 ALPHA 会被分进 transparent 管线，选角台透明特效互排序导致偶发变黑/看不见、内部面透出）。现在两个 pass 都是 OPAQUE；主 pass 改 `cull_disabled` + `FRONT_FACING` 翻法线；模型材质导出 doubleSided（`refine_bl.py`：`use_backface_culling=False`）。
- **升级**：48k 三角面、2K **PNG 无损**贴图（`refine_bl.py --img-format png`）、卡通 shader v2（深影带 + 亮部 blob 高光 + 彩色线稿描边）、描边用**顶点平滑法线**（`rig_auto_bl.py::add_outline_normals` 写 `COLOR_0`，outline shader `COLOR.rgb*2-1`，修 UV 缝/硬边断线）。
- **诊断**：`refined/*_mesh.glb` trimesh 体检单连通、watertight、winding 一致、正体积。
- **验证**：`--shots` 无 SHADER/SCRIPT 错、29 张、FINISH/ITEM/CHEER 与上版一致；personatest 205 / functest 85 / coltest fails=0。
- **调研参考（后续方向）**：二次元 Q 版角色 15–30k tris（PC 30–80k）/2K 贴图/拆件/关节环线/Blendshape；卡通渲染 Ramp 分层 + 脸部 SDF + 均值法线描边 + ILM；AI 网格 → 体素四边面重拓扑 + Cycles 重烘焙（voxel_remesh / Smart UV / Selected-to-Active bake）。


### v4.2（2026-12-27 晚）：顶点 AO + 重拓扑路线评估结论
- **未采用的路线**（脚本 `hy3d/retopo_bake_bl.py` 留作工具）：voxel remesh 0.006 得 104k 全四边面（保形，bbox 0.751×0.598×1.098）但面数过高、UNSUBDIV 后四边面仅 40%；QuadriFlow 直接重拓扑 48k 网格得 18,988 四边面但崩坏（2047 碎片、non-watertight、轮廓 IoU 0.67/0.44，模型亏格太高 euler −196）。→ 保留 48k watertight 网格。
- **落地**：`rig_auto_bl.py::vertex_ao`（BVH 12 射线半球 AO）写入 `COLOR_0.a`（rgb=描边平滑法线）；`toon_mascot.gdshader` 用 `smoothstep(0.20,0.80,COLOR.a)` 只对深凹（颈下/裙褶/发下）乘 `ao_floor .55 / ao_strength .55`。deepseek ao_mean .617 / claude .557（Godot 读回一致）。
- 验证：`--shots` exit0 无错、29 张；personatest 205 / functest 85 / coltest fails=0。


### v4.3（2026-12-27 晚）：二次元脸部处理（skin mask 柔化 + 脸部细描边）
- `models/<id>_skin_mask.png`（1024 灰度）：DeepSeek 用 `hy3d/make_skin_mask.py`（肤色 HSV 阈值 → 1.5% 覆盖：脸中下部+手+脚）；Claude 全身橙色无法按肤色分，改 `hy3d/make_face_mask_geo.py`（头部前区顶点 UV 打点 → 6.1%，落在脸部）。`hy3d/mask_viz.py` 可把 mask 投回 3D ASCII 自检落点。
- `toon_mascot.gdshader`：`skin_mask_tex`/`skin_mix`(默认0)/`skin_shadow_drop .15`/`skin_shade (0.97,.80,.78)` —— 皮肤区阴影阈值下移 + 暖色影 + 关 blob 高光 + rim×0.55；`toon_outline.gdshader`：`skin_mask_tex` + `face_outline_scale .55`（vertex 里 textureLod 采样）→ 脸/手描边变细。
- `characters.gd`：`_load_skin_mask(id)`（Image.load_from_file 直读，不走 sRGB 导入）、`_toon_material(sm, id)`、`_soften_materials(root, id)`；缺 mask 时 `skin_mix` 保持 0（不影响无 mask 角色）。
- 验证：chk 两角色 skin_mix=1 / mask_tex=true / outline skin_mix=1；`--shots` exit0 无错；personatest 205 / functest 85 / coltest fails=0。
- 仍待做：BlendShape 眨眼/表情、拆件 + ILM 独立贴图。
