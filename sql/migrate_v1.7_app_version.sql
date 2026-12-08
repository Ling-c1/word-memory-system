-- ============================================================
-- 增量迁移：发布 App v1.7.0（version_code = 8）
-- ------------------------------------------------------------
-- 纯客户端更新：首页今日进度拆成「新学 / 复习」两条独立进度，
-- 并支持自定义今日新学多少个词（覆盖词本自身的每日新词上限）。
-- 幂等：可重复执行，已存在同 version_code 时跳过。
-- 执行：mysql --default-character-set=utf8mb4 word_memory < migrate_v1.7_app_version.sql
-- ============================================================
USE word_memory;

INSERT INTO `app_version`
    (`platform`, `version_code`, `version_name`, `download_url`, `file_size`, `changelog`,
     `force_update`, `min_supported_code`, `published`)
SELECT 'android', 8, '1.7.0',
       'http://47.97.245.193/download/word-memory-v1.7.0.apk',
       57836285,
       CONCAT('1. 首页今日进度拆成「新学」和「复习」两条独立进度\n',
              '2. 可自定义今日新学多少个词，随时改目标\n',
              '3. 进度条右侧新增「设目标 / 改目标」入口'),
       0, 1, 1
FROM DUAL
WHERE NOT EXISTS (
    SELECT 1 FROM `app_version` WHERE `platform` = 'android' AND `version_code` = 8
);

SELECT `version_code`, `version_name`, `file_size`, `force_update`, `published`
FROM `app_version` ORDER BY `version_code` DESC;
