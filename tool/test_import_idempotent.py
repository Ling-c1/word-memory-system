# -*- coding: utf-8 -*-
"""
验证 kaoyan_5500.sql 是幂等且非破坏式的。

测试内容：
  A. 全新库：模拟第一次部署的服务器 —— 建表 → 导入 → 再造用户学习记录 → 重跑
  B. 已有库：本地 word_memory（已导入过）—— 重跑两次，验证 id / 词数纹丝不动

断言：
  1. 词本 id 不变
  2. word.id 全集不变（md5 一致）
  3. 词条数不变，且无重复 (book_id, word)
  4. 用户学习记录重跑后仍指向同一批单词
  5. 改坏的释义会被脚本修正；已补的例句不会被覆盖
"""
import hashlib
import json
import subprocess
import sys

CNF = r"D:\word-memory-system\.my.cnf"
INIT = r"D:\word-memory-system\sql\init.sql"
IMPORT = r"D:\word-memory-system\sql\kaoyan_5500.sql"

FAIL = []


def sql(db, q, db_opt=True):
    """执行 SQL 并返回纯文本结果（制表符分隔）"""
    cmd = ["mysql", "--defaults-extra-file=" + CNF, "--default-character-set=utf8mb4", "-N", "-B"]
    if db_opt:
        cmd.append(db)
    cmd += ["-e", q]
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if r.returncode != 0:
        raise RuntimeError("SQL 失败: " + (r.stderr or "").strip()[:400])
    return [ln for ln in r.stdout.splitlines() if ln != ""]


def run_file(db, path, replace_db):
    """把脚本里的库名替换后整文件执行"""
    raw = open(path, encoding="utf-8").read()
    if replace_db:
        raw = raw.replace("word_memory", replace_db)
    p = subprocess.run(
        ["mysql", "--defaults-extra-file=" + CNF, "--default-character-set=utf8mb4"],
        input=raw, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if p.returncode != 0:
        raise RuntimeError("脚本执行失败: " + (p.stderr or "").strip()[:500])
    return p.stdout


def book_id(db):
    r = sql(db, "SELECT id FROM word_book WHERE user_id=0 AND name='考研英语5500词' ORDER BY id LIMIT 1;")
    return int(r[0]) if r else None


def snapshot(db, bid):
    """返回 (词数, id 哈希, 单词哈希)"""
    cnt = int(sql(db, f"SELECT COUNT(*) FROM word WHERE book_id={bid};")[0])
    ids = sql(db, f"SELECT id FROM word WHERE book_id={bid} ORDER BY id;")
    ws = sql(db, f"SELECT word FROM word WHERE book_id={bid} ORDER BY id;")
    return (cnt,
            hashlib.md5(",".join(ids).encode()).hexdigest()[:12],
            hashlib.md5("\n".join(ws).encode()).hexdigest()[:12])


def dup_count(db, bid):
    r = sql(db, f"SELECT COUNT(*) FROM (SELECT BINARY word AS bw FROM word WHERE book_id={bid} "
                f"GROUP BY BINARY word HAVING COUNT(*)>1) x;")
    return int(r[0])


def check(label, cond, detail=""):
    print(("   [OK]   " if cond else "   [FAIL] ") + label + (("  " + detail) if detail else ""))
    if not cond:
        FAIL.append(label)


def scenario(db, replace_db, label):
    print(f"\n===== {label} =====")
    if replace_db:
        sql(db, f"DROP DATABASE IF EXISTS {db};", db_opt=False)
        run_file(db, INIT, db)
        print("   建表完成")

    # --- 第一次导入 ---
    out = run_file(db, IMPORT, db)
    bid = book_id(db)
    cnt1, idh1, wh1 = snapshot(db, bid)
    print(f"   首次导入：book_id={bid}  词数={cnt1}")
    expect = len({e["word"] for e in json.load(open(r"D:\word-memory-system\dist\kaoyan_words.json", encoding="utf-8"))})
    check(f"词库条数 = {expect}（去重后）", cnt1 == expect, f"实际 {cnt1}")

    # --- 造一个真实用户 + 3 条学习记录（引用具体 word id）---
    sql(db, "DELETE FROM user_word_record;")
    sql(db, "DELETE FROM user WHERE phone='13500001111';")
    sql(db, "INSERT INTO user (phone,password,role) VALUES ('13500001111','x','USER');")
    uid = sql(db, "SELECT id FROM user WHERE phone='13500001111';")[0]
    picked = sql(db, f"SELECT id, word FROM word WHERE book_id={bid} ORDER BY sort LIMIT 3;")
    picked = [(int(x.split("\t")[0]), x.split("\t")[1]) for x in picked]
    for wid, _w in picked:
        sql(db, f"INSERT INTO user_word_record (user_id,book_id,word_id,first_study_date,last_review_date,"
                f"next_review_date,stage,review_count) VALUES ({uid},{bid},{wid},'2026-11-01','2026-11-05',"
                f"'2026-11-08',3,4);")
    print(f"   已造学习记录 3 条，引用 word_id={[w for w, _ in picked]}")

    # --- 故意搞坏一个字：释义改错 + 补一条例句（模拟后台维护过）---
    bad_id, bad_word = picked[-1]
    sql(db, f"UPDATE word SET meaning='这是被改坏的错误释义' WHERE id={bad_id};")
    sql(db, f"UPDATE word SET sentence='I keep a small boat.', sentence_cn='我养了一条小船。' WHERE id={bad_id};")
    good_meaning = sql(db, f"SELECT meaning FROM word WHERE book_id={bid} AND BINARY word=BINARY '{bad_word}' LIMIT 1;")
    # 注意：刚被改坏，从源 JSON 取正确值
    src = {e["word"]: e["meaning"] for e in json.load(open(r"D:\word-memory-system\dist\kaoyan_words.json", encoding="utf-8"))}
    expect_meaning = src[bad_word]

    # --- 第二次导入（关键：重跑）---
    out2 = run_file(db, IMPORT, db)
    cnt2, idh2, wh2 = snapshot(db, book_id(db))

    check("词本 id 未变", book_id(db) == bid, f"{bid} -> {book_id(db)}")
    check("word.id 全集未变", idh1 == idh2, f"{idh1} -> {idh2}")
    check("词条数未变", cnt1 == cnt2, f"{cnt1} -> {cnt2}")
    check("无重复单词", dup_count(db, bid) == 0, f"重复 {dup_count(db, bid)} 组")

    # 学习记录完整性
    rows = sql(db, f"SELECT r.word_id, w.word FROM user_word_record r JOIN word w ON w.id=r.word_id "
                   f"WHERE r.user_id={uid} ORDER BY r.word_id;")
    got = [(int(x.split("\t")[0]), x.split("\t")[1]) for x in rows]
    check("学习记录仍指向原单词", got == sorted(picked), f"{got}")

    # 释义被修复
    m = sql(db, f"SELECT meaning FROM word WHERE id={bad_id};")[0]
    check("错误释义已被脚本修正", m == expect_meaning, f"'{m[:20]}…'")
    # 例句不被覆盖
    s = sql(db, f"SELECT sentence FROM word WHERE id={bad_id};")[0]
    check("已补的例句未被覆盖", s == "I keep a small boat.", s)
    # word_count 一致
    wc = int(sql(db, f"SELECT word_count FROM word_book WHERE id={bid};")[0])
    check("word_count 与实际条数一致", wc == cnt2, f"{wc} vs {cnt2}")

    # --- 第三次导入，验证完全无副作用 ---
    run_file(db, IMPORT, db)
    cnt3, idh3, wh3 = snapshot(db, book_id(db))
    check("第三次重跑仍无变化", (cnt3, idh3, wh3) == (cnt2, idh2, wh2))

    print("   报告输出：")
    for line in out2.strip().splitlines()[-3:]:
        print("     " + line.replace("\t", " | "))


def main():
    # A. 全新库
    scenario("wm_import_test", True, "A. 全新库（模拟首次部署）")
    # B. 本地已有库
    scenario("word_memory", False, "B. 已有数据（本地开发库，已导入过）")

    print("\n" + "=" * 56)
    if FAIL:
        print("存在失败项：")
        for f in FAIL:
            print("  - " + f)
        sys.exit(1)
    print("全部通过：脚本幂等、不删数据、不改 id、学习记录完好")


if __name__ == "__main__":
    main()
