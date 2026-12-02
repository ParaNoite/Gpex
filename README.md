# Gpex — Apex Source Movement Sandbox (Godot 4)

一个基于 **Godot 4** 搭建的类 **Apex Legends（魔改起源引擎）** 身法物理控制器与测试沙盒，包含可操作小人（支持第一/第三人称切换）、身法测试地图与实时遥测 HUD。

> **当前版本**：`v0.1` 原型（已跑通核心起源引擎移动、双滚轮键位、滑铲、Lurch/TS、蹬墙跳与弹跳垫；正在向更还原 Apex Legends 的高滑铲摩擦、死滑与跳跃疲劳机制迭代）。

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

## 已实现特性（v0.1）

- **120Hz 起源引擎基础移动**：`Accelerate` + `ApplyFriction` 地面模型与经典空中加速（Air Strafing）。
- **Apex Lurch 与 Tap-Strafe**：起跳后开启 Lurch 窗口，配合前滚轮前进脉冲实现 90°/180° 空中急转向。
- **滑铲与斜坡物理**：冲刺入滑加速、下坡重力切向加速、滑铲跳动量保留与低矮通道头顶碰撞检测。
- **蹬墙跳（Wall-Bounce）与弹跳垫（Jump Pad）**：支持空中贴墙法线弹射与普通/滑铲双模式弹跳垫。
- **实时身法 HUD**：显示 UPS / m/s 速度、当前状态、Lurch 窗口条、滑铲冷却条及实时按键/滚轮输入可视化。

## 目录结构

- `docs/`：项目立项文档（[`DESIGN.md`](docs/DESIGN.md)）与 Apex 身法物理规格调研（[`MOVEMENT_SPEC.md`](docs/MOVEMENT_SPEC.md)）
- `scenes/`：[`player.tscn`](scenes/player.tscn)（可操作小人）与 [`test_map.tscn`](scenes/test_map.tscn)（身法测试场）
- `scripts/`：[`apex_player.gd`](scripts/apex_player.gd)（核心控制器）、[`hud.gd`](scripts/hud.gd)（HUD）、[`jump_pad.gd`](scripts/jump_pad.gd)（弹跳垫）
- `shaders/`：[`dev_grid.gdshader`](shaders/dev_grid.gdshader)（起源风格世界空间网格着色器）
- `project.godot`：项目配置与完整键位映射（120Hz 物理步长）

## 后续迭代方向

详见 [`docs/DESIGN.md`](docs/DESIGN.md) 与 [`docs/MOVEMENT_SPEC.md`](docs/MOVEMENT_SPEC.md)：
- [ ] 大幅提高平地滑铲摩擦力，补齐“死滑（Dead Slide）”机制
- [ ] 实现 Apex 跳跃疲劳（Jump Fatigue）衰减与恢复窗口
- [ ] 校准空中加速 / B-Hop 衰减与 Lurch 手感
- [ ] 进阶身法扩展（爬墙、疲劳蹬墙跳、Superglide 等）
