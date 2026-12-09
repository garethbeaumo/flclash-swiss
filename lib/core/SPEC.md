---
id: flclash-core-client
type: submodule-design
status: draft
title: 跨平台 Core 接口与协议适配
parent: flclash-app
---

# 跨平台 Core 接口与协议适配

## 职责

`CoreController` 是业务侧统一入口，选择 Android `CoreLib` 或桌面 `CoreService`，并负责 Core home、资源准备与配置校验。`CoreHandlerInterface` 保持平台间一致的方法语义；controller 的 close 与平台 close 都是终态且幂等。

Android 适配等待连接准备、同步服务共享状态，并经 `lib/plugins/service.dart` 发出平台调用。桌面 `CoreService` 只组合 transport、launcher、lifecycle、RPC 与崩溃事件桥，不另写生命周期状态机。

## 协议契约

调用使用 `CoreMethodCall(id, method, arguments)`，响应使用 `CoreMethodResponse` 的 id、result、error 及可选 file。arguments、result 和批量事件保持结构化 JSON，不能再次编码成嵌套 JSON 字符串。

响应携带 file 时，先由 `resolveSpilledResponse` 在 `<home>/responses/` 内验证路径、读取、隔离解码并删除文件，再消费结果。文件落盘是大型响应的传输机制，不是允许任意路径读取的通用 API。

事件兼容单对象与批列表。单个观察者异常不能阻断其他事件或观察者。平台无响应不是业务负面结果：消息型方法与普通结果方法按现有错误/空值契约处理。

## 边界

职责归纳（未经用户确认）：本层适配协议与平台入口；桌面进程收敛属于子模块 `flclash-desktop-core`，Android 服务所有权属于 `flclash-android`，不得由 controller、provider 或 widget 直接启动或终止额外进程。

协议核验入口：`test/core/protocol_contract_test.dart`；组合、终态关闭与 Android 适配测试位于 `test/core/`。
