package com.wordmem.vo;

import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * 管理后台：用户详情（基础信息 + 汇总学习数据）
 */
@Data
public class UserDetailVO {

    private Long id;

    private String phone;

    private String username;

    private String nickname;

    private String avatar;

    private String role;

    /** 1 正常 / 0 禁用 */
    private Integer status;

    private LocalDateTime createTime;

    /** 累计学习天数 */
    private Integer studyDays;

    /** 累计记忆次数 */
    private Long totalReviewTimes;

    /** 累计新学单词数 */
    private Long totalNewWords;

    /** 最近学习日期 */
    private LocalDate lastStudyDate;

    /** 已选词本数量 */
    private Integer bookCount;

    /** 【生词本模块】生词本词数 */
    private Long notebookCount;

    /** 【生词本模块】累计新增生词数（每日日志求和） */
    private Long totalNewNotebook;
}
