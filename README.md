# ARC 当前双剑版本

当前版本为一手一把独立剑，保留原单手武器、盾牌、控制器位移、坐姿滑铲和完整翻滚；不添加音效。Godot **4.6.3 stable**，运行验证使用 **UAL_EXTRAS=0**。打开本目录的 project.godot，按 F5 进入场景。

- 操作、改动与保留问题：[双剑交付说明](DUAL_SWORDS_REPORT.md)。
- 精确验证范围、显示过渡约定和残留：[技术说明](DUAL_SWORDS_TECHNICAL_NOTES.md)。
- [功能验证](verification/FUNCTIONAL_VERIFICATION.md)、[源码冷导入范围](verification/COLD_SOURCE_VERIFICATION.md)、[运行源码清单](verification/RUNTIME_MANIFEST.json)。
- 几何复查：[QA说明](tools/dual_sword_final_qa_README.md)；录像复现：[独立展示采集工具](tools/record_dual_sword_inputs_capture.md)。

E 拾取；1 装备主手剑；已有主手剑时 X／5 装备或收起副手剑；左键连续点击按右 A→左 A→右 B→左 B 连招，中键请求左剑攻击，右键格挡。2／3 选斧／矛，4 操作盾，F 收起，Tab 背包。具体限制以交付说明为准。

新剑只在准备好的真实手掌中显示，攀爬／支撑期间允许暂时收起显示。这是明确的装备显示约定，不是连续实体入鞘。当前采样中武器／腕甲检查通过，但仍有滑铲袖窿边缘、攀爬下颌／上颈、原动作接触及部分极端腕姿残留；不承诺全状态零穿插或所有动作自然。

历史 test_melee_system.gd 含已取消共握和四物品假设，test_dual_sword_guard_continuity.gd 是旧观察导出器。它们保留为历史源码，不算当前通过项，也不声称当前测试逐条替代所有旧断言。下面保留此前功能迭代资料；与当前握法有关的行为以本轮交付说明为准。

---

> 当前武器版本已改为双剑（一手一把），旧的双手共握模式已移除。操作、验证和限制请先看 [DUAL_SWORDS_REPORT.md](DUAL_SWORDS_REPORT.md)。历史报告中的旧握法说明不适用于当前版本。

早期近战素材与验证记录（历史版本）：见 [MELEE_MOTION_REPORT.md](MELEE_MOTION_REPORT.md)。当前双剑行为以 DUAL_SWORDS_REPORT.md 为准。

> 历史系统加入记录（其中双手共握入口现已移除）：剑/斧单与双手、单手矛、盾牌；实际握持/攻击/格挡、背包占格、体力与训练靶。E 拾取，1/2/3 选武器，4 盾，左键攻击，右键格挡，X 换握，F 收起，T 开关格挡训练器。见 [MELEE_SYSTEM_REPORT.md](MELEE_SYSTEM_REPORT.md)。下方先前阶段说明保留作为历史记录。

> 九部位护甲已完整接入原护甲栏：头盔、左右肩甲/护手、胸甲、腰带、护腿、战靴。地面按住 E 拾取，Tab 选槽，G 或按钮卸下选中件；全套 750 耐久，当前仅接现有跌落伤害。详见 [ARMOR_SYSTEM_REPORT.md](ARMOR_SYSTEM_REPORT.md)。该历史阶段未推送或发布；当前轮次提交结果另见交付说明。

> 最新版本 5：圆形小地图已接入真实场景渲染，红/蓝条已接真实生命与体力，含实际消耗/恢复、跌落受伤与重开复位，见 [LIVE_FIELD_DATA_REPORT.md](LIVE_FIELD_DATA_REPORT.md)。M/K 开关，Tab 背包；实机图和验收见 artifacts/live-field-data/。

> 版本 4 阶段记录（示例地形/条值现已由版本 5 真实数据替换）：已按用户指定 BIG UI Minimalism 原图改为圆形小地图、橙发头像与红蓝状态条，见 [WENREXA_REFERENCE_HUD_REPORT.md](WENREXA_REFERENCE_HUD_REPORT.md)。M/K 分别开关，Tab 背包。实际运行图与验收见 artifacts/wenrexa-reference/。参考头像/HP/MP/等级及地形明确标为示例，真实位置、行动与任务背包数据正常接入。

> 版本 3 阶段记录（其自拟地图/状态外观已由版本 4 纠正）：简洁小地图、真实人物行动状态和任务物品背包接入，见 [FIELD_INSTRUMENTS_REPORT.md](FIELD_INSTRUMENTS_REPORT.md)。M / K 分别开关地图和人物栏，Tab 打开背包。实际运行图及验证见 artifacts/arc-instruments/。
> 版本 2 的轻量场景交互阶段记录见 [ARC_LIGHT_HUD_REPORT.md](ARC_LIGHT_HUD_REPORT.md)。

> 最新 UI 版本：按 F5 进入 FIELD 07，Tab 背包，Esc 暂停。按键、地图内交互与验证见 [WENREXA_INTERACTION_README.md](WENREXA_INTERACTION_README.md)；背包说明见 [WENREXA_INVENTORY_README.md](WENREXA_INVENTORY_README.md)。

# Godot 4 第三人称拟真运动系统（Graybox Demo）

本次实际验证：Godot **4.6.3 stable** / GDScript / Jolt Physics / GL Compatibility。目标是“物理可信 + 响应快 + 动作流畅”的第三人称移动手感
（参考对象为 ARC Raiders 这类写实撤离射击游戏的**可观察**移动表现；本项目不包含、也不声称了解其任何专有代码、资源或内部实现）。
场景是程序化灰盒几何体；角色是 **Quaternius Universal Base Characters（CC0）** 的蒙皮人形 + **Universal Animation Library 1/2（CC0）** 骨骼动画（来源与构建见 [THIRD_PARTY.md](THIRD_PARTY.md)）。

> PR #1 已 squash 合并至 `main`（`b56ba35`）。本轮在此基础上保留白模与现有外部动作系统继续修复，见 [POLISH_PR1_REPORT.md](POLISH_PR1_REPORT.md)。
> 文档：[MOVEMENT_SPEC.md](MOVEMENT_SPEC.md)（参数与公式） · [TEST_REPORT.md](TEST_REPORT.md)（真实测试输出） ·
> [ITERATION_LOG.md](ITERATION_LOG.md)（迭代记录） · [THIRD_PARTY.md](THIRD_PARTY.md)（参考来源与许可证）

## 当前入口：FIELD / 07 回收行动

打开 `project.godot` 后按 F5。保留原白模、Quaternius 动画及前轮碰撞/楼梯/攀爬修复，主场景现在是 `scenes/field_run.tscn`。

- 搜集两箱物资和动力电池；靠近物品按住 **E**，中途松开或离开会取消。
- 集齐后到中继控制台按住 E 供电，等待实体闸门升起，进入撤离区停留 4 秒。
- **Q** 换肩，空手右键聚焦、持武器右键格挡（没有射击），**Tab** 背包，**Esc** 暂停，**H** 操作提示。
- 暂停菜单可调鼠标灵敏度、反转 Y 轴，支持恢复或重新部署。完成后 Enter 重新部署。
- **WASD** 移动、**Shift** 疾跑、**Space** 跳跃/攀爬、**C** 蹲下/疾跑滑铲、**V** 翻滚。
- 键鼠与手柄映射见 [FIELD_CAMERA_CONTROLS.md](FIELD_CAMERA_CONTROLS.md)。手柄映射经过合成事件验证，未做实体手柄验收。
- UI 只保留紧凑目标/物资进度、情境交互与按需菜单；罗盘、区域/角色装饰、重复背包信息和常驻准星已移除。
- 当前场景不加载音频节点：没有脚步、拾取、菜单或完成音效。详见 [UI_MINIMAL_REPORT.md](UI_MINIMAL_REPORT.md)。
- 完整交付说明、真实录像和验证限制见 [FIELD_RUN_REPORT.md](FIELD_RUN_REPORT.md)。

原运动试验场仍保留在 `scenes/main.tscn`，用于原始回归，编辑器可单独打开按 F6。下方为原试验场与运动系统说明。

## 功能

- **地面运动**：走/慢跑/冲刺三档速度，分离的加速、刹车、转向抓地参数；侧移/后退减速；冲刺需要“蓄速”，松开后逐步回落；上坡减速。
- **跳跃/空中**：按高度定义跳跃（0.9 m），上升/下落不同重力，可变跳高（短按 0.39 m），Coyote time 0.12 s，跳跃缓冲 0.15 s，有限空中控制，不能连跳加速（no bhop）。
- **地形**：StepSolver（`body_test_motion` 扫掠）上台阶 ≤0.40 m，0.50 m 拦截；下台阶/下楼梯贴地不腾空；坡度 ≤45°（+3° 接触容差）可走，50° 拒绝；陡坡不滑移；高速撞墙不穿透。
- **动作**：蹲（切换/按住）、滑铲、翻滚、翻越（≤1.15 m 薄墙）、攀爬（≤1.6 m，含空中抓边）、落地分级（轻/中/重 + 翻滚卸力）。每个动作有明确的触发、取消、冷却。
- **相机**：独立 top-level 相机架，球形碰撞拉近（不进墙）、平滑回弹、滚轮缩放、肩部偏移、冲刺/滑铲 FOV、落地下沉弹簧、蹲伏高度过渡、极近时隐藏模型。
- **骨骼角色动画（Round 2）**：`CharacterAnimator` = Skeleton3D(65 骨) + AnimationPlayer + AnimationTree 状态机（ground/air/slide/roll/vault/mantle）。
  地面为相位同步的 idle→walk→jog→sprint 混合，播放速率 = 速度/实测步幅（防滑步）；蹲/蹲走混合；起跳/滞空/落地按落地严重度加权；
  滑铲与翻滚用真实动画片段并**按控制器进度 seek**（不是整体机械旋转）；翻越/攀爬按控制器轨迹进度 seek，并用 `TwoBoneIK3D` 把双手按到墙顶/台沿。
  `BodyPoseModifier` 做加减速前倾、转弯侧倾、移动方向扭转、坡面骨盆下沉。物理控制器始终是唯一位移来源（动画的根运动被丢弃）。
  旧的灰盒人形 `graybox_body.gd` 仍保留在仓库中但不再是正式角色。
- **测试场**：台阶 0.15/0.25/0.35/0.40/0.50 m、0.18/0.30 楼梯、0.25 陡楼梯、10–50° 坡道、塔楼、窄走廊、低矮隧道、翻越墙/攀爬台/过高墙、轻/重可推箱子、相机碰撞区（柱子/顶棚/墙）。

## 操作

| 按键 | 作用 |
| --- | --- |
| W A S D / 方向键 | 移动（相对相机） |
| Shift | 冲刺 |
| Space | 跳跃（长按跳更高）；贴近矮墙按 = 翻越 / 攀爬 |
| C | 蹲（切换）；冲刺中按 C = 滑铲 |
| Ctrl | 蹲（按住） |
| V | 翻滚 |
| 鼠标右键 | 聚焦观察（平移、减速，无射击） |
| CapsLock / Z | 走路切换 |
| 鼠标 / 滚轮 | 视角 / 缩放 |
| F1 | 调试信息 |
| R | 重置位置 |
| Esc | FIELD 场景暂停；原试验场释放鼠标 |

## 运行

```bash
godot --path .            # 运行
godot -e --path .         # 编辑器
```

## M2 试玩清单（Playtest Checklist）

建议 15–20 分钟，用仓库默认的 core 模式（不要设置 `UAL_EXTRAS`）。每项先正常速度做几次，再在关键处放慢观察（可按 F1 打开调试信息）。

**要试什么**

| # | 操作 | 怎么做 |
| --- | --- | --- |
| 1 | 走 / 跑 / 冲刺 起停 | 平地上 W 起步、松开急停；Shift 冲刺后急停；CapsLock 切走路 |
| 2 | 原地转身与急转 | 站立时鼠标快速转 90°/180°；跑动中反向（W→S） |
| 3 | 瞄准移动 8 方向 | 按住右键，分别 W、S、A、D 和四个斜向，各走 3–4 秒 |
| 4 | 跳跃 / 落地 | 短按、长按、从塔楼和楼梯跳下 |
| 5 | 翻滚 | 站立、走、跑、冲刺中各按 V；连续翻滚 |
| 6 | 蹲 / 滑铲 / 低矮隧道 | C 切换、Ctrl 按住；冲刺中按 C 滑铲进隧道 |
| 7 | 台阶 / 楼梯 / 坡道 | 各高度台阶、陡楼梯、10–50° 坡道上下 |
| 8 | 翻越 / 攀爬 | 贴近矮墙按 Space（翻越）、贴近攀爬台按 Space（攀爬）；过高墙应攀不上 |
| 9 | 推箱子 | 走进轻箱子（H 标牌处）一直按 W；再试重箱子和叠起来的两个箱子（Crate1 + Crate4） |
| 10 | 相机 | 绕柱子、贴墙、钻顶棚下，滚轮缩放 |

**要看什么**

- 脚：落地的脚有没有在地面上滑（尤其瞄准前进/后退、斜向、推箱子）；脚有没有穿地或浮空。
- 腿：横移时两腿是否交叉/打架、站距是否过宽；后退和后斜向的节奏是否自然。
- 上半身：横移时上身是否稳定朝向瞄准方向，髋部有没有跟着步伐轻微转动。
- 跳变：动作切换（起跑、急停、翻滚进出、翻越/攀爬结束）时有没有单帧"闪"或弹跳。
- 翻滚：开始时骨盆是否先抬高再落下（应基本没有"弹起"）。
- 推箱子：推的时候是否在迈步（不应站着滑行）；矮箱双手放箱顶边缘、高箱/叠箱双手放箱面胸口高度，膝盖不应顶进箱子；已知手是握拳状（没有张开手掌的手型）。
- 相机：是否穿墙、抖动、突然拉近。
- 手感：输入延迟、转向是否太慢/太快、冲刺/滑铲是否顺手。

**怎么反馈**

在 PR #1 下评论或开 issue，每个问题一条，包含：

1. 动作编号（上表 #）和一句话描述，例如"#3 瞄准左后斜走，右脚落地后滑约半步"。
2. 复现步骤（从哪里出发、按了什么键、按多久）。
3. 截图或短录屏；最好打开 F1 调试信息一并截进去（状态、速度等）。
4. 帧率/刷新率与机器（例如 60 Hz 显示器、144 Hz、笔记本），以及是否改过 `UAL_EXTRAS`。
5. 严重程度：阻塞 / 明显 / 小瑕疵 / 手感建议。

## 测试

```bash
# 无头自动化测试（时间以物理 tick 计，不依赖墙钟），30/60/120 Hz 各跑一遍
for hz in 30 60 120; do
  godot --headless --fixed-fps $hz -s res://tests/run_tests.gd -- --hz=$hz
done
# 输出：RESULT|PASS/FAIL|名称|细节 、METRIC|名称|值 、SUMMARY|hz|pass|fail
```

当前结果（见 `tests/results/`）：30/60/120 Hz 均 112/112（core 模式，仓库默认；原 86 项 + Round 3 新增 6 项瞄准方向移动 + 2 项起停 + 2 项原地转身 + Round 4 新增 3 项：翻越/攀爬单帧跳变、180° 急转腿部间距、后退步态 + Round 5 新增 2 项：攀爬起身手臂、推箱子帧率无关 + Round 6 新增 1 项：推箱子时迈步而不是站着滑行 + Round 7 新增 5 项：后退→瞄准前进切换不下蹲、左右侧移手臂、推箱子双手扶箱、推箱子前倾 + Round 8 新增 5 项：推箱子腿/肘姿势、高箱/叠箱双手放箱面、叠箱一起推动、瞄准前进膝前伸、斜前方骨盆高度与站距）。本机 extras 模式（不随仓库发布）为 110/112：extras 自带的翻越/攀爬片段和攀爬起身手臂没有通过（`headless_*hz_local_extras.txt`）。

动画模式：仓库只含 CC0 Standard 片段（core 模式，翻越/攀爬为程序化拼接）。真实翻越/攀爬/转身片段来自第三方 Drawcall Market 转发的
Quaternius 付费级内容，许可证**存疑**，不提交；可在本机运行 `tools/fetch_drawcall.sh` + `tools/retarget_drawcall.gd --build`
生成 git 忽略的 `assets/animations/local/ual_extra.res`（extras 模式）。`UAL_EXTRAS=0` 强制 core 模式。详见 THIRD_PARTY.md。

```bash
# 可视化展示（必须非 headless，需要 X 显示；录制 avi，再用 ffmpeg 转 mp4）
DISPLAY=:17 godot --path . --rendering-driver opengl3 --fixed-fps 30 \
  --resolution 1280x720 --write-movie /tmp/showcase.avi -s res://tools/showcase.gd -- --shots=/tmp/shots
# 只跑部分段落：-- --shots=/tmp/shots --only=roll,vault,mantle
ffmpeg -i /tmp/showcase.avi -c:v libx264 -pix_fmt yuv420p showcase.mp4
# 重新构建角色/动画资源（需先下载原始包，见 THIRD_PARTY.md）
tools/fetch_quaternius.sh universal-base-characters /workspace/assets_raw/ubc
tools/fetch_quaternius.sh universal-animation-library /workspace/assets_raw/ual1
tools/fetch_quaternius.sh universal-animation-library-2 /workspace/assets_raw/ual2
godot --headless -s res://tools/build_character_assets.gd -- --src=/workspace/assets_raw/
```

## 目录

```
scenes/main.tscn                 主场景（环境/灯光/测试场/箱子/玩家/HUD）
scenes/player.tscn               玩家（CharacterBody3D + 灰盒模型 + 相机架）
scripts/player/player_controller.gd   运动状态机与全部运动学
scripts/player/step_solver.gd         上台阶扫掠求解
scripts/player/character_animator.gd  骨骼角色：AnimationTree 状态机、步幅匹配、seek 动作、手部 IK、姿态修改器
scripts/player/graybox_body.gd        旧灰盒人形（不再使用）
assets/characters/ubc_male/           UBC 男性角色（CC0，构建产物）
assets/animations/ual_clips.res       UAL1/2 Standard 动画片段（CC0，构建产物，根运动已去除）
assets/animations/local/              （git 忽略）本机可选 extras 片段库
assets/licenses/                      原始许可证文本
tools/build_character_assets.gd       资源构建（glTF→.scn/.res，重定向、去根运动、纹理）
tools/fetch_quaternius.sh             从 itch.io 免登录下载 $0 包
scripts/camera/camera_rig.gd          第三人称相机架
scripts/level/course_layout.gd        测试场尺寸常量（测试与关卡共用）
scripts/level/graybox_course.gd       测试场生成
scripts/hud.gd                        HUD
tests/run_tests.gd                    自动化测试（112 项）
tools/showcase.gd                     可视化自动驾驶展示 + 截图
```

最新楼梯与攀爬连续性修复及前后验收：见 [MOTION_CONTINUITY_REPORT.md](MOTION_CONTINUITY_REPORT.md)。
