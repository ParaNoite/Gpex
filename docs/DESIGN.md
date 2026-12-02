# Gpex — 项目立项与设计文档

## 1. 项目定位

**Gpex** 是一个基于 **Godot 4 (Forward+)** 搭建的 **类 Apex Legends（魔改起源引擎 / r5）身法物理引擎与可操作测试沙盒**。

项目核心目标不是复刻通用 Source / Titanfall 2 的“低摩擦滑冰 + 无限连跳”，而是精准还原 **Apex Legends 特有的魔改起源引擎手感**：
- 爆发强、但平地衰减快、强依赖节奏与斜坡的 **Apex 滑铲**；
- 存在明确衰减惩罚、同时又能衍生出疲劳蹬墙跳（Fatigue Wall-Bounce）等高阶技巧的 **跳跃疲劳（Jump Fatigue）**；
- 围绕 **前滚轮前进（Tap-Strafe / Lurch）** 与 **后滚轮跳跃（B-Hop / Wall-Bounce）** 构建的 PC 身法操控体系；
- 可视化小人（1P/3P 切换）与实时遥测 HUD，便于直观调试每一项物理参数与身法窗口。

---

## 2. 现状评估（v0.1 原型 vs 真实 Apex）

当前 `v0.1` 原型已经跑通了基础控制、1P/3P 切换、Lurch 变向、滑铲坡度加速、蹬墙跳、弹跳垫与 HUD，但整体手感更偏向 **Titanfall 2 / 标准 Source**：

| 维度 | 当前 v0.1 原型（偏 TF\|2） | 真实 Apex Legends 特性 | 差距说明 |
| :--- | :--- | :--- | :--- |
| **平地滑铲摩擦** | `slide_friction = 0.85`，平地可滑极远 | 平地滑铲摩擦力显著更高，初段爆发后快速衰减至蹲速 | 当前平地滑铲像“溜冰”，缺乏 Apex 必须卡点滑铲跳的节奏感 |
| **滑铲冷却 / 死滑** | 仅冷却初速度爆发，仍保持低摩擦滑行 | 冷却未好或速度不足会触发 **死滑（Dead Slide）**，直接变蹲并迅速丢速 | 缺乏死滑惩罚与冷却重置机制（如爬墙/蹬墙重置） |
| **跳跃疲劳** | **未实现**，可无限全高度连跳 | 连续起跳触发 `Anti-MultiJump` 疲劳，跳高大幅衰减（且影响疲劳蹬墙跳） | 缺少短时间连续跳跃衰减与恢复窗口 |
| **空中加速与连跳** | `air_accel = 28.0`，B-Hop 几乎零丢速 | 裸空中加速受限，平地 B-Hop 会逐跳掉速，核心转向依赖 0.4~0.5s Lurch 窗口 | 当前 B-Hop 过于轻松，偏 TF\|2 滑跳手感 |
| **进阶身法** | 仅基础蹬墙跳与 TS | 疲劳蹬墙跳（Fatigue Bounce）、爬墙与 SG（Superglide）、滑铲取消等 | 待按需求分阶段规划 |

---

## 3. 目录结构规划

```text
Gpex/
├── project.godot          # Godot 4 项目配置与输入映射 (120Hz 物理帧)
├── README.md              # 项目说明与快速上手
├── .gitignore             # Git 忽略规则（忽略 .godot/ 缓存等）
├── .gitattributes         # 跨平台换行符规范
├── docs/                  # 立项文档与身法物理规格
│   ├── DESIGN.md          # 本文档：立项定位、现状评估与路线图
│   └── MOVEMENT_SPEC.md   # Apex vs TF|2 物理机制调研与参数对照表
├── scenes/                # 场景文件
│   ├── player.tscn        # 可操作小人（碰撞体、1P/3P 相机、动作模型、HUD）
│   └── test_map.tscn      # 身法测试场（滑铲道、斜坡、蹬墙走廊、TS 柱子、弹跳垫）
├── scripts/               # 核心 GDScript 逻辑
│   ├── apex_player.gd     # 魔改起源引擎角色控制器
│   ├── hud.gd             # 实时速度/状态/Lurch/冷却/按键 HUD
│   └── jump_pad.gd        # 弹跳垫组件
└── shaders/               # 视觉与测试材质着色器
    └── dev_grid.gdshader  # 起源引擎风格世界空间网格着色器
```

---

## 4. 里程碑规划（草案）

- **Phase 0（已完成）**：基础原型搭建（120Hz 物理、双滚轮键位、1P/3P 小人、测试场、HUD、Git 仓库初始化）。
- **Phase 1（下一步核心）**：**从 TF|2 转向真实 Apex 手感**
  - 重构平地/斜坡滑铲摩擦曲线与死滑（Dead Slide）机制；
  - 实现跳跃疲劳（Jump Fatigue）衰减曲线、恢复时间与 HUD 疲劳指示；
  - 校准空中加速、B-Hop 速度衰减与 Lurch 转向手感。
- **Phase 2（进阶身法，视需求确认）**：
  - 爬墙（Climb / Mantle）与翻越；
  - 疲劳蹬墙跳（Fatigue Wall-Bounce）；
  - Superglide（超级滑铲跳）与常见高阶身法（Neo-Strafe / Ras-Strafe 等验证）。
- **Phase 3（测试场与调参体验）**：
  - 参数预设切换（如 Apex 原版预设 vs 爽快娱乐预设）与运行时调参面板；
  - 针对新身法扩建测试场区域（SG 矮箱、疲劳墙、标准靶场距离标尺等）。
