---
id: flclash-android
type: module-design
status: draft
title: Android 服务意图与 VPN 集成
parent: flclash-architecture
depends-on: [flclash-go-core]
---

# Android 服务意图与 VPN 集成

## 职责与内部依赖

Android 支持 Flutter 附着运行，也支持无 Flutter engine 时从磁贴、通知、Always-on VPN 等原生入口恢复运行。两者必须汇合到同一服务意图所有者。

`:app` 依赖 `:service`、`:core` 与 `:common`；`:service` 依赖 `:core` 与 `:common`。意图仲裁实际位于 `android/app` 的 `ServiceState` / `ServiceStateMachine`，不是因为名为 service 就放到 `:service` 中。`:core` 的 `Core.kt` 封装生成的 gomobile 类；`:service` 提供 VPN/代理服务和隧道实现。

## 唯一运行真相

Flutter start/stop 的 MethodChannel 返回仅表示已提交，不等待权限、绑定或 TUN。ServiceState 保存最新 RunRequest，通过准备锁与转移锁串行化工作，旧请求凭身份被淘汰；ServiceController 独占绑定与 runtime，两者一起设置或清空。

RunState 由 publish 根据最新意图、转移与 runtime 派生，步骤中不得另设“是否运行”副本。引擎退出仅清除事件监听，不遗弃仍运行的 VPN 绑定；磁贴停止和系统撤销不依赖 Flutter 才能执行。

原生 stopped 报告携带最后收到的 Flutter 命令 revision；Dart 丢弃过时报告及不应覆盖按需暂停意图的报告。通用服务创建/销毁是证据，不自动成为用户意图。

## 系统回调与线程边界

Always-on 启动与 revoke 经受保护的广播汇入意图仲裁。goAsync 的 PendingResult 无论正常结束还是 watchdog 释放都只 finish 一次；watchdog 不取消或反转底层运行意图。

Core 方法在后台 task queue 接收；大型事件编码与 DNS 刷新不放到主线程，只有发回 Dart 的必要工作回主线程。Android UI 与 Flutter UI 共享线程，不能把原生主线程工作视为免费。

职责归纳（未经用户确认）：本模块决定服务如何兑现最新意图，不决定 Flutter 当前 profile 的业务编辑。无引擎 quickSetup 使用持久化 SharedState；重新附着时优先接管已有运行，避免无必要的重复配置加载。

验证入口为 `android/tests` 和各模块单元/编译任务；Always-on、权限 UI、系统撤销及快速启停仍需设备或模拟器验证，编译不能证明系统回调正确。
