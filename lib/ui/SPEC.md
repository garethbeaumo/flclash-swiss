---
id: flclash-ui
type: submodule-design
status: draft
title: 无业务依赖的 UI 基础层
parent: flclash-app
---

# 无业务依赖的 UI 基础层

## 职责

本层提供形状、表面、排版、图标、动效和通用 scaffold、弹层、列表组件；不读取业务 provider 或应用模型。配色、表面层级与几何的契约由本层自己拥有，不在别处重复定义。

## 依赖边界

已有 lint 契约：从本层出发的传递导入不得离开 `lib/ui`，唯一例外是依赖闭包同样不进入业务层的独立 common 工具；禁止 common barrel 与 Riverpod。需要业务数据的组件属于 `lib/widgets` 或上层页面。

环境通过 `ViewScope`、`MeasureScope`、`UiLocalizations` 与 `MediaQuery` 注入；不得读取应用进程单例。布局尺度必须在 context 中依赖文本缩放，不能将首读值永久缓存到顶层变量。

职责归纳（未经用户确认）：组件拥有呈现和交互机制，不拥有业务动作。连接、启动和探测的短暂显示保持只能留在本地展示状态，不能延迟或覆盖权威 provider 状态；真实失败必须及时显示。

## 形状与可访问性

统一使用 AppShape/AppRadius 超椭圆 API；具体角值只由这些 token 给出。应用图标来自 glyph 系统，不混用 Material 字体图标。图标按钮需要可访问名称；tooltip 必须位于可用的 Overlay 下。

验证入口：`test/lint/ui_layering_test.dart`、`superellipse_corners_test.dart`、`typography_test.dart`、`material_icons_test.dart` 与 `icon_button_tooltip_test.dart`；组件和图标测试分别在 `test/widgets/`、`test/icons/`。
