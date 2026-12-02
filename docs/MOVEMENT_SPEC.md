# Apex Legends (r5) 底层物理规格与涌现原理

> 本文档记录 `scripts/apex_player.gd` 与 `scripts/movement_config.gd` 中实现的 r5 魔改起源引擎底层物理公式与参数。

## 1. 基础移速与单位换算

1 米 ≈ `39.3701` Source Units（UPS），物理步长 `120 Hz`。

| 状态 | 参考值 (UPS) | 引擎值 (m/s) |
| :--- | :--- | :--- |
| 蹲走 (`crouch_speed`) | ~110 UPS | `2.8` |
| 步行 (`walk_speed`) | ~173 UPS | `4.4` |
| 收枪冲刺 (`sprint_speed`) | ~299 UPS | `7.6` |
| 平地滑铲初速上限 (`max_slide_boost_speed`) | ~441 UPS | `11.2` |
| 下坡滑铲极速 (`max_slide_slope_speed`) | ~690 UPS | `17.5` |
| 重力 (`gravity`) | ~825 UPS/s² | `21.0` |

---

## 2. 滑铲（Slide）与死滑（Dead Slide）

- **纯状态入口**：只要 `on_floor && wants_crouch`（包括空中按住 `Ctrl`/`C` 落地），且满足 `horiz_speed >= 6.3 m/s`（~248 UPS）及 `slide_cooldown <= 0`（或处于下坡且 `horiz_speed >= 3.68 m/s`），立即进入 `MoveType.SLIDE`。
- **死滑涌现**：未满足上述条件时自然留在 `MoveType.GROUND + is_crouching = true`，由 `ground_friction = 7.0` 迅速刹回蹲速。
- **平地/斜坡摩擦曲线**：
  - 平地：`slide_flat_friction = 1.65` + 线性阻力 `slide_flat_drag = 1.35`，约 `0.85s` 衰减至 `slide_exit_speed (3.2)`；
  - 下坡：随坡度平滑降至 `slide_downhill_friction = 0.42` 并叠加重力沿坡面投影（`slide_slope_accel = 25.0`）；
  - 上坡：摩擦倍增 `1.6x` 且叠加反向坡面重力；
  - 滑铲中仅支持垂直于当前速度的侧向微调转向。

---

## 3. 单档跳跃疲劳（Anti-MultiJump）与爬墙蹬墙跳

- **单档跳跃疲劳**：
  - 第 1 次地面起跳即激活疲劳，**仅在落地后开始计时恢复**，时长 `0.75s`（750ms）；
  - 恢复前再次起跳固定应用单档初速倍率 `0.58x`（`7.2 × 0.58 = 4.18 m/s`，约 34% 跳高）；恢复后即刻回到 `1.00x`。
- **爬墙与蹬墙跳涌现**：
  - 空中贴墙进入 `MoveType.WALL_CLIMB` 的核心物理门槛为 **`velocity.y <= 5.4 m/s`**（`climb_attach_max_vy`）；
  - 普通原地跳初速 `7.2 > 5.4` 无法第 1 帧贴墙；滑铲跳飞向墙面途中重力将 `Vy` 降至 `<= 5.4` 自动吸附；**疲劳跳初速 `4.18 <= 5.4` 第 1 帧即满足吸附门槛**；
  - 在 `WALL_CLIMB` 内按跳执行唯一的墙跳原语（消除法向入射速度 + 施加 `6.6 m/s` 法向推力与 `7.3 m/s` 垂直初速 + 刷新 Lurch 窗口），自然涌现普通蹬墙跳与原地疲劳蹬墙跳。

---

## 4. r5 矢量加法 Lurch

- **窗口与强度曲线**：起跳后 `0.40s`（400ms）内有效：
  - `0.00s – 0.20s`：`100%` 满强度平台；
  - `0.20s – 0.40s`：线性衰减至 `0%`。
- **矢量叠加与钳位公式**：每个 `WASD`（及前滚轮 `W` 脉冲）上升沿执行：
  $$\vec{v}_{\text{raw}} = \vec{v}_{\text{horiz}} + \hat{d}_{\text{wish}} \cdot (1.85 \cdot S(t))$$
  $$v_{\max} = \max(\|\vec{v}_{\text{horiz}}\|,\ 2.4)$$
  $$\vec{v}_{\text{new}} = \begin{cases} v_{\max} \cdot \dfrac{\vec{v}_{\text{raw}}}{\|\vec{v}_{\text{raw}}\|}, & \|\vec{v}_{\text{raw}}\| > v_{\max} \\ \vec{v}_{\text{raw}}, & \text{otherwise} \end{cases}$$
- **涌现结果**：
  - 垂直（≤ 90°）高频前滚轮叠加满足 $\|\vec{v}_{\text{raw}}\| > \|\vec{v}_{\text{horiz}}\|$，钳位回原速率 → **无损转近 90°**；
  - 直接 180° 反向叠加满足 $\|\vec{v}_{\text{raw}}\| < \|\vec{v}_{\text{horiz}}\|$，矢量抵消掉速且无法借 Lurch 重新加速回冲刺速度。

---

## 5. 翻越（Mantle）→ Superglide 与斜向小跳

- 翻越到达边缘时切回 `GROUND`，在 `4` 个物理帧（~33ms）内保留 `mantle_exit_speed = 10.2 m/s`：
  - **若在此窗口内输入蹲 + 跳**：正常触发 `SLIDE` 加速（`10.2 + 3.5 = 13.7 m/s`，~539 UPS）与蹲跳低弧（`7.2 × 0.78 = 5.6 m/s`）→ **定向 Superglide 自然涌现**；
  - **若未触发 SG**：窗口到期后自动施加斜向前上方小跳（前向 `4.2 m/s` + 向上 `2.2 m/s`），顺势跃上/越过掩体边缘；
  - **若翻越初期按 `S` 或蹲**：触发翻越取消并保留 `90ms` 土狼时间。

---

## 6. 滑索（Zipline）→ 超级跳 / 精英跳 / 翻越跳

- 挂载滑索（`E`）不立刻清除 `coyote_timer`（`90ms`），且空中最多允许抓取 `3` 次（落地重置）。
- 脱索按跳时：
  - 空中无 `coyote_timer`：普通 `7.2 m/s` 脱索跳；
  - 地面或翻越取消后 `coyote_timer > 0`：叠加地面起跳与脱索抬升（`7.2 + 4.2 = 11.4 m/s`）→ **滑索超级跳 / 精英跳 / 翻越跳自然涌现**。
