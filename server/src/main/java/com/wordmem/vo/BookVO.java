package com.wordmem.vo;

import lombok.Data;

import java.time.LocalDateTime;

/**
 * 词本信息（含当前用户的学习进度与背诵设置）
 */
@Data
public class BookVO {

    private Long id;

    private String name;

    /** 1 官方 / 2 自定义 */
    private Integer type;

    private String tag;

    private String description;

    private String cover;

    private Integer wordCount;

    private LocalDateTime createTime;

    /** 该词本已学单词数 */
    private Integer learnedCount;

    /** 该词本已掌握单词数 */
    private Integer masteredCount;

    /** 今日待复习数量 */
    private Integer dueCount;

    /* —— 背诵设置（未设置时返回默认值） —— */
    private Integer dailyNewLimit;

    private Integer dailyReviewLimit;

    private Integer studyMode;

    /** 官方词本标记 */
    private Boolean official;
}
