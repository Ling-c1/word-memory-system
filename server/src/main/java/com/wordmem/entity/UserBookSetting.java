package com.wordmem.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 词本背诵设置：每个词本独立的新词/复习上限，随账号多设备同步
 */
@Data
@TableName("user_book_setting")
public class UserBookSetting {

    /** 队列模式：复习优先 */
    public static final int MODE_REVIEW_FIRST = 1;
    /** 队列模式：新词优先 */
    public static final int MODE_NEW_FIRST = 2;

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long userId;

    private Long bookId;

    /** 每日新词上限 1~200 */
    private Integer dailyNewLimit;

    /** 每日复习上限 0~500 */
    private Integer dailyReviewLimit;

    /** 1 复习优先 / 2 新词优先 */
    private Integer studyMode;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}
