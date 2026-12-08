-- ============================================================
-- 增量迁移：发布 App v1.6.0（version_code = 7）
-- ------------------------------------------------------------
-- 纯客户端更新：学习/复习卡片加醒目播放按钮、拼写练习改为
-- 「已复习过的词汇」的独立页面、应用图标换成「神」字书法。
-- 幂等：可重复执行，已存在同 version_code 时跳过。
-- 执行：mysql --default-character-set=utf8mb4 word_memory < migrate_v1.6_app_version.sql
-- ============================================================
USE word_memory;

INSERT INTO `app_version`
    (`platform`, `version_code`, `version_name`, `download_url`, `file_size`, `changelog`,
     `force_update`, `min_supported_code`, `published`)
SELECT 'android', 7, '1.6.0',
       'http://47.97.245.193/download/word-memory-v1.6.0.apk',
       57754254,
       CONCAT('1. 学习 / 复习卡片新增醒目播放按钮，随时听发音\n',
              '2. 拼写练习独立成页：练已经复习过的词汇，不再拼生词本\n',
              '3. 应用图标换成「神」字书法'),
       0, 1, 1
FROM DUAL
WHERE NOT EXISTS (
    SELECT 1 FROM `app_version` WHERE `platform` = 'android' AND `version_code` = 7
);

SELECT `version_code`, `version_name`, `file_size`, `force_update`, `published`
FROM `app_version` ORDER BY `version_code` DESC;
