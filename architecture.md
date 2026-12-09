---
id: flclash-architecture
type: architecture-design
status: draft
title: FlClash 系统架构与模块边界
parent: flclash-goals
---

# 系统架构与模块边界

## 架构依据

本图谱来自现有源码与 `AGENTS.md`，不引入运行行为变更。新节点的职责划分是对现状的归纳，未经用户审核。

## 运行拓扑与依赖

Flutter 应用（`flclash-app`）组合界面、状态与 Core 客户端。Android 将 Go Core 装入应用进程；桌面以独立 Go 进程运行。两种平台共用方法及事件协议，但不共用进程所有权模型。

跨模块运行依赖在此集中记录：

- Flutter 的 Core 客户端在 Android 经 MethodChannel 进入 `flclash-android`，再通过 `:core` 封装的 gomobile API 调用 `flclash-go-core`。只有 Android 的 `Core.kt` 直接使用生成的 `Mobile` 类。
- 桌面客户端经 `flclash-native-runtime` 的本地 IPC 原语提供监听端点，由 Go Core 主动连接；RPC 与生命周期仍由 Dart 持有。使用 Helper 时，Dart 经本地 HTTP 请求 `flclash-helper`，由其持有 Go 子进程。
- 应用编辑页面组合配置语义、补全与 `flclash-editor`；编辑器依赖 `flclash-native-runtime` 的 Rust 文本缓冲能力。原生桥另提供脚本执行与桌面热键。
- 应用通过本地 `window`、`tray`、`proxy`、`wifi_ssid` 插件访问宿主能力。它们分别封装平台差异，不将进程生命周期移入这些 UI 集成。

构建依赖不等于运行依赖：`flclash-build` 准备桌面 Core 与 Helper；`rust_api` 自己的 hook 构建运行时 Rust 库；Android `:core` 的 Gradle 构建 gomobile AAR。发行打包由根目录 `setup.dart` 组合。

## 必须保持的系统约束

生命周期决策只有一个平台所有者：桌面为 `DesktopCoreLifecycle`，Android 为 `ServiceState` 的意图仲裁与 `ServiceController` 的运行绑定。UI/provider 可请求转移，不能另起一套启动、杀进程或服务运行真相。共享退出由 `SystemAction` / `SystemExitCoordinator` 收敛。

设置按读取时机选择热更新、配置重应用或用户确认的 Android VPN 重启。配置重应用、协议传输和数据库查询不得将随用户数据增长的大量同步计算放到 UI isolate；算法先保持线性或缓存，再决定 isolate 边界。

安全模式由宿主集成所有者读取标志，禁止系统代理、VPN/TUN、DNS、启动项和配置派生监听器等宿主改动；不能通过改写用户设置实现。代理启动本地应用时只允许运行安全模式，且只能按已记录 PID 结束自己启动的进程。

## 安全与已知限制

Local Trust Boundary：Helper 的账户校验拦截其他账户，不隔离同账户进程。能够冒充控制端的同账户进程仍可驱动特权 Core 的文件操作；上游词法路径检查也不防止家目录内符号链接逃逸。这是尚未消除的用户到 root/SYSTEM 提权风险，不可宣称已由账户校验或 IPC 会话验证解决。

配置可保留部分额外入站与系统时钟行为；安全模式会清除这些效果，但正常模式不能被描述为任意配置都受应用网络开关完全约束。不得通过 Core 或 Helper IPC 增加通用文件删除接口，也不得扩大现有特权文件操作入口。

跨语言 envelope、事件背压与响应落盘契约由 `flclash-core-client` 和 `flclash-go-core` 各自拥有；平台生命周期细节见对应模块。
