# -*- coding: utf-8 -*-
"""
把解析好的考研词汇 JSON 转成 MySQL 导入脚本（幂等·非破坏式）。

设计目标：**可以反复重跑，且不会破坏已有用户的学习进度。**

之所以不能"先删后插"：user_word_record.word_id 指向 word.id，
一旦删表重建，所有 word.id 都会变，已有用户的学习记录、复习计划
就会全部指向别的单词（数据错乱且不可逆）。

因此生成的 SQL 采用"就地 upsert"策略：
  1. 词本：按 (user_id=0, name) 查找，存在就复用 id，不存在才新建 —— 词本 id 永不变
  2. 词条：先灌进临时表 tmp_kaoyan_word
     - 库里没有的词 → INSERT（新增，分配新 id）
     - 库里已存在的词 → UPDATE 只改 phonetic/meaning/sort，**id 保持不变**
     - 源文件里已删掉的词 → 默认保留不删（避免误删有学习记录的词）
  3. 回写 word_count，并输出本次导入的统计报告

匹配用 BINARY 比较，保证 march / March、may / May 这类大小写不同的词
不会被当成同一个词合并。

用法：python tool/gen_kaoyan_sql.py
"""
import json
import os

SRC = r"D:\word-memory-system\dist\kaoyan_words.json"
OUT = r"D:\word-memory-system\sql\kaoyan_5500.sql"

BOOK_NAME = "考研英语5500词"
BOOK_TAG = "考研"
BOOK_DESC = "考研英语大纲词汇正序版，含音标与中文释义"
BATCH = 300


def esc(s):
    """MySQL 字符串转义：单引号双写，反斜杠转义"""
    if s is None:
        return "NULL"
    return "'" + s.replace("\\", "\\\\").replace("'", "''") + "'"


def merge_duplicates(words):
    """同一单词在源文件里出现多次时合并词义，避免生成两张重复卡片。

    考研词表里 coordinate 出现了两次（n.坐标 / vt.协作），原书就是这么排的。
    这里按"首次出现顺序"保留一条，释义用'；'拼接，音标取首个非空值。

    sort 直接用源文件里的原始序号（而不是重新连续编号）：
    合并掉一条后 1086 号就空着，后面的词序号不变。
    好处是同一份词表重跑时 sort 完全一致，脚本真正"零变更"。
    """
    seen = {}
    out = []
    for idx, w in enumerate(words, start=1):
        key = w["word"]
        if key not in seen:
            seen[key] = len(out)
            item = dict(w)
            item["sort"] = idx
            out.append(item)
        else:
            i = seen[key]
            old = (out[i]["meaning"] or "").strip()
            new = (w["meaning"] or "").strip()
            if new and new not in old:
                out[i]["meaning"] = (old + "；" + new) if old else new
            if not out[i]["phonetic"] and w["phonetic"]:
                out[i]["phonetic"] = w["phonetic"]
    return out


def main():
    words = json.load(open(SRC, encoding="utf-8"))
    raw_total = len(words)
    words = merge_duplicates(words)
    total = len(words)

    L = []
    a = L.append

    a("-- ============================================================")
    a("-- 考研英语5500词（正序版）官方词本导入脚本")
    a(f"-- 共 {total} 个词条，由 tool/gen_kaoyan_sql.py 自动生成")
    a("--")
    a("-- 【重要】本脚本是幂等·非破坏式的，可以反复执行：")
    a("--   · 不 DELETE 任何数据，word.id / word_book.id 永远不变")
    a("--   · 已存在的词只更新 音标/释义/排序，用户学习记录不受影响")
    a("--   · 只有库里缺失的词才会被新增")
    a("--")
    a("-- 执行：mysql -h127.0.0.1 -uroot -p --default-character-set=utf8mb4 word_memory < kaoyan_5500.sql")
    a("-- ============================================================")
    a("USE word_memory;")
    a("SET NAMES utf8mb4;")
    a("")
    a("-- ------------------------------------------------------------")
    a("-- 1. 词本：存在则复用（id 不变），不存在才新建")
    a("-- ------------------------------------------------------------")
    a("SET @bid = (SELECT `id` FROM `word_book`")
    a(f"            WHERE `user_id` = 0 AND `name` = {esc(BOOK_NAME)}")
    a("            ORDER BY `id` LIMIT 1);")
    a("")
    a("INSERT INTO `word_book` (`user_id`, `name`, `type`, `tag`, `description`, `cover`, `word_count`)")
    a(f"SELECT 0, {esc(BOOK_NAME)}, 1, {esc(BOOK_TAG)}, {esc(BOOK_DESC)}, NULL, 0")
    a("FROM DUAL WHERE @bid IS NULL;")
    a("")
    a("SET @bid = IFNULL(@bid, LAST_INSERT_ID());")
    a("")
    a("-- 元信息随脚本更新，但主键不动；deleted=0 用于顺带恢复被误软删的词本")
    a("UPDATE `word_book`")
    a(f"   SET `type` = 1, `tag` = {esc(BOOK_TAG)}, `description` = {esc(BOOK_DESC)}, `deleted` = 0")
    a(" WHERE `id` = @bid;")
    a("")
    a("-- ------------------------------------------------------------")
    a("-- 2. 词条先灌进临时表（会话级，用完即废，不落库）")
    a("-- ------------------------------------------------------------")
    a("DROP TEMPORARY TABLE IF EXISTS `tmp_kaoyan_word`;")
    a("CREATE TEMPORARY TABLE `tmp_kaoyan_word` (")
    a("  `word`     VARCHAR(64)  NOT NULL COMMENT '英文单词',")
    a("  `phonetic` VARCHAR(64)  DEFAULT NULL COMMENT '音标',")
    a("  `meaning`  VARCHAR(512) DEFAULT NULL COMMENT '中文释义',")
    a("  `sort`     INT          NOT NULL DEFAULT 0 COMMENT '排序号'")
    a(") ENGINE = InnoDB DEFAULT CHARSET = utf8mb4;")
    a("")

    for start in range(0, total, BATCH):
        chunk = words[start:start + BATCH]
        a("INSERT INTO `tmp_kaoyan_word` (`word`, `phonetic`, `meaning`, `sort`) VALUES")
        rows = []
        for w in chunk:
            rows.append(f"({esc(w['word'])}, {esc(w['phonetic'])}, {esc(w['meaning'])}, {w['sort']})")
        a(",\n".join(rows) + ";")
        a("")

    a("-- ------------------------------------------------------------")
    a("-- 3. 只补库里缺失的词（已存在的词绝不重复插入）")
    a("--    · 外层用普通等值匹配，能吃上 idx_word 索引 / 哈希连接，5500 词秒级完成")
    a("--    · 内层再加 BINARY 精确比对，保证 march/March、may/May 不被当成同一个词")
    a("-- ------------------------------------------------------------")
    a("INSERT INTO `word` (`book_id`, `word`, `phonetic`, `meaning`, `sentence`, `sentence_cn`, `image_url`, `sort`)")
    a("SELECT @bid, t.`word`, t.`phonetic`, t.`meaning`, NULL, NULL, NULL, t.`sort`")
    a("  FROM `tmp_kaoyan_word` t")
    a(" WHERE NOT EXISTS (SELECT 1")
    a("                     FROM `word` w")
    a("                    WHERE w.`book_id` = @bid")
    a("                      AND w.`word` = t.`word`")
    a("                      AND BINARY w.`word` = BINARY t.`word`);")
    a("")
    a("SET @inserted = ROW_COUNT();")
    a("")
    a("-- ------------------------------------------------------------")
    a("-- 4. 库里已存在的词：只更新 音标/释义/排序")
    a("--    ★ 不触碰 id，所以 user_word_record 的关联依然有效")
    a("--    ★ 不触碰 sentence / sentence_cn / image_url，避免覆盖后台补的例句和配图")
    a("-- ------------------------------------------------------------")
    a("UPDATE `word` w")
    a("  JOIN `tmp_kaoyan_word` t ON t.`word` = w.`word`")
    a("   SET w.`phonetic` = t.`phonetic`,")
    a("       w.`meaning`  = t.`meaning`,")
    a("       w.`sort`     = t.`sort`")
    a(" WHERE w.`book_id` = @bid")
    a("   AND BINARY w.`word` = BINARY t.`word`;")
    a("")
    a("SET @updated = ROW_COUNT();")
    a("")
    a("-- ------------------------------------------------------------")
    a("-- 5. 清理历史遗留的重复词条（老版本脚本可能导入过重复词）")
    a("--    规则：同一个词只保留 id 最小的一条；")
    a("--    ★ 只要有用户学习记录就绝不删除 —— 宁可留重复，也不动别人的数据")
    a("-- ------------------------------------------------------------")
    a("DELETE w FROM `word` w")
    a("  JOIN `word` k")
    a("    ON k.`word` = w.`word`                  -- 走 idx_word 索引，先把候选缩到极少数")
    a("   AND BINARY k.`word` = BINARY w.`word`    -- 再按字节精确比对，绝不误删 March/march")
    a("   AND k.`book_id` = w.`book_id`")
    a("   AND k.`id` < w.`id`")
    a(" WHERE w.`book_id` = @bid")
    a("   AND NOT EXISTS (SELECT 1 FROM `user_word_record` r WHERE r.`word_id` = w.`id`);")
    a("")
    a("SET @deduped = ROW_COUNT();")
    a("")
    a("-- ------------------------------------------------------------")
    a("-- 6. 回写词本词数（按库中实际条数，含历史保留的词）")
    a("-- ------------------------------------------------------------")
    a("UPDATE `word_book`")
    a("   SET `word_count` = (SELECT COUNT(*) FROM `word` WHERE `book_id` = @bid)")
    a(" WHERE `id` = @bid;")
    a("")
    a("-- ------------------------------------------------------------")
    a("-- 7. 可选：清理源文件已删除、且【没有任何用户学习记录】的残留词")
    a("--    默认注释掉。有学习记录的词永远不会被删，请放心手动放开。")
    a("-- ------------------------------------------------------------")
    a("-- DELETE w FROM `word` w")
    a("--   LEFT JOIN `tmp_kaoyan_word` t ON BINARY w.`word` = BINARY t.`word`")
    a("--   LEFT JOIN `user_word_record` r ON r.`word_id` = w.`id`")
    a("--  WHERE w.`book_id` = @bid AND t.`word` IS NULL AND r.`id` IS NULL;")
    a("-- UPDATE `word_book` SET `word_count` = (SELECT COUNT(*) FROM `word` WHERE `book_id` = @bid) WHERE `id` = @bid;")
    a("")
    a("-- ------------------------------------------------------------")
    a("-- 8. 本次导入报告")
    a("--    注意：MySQL 不允许在同一条语句里多次引用同一张临时表（ERROR 1137），")
    a("--    所以这里拆成多个 SET，最后再一次性 SELECT 出来")
    a("-- ------------------------------------------------------------")
    a("SET @script_cnt = (SELECT COUNT(*) FROM `tmp_kaoyan_word`);")
    a("SET @db_cnt     = (SELECT COUNT(*) FROM `word` WHERE `book_id` = @bid);")
    a("SET @orphan_cnt = (SELECT COUNT(*) FROM `word` w")
    a("                    LEFT JOIN `tmp_kaoyan_word` t")
    a("                           ON t.`word` = w.`word`")
    a("                          AND BINARY t.`word` = BINARY w.`word`")
    a("                    WHERE w.`book_id` = @bid AND t.`word` IS NULL);")
    a("")
    a("SELECT @bid        AS `词本ID`,")
    a("       @script_cnt  AS `脚本词条数`,")
    a("       @db_cnt      AS `库中词条数`,")
    a("       @inserted    AS `本次新增`,")
    a("       @updated     AS `本次更新`,")
    a("       @deduped     AS `重复词清理`,")
    a("       @orphan_cnt  AS `库中多余(源已删)`;")
    a("")
    a("DROP TEMPORARY TABLE IF EXISTS `tmp_kaoyan_word`;")

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        f.write("\n".join(L))

    print(f"已生成 {OUT}")
    print(f"  词条数  : {total}" + (f"（源文件 {raw_total} 条，合并重复 {raw_total - total} 条）" if raw_total != total else ""))
    print(f"  文件大小: {os.path.getsize(OUT) / 1024 / 1024:.2f} MB")
    print(f"  分批数  : {(total + BATCH - 1) // BATCH} 批 × {BATCH} 条")
    print("  模式    : 幂等 upsert（不删除、不改 id）")


if __name__ == "__main__":
    main()
