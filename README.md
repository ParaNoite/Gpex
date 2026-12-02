# Gpex — Apex Legends (r5) First-Principles Movement Framework (Godot 4)

一个基于 **Godot 4 (Forward+)** 搭建的 **自研 FPS 底层移动框架（复原 Apex Legends / r5 魔改起源引擎物理）** 与身法测试沙盒，内置第一/第三人称可操作小人、全套测试场与 `cl_showpos` 风格实时引擎遥测 HUD。

> **设计原则**：拒绝“面向特性编程”（不写死 Superglide / 疲劳蹬墙跳 / 滑索超级跳 / 死滑 等特技分支），仅通过 **6 个 r5 底层 `MoveType` 原语** 与统一物理公式，让 Apex 全套高阶身法**自然涌现**。

---

## 快速运行

1. 使用 **Godot 4.3+**（Forward+ 渲染器，项目配置为 4.6 特性集）打开根目录下的 [`project.godot`](project.godot)。
2. 按 `F5` 运行主场景 `res://scenes/test_map.tscn`。

---

## 键位设置

| 功能 | 主按键 | Alternate（身法副键） | 说明 |
| :--- | :--- | :--- | :--- |
| 移动 | `W` `A` `S` `D` | **鼠标前滚轮 (`Wheel Up`) = `W` 脉冲** | 空中高频触发上升沿矢量 Lurch（Tap-Strafe） |
| 跳跃 | `Space` | **鼠标后滚轮 (`Wheel Down`) = 跳跃** | 落地输入缓冲，便于 B-Hop / 蹬墙跳 / 滑索超级跳 |
| 切换蹲 / 滑铲 | `C` | — | 切换蹲姿态；地面速度达标即进入滑铲，起跳自动解除切换蹲 |
| 长按蹲 / 滑铲 | `Ctrl` | — | 长按蹲/滑铲（支持空中按蹲落地直接滑），松开带头顶碰撞检测 |
| 走 / 跑切换 | `Shift` | `F1` 开关自动冲刺 | 默认开启自动冲刺（按住 Shift 静步） |
| 交互滑索 | `E` | — | 挂载/脱离垂直或水平滑索（支持空中最多 3 次抓取） |
| 视角切换 | `V` | — | 第一人称 ↔ 第三人称（观察小人滑铲/爬墙/翻越/滑索姿态） |
| 重置 / 帮助 / 鼠标 | `R` / `H` / `Esc` | — | 重置出生点 / 隐藏 HUD 提示 / 解锁鼠标 |

---

## 核心底层物理架构与自然涌现身法

角色控制器仅维护 6 个底层引擎状态：`GROUND` · `SLIDE` · `AIR` · `WALL_CLIMB` · `MANTLE` · `ZIPLINE`。

| 底层物理原语 | 关键机制 | 自然涌现的 Apex 身法 |
| :--- | :--- | :--- |
| **r5 矢量加法 Lurch** | 起跳后 `0.40s` 窗口（前 `0.20s` 100% 满强度，后 `0.20s` 线性衰减）；每个 `WASD` / 前滚轮上升沿执行 $\vec{v}' = \text{clamp}(\vec{v} + s\hat{d},\ \max(\|\vec{v}\|, v_{\min}))$ | **≤ 90° 无损 Tap-Strafe**、大角度/180° 自然掉速、**Ras-Strafe**、**Neo-Strafe** |
| **纯状态滑铲 + 斜坡重力** | 地面 + 蹲 + 水平速度达标（含空中按蹲落地）即进入 `SLIDE`；平地高摩擦约 `0.85s` 衰减，下坡切低摩擦叠加重力加速 | **Slide-Jump**、**下坡超滑（~690 UPS）**、冷却内/低速下蹲自然落入普通蹲摩擦形成 **死滑（Dead Slide）** |
| **单档跳跃疲劳 + 爬墙 `Vy` 门槛** | 跳一次即触发单档疲劳（`0.58x` 初速，落地 `0.75s` 恢复）；进入 `WALL_CLIMB` 要求 `Vy <= 5.4 m/s`，且唯一的蹬墙原语是 `WALL_CLIMB` 内按跳 | **普通滑铲蹬墙跳**（飞向墙时 `Vy` 自然降到 `<= 5.4`）、**原地疲劳蹬墙跳**（疲劳跳初速 `4.18 <= 5.4` 第 1 帧即可贴墙） |
| **翻越过渡帧 + 斜向小跳** | `MANTLE` 结束时在边缘保留 4 帧（~33ms）过渡速度 `10.2 m/s`，到期后执行斜向前上方小跳；翻越初期按 `S`/蹲可取消 | 过渡帧内按蹲+跳自然叠加正常滑铲加速与蹲跳弧线 → **定向 Superglide（~540 UPS）** |
| **滑索 + 保留土狼时间** | 挂载滑索不立刻清除地面/翻越取消留下的 `coyote_timer`（90ms）；脱索起跳时若 `coyote_timer > 0` 叠加地面起跳与脱索抬升 | **滑索超级跳（Superjump）**、**精英跳（Elite Jump）**、**翻越跳（Mantle Jump）** |
| **跳板空中跳跃充能** | 弹跳垫赋予 `1` 次 `air_jump_charges`，消耗后刷新 Lurch 窗口 | **跳板二段跳 + 180° 二段跳 TS** |

---

## 目录结构

```text
Gpex/
├── project.godot              # Godot 4 配置与键位映射（120Hz 物理帧）
├── README.md                  # 项目说明
├── .gitignore / .gitattributes
├── docs/
│   ├── DESIGN.md              # 立项文档、架构演进与路线图
│   └── MOVEMENT_SPEC.md       # Apex (r5) vs TF|2 物理调研与底层公式规格
├── scenes/
│   ├── player.tscn            # 可操作小人（碰撞体、1P/3P 相机、程序化动作、HUD）
│   └── test_map.tscn          # 身法测试场（滑铲通道、20° 下坡、蹬墙走廊、TS 柱、爬墙/SG 区、滑索楼、弹跳垫）
├── scripts/
│   ├── movement_config.gd     # 模块化物理配置 Resource (ApexMovementConfig)
│   ├── apex_player.gd         # r5 底层涌现式角色控制器（含战斗/技能修饰器与信号）
│   ├── zipline.gd             # 垂直/水平滑索组件 (ApexZipline)
│   ├── jump_pad.gd            # 弹跳垫组件 (ApexJumpPad)
│   └── hud.gd                 # cl_showpos 风格实时引擎遥测 HUD
└── shaders/
    └── dev_grid.gdshader      # 起源风格世界空间网格测试着色器
```
