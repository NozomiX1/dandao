# 三功能设计规格：变异丹药 + 药材补齐 + 采集工具升级

> 日期: 2026-04-01

---

## 1. 变异丹药（Mutant Elixirs）

### 触发机制
- 炼丹完成时 **2% 概率**触发变异
- 触发后 **50/50** 分两种效果：
  - **品质突变**：无视正常品质计算，直接产出极品（quality=3）
  - **特殊丹药**：产出变异版本，效果翻倍（经验x2 / buff数值x2 / 治疗x2）

### 数据结构
- 变异丹药 item key: `elixir:<recipe_id>:mutant`
- 在 `data/recipes.json` 每个配方中新增 `mutant_effect` 字段，描述变异版效果
- 变异丹药品质固定为极品级别售价（base_sale x 2）

### 变异效果表

| 原丹药 | 正常效果 | 变异效果 |
|--------|---------|---------|
| 培元丹等（exp类） | cultivation exp N | cultivation exp N*2 |
| 回春丹（heal类） | heal 30 | heal 60 |
| 淬体丹（def_buff类） | def_buff +5/3t | def_buff +10/3t |
| 烈攻丹（atk_buff类） | atk_buff fire +5/3t | atk_buff fire +10/3t |
| 元素丹（element_buff类） | atk_element_buff X/3t | atk_element_buff X/5t |

### UI表现
- 炼丹结果文字用 **金色闪烁**: "变异！极品 培元丹" 或 "变异！培元丹·异"
- 变异版丹药名称后缀"·异"（如"培元丹·异"）
- 浮动文字也用金色

### 代码修改点
- `AlchemyManager`: 在品质计算后增加 2% 变异判定
- `alchemy_ui.gd`: 变异结果展示
- `Inventory`: 变异丹药用 `elixir:recipe_id:mutant` 存储
- `ItemDB`: 识别 mutant 后缀，返回变异名称和效果
- `BattleManager`: 使用变异丹药时读取 mutant_effect

---

## 2. 药材补齐至 12 种

### 新增药材

| ID | 名称 | 元素 | 野生专属 | 季节 | 说明 |
|---|---|---|---|---|---|
| `shenjinshi` | 深金石 | metal | true | autumn, winter | 金属矿脉中生长的灵石草 |
| `wangyoucao` | 忘忧草 | earth | true | spring, summer | 山间泥土中孕育的安神草 |

### 新增丹方（2个）

| ID | 名称 | 材料 | 元素关系 | 效果 | base_sale |
|---|---|---|---|---|---|
| `jinsui` | 金髓丹 | shenjinshi + jinfeng | synergy | cultivation exp 110 | 320 |
| `diling` | 地灵丹 | wangyoucao + houtu | synergy | cultivation exp 110 | 320 |

- 两个新丹方均为 locked，通过首次获取材料自动解锁
- 可考虑额外跨元素配方（如 shenjinshi + hanbinglian），但最小方案先只加 2 个同元素丹方

### 采集池
- 深金石：加入 WildernessManager 的 RARE_HERBS 列表
- 忘忧草：加入 WildernessManager 的 RARE_HERBS 列表
- 两者在对应季节可在野外采集

### 图鉴
- CodexManager 自动收录（现有机制支持，无需改动）

---

## 3. 采集工具升级

### 工具定义（data/tools.json）

```json
{
  "iron_sickle":   {"name": "铁镰",   "quality_bonus": 0, "rare_bonus": 0.0,  "required_realm": 0, "cost": 0},
  "silver_sickle": {"name": "灵银镰", "quality_bonus": 1, "rare_bonus": 0.0,  "required_realm": 1, "cost": 600},
  "dark_sickle":   {"name": "玄铁镰", "quality_bonus": 1, "rare_bonus": 0.15, "required_realm": 2, "cost": 1500}
}
```

### 字段说明
- `quality_bonus`: 采集时品质 +N（在 WildernessManager._random_quality 后叠加）
- `rare_bonus`: 稀有药材出现概率增量（叠加到 RARE_CHANCE 上）
- `required_realm`: 对应 CultivationManager.level
- `cost`: 灵石价格

### 工具升级逻辑
- 数据加载、状态跟踪、购买逻辑放在 **WildernessManager**
- 模式与炉鼎系统对称：
  - `tool_data: Dictionary`, `current_tool: String = "iron_sickle"`, `TOOL_ORDER: Array`
  - `get_tool_bonus() -> int`, `get_rare_bonus() -> float`, `get_tool_name() -> String`
  - `can_buy_tool()`, `buy_tool()`
  - save/load 集成

### 采集品质加成
- `WildernessManager.collect()` 中，在 `_random_quality()` 结果上叠加 `get_tool_bonus()`
- `clampi(quality + tool_bonus, 0, 3)`

### 稀有概率加成
- `WildernessManager._spawn_herb()` 中，稀有判定改为 `RARE_CHANCE + get_rare_bonus()`

### 商店 UI
- 在 `material_shop_ui.gd` 的 `_refresh()` 中，在炉鼎区域后添加"— 采集工具 —"区域
- UI 结构与炉鼎购买完全对称

### 存档
- `current_tool` 加入 WildernessManager 的 save/load

---

## 文件变更总览

| 文件 | 操作 | 功能 |
|------|------|------|
| `data/herbs.json` | 修改 | 新增 2 种药材 |
| `data/recipes.json` | 修改 | 新增 2 个丹方 + 所有配方加 mutant_effect |
| `data/tools.json` | 新建 | 采集工具定义 |
| `scripts/systems/alchemy_manager.gd` | 修改 | 变异判定逻辑 |
| `scripts/systems/wilderness_manager.gd` | 修改 | 工具加载/状态/加成 + 新药材采集池 |
| `scripts/systems/item_db.gd` | 修改 | 变异丹药名称/效果识别 |
| `scripts/ui/alchemy_ui.gd` | 修改 | 变异结果展示 |
| `scripts/ui/material_shop_ui.gd` | 修改 | 采集工具购买区域 |
| `scripts/systems/battle_manager.gd` | 修改 | 变异丹药战斗效果 |
| `docs/progress.md` | 修改 | 标记完成 |
