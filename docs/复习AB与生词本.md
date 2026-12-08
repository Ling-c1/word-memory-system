# 复习 AB 双阶段与生词本（v1.2）

本文说明 v1.2 新增的复习调度规则、生词本模块与对应数据结构。
**艾宾浩斯节点、三档间隔、词本导入、TTS、离线同步均未改动。**

---

## 一、复习 AB 双阶段

### 1. 两个阶段

| 阶段 | 方向 | 卡片正面 | 说明 |
| --- | --- | --- | --- |
| A | 英 → 中 | 英文 + 音标 | 判断「认识 / 不认识」 |
| B | 中 → 英 | 中文释义 | 看中文回忆英文 |

### 2. 状态流转

```
取词 → 先跑 A
  A【认识】  → 打上 A 通过标记 → 回队尾（中间穿插其它词，不立刻考 B）
  A【不认识】→ 清空标记        → 回队尾 → 下次重走 A
带 A 标记的卡片被再次取出 → 跑 B
  B【认识】  → A+B 通关 → 出队 → 走艾宾浩斯更新复习日期 → 计入「已完成」
  B【不认识】→ 清空 A 标记 → 回队尾 → 下次从头跑 A
```

要点：

- **A 通过后不会紧接着考 B**，卡片回到队尾，必须等队列里其它卡片走完一轮再被抽到。
- **A 已通过标记只在本次会话有效**，退出背词页即丢弃，不写任何持久化数据，
  因此每日复习池与「未复习顺延」逻辑完全不受影响。
- **只有 B 通过才调用艾宾浩斯**（提交 `know`），A 的任何结果都不改复习日期。
- **只有 A+B 都通过才计入「已完成」**，仅 A 通过不进 `review_word_count`。

### 3. 代码位置

| 内容 | 文件 |
| --- | --- |
| 状态机 `AbPhase` / `AbCard` / `AbSession` | `app/lib/services/ab_scheduler.dart` |
| 3D 翻转卡片 | `app/lib/widgets/review_flip_card.dart` |
| 背词页接入（答题→自动翻面→切词） | `app/lib/pages/study_page.dart` |
| 单元测试 | `app/test/ab_scheduler_test.dart`、`app/test/review_flip_card_test.dart` |

### 4. 卡片交互

选择「认识 / 不认识」后：

1. 卡片自动 3D 翻转（420ms）到答案面，展示英文 + 音标 + 释义 + 例句；
2. 背面底部出现结果胶囊（认识 / 不认识）；
3. 停留 1.6s 自动切下一词，也可以点「下一个」立即继续；
4. 切词时先翻回正面再换内容，避免看到文字跳变。

---

## 二、生词本

### 1. 入口与交互

- 底部导航新增 **生词本** 独立页面（第 2 个 Tab）。
- 复习 / 新词卡片右上角有**星标**，点一下加入或移出生词本。
- 生词本页展示总数、今日新增、已复习过数量，支持搜索、下拉刷新、点条目看详情与撤销移出。

### 2. 与每日复习池的关系

- 生词本**完全独立**：加入生词不会让该词自动进入首页 Review 的到期池，
  也不会改变艾宾浩斯排期。
- 生词复习**必须手动发起**（生词本页「开始生词复习」），
  复用同一套 A/B 状态机，A+B 都通过才 `review_count + 1`。
- 生词复习不写 `user_word_record`，只更新 `user_word_notebook`。

### 3. 数据结构

```sql
CREATE TABLE `user_word_notebook` (
  `id`               BIGINT NOT NULL AUTO_INCREMENT,
  `user_id`          BIGINT NOT NULL,
  `word_id`          BIGINT NOT NULL,
  `book_id`          BIGINT NOT NULL,
  `review_count`     INT NOT NULL DEFAULT 0,   -- A+B 都通过才 +1
  `last_review_date` DATE DEFAULT NULL,
  `create_time`      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `update_time`      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_user_word` (`user_id`, `word_id`),
  KEY `idx_user` (`user_id`, `create_time`)
) COMMENT '用户生词本表';
```

`daily_study_log` 新增 `new_notebook_count`（当天新增生词数）。
该值由服务端在「真正新加入」时 +1，重复加入与移出都不计数；
`upsertCount` 的 INSERT 列表不含该列，复习提交不会把它覆盖成 0。

### 4. 接口

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/notebook?keyword=` | 生词列表 |
| GET | `/api/notebook/ids` | 全部生词 ID（卡片星标态） |
| GET | `/api/notebook/count` | 生词总数 |
| POST | `/api/notebook/{wordId}` | 加入（已存在返回 `false`，不重复计数） |
| DELETE | `/api/notebook/{wordId}` | 移出 |
| POST | `/api/notebook/{wordId}/reviewed` | 生词复习 A+B 通过后打卡 |

客户端本地优先：加入 / 移出先写 Hive，再异步同步；
失败的操作留在 `notebook_pending` 队列，下次进生词本或提交记录时自动补传。
账号注销时会一并清除生词本数据。

### 5. 管理后台

- 每日学习记录表新增 **新增生词** 列（橙色胶囊）。
- 用户详情页汇总新增 **生词本数量**、**累计新增生词**。
- Excel 导出同步增加该列。

---

## 三、迁移

```bash
# 云端（root 执行，应用账号 wordmem 无 DDL 权限）
mysql --default-character-set=utf8mb4 word_memory < sql/migrate_v1.2_notebook.sql
```

幂等：表 / 列已存在时只跳过不报错，可重复执行。
