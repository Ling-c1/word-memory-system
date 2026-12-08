-- ============================================================
-- 英语单词记忆系统 —— MySQL 8 建表脚本
-- 说明：所有与“复习到期”相关的时间字段统一使用 DATE 类型，
--       艾宾浩斯记忆曲线只按自然天计算，不存时分秒。
-- ============================================================
CREATE DATABASE IF NOT EXISTS word_memory DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
USE word_memory;

-- ------------------------------------------------------------
-- 1. 用户表（普通用户 + 超级管理员，用 role 区分，管理员无注册入口）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `user`;
CREATE TABLE `user` (
  `id`          BIGINT       NOT NULL AUTO_INCREMENT COMMENT '主键',
  `phone`       VARCHAR(20)  NOT NULL COMMENT '手机号（登录账号）',
  `username`    VARCHAR(50)  DEFAULT NULL COMMENT '用户名（可选，账号密码登录）',
  `password`    VARCHAR(100) NOT NULL COMMENT '密码（BCrypt 加密）',
  `nickname`    VARCHAR(50)  DEFAULT NULL COMMENT '昵称',
  `avatar`      VARCHAR(255) DEFAULT NULL COMMENT '头像地址',
  `role`        VARCHAR(20)  NOT NULL DEFAULT 'USER' COMMENT '角色：USER 普通用户 / ADMIN 超级管理员',
  `status`      TINYINT      NOT NULL DEFAULT 1 COMMENT '状态：1 正常 / 0 禁用',
  `create_time` DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '注册时间',
  `update_time` DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_phone` (`phone`),
  KEY `idx_create_time` (`create_time`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '用户表';

-- ------------------------------------------------------------
-- 2. 词本表
--    type = 1 官方词本（user_id 固定为 0，所有用户可见）
--    type = 2 自定义词本（user_id 为创建者，私有）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `word_book`;
CREATE TABLE `word_book` (
  `id`          BIGINT       NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id`     BIGINT       NOT NULL DEFAULT 0 COMMENT '所属用户ID，0 表示官方公共词本',
  `name`        VARCHAR(100) NOT NULL COMMENT '词本名称',
  `type`        TINYINT      NOT NULL DEFAULT 2 COMMENT '类型：1 官方 / 2 自定义',
  `tag`         VARCHAR(50)  DEFAULT NULL COMMENT '官方词本标签：高考/四级/六级/考研…',
  `description` VARCHAR(255) DEFAULT NULL COMMENT '简介',
  `cover`       VARCHAR(255) DEFAULT NULL COMMENT '封面图',
  `word_count`  INT          NOT NULL DEFAULT 0 COMMENT '单词数量',
  `deleted`     TINYINT      NOT NULL DEFAULT 0 COMMENT '逻辑删除：0 未删 / 1 已删',
  `create_time` DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  KEY `idx_user` (`user_id`, `deleted`),
  KEY `idx_type` (`type`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '词本表';

-- ------------------------------------------------------------
-- 3. 单词表（导入字段：单词,音标,中文释义,例句,例句翻译,图片url）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `word`;
CREATE TABLE `word` (
  `id`          BIGINT       NOT NULL AUTO_INCREMENT COMMENT '主键',
  `book_id`     BIGINT       NOT NULL COMMENT '所属词本ID',
  `word`        VARCHAR(64)  NOT NULL COMMENT '英文单词',
  `phonetic`    VARCHAR(64)  DEFAULT NULL COMMENT '音标',
  `meaning`     VARCHAR(512) DEFAULT NULL COMMENT '中文释义',
  `sentence`    TEXT         COMMENT '例句',
  `sentence_cn` TEXT         COMMENT '例句翻译',
  `image_url`   VARCHAR(512) DEFAULT NULL COMMENT '配图地址（可为空，为空时卡片自动隐藏图片区域）',
  `sort`        INT          NOT NULL DEFAULT 0 COMMENT '排序号，保证导入顺序',
  `create_time` DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (`id`),
  KEY `idx_book` (`book_id`, `sort`),
  KEY `idx_word` (`word`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '单词表';

-- ------------------------------------------------------------
-- 4. 用户单词学习记录表（核心）
--    每个用户 + 每个单词 一条记录，记录艾宾浩斯进度
--    stage：已完成复习次数（0 表示从未学习）
--    next_review_date：计划下次复习日期，队列生成只比较这个 DATE
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `user_word_record`;
CREATE TABLE `user_word_record` (
  `id`                BIGINT   NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id`           BIGINT   NOT NULL COMMENT '用户ID',
  `book_id`           BIGINT   NOT NULL COMMENT '词本ID',
  `word_id`           BIGINT   NOT NULL COMMENT '单词ID',
  `first_study_date`  DATE     DEFAULT NULL COMMENT '首次学习日期',
  `last_review_date`  DATE     DEFAULT NULL COMMENT '上次复习日期',
  `next_review_date`  DATE     DEFAULT NULL COMMENT '计划下次复习日期（只到天）',
  `stage`             TINYINT  NOT NULL DEFAULT 0 COMMENT '记忆阶段：已完成复习次数 0~6',
  `review_count`      INT      NOT NULL DEFAULT 0 COMMENT '累计复习次数（含首次学习）',
  `mastered`          TINYINT  NOT NULL DEFAULT 0 COMMENT '掌握标记：1 已掌握（不再进入队列）',
  `last_result`       TINYINT  DEFAULT NULL COMMENT '最近一次结果：1 认识 / 2 模糊 / 3 不认识',
  `create_time`       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time`       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_user_word` (`user_id`, `word_id`),
  KEY `idx_queue` (`user_id`, `book_id`, `next_review_date`),
  KEY `idx_mastered` (`user_id`, `mastered`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '用户单词学习记录表（艾宾浩斯核心表）';

-- ------------------------------------------------------------
-- 5. 用户每日学习统计表（后台看板 / 趋势图 / 报表导出的唯一数据源）
--    每用户每天一条，学习结果提交时实时累加
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `daily_study_log`;
CREATE TABLE `daily_study_log` (
  `id`                 BIGINT   NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id`            BIGINT   NOT NULL COMMENT '用户ID',
  `study_date`         DATE     NOT NULL COMMENT '学习日期（只到天）',
  `new_word_count`     INT      NOT NULL DEFAULT 0 COMMENT '当天新增新词数（去重）',
  `review_word_count`  INT      NOT NULL DEFAULT 0 COMMENT '当天复习单词数（去重）',
  `review_times`       INT      NOT NULL DEFAULT 0 COMMENT '当天总记忆次数（新词+复习的提交次数）',
  `target_review_count` INT     NOT NULL DEFAULT 0 COMMENT '用户当日设置的复习目标数（首页 Review 弹窗填写，0 表示未设置）',
  `new_notebook_count` INT      NOT NULL DEFAULT 0 COMMENT '当天新增生词数（加入生词本时累加）',
  `finish_status`      TINYINT  NOT NULL DEFAULT 0 COMMENT '完成状态：1 已完成当日计划 / 0 未完成',
  `duration_seconds`   INT      NOT NULL DEFAULT 0 COMMENT '当天学习时长（秒，App 上报）',
  `create_time`        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time`        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_user_date` (`user_id`, `study_date`),
  KEY `idx_date` (`study_date`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '用户每日学习统计表';

-- ------------------------------------------------------------
-- 6. 词本背诵设置表（每个词本独立的新词/复习上限，随账号多设备同步）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `user_book_setting`;
CREATE TABLE `user_book_setting` (
  `id`                 BIGINT   NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id`            BIGINT   NOT NULL COMMENT '用户ID',
  `book_id`            BIGINT   NOT NULL COMMENT '词本ID',
  `daily_new_limit`    INT      NOT NULL DEFAULT 20 COMMENT '每日新词上限 1~200',
  `daily_review_limit` INT      NOT NULL DEFAULT 100 COMMENT '每日复习上限 0~500',
  `study_mode`         TINYINT  NOT NULL DEFAULT 1 COMMENT '队列模式：1 复习优先 / 2 新词优先',
  `create_time`        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time`        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_user_book` (`user_id`, `book_id`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '词本背诵设置表';

-- ------------------------------------------------------------
-- 7. 单词收藏表（卡片收藏 / 标记熟词）
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `user_word_favorite`;
CREATE TABLE `user_word_favorite` (
  `id`          BIGINT   NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id`     BIGINT   NOT NULL COMMENT '用户ID',
  `word_id`     BIGINT   NOT NULL COMMENT '单词ID',
  `book_id`     BIGINT   NOT NULL COMMENT '词本ID',
  `create_time` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '收藏时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_user_word` (`user_id`, `word_id`)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COMMENT = '单词收藏表';

-- ------------------------------------------------------------
-- 8. 生词本表（【生词本模块】用户手动收藏的生词）
--    与 user_word_record 完全独立：不参与艾宾浩斯排期，
--    也不会自动进入每日复习池；只有用户手动发起「生词复习」时才用到。
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `user_word_notebook`;
CREATE TABLE `user_word_notebook` (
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

-- ------------------------------------------------------------
-- 【App 版本更新】版本发布表
-- 客户端启动时带 versionCode 调 /api/app/version，服务端返回最高已发布版本；
-- APK 放在 Nginx 的 /download 静态目录，download_url 填绝对地址。
-- ------------------------------------------------------------
DROP TABLE IF EXISTS `app_version`;
CREATE TABLE `app_version` (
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

-- ------------------------------------------------------------
-- 演示数据：一个官方词本（示例 12 个单词，实际可通过后台上传 CSV）
-- ------------------------------------------------------------
INSERT INTO `word_book` (`id`, `user_id`, `name`, `type`, `tag`, `description`, `word_count`)
VALUES (1, 0, '四级核心词汇（示例）', 1, 'CET4', '管理后台上传的官方公共词本示例', 12);

INSERT INTO `word` (`book_id`, `word`, `phonetic`, `meaning`, `sentence`, `sentence_cn`, `image_url`, `sort`) VALUES
(1, 'abandon', '/əˈbændən/', 'v. 放弃；抛弃', 'He had to abandon the plan because of the storm.', '由于暴风雨，他不得不放弃这个计划。', NULL, 1),
(1, 'ability', '/əˈbɪləti/', 'n. 能力；才能', 'She has the ability to solve complex problems.', '她有解决复杂问题的能力。', NULL, 2),
(1, 'absorb', '/əbˈzɔːrb/', 'v. 吸收；吸引', 'Plants absorb carbon dioxide from the air.', '植物从空气中吸收二氧化碳。', NULL, 3),
(1, 'abstract', '/ˈæbstrækt/', 'adj. 抽象的 n. 摘要', 'The concept is too abstract for beginners.', '这个概念对初学者来说太抽象了。', NULL, 4),
(1, 'academic', '/ˌækəˈdemɪk/', 'adj. 学术的；学院的', 'His academic performance is excellent.', '他的学业成绩非常优秀。', NULL, 5),
(1, 'accelerate', '/əkˈseləreɪt/', 'v. 加速；促进', 'The car accelerated smoothly.', '汽车平稳地加速了。', NULL, 6),
(1, 'accompany', '/əˈkʌmpəni/', 'v. 陪伴；伴随', 'I will accompany you to the station.', '我会陪你去车站。', NULL, 7),
(1, 'accurate', '/ˈækjərət/', 'adj. 准确的；精确的', 'Please give me an accurate answer.', '请给我一个准确的答复。', NULL, 8),
(1, 'achieve', '/əˈtʃiːv/', 'v. 实现；达到', 'You can achieve your goal by working hard.', '通过努力你可以实现你的目标。', NULL, 9),
(1, 'acquire', '/əˈkwaɪər/', 'v. 获得；学到', 'Children acquire language quickly.', '儿童学习语言很快。', NULL, 10),
(1, 'adapt', '/əˈdæpt/', 'v. 适应；改编', 'It takes time to adapt to a new environment.', '适应新环境需要时间。', NULL, 11),
(1, 'adequate', '/ˈædɪkwət/', 'adj. 充足的；适当的', 'The food supply is adequate for the winter.', '食物供应足够过冬。', NULL, 12);
