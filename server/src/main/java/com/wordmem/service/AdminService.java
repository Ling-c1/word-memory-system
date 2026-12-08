package com.wordmem.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.wordmem.common.BizException;
import com.wordmem.entity.*;
import com.wordmem.mapper.*;
import com.wordmem.vo.DailyLogRowVO;
import com.wordmem.vo.DashboardVO;
import com.wordmem.vo.TrendVO;
import com.wordmem.vo.UserDetailVO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.apache.poi.ss.usermodel.*;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.io.ByteArrayOutputStream;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 管理后台服务：用户管理、每日学习记录、趋势图数据、看板、Excel 导出
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AdminService {

    private static final DateTimeFormatter DATE_FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd");

    private final UserMapper userMapper;
    private final WordBookMapper bookMapper;
    private final WordMapper wordMapper;
    private final DailyStudyLogMapper dailyLogMapper;
    private final UserWordRecordMapper recordMapper;
    private final UserWordNotebookMapper notebookMapper;

    /* ==================== 用户管理 ==================== */

    public Page<User> pageUsers(long page, long size, String keyword, Integer status) {
        LambdaQueryWrapper<User> w = new LambdaQueryWrapper<User>().eq(User::getRole, "USER");
        if (StringUtils.hasText(keyword)) {
            w.and(q -> q.like(User::getPhone, keyword).or().like(User::getNickname, keyword));
        }
        if (status != null) {
            w.eq(User::getStatus, status);
        }
        w.orderByDesc(User::getCreateTime);
        Page<User> result = userMapper.selectPage(new Page<>(page, size), w);
        result.getRecords().forEach(u -> u.setPassword(null));
        return result;
    }

    public UserDetailVO userDetail(Long userId) {
        User user = userMapper.selectById(userId);
        if (user == null) {
            throw new BizException("用户不存在");
        }
        UserDetailVO vo = new UserDetailVO();
        vo.setId(user.getId());
        vo.setPhone(user.getPhone());
        vo.setUsername(user.getUsername());
        vo.setNickname(user.getNickname());
        vo.setAvatar(user.getAvatar());
        vo.setRole(user.getRole());
        vo.setStatus(user.getStatus());
        vo.setCreateTime(user.getCreateTime());

        List<DailyStudyLog> logs = dailyLogMapper.selectList(new LambdaQueryWrapper<DailyStudyLog>()
                .eq(DailyStudyLog::getUserId, userId).orderByDesc(DailyStudyLog::getStudyDate));
        vo.setStudyDays(logs.size());
        vo.setTotalReviewTimes(logs.stream().mapToLong(l -> nz(l.getReviewTimes())).sum());
        vo.setTotalNewWords(logs.stream().mapToLong(l -> nz(l.getNewWordCount())).sum());
        vo.setTotalNewNotebook(logs.stream().mapToLong(l -> nz(l.getNewNotebookCount())).sum());
        vo.setLastStudyDate(logs.isEmpty() ? null : logs.get(0).getStudyDate());

        Long bookCount = bookMapper.selectCount(new LambdaQueryWrapper<WordBook>()
                .eq(WordBook::getUserId, userId));
        vo.setBookCount(bookCount == null ? 0 : bookCount.intValue());

        // 【生词本模块】当前生词本词数（后台用户详情展示）
        Long notebookCount = notebookMapper.selectCount(new LambdaQueryWrapper<UserWordNotebook>()
                .eq(UserWordNotebook::getUserId, userId));
        vo.setNotebookCount(notebookCount == null ? 0 : notebookCount);
        return vo;
    }

    public void updateStatus(Long userId, Integer status) {
        User user = userMapper.selectById(userId);
        if (user == null) {
            throw new BizException("用户不存在");
        }
        if ("ADMIN".equals(user.getRole())) {
            throw new BizException("不能禁用管理员账号");
        }
        User update = new User();
        update.setId(userId);
        update.setStatus(status);
        userMapper.updateById(update);
    }

    /* ==================== 每日学习记录 ==================== */

    /**
     * 分页查询每日学习记录（支持按用户、日期区间筛选）
     */
    public Page<DailyLogRowVO> pageDailyLogs(Long userId, String startDate, String endDate, long page, long size) {
        LambdaQueryWrapper<DailyStudyLog> w = new LambdaQueryWrapper<>();
        if (userId != null) {
            w.eq(DailyStudyLog::getUserId, userId);
        }
        if (StringUtils.hasText(startDate)) {
            w.ge(DailyStudyLog::getStudyDate, LocalDate.parse(startDate));
        }
        if (StringUtils.hasText(endDate)) {
            w.le(DailyStudyLog::getStudyDate, LocalDate.parse(endDate));
        }
        w.orderByDesc(DailyStudyLog::getStudyDate).orderByDesc(DailyStudyLog::getId);

        Page<DailyStudyLog> logPage = dailyLogMapper.selectPage(new Page<>(page, size), w);
        Page<DailyLogRowVO> voPage = new Page<>(logPage.getCurrent(), logPage.getSize(), logPage.getTotal());
        voPage.setRecords(fillUsers(logPage.getRecords()));
        return voPage;
    }

    /**
     * ============================================================
     * 单个用户学习趋势（管理后台趋势图数据源）
     * ------------------------------------------------------------
     * 不新增表 / 字段，直接复用 daily_study_log：
     *   按 study_date 聚合，返回连续日期序列，缺失日期补 0，
     *   前端 ECharts 直接把 dates / newWordCounts / reviewTimes 当 X 轴与 Y 轴用。
     * days 支持 7 / 30（其它值自动收敛到 1~90）。
     * ============================================================
     */
    public TrendVO userTrend(Long userId, Integer days) {
        int range = days == null || days <= 0 ? 7 : Math.min(days, 90);
        LocalDate end = LocalDate.now();
        LocalDate start = end.minusDays(range - 1);

        List<DailyStudyLog> logs = dailyLogMapper.selectList(new LambdaQueryWrapper<DailyStudyLog>()
                .eq(DailyStudyLog::getUserId, userId)
                .between(DailyStudyLog::getStudyDate, start, end)
                .orderByAsc(DailyStudyLog::getStudyDate));

        Map<LocalDate, DailyStudyLog> map = logs.stream()
                .collect(Collectors.toMap(DailyStudyLog::getStudyDate, l -> l, (a, b) -> a));

        TrendVO vo = new TrendVO();
        List<String> dates = new ArrayList<>(range);
        List<Integer> newCounts = new ArrayList<>(range);
        List<Integer> reviewCounts = new ArrayList<>(range);
        List<Integer> times = new ArrayList<>(range);

        int totalNew = 0, totalReview = 0, totalTimes = 0, activeDays = 0;
        for (int i = 0; i < range; i++) {
            LocalDate d = start.plusDays(i);
            dates.add(d.format(DATE_FMT));
            DailyStudyLog log = map.get(d);
            int n = log == null ? 0 : nz(log.getNewWordCount());
            int r = log == null ? 0 : nz(log.getReviewWordCount());
            int t = log == null ? 0 : nz(log.getReviewTimes());
            newCounts.add(n);
            reviewCounts.add(r);
            times.add(t);
            totalNew += n;
            totalReview += r;
            totalTimes += t;
            if (log != null) {
                activeDays++;
            }
        }

        vo.setDates(dates);
        vo.setNewWordCounts(newCounts);
        vo.setReviewWordCounts(reviewCounts);
        vo.setReviewTimes(times);
        vo.setDays(range);
        vo.setTotalNewWords(totalNew);
        vo.setTotalReviewWords(totalReview);
        vo.setTotalReviewTimes(totalTimes);
        vo.setActiveDays(activeDays);
        vo.setAvgDailyTimes(activeDays == 0 ? 0.0 : Math.round(totalTimes * 10.0 / range) / 10.0);
        return vo;
    }

    /** 查看某单词当前的学习进度（历次记忆结果以最近一次 + 累计次数呈现） */
    public Map<String, Object> wordRecordDetail(Long userId, Long wordId) {
        Word word = wordMapper.selectById(wordId);
        if (word == null) {
            throw new BizException("单词不存在");
        }
        UserWordRecord record = recordMapper.selectOne(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getWordId, wordId));
        Map<String, Object> m = new HashMap<>();
        m.put("word", word);
        m.put("record", record);
        return m;
    }

    /* ==================== 数据看板 ==================== */

    public DashboardVO dashboard() {
        LocalDate today = LocalDate.now();
        DashboardVO vo = new DashboardVO();
        vo.setTotalUsers(userMapper.selectCount(new LambdaQueryWrapper<User>().eq(User::getRole, "USER")));
        vo.setTodayActiveUsers(dailyLogMapper.countActiveUsers(today));
        vo.setTotalReviewTimes(dailyLogMapper.sumAllReviewTimes());

        // 当日数据是多用户求和，这里按日期取出当天所有记录再累加
        List<DailyStudyLog> todayLogs = dailyLogMapper.selectList(new LambdaQueryWrapper<DailyStudyLog>()
                .eq(DailyStudyLog::getStudyDate, today));
        vo.setTodayReviewTimes(todayLogs.stream().mapToLong(l -> nz(l.getReviewTimes())).sum());
        vo.setTodayNewWords(todayLogs.stream().mapToLong(l -> nz(l.getNewWordCount())).sum());

        vo.setOfficialBookCount(bookMapper.selectCount(new LambdaQueryWrapper<WordBook>()
                .eq(WordBook::getType, WordBook.TYPE_OFFICIAL)));
        vo.setTotalWordCount(wordMapper.selectCount(null));
        return vo;
    }

    /** 平台背诵次数曲线（最近 N 天，所有用户求和） */
    public Map<String, Object> platformTrend(Integer days) {
        int range = days == null || days <= 0 ? 30 : Math.min(days, 90);
        LocalDate end = LocalDate.now();
        LocalDate start = end.minusDays(range - 1);
        List<DailyStudyLog> logs = dailyLogMapper.selectList(new LambdaQueryWrapper<DailyStudyLog>()
                .between(DailyStudyLog::getStudyDate, start, end));

        Map<LocalDate, int[]> agg = new HashMap<>();
        for (DailyStudyLog l : logs) {
            int[] arr = agg.computeIfAbsent(l.getStudyDate(), k -> new int[3]);
            arr[0] += nz(l.getNewWordCount());
            arr[1] += nz(l.getReviewWordCount());
            arr[2] += nz(l.getReviewTimes());
        }
        List<String> dates = new ArrayList<>();
        List<Integer> news = new ArrayList<>();
        List<Integer> reviews = new ArrayList<>();
        List<Integer> times = new ArrayList<>();
        for (int i = 0; i < range; i++) {
            LocalDate d = start.plusDays(i);
            int[] arr = agg.getOrDefault(d, new int[3]);
            dates.add(d.format(DATE_FMT));
            news.add(arr[0]);
            reviews.add(arr[1]);
            times.add(arr[2]);
        }
        Map<String, Object> m = new HashMap<>();
        m.put("dates", dates);
        m.put("newWordCounts", news);
        m.put("reviewWordCounts", reviews);
        m.put("reviewTimes", times);
        return m;
    }

    /* ==================== Excel 导出 ==================== */

    public byte[] exportDailyReport(Long userId, String startDate, String endDate) {
        LambdaQueryWrapper<DailyStudyLog> w = new LambdaQueryWrapper<>();
        if (userId != null) {
            w.eq(DailyStudyLog::getUserId, userId);
        }
        if (StringUtils.hasText(startDate)) {
            w.ge(DailyStudyLog::getStudyDate, LocalDate.parse(startDate));
        }
        if (StringUtils.hasText(endDate)) {
            w.le(DailyStudyLog::getStudyDate, LocalDate.parse(endDate));
        }
        w.orderByDesc(DailyStudyLog::getStudyDate);
        List<DailyLogRowVO> rows = fillUsers(dailyLogMapper.selectList(w));

        String[] headers = {"用户名", "手机号", "日期", "新增新词数", "当日复习目标", "实际完成复习数", "新增生词", "总复习次数", "完成状态"};
        try (Workbook wb = new XSSFWorkbook(); ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            Sheet sheet = wb.createSheet("每日学习报表");
            CellStyle headStyle = wb.createCellStyle();
            Font font = wb.createFont();
            font.setBold(true);
            headStyle.setFont(font);
            headStyle.setAlignment(HorizontalAlignment.CENTER);

            Row head = sheet.createRow(0);
            for (int i = 0; i < headers.length; i++) {
                Cell c = head.createCell(i);
                c.setCellValue(headers[i]);
                c.setCellStyle(headStyle);
                sheet.setColumnWidth(i, 18 * 256);
            }
            int idx = 1;
            for (DailyLogRowVO r : rows) {
                Row row = sheet.createRow(idx++);
                row.createCell(0).setCellValue(r.getNickname() == null ? "" : r.getNickname());
                row.createCell(1).setCellValue(r.getPhone() == null ? "" : r.getPhone());
                row.createCell(2).setCellValue(r.getStudyDate() == null ? "" : r.getStudyDate().toString());
                row.createCell(3).setCellValue(nz(r.getNewWordCount()));
                row.createCell(4).setCellValue(nz(r.getTargetReviewCount()));
                row.createCell(5).setCellValue(nz(r.getReviewWordCount()));
                row.createCell(6).setCellValue(nz(r.getNewNotebookCount()));
                row.createCell(7).setCellValue(nz(r.getReviewTimes()));
                row.createCell(8).setCellValue(nz(r.getFinishStatus()) == 1 ? "已完成" : "未完成");
            }
            wb.write(out);
            return out.toByteArray();
        } catch (Exception e) {
            throw new BizException("报表导出失败：" + e.getMessage());
        }
    }

    /* ==================== 工具 ==================== */

    private List<DailyLogRowVO> fillUsers(List<DailyStudyLog> logs) {
        if (logs.isEmpty()) {
            return new ArrayList<>();
        }
        Set<Long> userIds = logs.stream().map(DailyStudyLog::getUserId).collect(Collectors.toSet());
        Map<Long, User> userMap = userMapper.selectBatchIds(userIds).stream()
                .collect(Collectors.toMap(User::getId, u -> u));
        return logs.stream().map(l -> {
            DailyLogRowVO vo = new DailyLogRowVO();
            vo.setId(l.getId());
            vo.setUserId(l.getUserId());
            vo.setStudyDate(l.getStudyDate());
            vo.setNewWordCount(nz(l.getNewWordCount()));
            vo.setReviewWordCount(nz(l.getReviewWordCount()));
            vo.setReviewTimes(nz(l.getReviewTimes()));
            vo.setTargetReviewCount(nz(l.getTargetReviewCount()));
            vo.setNewNotebookCount(nz(l.getNewNotebookCount()));
            vo.setFinishStatus(nz(l.getFinishStatus()));
            User u = userMap.get(l.getUserId());
            if (u != null) {
                vo.setNickname(u.getNickname());
                vo.setPhone(u.getPhone());
            }
            return vo;
        }).collect(Collectors.toList());
    }

    private static int nz(Integer v) {
        return v == null ? 0 : v;
    }
}
