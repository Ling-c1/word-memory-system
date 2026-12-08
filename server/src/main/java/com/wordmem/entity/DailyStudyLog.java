package com.wordmem.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * 用户每日学习统计（管理后台看板 / 趋势图 / 报表的唯一数据源）
 * 唯一键 (user_id, study_date)，每次提交记忆结果实时累加
 */
@Data
@TableName("daily_study_log")
public class DailyStudyLog {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long userId;

    /** 学习日期（只到天） */
    private LocalDate studyDate;

    /** 当天新增新词数 */
    private Integer newWordCount;

    /** 当天复习单词数 */
    private Integer reviewWordCount;

    /** 当天总记忆次数（新词 + 复习的所有提交次数） */
    private Integer reviewTimes;

    /**
     * 用户当日设置的复习目标数（首页 Review 弹窗填写）。
     * 0 表示当天没有设置过目标；只做展示对比，不参与队列计算。
     */
    private Integer targetReviewCount;

    /** 【生词本模块】当天新增生词数（加入生词本时累加） */
    private Integer newNotebookCount;

    /** 1 已完成当日计划 / 0 未完成 */
    private Integer finishStatus;

    /** 学习时长（秒） */
    private Integer durationSeconds;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}
