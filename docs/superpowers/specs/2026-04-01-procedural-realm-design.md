# 程序化秘境系统设计

> 日期: 2026-04-01
> 状态: 已确认

## 概述

将秘境从"固定3层单房间"改造为 **7层节点地图 roguelike**。玩家进入秘境后看到一张分支路线图，选择路径前进，每个节点触发不同事件（战斗、采集、事件等）。先改造灵泉山，系统做好后加新秘境只需填数据。

## 节点地图结构

### 层级规则
- 共 **7层**，第7层固定Boss
- 每层 **2-3个节点**
- 每个节点有 **1-2条边** 连接下一层节点
- 玩家从第1层起始节点开始，逐层选择路径推进

### 层级分布
| 层 | 节点数 | 倾向 |
|----|--------|------|
| 1 | 2 | 简单（战斗/采集/事件） |
| 2 | 3 | 混合 |
| 3 | 2-3 | 混合 |
| 4 | 3 | 混合，可出精英 |
| 5 | 2-3 | 混合 |
| 6 | 2 | 偏难（精英战/陷阱/事件） |
| 7 | 1 | 固定Boss |

### 连线规则
- 每个节点至少有1条出边连接下一层
- 每个非Boss节点至少有1条入边
- 同层相邻节点的出边可交叉（形成选择感）
- 不允许跨层连接（只能连相邻层）

## 节点类型

| 类型ID | 名称 | 图标 | 权重 | 说明 |
|--------|------|------|------|------|
| `battle` | 战斗 | 剑 | 30 | 普通灵兽战，掉落材料 |
| `elite` | 精英战 | 骷髅 | 10 | 强化灵兽（HP/ATK x1.5），更好掉落 |
| `gather` | 采集 | 草 | 25 | 采2-3株药材，品质随层数提升 |
| `spring` | 灵泉 | 水滴 | 8 | 回复50% HP |
| `treasure` | 宝箱 | 箱子 | 12 | 随机奖励（金币/种子/高品质药材） |
| `trap` | 陷阱 | 警告 | 5 | 受伤（15-30 damage），小概率意外收获 |
| `event` | 事件 | 问号 | 15 | 文字选择事件，多选项各有风险收益 |
| `boss` | Boss | 龙 | — | 第7层固定，不参与权重抽取 |

### 节点生成约束
- 灵泉全图最多出现 **2次**
- 精英战不出现在第1-2层
- 第1层不出现陷阱
- 第6层至少有1个精英战或陷阱
- 同一层不出现重复类型（节点数 <= 类型数，基本满足）

## 事件节点内容

事件节点呈现为文字描述 + 2-3个选项，每个选项有不同结果。

### 事件池（data/realm_events.json）

#### 遇到散修
- 描述: "一名散修在前方修炼，注意到了你的到来。"
- 选项A: 切磋一番 → 触发战斗（随机灵兽），胜利额外奖励修为exp
- 选项B: 互通有无 → 获得1株随机药材
- 选项C: 各走各路 → 无事发生

#### 残碑参悟
- 描述: "路边立着一块刻满古文的残碑，隐隐散发灵力波动。"
- 选项A: 参悟碑文 → 70%获得修为exp，30%走火入魔扣20% HP
- 选项B: 抄录碑文 → 获得1个丹方碎片
- 选项C: 不理会 → 无事发生

#### 灵果树
- 描述: "发现一棵结满果实的灵果树，果实散发诱人香气。"
- 选项A: 摘取果实 → 60%获得回复道具，40%触发灵兽守护战
- 选项B: 在树下修炼 → 获得少量修为exp
- 选项C: 离开 → 无事发生

#### 迷雾岔路
- 描述: "浓雾弥漫，前方隐约有两条小径。"
- 选项A: 左边小径 → 随机：宝箱奖励 或 陷阱伤害
- 选项B: 右边小径 → 随机：宝箱奖励 或 陷阱伤害（概率不同）
- 选项C: 原地等雾散 → 安全但浪费，无奖惩

#### 受伤的灵兽
- 描述: "一只受伤的灵兽蜷缩在角落，警惕地看着你。"
- 选项A: 用丹药救治 → 消耗1颗最低品质丹药，获得灵兽材料
- 选项B: 趁虚击杀 → 获得材料但品质较低
- 选项C: 绕道而行 → 无事发生

后续可在 realm_events.json 中持续扩充事件。

## 难度递进

### 灵兽强度
- 第1-2层: 基础灵兽池（碧眼灵兔、土灵鼠）
- 第3-4层: 中级灵兽池（赤翎火雀、土灵鼠、金翅蜂群）
- 第5-6层: 高级灵兽池（赤翎火雀、寒铁甲龟、金翅蜂群）
- 精英战: 从当前层灵兽池抽取，HP x1.5, ATK x1.5, 掉落数量翻倍
- Boss(第7层): 石魔傀（保持现有数据）

### 采集品质
- 第1-2层: quality_min=0, quality_max=1 (凡品/良品)
- 第3-4层: quality_min=1, quality_max=2 (良品/上品)
- 第5-6层: quality_min=2, quality_max=3 (上品/极品)

### 采集药材池
- 第1-2层: 常见药材（青芝、赤焰花）
- 第3-4层: 中级药材（赤焰花、厚土根、紫灵芝）
- 第5-6层: 稀有药材（紫灵芝、九阳草、寒冰莲）

## 风险/收益循环

- 保留现有机制：**战利品跨层累积**
- 每层完成后可选择 **撤退**（带走所有战利品）或 **继续深入**
- 战斗失败：失去50%战利品，强制退出
- 精英战风险更大但掉落翻倍
- 层数越深奖励越好，但HP消耗累积

## 架构设计

### 改动文件

#### SecretRealmManager (scripts/systems/secret_realm_manager.gd)
重构核心，新增：
- `realm_map: Array[Array]` — 二维数组，每层的节点列表
- `realm_edges: Array[Array]` — 连线关系
- `current_layer: int` — 当前所在层
- `current_node: int` — 当前选中节点在层内的索引
- `visited_nodes: Array` — 已访问节点记录
- `generate_map(realm_id) -> void` — 生成完整7层节点地图
- `select_node(layer, index) -> void` — 选择节点，触发对应事件
- `get_available_nodes() -> Array` — 获取当前层可选节点（根据连线）
- `on_node_complete() -> void` — 节点事件完成，显示地图选下一步

移除/替换：
- `current_floor` / `max_floors` → `current_layer`
- `floor_events` / `current_event_index` → 每节点单事件
- `generate_events()` → `generate_map()`
- `advance_floor()` → `select_node()`

保留：
- `realm_loot` / `floor_loot`（floor_loot 改为 layer_loot）
- `retreat()` / `on_defeat()`
- 所有信号（调整参数）

#### 新增 realm_map_ui.gd (scripts/ui/realm_map_ui.gd)
节点地图UI，核心职责：
- 绘制7层节点图（竖向，底部第1层→顶部第7层）
- 节点用像素风图标表示类型
- 连线用 `draw_line()` 绘制
- 已访问节点灰显，可选节点高亮
- 点击可选节点 → 调用 `SecretRealmManager.select_node()`
- 节点完成后重新显示地图

UI方案：CanvasLayer(layer=20) + PanelContainer，与现有UI模式一致。

#### secret_realm.gd (scripts/maps/secret_realm.gd)
简化为事件执行器：
- 监听 `SecretRealmManager` 的节点选择信号
- 根据节点类型分发到对应处理（战斗/采集/灵泉/宝箱/陷阱）
- 事件完成后通知 Manager

#### 新增事件UI (scripts/ui/realm_event_ui.gd)
文字事件专用面板：
- 显示事件描述文本
- 显示2-3个选项按钮
- 玩家选择后执行结果，显示结果文本
- 关闭后回到地图

#### realm_ui.gd (scripts/ui/realm_ui.gd)
调整为层完成面板：
- 显示当前节点战利品
- 显示累计战利品
- "查看地图"按钮（返回地图选下一节点）
- "带着战利品离开"按钮（撤退）

#### data/realms.json
扩展结构：
```json
{
  "lingquan": {
    "name": "灵泉山",
    "layers": 7,
    "boss_id": "shimoguai",
    "nodes_per_layer": [2, 3, 2, 3, 2, 2, 1],
    "layer_config": [
      {
        "beast_pool": ["lingtu", "tulingsu"],
        "gather_pool": ["qingzhi", "chiyan"],
        "gather_quality_min": 0, "gather_quality_max": 1,
        "allowed_types": ["battle", "gather", "event", "spring", "treasure"]
      }
    ]
  }
}
```
每2层共享一个 layer_config（第1-2层用config[0]，第3-4层用config[1]，第5-6层用config[2]）。

#### 新增 data/realm_events.json
事件节点数据，结构：
```json
{
  "sanxiu_encounter": {
    "name": "遇到散修",
    "description": "一名散修在前方修炼，注意到了你的到来。",
    "options": [
      {
        "text": "切磋一番",
        "type": "battle_reward",
        "reward": {"type": "exp", "amount": 30}
      },
      {
        "text": "互通有无",
        "type": "item",
        "reward": {"type": "random_herb", "count": 1}
      },
      {
        "text": "各走各路",
        "type": "nothing"
      }
    ]
  }
}
```

### 不变的部分
- BattleManager / BattleUI（战斗系统）
- Gatherable 脚本（采集逻辑，realm_mode 保持）
- Inventory / ItemDB（物品系统）
- 进入秘境的时间消耗（3小时）和入口交互
- 战利品累积和撤退/败北机制

### 信号流
```
玩家进入秘境
  → SecretRealmManager.enter_realm()
  → generate_map() 生成节点图
  → 显示 RealmMapUI

玩家点击节点
  → RealmMapUI 调用 select_node(layer, index)
  → SecretRealmManager 发出 node_selected 信号
  → secret_realm.gd 根据类型执行事件

事件完成
  → SecretRealmManager.on_node_complete()
  → 显示 RealmUI（战利品 + 继续/撤退）
  → 玩家选择"查看地图" → 重新显示 RealmMapUI
  → 或选择"撤退" → 退出秘境
```

## 存档兼容

- 秘境运行中不可存档（现有行为，保持）
- realm_map 和 visited_nodes 不需要持久化
- 每次进入秘境重新生成地图
