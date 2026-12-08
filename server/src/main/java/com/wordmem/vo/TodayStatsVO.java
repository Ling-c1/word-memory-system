package com.wordmem.vo;

import lombok.Data;

import java.time.LocalDate;

/**
 * 用户端今日看板
 */
@Data
public class TodayStatsVO {

    /** 今日已学新词数 */
    private Integer newWordDone;

    /** 今日已完成复习数 */
    private Integer reviewDone;

    /** 当前待复习数量（到期未复习） */
    private Integer dueCount;

    /** 今日记忆总次数 */
    private Integer reviewTimes;

    /** 累计学习天数 */
    private Integer studyDays;

    /** 连续打卡天数 */
    private Integer streakDays;

    /** 总词量（所有可见词本的单词数） */
    private Integer totalWords;

    /** 已掌握单词数 */
    private Integer masteredCount;

    /** 最近学习日期 */
    private LocalDate lastStudyDate;
}
