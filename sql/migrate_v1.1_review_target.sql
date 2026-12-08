-- ============================================================
-- 增量迁移：daily_study_log 增加「当日复习目标」字段
-- 版本：v1.1（首页 Review 弹窗改造）
-- 说明：
--   用户在首页点 Review 卡片时填写「今日计划复习词数」，
--   App 会把这个值随学习记录一起提交，后台即可对比
--   「当日复习目标」与「实际完成复习数量」。
--   0 表示当天没有设置过目标。
-- 幂等：字段已存在时不会报错，可重复执行。
-- 执行：mysql --default-character-set=utf8mb4 word_memory < migrate_v1.1_review_target.sql
-- ============================================================
USE word_memory;

SET @col_exists = (
    SELECT COUNT(*) FROM information_schema.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE()
       AND TABLE_NAME = 'daily_study_log'
       AND COLUMN_NAME = 'target_review_count'
);

SET @ddl = IF(@col_exists = 0,
    'ALTER TABLE `daily_study_log` ADD COLUMN `target_review_count` INT NOT NULL DEFAULT 0 COMMENT ''用户当日设置的复习目标数（首页 Review 弹窗填写，0 表示未设置）'' AFTER `review_times`',
    'SELECT ''target_review_count 已存在，跳过'' AS msg');

PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- 校验
SELECT COLUMN_NAME, COLUMN_TYPE, COLUMN_DEFAULT, COLUMN_COMMENT
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = DATABASE()
   AND TABLE_NAME = 'daily_study_log'
   AND COLUMN_NAME = 'target_review_count';
