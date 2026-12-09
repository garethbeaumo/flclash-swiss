---
id: flclash-go-core
type: module-design
status: draft
title: mihomo 集成与 Core 协议服务
parent: flclash-architecture
---

# mihomo 集成与 Core 协议服务

## 职责

Go 包封装 mihomo，提供配置解析/应用、代理选择、延迟与出站探测、连接、日志、资源和路由观测。`cmd/core` 是桌面入口，`mobile` 是 gomobile 可绑定接口；Android 的 TUN 通过 VPN 文件描述符建立，桌面由独立进程运行。

职责归纳（未经用户确认）：包装层负责适配 FlClash 协议，不复制 mihomo 的路由引擎。`Clash.Meta` 随仓库一同检出，来源为 chen08209/Clash.Meta 的 FlClash 分支。缺陷优先在包装边界解决，以便后续同步内核。

## 方法与事件

跨语言 envelope 的客户端契约由 `flclash-core-client` 拥有。处理器通过 `methodHandlers` 注册，分发层已为每次调用提供 goroutine 与 panic 恢复；为回答调用再次启动 goroutine 会破坏这个边界。超过 1 MiB 的响应落入 home 下的 responses 目录，启动清理遗留内容。

事件投递不阻塞 Core 工作。state、priority、bulk 队列隔离背压；priority/bulk 只淘汰各自最旧项，DNS 不淘汰。state 的 enqueue 不逐出旧事件，但满队列仍可丢弃新事件，不能误写为可靠无损投递。批处理在条数或时间阈值到达时发送，并给 bulk 保留机会。发送故障走 stderr 的 delivery 日志，不能回流事件日志造成递归。

## 配置与并发约束

大型 profile 的 proxies/groups/rules 留在 Go，普通构建通过摘要和 overlay 合并，避免反复跨桥搬运全量 YAML；脚本扩展需要全量配置是现有例外。应用失败回滚默认配置后直接返回错误，不额外停止监听器。

代理选择使用 selectMu，配置锁嵌套顺序为 configMu → selectMu；不得修改 mihomo 共享的代理缓存 map。路由 epoch/version 与命中路径在这里生成，UI 不能自己推测 Core 是否改道。

Android 回调接口返回 error，撤销 TUN 回调时仍检查有效性；socket hook 安装后不清空，以免并发拨号解引用空函数。包装层不引入 cgo，保持不依赖 NDK 的 Android vet 路径。

## 验证与详细约束

依据：`protocol.go`、`method.go`、`message.go`、`server.go`、`profile_base.go`、`route.go` 与 `lib.go`。Go 包测试和 vet 验证包装层，Dart 协议契约测试验证跨语言一致性；不为本目录新增覆盖率采集。
