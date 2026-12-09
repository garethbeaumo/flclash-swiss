---
id: flclash-storage
type: submodule-design
status: draft
title: 实体持久化与迁移
parent: flclash-app
---

# 实体持久化与迁移

## 职责

Drift 数据库持久化配置实体及其关系，包括 profiles、规则、组、代理、脚本和诊断缓存；SQLite 查询运行在后台连接上。应用偏好与配置文件由 common 的偏好存储负责，不是所有持久状态都进入 SQL。

数据库拥有 schema 演进、DAO 与行到模型的转换。边界归纳（未经用户确认）：这里是持久化事实的入口，业务页面不能绕过 DAO 自行迁移或把查询结果当成平台运行状态。

## 完整性与损坏策略

可恢复的实体行无法解码时，读取路径可以跳过并保留原始存储；这不是自动清理许可。规则与分组的严格读取不能统一改为静默跳过，否则会悄悄改变路由。删除损坏数据时必须使用可读取的原始标识，不依赖先成功解码。

迁移以已发布的数据形态为起点，而非任意开发中间态。同一未发布步骤必须能检查实际表/列形态并重入。改变 schema 必须重新生成 Drift 代码，不能手改 generated 文件。

后台 SQL 不保证 UI 映射免费：大量行转模型仍可发生在调用方 isolate，不能用“数据库在后台”证明大查询不会卡帧。

## 依据

`database.dart`、各 DAO 与 `converter.dart`；验证入口为 `test/database/`。持久化失败时 provider 的乐观回滚属于 `flclash-state`，不是 DAO 接管 UI 状态。
