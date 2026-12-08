package com.wordmem.vo;

import lombok.Data;

import java.util.List;

/**
 * 单个用户的学习趋势（管理后台趋势图数据）
 * 数据全部来自 daily_study_log，未新增任何表或字段。
 * 四个数组长度一致、与 dates 一一对应，缺失日期补 0，前端直接喂给 ECharts。
 */
@Data
public class TrendVO {

    /** X 轴：yyyy-MM-dd */
    private List<String> dates;

    /** Y 轴：每日新词数量 */
    private List<Integer> newWordCounts;

    /** Y 轴：每日复习单词数量 */
    private List<Integer> reviewWordCounts;

    /** Y 轴：每日总复习次数 */
    private List<Integer> reviewTimes;

    /** 统计区间天数 */
    private Integer days;

    /** 区间内新词总数 */
    private Integer totalNewWords;

    /** 区间内复习单词总数 */
    private Integer totalReviewWords;

    /** 区间内总记忆次数 */
    private Integer totalReviewTimes;

    /** 日均记忆次数（保留一位小数） */
    private Double avgDailyTimes;

    /** 有学习记录的天数 */
    private Integer activeDays;
}
