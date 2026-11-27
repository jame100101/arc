# THIRD_PARTY — 参考来源与许可证

本项目代码全部为独立编写。下方“代码/思路参考”中的项目仅作为**思路参考**（阅读其方法与公开说明），未复制代码或资源。所有参考项目均为 MIT 许可证（2026-11-02 通过 GitHub API 核对）。

## 代码/思路参考

| 来源 | 许可证 | 参考内容 |
|---|---|---|
| Godot 官方文档：CharacterBody3D、PhysicsServer3D.body_test_motion、Physics interpolation、Movie Maker — https://docs.godotengine.org/en/stable/ | CC BY 3.0（文档） | API 语义、`floor_max_angle`、`body_test_motion`、物理插值、`--write-movie` |
| Jeh3no/Godot-Advanced-State-Machine-First-Person-Controller — https://github.com/Jeh3no/Godot-Advanced-State-Machine-First-Person-Controller | MIT | 状态机划分方式（行走/冲刺/蹲/滑铲/跳跃）、coyote/buffer 的组织 |
| Jeh3no/Godot-Simple-State-Machine-First-Person-Controller — https://github.com/Jeh3no/Godot-Simple-State-Machine-First-Person-Controller | MIT | 同上（简化版） |
| PantheraDigital/GodotCharacterStep — https://github.com/PantheraDigital/GodotCharacterStep | MIT | 用 `body_test_motion` 做上抬-前移-下落的台阶检测思路 |
| Andicraft/stairs-character — https://github.com/Andicraft/stairs-character | MIT | 扁平圆柱碰撞体 + 下楼梯吸附的思路 |
| bearlikelion/SUCC (SurfsUp Character Controller) — https://github.com/bearlikelion/SUCC | MIT | 台阶/坡度处理与相机平滑的组织方式 |

关于 ARC Raiders：只参考其公开可观察的移动表现（重量感、冲刺蓄速、翻越/攀爬的节奏），本项目不包含其任何代码、资源，也不声称了解其内部实现。

## 美术资源（Round 2，已提交到仓库）

| 资源 | 来源 URL | 许可证 | 仓库中的形式 |
|---|---|---|---|
| Universal Base Characters [Standard]（Quaternius）— 使用 `Superhero_Male_FullBody.gltf`（Godot - UE 版，65 骨 UE 命名骨架）| https://quaternius.itch.io/universal-base-characters （作者站 https://quaternius.com）| CC0 1.0（原文：`assets/licenses/Quaternius_UBC_License.txt`）| 构建产物 `assets/characters/ubc_male/ubc_male.scn` |
| Universal Animation Library [Standard]（Quaternius）— `UAL1_Standard.glb` | https://quaternius.itch.io/universal-animation-library | CC0 1.0（`assets/licenses/Quaternius_UAL1_License.txt`）| `assets/animations/ual_clips.res` 中的片段 |
| Universal Animation Library 2 [Standard]（Quaternius）— `UAL2_Standard.glb` | https://quaternius.itch.io/universal-animation-library-2 | CC0 1.0（`assets/licenses/Quaternius_UAL2_License.txt`）| 同上 |

- 获取：三个包在 itch.io 上是“自愿付费，可 $0 下载”，`tools/fetch_quaternius.sh` 用 itch 的公开下载流程（csrf token → download_url）免登录下载，未付费。原始 zip/glb **未提交**（体积原因；许可证本身允许再分发）。
- 构建：`tools/build_character_assets.gd` 读取原始 glTF/GLB，烘焙网格+骨架为 `.scn`，把使用的 19 个片段（Idle、Walk、Jog_Fwd、Sprint、Crouch_Idle、Crouch_Fwd、Jump_Start、Jump、Jump_Land、Roll、Push、A_TPose、Slide_Start、Slide、Slide_Exit、ClimbUp_1m、NinjaJump_Start/Idle/Land）写入 `.res`；只保留骨骼旋转和按身高比例缩放的盆骨位置，**丢弃根运动**；纹理用 `PortableCompressedTexture2D` 并设置 `keep_compressed_buffer = true`（否则保存为 .scn 后纹理丢失）。
- 片段的使用方式见 MOVEMENT_SPEC §9。

### 候选比较（如实）

| 候选 | 结论 |
|---|---|
| Mixamo（Adobe）| **阻塞**：https://www.mixamo.com/ 需要 Adobe 账号登录，无法用 curl 获取；且其条款不允许把独立的角色/动画文件再分发到公开仓库。未使用、未提交任何 Mixamo 文件。 |
| Quaternius UBC + UAL1/UAL2 | **采用**：CC0、写实比例的人形、标准 UE 骨架（角色和动画是同名同层级的 65 骨骨架；UBC 腿更长（盆骨静止高 0.949 vs 0.917 m），构建时只保留旋转并按腿长比例缩放盆骨轨道）、动画覆盖 idle/走/跑/冲刺/蹲/跳/落地/翻滚/滑铲/攀爬。 |
| 旧的程序化灰盒人形（本仓库）| 被替换：方块肢体、程序化姿态，不满足“真人感”要求。 |

已知资源缺口（CC0 Standard 包中没有，靠程序化补偿，见 MOVEMENT_SPEC §9）：专门的起步/停步/原地转身/侧移片段、真正的翻越（vault）片段、真正的攀上台沿（mantle）片段。翻越/攀爬是用 `ClimbUp_1m`（爬坡循环）+ `NinjaJump_Idle` 收腿姿态 + 手部 IK + 视觉根偏移拼出来的。

## Round 3：Drawcall Market 片段的许可证核查（2026-11-03，结论：**存疑 → 不提交**）

Round 3 前期（提交 `9e0060c`）把 Drawcall Market（https://market.drawcall.ai）上的 14 个 Quaternius 单片段
重定向后烘焙进了 `assets/animations/ual_clips.res`，并把它们记为“UAL2 Source，CC0”。本轮重新核查后的结论：

| 核查项 | 发现（来源） |
|---|---|
| 片段归属 | zip 内 README 自述：safety-vault-root-motion、climb-up-2m-root-motion、turn180-*、walk-l/right/bwd-loop 为 “Universal Animation Library **2 Source**”；climb-ledge、jog-fwd/left/right/bwd-loop、turn90-l/right 为 “Universal Animation Library **Pro**”（UAL1）。旧文档把它们全记成 “UAL2 Source”，**记错了**。 |
| 在作者处的级别 | 都不在免费的 Standard 包里，属于付费级（itch.io 上 UAL1 `[Source].zip` 需付 $14.99 以上；UAL2 同理）。 |
| 作者声明的许可证 | itch.io 包页面写 “Free to use … (CC0 License)”，Asset license 栏为 CC0 1.0（https://quaternius.itch.io/universal-animation-library 、…/universal-animation-library-2，2026-11-03 查看）。 |
| 作者的新许可证 | Quaternius Asset License (QAL) v1.0（https://quaternius.com/license.html ，最后更新 2026-08-28）**禁止把资源本身（含修改后）作为资源再分发**，并称“无论从哪个站点/平台获得”均适用；第 7 条称只适用于此后发布的资源、不溯及既往。UAL1 v3.0（2026-06-16）、UAL2 v2.2（2026-09-28）都在更新。 |
| 再分发者 | Drawcall Market 是与作者无明确关系的第三方，免登录免费提供付费级单片段并标注 CC0；无法核实其获得的是哪个版本、在哪个许可证下发布。 |

**结论：存疑（doubtful）。** 作者的包页面写 CC0，按 CC0 这些片段本可再分发；但它们是付费级内容，经身份不明的第三方
免费转发，版本与 QAL 生效日期的先后关系无法核实，旧文档对来源的记录也有误。按任务规则“存疑就不提交原始文件，只保留获取脚本”：

- `assets/animations/ual_clips.res` 已恢复为只含 CC0 **Standard** 片段的版本（与 `c9e8228` 相同）。
- 本机可选：`tools/fetch_drawcall.sh` 下载 → `tools/retarget_drawcall.gd --build` 写入 **git 忽略** 的
  `assets/animations/local/ual_extra.res`。存在该文件时动画器自动启用 “extras” 模式（真实翻越/攀上台沿片段），否则用
  “core” 模式（只用 Standard 片段，程序化翻越/攀爬）。`UAL_EXTRAS=0` 强制 core 模式。两种模式都跑满 86 个测试。
- 删除了 `assets/licenses/Quaternius_UAL2_Source_via_Drawcall.txt`（它把片段错误地描述为全部 UAL2、并断言可再分发）。
- **历史问题与处理决定（仓库所有者，2026-11-03）**：已推送的提交 `9e0060c` 中的 `ual_clips.res` 仍包含这些片段的烘焙数据。
  **不改写历史**；PR #1 **必须以 squash merge 方式合并**——squash 后进入 `main` 的只有分支最终状态（不含这些烘焙数据），
  `9e0060c` 不会出现在 `main` 的历史里。**不要用普通 merge 或 rebase merge 合并 PR #1。**
- 如需正式使用这些片段：直接向 Quaternius 购买 Source/Pro 包，并按购买时附带的许可证决定能否把烘焙结果放进公开仓库。

Round 4 新增的派生片段（`roll_tuck`、`walk_bwd`/`jog_bwd`/`sprint_bwd`，见 `scripts/player/roll_authoring.gd`、
`scripts/player/backward_gait.gd`）只在运行时、在内存中由已提交的 CC0 Standard 片段计算出来，没有引入新的第三方数据，也不读取 extras。

Round 5 新增的瞄准移动片段（`aim_fwd`/`aim_bwd` 与 6 个侧移/斜向交叉步片段，见 `scripts/player/strafe_gait.gd`）同样是派生数据：
运行时在内存中由已提交的 CC0 Standard 走/慢跑片段（及其派生的后退片段）计算（相位对齐混合 + 双骨 IK 重定向），不入库、不引入新的第三方数据。

Round 6：`aim_fwd`/`aim_bwd` 改为与侧移相同的方式由 CC0 前进/后退片段重新摆姿（支撑脚沿移动反方向扫过、双骨 IK），
斜后方片段改用后退片段为底；侧移/斜向片段增加髋部反向转动。仍然只在运行时内存中计算，不入库、不引入新的第三方数据。
推箱子特写只改了展示脚本与动画速度来源，没有新资源。**提醒：PR #1 仍然只能 squash merge（见上文 `9e0060c` 说明）。**

Round 7：后退步幅、瞄准切换、侧移上身摆动和推箱子手臂 IK / 前倾都是对已提交 CC0 片段的运行时程序化修改，
不入库、不引入新的第三方数据或资源；另外提交了 `tools/*.uid`（Godot 生成的资源 ID，不是第三方内容）。**提醒：PR #1 仍然只能 squash merge（见上文 `9e0060c` 说明）。**

Round 8：推箱子姿势（蹲走混合、网格后移、肘部 IK）、高箱/叠箱手放箱面、斜前方与瞄准前进的步态参数都是对已提交 CC0 片段的运行时程序化修改，
不入库、不引入新的第三方数据或资源。**提醒：PR #1 仍然只能 squash merge（见上文 `9e0060c` 说明）。**

Standard 包（UBC、UAL1 Standard、UAL2 Standard）的结论不变：CC0，直接从作者的 itch.io 页面以 $0 获得。

## 2026-11-05：Wenrexa BIG UI Minimalism 参考预览

- 作者：Wenrexa。作者产品页：https://wenrexa.itch.io/bigui 。作者页面当前的 Asset license 标为 Creative Commons Attribution 4.0 International：https://creativecommons.org/licenses/by/4.0/ 。核查日期：2026-11-05。
- 该页面同时说明部分高质量能力/物品徽章（例如蔬菜、水果等）被排除、另行售卖。因此不能据主页面标签断言预览图中所有插图、头像或地图的具体再分发范围已经确认。
- 用户提供并指定使用作者原始预览。`assets/ui/wenrexa/reference-atlas.jpg` 来自此前的背包预览，仅用于物品/货币插图；`assets/ui/wenrexa/field-reference/*.png` 来自本轮用户提供的 2048×1173 组件预览。没有购买、下载或声称持有作者独立付费 PSD/源资源包。
- 版本4修改：裁出头像/红蓝条/等级角标并加透明轮廓；裁出示例地形，去掉静态示例标记以免误当真实目标，再用程序绘制真实方向锥、玩家与任务标记；红白小符号来自该预览的裁切。所有组件的布局、输入、场景状态、任务和背包代码由本工程实现。
- 来源资产保留 Wenrexa 归属。版本4曾将预览头像、HP/MP/等级与地形标为示例。版本5保留参考头像和符号，原生红蓝条读取真实FieldVitals，圆图共享当前World3D实时渲染；旧整组条图与示例地形仅保留为历史参考，不作为当前运行数据源。没有声称官方源素材或逐像素一致成品。
- 当前三种桌面导出排除未使用的预览头像、旧整组状态图和示例地形；这些文件仅留作源码历史参考。三个地图标记、示例货币、两个展示环位，以及所有示例网格物品及拖拽预览现已改为原创图形；三种桌面导出均排除旧背包图集及地图预览裁片。旧图仅为源侧历史参考，不因此授予再分发许可。
- 此交付按用户授权存入其私有原型仓库 `jame100101/arc`，不公开、不扩大访问。具体图片许可范围仍未完全确认；在公开发布、商用分发或单独再分发这些图片前，需先取得覆盖这些具体图片的许可证明，或换成独立制作/有明确许可的资源。私有仓库可见性不等于已获得公开再分发权。

## 2026-11-06：野战护甲

`scripts/game/armor_visual.gd` 中的胸甲、背甲、肩甲、护腹、织带和材质均为本轮独立编写的 Godot 原生几何，没有采用第三方护甲资产。继续使用既有 Quaternius UBC 角色及 CC0 Standard 动画。未下载新的付费或许可存疑的资产。


### 九部位扩展

新增 `armor_upper_visual.gd` 的头盔、左右指节护手和 `armor_lower_visual.gd` 的腰带、双腿护甲、分节战靴均为原创原生几何，未引入第三方资产。九槽 UI 图标同样由代码独立绘制。按现有 UBC 骨架尺寸挂接，继续只使用 CC0 Standard 动画；Wenrexa 原预览图的许可限制保持不变。


## 本轮冷兵器系统

`scripts/game/melee_*.gd` 与 `scripts/player/melee_pose_modifier.gd` 的四类武器几何、材质、轨迹和上半身握持/攻击动作均为本项目本轮独立编写。没有下载或重新分发新的第三方战斗模型/动作。继续使用上述已存在的 Quaternius CC0 基础角色和步行动画，未启用许可存疑的 optional extras。研究参考 KayKit 官方 CC0 武器与动画资源页面，但交付不包含其素材。详见 MELEE_SYSTEM_REPORT.md。


## 2026-11-06：近战动作改进

本轮实际下载、解析并试放了作者官方的Quaternius UAL1/UAL2 Standard和KayKit Character Animations Free1.1。原包许可证都为CC0。`assets/animations/melee_cc0.res` 是UAL旋转片段在UBC65骨上的60Hz重采样；`kaykit_melee_cc0.res` 是KayKit23骨到UBC65骨的显式映射重定向。原许可证与带SHA256的来源记录保留于 `assets/licenses/`，详情见 `MELEE_MOTION_REPORT.md`。

只认可本次已核验原包的CC0文本及对应二进制，不延伸到Quaternius后续QAL内容、付费Source/Pro经未知来源重分发的版本，亦未引入Kevin/Mixamo动画。两手短柄修正、10关键帧武器曲线和握持/身体代理修正为本项目原创代码。

## 发行包使用的地景与声音

- **Pine Forest（Poly Haven）**：采用其 CC0 森林地景，游戏内不包含网站示例图。见 [作品页](https://polyhaven.com/collections/pine_forest)、[许可](https://polyhaven.com/license)及 [源归档收据](docs/validation/pine-integration/SOURCE_RECEIPT.json)。发行包把收据放在 `licenses/Pine-Forest-SOURCE_RECEIPT.json`。
- **Rifle Gun Shot 02（LilMati）**：采用作者提供的 CC0 公开音频预览转换的 WAV。见 [原音频](https://freesound.org/people/LilMati/sounds/484036/)和 [来源记录](assets/licenses/rifle-gun-shot-02-PROVENANCE.md)。发行包把来源记录放在 `licenses/rifle-gun-shot-02-PROVENANCE.md`。
