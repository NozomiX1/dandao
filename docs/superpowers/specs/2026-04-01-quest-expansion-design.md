# 子项目 B：委托任务扩展 设计规格

> 日期: 2026-04-01

## 概述

扩展现有任务系统，增加限时委托、NPC 专属委托，并修复已知 bug。

---

## 1. 限时委托

### 机制

- 每日悬赏中部分任务带截止天数，接取后开始倒计时
- 每日刷新时 `days_remaining -= 1`，归零自动失败并移除，无惩罚
- 天数按难度浮动：
  - 简单（deliver_herb 少量）：2 天
  - 中等（deliver_elixir、gather_rare）：3 天
  - 困难（高品质/大数量）：4 天

### 数据变更

quest dict 新增可选字段：

```json
{
  "deadline_days": 3,
  "days_remaining": 3
}
```

- `deadline_days`：模板中定义，生成时写入
- `days_remaining`：接取后追踪，每日 -1
- 无 `deadline_days` 的任务视为不限时（向后兼容）

### daily_quest_pool.json 变更

每个模板新增 `deadline_days` 字段：

| 模板类型 | deadline_days |
|---------|--------------|
| deliver_herb（2-3 个） | 2 |
| deliver_herb（4-5 个） | 3 |
| deliver_elixir | 3 |
| gather_rare | 4 |

### UI 变更

- 悬赏榜任务条目显示"剩余 X 天"标签
- 剩余 1 天时文字变红（UIConfig 中的警告色）

---

## 2. NPC 专属委托

### 触发条件

- 好感度达到"熟悉"（30+）后，该 NPC 的专属任务出现在悬赏榜
- 每日刷新时，每个达标 NPC 有 50% 概率生成一个专属任务
- 专属任务独立于普通悬赏的 3-4 个名额，不占槽位

### 任务池

| NPC | npc_id | 任务类型 | 目标池 | 数量 | 限时 | 奖励 |
|-----|--------|---------|--------|------|------|------|
| 方老 | fang_lao | deliver_elixir（指定品质） | peiyuan, cuihuo, shengxi, ningshen | 1-2 | 3天 | 灵石 80-150 + 丹方碎片 |
| 药婆 | yao_po | deliver_herb（指定药材） | qingzhi, chiyan, yuehua, houtu, jinfeng | 2-4 | 2天 | 灵石 50-100 + 稀有种子 |
| 无名道人 | elder | slay_beast（击败灵兽） | hanbinglang, chiyanhu, cuiyu_qilin | 1-2 | 4天 | 灵石 100-200 + 修为经验 500-1000 |

### 新增任务类型：slay_beast

- 接取后在 `_gather_progress` 中追踪击杀数（复用现有机制）
- 通过 `EventBus.beast_defeated` 信号计数（信号携带 beast_id）
- `_check_completion`：检查 `_gather_progress[quest_id] >= count`
- `_deduct_items`：无需扣除，仅清理 progress

### 新增数据文件：data/npc_quest_pool.json

```json
{
  "fang_lao": {
    "required_affinity": 30,
    "spawn_chance": 0.5,
    "templates": [
      {
        "type": "deliver_elixir",
        "target_pool": ["peiyuan", "cuihuo", "shengxi", "ningshen"],
        "count_range": [1, 2],
        "min_quality": "良品",
        "deadline_days": 3,
        "reward_range": [80, 150],
        "bonus_reward": { "type": "recipe_fragment", "count": 1 }
      }
    ]
  },
  "yao_po": {
    "required_affinity": 30,
    "spawn_chance": 0.5,
    "templates": [
      {
        "type": "deliver_herb",
        "target_pool": ["qingzhi", "chiyan", "yuehua", "houtu", "jinfeng"],
        "count_range": [2, 4],
        "min_quality": "凡品",
        "deadline_days": 2,
        "reward_range": [50, 100],
        "bonus_reward": { "type": "rare_seed", "pool": ["seed_zi_lingzhi", "seed_hanbinglian", "seed_jiuyang"], "count": 1 }
      }
    ]
  },
  "elder": {
    "required_affinity": 30,
    "spawn_chance": 0.5,
    "templates": [
      {
        "type": "slay_beast",
        "target_pool": ["hanbinglang", "chiyanhu", "cuiyu_qilin"],
        "count_range": [1, 2],
        "deadline_days": 4,
        "reward_range": [100, 200],
        "bonus_reward": { "type": "cultivation_exp", "amount_range": [500, 1000] }
      }
    ]
  }
}
```

### quest dict 新增字段

```json
{
  "npc_id": "fang_lao",
  "bonus_reward": { "type": "recipe_fragment", "count": 1 }
}
```

- `npc_id`：标记来源 NPC（普通悬赏无此字段）
- `bonus_reward`：NPC 独有额外奖励

### UI 变更

- 悬赏榜中专属任务显示 NPC 名字前缀，如"[方老] 炼制培元丹"
- 专属任务使用蓝色文字区分

---

## 3. Bug 修复与清理

### main_03 修复

- `data/main_quests.json`：将 main_03 的 `type` 从 `"gather_herb"` 改为 `"deliver_herb"`
- 现有 deliver_herb handler 完全适用，无需改 quest_manager.gd
- 效果：玩家背包需有 3 个紫灵芝，提交时扣除

### herb_shop_ui.gd 清理

- 删除 `scripts/ui/herb_shop_ui.gd`
- 删除 `scripts/ui/herb_shop_ui.gd.uid`（如存在）
- 清理 EventBus 中 `herb_shop_requested` 信号定义（如有）
- 确认无其他文件引用

### beast_defeated 信号

- 确认 EventBus 中是否已有 `beast_defeated` 信号
- 如无，新增信号：`signal beast_defeated(beast_id: String)`
- 在 battle_manager.gd 战斗胜利时 emit

---

## 4. 涉及文件总览

| 文件 | 变更类型 |
|------|---------|
| `scripts/systems/quest_manager.gd` | 修改：限时逻辑、NPC 任务生成、slay_beast handler |
| `scripts/ui/quest_board_ui.gd` | 修改：限时显示、NPC 任务样式 |
| `data/daily_quest_pool.json` | 修改：添加 deadline_days |
| `data/main_quests.json` | 修改：main_03 type 修复 |
| `data/npc_quest_pool.json` | 新增：NPC 专属任务模板 |
| `scripts/systems/event_bus.gd` | 修改：新增 beast_defeated 信号（如缺失） |
| `scripts/systems/battle_manager.gd` | 修改：emit beast_defeated |
| `scripts/systems/save_manager.gd` | 修改：保存 days_remaining、npc 任务 |
| `scripts/systems/game_manager.gd` | 修改：加载时恢复限时状态 |
| `scripts/ui/herb_shop_ui.gd` | 删除 |
| `scripts/ui/herb_shop_ui.gd.uid` | 删除（如存在） |
