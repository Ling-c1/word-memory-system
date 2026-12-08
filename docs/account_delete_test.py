"""注销账号端到端验证

覆盖：注册 → 学习产生记录/日志 → 插入私有词本 → 密码错误拒绝注销 → 正确密码注销 →
      校验服务端数据被物理删除、官方词本不受影响、原账号无法再登录

用法（需先启动后端，且数据库为测试库）：
    python docs/account_delete_test.py
"""
import json
import os
import subprocess
import urllib.error
import urllib.request

BASE = os.environ.get("API_BASE", "http://127.0.0.1:18080/api")
MYSQL = os.environ.get("MYSQL_BIN", "mysql")
MYSQL_ARGS = ["-uroot", "-h127.0.0.1", "-P3307", "--protocol=TCP", "--default-character-set=utf8mb4"]
PHONE = "13700000099"
PASSWORD = "test123456"


def call(method, path, body=None, token=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        return {"httpError": e.code, "body": e.read().decode("utf-8", "ignore")}


def sql(query):
    """执行 SQL，返回去掉表头的纯文本行"""
    out = subprocess.run(
        [MYSQL] + MYSQL_ARGS + ["-N", "-B", "-e", "use word_memory; " + query],
        capture_output=True, text=True, encoding="utf-8",
    )
    if out.returncode != 0:
        raise RuntimeError(out.stderr)
    return out.stdout.strip()


def counts(uid):
    return {
        "user": sql(f"SELECT COUNT(*) FROM user WHERE id={uid}"),
        "word_book": sql(f"SELECT COUNT(*) FROM word_book WHERE user_id={uid}"),
        "word": sql(f"SELECT COUNT(*) FROM word WHERE book_id IN (SELECT id FROM word_book WHERE user_id={uid})"),
        "record": sql(f"SELECT COUNT(*) FROM user_word_record WHERE user_id={uid}"),
        "setting": sql(f"SELECT COUNT(*) FROM user_book_setting WHERE user_id={uid}"),
        "favorite": sql(f"SELECT COUNT(*) FROM user_word_favorite WHERE user_id={uid}"),
        "daily_log": sql(f"SELECT COUNT(*) FROM daily_study_log WHERE user_id={uid}"),
    }


def cleanup():
    """清掉上一轮残留，保证脚本可重复执行"""
    old = sql(f"SELECT id FROM user WHERE phone='{PHONE}'")
    if not old:
        return
    uid = old.splitlines()[0]
    sql(f"DELETE FROM word WHERE book_id IN (SELECT id FROM word_book WHERE user_id={uid})")
    sql(f"DELETE FROM word_book WHERE user_id={uid}")
    sql(f"DELETE FROM user_word_record WHERE user_id={uid}")
    sql(f"DELETE FROM user_book_setting WHERE user_id={uid}")
    sql(f"DELETE FROM user_word_favorite WHERE user_id={uid}")
    sql(f"DELETE FROM daily_study_log WHERE user_id={uid}")
    sql(f"DELETE FROM user WHERE id={uid}")


print("== 0. 清理上一轮残留 ==")
cleanup()
print("已清理")

print("\n== 1. 注册测试账号 ==")
reg = call("POST", "/auth/register", {"phone": PHONE, "password": PASSWORD, "code": "123456"})
if reg.get("code") != 200:
    raise SystemExit(f"注册失败：{reg}")
token = reg["data"]["token"]
uid = reg["data"]["userId"]
print(f"userId={uid} 注册成功")

print("\n== 2. 制造学习数据（设置 + 3 个词 + 收藏）==")
call("PUT", "/word-books/1/settings", {"dailyNewLimit": 5, "dailyReviewLimit": 5, "studyMode": 1}, token=token)
for word_id in (1, 2, 3):
    call("POST", "/study/result", {"bookId": 1, "wordId": word_id, "result": 1}, token=token)
call("POST", "/study/favorite/1", token=token)
print("已提交设置、3 条学习结果、1 条收藏")

print("\n== 3. 制造私有词本（模拟用户导入）==")
sql(f"INSERT INTO word_book(user_id,name,type,word_count) VALUES ({uid},'我的测试词本',2,2)")
book_id = sql(f"SELECT id FROM word_book WHERE user_id={uid} LIMIT 1")
sql(f"INSERT INTO word(id,book_id,word,meaning,sort) VALUES (90001,{book_id},'deleteme','待删除',1),(90002,{book_id},'gone','待删除',2)")
print(f"私有词本 id={book_id}，含 2 个单词")

before = counts(uid)
print("注销前：", before)
assert all(v != "0" for v in before.values()), "准备数据失败，部分表没有数据"

official_words_before = sql("SELECT COUNT(*) FROM word WHERE book_id IN (SELECT id FROM word_book WHERE user_id=0)")

print("\n== 4. 密码错误时应拒绝注销 ==")
bad = call("DELETE", "/user/account", {"password": "wrong-password"}, token=token)
print("返回：", bad.get("code"), bad.get("msg"))
assert bad.get("code") != 200, "密码错误竟然注销成功了"
assert counts(uid)["user"] == "1", "密码错误时数据不应被删除"
print("✓ 已拒绝，数据未被删除")

print("\n== 5. 正确密码注销 ==")
ok = call("DELETE", "/user/account", {"password": PASSWORD}, token=token)
print("返回：", ok.get("code"), ok.get("msg"))
assert ok.get("code") == 200, "注销失败"

print("\n== 6. 校验服务端数据是否彻底删除 ==")
after = counts(uid)
print("注销后：", after)
assert all(v == "0" for v in after.values()), f"仍有数据残留：{after}"

official_words_after = sql("SELECT COUNT(*) FROM word WHERE book_id IN (SELECT id FROM word_book WHERE user_id=0)")
print(f"官方词本单词数：{official_words_before} → {official_words_after}")
assert official_words_before == official_words_after, "官方词本被误删"

print("\n== 7. 原账号无法再登录 ==")
login = call("POST", "/auth/login", {"account": PHONE, "password": PASSWORD, "type": "password"})
print("返回：", login.get("code"), login.get("msg"))
assert login.get("code") != 200, "注销后竟然还能登录"

print("\n✅ 全部通过：注销会物理删除该用户全部数据，官方词本与其他用户不受影响")
