# 小地图（Minimap）设计规格

> 日期: 2026-04-05

## 概述

在屏幕右上角显示当前场景的实时缩略地图，标注玩家位置、出口、NPC、功能区域和秘境入口。纯显示，无交互，M 键切换显示/隐藏。

## 适用场景

| 场景 | 显示小地图 |
|------|-----------|
| 家园 Homestead | 是 |
| 城镇 Town | 是 |
| 山野 Wilderness | 是 |
| 秘境 Secret Realm | 否（已有节点地图 UI） |

## 布局与视觉

- **位置**: 屏幕右上角，8px 内边距
- **尺寸**: 120×80px（与 640×360 视口保持约 5:1 缩放比）
- **边框**: 1px 深色边框，半透明黑色背景 (alpha ~0.6)
- **CanvasLayer**: layer=15（HUD=10 之上，对话框=20 之下）
- **M 键**: toggle 显示/隐藏，默认显示，偏好保存到 SaveManager
- **UI 互斥**: 全屏 UI 打开时自动隐藏，关闭后恢复

## 渲染架构

使用 SubViewport 实时渲染场景缩略图。

### 节点树结构

```
CanvasLayer (layer=15)
  └─ MarginContainer (右上角 anchor)
      └─ PanelContainer (120×80, 半透明边框)
          ├─ SubViewportContainer
          │   └─ SubViewport (120×80)
          │       └─ Camera2D
          └─ MinimapOverlay (Control, 自定义 _draw 画标记)
```

### SubViewport 配置

- 共享主场景的 world_2d（CanvasLayer 上的 UI 不会被渲染，不存在重叠问题）
- `render_target_update_mode = ALWAYS`
- 内部 Camera2D position 设为场景中心
- Camera2D zoom 缩放到能容纳整个场景：`zoom = SubViewport.size / map_size`

## 标记点系统

标记点用 MinimapOverlay 的 `_draw()` 叠加绘制在 SubViewport 纹理上方，不走 SubViewport 渲染。

### 标记类型

| 标记 | 图形 | 颜色 | 大小 | 数据来源 |
|------|------|------|------|----------|
| 玩家 | 圆点 | 白色 (#FFFFFF) | 3px | 实时跟踪 Player 节点 |
| 出口 | 矩形 | 黄色 (#FFD700) | 4×2px | `map_exit_zone` group |
| NPC | 圆点 | 绿色 (#00FF7F) | 2px | `npc` group |
| 功能区域 | 方块 | 青色 (#00CED1) | 3×3px | `homestead_zone` group |
| 秘境入口 | 菱形 | 紫色 (#BA55D3) | 3px | `realm_entrance` group |

### 坐标映射

场景世界坐标 → 小地图像素坐标：

```
minimap_pos = (world_pos - map_origin) * (minimap_size / map_size)
```

### 标记发现

- 场景切换后通过 `get_tree().get_nodes_in_group()` 收集标记节点
- NPC / 出口 / 区域 / 入口位置固定，只需收集一次
- 玩家位置每帧更新，触发 `queue_redraw()`

## 场景集成

### 地图边界

每个场景用约定的 Marker2D 标记边界：
- `minimap_topleft` — 左上角世界坐标
- `minimap_bottomright` — 右下角世界坐标

Camera2D zoom 和坐标映射均基于这两个点计算。

### Group 约定

各场景中需要在小地图上显示的节点添加对应 group：

| Group 名 | 用途 | 所在场景 |
|-----------|------|----------|
| `map_exit_zone` | 场景出口 | 所有 |
| `npc` | NPC 位置 | 城镇 |
| `homestead_zone` | 功能区域 | 家园 |
| `realm_entrance` | 秘境入口 | 山野 |

### 生命周期管理

- GameManager 在场景切换时判断目标场景是否需要小地图
- 切换到家园/城镇/山野时：实例化 minimap_ui.tscn 并 add_child
- 切换到秘境或其他场景时：移除小地图实例
- 场景加载完成后收集标记节点、计算地图边界

### UI 互斥

监听 EventBus 的 UI 打开/关闭信号（如 `ui_opened` / `ui_closed`）。当全屏 UI（炼丹、商店、图鉴、打坐等）打开时隐藏小地图，关闭后恢复显示。

## 文件清单

| 文件 | 类型 | 说明 |
|------|------|------|
| `scenes/ui/minimap_ui.tscn` | 新建 | 小地图场景 |
| `scripts/ui/minimap_ui.gd` | 新建 | 小地图逻辑（渲染 + 标记 + 输入） |
| `scripts/game_manager.gd` | 修改 | 场景切换时管理小地图生命周期 |
| 各场景 .tscn | 修改 | 添加 minimap_topleft/bottomright Marker2D，补充 group 标记 |
