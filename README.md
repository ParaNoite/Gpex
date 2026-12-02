# Gpex — Apex Source Movement Sandbox (Godot 4)

一个基于 **Godot 4** 搭建的类 **Apex Legends（魔改起源引擎）** 身法物理控制器与测试沙盒，包含可操作小人（支持第一/第三人称切换）、身法测试地图与实时遥测 HUD。

> **当前版本**：`v0.3` — 已补全 **Apex Legends 全套标志性身法**（爬墙/侧爬、翻越与翻越取消、定向 Superglide、滑索与超级跳/精英跳/翻越跳、跳板二段跳、严格平地滑铲摩擦与死滑、跳跃疲劳与疲劳蹬墙跳、0.45s Lurch/TS）。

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
| 交互滑索 | `E` | — | 挂载/脱离滑索；上索瞬间按跳触发滑索超级跳/精英跳 |
| 视角切换 | `V` | — | 第一人称 ↔ 第三人称（观察小人滑铲/爬墙/翻越/滑索姿态） |
| 重置 / 帮助 / 鼠标 | `R` / `H` / `Esc` | — | 重置出生点 / 隐藏 HUD 提示 / 解锁鼠标 |

## 已实现特性（v0.3）

- **模块化 FPS 移动配置（`ApexMovementConfig`）**：全部物理参数抽离为独立 `Resource`，并提供运行时 `speed_multiplier` / `jump_multiplier` 与移动事件信号，便于后续接入武器、瞄准与英雄技能。
- **爬墙（Wall Climb）& 翻越（Mantle）**：空中面墙按 `W` 自动吸附爬墙，带 Apex 耐力减速曲线（最高 ~4.2m）与 `A`/`D` 侧向沿墙爬行；进入爬墙/翻越自动重置跳跃疲劳与滑铲冷却；爬墙中按跳触发爬墙蹬墙跳；翻越初期按 `S` 或蹲可 **翻越取消（Mantle Cancel）**。
- **定向 Superglide（超级滑铲跳 / SG）**：在翻越结束窗口内同步按下 **跳 + 蹲**，沿当前 `WASD` 输入方向以 ~543 UPS 低平爆发弹射，并开启 Lurch 窗口（支持 SG + Tap-Strafe）与 Apex 原版较长 SG 后滑铲冷却。
- **滑索（Zipline）& 超级跳（Superjump）& 翻越跳（Mantle Jump）**：支持垂直/水平滑索交互（`E`）与空中最多 3 次抓取限制；上索瞬间按跳触发 **滑索超级跳**（可配合 180° 转身 + TS 实现精英跳，或配合翻越取消实现翻越跳）。
- **跳板二段跳（Jump-Pad Double Jump）**：踩弹跳垫后获得 1 次空中二段跳，起跳刷新 Lurch 窗口支持 180° 二段跳 TS。
- **严格 Apex 滑铲与死滑（Dead Slide）**：平地高摩擦约 0.85s 衰减至蹲速；冷却内或低速强行下蹲触发死滑丢速；下坡自动切低摩擦并持续加速。
- **Apex 跳跃疲劳（Jump Fatigue）& 疲劳蹬墙跳（Fatigue Bounce）**：连续起跳高度按 `1.0 → 0.78 → 0.62 → 0.50` 速度倍率衰减，落地 ~1.15s 恢复；疲劳状态下支持原地贴墙满高度蹬墙跳。
- **全套测试场与实时 HUD**：测试场新增 **爬墙/SG 训练区** 与 **滑索楼 + 跨区滑索**；HUD 实时显示速度、状态、Lurch、滑铲冷却、跳跃疲劳、爬墙耐力及 SG/滑索/二段跳动态提示。

## 目录结构

- `docs/`：项目立项文档（[`DESIGN.md`](docs/DESIGN.md)）与 Apex 身法物理规格调研（[`MOVEMENT_SPEC.md`](docs/MOVEMENT_SPEC.md)）
- `scenes/`：[`player.tscn`](scenes/player.tscn)（可操作小人）与 [`test_map.tscn`](scenes/test_map.tscn)（全套身法测试场）
- `scripts/`：[`movement_config.gd`](scripts/movement_config.gd)（物理配置）、[`apex_player.gd`](scripts/apex_player.gd)（核心控制器）、[`zipline.gd`](scripts/zipline.gd)（滑索）、[`jump_pad.gd`](scripts/jump_pad.gd)（弹跳垫）、[`hud.gd`](scripts/hud.gd)（HUD）
- `shaders/`：[`dev_grid.gdshader`](shaders/dev_grid.gdshader)（起源风格世界空间网格着色器）
- `project.godot`：项目配置与完整键位映射（120Hz 物理步长）

## 后续迭代方向

详见 [`docs/DESIGN.md`](docs/DESIGN.md) 与 [`docs/MOVEMENT_SPEC.md`](docs/MOVEMENT_SPEC.md)：
- [x] 严格平地滑铲摩擦与死滑（Dead Slide）机制
- [x] 跳跃疲劳（Jump Fatigue）衰减、恢复窗口与疲劳蹬墙跳
- [x] 爬墙、翻越、翻越取消、定向 Superglide、滑索/超级跳、跳板二段跳
- [ ] 接入武器状态（持枪/收枪/ADS 移速修饰）与英雄技能接口示例
