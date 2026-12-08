package com.wordmem.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 单词表
 */
@Data
@TableName("word")
public class Word {

    @TableId(type = IdType.AUTO)
    private Long id;

    private Long bookId;

    private String word;

    private String phonetic;

    /** 中文释义 */
    private String meaning;

    /** 例句 */
    private String sentence;

    /** 例句翻译 */
    private String sentenceCn;

    /** 配图地址，可为空（前端自动隐藏图片区域） */
    private String imageUrl;

    private Integer sort;

    private LocalDateTime createTime;
}
