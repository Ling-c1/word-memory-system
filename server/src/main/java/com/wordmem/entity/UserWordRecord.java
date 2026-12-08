package com.wordmem.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * 用户单词学习记录（艾宾浩斯核心表）
 * 注意：日期字段全部为 LocalDate，复习到期判断不涉及时分秒
 */
@Data
@TableName("user_word_record")
public class UserWordRecord {

    /* 记忆结果三档 */
    public static final int RESULT_KNOW = 1;    // 认识
    public static final int RESULT_VAGUE = 2;   // 模糊
    public static final int RESULT_UNKNOWN = 3; // 不认识

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long userId;

    private Long bookId;

    private Long wordId;

    /** 首次学习日期 */
    private LocalDate firstStudyDate;

    /** 上次复习日期 */
    private LocalDate lastReviewDate;

    /** 计划下次复习日期（只到天） */
    private LocalDate nextReviewDate;

    /** 记忆阶段：已消耗的复习间隔数 0~6 */
    private Integer stage;

    /** 累计复习次数（含首次学习） */
    private Integer reviewCount;

    /** 1 已掌握 */
    private Integer mastered;

    /** 最近一次结果：1 认识 / 2 模糊 / 3 不认识 */
    private Integer lastResult;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}
