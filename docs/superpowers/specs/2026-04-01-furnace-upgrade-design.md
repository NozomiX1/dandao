# 炉鼎升级系统设计

## 概述

为炼丹系统添加炉鼎品质升级（石炉→铜炉→银炉→金炉），提供品质加成和火候容错两重成长感。

## 四级炉鼎定义

| 炉鼎 | ID | 品质加成 | 绿区宽度 | 解锁条件 | 价格（灵石） |
|------|-----|---------|---------|---------|------------|
| 石炉 | stone | +0 | 0.15 | 初始拥有 | 0 |
| 铜炉 | copper | +0 | 0.18 | 筑基 (level >= 1) | 500 |
| 银炉 | silver | +1 | 0.21 | 金丹 (level >= 2) | 1200 |
| 金炉 | gold | +1 | 0.25 | 元婴 (level >= 3) | 2500 |

说明：
- 品质加成为 +0 或 +1，叠加到现有品质公式中：`final_quality = round(avg) + element_mod + fire_mod + realm_bonus + prof_bonus + furnace_bonus`
- 绿区宽度影响火候小游戏判定范围（当前固定 0.15），越宽越容易打出"妙"评价
- 自动使用已拥有的最高级炉鼎，无手动切换

## 获取方式

- 通过城镇材料商店购买
- 需达到对应修为境界才能看到商品（未达境界不显示）
- 购买后立即生效，自动替换当前炉鼎

## 品质计算变更

当前公式（`alchemy_manager.gd:calculate_quality`）：
```
final_quality = round(avg_quality) + element_mod + fire_modifier + realm_bonus + prof_bonus
```

新公式：
```
furnace_bonus = furnace_data[current_furnace].quality_bonus  // 0 or 1
final_quality = round(avg_quality) + element_mod + fire_modifier + realm_bonus + prof_bonus + furnace_bonus
final_quality = clamp(final_quality, 0, 3)
```

## 火候小游戏变更

当前（`fire_minigame.gd`）：
```gdscript
const GREEN_SIZE := 0.15
```

新行为：
```gdscript
var green_size: float = AlchemyManager.get_green_size()  // 0.15 ~ 0.25 depending on furnace
```

绿区和黄区判定随之调整：
- 绿区半径 = green_size / 2
- 黄区固定 0.10 不变（YELLOW_SIZE 保持常量）

## UI 变更

### 炼丹界面（alchemy_ui.gd）
- 标题从固定 "炼丹炉" 改为 "炼丹炉 [银炉]" 格式，显示当前炉鼎名

### 材料商店（material_shop_ui.gd）
- 在现有商品列表下方增加"炉鼎"分区
- 显示当前可购买的炉鼎（已达境界、尚未拥有的）
- 已拥有的显示"已拥有"标记
- 未达境界的不显示

## 数据文件

新增 `data/furnaces.json`：
```json
{
  "stone":  {"name": "石炉", "quality_bonus": 0, "green_size": 0.15, "required_realm": 0, "cost": 0},
  "copper": {"name": "铜炉", "quality_bonus": 0, "green_size": 0.18, "required_realm": 1, "cost": 500},
  "silver": {"name": "银炉", "quality_bonus": 1, "green_size": 0.21, "required_realm": 2, "cost": 1200},
  "gold":   {"name": "金炉", "quality_bonus": 1, "green_size": 0.25, "required_realm": 3, "cost": 2500}
}
```

`required_realm` 对应 `CultivationManager.level`（炼气=0, 筑基=1, 金丹=2, 元婴=3）。

## 存档集成

在 `AlchemyManager.get_save_data()` / `load_save_data()` 中追加：
```gdscript
# save
data["current_furnace"] = current_furnace

# load
current_furnace = data.get("current_furnace", "stone")
```

## 改动文件清单

| 文件 | 操作 | 说明 |
|------|------|------|
| `data/furnaces.json` | 新建 | 炉鼎数据定义 |
| `scripts/systems/alchemy_manager.gd` | 修改 | 加载炉鼎数据、current_furnace 状态、get_furnace_bonus()、get_green_size()、购买方法、存读档 |
| `scripts/ui/fire_minigame.gd` | 修改 | GREEN_SIZE 从常量改为动态读取 |
| `scripts/ui/alchemy_ui.gd` | 修改 | 标题显示当前炉鼎名 |
| `scripts/ui/material_shop_ui.gd` | 修改 | 增加炉鼎购买栏位 |
| `docs/progress.md` | 修改 | 标记炉鼎升级完成 |
