# 英语单词记忆系统（Word Memory）

一套完整的「艾宾浩斯记忆曲线」背单词产品，三端分离：

| 端 | 技术栈 | 说明 |
|---|---|---|
| 移动端 App | Flutter 3.x + Hive + Dio + flutter_tts + ScreenUtil | 打包安卓 APK 安装使用，支持离线背词 |
| 后端服务 | SpringBoot 3 + MyBatis-Plus + MySQL 8 + JWT | 账号、词本、学习记录、每日统计、管理接口 |
| 管理后台 | Vue3 + Vite + Element Plus + Axios + ECharts | 浏览器访问，仅超级管理员可登录 |

> **核心约束**：艾宾浩斯复习全部按「自然天」计算（`yyyy-MM-dd`），不使用分钟 / 小时节点。

---

## 一、目录结构

```
word-memory-system/
├── server/                          # SpringBoot 3 后端
│   ├── pom.xml
│   └── src/main/
│       ├── java/com/wordmem/
│       │   ├── WordMemoryApplication.java
│       │   ├── common/              # Result 统一返回、全局异常、业务异常
│       │   ├── config/              # MyBatis-Plus 分页、跨域拦截、管理员初始化、密码加密
│       │   ├── controller/          # Auth/User/WordBook/Study/Admin 五个控制器
│       │   ├── dto/ vo/             # 入参校验对象、返回视图对象
│       │   ├── entity/              # 7 张表实体
│       │   ├── mapper/              # MyBatis-Plus Mapper（含队列/日志自定义 SQL）
│       │   ├── service/             # 业务服务（算法调用、队列、统计、导出）
│       │   ├── interceptor/         # JWT 鉴权 + 管理端角色校验
│       │   └── util/                # ReviewAlgorithm（记忆算法）、WordImportParser（导入解析）
│       └── resources/application.yml
├── admin-web/                       # Vue3 管理后台
│   └── src/
│       ├── api/index.js             # 所有后台接口封装
│       ├── components/TrendChart.vue# 学习趋势 ECharts 组件（新增）
│       ├── layout/AdminLayout.vue
│       ├── router/index.js          # 路由守卫（无 token 强制登录）
│       └── views/
│           ├── Login.vue
│           ├── Dashboard.vue        # 平台看板 + 背诵次数曲线
│           ├── Users.vue            # 用户列表 / 禁用
│           ├── UserDetail.vue       # ★ 单个用户学习趋势（7/30 天切换）
│           ├── StudyLogs.vue        # 每日学习流水 + Excel 导出
│           └── WordBooks.vue        # 官方词库上传
├── app/                             # Flutter 客户端
│   ├── android/                     # 原生工程（已生成，可直接打包 APK）
│   └── lib/
│       ├── core/                    # 主题、网络层、常量（复习节点）
│       ├── db/local_store.dart      # Hive 本地缓存（单词/词本/进度/待同步队列）
│       ├── models/                  # Word / WordBook / StudyRecord / DailyLog
│       ├── services/                # 复习算法、学习服务、同步服务、TTS、导入
│       ├── pages/                   # 登录、书架、词本详情、背词、统计、导入、搜索、我的
│       └── widgets/word_card.dart   # 翻转卡片
├── dist/
│   ├── word-memory-v1.0.0.apk       # 正式签名安装包（可直接上架 / 安装）
│   ├── word-memory-v1.0.0.aab       # Google Play 用
│   └── icon-512.png                 # 商店用大图标
├── sql/init.sql                     # 建表 + 官方示例词本
└── docs/
    ├── 部署文档.md
    ├── 上架清单.md                   # 上架材料、签名指纹、审核要点
    ├── api_smoke_test.py            # 端到端接口冒烟测试脚本
    ├── account_delete_test.py       # 注销账号数据清除验证
    └── screenshots/                 # 管理后台实际运行截图
```

---

## 二、核心链路（已跑通并通过真实接口验证）

```
管理员后台登录 → 上传官方词本(CSV)
        ↓
App 登录 → 拉取词本/设置 → 导入自定义词本 → 设置每日新词/复习上限
        ↓
进入词本 → 生成今日队列（复习优先/新词优先）
        ↓
卡片翻转 → 三档评分（认识/模糊/不认识）
        ↓
本地 Hive 先落盘 → 艾宾浩斯算下次复习日 → 写入待同步队列
        ↓
联网自动 push → 后端更新 user_word_record + 累加 daily_study_log
        ↓
管理后台：用户详情页 → 学习趋势图（近 7 / 30 天）+ 每日明细 + Excel 导出
```

### 1. 艾宾浩斯算法（`ReviewAlgorithm.java` / `review_algorithm.dart`）

- 复习节点：`1 → 2 → 4 → 7 → 15 → 30` 天
- `stage` = 已消耗的间隔数（0 未学 / 1 已排 1 天后 / … / 6 曲线走完）
- **认识**：取曲线下一个节点；走完 6 次标记掌握，退出队列
- **模糊**：`max(1, ceil(当前间隔 / 2))`，阶段不回退
- **不认识**：重置为 stage=1，下次复习 = 1 天后
- 所有到期判断只比较 `next_review_date <= today`（DATE 类型，无时分秒）

### 2. 每日队列（`StudyService.buildQueue`）

1. 查 `next_review_date <= 今天` 且未掌握的单词 → 待复习池
2. 取前「每日复习上限」条，其余不动（下次查询自然顺延）
3. 从未学习过的单词里取「每日新词上限」条
4. 按 `study_mode` 决定 `["review","new"]` 或 `["new","review"]`

新词上限（1~200）与复习上限（0~500）完全独立，按词本分别保存到 `user_book_setting`。

### 3. 每日学习日志（`DailyStudyLogMapper.upsertCount`）

`daily_study_log` 以 `(user_id, study_date)` 为唯一键，使用
`INSERT ... ON DUPLICATE KEY UPDATE` 原子累加：

- `new_word_count`：当天首次学习的新词数
- `review_word_count`：当天复习（非首次学习）的单词数
- `review_times`：每次提交都 +1，同一天重复背同一词也只加次数

后台所有统计（看板、用户详情、趋势图、Excel 导出）都只读这一张表。

---

## 三、本次新增：单个用户「学习趋势」图表

**需求**：在管理后台的单用户页面增加学习趋势图，X 轴日期，Y 轴每日复习次数与新词数量，可切换 7/30 天；不改动原有后端表结构，复用已有 `daily_study_log`。

**实现**：

| 层 | 文件 | 说明 |
|---|---|---|
| 后端接口 | `AdminController#userTrend` | `GET /api/admin/study/trend?userId=2&days=7` |
| 后端逻辑 | `AdminService#userTrend` | 按 `study_date` 聚合，缺失日期补 0，返回等长数组 |
| 表格明细 | 复用 `GET /api/admin/study/daily` | 分页列表，可与图表联动对照 |
| 前端图表 | `components/TrendChart.vue` | ECharts：复习次数（折线+渐变面积）、新词数量（柱状）、复习单词数（虚线可开关） |
| 前端页面 | `views/UserDetail.vue` | 区间切换、区间汇总、图表、每日明细 |

- 无新增表 / 字段 / 迁移脚本，只读 `daily_study_log`，`days` 支持任意 1~90（页面提供 7 / 30 快捷切换）。
- 返回结构（数组长度 = 天数，一一对应，空日期补 0）：

```json
{
  "dates": ["2026-11-04", "...", "2026-11-10"],
  "newWordCounts": [0, 0, 0, 0, 0, 0, 6],
  "reviewWordCounts": [0, 0, 0, 0, 0, 2, 1],
  "reviewTimes": [0, 0, 0, 0, 0, 2, 7],
  "days": 7,
  "totalNewWords": 6,
  "totalReviewWords": 3,
  "totalReviewTimes": 9,
  "avgDailyTimes": 1.3,
  "activeDays": 2
}
```

实际渲染效果见 `docs/screenshots/04-user-detail-7d.png`、`05-user-detail-30d.png`。

---

## 三·补、本次新增：首页毛玻璃 Learn / Review 卡片 + 复习任务弹窗

**需求**：首页顶部两张并排磨砂玻璃卡片，Learn 显示今日待学新词、Review 显示今日到期复习总数；
点 Learn 直达新词背诵，点 Review 先弹出「今日复习任务」弹窗，用户自己决定今天复习多少个，
没复习完的顺延到明天；用户填的目标要写入 `daily_study_log`，后台能看到目标与实际完成。

**客户端**

| 文件 | 作用 |
|---|---|
| `widgets/home_summary_cards.dart` | 【首页毛玻璃卡片】两张 26px 圆角磨砂卡（`BackdropFilter` 真实模糊 + 彩色光晕）、点击缩放动效、深/浅色两套玻璃配色 |
| `widgets/review_target_dialog.dart` | 【复习任务弹窗】输入框 0~500 实时校验、回显上次目标、只读展示今日已完成、顺延提示 |
| `services/study_service.dart` | `homeSummary()` 首页两个数字；`buildReviewQueue()` / `buildNewQueue()` 跨词本队列；`saveReviewTarget()` 目标落库 |
| `pages/study_page.dart` | 增加 `newOnly / reviewOnly / reviewLimit` 三个可选参数，卡片、滑动、三档按钮全部复用；原有 `StudyPage(bookId: x)` 行为不变 |

**后端 / 数据库**

| 项 | 说明 |
|---|---|
| 表字段 | `daily_study_log.target_review_count INT NOT NULL DEFAULT 0` |
| 迁移脚本 | `sql/migrate_v1.1_review_target.sql`（幂等，字段已存在时跳过） |
| 新接口 | `POST /api/study/review-target?count=25`、`GET /api/study/review-target` |
| 落库时机 | 弹窗点「开始复习」立即写一次；之后每条学习记录也带着目标一起提交（离线补传不丢） |
| 后台展示 | `GET /api/admin/study/daily` 多返回 `targetReviewCount`；Excel 导出多一列「当日复习目标」 |

**顺延逻辑（重点）**

```
今日到期池 = next_review_date <= 今天 且 未掌握
本次队列   = 按 next_review_date 升序取前 N 个（N = 弹窗里填的目标）
未被选中的 = 不改任何字段 → 明天依然满足 next_review_date <= 明天 → 自动回到待复习池
已复习的   = 走原有 ReviewAlgorithm.review()，按 1/2/4/7/15/30 天推进
```

> 全程没有修改艾宾浩斯节点、三档间隔规则、词本导入、TTS、Hive 离线同步的实现。

效果图：`docs/screenshots/home_cards_dark.png`、`home_cards_light.png`、`review_dialog_dark.png`。

---

## 四、快速启动

### 1. 数据库

```bash
# 全新安装
mysql -uroot -p --default-character-set=utf8mb4 < sql/init.sql

# 已有库升级（v1.1：首页复习目标字段，幂等可重复执行）
mysql -uroot -p --default-character-set=utf8mb4 word_memory < sql/migrate_v1.1_review_target.sql
```

> 导入时务必带 `--default-character-set=utf8mb4`，否则中文会报 `Incorrect string value`。

### 2. 后端（默认 8080）

```bash
cd server
# 改 application.yml 里的数据库账号，或用环境变量覆盖
MYSQL_HOST=127.0.0.1 MYSQL_PORT=3306 MYSQL_USER=root MYSQL_PASSWORD=你的密码 mvn spring-boot:run
```

启动后自动创建超级管理员：`13800000000 / admin123`（见 `application.yml` 的 `word-memory.admin`）。

### 3. 管理后台（默认 5173）

```bash
cd admin-web
npm install
npm run dev
```

浏览器打开 http://localhost:5173 ，用上面的管理员账号登录。

### 4. Flutter App

已编译好、**可直接上架**的安装包（正式签名，非 debug 签名）：

| 文件 | 用途 |
|---|---|
| `dist/word-memory-v1.0.0.apk` | 国内应用商店上传 / 直接安装到手机（55 MB） |
| `dist/word-memory-v1.0.0.aab` | Google Play 上传（53 MB） |
| `dist/icon-512.png` | 商店后台需要的 512×512 图标 |

装到手机：数据线拷贝或 `adb install -r dist/word-memory-v1.0.0.apk`。

自己重新打包：

```bash
cd app
flutter pub get
flutter build apk --release        # build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release  # build/app/outputs/bundle/release/app-release.aab
```

签名配置在 `android/key.properties`（已被 gitignore），证书在 `android/keys/word-memory-release.jks`，
**这两个文件必须离线备份，丢失后无法更新已上架应用**。上架前要替换的运营主体、隐私政策链接、
后端 HTTPS 等事项见 `docs/上架清单.md`。

`android/` 原生工程已随项目提供（包名 `com.wordmem.word_memory_app`，应用名「单词记忆」），无需再执行 `flutter create`。
App 内在登录页右上角 ⚙「服务器设置」里改后端地址：模拟器用 `http://10.0.2.2:8080/api`，真机用电脑局域网 IP，
**保存后会持久化，重启 App 不用重填**。

打包时的默认地址已改为局域网 IP（`lib/core/constants.dart` 的 `defaultBaseUrl`）。
换电脑或换 WiFi 后 IP 会变，有两种处理方式：

```bash
# 方式一：打包时注入，不改代码
flutter build apk --release --dart-define=API_BASE_URL=http://192.168.1.100:8080/api

# 方式二：装好 App 后在登录页右上角「服务器设置」里直接改（推荐）
```

---

## 四·补、手机连不上后端时的排查顺序

按这个顺序查，99% 的「一直转圈 / 无法连接服务器」都在前三步：

1. **后端是否在运行**：浏览器打开 `http://localhost:8080/api/word-books` 应有 JSON 返回；
   没反应就在项目根双击 `启动后端.bat`（脚本会打印本机局域网 IP）。
2. **手机和电脑是否同一 WiFi**：手机浏览器访问 `http://电脑IP:8080/api/word-books`，
   能出 JSON 说明网络通，出不来就是网络/防火墙问题。
3. **防火墙是否放行 8080**：以管理员身份打开 CMD 执行
   `netsh advfirewall firewall add rule name="WordMemory8080" dir=in action=allow protocol=TCP localport=8080`
4. **App 里的地址是否写对**：必须是 `http://电脑IP:8080/api`，带 `/api` 后缀，用 `http` 不是 `https`。
5. **路由器是否开了 AP 隔离**：校园网 / 公司网 / 部分公共 WiFi 会隔离客户端，
   表现为手机 ping 不通电脑。改用手机热点让电脑连，或把后端部署到云服务器。

---

## 五、主要接口

| 方法 | 路径 | 说明 |
|---|---|---|
| POST | `/api/auth/register` | 注册（开发环境验证码固定 123456） |
| POST | `/api/auth/login` | App 登录（密码 / 验证码） |
| POST | `/api/auth/admin/login` | 管理后台登录（仅 ADMIN） |
| GET | `/api/word-books` | 官方词本 + 我的词本 |
| POST | `/api/word-books/import` | 导入 txt/csv 生成自定义词本 |
| GET | `/api/word-books/{id}/words` | 词本内单词（分页/搜索） |
| GET/PUT | `/api/word-books/{id}/settings` | 背诵设置读取 / 保存 |
| GET | `/api/study/queue?bookId=` | 今日队列（复习 + 新词） |
| POST | `/api/study/result` | 提交记忆结果 |
| POST | `/api/study/sync` | 离线记录批量同步 |
| GET | `/api/study/today` | 今日看板 |
| GET | `/api/study/calendar?month=` | 打卡日历 |
| GET | `/api/study/weak-words` | 薄弱单词本 |
| GET | `/api/study/search?keyword=` | 全局搜索 |
| GET | `/api/admin/users` | 用户列表（后台） |
| GET | `/api/admin/users/{id}` | 用户详情 + 汇总 |
| GET | `/api/admin/study/daily` | 每日学习记录（表格/导出） |
| GET | `/api/admin/study/trend` | **单人学习趋势（新增）** |
| GET | `/api/admin/study/export` | Excel 报表导出 |
| GET | `/api/admin/dashboard` | 看板指标 |
| GET | `/api/admin/dashboard/trend` | 平台背诵次数曲线 |
| POST | `/api/admin/word-books/upload` | 上传官方词本 |

完整请求/响应示例可运行 `python docs/api_smoke_test.py`（需后端已启动）。

---

## 六、可选扩展（默认注释 / 未启用）

1. **单词听写模式**：`StudyController` 中预留了 `/api/study/result` 的复用空间，App 可在 `study_page.dart` 增加听写 Tab，不需要新表。
2. **管理员消息推送**：可在 `AdminController` 增加推送接口，App 端接 `flutter_local_notifications`。
3. **iOS 打包**：`flutter create --platforms=ios .` 后配置 `Info.plist` 网络权限。
4. **词本分享链接**：`word_book` 增加 `share_code` 字段即可，当前未实现。

---

## 七、约定

- 所有时间字段：复习相关用 `DATE`，操作时间用 `DATETIME`；客户端只传 `studyDate`（天）。
- 自定义词本私有（`user_id` 隔离），官方词本 `user_id = 0` 且 `type = 1`，全局可见。
- 学习结果先写本地 Hive，再进 `pending` 队列；同步成功才删除队列项，失败保留重试。
