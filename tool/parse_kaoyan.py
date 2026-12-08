# -*- coding: utf-8 -*-
"""
解析「考研英语5500正序版带音标.txt」为结构化词条。

原始文本是连续拼接的：单词 /音标/ 词性.释义单词 /音标/ 词性.释义...
没有换行或逗号做分隔，只能靠「单词 + 空格 + /音标/」这个模式切分。

用法：
    python tool/parse_kaoyan.py            # 解析并打印统计
    python tool/parse_kaoyan.py --dump      # 额外输出前 30 条和异常条目
"""
import json
import os
import re
import sys

SRC = r"D:\作业\English软件开发\考研英语单词5500正序版带音标.txt"
OUT = r"D:\word-memory-system\dist\kaoyan_words.json"

# 词条：英文单词 + 空格 + /音标/
# 用 (?<![A-Za-z]) 防止从长单词中间截断
# 单词部分允许 a/an 这种带斜杠的写法，也允许 according to 这种多个词
ENTRY = re.compile(
    r"(?<![A-Za-z])"
    r"([A-Za-z][A-Za-z'\-\.]*(?:/[A-Za-z]+)?(?: [A-Za-z][A-Za-z'\-\.]{0,20}){0,2})"
    r"\s+/([^/\n]{1,60})/"
)


def parse():
    raw = open(SRC, encoding="utf-8-sig").read()

    hits = list(ENTRY.finditer(raw))
    entries = []
    for i, m in enumerate(hits):
        word = m.group(1).strip()
        phonetic = m.group(2).strip()
        end = hits[i + 1].start() if i + 1 < len(hits) else len(raw)
        meaning = raw[m.end():end]
        meaning = re.sub(r"\s+", " ", meaning).strip()

        # 修正误并入：原文形如 "…舒适的 [反]uncomfortable cottage /'kɒtɪdʒ/…"，
        # [反]/[同] 后面的那个词是上一条的同/反义标注，不是新词条的一部分。
        # 判断依据：匹配起点前 3 个字符正好是 [反] 或 [同]。
        prefix = raw[max(0, m.start() - 3):m.start()]
        parts = word.split()
        if len(parts) > 1 and prefix in ("[反]", "[同]"):
            if entries:
                entries[-1]["meaning"] += parts[0]
            word = " ".join(parts[1:])

        entries.append({"word": word, "phonetic": phonetic, "meaning": meaning})
    return entries


def main():
    entries = parse()
    total = len(entries)

    # 质量检查
    no_meaning = [e for e in entries if not e["meaning"]]
    no_phonetic = [e for e in entries if not e["phonetic"]]
    long_word = [e for e in entries if len(e["word"]) > 40]
    long_meaning = [e for e in entries if len(e["meaning"]) > 500]
    weird_word = [e for e in entries if not re.match(r"^[A-Za-z][A-Za-z'\-\. /]*$", e["word"])]

    print(f"词条总数        : {total}")
    print(f"无释义          : {len(no_meaning)}")
    print(f"无音标          : {len(no_phonetic)}")
    print(f"单词过长(>40)   : {len(long_word)}")
    print(f"释义过长(>500)  : {len(long_meaning)}")
    print(f"单词含异常字符  : {len(weird_word)}")

    if "--dump" in sys.argv:
        print("\n--- 前 30 条 ---")
        for e in entries[:30]:
            print(f"  {e['word']:<16} /{e['phonetic']}/  {e['meaning'][:40]}")
        print("\n--- 单词异常（前 10 条）---")
        for e in weird_word[:10]:
            print(f"  [{e['word']}] -> {e['meaning'][:30]}")
        print("\n--- 释义为空（前 10 条）---")
        for e in no_meaning[:10]:
            print(f"  [{e['word']}] /{e['phonetic']}/")
        print("\n--- 单词过长（前 10 条）---")
        for e in long_word[:10]:
            print(f"  [{e['word']}] -> {e['meaning'][:30]}")

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(entries, f, ensure_ascii=False, indent=1)
    print(f"\n已写入 {OUT}（{os.path.getsize(OUT) / 1024:.0f} KB）")


if __name__ == "__main__":
    main()
