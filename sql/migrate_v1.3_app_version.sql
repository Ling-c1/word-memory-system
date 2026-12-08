-- ============================================================
-- 增量迁移：App 版本更新（v1.3）
-- ------------------------------------------------------------
-- 新建 app_version（版本发布表）。客户端启动时带 versionCode 调
-- GET /api/app/version，服务端返回最高已发布版本，客户端据此弹更新框。
-- 幂等：可重复执行，表已存在时只跳过。
-- 执行：mysql --default-character-set=utf8mb4 word_memory < migrate_v1.3_app_version.sql
-- ============================================================
USE word_memory;

CREATE TABLE IF NOT EXISTS `app_version` (
  `id`                 BIGINT      NOT NULL AUTO_INCREMENT COMMENT '主键',
  `platform`           VARCHAR(20) NOT NULL DEFAULT 'android' COMMENT '平台：android',
  `version_code`       INT         NOT NULL COMMENT '版本序号（客户端比较依据，必须递增）',
  `version_name`       VARCHAR(32) NOT NULL COMMENT '版本名，如 1.3.0',
  `download_url`       VARCHAR(500) NOT NULL COMMENT 'APK 下载地址',
  `file_size`          BIGINT      NOT NULL DEFAULT 0 COMMENT 'APK 字节数',
  `changelog`          TEXT        COMMENT '更新日志（换行分隔）',
  `force_update`       TINYINT     NOT NULL DEFAULT 0 COMMENT '1=强制更新 0=可跳过',
  `min_supported_code` INT         NOT NULL DEFAULT 0 COMMENT '低于该版本号一律强制更新',
  `published`          TINYINT     NOT NULL DEFAULT 1 COMMENT '1=已发布 0=草稿（客户端不可见）',
  `create_time`        DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time`        DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_platform_code` (`platform`, `version_code`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = 'App 版本发布表';

-- 初始数据：当前线上版本 1.2.0（code=3）。
-- 下载地址指向 Nginx 的 /download 静态目录，之后发新版只要再插一条更大的 version_code。
INSERT INTO `app_version`
    (`platform`, `version_code`, `version_name`, `download_url`, `file_size`, `changelog`,
     `force_update`, `min_supported_code`, `published`)
SELECT 'android', 3, '1.2.0',
       'http://47.97.245.193/download/word-memory-v1.2.0.apk',
       57474515,
       '1. 复习改为 A（英→中）+ B（中→英）双阶段，两阶段都通过才算完成\n2. 新增生词本：背词卡片点星标收藏，独立复习\n3. 首页 Learn 改为先选词本再背',
       0, 0, 1
FROM DUAL
WHERE NOT EXISTS (
    SELECT 1 FROM `app_version` WHERE `platform` = 'android' AND `version_code` = 3
);

-- ---------- 校验 ----------
SELECT `id`, `platform`, `version_code`, `version_name`, `published`, `force_update`
  FROM `app_version` ORDER BY `version_code` DESC;
