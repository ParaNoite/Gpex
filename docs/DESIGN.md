# Gpex — 项目立项与设计文档

## 1. 项目定位

**Gpex** 是一个基于 **Godot 4 (Forward+)** 搭建的 **自研 FPS 底层移动框架（对标 Apex Legends 魔改起源引擎 / r5 手感）** 及配套身法测试沙盒。

项目核心目标：
- **手感精准对标 Apex Legends**：区分于 Titanfall 2 / 经典 Source 的“低摩擦滑冰 + 无限连跳”，严格还原平地高滑铲摩擦与死滑（Dead Slide）、跳跃疲劳（Jump Fatigue）与疲劳蹬墙跳（Fatigue Wall-Bounce），以及受限裸空速 + 0.45s Lurch/Tap-Strafe 体系；
- **面向后续战斗/武器/技能的模块化架构**：将物理配置抽离为独立 `ApexMovementConfig` Resource，预留 `speed_multiplier` / `jump_multiplier` 运行时修饰器与移动事件信号，便于后续扩展持枪/收枪、ADS、英雄位移技能与音效/动画状态机；
- **可视化调试沙盒**：自带 1P/3P 可操作小人、测试场与实时遥测 HUD，便于直观验证物理手感与参数曲线。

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

## 4. 里程碑规划

- **Phase 0（已完成）**：基础原型搭建（120Hz 物理、双滚轮键位、1P/3P 小人、测试场、HUD、Git 仓库初始化）。
- **Phase 1（已完成 — v0.2）**：**从 TF|2 转向真实 Apex 手感 + 模块化重构**
  - 抽离 `scripts/movement_config.gd` (`ApexMovementConfig` Resource) 及运行时修饰器/信号接口；
  - 重构平地/下坡/上坡滑铲摩擦曲线、侧向转向限制与死滑（Dead Slide）机制；
  - 实现跳跃疲劳（Jump Fatigue）衰减曲线、落地恢复计时、疲劳蹬墙跳（Fatigue Wall-Bounce）与 HUD 疲劳遥测；
  - 校准空中加速（`air_accel: 28 -> 14`）、疲劳 B-Hop 掉速与 Lurch 转向手感。
- **Phase 2（后续规划）**：
  - 爬墙（Climb / Mantle）与翻越 + 爬墙重置疲劳/滑铲冷却；
  - Superglide（超级滑铲跳）；
  - 接入武器状态（持枪/收枪/ADS 移速修饰）与英雄技能接口示例。
