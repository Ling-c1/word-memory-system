package com.wordmem.vo;

import lombok.Data;

import java.time.LocalDate;

/**
 * 管理后台：用户每日学习记录行（表格展示 / Excel 导出复用）
 */
@Data
public class DailyLogRowVO {

    private Long id;

    private Long userId;

    private String nickname;

    private String phone;

    private LocalDate studyDate;

    /** 新增新词数 */
    private Integer newWordCount;

    /** 复习单词数 */
    private Integer reviewWordCount;

    /** 总复习次数 */
    private Integer reviewTimes;

    /** 当日设置的复习目标数（首页 Review 弹窗填写），0 表示未设置 */
    private Integer targetReviewCount;

    /** 【生词本模块】当日新增生词数 */
    private Integer newNotebookCount;

    /** 1 已完成 / 0 未完成 */
    private Integer finishStatus;
}
