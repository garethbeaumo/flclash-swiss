---
id: flclash-native-runtime
type: module-design
status: draft
title: Rust 原生能力桥接
parent: flclash-architecture
---

# Rust 原生能力桥接

## 职责

Flutter Rust Bridge 提供文本缓冲/编辑算法、受限脚本执行，以及桌面的本地 IPC 和全局热键。Rust API 层做薄适配，算法放在 editor、script、ipc、hotkey 内部模块中；公共生成绑定由同一份 API 定义产生。

IPC/热键的桌面依赖在 Android 上被排除，但 API 模块声明保持共同生成表面。Android 不应因导入共同绑定而引入桌面窗口或 socket 依赖。

## 能力与所有权

文本留在 Rust rope/buffer，Dart 请求所需视口与编辑操作；不能为每次编辑或布局把完整大文档复制回 Dart。脚本运行受时间与内存限制，不作为持久应用状态或宿主权限入口。

IPC 提供 IpcServer、连接事件与帧 I/O；Dart 拥有 RPC ID、方法超时、Core 会话与进程租约。Unix socket 仅接纳同 euid 或 root，支持特权 Core；Windows 对端进程身份由 Dart 启动租约核验，不能把 Unix 检查误当成 Windows 已有保障。

帧布局（4 字节小端长度与 64 MiB 上限）已不属于本 crate 私有实现，而是 `rust/crates/ipc-frame`：同步读写给桌面客户端，异步读经 `tokio` feature 给本 crate。任何客户端都不得再写一份，否则上限或布局会在无编译错误的情况下与 Core 分歧；修改帧格式必须同步 `core/server.go` 的 `readFrame`。

职责归纳（未经用户确认）：原生库封装计算和系统原语，不接管业务 provider、服务意图或 Core 启停决策。跨能力依赖保持在 API 组合层可见，不让编辑器暗中依赖桌面生命周期。

## 构建与验证

本插件 hook 构建 Rust 运行时库；不要与构建 Core/Helper 的 setup hook 混淆。`rust/src/api/` 修改后运行 flutter_rust_bridge_codegen，禁止手改生成输出。

验证入口为 `rust/` 的 `cargo test --workspace`，以及根包中加载真实库的编辑器和 IPC 测试。不带 `--workspace` 只跑本 crate，会跳过 `crates/ipc-frame` 的帧测试，因此不作为帧格式的验收证据。生成接口可编译不代表原生库已经按同一源码构建。
