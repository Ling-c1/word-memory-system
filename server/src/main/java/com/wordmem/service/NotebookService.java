package com.wordmem.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.wordmem.common.BizException;
import com.wordmem.entity.UserWordNotebook;
import com.wordmem.entity.Word;
import com.wordmem.mapper.DailyStudyLogMapper;
import com.wordmem.mapper.UserWordNotebookMapper;
import com.wordmem.mapper.WordMapper;
import com.wordmem.vo.WordCardVO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * ============================================================
 * 【生词本模块】服务端
 * ------------------------------------------------------------
 * 设计要点：
 *   1) 生词本独立：与 user_word_record（艾宾浩斯）没有任何写入关系，
 *      加入 / 移除生词都不会改变某个词的复习日期，也不会让它进每日复习池；
 *   2) 只做三件事：增、删、生词复习打卡（review_count + last_review_date）；
 *   3) 新增生词时累加 daily_study_log.new_notebook_count，
 *      后台「每日学习记录」就能看到用户当天新增了多少生词。
 * ============================================================
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class NotebookService {

    private final UserWordNotebookMapper notebookMapper;
    private final WordMapper wordMapper;
    private final DailyStudyLogMapper dailyLogMapper;
    private final WordBookService bookService;

    /** 生词列表（按加入时间倒序，最多 1000 条，够用且不会拖慢接口） */
    public List<WordCardVO> list(Long userId, String keyword) {
        List<UserWordNotebook> rows = notebookMapper.selectList(
                new LambdaQueryWrapper<UserWordNotebook>()
                        .eq(UserWordNotebook::getUserId, userId)
                        .orderByDesc(UserWordNotebook::getId)
                        .last("LIMIT 1000"));
        if (rows.isEmpty()) {
            return new ArrayList<>();
        }
        List<Long> wordIds = rows.stream().map(UserWordNotebook::getWordId).toList();
        Map<Long, Word> wordMap = wordMapper.selectBatchIds(wordIds).stream()
                .collect(Collectors.toMap(Word::getId, w -> w));
        Map<Long, UserWordNotebook> nbMap = rows.stream()
                .collect(Collectors.toMap(UserWordNotebook::getWordId, r -> r, (a, b) -> a));

        String kw = keyword == null ? "" : keyword.trim().toLowerCase();
        List<WordCardVO> list = new ArrayList<>();
        for (UserWordNotebook row : rows) {
            Word w = wordMap.get(row.getWordId());
            if (w == null) {
                continue;
            }
            if (!kw.isEmpty()
                    && !w.getWord().toLowerCase().contains(kw)
                    && !(w.getMeaning() != null && w.getMeaning().contains(keyword.trim()))) {
                continue;
            }
            list.add(toCard(w, nbMap.get(row.getWordId())));
        }
        return list;
    }

    /** 全部生词 ID（App 卡片星标状态用，一次拉全量，本地缓存） */
    public List<Long> ids(Long userId) {
        return notebookMapper.selectList(new LambdaQueryWrapper<UserWordNotebook>()
                        .eq(UserWordNotebook::getUserId, userId)
                        .select(UserWordNotebook::getWordId))
                .stream().map(UserWordNotebook::getWordId).collect(Collectors.toList());
    }

    /** 生词总数（后台用户详情统计用） */
    public long count(Long userId) {
        Long c = notebookMapper.selectCount(new LambdaQueryWrapper<UserWordNotebook>()
                .eq(UserWordNotebook::getUserId, userId));
        return c == null ? 0 : c;
    }

    /**
     * 加入生词本。
     * 已存在时直接返回 false（幂等：App 断网重试 / 重复点击都不会重复计数）。
     * 真正新增时累加当天 daily_study_log.new_notebook_count。
     */
    @Transactional(rollbackFor = Exception.class)
    public boolean add(Long userId, Long wordId) {
        Word word = wordMapper.selectById(wordId);
        if (word == null) {
            throw new BizException("单词不存在");
        }
        bookService.getVisibleBook(userId, word.getBookId());

        UserWordNotebook exist = notebookMapper.selectOne(new LambdaQueryWrapper<UserWordNotebook>()
                .eq(UserWordNotebook::getUserId, userId)
                .eq(UserWordNotebook::getWordId, wordId));
        if (exist != null) {
            return false;
        }
        UserWordNotebook row = new UserWordNotebook();
        row.setUserId(userId);
        row.setWordId(wordId);
        row.setBookId(word.getBookId());
        row.setReviewCount(0);
        notebookMapper.insert(row);

        // 新增生词数计入当天日志（后台「新增生词」列的数据来源）
        dailyLogMapper.upsertNotebookCount(userId, LocalDate.now());
        return true;
    }

    /** 移出生词本（幂等，不存在也不报错） */
    public void remove(Long userId, Long wordId) {
        notebookMapper.delete(new LambdaQueryWrapper<UserWordNotebook>()
                .eq(UserWordNotebook::getUserId, userId)
                .eq(UserWordNotebook::getWordId, wordId));
    }

    /**
     * 生词复习打卡：A、B 两阶段都通过后由 App 调用。
     * 只更新生词自己的复习次数 / 日期，不碰艾宾浩斯排期。
     */
    public void markReviewed(Long userId, Long wordId) {
        UserWordNotebook row = notebookMapper.selectOne(new LambdaQueryWrapper<UserWordNotebook>()
                .eq(UserWordNotebook::getUserId, userId)
                .eq(UserWordNotebook::getWordId, wordId));
        if (row == null) {
            return;
        }
        row.setReviewCount((row.getReviewCount() == null ? 0 : row.getReviewCount()) + 1);
        row.setLastReviewDate(LocalDate.now());
        notebookMapper.updateById(row);
    }

    private WordCardVO toCard(Word w, UserWordNotebook row) {
        WordCardVO vo = new WordCardVO();
        vo.setId(w.getId());
        vo.setBookId(w.getBookId());
        vo.setWord(w.getWord());
        vo.setPhonetic(w.getPhonetic());
        vo.setMeaning(w.getMeaning());
        vo.setSentence(w.getSentence());
        vo.setSentenceCn(w.getSentenceCn());
        vo.setImageUrl(w.getImageUrl());
        vo.setFavorite(true);
        vo.setMastered(false);
        if (row != null) {
            vo.setNotebookReviewCount(row.getReviewCount() == null ? 0 : row.getReviewCount());
            vo.setNotebookLastReviewDate(row.getLastReviewDate());
        }
        return vo;
    }
}
