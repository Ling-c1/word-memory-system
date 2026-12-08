package com.wordmem.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * 【生词本模块】用户手动收藏的生词。
 * 与 user_word_record（艾宾浩斯学习记录）完全独立：
 *   - 生词本里的词不会自动进入每日复习池；
 *   - 只有用户手动发起「生词复习」时才走 App 端的 A/B 双阶段流程；
 *   - 这里的 review_count / last_review_date 只做生词复习的展示统计，不参与艾宾浩斯排期。
 */
@Data
@TableName("user_word_notebook")
public class UserWordNotebook {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long userId;

    private Long wordId;

    private Long bookId;

    /** 生词复习累计完成次数（A+B 双阶段都通过才 +1） */
    private Integer reviewCount;

    /** 最近一次生词复习日期 */
    private LocalDate lastReviewDate;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}
