import json
import os
import urllib.request
import urllib.error

# 默认连本机 8080，可用环境变量覆盖：API_BASE=http://ip:8080/api python docs/api_smoke_test.py
BASE = os.environ.get("API_BASE", "http://127.0.0.1:8080/api")


def call(method, path, body=None, token=None, raw=False):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, method=method)
    req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req) as r:
            content = r.read()
            if raw:
                return content
            return json.loads(content)
    except urllib.error.HTTPError as e:
        return {"httpError": e.code, "body": e.read().decode("utf-8", "ignore")}


print("== 1. 注册普通用户 ==")
reg = call("POST", "/auth/register", {"phone": "13900000001", "password": "test123456", "code": "123456"})
print(reg["code"], reg.get("msg"))
user_token = reg["data"]["token"]
uid = reg["data"]["userId"]
print("userId=", uid)

print("\n== 2. 拉取词本 ==")
books = call("GET", "/word-books", token=user_token)
for b in books["data"]:
    print(b["id"], b["name"], "官方" if b["official"] else "自定义", b["wordCount"], "设置:", b["dailyNewLimit"], b["dailyReviewLimit"], b["studyMode"])

print("\n== 3. 保存背诵设置（新词3 / 复习2） ==")
s = call("PUT", "/word-books/1/settings", {"dailyNewLimit": 3, "dailyReviewLimit": 2, "studyMode": 1}, token=user_token)
print(s["code"], s["data"])

print("\n== 4. 获取今日队列 ==")
q = call("GET", "/study/queue?bookId=1", token=user_token)
print("复习:", len(q["data"]["reviewList"]), "新词:", len(q["data"]["newList"]), "顺序:", q["data"]["order"])
news = [w["word"] for w in q["data"]["newList"]]
print("新词:", news)

print("\n== 5. 提交记忆结果（认识/模糊/不认识） ==")
for i, w in enumerate(q["data"]["newList"]):
    result = [1, 2, 3][i % 3]
    r = call("POST", "/study/result", {"bookId": 1, "wordId": w["id"], "result": result}, token=user_token)
    print(w["word"], "result=", result, "->", r["data"]["stage"], r["data"]["nextReviewDate"], "new?", r["data"]["countedAsNew"])

print("\n== 6. 今日看板 ==")
print(call("GET", "/study/today", token=user_token)["data"])

print("\n== 7. 管理端趋势（近7天） ==")
admin = call("POST", "/auth/admin/login", {"account": "13800000000", "password": "admin123", "type": "password"})
at = admin["data"]["token"]
trend = call("GET", f"/admin/study/trend?userId={uid}&days=7", token=at)
print(json.dumps(trend["data"], ensure_ascii=False))

print("\n== 8. 管理端每日记录 ==")
daily = call("GET", f"/admin/study/daily?userId={uid}", token=at)
print(json.dumps(daily["data"], ensure_ascii=False, default=str)[:600])

print("\n== 9. 用户列表 ==")
users = call("GET", "/admin/users?page=1&size=10", token=at)
print("total:", users["data"]["total"], [u["phone"] for u in users["data"]["records"]])

print("\n== 10. 普通用户访问后台接口（应 403/空） ==")
print(call("GET", "/admin/users", token=user_token).get("msg"))

print("\n== 11. Excel 导出 ==")
xlsx = call("GET", f"/admin/study/export?userId={uid}", token=at, raw=True)
print("bytes:", len(xlsx), "is zip:", xlsx[:2] == b"PK")

print("\n== 12. 离线批量同步 ==")
sync = call("POST", "/study/sync", {"items": [
    {"bookId": 1, "wordId": 1, "result": 1, "studyDate": "2026-11-09"},
    {"bookId": 1, "wordId": 2, "result": 3, "studyDate": "2026-11-09"},
]}, token=user_token)
print(sync["data"])

print("\n== 13. 同步后趋势（近7天，应出现 11-09 数据） ==")
trend2 = call("GET", f"/admin/study/trend?userId={uid}&days=7", token=at)
print(json.dumps(trend2["data"], ensure_ascii=False))

print("\n== 14. 平台看板 ==")
print(call("GET", "/admin/dashboard", token=at)["data"])
