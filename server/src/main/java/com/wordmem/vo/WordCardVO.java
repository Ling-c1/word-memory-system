package com.wordmem.vo;

import lombok.Data;

import java.time.LocalDate;

/**
 * 背诵卡片数据（单词 + 该用户的学习进度）
 */
@Data
public class WordCardVO {

    private Long id;

    private Long bookId;

    private String word;

    private String phonetic;

    private String meaning;

    private String sentence;

    private String sentenceCn;

    /** 为空时 App 自动隐藏图片区域 */
    private String imageUrl;

    /** 卡片类型：1 新词 / 2 复习 */
    private Integer type;

    /** 记忆阶段 */
    private Integer stage;

    /** 计划下次复习日期 */
    private LocalDate nextReviewDate;

    /** 是否已标记掌握 */
    private Boolean mastered;

    /** 是否已收藏 */
    private Boolean favorite;

    /** 【生词本模块】生词复习累计完成次数 */
    private Integer notebookReviewCount;

    /** 【生词本模块】最近一次生词复习日期 */
    private LocalDate notebookLastReviewDate;
}
