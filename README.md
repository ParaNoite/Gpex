# Gpex — Apex Source Movement Sandbox (Godot 4)

一个基于 **Godot 4** 搭建的类 **Apex Legends（魔改起源引擎）** 身法物理控制器与测试沙盒，包含可操作小人（支持第一/第三人称切换）、身法测试地图与实时遥测 HUD。

> **当前版本**：`v0.2` — 已完成从 TF|2 偏爽滑原型向 **真实 Apex Legends 物理手感** 与 **模块化 FPS 移动框架** 的重构（严格平地滑铲摩擦 + 死滑惩罚 + 跳跃疲劳 + 疲劳蹬墙跳 + 校准空中加速/Lurch）。

## 快速运行

1. 使用 **Godot 4.3+**（Forward+ 渲染器，项目当前配置为 4.6 特性集）打开本项目根目录下的 [`project.godot`](project.godot)。
2. 按 `F5` 运行主场景 `res://scenes/test_map.tscn`。

## 键位设置

| 功能 | 主按键 | Alternate（身法副键） | 说明 |
| :--- | :--- | :--- | :--- |
| 移动 | `W` `A` `S` `D` | **鼠标前滚轮 (`Wheel Up`) = 前进** | 空中搓前滚轮触发 Apex Lurch / Tap-Strafe |
| 跳跃 | `Space` | **鼠标后滚轮 (`Wheel Down`) = 跳跃** | 落地输入缓冲，便于 B-Hop 与蹬墙跳 |
| 切换蹲 / 滑铲 | `C` | — | 切换蹲姿态；高速状态下进入滑铲，起跳自动解除切换蹲 |
| 长按蹲 / 滑铲 | `Ctrl` | — | 按住蹲/滑铲，松开自动起身（带头顶碰撞检测） |
| 走 / 跑切换 | `Shift` | `F1` 开关自动冲刺 | 默认开启自动冲刺（按住 Shift 静步） |
| 视角切换 | `V` | — | 第一人称 ↔ 第三人称（观察小人滑铲/跳跃姿态） |
| 重置 / 帮助 / 鼠标 | `R` / `H` / `Esc` | — | 重置出生点 / 隐藏 HUD 提示 / 解锁鼠标 |

## 已实现特性（v0.2）

- **模块化 FPS 移动配置（`ApexMovementConfig`）**：所有物理参数抽离为独立 `Resource`，并提供运行时 `speed_multiplier` / `jump_multiplier` 与移动事件信号（`jumped` / `landed` / `slide_started` / `dead_slide_triggered` / `wall_bounced`），便于后续接入武器、瞄准与英雄技能。
- **120Hz 魔改起源引擎基础移动**：`Accelerate` + `ApplyFriction` 地面模型与贴近 Apex 的受限裸空中加速（`air_accel = 14.0`），配合 0.45s Lurch 窗口与前滚轮 Tap-Strafe。
- **严格 Apex 滑铲与死滑（Dead Slide）**：
  - 平地高滑铲摩擦（`slide_flat_friction = 1.65` + 线性阻力 `1.35`），平地滑铲约 0.85s 迅速掉回蹲速，强调滑铲跳节奏；
  - 冷却内（`1.75s`）或速度不足（`< 248 UPS`）强行下蹲触发 **死滑**，直接进入高摩擦蹲伏并丢速；
  - 下坡自动降低有效摩擦并叠加斜坡重力加速，上坡快速终止；滑铲期间仅支持侧向微调转向。
- **Apex 跳跃疲劳（Jump Fatigue）与疲劳蹬墙跳（Fatigue Wall-Bounce）**：
  - 连续起跳按 `1.0 → 0.78 → 0.62 → 0.50` 衰减起跳初速度（高度衰减至 ~61% / ~38% / 25%），落地静止/不跳约 `1.15s` 恢复；
  - 疲劳状态下的平地连跳附带轻微水平掉速（`0.94`），杜绝 TF|2 式平地无限加速连跳；
  - 支持在跳跃疲劳状态下贴墙触发 **疲劳蹬墙跳**（无需助跑滑铲即可满高度弹墙，并重置滑铲冷却）。
- **实时身法 HUD**：显示 UPS / m/s 速度、状态（含 `DEAD SLIDE!` / `FATIGUE BOUNCE`）、Lurch 窗口、滑铲冷却、跳跃疲劳等级/恢复条及按键/滚轮实时可视化。

## 目录结构

- `docs/`：项目立项文档（[`DESIGN.md`](docs/DESIGN.md)）与 Apex 身法物理规格调研（[`MOVEMENT_SPEC.md`](docs/MOVEMENT_SPEC.md)）
- `scenes/`：[`player.tscn`](scenes/player.tscn)（可操作小人）与 [`test_map.tscn`](scenes/test_map.tscn)（身法测试场）
- `scripts/`：[`movement_config.gd`](scripts/movement_config.gd)（模块化物理配置）、[`apex_player.gd`](scripts/apex_player.gd)（核心控制器）、[`hud.gd`](scripts/hud.gd)（HUD）、[`jump_pad.gd`](scripts/jump_pad.gd)（弹跳垫）
- `shaders/`：[`dev_grid.gdshader`](shaders/dev_grid.gdshader)（起源风格世界空间网格着色器）
- `project.godot`：项目配置与完整键位映射（120Hz 物理步长）

## 后续迭代方向

详见 [`docs/DESIGN.md`](docs/DESIGN.md) 与 [`docs/MOVEMENT_SPEC.md`](docs/MOVEMENT_SPEC.md)：
- [x] 大幅提高平地滑铲摩擦力，补齐“死滑（Dead Slide）”机制
- [x] 实现 Apex 跳跃疲劳（Jump Fatigue）衰减、恢复窗口与疲劳蹬墙跳
- [x] 校准空中加速 / B-Hop 衰减与 Lurch 手感，抽离模块化 `ApexMovementConfig`
- [ ] 进阶身法与战斗框架扩展（爬墙/翻越、Superglide、武器状态速度修饰器）
