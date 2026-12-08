package com.wordmem.vo;

import lombok.Data;

import java.util.List;

/**
 * 今日学习队列
 */
@Data
public class QueueVO {

    /** 待复习词（到期，已按每日复习上限截断） */
    private List<WordCardVO> reviewList;

    /** 待学新词（已按每日新词上限截断） */
    private List<WordCardVO> newList;

    /** 队列加载顺序：review 在前或 new 在前 */
    private List<String> order;

    private Integer dailyNewLimit;

    private Integer dailyReviewLimit;

    /** 1 复习优先 / 2 新词优先 */
    private Integer studyMode;

    /** 今日已完成新词数 */
    private Integer todayNewDone;

    /** 今日已完成复习数 */
    private Integer todayReviewDone;

    /** 因超出上限被顺延的到期词数量 */
    private Integer postponedCount;
}
