---
id: flclash-app
type: module-design
status: draft
title: Flutter 应用组合与交互
parent: flclash-architecture
---

# Flutter 应用组合与交互

## 职责

`main.dart` 初始化 Rust、系统与 bootstrap 后挂载应用；`bootstrap.dart` 负责配置迁移、数据目录占用、provider 容器、平台端口绑定和首次应用初始化。启动 Core 前必须通过免责声明；Android 启动恢复由 BootGuard 的持久化启动记录判断，而不是把任意运行期崩溃都视为失败启动。

`application.dart` 的 manager 栈把平台事件、主题、Core、连通性与页面组合起来。页面、业务组件和 feature 适配层负责交互，不接管宿主进程所有权。`models` 包含配置及实体序列化，也有注入校验回调的文件行为，并非严格纯领域层。

## 子模块边界与依赖

边界归纳（未经用户确认）：此节点拥有应用级组合与未独立成模块的 common/models/manager/pages/views/widgets/features；独立节点只用于已有明确协议、存储或依赖约束的边界，不为每个目录建规格。

- 页面、业务组件与 manager 消费 `flclash-state`、模型和 `flclash-ui`；可复用 UI 不反向依赖业务。
- 状态编排消费 `flclash-storage` 与 `flclash-core-client`；存储消费模型/common。Core 的 Android 适配也读取 provider 派生的共享状态，因此不能宣称客户端与 provider 完全单向分层。
- `flclash-core-client` 按平台组合 Android 适配或 `flclash-desktop-core`；后者只通过租约持有进程。
- common 的公共依赖闭包通过 app ports 隔离窗口、托盘与导航实现，bootstrap 绑定实际端口；不可让 common barrel 间接引入页面或桌面实现。

有 `Ref` 的业务代码通过 provider 取得 Core 等可替换句柄；UI 不直接读取 `globalState.container` 或裸 `coreController`。测试使用容器局部替身，避免进程单例掩盖错误依赖。

## 依据与验证入口

源码：`main.dart`、`bootstrap.dart`、`application.dart`、`common/app_ports.dart`。边界检查：`test/lint/ui_layering_test.dart`、`platform_layering_test.dart`、`ui_layer_singleton_test.dart`。
