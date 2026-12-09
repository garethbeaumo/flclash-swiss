---
id: flclash-helper
type: module-design
status: draft
title: 桌面特权 Helper
parent: flclash-architecture
---

# 桌面特权 Helper

## 职责

独立 Rust 二进制在 Windows/Linux 提供账户范围的本地控制接口，启动经构建期摘要验证的 Core，持有其子进程并按 session 释放。它不是 Flutter 内嵌的 rust_api 库，也不承载业务配置或代理协议。

职责归纳（未经用户确认）：Helper 的职责是受约束的 Core 进程代理，不是通用高权限命令执行服务。客户端 lifecycle 仍负责最新意图和会话收敛，Helper 不能代替 Dart 推断用户最终意图。

## 控制边界

只接受安装所有者账户的本地连接：Windows 校验 owner SID，Linux 校验 owner uid；按协议校验地址、会话和 Core 可执行文件。新会话替换原有受管 Core 必须经过当前 hub 的同步路径，不能散落启动第二个子进程。

账户校验的局限由 `flclash-architecture` 的安全边界拥有；这里不得把同账户访问等同于已解决提权。禁止增加任意文件删除和任意命令执行接口。

Helper 未就绪或启动前失败时，应用可以退回非特权直接 Core；普通代理可工作不代表 TUN 仍可用。AppImage 的授权能力与非 systemd Linux 的 setuid 回退存在平台限制，不能统一承诺 Helper 可用。

## 依据

`src/main.rs` 选择平台入口；`src/service/hub.rs` 拥有会话、验证与进程控制。验证入口是本 crate 的 cargo test；Windows service 实现另需 Windows 上启用 windows-service feature。
