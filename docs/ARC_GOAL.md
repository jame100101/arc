# ARC — 首个完整单人版本
用户采用的完整任务书：2026-11-20 13:19 UTC 随「按照以上要求执行」附上的 533 行《Pasted text.txt》。以下是执行索引，不降低原验收范围。

- 仓库 `jame100101/arc`，开发分支 `development/arc-campaign`。起点 `6c9da17707d97be3aebe5f1894e6d72711e9a91c`，即 v0.0 私有预发布；不动 main、v0.0、已有发行包和历史。
- 现有 Godot 4.6.3 工程；基于松林溪谷的单人第三人称 PvE 战术动作，不重写工程或换引擎。保留训练场、默认穿裤人类/机械骨骼选择、原镜头/输入、装备、背包、动作与现有有效声音。
- 正常入口完成出击准备、角色与任务选择、局内探索/战斗/拾取、撤离或失败/放弃、真实结算、跨进程恢复、再次出击与最终收尾；目标 6 个连续主任务、至少 3 种目标结构、4 个有用途地点、可选高风险目标，首轮约 60–120 分钟由试玩校核。
- 至少 3 种行为实质不同的敌人、至少 3 种手感与用途不同的远程武器；原单手近战/盾/护甲有效且不复活废弃双持。动作验收包含原抬臂过肩收枪、握持、拾取、换弹、挂点和多视角慢放。
- 统一地景/角色/材质/灯光，主路线实走验证碰撞、导航与镜头。Windows 目标 i5‑12490F/RX 7700 XT 1440p 高画质约 60 FPS；M2 保兼容；没有目标机实测不填通过。
- 保留 ARC_UI_VISUAL_RULES.md 的无装饰大框/横带/顶边高光/深色痕迹约束。冻结当前菜单、设置、HUD、背包布局和风格；新增任务/结算/成长使用现有控件和轻量排版。1280×720、1280×800、1920×1080、2560×1440 同场对照。
- 任务/背包/伤害沿用现有权威；长期存档与局内状态分离，考虑版本、损坏/写入失败、重复结算和隔离测试。
- 最终门槛：同提交正式入口、完整局和失败重试连续录像、关键动作、多分辨率 UI、稳定性、目标硬件证据和带校验的各支持平台预发布。未过关键验收不报版本完成，不覆盖 v0.0，不改变仓库可见性或素材许可。

## Menu and mission handoff refinement (2026-11-27)
- User-requested exception to the menu layout freeze: compact and align the front menu, pause settings and settlement; use concise Chinese, existing transparent controls, and no decorative frames, dark top strips or top-edge accents. This does not lift the freeze on unrelated gameplay HUD or inventory.
- A successfully saved mission may expose an explicit Next control. On consecutive first clears, it should open the next main mission directly in the same game process, with a short animated transition hiding load/spawn and preserving earned receipts. Main menu return remains available. The optional side operation is an explicit separate choice, not an automatic sequel. Preserve loading/recovery and save-failure gates.
