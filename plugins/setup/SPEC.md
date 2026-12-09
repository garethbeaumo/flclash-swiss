---
id: flclash-build
type: module-design
status: draft
title: 原生构建与产物准备
parent: flclash-architecture
depends-on: [flclash-go-core, flclash-helper]
---

# 原生构建与产物准备

## 职责

Flutter build hook 把桌面 Go Core 与 Windows/Linux Rust Helper 构建、缓存并准备到 libclash；可复用构建逻辑在纯 Dart 的 setup_hooks 包。根目录 setup.dart 负责平台打包和发行产物，不让业务启动路径承担编译职责。

职责归纳（未经用户确认）：构建时依赖在此组合，运行时进程控制仍属于各平台 owner。Helper 构建嵌入对应 Core 的 SHA256，不能把任意旧产物与新 Helper 混装。

## 发行命名

安装包文件使用 `FlClash-SwissStyle-<version>-<platform>-<architecture>` 前缀与相应扩展名；Windows 安装器保留 setup 后缀。setup.dart 通过 distributor 的 artifact-name 模板控制下载文件名，不能为改名而改动 distribute_options 的 app_name，因为后者同时影响已安装二进制与包身份。

## 缓存与开关约束

指纹包含工具链与输入源码；命中缓存也可能需要 Go、cargo/rustc 可用。Flutter test 和根包 dart run 同样触发 hook，不能把纯 Dart 用例误认为无原生工具链前提。

setup 与 rust_api 的 build_assets 开关各自独立。临时验证可以关闭相应构建，但不得提交 false；发行打包拒绝 setup 构建被禁用，防止误带 libclash 中的陈旧文件。关闭 Rust 构建并不意味着编辑器/IPC 测试无需原生库。

Android AAR 由 :core Gradle 的 gomobile 任务负责，不是桌面 hook 的产物；插件原生平台代码也必须经过目标平台编译，Dart analyze 不能替代。

## 自动构建与正式发布

GitHub Actions 在推送 main、向 main 提交拉取请求或手动触发时构建 Windows x64、Android 和 macOS Apple Silicon。日常构建使用 pre 环境，安装包保存在该次运行的 Artifacts 中。缺少正式签名的 Android 预览包使用 .dev 应用 ID。

正式版使用 vX.Y.Z 标签。在各目标桌面系统运行 `dart setup.dart <platform> --env stable`，Android 可在任一支持的构建主机打包。发布前运行 Dart、插件、Go、Android、Rust 和 Windows Helper 检查，并为安装包生成 SHA256SUMS。安装包与校验文件由维护者上传至 garethbeaumo/flclash-swiss 的正式 Release。

Android 正式打包需提供 `android/app/keystore.jks`，并在 `android/local.properties` 中配置 storePassword、keyAlias 和 keyPassword。后续版本沿用同一发布密钥。开发包可使用调试签名和 .dev 应用 ID。

## 验证入口

setup_hooks 是纯 Dart 包，在其目录用 dart test，避免对 setup 插件使用 flutter test 再次执行被测构建 hook。
