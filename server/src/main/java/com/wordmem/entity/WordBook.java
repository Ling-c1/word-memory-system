package com.wordmem.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableLogic;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 词本表
 */
@Data
@TableName("word_book")
public class WordBook {

    public static final int TYPE_OFFICIAL = 1;
    public static final int TYPE_CUSTOM = 2;

    @TableId(type = IdType.AUTO)
    private Long id;

    /** 0 = 官方公共词本；其他 = 所属用户 */
    private Long userId;

    private String name;

    /** 1 官方 / 2 自定义 */
    private Integer type;

    /** 官方标签：高考 / CET4 / CET6 / 考研 */
    private String tag;

    private String description;

    private String cover;

    private Integer wordCount;

    @TableLogic
    private Integer deleted;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}
