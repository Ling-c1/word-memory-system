-- ============================================================
-- 增量迁移：生词本模块（v1.2）
-- ------------------------------------------------------------
-- 1) 新建 user_word_notebook（生词本，独立于艾宾浩斯学习记录）
-- 2) daily_study_log 增加 new_notebook_count（当天新增生词数）
-- 幂等：可重复执行，已存在时只跳过、不报错。
-- 执行：mysql --default-character-set=utf8mb4 word_memory < migrate_v1.2_notebook.sql
-- ============================================================
USE word_memory;

-- ---------- 1. 生词本表 ----------
CREATE TABLE IF NOT EXISTS `user_word_notebook` (
  `id`               BIGINT   NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id`          BIGINT   NOT NULL COMMENT '用户ID',
  `word_id`          BIGINT   NOT NULL COMMENT '单词ID',
  `book_id`          BIGINT   NOT NULL COMMENT '单词所属词本ID（冗余，便于展示）',
  `review_count`     INT      NOT NULL DEFAULT 0 COMMENT '生词复习累计完成次数（A+B 双阶段都通过才 +1）',
  `last_review_date` DATE     DEFAULT NULL COMMENT '最近一次生词复习日期',
  `create_time`      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '加入时间',
  `update_time`      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_user_word` (`user_id`, `word_id`),
  KEY `idx_user` (`user_id`, `create_time`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '用户生词本表';

-- ---------- 2. daily_study_log.new_notebook_count ----------
SET @col_exists = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE()
       AND TABLE_NAME = 'daily_study_log'
       AND COLUMN_NAME = 'new_notebook_count'
);

SET @ddl = IF(@col_exists = 0,
    'ALTER TABLE `daily_study_log` ADD COLUMN `new_notebook_count` INT NOT NULL DEFAULT 0 COMMENT ''当天新增生词数（加入生词本时累加）'' AFTER `target_review_count`',
    'SELECT ''new_notebook_count 已存在，跳过'' AS msg');

PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- ---------- 校验 ----------
SELECT TABLE_NAME, COLUMN_NAME, COLUMN_TYPE, COLUMN_DEFAULT, COLUMN_COMMENT
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = DATABASE()
   AND ((TABLE_NAME = 'daily_study_log' AND COLUMN_NAME = 'new_notebook_count')
     OR (TABLE_NAME = 'user_word_notebook' AND COLUMN_NAME = 'review_count'));

SELECT COUNT(*) AS notebook_rows FROM `user_word_notebook`;
