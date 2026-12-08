package com.wordmem.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.wordmem.common.BizException;
import com.wordmem.dto.StudySubmitDTO;
import com.wordmem.entity.*;
import com.wordmem.mapper.*;
import com.wordmem.util.ReviewAlgorithm;
import com.wordmem.vo.QueueVO;
import com.wordmem.vo.TodayStatsVO;
import com.wordmem.vo.WordCardVO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.YearMonth;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 学习服务：每日队列生成、记忆结果提交、每日学习日志落库、统计查询
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class StudyService {

    private final WordBookService bookService;
    private final WordBookMapper bookMapper;
    private final WordMapper wordMapper;
    private final UserWordRecordMapper recordMapper;
    private final UserBookSettingMapper settingMapper;
    private final DailyStudyLogMapper dailyLogMapper;
    private final UserWordFavoriteMapper favoriteMapper;

    /* ============================================================
     * 【重点二】每日队列生成
     * ============================================================
     * 步骤固定为：
     *   ① 筛选：next_review_date <= 今天 且未掌握的单词 → 待复习池
     *   ② 从待复习池中最多取“每日复习上限”个，超出部分保持原日期自动顺延到后续天
     *   ③ 新词从未学习过的单词里取，最多“每日新词上限”个
     *   ④ 按 复习优先 / 新词优先 组装加载顺序（只影响顺序，不影响数量）
     * 所有判断只比较 LocalDate，不参与时分秒。
     * ============================================================ */
    public QueueVO buildQueue(Long userId, Long bookId) {
        WordBook book = bookService.getVisibleBook(userId, bookId);
        UserBookSetting setting = bookService.getSetting(userId, bookId);
        LocalDate today = LocalDate.now();

        // ① 待复习池（到期未掌握）
        List<UserWordRecord> dueRecords = recordMapper.selectList(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId)
                .eq(UserWordRecord::getBookId, bookId)
                .eq(UserWordRecord::getMastered, 0)
                .le(UserWordRecord::getNextReviewDate, today)
                .orderByAsc(UserWordRecord::getNextReviewDate)
                .orderByAsc(UserWordRecord::getId));

        // ② 按每日复习上限截断，超出的不删除记录，下次查询自然会再次命中（顺延）
        int reviewLimit = Math.max(0, setting.getDailyReviewLimit() == null ? 0 : setting.getDailyReviewLimit());
        List<UserWordRecord> reviewTake = dueRecords.size() > reviewLimit
                ? new ArrayList<>(dueRecords.subList(0, reviewLimit))
                : dueRecords;

        // ③ 新词池（从未学习过）
        int newLimit = Math.max(1, setting.getDailyNewLimit() == null ? 20 : setting.getDailyNewLimit());
        List<Word> newWords = wordMapper.selectNewWords(userId, bookId, newLimit);

        // 组装卡片
        List<WordCardVO> reviewCards = toCardsFromRecords(userId, reviewTake, 2);
        List<WordCardVO> newCards = toCardsFromWords(newWords, 1);

        QueueVO vo = new QueueVO();
        vo.setReviewList(reviewCards);
        vo.setNewList(newCards);
        vo.setDailyNewLimit(newLimit);
        vo.setDailyReviewLimit(reviewLimit);
        vo.setStudyMode(setting.getStudyMode());
        vo.setPostponedCount(Math.max(0, dueRecords.size() - reviewTake.size()));
        // ④ 复习优先：先复习再学新词；新词优先：反过来
        vo.setOrder(setting.getStudyMode() != null && setting.getStudyMode() == UserBookSetting.MODE_NEW_FIRST
                ? List.of("new", "review") : List.of("review", "new"));
        vo.setTodayNewDone(countTodayNew(userId, today, bookId));
        vo.setTodayReviewDone(countTodayReview(userId, today, bookId));
        return vo;
    }

    /* ============================================================
     * 【重点三】提交记忆结果 + 每日学习日志入库
     * ============================================================
     * 一个事务内完成三件事：
     *   1) 按三档结果更新该词的艾宾浩斯进度（stage / next_review_date）
     *   2) 判断本次是否计入“今日新词 / 今日复习单词”（同一天重复提交只加记忆次数）
     *   3) 累加 daily_study_log，保证后台能稳定查到每个人每天背了多少
     * ============================================================ */
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> submitResult(Long userId, StudySubmitDTO dto) {
        Word word = wordMapper.selectById(dto.getWordId());
        if (word == null) {
            throw new BizException("单词不存在");
        }
        bookService.getVisibleBook(userId, word.getBookId());
        LocalDate studyDate = dto.getStudyDate() == null ? LocalDate.now() : dto.getStudyDate();
        if (studyDate.isAfter(LocalDate.now())) {
            studyDate = LocalDate.now();
        }

        UserWordRecord record = recordMapper.selectOne(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId)
                .eq(UserWordRecord::getWordId, dto.getWordId()));

        boolean isNewWordToday;   // 本次是否算“今天新学的单词”
        boolean isReviewToday;    // 本次是否算“今天复习的单词”
        LocalDate oldLastReview = record == null ? null : record.getLastReviewDate();

        if (record == null) {
            // —— 第一次学习这个单词 ——
            record = new UserWordRecord();
            record.setUserId(userId);
            record.setBookId(word.getBookId());
            record.setWordId(word.getId());
            ReviewAlgorithm.applyFirstStudy(record, dto.getResult(), studyDate);
            recordMapper.insert(record);
            isNewWordToday = true;
            isReviewToday = false;
        } else {
            boolean firstSubmitToday = oldLastReview == null || !oldLastReview.isEqual(studyDate);
            // 今天第一次提交：按“是否今天才开始学”区分新词 / 复习；否则只累加次数
            isNewWordToday = firstSubmitToday
                    && record.getFirstStudyDate() != null
                    && record.getFirstStudyDate().isEqual(studyDate);
            isReviewToday = firstSubmitToday && !isNewWordToday;
            ReviewAlgorithm.applyReview(record, dto.getResult(), studyDate);
            recordMapper.updateById(record);
        }

        // —— 每日学习日志（唯一键 user_id + study_date，累加写入）——
        // targetReviewCount 是首页 Review 弹窗里用户填的「今日计划复习词数」，随每次提交带上，
        // 后台即可对比「当日复习目标」和「实际完成复习数量」。
        int target = dto.getTargetReviewCount() == null ? 0 : Math.max(0, Math.min(500, dto.getTargetReviewCount()));
        dailyLogMapper.upsertCount(userId, studyDate,
                isNewWordToday ? 1 : 0,
                isReviewToday ? 1 : 0,
                1,
                target,
                dto.getDurationSeconds() == null ? 0 : dto.getDurationSeconds());

        Map<String, Object> result = new HashMap<>();
        result.put("wordId", record.getWordId());
        result.put("stage", record.getStage());
        result.put("nextReviewDate", record.getNextReviewDate());
        result.put("reviewCount", record.getReviewCount());
        result.put("mastered", record.getMastered());
        result.put("countedAsNew", isNewWordToday);
        result.put("countedAsReview", isReviewToday);
        return result;
    }

    /** 离线补传：逐条走同一套规则，返回成功数与最新进度 */
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> syncBatch(Long userId, List<StudySubmitDTO> items) {
        int success = 0;
        List<String> errors = new ArrayList<>();
        for (StudySubmitDTO item : items) {
            try {
                submitResult(userId, item);
                success++;
            } catch (Exception e) {
                errors.add("单词" + item.getWordId() + "：" + e.getMessage());
            }
        }
        Map<String, Object> map = new HashMap<>();
        map.put("successCount", success);
        map.put("failCount", items.size() - success);
        map.put("errors", errors);
        return map;
    }

    /** 标记今日计划完成 */
    public void finishToday(Long userId) {
        dailyLogMapper.markFinish(userId, LocalDate.now());
    }

    /**
     * 【复习任务弹窗】保存用户当日设置的复习目标
     * ------------------------------------------------------------
     * 用户在首页 Review 卡片弹出的弹窗里填写「今日计划复习词数」后立即写入，
     * 这样即使他一个词都没复习就退出，后台也能看到当天设定的目标。
     * 只写 daily_study_log.target_review_count，不影响任何学习/复习数据。
     */
    public void setReviewTarget(Long userId, Integer count) {
        int target = count == null ? 0 : Math.max(0, Math.min(500, count));
        dailyLogMapper.upsertTarget(userId, LocalDate.now(), target);
    }

    /** 读取当天已设置的复习目标（首页弹窗回显用，0 表示没设置过） */
    public int getReviewTarget(Long userId) {
        DailyStudyLog log = dailyLogMapper.selectOne(new LambdaQueryWrapper<DailyStudyLog>()
                .eq(DailyStudyLog::getUserId, userId)
                .eq(DailyStudyLog::getStudyDate, LocalDate.now()));
        return log == null || log.getTargetReviewCount() == null ? 0 : log.getTargetReviewCount();
    }

    /* ==================== 统计 ==================== */

    public TodayStatsVO todayStats(Long userId) {
        LocalDate today = LocalDate.now();
        TodayStatsVO vo = new TodayStatsVO();
        vo.setNewWordDone(countTodayNew(userId, today, null));
        vo.setReviewDone(countTodayReview(userId, today, null));
        vo.setDueCount(countDue(userId, null));

        DailyStudyLog todayLog = dailyLogMapper.selectOne(new LambdaQueryWrapper<DailyStudyLog>()
                .eq(DailyStudyLog::getUserId, userId).eq(DailyStudyLog::getStudyDate, today));
        vo.setReviewTimes(todayLog == null ? 0 : todayLog.getReviewTimes());

        List<DailyStudyLog> logs = dailyLogMapper.selectList(new LambdaQueryWrapper<DailyStudyLog>()
                .eq(DailyStudyLog::getUserId, userId).orderByDesc(DailyStudyLog::getStudyDate));
        vo.setStudyDays(logs.size());
        vo.setLastStudyDate(logs.isEmpty() ? null : logs.get(0).getStudyDate());
        vo.setStreakDays(calcStreak(logs));

        // 总词量 = 可见词本的单词数之和
        List<WordBook> books = bookMapper.selectList(new LambdaQueryWrapper<WordBook>()
                .and(w -> w.eq(WordBook::getType, WordBook.TYPE_OFFICIAL).or().eq(WordBook::getUserId, userId)));
        int total = books.stream().mapToInt(b -> b.getWordCount() == null ? 0 : b.getWordCount()).sum();
        vo.setTotalWords(total);

        Long mastered = recordMapper.selectCount(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getMastered, 1));
        vo.setMasteredCount(mastered == null ? 0 : mastered.intValue());
        return vo;
    }

    /** 打卡日历：返回指定月份的每日统计 */
    public List<Map<String, Object>> calendar(Long userId, String month) {
        YearMonth ym;
        try {
            ym = month == null || month.isBlank() ? YearMonth.now() : YearMonth.parse(month);
        } catch (Exception e) {
            ym = YearMonth.now();
        }
        List<DailyStudyLog> logs = dailyLogMapper.selectList(new LambdaQueryWrapper<DailyStudyLog>()
                .eq(DailyStudyLog::getUserId, userId)
                .between(DailyStudyLog::getStudyDate, ym.atDay(1), ym.atEndOfMonth()));
        return logs.stream().map(l -> {
            Map<String, Object> m = new HashMap<>();
            m.put("date", l.getStudyDate().toString());
            m.put("newWordCount", l.getNewWordCount());
            m.put("reviewWordCount", l.getReviewWordCount());
            m.put("reviewTimes", l.getReviewTimes());
            return m;
        }).collect(Collectors.toList());
    }

    /** 薄弱单词本：所有标记为“不认识”的单词 */
    public List<WordCardVO> weakWords(Long userId) {
        List<UserWordRecord> records = recordMapper.selectList(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId)
                .eq(UserWordRecord::getLastResult, UserWordRecord.RESULT_UNKNOWN)
                .orderByDesc(UserWordRecord::getUpdateTime)
                .last("LIMIT 300"));
        return toCardsFromRecords(userId, records, 2);
    }

    /** 全局搜索（官方 + 我的词本） */
    public List<WordCardVO> searchWords(Long userId, String keyword) {
        if (keyword == null || keyword.isBlank()) {
            return Collections.emptyList();
        }
        List<Word> words = wordMapper.searchGlobal(userId, keyword.trim());
        List<Long> wordIds = words.stream().map(Word::getId).toList();
        Map<Long, UserWordRecord> recordMap = wordIds.isEmpty() ? Collections.emptyMap()
                : recordMapper.selectList(new LambdaQueryWrapper<UserWordRecord>()
                        .eq(UserWordRecord::getUserId, userId)
                        .in(UserWordRecord::getWordId, wordIds))
                .stream().collect(Collectors.toMap(UserWordRecord::getWordId, r -> r, (a, b) -> a));
        Set<Long> favorites = favoriteWordIds(userId, wordIds);
        return words.stream().map(w -> {
            WordCardVO vo = toCard(w);
            UserWordRecord r = recordMap.get(w.getId());
            if (r != null) {
                vo.setStage(r.getStage());
                vo.setNextReviewDate(r.getNextReviewDate());
                vo.setMastered(r.getMastered() != null && r.getMastered() == 1);
            }
            vo.setFavorite(favorites.contains(w.getId()));
            return vo;
        }).collect(Collectors.toList());
    }

    /** 手动把某个单词加入今日复习队列 */
    public void addToReviewQueue(Long userId, Long wordId) {
        Word word = wordMapper.selectById(wordId);
        if (word == null) {
            throw new BizException("单词不存在");
        }
        bookService.getVisibleBook(userId, word.getBookId());
        UserWordRecord record = recordMapper.selectOne(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getWordId, wordId));
        LocalDate today = LocalDate.now();
        if (record == null) {
            record = new UserWordRecord();
            record.setUserId(userId);
            record.setBookId(word.getBookId());
            record.setWordId(wordId);
            record.setStage(0);
            record.setReviewCount(0);
            record.setMastered(0);
            record.setNextReviewDate(today);
            recordMapper.insert(record);
        } else {
            record.setNextReviewDate(today);
            record.setMastered(0);
            recordMapper.updateById(record);
        }
    }

    /** 收藏 / 取消收藏 */
    public boolean toggleFavorite(Long userId, Long wordId) {
        UserWordFavorite exist = favoriteMapper.selectOne(new LambdaQueryWrapper<UserWordFavorite>()
                .eq(UserWordFavorite::getUserId, userId).eq(UserWordFavorite::getWordId, wordId));
        if (exist != null) {
            favoriteMapper.deleteById(exist.getId());
            return false;
        }
        Word word = wordMapper.selectById(wordId);
        if (word == null) {
            throw new BizException("单词不存在");
        }
        UserWordFavorite fav = new UserWordFavorite();
        fav.setUserId(userId);
        fav.setWordId(wordId);
        fav.setBookId(word.getBookId());
        favoriteMapper.insert(fav);
        return true;
    }

    /** 标记熟词（直接退出复习队列） */
    public void markMastered(Long userId, Long wordId, boolean mastered) {
        UserWordRecord record = recordMapper.selectOne(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getWordId, wordId));
        if (record == null) {
            throw new BizException("该单词还没有学习记录");
        }
        record.setMastered(mastered ? 1 : 0);
        if (!mastered && record.getNextReviewDate() == null) {
            record.setNextReviewDate(LocalDate.now().plusDays(1));
        }
        recordMapper.updateById(record);
    }

    /** 重置全部学习记录（含每日日志） */
    @Transactional(rollbackFor = Exception.class)
    public void resetAll(Long userId) {
        recordMapper.delete(new LambdaQueryWrapper<UserWordRecord>().eq(UserWordRecord::getUserId, userId));
        dailyLogMapper.delete(new LambdaQueryWrapper<DailyStudyLog>().eq(DailyStudyLog::getUserId, userId));
    }

    /* ==================== 内部工具 ==================== */

    private int countTodayNew(Long userId, LocalDate today, Long bookId) {
        LambdaQueryWrapper<UserWordRecord> w = new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId)
                .eq(UserWordRecord::getLastReviewDate, today)
                .eq(UserWordRecord::getFirstStudyDate, today);
        if (bookId != null) {
            w.eq(UserWordRecord::getBookId, bookId);
        }
        Long c = recordMapper.selectCount(w);
        return c == null ? 0 : c.intValue();
    }

    private int countTodayReview(Long userId, LocalDate today, Long bookId) {
        LambdaQueryWrapper<UserWordRecord> w = new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId)
                .eq(UserWordRecord::getLastReviewDate, today)
                .lt(UserWordRecord::getFirstStudyDate, today);
        if (bookId != null) {
            w.eq(UserWordRecord::getBookId, bookId);
        }
        Long c = recordMapper.selectCount(w);
        return c == null ? 0 : c.intValue();
    }

    private int countDue(Long userId, Long bookId) {
        LambdaQueryWrapper<UserWordRecord> w = new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId)
                .eq(UserWordRecord::getMastered, 0)
                .le(UserWordRecord::getNextReviewDate, LocalDate.now());
        if (bookId != null) {
            w.eq(UserWordRecord::getBookId, bookId);
        }
        Long c = recordMapper.selectCount(w);
        return c == null ? 0 : c.intValue();
    }

    /** 连续打卡天数：从今天（或昨天）往前推连续有记录的天数 */
    private int calcStreak(List<DailyStudyLog> logs) {
        if (logs.isEmpty()) {
            return 0;
        }
        Set<LocalDate> dates = logs.stream().map(DailyStudyLog::getStudyDate).collect(Collectors.toSet());
        LocalDate cursor = LocalDate.now();
        if (!dates.contains(cursor)) {
            cursor = cursor.minusDays(1);   // 今天还没学，从昨天开始算
        }
        int streak = 0;
        while (dates.contains(cursor)) {
            streak++;
            cursor = cursor.minusDays(1);
        }
        return streak;
    }

    private Set<Long> favoriteWordIds(Long userId, List<Long> wordIds) {
        if (wordIds.isEmpty()) {
            return Collections.emptySet();
        }
        return favoriteMapper.selectList(new LambdaQueryWrapper<UserWordFavorite>()
                        .eq(UserWordFavorite::getUserId, userId)
                        .in(UserWordFavorite::getWordId, wordIds))
                .stream().map(UserWordFavorite::getWordId).collect(Collectors.toSet());
    }

    private List<WordCardVO> toCardsFromRecords(Long userId, List<UserWordRecord> records, int type) {
        if (records.isEmpty()) {
            return new ArrayList<>();
        }
        List<Long> wordIds = records.stream().map(UserWordRecord::getWordId).toList();
        Map<Long, Word> wordMap = wordMapper.selectBatchIds(wordIds).stream()
                .collect(Collectors.toMap(Word::getId, w -> w));
        Set<Long> favorites = favoriteWordIds(userId, wordIds);

        List<WordCardVO> list = new ArrayList<>();
        for (UserWordRecord r : records) {
            Word w = wordMap.get(r.getWordId());
            if (w == null) {
                continue;
            }
            WordCardVO vo = toCard(w);
            vo.setType(type);
            vo.setStage(r.getStage());
            vo.setNextReviewDate(r.getNextReviewDate());
            vo.setMastered(r.getMastered() != null && r.getMastered() == 1);
            vo.setFavorite(favorites.contains(w.getId()));
            list.add(vo);
        }
        return list;
    }

    private List<WordCardVO> toCardsFromWords(List<Word> words, int type) {
        return words.stream().map(w -> {
            WordCardVO vo = toCard(w);
            vo.setType(type);
            vo.setFavorite(false);
            vo.setMastered(false);
            return vo;
        }).collect(Collectors.toList());
    }

    private WordCardVO toCard(Word w) {
        WordCardVO vo = new WordCardVO();
        vo.setId(w.getId());
        vo.setBookId(w.getBookId());
        vo.setWord(w.getWord());
        vo.setPhonetic(w.getPhonetic());
        vo.setMeaning(w.getMeaning());
        vo.setSentence(w.getSentence());
        vo.setSentenceCn(w.getSentenceCn());
        vo.setImageUrl(w.getImageUrl());
        return vo;
    }
}
