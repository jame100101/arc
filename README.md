# ARC：单手剑打击感修订

本版继续改进单手剑：更明确的重心蓄力、随挥收招、真实接触顿挫和训练靶受击反馈。保留斧、矛、盾，以及原行走、奔跑、蹲行、坐姿滑铲、完整翻滚和攀爬。双持和双手共握仍已撤下，继续保持无声。

本轮修改、测试结果及限制见 [单手剑打击感报告](SWORD_IMPACT_REPORT.md)。新视频可用 tools/record_sword_impact.sh PROJECT NEW_OUTPUT_DIR 复现：真实场景中的脚本输入、正常速度、无音轨，镜头与起始定位均有画面标注。

Godot **4.6.3 stable**。打开本目录 project.godot，按 F5 进入场景。验证使用 UAL_EXTRAS=0。

## 当前操作

- E 拾取；1／2／3 选择剑／斧／矛，4 操作盾。
- 鼠标左键攻击／连击，右键格挡，F 收起，T 训练，Tab 背包。
- 副手剑物品及 X／5／中键双持操作已移除。
- 原移动和翻滚、滑铲、攀爬控制未改，见 [移动说明](MOVEMENT_SPEC.md)。

## 撤下双持的前轮验证

- [撤下双持的评审及参考来源](DUAL_REMOVAL_REVIEW.md)：实际试验了 KayKit 的三段 CC0 双持动画，没有把不合适的重定向试验加入游戏。
- [保留原动作说明](RETAINED_MOVEMENT_REPORT.md)。
- [本次验证范围和结果](verification/RETAINED_MOVEMENT_VERIFICATION.md)。
- 新视频复现：tools/record_retained_actions.sh PROJECT NEW_OUTPUT_DIR。它使用真实场景中的脚本输入，不是真人操作；镜头、起始定位和全套护甲设置有画面标注。

本版不宣称所有原有动作或接触都已完美修复。原攀爬手／颈附近的接触仍属保留动作的已知限制。约 5 毫米的后侧护甲边缘收窄为独立的外观修正，不改骨骼动作。

## 历史资料

[此前双剑版本 README](docs/history/README_DUAL_C16A0CF.md)、DUAL_SWORDS_REPORT.md、DUAL_SWORDS_TECHNICAL_NOTES.md 和旧双剑测试／录制工具只保留为历史源码；其中双剑操作、通过项和旧结论不适用于当前版本。当前单手剑验收以 [本轮报告](SWORD_IMPACT_REPORT.md) 为准；撤下双持阶段的结果保留为历史记录。
