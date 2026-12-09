---
id: flclash-desktop-core
type: submodule-design
status: draft
title: 桌面 Core 生命周期与进程租约
parent: flclash-core-client
depends-on: [flclash-native-runtime, flclash-helper]
---

# 桌面 Core 生命周期与进程租约

## 职责与子系统依赖

`DesktopCoreLifecycle` 是最新期望意图的收敛器，不是逐条执行的启动队列。每个请求分配单调 revision，结果区分 applied、coalesced、superseded；closed 不可恢复。

本模块内部依赖在此集中记录：lifecycle 通过 launcher 取得直接进程或 Helper 的 `CoreProcessLease`，通过 transport 等待指定会话连接；RPC client 在 transport 上关联请求与响应。transport 可替换绑定，让 RPC 订阅在重建监听端点后仍有效。CoreService 位于父模块，仅组合这些部分。

## 所有权约束

- 每个运行会话保留 owner、lease、PID、session ID 与连接 generation。启动匹配会话；Windows 还比较命名管道对端 PID 与启动租约返回的 PID。
- 停止同时等待进程退出和匹配 generation 断开；缺少断开证据时重建 transport，避免旧连接污染下一次启动。
- 进程退出未确认时保留租约，禁止下一次 start/restart 制造第二个活动实例；仅终态 close 可尽力清理后继续退出。
- 意外断开或监听服务失败转换为 lifecycle failure，清理自己持有的进程，并沿正常崩溃事件路径报告。

职责归纳（未经用户确认）：平台以外的业务层只提交意图，不持有 process handle。租约释放幂等，不得按名称杀死机器上所有 Core。

## 失败语义

RPC 独立管理连接等待、方法超时及 pending completer；断开或关闭终结挂起请求。RPC 超时不自动重启 Core，也不能当成代理节点不可达。

依据：`lifecycle.dart`、`launcher.dart`、`transport.dart`、`rpc_client.dart`、`helper_client.dart`。验证入口为 `test/core/desktop/`；真实 socket 测试另需 Rust 库。
