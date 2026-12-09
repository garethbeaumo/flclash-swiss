---
id: flclash-editor
type: module-design
status: draft
title: 可复用文本编辑器
parent: flclash-architecture
depends-on: [flclash-native-runtime]
---

# 可复用文本编辑器

## 职责

本地 code_forge 包提供代码编辑控制器、视口、选择、输入法与编辑交互；由外部注入外观及辅助 UI。大文档的文本与文本索引留在 Rust rope/buffer；Dart 的 renderer 持有 ViewLineLayout，维护覆盖文档各行的行高估计、标志与前缀和树，并逐步测量可见行。Dart 并非只保留视口规模的数据，文档级布局元数据的内存和更新成本仍属于 Dart。

日常编辑和绘制只按需取文本，不能因此把完整大文档反复复制回 UI isolate。

应用的 `lib/pages/editor.dart` 与 `lib/features/editor` 负责 FlClash 的文件读取保存、YAML 语义与补全；这些不是可复用插件的业务职责。文件通过 openEditorFile 打开，编辑结果通过异步 EditorContent 获取，不在 UI isolate 先读成完整字符串。

## 范围与限制

上游裁剪范围沿用本目录 README：只保留 FlClash 使用的能力，不恢复未使用的多光标、RTL、LSP 等完整编辑器平台功能。README 继续作为来源资料，不纳入规格节点。

IME 只持有局部文本窗口，Gboard 面板的全选/复制可能受该窗口范围限制；不能宣称等同于整个文档的操作。触摸与输入法路径仍需要真实平台验证，host widget 测试不能替代。

职责归纳（未经用户确认）：插件不读取应用 provider 或 Core，不持有 profile 生命周期；调用方拥有文件与保存策略。原生缓冲句柄与控制器必须由创建它们的 owner 释放。

## 依据

`lib/code_forge/controller.dart`、本目录 README 与 Rust editor API。测试入口为根包 `test/plugins/code_forge/`，涉及原生缓冲的测试需要同源码构建的 Rust 库。
