---
id: flclash-state
type: submodule-design
status: draft
title: 应用状态与业务编排
parent: flclash-app
depends-on: [flclash-core-client, flclash-storage]
---

# 应用状态与业务编排

## 职责

Riverpod 保存应用配置、运行状态与派生视图；action notifier 承载配置生成、订阅、备份、代理选择和运行请求的业务流程。`actions/*` 与部分 `state/*` 是 Dart `part` 库的职责分区，不是可独立导入的 API 模块。

`CoreAction` 表达连接状态、初始化和合并重启请求；实际平台运行状态不由它决定。`SetupAction` 形成实际配置并同步运行参数；设置更新是按热更新、重应用配置还是重启 Android VPN 生效，只在 provider 层统一判定，页面不得各自猜测。

## 状态与失败语义

- 更新 provider 中的实体可以是乐观操作，但持久化失败必须执行已有回滚流程，不能假报保存成功。
- 延迟测试进度与测量结果分离：pending 状态由运行持有并在 `finally` 释放。Core 不回答属于通道/运行故障，不应把节点写成不可达。
- 出站探测统一使用 `RoutedProbe` 与 `routeTrackerProvider`。Core epoch 表示重置，route version 表示可能改道，host epoch 和 proxied 补充宿主变化；未同步时不能宣称缓存新鲜。
- 路由重置使结果失效；仅版本变化时批量检查命中路径，只重新请求出口确实变化的目标。可见性与 watch/unwatch 决定自动探测工作，不能另加一套 Core 状态触发器。
- IP 质量按出口 IP 缓存，成功结果持久化三天，失败不保存；禁用自动重试，避免继续消耗上游配额。

## 边界

职责归纳（未经用户确认）：本层拥有“用户想做什么”与业务状态，不拥有桌面子进程或 Android 服务仲裁；退出流程集中在 SystemAction/SystemExitCoordinator。provider 生成文件不是手工维护入口。

依据：`action.dart`、`actions/core.dart`、`actions/setup.dart`、`database.dart`、`route_state.dart`、`routed_probe.dart`、`ip_quality.dart`。对应测试在 `test/providers/`、`test/manager/core_manager_test.dart` 与 `test/manager/vpn_manager_test.dart`。
