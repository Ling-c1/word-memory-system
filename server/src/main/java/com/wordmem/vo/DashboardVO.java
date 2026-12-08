package com.wordmem.vo;

import lombok.Data;

/**
 * 管理后台数据看板
 */
@Data
public class DashboardVO {

    /** 平台总用户数 */
    private Long totalUsers;

    /** 当日活跃用户数 */
    private Long todayActiveUsers;

    /** 平台累计背诵次数 */
    private Long totalReviewTimes;

    /** 今日背诵次数 */
    private Long todayReviewTimes;

    /** 今日新学单词数 */
    private Long todayNewWords;

    /** 官方词本数量 */
    private Long officialBookCount;

    /** 总单词量 */
    private Long totalWordCount;
}
