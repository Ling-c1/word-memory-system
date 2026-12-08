package com.wordmem.controller;

import com.wordmem.common.Result;
import com.wordmem.dto.StudySubmitDTO;
import com.wordmem.dto.StudySyncDTO;
import com.wordmem.service.StudyService;
import com.wordmem.util.UserContext;
import com.wordmem.vo.QueueVO;
import com.wordmem.vo.TodayStatsVO;
import com.wordmem.vo.WordCardVO;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 学习接口：每日队列、提交记忆结果、离线同步、统计
 */
@RestController
@RequestMapping("/api/study")
@RequiredArgsConstructor
public class StudyController {

    private final StudyService studyService;

    /** 今日学习队列（复习池 + 新词池） */
    @GetMapping("/queue")
    public Result<QueueVO> queue(@RequestParam Long bookId) {
        return Result.ok(studyService.buildQueue(UserContext.getUserId(), bookId));
    }

    /** 提交一次记忆结果：认识 / 模糊 / 不认识 */
    @PostMapping("/result")
    public Result<Map<String, Object>> result(@Valid @RequestBody StudySubmitDTO dto) {
        return Result.ok(studyService.submitResult(UserContext.getUserId(), dto));
    }

    /** 离线记录批量同步 */
    @PostMapping("/sync")
    public Result<Map<String, Object>> sync(@Valid @RequestBody StudySyncDTO dto) {
        return Result.ok(studyService.syncBatch(UserContext.getUserId(), dto.getItems()));
    }

    /** 今日计划完成标记 */
    @PostMapping("/finish")
    public Result<Void> finish() {
        studyService.finishToday(UserContext.getUserId());
        return Result.ok();
    }

    /**
     * 【复习任务弹窗】保存当日复习目标（0~500）
     * App 在弹窗点「开始复习」时调用，写入 daily_study_log.target_review_count
     */
    @PostMapping("/review-target")
    public Result<Integer> saveReviewTarget(@RequestParam Integer count) {
        studyService.setReviewTarget(UserContext.getUserId(), count);
        return Result.ok(studyService.getReviewTarget(UserContext.getUserId()));
    }

    /** 读取当日已设置的复习目标（换设备登录时回显用，0 表示没设置过） */
    @GetMapping("/review-target")
    public Result<Integer> reviewTarget() {
        return Result.ok(studyService.getReviewTarget(UserContext.getUserId()));
    }

    /** 今日看板 */
    @GetMapping("/today")
    public Result<TodayStatsVO> today() {
        return Result.ok(studyService.todayStats(UserContext.getUserId()));
    }

    /** 打卡日历（yyyy-MM） */
    @GetMapping("/calendar")
    public Result<List<Map<String, Object>>> calendar(@RequestParam(required = false) String month) {
        return Result.ok(studyService.calendar(UserContext.getUserId(), month));
    }

    /** 薄弱单词本 */
    @GetMapping("/weak-words")
    public Result<List<WordCardVO>> weakWords() {
        return Result.ok(studyService.weakWords(UserContext.getUserId()));
    }

    /** 全局搜索单词 */
    @GetMapping("/search")
    public Result<List<WordCardVO>> search(@RequestParam String keyword) {
        return Result.ok(studyService.searchWords(UserContext.getUserId(), keyword));
    }

    /** 手动加入今日复习队列 */
    @PostMapping("/queue/{wordId}")
    public Result<Void> addToQueue(@PathVariable Long wordId) {
        studyService.addToReviewQueue(UserContext.getUserId(), wordId);
        return Result.ok();
    }

    /** 收藏 / 取消收藏 */
    @PostMapping("/favorite/{wordId}")
    public Result<Boolean> favorite(@PathVariable Long wordId) {
        return Result.ok(studyService.toggleFavorite(UserContext.getUserId(), wordId));
    }

    /** 标记 / 取消熟词 */
    @PostMapping("/mastered/{wordId}")
    public Result<Void> mastered(@PathVariable Long wordId, @RequestParam boolean mastered) {
        studyService.markMastered(UserContext.getUserId(), wordId, mastered);
        return Result.ok();
    }

    /** 重置全部学习记录 */
    @PostMapping("/reset-all")
    public Result<Void> resetAll() {
        studyService.resetAll(UserContext.getUserId());
        return Result.ok();
    }
}
